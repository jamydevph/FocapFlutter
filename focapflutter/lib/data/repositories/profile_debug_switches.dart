import 'package:flutter/foundation.dart';

class ProfileDebugSwitches {
  final holdProfileSaves = ValueNotifier<bool>(false);

  bool get holdsSaves => kDebugMode && holdProfileSaves.value;

  void dispose() => holdProfileSaves.dispose();
}
