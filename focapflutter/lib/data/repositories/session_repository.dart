import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;

import 'package:focapflutter/data/models/focus_session.dart';
import 'package:focapflutter/data/models/session_status.dart';
import 'package:focapflutter/data/repositories/start_debug_switches.dart';
import 'package:focapflutter/data/services/blocker/blocker_platform.dart';
import 'package:focapflutter/data/services/local_database.dart';
import 'package:focapflutter/domain/session_rules.dart';
import 'package:uuid/uuid.dart';

enum StartOutcome { started, refused, failed }

@immutable
class StartResult {
  const StartResult(this.outcome, this.session);

  final StartOutcome outcome;
  final FocusSession session;
}

class SessionRepository {
  SessionRepository(
    this._database, {
    required this._blocker,
    required this._debugSwitches,
    int Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  static const deviceIdKey = 'device_id';

  final LocalDatabase _database;
  final BlockerPlatform _blocker;
  final StartDebugSwitches _debugSwitches;
  final int Function() _clock;
  final _changes = StreamController<void>.broadcast();

  Stream<void> get changes => _changes.stream;

  void dispose() => _changes.close();
  Future<void> _queue = Future.value();

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _queue.then((_) => work());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<StartResult> start({
    required String userId,
    required int durationMinutes,
    required List<String> packages,
    required ThemeMode themeMode,
    bool endSoundOn = true,
  }) => _serial(
    () => _start(
      userId: userId,
      durationMinutes: durationMinutes,
      packages: packages,
      themeMode: themeMode,
      endSoundOn: endSoundOn,
    ),
  );

  Future<StartResult> _start({
    required String userId,
    required int durationMinutes,
    required List<String> packages,
    required ThemeMode themeMode,
    required bool endSoundOn,
  }) async {
    final refuse = _debugSwitches.takeRefuse();
    final fail = _debugSwitches.takeFail();

    final running = await _reconcile(userId);
    if (running != null) return StartResult(StartOutcome.started, running);

    final deviceId = _database.meta(deviceIdKey) ?? 'unknown';
    final id = const Uuid().v4();
    final tappedAt = _clock();

    if (refuse || !await _accessibilityOn()) {
      final refused = SessionRules.refused(
        id: id,
        userId: userId,
        deviceId: deviceId,
        durationMinutes: durationMinutes,
        packages: packages,
        now: tappedAt,
        allowDebugDuration: kDebugMode,
      );
      await _trySave(refused, 'saving a refused start');
      return StartResult(StartOutcome.refused, refused);
    }

    if (endSoundOn) await _askForNotifications();

    final pending = SessionRules.pending(
      id: id,
      userId: userId,
      deviceId: deviceId,
      durationMinutes: durationMinutes,
      packages: packages,
      now: _clock(),
      allowDebugDuration: kDebugMode,
    );
    await save(pending);

    final started = !fail && await _startNative(pending, themeMode, endSoundOn);
    if (!started) {
      final failed = SessionRules.failStart(pending, now: _clock());
      await _trySave(failed, 'saving a failed start');
      return StartResult(StartOutcome.failed, failed);
    }

    final active = SessionRules.activate(pending, now: _clock());
    try {
      await save(active);
    } on Object catch (error, stack) {
      _report(error, stack, 'saving a started session');
      await _endNative();
      final failed = SessionRules.failStart(pending, now: _clock());
      await _trySave(failed, 'saving a failed start');
      return StartResult(StartOutcome.failed, failed);
    }
    return StartResult(StartOutcome.started, active);
  }

  Future<FocusSession> end(FocusSession session) =>
      _serial(() => _end(session));

  Future<FocusSession> _end(FocusSession session) async {
    await _blocker.endSession();
    final ended = SessionRules.cancel(session, now: _clock());
    await _trySave(ended, 'saving an ended session');
    return ended;
  }

  Future<FocusSession> complete(FocusSession session) async {
    final completed = SessionRules.expire(session, now: _clock());
    await save(completed);
    return completed;
  }

  Future<FocusSession?> reconcile(String userId) =>
      _serial(() => _reconcile(userId));

  Future<FocusSession?> _reconcile(String userId) async {
    final open = await forUser(
      userId,
      statuses: {SessionStatus.pending, SessionStatus.active},
    );
    if (open.isEmpty) return null;
    final native = await _readNative();
    final now = _clock();
    FocusSession? running;
    for (final session in open) {
      final settled = native.ok
          ? SessionRules.reconcile(
              session,
              nativeSessionId: native.sessionId,
              now: now,
            )
          : _settleWithoutNative(session, now);
      if (settled != session) {
        await _trySave(settled, 'saving a reconciled session');
      }
      if (SessionRules.isRunning(settled, now: now)) running ??= settled;
    }
    return running;
  }

  FocusSession _settleWithoutNative(FocusSession session, int now) =>
      session.status == SessionStatus.active && now >= session.endsAt
      ? SessionRules.expire(session, now: now)
      : session;

  Future<void> releaseOtherUsersSession(String userId) =>
      _serial(() => _releaseOtherUsersSession(userId));

  Future<void> _releaseOtherUsersSession(String userId) async {
    try {
      final native = await _readNative();
      final sessionId = native.sessionId;
      if (!native.ok || sessionId == null) return;
      final row = await _database.session(sessionId);
      if (row != null) {
        final owner = _tryFromRow(row);
        if (owner == null || owner.userId == userId) return;
        await _endNative();
        if (owner.status.isFinished) return;
        final now = _clock();
        final started = owner.status == SessionStatus.pending
            ? SessionRules.activate(owner, now: now)
            : owner;
        await _trySave(
          SessionRules.cancel(started, now: now),
          'cancelling another account\'s session',
        );
        return;
      }
      await _endNative();
    } on Object catch (error, stack) {
      _report(error, stack, 'checking whose session native has');
    }
  }

  Future<int?> nativeSessionEndsAt() async {
    try {
      final native = await _blocker.getActiveSession();
      if (native == null || native.endsAtMillis <= _clock()) return null;
      return native.endsAtMillis;
    } on Object catch (error, stack) {
      _report(error, stack, 'reading the native session');
      return null;
    }
  }

  Future<void> leavePendingForDebug({
    required String userId,
    required int durationMinutes,
    required List<String> packages,
    required ThemeMode themeMode,
    required bool nativeStarted,
  }) async {
    if (!kDebugMode) return;
    final pending = SessionRules.pending(
      id: const Uuid().v4(),
      userId: userId,
      deviceId: _database.meta(deviceIdKey) ?? 'unknown',
      durationMinutes: durationMinutes,
      packages: packages,
      now: _clock(),
      allowDebugDuration: true,
    );
    await save(pending);
    if (!nativeStarted) return;
    await _blocker.startSession(
      sessionId: pending.id,
      endsAtMillis: pending.endsAt,
      packages: pending.selectedPackages,
      endSoundOn: false,
      themeMode: themeMode,
    );
  }

  Future<({bool ok, String? sessionId})> _readNative() async {
    try {
      final native = await _blocker.getActiveSession();
      return (ok: true, sessionId: native?.sessionId);
    } on Object catch (error, stack) {
      _report(error, stack, 'reading the native session');
      return (ok: false, sessionId: null);
    }
  }

  Future<String?> _nativeSessionId() async {
    try {
      return (await _blocker.getActiveSession())?.sessionId;
    } on Object catch (error, stack) {
      _report(error, stack, 'reading the native session');
      return null;
    }
  }

  Future<void> _askForNotifications() async {
    try {
      if (await _blocker.areNotificationsEnabled()) return;
      await _blocker.requestNotificationPermission();
    } on Object catch (error, stack) {
      _report(error, stack, 'asking for notifications');
    }
  }

  Future<bool> _accessibilityOn() async {
    try {
      return await _blocker.isAccessibilityEnabled();
    } on Object catch (error, stack) {
      _report(error, stack, 'reading the Accessibility switch');
      return false;
    }
  }

  Future<bool> _startNative(
    FocusSession session,
    ThemeMode themeMode,
    bool endSoundOn,
  ) async {
    try {
      final started = await _blocker.startSession(
        sessionId: session.id,
        endsAtMillis: session.endsAt,
        packages: session.selectedPackages,
        endSoundOn: endSoundOn,
        themeMode: themeMode,
      );
      return started || await _nativeSessionId() == session.id;
    } on Object catch (error, stack) {
      _report(error, stack, 'starting the native session');
      return await _nativeSessionId() == session.id;
    }
  }

  Future<void> _endNative() async {
    try {
      await _blocker.endSession();
    } on Object catch (error, stack) {
      _report(error, stack, 'ending the native session');
    }
  }

  Future<void> _trySave(FocusSession session, String action) async {
    try {
      await save(session);
    } on Object catch (error, stack) {
      _report(error, stack, action);
    }
  }

  void _report(Object error, StackTrace stack, String action) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'session repository',
          context: ErrorDescription('while $action'),
        ),
      );

  Future<void> save(FocusSession session) async {
    await _database.upsertSession(_toRow(session));
    notifyChanged();
  }

  Future<void> restore(
    List<FocusSession> sessions, {
    bool Function()? stillWanted,
  }) async {
    await _database.insertSessionsIfMissing([
      for (final session in sessions) _toRow(session),
    ], stillWanted: stillWanted);
  }

  void notifyChanged() {
    if (!_changes.isClosed) _changes.add(null);
  }

  Future<List<FocusSession>> finished(String userId) => forUser(
    userId,
    statuses: {
      for (final status in SessionStatus.values)
        if (status.isFinished) status,
    },
  );

  static const syncedValue = 1;
  static const syncRejectedValue = 2;

  Future<List<FocusSession>> unsynced(String userId) async {
    final rows = await _database.unsyncedSessions(
      userId: userId,
      statuses: [
        for (final status in SessionStatus.values)
          if (status.isFinished) status.name,
      ],
    );
    return [for (final row in rows) ?_tryFromRow(row)];
  }

  Future<void> markSynced(String id) =>
      _database.setSessionSynced(id, syncedValue);

  Future<void> markSyncRejected(String id) =>
      _database.setSessionSynced(id, syncRejectedValue);

  Future<FocusSession?> byId(String id) async {
    final row = await _database.session(id);
    return row == null ? null : _tryFromRow(row);
  }

  Future<List<FocusSession>> forUser(
    String userId, {
    Set<SessionStatus>? statuses,
  }) async {
    final rows = await _database.sessions(
      userId: userId,
      statuses: statuses?.map((status) => status.name).toList(),
    );
    return [for (final row in rows) ?_tryFromRow(row)];
  }

  FocusSession? _tryFromRow(Map<String, Object?> row) {
    try {
      return _fromRow(row);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'session repository',
          context: ErrorDescription('while reading session ${row['id']}'),
        ),
      );
      return null;
    }
  }

  FocusSession _fromRow(Map<String, Object?> row) => FocusSession(
    id: row['id']! as String,
    userId: row['user_id']! as String,
    deviceId: row['device_id']! as String,
    durationMinutes: row['duration_minutes']! as int,
    startedAt: row['started_at']! as int,
    endsAt: row['ends_at']! as int,
    endedAt: row['ended_at'] as int?,
    status:
        SessionStatus.tryParse(row['status']! as String) ??
        (throw FormatException('unknown status', row['status'])),
    endReason: SessionEndReason.tryParse(row['end_reason'] as String?),
    selectedPackages: _packages(row['selected_packages']! as String),
    appCount: row['app_count']! as int,
    synced: (row['synced']! as int) == 1,
    updatedAt: row['updated_at']! as int,
  );

  Map<String, Object?> _toRow(FocusSession session) => {
    'id': session.id,
    'user_id': session.userId,
    'device_id': session.deviceId,
    'duration_minutes': session.durationMinutes,
    'started_at': session.startedAt,
    'ends_at': session.endsAt,
    'ended_at': session.endedAt,
    'status': session.status.name,
    'end_reason': session.endReason?.value,
    'selected_packages': jsonEncode(session.selectedPackages),
    'app_count': session.appCount,
    'synced': session.synced ? 1 : 0,
    'updated_at': session.updatedAt,
  };

  List<String> _packages(String encoded) =>
      List<String>.from(jsonDecode(encoded) as List<Object?>);
}
