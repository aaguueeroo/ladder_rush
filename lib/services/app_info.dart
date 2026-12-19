import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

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

/// The privacy policy, also the URL given to the stores (the GitHub file
/// until there is a website).
const kPrivacyPolicyUrl =
    'https://github.com/aaguueeroo/parkour_rush/blob/main/docs/store/privacy-policy.md';

/// Opens [url] in the system browser, outside the game. False when it
/// can't.
Future<bool> openInBrowser(String url) async {
  try {
    return await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (e) {
    if (kDebugMode) debugPrint('Opening $url failed: $e');
    return false;
  }
}
