import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/permissions/accessibility_status.dart';
import 'package:focapflutter/core/session/active_session.dart';
import 'package:focapflutter/core/theme/theme_mode_provider.dart';
import 'package:focapflutter/data/models/app_info.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';
import 'package:focapflutter/data/repositories/auth_repository_provider.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';
import 'package:focapflutter/data/repositories/session_repository.dart';
import 'package:focapflutter/domain/session_rules.dart';

String greetingFor(DateTime time, String name) {
  final part = switch (time.hour) {
    < 12 => 'morning',
    < 18 => 'afternoon',
    _ => 'evening',
  };
  return 'Good $part, $name';
}

String? _firstName(Ref ref) {
  final saved = ref.watch(savedNamesProvider).value?.firstName?.trim();
  if (saved != null && saved.isNotEmpty) return saved;
  final fallback = ref
      .watch(authRepositoryProvider)
      .currentUser
      ?.displayName
      ?.trim();
  return fallback == null || fallback.isEmpty ? null : fallback;
}

final dashboardGreetingProvider = Provider.autoDispose<String?>((ref) {
  final name = _firstName(ref);
  return name == null ? null : greetingFor(DateTime.now(), name);
});

final dashboardInitialProvider = Provider.autoDispose<String>((ref) {
  final source =
      _firstName(ref) ?? ref.watch(authRepositoryProvider).currentUser?.email;
  final letter = source?.trim().characters.firstOrNull;
  return letter == null ? '?' : letter.toUpperCase();
});

abstract final class FocusDurations {
  static const presets = [15, 30, 45, 60, 90, 120];
  static const initial = 30;
  static const step = 5;
  static const sheetMin = SessionRules.minDurationMinutes;
  static const max = SessionRules.maxDurationMinutes;

  static int get min => kDebugMode
      ? SessionRules.debugMinDurationMinutes
      : SessionRules.minDurationMinutes;

  static String chipLabel(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '${minutes}m';
    if (rest == 0) return '${hours}h';
    return '${hours}h $rest';
  }

  static String clock(int minutes) {
    final hours = minutes ~/ 60;
    final rest = (minutes % 60).toString().padLeft(2, '0');
    return hours == 0 ? '$rest:00' : '$hours:$rest:00';
  }

  static String spoken(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    final hourText = hours == 1 ? '1 hour' : '$hours hours';
    if (hours == 0) return '$rest min';
    if (rest == 0) return hourText;
    return '$hourText $rest min';
  }
}

class SelectedDuration extends Notifier<int> {
  @override
  int build() => FocusDurations.initial;

  void select(int minutes) =>
      state = minutes.clamp(FocusDurations.min, FocusDurations.max);
}

final selectedDurationProvider = NotifierProvider<SelectedDuration, int>(
  SelectedDuration.new,
);

@immutable
class BlockedAppsSummary {
  const BlockedAppsSummary({
    this.count = 0,
    this.badges = const [],
    this.messengerStaysOpen = false,
  });

  static const messengerPackage = 'com.facebook.orca';

  final int count;
  final List<AppInfo> badges;
  final bool messengerStaysOpen;
}

class BlockedAppsViewModel extends AsyncNotifier<BlockedAppsSummary> {
  static const _badgeCount = 3;

  @override
  Future<BlockedAppsSummary> build() async {
    final selections = ref.read(appSelectionRepositoryProvider);
    final subscription = selections.changes.listen((_) => ref.invalidateSelf());
    ref.onDispose(subscription.cancel);
    final blocked = await selections.blockedPackages();
    final installedRepository = ref.read(installedAppsRepositoryProvider);
    final cached = installedRepository.cached;
    final apps = cached ?? await _loadApps();
    if (cached != null && !installedRepository.isFresh) {
      unawaited(_refreshApps());
    }
    return _summarize(blocked, apps);
  }

  Future<List<AppInfo>> _loadApps() async {
    try {
      return await ref.read(installedAppsRepositoryProvider).load();
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'dashboard',
          context: ErrorDescription('while loading app icons'),
        ),
      );
      return const [];
    }
  }

  Future<void> _refreshApps() async {
    final apps = await _loadApps();
    if (!ref.mounted || apps.isEmpty) return;
    final blocked = await ref
        .read(appSelectionRepositoryProvider)
        .blockedPackages();
    if (!ref.mounted) return;
    state = AsyncData(_summarize(blocked, apps));
  }

  BlockedAppsSummary _summarize(Set<String> blocked, List<AppInfo> apps) {
    final installed = {for (final app in apps) app.packageName: app};
    final picked = apps.isEmpty
        ? blocked
        : blocked.where(installed.containsKey).toSet();
    return BlockedAppsSummary(
      count: picked.length,
      badges: [
        for (final app in apps)
          if (picked.contains(app.packageName)) app,
      ].take(_badgeCount).toList(),
      messengerStaysOpen:
          installed.containsKey(BlockedAppsSummary.messengerPackage) &&
          !picked.contains(BlockedAppsSummary.messengerPackage),
    );
  }

  void refresh() => ref.invalidateSelf();
}

final blockedAppsProvider =
    AsyncNotifierProvider.autoDispose<BlockedAppsViewModel, BlockedAppsSummary>(
      BlockedAppsViewModel.new,
    );

@immutable
class StartFocusState {
  const StartFocusState({this.starting = false, this.failureMessage});

  final bool starting;
  final String? failureMessage;
}

class StartFocusViewModel extends Notifier<StartFocusState> {
  static const failedMessage = 'Couldn’t start the session. Try again.';
  static const signedOutMessage = 'Sign in again to start a session.';
  static const noAppsMessage = 'Pick at least one app first.';

  @override
  StartFocusState build() => const StartFocusState();

  void clearFailure() {
    if (state.failureMessage != null) state = const StartFocusState();
  }

  Future<StartOutcome?> start() async {
    if (state.starting) return null;
    state = const StartFocusState(starting: true);
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return _fail(signedOutMessage);
    final sessions = ref.read(sessionRepositoryProvider);
    final minutes = ref.read(selectedDurationProvider);
    final themeMode = ref.read(themeModeProvider);
    try {
      final packages = await ref
          .read(appSelectionRepositoryProvider)
          .blockedPackages();
      if (!ref.mounted) return null;
      if (packages.isEmpty) return _fail(noAppsMessage);
      final result = await sessions.start(
        userId: user.uid,
        durationMinutes: minutes,
        packages: packages.toList()..sort(),
        themeMode: themeMode,
        endSoundOn: ref.read(preferencesServiceProvider).endSound,
      );
      if (!ref.mounted) return result.outcome;
      if (result.outcome == StartOutcome.refused) {
        await ref.read(accessibilityEnabledProvider.notifier).refresh();
        if (!ref.mounted) return result.outcome;
      }
      if (result.outcome == StartOutcome.failed) {
        _fail(failedMessage);
        return result.outcome;
      }
      if (result.outcome == StartOutcome.started) {
        ref.invalidate(activeSessionProvider);
      }
      state = const StartFocusState();
      return result.outcome;
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'dashboard',
          context: ErrorDescription('while starting a session'),
        ),
      );
      return _fail(failedMessage);
    }
  }

  StartOutcome? _fail(String message) {
    if (ref.mounted) state = StartFocusState(failureMessage: message);
    return null;
  }
}

final startFocusProvider =
    NotifierProvider.autoDispose<StartFocusViewModel, StartFocusState>(
      StartFocusViewModel.new,
    );
