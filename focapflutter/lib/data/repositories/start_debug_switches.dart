import 'package:flutter/foundation.dart';

class StartDebugSwitches {
  final failNextStart = ValueNotifier<bool>(false);
  final refuseNextStart = ValueNotifier<bool>(false);

  bool takeFail() => _take(failNextStart);

  bool takeRefuse() => _take(refuseNextStart);

  bool _take(ValueNotifier<bool> flag) {
    if (!kDebugMode || !flag.value) return false;
    flag.value = false;
    return true;
  }

  void dispose() {
    failNextStart.dispose();
    refuseNextStart.dispose();
  }
}
