import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focapflutter/app.dart';
import 'package:focapflutter/core/permissions/accessibility_status.dart';
import 'package:focapflutter/data/repositories/account_repository.dart';
import 'package:focapflutter/data/repositories/account_repository_provider.dart';
import 'package:focapflutter/data/repositories/local_data_providers.dart';
import 'package:focapflutter/data/repositories/permission_repository.dart';
import 'package:focapflutter/data/services/blocker/blocker_platform_provider.dart';
import 'package:focapflutter/data/services/firestore_service.dart';
import 'package:focapflutter/data/services/local_database.dart';
import 'package:focapflutter/data/services/preferences_service.dart';
import 'package:focapflutter/firebase_options.dart';
import 'package:focapflutter/ui/startup_error/storage_error_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirestoreService.configure();
  if (kDebugMode && _useFirebaseEmulator) await _connectEmulator();
  final preferences = await PreferencesService.open();
  final LocalDatabase database;
  try {
    database = await LocalDatabase.open();
  } on Object catch (error, stack) {
    _reportStartup(error, stack, 'opening the local database');
    runApp(const StorageErrorApp());
    return;
  }
  try {
    await AccountRepository.moveLegacyAccountValues(preferences, database);
  } on Object catch (error, stack) {
    _reportStartup(error, stack, 'moving saved account values');
  }
  final blocker = createBlockerPlatform();
  final accessibilityOn = await PermissionRepository(blocker)
      .isAccessibilityEnabled();
  runApp(
    ProviderScope(
      overrides: [
        blockerPlatformProvider.overrideWithValue(blocker),
        initialAccessibilityProvider.overrideWithValue(accessibilityOn),
        preferencesServiceProvider.overrideWithValue(preferences),
        localDatabaseProvider.overrideWithValue(database),
      ],
      child: const FocapApp(),
    ),
  );
}

const _useFirebaseEmulator = bool.fromEnvironment('FOCAP_EMULATOR');
const _emulatorHost = '10.0.2.2';

Future<void> _connectEmulator() async {
  await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
}

void _reportStartup(Object error, StackTrace stack, String action) =>
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'startup',
        context: ErrorDescription('while $action'),
      ),
    );
