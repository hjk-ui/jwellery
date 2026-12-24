import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/services/push_notification_service.dart';
import 'core/theme/admin_theme.dart';
import 'core/widgets/admin_widgets.dart';
import 'features/auth/admin_login_screen.dart';
import 'features/auth/auth_provider.dart';
import 'shared/admin_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: home,
    );
  }
}
