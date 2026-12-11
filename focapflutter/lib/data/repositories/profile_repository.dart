import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:focapflutter/data/repositories/account_repository.dart';
import 'package:focapflutter/data/repositories/profile_debug_switches.dart';
import 'package:focapflutter/data/services/auth_service.dart';
import 'package:focapflutter/data/services/firestore_service.dart';

enum ProfileSaveOutcome {
  saved,
  linkSent,
  offline,
  timedOut,
  wrongPassword,
  tooManyAttempts,
  emailInUse,
  invalidEmail,
  linkFailed,
  signedOut,
  failed,
}

class ProfileRepository {
  ProfileRepository({
    required this._auth,
    required this._firestore,
    required this._account,
    required this._debugSwitches,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const _wrongPasswordCodes = {
    'invalid-credential',
    'invalid-login-credentials',
    'wrong-password',
    'user-mismatch',
  };
  static const _tooManyCodes = {'too-many-requests'};
  static const _lostSessionCodes = {
    'user-not-found',
    'user-disabled',
    'user-token-expired',
    AuthServiceException.missingUser,
  };
  static const _offlineCodes = {
    'network-request-failed',
    'unavailable',
    'deadline-exceeded',
  };
  static const _timeoutCodes = {AuthServiceException.timeout};

  final AuthService _auth;
  final FirestoreService _firestore;
  final AccountRepository _account;
  final ProfileDebugSwitches _debugSwitches;
  final DateTime Function() _clock;

  String? get currentEmail => _auth.currentUser?.email;

  Future<bool> isOnline() => _firestore.isOnline();

  Future<ProfileSaveOutcome> save({
    required String firstName,
    required String lastName,
    String? newEmail,
    String? password,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return ProfileSaveOutcome.signedOut;
    if (!await _firestore.isOnline()) return ProfileSaveOutcome.offline;
    return _account.holdSync(
      () => _saveHeld(
        uid,
        SavedNames(firstName: firstName, lastName: lastName),
        newEmail: newEmail,
        password: password,
      ),
    );
  }

  Future<ProfileSaveOutcome> _saveHeld(
    String uid,
    SavedNames names, {
    String? newEmail,
    String? password,
  }) async {
    if (_auth.currentUser?.uid != uid) return ProfileSaveOutcome.signedOut;
    if (newEmail != null) {
      try {
        await _auth.reauthenticate(password ?? '');
      } on AuthServiceException catch (error, stack) {
        return _signInFailure(error, stack);
      }
    }

    try {
      await _writeProfile(uid, names);
    } on TimeoutException {
      return ProfileSaveOutcome.timedOut;
    } on FirestoreServiceException catch (error, stack) {
      return _writeFailure(error, stack);
    }

    if (_auth.currentUser?.uid != uid) return ProfileSaveOutcome.signedOut;
    try {
      await _auth.updateDisplayName('${names.firstName} ${names.lastName}');
    } on AuthServiceException catch (error, stack) {
      _report(error, stack, 'saving the display name');
    }
    await _account.saveEditedNames(names);

    if (newEmail == null) return ProfileSaveOutcome.saved;
    try {
      await _auth.sendEmailChangeLink(newEmail);
    } on AuthServiceException catch (error, stack) {
      return switch (error.code) {
        'email-already-in-use' => ProfileSaveOutcome.emailInUse,
        'invalid-email' ||
        'invalid-new-email' => ProfileSaveOutcome.invalidEmail,
        _ => _linkFailure(error, stack),
      };
    }
    return ProfileSaveOutcome.linkSent;
  }

  Future<void> _writeProfile(String uid, SavedNames names) async {
    final existing = await _firestore.readUser(uid);
    final now = _clock().millisecondsSinceEpoch;
    final data = <String, Object?>{
      'firstName': names.firstName,
      'lastName': names.lastName,
      'updatedAt': now,
      if (existing?['email'] is! String)
        'email': _auth.currentUser?.email ?? '',
      if (existing?['createdAt'] is! int) 'createdAt': now,
    };
    if (_debugSwitches.holdsSaves) {
      await Completer<void>().future.timeout(FirestoreService.requestTimeout);
    }
    await _firestore.mergeUser(uid, data);
  }

  ProfileSaveOutcome _signInFailure(
    AuthServiceException error,
    StackTrace stack,
  ) {
    if (_wrongPasswordCodes.contains(error.code)) {
      return ProfileSaveOutcome.wrongPassword;
    }
    if (_tooManyCodes.contains(error.code)) {
      return ProfileSaveOutcome.tooManyAttempts;
    }
    if (_lostSessionCodes.contains(error.code)) {
      return ProfileSaveOutcome.signedOut;
    }
    if (_offlineCodes.contains(error.code)) return ProfileSaveOutcome.offline;
    if (_timeoutCodes.contains(error.code)) return ProfileSaveOutcome.timedOut;
    _report(error, stack, 'confirming the password');
    return ProfileSaveOutcome.failed;
  }

  ProfileSaveOutcome _writeFailure(
    FirestoreServiceException error,
    StackTrace stack,
  ) {
    if (_timeoutCodes.contains(error.code)) return ProfileSaveOutcome.timedOut;
    if (_offlineCodes.contains(error.code)) return ProfileSaveOutcome.offline;
    _report(error, stack, 'saving the profile');
    return ProfileSaveOutcome.failed;
  }

  ProfileSaveOutcome _linkFailure(
    AuthServiceException error,
    StackTrace stack,
  ) {
    _report(error, stack, 'sending the email change link');
    return ProfileSaveOutcome.linkFailed;
  }

  void _report(Object error, StackTrace stack, String action) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'profile repository',
          context: ErrorDescription('while $action'),
        ),
      );
}
