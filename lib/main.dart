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
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 1.2,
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
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        );
      },
      home: home,
    );
  }
}
