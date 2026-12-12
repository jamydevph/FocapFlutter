import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/permissions/accessibility_status.dart';
import 'package:focapflutter/data/repositories/account_deletion_repository.dart';
import 'package:focapflutter/data/repositories/account_deletion_repository_provider.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';
import 'package:focapflutter/data/repositories/auth_repository_provider.dart';
import 'package:focapflutter/data/repositories/logout_repository.dart';
import 'package:focapflutter/data/repositories/logout_repository_provider.dart';
import 'package:focapflutter/data/repositories/privacy_policy_repository_provider.dart';

enum LogoutResult { loggedOut, sessionRunning, offline, saveFailed, failed }

class SettingsViewModel extends Notifier<bool> {
  @override
  bool build() => false;

  bool get loggingOut => state;

  Future<LogoutResult?> logOut() async {
    if (state) return null;
    state = true;
    final keepAlive = ref.keepAlive();
    LogoutResult result;
    try {
      result = switch (await ref.read(logoutRepositoryProvider).logOut()) {
        LogoutOutcome.loggedOut => LogoutResult.loggedOut,
        LogoutOutcome.sessionRunning => LogoutResult.sessionRunning,
        LogoutOutcome.offline => LogoutResult.offline,
        LogoutOutcome.saveFailed => LogoutResult.saveFailed,
        LogoutOutcome.failed => LogoutResult.failed,
      };
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'settings',
          context: ErrorDescription('while logging out'),
        ),
      );
      result = LogoutResult.failed;
    }
    if (ref.mounted) state = false;
    keepAlive.close();
    return result;
  }

  Future<bool> openPrivacyPolicy() =>
      ref.read(privacyPolicyRepositoryProvider).open();
}

@immutable
class AccountCard {
  const AccountCard({required this.title, required this.subtitle});

  final String title;
  final String? subtitle;

  String get initial {
    final trimmed = title.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }
}

final accountCardProvider = Provider.autoDispose<AccountCard>((ref) {
  final names = ref.watch(savedNamesProvider).value;
  final email = ref.watch(authRepositoryProvider).currentUser?.email;
  final fullName = [
    names?.firstName,
    names?.lastName,
  ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
  if (fullName.isEmpty) {
    return AccountCard(
      title: email == null || email.isEmpty ? 'Your account' : email,
      subtitle: null,
    );
  }
  return AccountCard(title: fullName, subtitle: email);
});

class EndSoundNotifier extends Notifier<bool> {
  @override
  bool build() {
    final cleared = ref
        .watch(accountRepositoryProvider)
        .cleared
        .listen((_) => state = true);
    ref.onDispose(cleared.cancel);
    return ref.read(preferencesServiceProvider).endSound;
  }

  Future<void> set(bool value) async {
    state = value;
    try {
      await ref.read(preferencesServiceProvider).setEndSound(value);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'settings',
          context: ErrorDescription('while saving the session-end sound'),
        ),
      );
    }
  }
}

final endSoundProvider = NotifierProvider<EndSoundNotifier, bool>(
  EndSoundNotifier.new,
);

@immutable
class AlarmAccess {
  const AlarmAccess({required this.notificationsOn, required this.exactTiming});

  final bool notificationsOn;
  final bool exactTiming;
}

class AlarmAccessNotifier extends Notifier<AlarmAccess?> {
  var _version = 0;

  @override
  AlarmAccess? build() {
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(refresh()),
    );
    ref.onDispose(lifecycle.dispose);
    unawaited(refresh());
    return null;
  }

  Future<void> refresh() async {
    final version = ++_version;
    final permissions = ref.read(permissionRepositoryProvider);
    final notificationsOn = await permissions.areNotificationsEnabled();
    final exactTiming = await permissions.canScheduleExactAlarms();
    if (!ref.mounted || version != _version) return;
    state = AlarmAccess(
      notificationsOn: notificationsOn,
      exactTiming: exactTiming,
    );
  }

  Future<bool> openNotificationSettings() =>
      ref.read(permissionRepositoryProvider).openNotificationSettings();

  Future<bool> openExactAlarmSettings() =>
      ref.read(permissionRepositoryProvider).openExactAlarmSettings();
}

final alarmAccessProvider =
    NotifierProvider.autoDispose<AlarmAccessNotifier, AlarmAccess?>(
      AlarmAccessNotifier.new,
    );

class DeleteAccountViewModel extends Notifier<bool> {
  @override
  bool build() => false;

  bool get deleting => state;

  Future<DeleteCheck> check() async {
    state = true;
    final keepAlive = ref.keepAlive();
    DeleteCheck result;
    try {
      result = await ref.read(accountDeletionRepositoryProvider).check();
    } on Object catch (error, stack) {
      _report(error, stack, 'checking before deletion');
      result = DeleteCheck.offline;
    }
    if (ref.mounted) state = false;
    keepAlive.close();
    return result;
  }

  Future<DeleteOutcome?> delete(String password) async {
    if (state) return null;
    state = true;
    final keepAlive = ref.keepAlive();
    DeleteOutcome result;
    try {
      result = await ref
          .read(accountDeletionRepositoryProvider)
          .delete(password);
    } on Object catch (error, stack) {
      _report(error, stack, 'deleting the account');
      result = DeleteOutcome.failed;
    }
    if (ref.mounted) state = false;
    keepAlive.close();
    return result;
  }

  void _report(Object error, StackTrace stack, String action) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'settings',
          context: ErrorDescription('while $action'),
        ),
      );
}

final deleteAccountViewModelProvider =
    NotifierProvider.autoDispose<DeleteAccountViewModel, bool>(
      DeleteAccountViewModel.new,
    );

final settingsViewModelProvider =
    NotifierProvider.autoDispose<SettingsViewModel, bool>(
      SettingsViewModel.new,
    );
