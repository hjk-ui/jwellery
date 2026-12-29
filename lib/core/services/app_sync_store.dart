import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../utils/formatters.dart';
import 'supabase_service.dart';

/// Lightweight Supabase-backed key/value store with local SharedPreferences
/// cache & offline fallback. Ensures changes sync across all devices.
class AppSyncStore {
  AppSyncStore._();

  static const String _table = 'app_settings_store';

  static Future<String?> getString(String key) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final row = await SupabaseService.client
          .from(_table)
          .select('value')
          .eq('key', key)
          .maybeSingle();
      if (row != null && row['value'] != null) {
        final encoded = jsonEncode(row['value']);
        await prefs.setString(key, encoded);
        return encoded;
      }
    } catch (_) {}
    return prefs.getString(key);
  }

  static Future<void> setString(String key, String jsonValue) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonValue);
    try {
      final decoded = jsonDecode(jsonValue);
      await SupabaseService.client.from(_table).upsert({
        'key': key,
        'value': decoded,
        'updated_at': AppFormat.istIso(DateTime.now()),
      }, onConflict: 'key');
    } catch (_) {}
  }

  static Future<List<String>?> getStringList(String key) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final row = await SupabaseService.client
          .from(_table)
          .select('value')
          .eq('key', key)
          .maybeSingle();
      if (row != null && row['value'] is List) {
        final list = (row['value'] as List).map((e) => e.toString()).toList();
        await prefs.setStringList(key, list);
        return list;
      }
    } catch (_) {}
    return prefs.getStringList(key);
  }

  static Future<void> setStringList(String key, List<String> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, list);
    try {
      await SupabaseService.client.from(_table).upsert({
        'key': key,
        'value': list,
        'updated_at': AppFormat.istIso(DateTime.now()),
      }, onConflict: 'key');
    } catch (_) {}
  }
}
