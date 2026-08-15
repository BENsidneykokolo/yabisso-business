import 'dart:io';
import 'package:package_info_plus/package_info_plus.dart';

class VersionGuardService {
  static final VersionGuardService instance = VersionGuardService._();
  VersionGuardService._();

  static const int minimumVersionCode = 2;
  int? _installedVersionCode;
  bool _isBlocked = false;

  bool get isBlocked => _isBlocked;
  int? get installedVersionCode => _installedVersionCode;

  Future<void> init() async {
    try {
      final info = await PackageInfo.fromPlatform();
      _installedVersionCode = int.tryParse(info.buildNumber);
      if (_installedVersionCode == null) return;
      _isBlocked = _installedVersionCode! < minimumVersionCode;
    } catch (e) {
      _isBlocked = false;
    }
  }
}
