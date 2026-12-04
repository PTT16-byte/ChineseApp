import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  // Android Emulator -> host machine localhost is 10.0.2.2
  // Replace with your Cloudflare Tunnel domain (e.g. https://api.yourdomain.com) in production.
  static const String defaultBaseUrl = 'https://hellochinese.codexhub.click';
  static const String _keyBaseUrl = 'api_base_url';

  static Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBaseUrl) ?? defaultBaseUrl;
  }

  static Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBaseUrl, url.trim().replaceAll(RegExp(r'/$'), ''));
  }
}
