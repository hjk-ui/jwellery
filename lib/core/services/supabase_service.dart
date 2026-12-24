import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/supabase_config.dart';
import 'connectivity_service.dart';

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

  static bool isNetworkError(Object error) {
    if (error is SocketException ||
        error is HandshakeException ||
        error is TimeoutException) {
      return true;
    }
    return isNetworkErrorMessage(error.toString());
  }

  static bool isNetworkErrorMessage(String raw) {
    final msg = raw.toLowerCase();
    return msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('no address associated with hostname') ||
        msg.contains('network is unreachable') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('connection closed') ||
        msg.contains('software caused connection abort') ||
        msg.contains('timed out') ||
        msg.contains('timeoutexception') ||
        msg.contains('clientexception');
  }

  static String readableError(Object error) {
    if (isNetworkError(error)) {
      ConnectivityService.checkNow(notifyOnChange: true);
      final lower = error.toString().toLowerCase();
      if (lower.contains('timed out') || error is TimeoutException) {
        return 'Connection timed out. Please check your internet and try again.';
      }
      return 'No internet connection. Please check your Wi-Fi or mobile data and try again.';
    }
    if (error is AuthException) {
      return formatErrorString(error.message);
    }
    if (error is PostgrestException) {
      return formatErrorString(error.message);
    }
    if (error is StorageException) {
      return formatErrorString(error.message);
    }
    return formatErrorString(error.toString());
  }

  static String formatErrorString(String raw) {
    final clean = raw
        .replaceFirst('Exception: ', '')
        .replaceFirst('StateError: ', '')
        .trim();
    if (isNetworkErrorMessage(clean)) {
      if (clean.toLowerCase().contains('timed out')) {
        return 'Connection timed out. Please check your internet and try again.';
      }
      return 'No internet connection. Please check your Wi-Fi or mobile data and try again.';
    }
    final lower = clean.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Invalid phone/email or password. Please try again.';
    }
    if (lower.contains('duplicate key') || lower.contains('unique constraint')) {
      return 'This record already exists. Please use a different value.';
    }
    if (lower.contains('row-level security') ||
        lower.contains('permission denied')) {
      return 'You do not have permission to perform this action.';
    }
    if (lower.contains('jwt expired')) {
      return 'Your session has expired. Please sign in again.';
    }
    return clean.isEmpty ? 'Something went wrong. Please try again.' : clean;
  }
}
