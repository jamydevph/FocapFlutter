import 'package:focapflutter/data/models/app_info.dart';
import 'package:focapflutter/data/services/blocker/blocker_platform.dart';

class InstalledAppsRepository {
  InstalledAppsRepository(this._blocker);

  final BlockerPlatform _blocker;

  static const freshFor = Duration(minutes: 1);

  List<AppInfo>? _cached;
  DateTime? _loadedAt;

  List<AppInfo>? get cached => _cached;

  bool get isFresh =>
      _loadedAt != null && DateTime.now().difference(_loadedAt!) < freshFor;

  Future<List<AppInfo>> load() async {
    final apps = await _blocker.getInstalledApps();
    _cached = List.unmodifiable(apps);
    _loadedAt = DateTime.now();
    return _cached!;
  }
}
