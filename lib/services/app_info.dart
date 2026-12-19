import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The app's version as the stores show it: "1.0.0 (1)". Null when the
/// platform can't tell.
Future<String?> appVersionLabel() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return '${info.version} (${info.buildNumber})';
  } catch (e) {
    if (kDebugMode) debugPrint('Reading the app version failed: $e');
    return null;
  }
}
