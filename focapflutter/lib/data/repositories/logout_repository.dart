import 'package:flutter/foundation.dart';
import 'package:focapflutter/data/repositories/account_repository.dart';
import 'package:focapflutter/data/repositories/session_repository.dart';
import 'package:focapflutter/data/repositories/sync_repository.dart';
import 'package:focapflutter/data/services/auth_service.dart';
import 'package:focapflutter/data/services/firestore_service.dart';

enum LogoutOutcome { loggedOut, sessionRunning, offline, saveFailed, failed }

class LogoutRepository {
  LogoutRepository({
    required this._auth,
    required this._firestore,
    required this._sessions,
    required this._sync,
    required this._account,
  });

  final AuthService _auth;
  final FirestoreService _firestore;
  final SessionRepository _sessions;
  final SyncRepository _sync;
  final AccountRepository _account;

  Future<LogoutOutcome> logOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return LogoutOutcome.loggedOut;
    if (await _sessionRunning(uid)) return LogoutOutcome.sessionRunning;
    if (!await _firestore.isOnline()) return LogoutOutcome.offline;
    final pushed = await _sync.push();
    if (pushed == SyncPush.offline) return LogoutOutcome.offline;
    return _sync.runExclusive(() async {
      if (_auth.currentUser?.uid != uid) return LogoutOutcome.loggedOut;
      if (await _sessionRunning(uid)) return LogoutOutcome.sessionRunning;
      if ((await _sessions.unsynced(uid)).isNotEmpty) {
        return LogoutOutcome.saveFailed;
      }
      try {
        await _account.clearLocalData();
      } on Object catch (error, stack) {
        _report(error, stack, 'clearing the phone');
        return LogoutOutcome.failed;
      }
      return await _signOut() ? LogoutOutcome.loggedOut : LogoutOutcome.failed;
    });
  }

  Future<bool> _sessionRunning(String uid) async =>
      await _sessions.reconcile(uid) != null ||
      await _sessions.nativeSessionEndsAt() != null;

  Future<bool> _signOut() async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await _auth.signOut();
        return true;
      } on Object catch (error, stack) {
        _report(error, stack, 'signing out');
      }
    }
    return false;
  }

  void _report(Object error, StackTrace stack, String action) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'logout repository',
          context: ErrorDescription('while $action'),
        ),
      );
}
