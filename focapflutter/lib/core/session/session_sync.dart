import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/core/router/app_redirect.dart';
import 'package:focapflutter/data/repositories/account_repository.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';
import 'package:focapflutter/data/repositories/auth_repository_provider.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';
import 'package:focapflutter/data/repositories/sync_repository_provider.dart';

final sessionSyncProvider = Provider<void>((ref) {
  if (!ref.watch(isSignedInProvider)) return;
  final auth = ref.watch(authRepositoryProvider);
  final account = ref.watch(accountRepositoryProvider);
  final sync = ref.watch(syncRepositoryProvider);
  final sessions = ref.watch(sessionRepositoryProvider);

  void pushAndPull() {
    unawaited(sync.push());
    final uid = auth.currentUser?.uid;
    if (uid != null && !sync.historyPulled(uid)) unawaited(sync.pull());
  }

  void pushIfSynced() {
    final uid = auth.currentUser?.uid;
    if (uid != null && account.hasSynced(uid)) pushAndPull();
  }

  void syncOrPush() {
    final user = auth.currentUser;
    if (user == null) return;
    if (account.lastSyncUid == user.uid &&
        account.lastSync == AccountSync.offline) {
      unawaited(account.completeSignIn(user));
      return;
    }
    pushIfSynced();
  }

  final results = account.results.listen((result) {
    if (result.sync == AccountSync.synced &&
        auth.currentUser?.uid == result.uid) {
      pushAndPull();
    }
  });
  final changes = sessions.changes.listen((_) => syncOrPush());
  final lifecycle = AppLifecycleListener(onResume: syncOrPush);
  ref.onDispose(() {
    results.cancel();
    changes.cancel();
    lifecycle.dispose();
  });
  pushIfSynced();
});
