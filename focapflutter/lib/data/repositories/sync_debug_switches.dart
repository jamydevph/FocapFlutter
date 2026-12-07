import 'package:flutter/foundation.dart';

class SyncDebugSwitches {
  final failHistoryPull = ValueNotifier<bool>(false);
  final failSyncPushes = ValueNotifier<bool>(false);

  bool get pullFails => kDebugMode && failHistoryPull.value;

  bool get pushFails => kDebugMode && failSyncPushes.value;

  void dispose() {
    failHistoryPull.dispose();
    failSyncPushes.dispose();
  }
}
