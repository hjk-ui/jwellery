import 'package:shared_preferences/shared_preferences.dart';

/// Reads Supabase configuration from `--dart-define` first, then falls back
/// to credentials saved by the admin on the setup screen.
class SupabaseConfig {
  static const String _prefUrlKey = 'sj_supabase_url';
  static const String _prefAnonKey = 'sj_supabase_anon_key';

  static const String _envUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://lmmoixfdjwpgumdfcebe.supabase.co',
  );
  static const String _envAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_JNnOggKMteJuKYgmZTG02A_DxJ_7nG_',
  );

  final String url;
  final String anonKey;

  const SupabaseConfig({required this.url, required this.anonKey});

  bool get isConfigured =>
      url.trim().isNotEmpty &&
      anonKey.trim().isNotEmpty &&
      url.trim().startsWith('http');

  static Future<SupabaseConfig> load() async {
    if (_envUrl.isNotEmpty && _envAnonKey.isNotEmpty) {
      return const SupabaseConfig(url: _envUrl, anonKey: _envAnonKey);
    }
    final prefs = await SharedPreferences.getInstance();
    return SupabaseConfig(
      url: prefs.getString(_prefUrlKey) ?? '',
      anonKey: prefs.getString(_prefAnonKey) ?? '',
    );
  }

  static Future<void> save(String url, String anonKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUrlKey, url.trim());
    await prefs.setString(_prefAnonKey, anonKey.trim());
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUrlKey);
    await prefs.remove(_prefAnonKey);
  }
}
