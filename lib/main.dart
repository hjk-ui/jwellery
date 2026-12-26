import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/push_notification_service.dart';
import 'core/theme/admin_theme.dart';
import 'core/widgets/admin_widgets.dart';
import 'features/auth/admin_login_screen.dart';
import 'features/auth/auth_provider.dart';
import 'shared/admin_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ConnectivityService.startMonitoring();
  try {
    await PushNotificationService.initialize();
  } catch (e) {
    debugPrint('PushNotificationService init error: $e');
  }
  runApp(const ProviderScope(child: SubhashJewellersAdminApp()));
}

class SubhashJewellersAdminApp extends ConsumerWidget {
  const SubhashJewellersAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(adminAuthProvider);

    Widget home;
    switch (auth.status) {
      case AuthStatus.initializing:
        home = const Scaffold(
          body: AdminLoadingView(message: 'Starting Subhash Jewellers Admin...'),
        );
      case AuthStatus.needsSupabaseConfig:
      case AuthStatus.unauthenticated:
        home = const AdminLoginScreen();
      case AuthStatus.authenticated:
        home = const AdminShell();
    }

    return MaterialApp(
      title: AppConstants.appTitle,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: AppNotifier.messengerKey,
      theme: AdminTheme.light(),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final topSnackBottomInset =
            (mq.size.height - mq.padding.top - mq.viewInsets.bottom - 130)
                .clamp(16.0, mq.size.height);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 1.2,
            ),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(
              snackBarTheme: Theme.of(context).snackBarTheme.copyWith(
                behavior: SnackBarBehavior.floating,
                insetPadding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  topSnackBottomInset,
                ),
              ),
            ),
            child: Column(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: ConnectivityService.isOnline,
                builder: (_, online, _) {
                  if (online) return const SizedBox.shrink();
                  return Material(
                    color: AdminColors.danger,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(
                              Icons.wifi_off_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'No internet connection. Check Wi-Fi or mobile data.',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom,
                  ),
                  child: _KeyboardAutoScrollWrapper(
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),
        ),
        );
      },
      home: home,
    );
  }
}

/// Ensures any focused TextField/TextFormField across the entire app
/// smoothly scrolls into view above the on-screen keyboard whenever the
/// keyboard opens or focus moves between fields.
class _KeyboardAutoScrollWrapper extends StatefulWidget {
  final Widget child;
  const _KeyboardAutoScrollWrapper({required this.child});

  @override
  State<_KeyboardAutoScrollWrapper> createState() =>
      _KeyboardAutoScrollWrapperState();
}

class _KeyboardAutoScrollWrapperState extends State<_KeyboardAutoScrollWrapper>
    with WidgetsBindingObserver {
  double _lastViewInsetsBottom = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    final view = WidgetsBinding.instance.platformDispatcher.views.firstOrNull;
    final bottom = view?.viewInsets.bottom ?? 0;
    if (bottom > 0 && bottom != _lastViewInsetsBottom) {
      _scrollFocusedIntoView();
    }
    _lastViewInsetsBottom = bottom;
  }

  void _onFocusChanged() {
    final view = WidgetsBinding.instance.platformDispatcher.views.firstOrNull;
    final bottom = view?.viewInsets.bottom ?? 0;
    if (bottom > 0) {
      _scrollFocusedIntoView();
    }
  }

  void _scrollFocusedIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final focusCtx = FocusManager.instance.primaryFocus?.context;
      if (focusCtx == null || !focusCtx.mounted) return;
      if (Scrollable.maybeOf(focusCtx) == null) return;
      try {
        Scrollable.ensureVisible(
          focusCtx,
          alignment: 0.4,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
