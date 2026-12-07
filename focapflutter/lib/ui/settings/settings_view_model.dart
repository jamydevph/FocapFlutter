import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/repositories/logout_repository.dart';
import 'package:focapflutter/data/repositories/logout_repository_provider.dart';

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
}

final settingsViewModelProvider =
    NotifierProvider.autoDispose<SettingsViewModel, bool>(
      SettingsViewModel.new,
    );
