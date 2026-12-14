import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:focapflutter/data/models/focus_session.dart';
import 'package:focapflutter/data/models/session_status.dart';
import 'package:focapflutter/data/repositories/session_repository.dart';
import 'package:focapflutter/data/repositories/sync_debug_switches.dart';
import 'package:focapflutter/data/services/firestore_service.dart';
import 'package:focapflutter/data/services/local_database.dart';

enum SyncPush { uploaded, nothingToUpload, offline, signedOut, failed }

enum SyncPull { pulled, alreadyPulled, offline, signedOut, failed }

class SyncRepository {
  SyncRepository({
    required this._sessions,
    required this._firestore,
    required this._database,
    required this._debugSwitches,
    required this._currentUid,
    int Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  static const historyPulledKey = 'history_pulled';
  static const debugFailureCode = 'debug-failure';

  static const _offlineCodes = {
    FirestoreServiceException.timeout,
    'unavailable',
    'deadline-exceeded',
  };

  final SessionRepository _sessions;
  final FirestoreService _firestore;
  final LocalDatabase _database;
  final SyncDebugSwitches _debugSwitches;
  final String? Function() _currentUid;
  final int Function() _clock;

  SyncPush? lastPush;
  SyncPull? lastPull;
  Future<void> _tail = Future.value();
  Future<SyncPush>? _waitingPush;
  Future<SyncPull>? _waitingPull;

  bool historyPulled(String uid) => _database.meta(historyPulledKey) == uid;

  Future<T> runExclusive<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<SyncPush> push() {
    final waiting = _waitingPush;
    if (waiting != null) return waiting;
    final next = runExclusive(() async {
      _waitingPush = null;
      SyncPush result;
      try {
        result = await _push();
      } on Object catch (error, stack) {
        _report(error, stack, 'pushing sessions');
        result = SyncPush.failed;
      }
      lastPush = result;
      return result;
    });
    _waitingPush = next;
    return next;
  }

  Future<SyncPull> pull() {
    final waiting = _waitingPull;
    if (waiting != null) return waiting;
    final next = runExclusive(() async {
      _waitingPull = null;
      SyncPull result;
      try {
        result = await _pull();
      } on Object catch (error, stack) {
        _report(error, stack, 'pulling sessions');
        result = SyncPull.failed;
      }
      lastPull = result;
      return result;
    });
    _waitingPull = next;
    return next;
  }

  Future<SyncPush> _push() async {
    final uid = _currentUid();
    if (uid == null) return SyncPush.signedOut;
    final pending = await _sessions.unsynced(uid);
    if (pending.isEmpty) return SyncPush.nothingToUpload;
    if (!await _firestore.isOnline()) return SyncPush.offline;

    var allSettled = true;
    for (final session in pending) {
      if (_currentUid() != uid) return SyncPush.signedOut;
      var creating = false;
      try {
        if (_debugSwitches.pushFails) {
          throw const FirestoreServiceException(debugFailureCode);
        }
        if (!await _firestore.sessionExists(uid, session.id)) {
          creating = true;
          await _firestore.createSession(uid, session.id, _doc(session));
        }
      } on FirestoreServiceException catch (error, stack) {
        if (_currentUid() != uid) return SyncPush.signedOut;
        if (_offlineCodes.contains(error.code)) return SyncPush.offline;
        _report(error, stack, 'uploading session ${session.id}');
        if (error.code == 'unauthenticated') return SyncPush.failed;
        if (creating && error.code == FirestoreService.permissionDenied) {
          if (await _existsAfterRefusal(uid, session.id)) {
            await _sessions.markSynced(session.id);
          } else {
            await _sessions.markSyncRejected(session.id);
          }
        } else {
          allSettled = false;
        }
        continue;
      }
      if (_currentUid() != uid) return SyncPush.signedOut;
      await _sessions.markSynced(session.id);
    }
    return allSettled ? SyncPush.uploaded : SyncPush.failed;
  }

  Future<SyncPull> _pull() async {
    final uid = _currentUid();
    if (uid == null) return SyncPull.signedOut;
    if (historyPulled(uid)) return SyncPull.alreadyPulled;
    final List<({String id, Map<String, Object?> data})> docs;
    try {
      if (_debugSwitches.pullFails) {
        throw const FirestoreServiceException(debugFailureCode);
      }
      docs = await _firestore.sessions(uid);
    } on FirestoreServiceException catch (error, stack) {
      if (_currentUid() != uid) return SyncPull.signedOut;
      if (_offlineCodes.contains(error.code)) return SyncPull.offline;
      _report(error, stack, 'reading the session history');
      return SyncPull.failed;
    }
    if (_currentUid() != uid) return SyncPull.signedOut;
    final now = _clock();
    final restored = [
      for (final doc in docs) ?_restored(uid, doc.id, doc.data, now),
    ];
    await _sessions.restore(restored, stillWanted: () => _currentUid() == uid);
    if (_currentUid() != uid) return SyncPull.signedOut;
    await _database.setMeta({historyPulledKey: uid});
    _sessions.notifyChanged();
    return SyncPull.pulled;
  }

  FocusSession? _restored(
    String uid,
    String id,
    Map<String, Object?> data,
    int now,
  ) {
    final status = data['status'];
    final parsedStatus = status is String
        ? SessionStatus.tryParse(status)
        : null;
    final deviceId = data['deviceId'];
    final durationMinutes = data['durationMinutes'];
    final startedAt = data['startedAt'];
    final endsAt = data['endsAt'];
    final endedAt = data['endedAt'];
    final appCount = data['appCount'];
    final endReason = data['endReason'];
    if (parsedStatus == null ||
        !parsedStatus.isFinished ||
        deviceId is! String ||
        durationMinutes is! int ||
        startedAt is! int ||
        endsAt is! int ||
        endedAt is! int ||
        appCount is! int) {
      _report(
        FormatException('unreadable session document', id),
        StackTrace.current,
        'restoring session $id',
      );
      return null;
    }
    return FocusSession(
      id: id,
      userId: uid,
      deviceId: deviceId,
      durationMinutes: durationMinutes,
      startedAt: startedAt,
      endsAt: endsAt,
      endedAt: endedAt,
      status: parsedStatus,
      endReason: SessionEndReason.tryParse(
        endReason is String ? endReason : null,
      ),
      selectedPackages: const [],
      appCount: appCount,
      synced: true,
      updatedAt: now,
    );
  }

  Future<bool> _existsAfterRefusal(String uid, String id) async {
    try {
      return await _firestore.sessionExists(uid, id);
    } on FirestoreServiceException {
      return false;
    }
  }

  Map<String, Object?> _doc(FocusSession session) => {
    'deviceId': session.deviceId,
    'durationMinutes': session.durationMinutes,
    'startedAt': session.startedAt,
    'endsAt': session.endsAt,
    'endedAt': session.endedAt,
    'status': session.status.name,
    'endReason': session.endReason?.value,
    'appCount': session.appCount,
    'createdAt': _clock(),
  };

  void _report(Object error, StackTrace stack, String action) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'sync repository',
          context: ErrorDescription('while $action'),
        ),
      );
}
