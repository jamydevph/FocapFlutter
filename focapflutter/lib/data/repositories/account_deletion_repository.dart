import 'package:flutter/foundation.dart';
import 'package:focapflutter/data/repositories/account_repository.dart';
import 'package:focapflutter/data/repositories/session_repository.dart';
import 'package:focapflutter/data/repositories/sync_repository.dart';
import 'package:focapflutter/data/services/auth_service.dart';
import 'package:focapflutter/data/services/firestore_service.dart';

enum DeleteCheck { allowed, sessionRunning, offline, signedOut }

enum DeleteOutcome {
  deleted,
  sessionRunning,
  offline,
  wrongPassword,
  tooManyAttempts,
  failed,
}

class AccountDeletionRepository {
  AccountDeletionRepository({
    required this._auth,
    required this._firestore,
    required this._sessions,
    required this._sync,
    required this._account,
  });

  static const _wrongPasswordCodes = {
    'invalid-credential',
    'invalid-login-credentials',
    'wrong-password',
    'user-mismatch',
  };
  static const _offlineCodes = {
    AuthServiceException.timeout,
    'network-request-failed',
    'unavailable',
    'deadline-exceeded',
  };

  final AuthService _auth;
  final FirestoreService _firestore;
  final SessionRepository _sessions;
  final SyncRepository _sync;
  final AccountRepository _account;

  Future<DeleteCheck> check() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return DeleteCheck.signedOut;
    if (await _sessionRunning(uid)) return DeleteCheck.sessionRunning;
    if (!await _firestore.isOnline()) return DeleteCheck.offline;
    return DeleteCheck.allowed;
  }

  Future<DeleteOutcome> delete(String password) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return DeleteOutcome.deleted;
    if (await _sessionRunning(uid)) return DeleteOutcome.sessionRunning;
    if (!await _firestore.isOnline()) return DeleteOutcome.offline;
    return _account.holdSync(
      () => _sync.runExclusive(() => _deleteHeld(uid, password)),
    );
  }

  Future<DeleteOutcome> _deleteHeld(String uid, String password) async {
    if (_auth.currentUser?.uid != uid) return DeleteOutcome.deleted;
    if (await _sessionRunning(uid)) return DeleteOutcome.sessionRunning;
    try {
      await _auth.reauthenticate(password);
    } on AuthServiceException catch (error, stack) {
      if (_wrongPasswordCodes.contains(error.code)) {
        return DeleteOutcome.wrongPassword;
      }
      if (error.code == 'too-many-requests') {
        return DeleteOutcome.tooManyAttempts;
      }
      return _failure(error, stack, 'signing in again');
    }
    try {
      await _firestore.deleteUserData(uid);
    } on FirestoreServiceException catch (error, stack) {
      return _failure(error, stack, 'deleting the Firestore data');
    }
    try {
      await _auth.deleteCurrentUser();
    } on AuthServiceException catch (error, stack) {
      if (_auth.currentUser?.uid == uid) {
        return _failure(error, stack, 'deleting the Auth user');
      }
      _report(error, stack, 'deleting the Auth user');
    }
    try {
      await _account.clearHeldLocalData();
    } on Object catch (error, stack) {
      _report(error, stack, 'clearing the phone after deletion');
    }
    return DeleteOutcome.deleted;
  }

  DeleteOutcome _failure(Object error, StackTrace stack, String action) {
    final code = switch (error) {
      AuthServiceException(:final code) => code,
      FirestoreServiceException(:final code) => code,
      _ => null,
    };
    if (_offlineCodes.contains(code)) return DeleteOutcome.offline;
    _report(error, stack, action);
    return DeleteOutcome.failed;
  }

  Future<bool> _sessionRunning(String uid) async =>
      await _sessions.reconcile(uid) != null ||
      await _sessions.nativeSessionEndsAt() != null;

  void _report(Object error, StackTrace stack, String action) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'account deletion repository',
          context: ErrorDescription('while $action'),
        ),
      );
}
