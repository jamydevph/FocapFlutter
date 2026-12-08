import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final cleared = ref
        .watch(accountRepositoryProvider)
        .cleared
        .listen((_) => state = ThemeMode.system);
    ref.onDispose(cleared.cancel);
    return ref.read(preferencesServiceProvider).themeMode;
  }

  void set(ThemeMode mode) {
    state = mode;
    unawaited(_save(mode));
  }

  Future<void> _save(ThemeMode mode) async {
    try {
      await ref.read(preferencesServiceProvider).setThemeMode(mode);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'theme',
          context: ErrorDescription('while saving the theme'),
        ),
      );
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
