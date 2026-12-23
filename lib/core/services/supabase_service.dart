import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/supabase_config.dart';

/// Manages the Supabase singleton lifecycle cleanly.
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;
  static SupabaseConfig _activeConfig =
      const SupabaseConfig(url: '', anonKey: '');

  static bool get isReady => _initialized && _activeConfig.isConfigured;
  static SupabaseConfig get config => _activeConfig;

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError(
        'Supabase is not configured yet. Please enter your Supabase Project URL and Anon Key.',
      );
    }
    return Supabase.instance.client;
  }

  static Future<bool> initializeFromSaved() async {
    final cfg = await SupabaseConfig.load();
    _activeConfig = cfg;
    if (!cfg.isConfigured) {
      _initialized = false;
      return false;
    }
    await _initClient(cfg);
    return true;
  }

  static Future<void> configureAndInit(String url, String anonKey) async {
    final cfg = SupabaseConfig(url: url.trim(), anonKey: anonKey.trim());
    if (!cfg.isConfigured) {
      throw ArgumentError('Invalid Supabase URL or Anon Key.');
    }
    await SupabaseConfig.save(cfg.url, cfg.anonKey);
    _activeConfig = cfg;
    await _initClient(cfg);
  }

  static Future<void> _initClient(SupabaseConfig cfg) async {
    if (_initialized) {
      try {
        await Supabase.instance.dispose();
      } catch (_) {}
      _initialized = false;
    }
    await Supabase.initialize(
      url: cfg.url,
      publishableKey: cfg.anonKey,
    );
    _initialized = true;
  }

  static String readableError(Object error) {
    if (error is AuthException) return error.message;
    if (error is PostgrestException) return error.message;
    if (error is StorageException) return error.message;
    return error.toString().replaceFirst('Exception: ', '');
  }
}
