import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:focapflutter/data/models/focus_session.dart';
import 'package:focapflutter/data/repositories/session_repository.dart';
import 'package:focapflutter/data/services/firestore_service.dart';

enum SyncPush { uploaded, nothingToUpload, offline, signedOut, failed }

class SyncRepository {
  SyncRepository({
    required this._sessions,
    required this._firestore,
    required this._currentUid,
    int Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  static const _offlineCodes = {
    FirestoreServiceException.timeout,
    'unavailable',
    'deadline-exceeded',
  };

  final SessionRepository _sessions;
  final FirestoreService _firestore;
  final String? Function() _currentUid;
  final int Function() _clock;

  SyncPush? lastPush;
  Future<SyncPush> _queue = Future.value(SyncPush.nothingToUpload);
  Future<SyncPush>? _waiting;

  Future<SyncPush> push() {
    final waiting = _waiting;
    if (waiting != null) return waiting;
    final next = _queue.then((_) async {
      _waiting = null;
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
    _waiting = next;
    _queue = next;
    return next;
  }

  Future<SyncPush> _push() async {
    final uid = _currentUid();
    if (uid == null) return SyncPush.signedOut;
    final pending = await _sessions.unsynced(uid);
    if (pending.isEmpty) return SyncPush.nothingToUpload;
    if (!await _firestore.isOnline()) return SyncPush.offline;

    for (final session in pending) {
      if (_currentUid() != uid) return SyncPush.signedOut;
      var creating = false;
      try {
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
        }
        continue;
      }
      if (_currentUid() != uid) return SyncPush.signedOut;
      await _sessions.markSynced(session.id);
    }
    return SyncPush.uploaded;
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
