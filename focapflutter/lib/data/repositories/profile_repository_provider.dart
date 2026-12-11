import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';
import 'package:focapflutter/data/repositories/auth_repository_provider.dart';
import 'package:focapflutter/data/repositories/profile_debug_switches.dart';
import 'package:focapflutter/data/repositories/profile_repository.dart';

final profileDebugSwitchesProvider = Provider<ProfileDebugSwitches>((ref) {
  final switches = ProfileDebugSwitches();
  ref.onDispose(switches.dispose);
  return switches;
});

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(
    auth: ref.watch(authServiceProvider),
    firestore: ref.watch(firestoreServiceProvider),
    account: ref.watch(accountRepositoryProvider),
    debugSwitches: ref.watch(profileDebugSwitchesProvider),
  ),
);

class NameRequired extends Notifier<bool> {
  var _released = false;

  @override
  bool build() {
    final account = ref.watch(accountRepositoryProvider);
    final subscription = account.nameRequiredChanges.listen((required) {
      if (!required) _released = false;
      state = required && !_released;
    });
    ref.onDispose(subscription.cancel);
    return account.nameRequired && !_released;
  }

  void releaseForThisRun() {
    _released = true;
    state = false;
  }
}

final nameRequiredProvider = NotifierProvider<NameRequired, bool>(
  NameRequired.new,
);
