import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/admin_theme.dart';
import 'supabase_service.dart';

/// Global SnackBar & toast helper so any screen or background service can
/// show consistent, user-friendly notifications.
class AppNotifier {
  AppNotifier._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static OverlayEntry? _activeOverlay;
  static Timer? _overlayTimer;

  static void _dismissOverlay() {
    _overlayTimer?.cancel();
    _overlayTimer = null;
    _activeOverlay?.remove();
    _activeOverlay = null;
  }

  static ScaffoldMessengerState? _messenger(BuildContext? context) {
    if (context != null) {
      return ScaffoldMessenger.maybeOf(context) ?? messengerKey.currentState;
    }
    return messengerKey.currentState;
  }

  static void showSnackBar(
    String message, {
    BuildContext? context,
    Color? backgroundColor,
    IconData? icon,
    Duration duration = const Duration(seconds: 3),
  }) {
    final overlay =
        (context != null ? Overlay.maybeOf(context, rootOverlay: true) : null) ??
        navigatorKey.currentState?.overlay;
    if (overlay != null) {
      _dismissOverlay();
      final bg = backgroundColor ?? AdminColors.charcoal;
      final entry = OverlayEntry(
        builder: (ctx) => Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Material(
                color: Colors.transparent,
                child: Dismissible(
                  key: UniqueKey(),
                  direction: DismissDirection.up,
                  onDismissed: (_) => _dismissOverlay(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        if (icon != null) ...[
                          Icon(icon, color: Colors.white, size: 19),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(
                            message,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      _activeOverlay = entry;
      overlay.insert(entry);
      _overlayTimer = Timer(duration, _dismissOverlay);
      return;
    }

    final messenger = _messenger(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        behavior: SnackBarBehavior.floating,
        backgroundColor: backgroundColor ?? AdminColors.charcoal,
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void showSuccess(String message, {BuildContext? context}) {
    showSnackBar(
      message,
      context: context,
      backgroundColor: AdminColors.success,
      icon: Icons.check_circle_outline_rounded,
    );
  }

  static void showError(Object error, {BuildContext? context}) {
    final msg = SupabaseService.readableError(error);
    showSnackBar(
      msg,
      context: context,
      backgroundColor: AdminColors.danger,
      icon: SupabaseService.isNetworkError(error)
          ? Icons.wifi_off_rounded
          : Icons.error_outline_rounded,
      duration: const Duration(seconds: 4),
    );
  }

  static void showInfo(String message, {BuildContext? context}) {
    showSnackBar(
      message,
      context: context,
      backgroundColor: AdminColors.charcoal,
      icon: Icons.info_outline_rounded,
    );
  }

  static void showOfflineSnackBar() {
    showSnackBar(
      'No internet connection. Please turn on Wi-Fi or mobile data.',
      backgroundColor: AdminColors.danger,
      icon: Icons.wifi_off_rounded,
      duration: const Duration(seconds: 5),
    );
  }

  static void showBackOnlineSnackBar() {
    showSnackBar(
      'Back online! Internet connection restored.',
      backgroundColor: AdminColors.success,
      icon: Icons.wifi_rounded,
      duration: const Duration(seconds: 3),
    );
  }
}

/// Lightweight internet connectivity monitor (no extra native plugin needed).
/// Notifies listeners and triggers SnackBars automatically when the device
/// goes offline or comes back online.
class ConnectivityService with WidgetsBindingObserver {
  ConnectivityService._();

  static final ConnectivityService _instance = ConnectivityService._();
  static final ValueNotifier<bool> isOnline = ValueNotifier<bool>(true);
  static Timer? _timer;
  static bool _started = false;
  static bool _checking = false;
  static bool _inBackground = false;

  static void startMonitoring({
    Duration interval = const Duration(seconds: 5),
  }) {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(_instance);
    checkNow(notifyOnChange: true);
    _timer = Timer.periodic(interval, (_) {
      if (_inBackground) return;
      checkNow(notifyOnChange: true);
    });
  }

  static void stopMonitoring() {
    _timer?.cancel();
    _timer = null;
    if (_started) {
      WidgetsBinding.instance.removeObserver(_instance);
    }
    _started = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _inBackground = false;
      checkNow(notifyOnChange: true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _inBackground = true;
    }
  }

  static Future<bool> checkNow({bool notifyOnChange = true}) async {
    if (kIsWeb || _inBackground) return isOnline.value;
    if (_checking) return isOnline.value;
    _checking = true;
    try {
      final online = await _hasInternet();
      final prev = isOnline.value;
      if (online != prev) {
        isOnline.value = online;
        if (notifyOnChange) {
          if (!online) {
            AppNotifier.showOfflineSnackBar();
          } else {
            AppNotifier.showBackOnlineSnackBar();
          }
        }
      }
      return online;
    } finally {
      _checking = false;
    }
  }

  static Future<bool> _hasInternet() async {
    for (final host in const [
      'dns.google',
      'one.one.one.one',
      'lmmoixfdjwpgumdfcebe.supabase.co',
    ]) {
      try {
        final result = await InternetAddress.lookup(
          host,
        ).timeout(const Duration(seconds: 3));
        if (result.isNotEmpty && result.first.rawAddress.isNotEmpty) {
          return true;
        }
      } catch (_) {
        // Try next host.
      }
    }
    return false;
  }
}
