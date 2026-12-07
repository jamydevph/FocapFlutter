import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';
import 'package:focapflutter/data/repositories/auth_repository_provider.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';
import 'package:focapflutter/data/repositories/logout_repository.dart';
import 'package:focapflutter/data/repositories/sync_repository_provider.dart';

final logoutRepositoryProvider = Provider<LogoutRepository>(
  (ref) => LogoutRepository(
    auth: ref.watch(authServiceProvider),
    firestore: ref.watch(firestoreServiceProvider),
    sessions: ref.watch(sessionRepositoryProvider),
    sync: ref.watch(syncRepositoryProvider),
    account: ref.watch(accountRepositoryProvider),
  ),
);
