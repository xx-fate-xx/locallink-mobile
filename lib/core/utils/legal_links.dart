import 'package:url_launcher/url_launcher.dart';

import '../constants/api_constants.dart';

/// Opens hosted legal documents and support contact.
class LegalLinks {
  LegalLinks._();

  static const String supportEmail = 'support@locallinkapp.co';

  static String get _webBase {
    const overridden = String.fromEnvironment('LEGAL_BASE_URL', defaultValue: '');
    if (overridden.isNotEmpty) return overridden;
    return ApiConstants.baseOrigin;
  }

  static String get privacyPolicyUrl => '$_webBase/privacy';
  static String get termsOfServiceUrl => '$_webBase/terms';

  static Future<void> openPrivacyPolicy() => _openUrl(privacyPolicyUrl);

  static Future<void> openTermsOfService() => _openUrl(termsOfServiceUrl);

  static Future<void> openSupportEmail() async {
    final uri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      query: _encodeQuery({'subject': 'LocalLink Support'}),
    );
    await _openUri(uri);
  }

  static Future<void> _openUrl(String url) => _openUri(Uri.parse(url));

  static Future<void> _openUri(Uri uri) async {
    if (!await canLaunchUrl(uri)) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static String? _encodeQuery(Map<String, String> params) {
    if (params.isEmpty) return null;
    return params.entries
        .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }
}
