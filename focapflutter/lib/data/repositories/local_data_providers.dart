import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/repositories/app_selection_repository.dart';
import 'package:focapflutter/data/repositories/installed_apps_repository.dart';
import 'package:focapflutter/data/repositories/session_repository.dart';
import 'package:focapflutter/data/repositories/start_debug_switches.dart';
import 'package:focapflutter/data/services/blocker/blocker_platform_provider.dart';
import 'package:focapflutter/data/services/local_database.dart';

final localDatabaseProvider = Provider<LocalDatabase>(
  (ref) => throw UnimplementedError(
    'localDatabaseProvider is overridden in main() once it is open',
  ),
);

final appSelectionRepositoryProvider = Provider<AppSelectionRepository>((ref) {
  final repository = AppSelectionRepository(ref.watch(localDatabaseProvider));
  ref.onDispose(repository.dispose);
  return repository;
});

final startDebugSwitchesProvider = Provider<StartDebugSwitches>((ref) {
  final switches = StartDebugSwitches();
  ref.onDispose(switches.dispose);
  return switches;
});

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  final repository = SessionRepository(
    ref.watch(localDatabaseProvider),
    blocker: ref.watch(blockerPlatformProvider),
    debugSwitches: ref.watch(startDebugSwitchesProvider),
  );
  ref.onDispose(repository.dispose);
  return repository;
});

final installedAppsRepositoryProvider = Provider<InstalledAppsRepository>(
  (ref) => InstalledAppsRepository(ref.watch(blockerPlatformProvider)),
);
