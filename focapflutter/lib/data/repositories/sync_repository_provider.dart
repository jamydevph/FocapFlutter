import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';
import 'package:focapflutter/data/repositories/auth_repository_provider.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';
import 'package:focapflutter/data/repositories/sync_repository.dart';

final syncRepositoryProvider = Provider<SyncRepository>((ref) {
  final auth = ref.watch(authServiceProvider);
  return SyncRepository(
    sessions: ref.watch(sessionRepositoryProvider),
    firestore: ref.watch(firestoreServiceProvider),
    currentUid: () => auth.currentUser?.uid,
  );
});
