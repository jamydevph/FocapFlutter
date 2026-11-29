import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/models/app_info.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';

final installedAppsByPackageProvider =
    FutureProvider.autoDispose<Map<String, AppInfo>>((ref) async {
      final repository = ref.read(installedAppsRepositoryProvider);
      try {
        final apps = repository.cached ?? await repository.load();
        return {for (final app in apps) app.packageName: app};
      } on Object catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'session',
            context: ErrorDescription('while loading app names and icons'),
          ),
        );
        return const {};
      }
    });

abstract final class SessionText {
  static const namedLimit = 3;

  static String countdown(Duration left) {
    final seconds = (left.inMilliseconds / 1000).ceil().clamp(0, 1 << 31);
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final rest = (seconds % 60).toString().padLeft(2, '0');
    if (hours == 0) return '$minutes:$rest';
    return '$hours:${minutes.toString().padLeft(2, '0')}:$rest';
  }

  static String spokenCountdown(Duration left) {
    final seconds = (left.inMilliseconds / 1000).ceil().clamp(0, 1 << 31);
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final rest = seconds % 60;
    return [
      if (hours > 0) hours == 1 ? '1 hour' : '$hours hours',
      if (minutes > 0) minutes == 1 ? '1 minute' : '$minutes minutes',
      if (rest > 0 || seconds == 0) rest == 1 ? '1 second' : '$rest seconds',
    ].join(' ');
  }

  static String appCount(int count) => count == 1 ? '1 app' : '$count apps';

  static String appNames(List<String> packages, Map<String, AppInfo> apps) {
    final names = [
      for (final package in packages) apps[package]?.label ?? package,
    ];
    if (names.isEmpty) return 'Your apps';
    if (names.length == 1) return names.first;
    if (names.length > namedLimit) {
      final shown = names.take(namedLimit - 1).join(', ');
      return '$shown and ${names.length - namedLimit + 1} more';
    }
    final head = names.sublist(0, names.length - 1).join(', ');
    return '$head and ${names.last}';
  }

  static String unlockSentence(
    List<String> packages,
    Map<String, AppInfo> apps,
  ) {
    final names = appNames(packages, apps);
    final verb = packages.length == 1 ? 'unlocks' : 'unlock';
    return '$names $verb now. It’s saved as cancelled.';
  }
}
