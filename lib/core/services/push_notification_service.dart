import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'supabase_service.dart';

/// Handles background FCM messages when the app is terminated or in background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('FCM background message: ${message.messageId} — ${message.notification?.title}');
}

/// Complete Firebase Cloud Messaging (FCM) push notification service.
///
/// Setup steps before calling `PushNotificationService.initialize()`:
/// 1. Run `flutter pub add firebase_core firebase_messaging`
/// 2. Run `dart pub global activate flutterfire_cli && flutterfire configure`
///    (or manually add `android/app/google-services.json` and
///    `ios/Runner/GoogleService-Info.plist`)
/// 3. Run `supabase/push_notifications_migration.sql` in Supabase SQL Editor.
class PushNotificationService {
  PushNotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
    'high_importance_channel',
    'High Importance Notifications',
    description: 'Used for important Subhash Jewellers notifications.',
    importance: Importance.max,
  );
  static bool _initialized = false;
  static String? _fcmToken;
  static bool allowForegroundNotifications = true;

  static String? get fcmToken => _fcmToken;

  static Future<void> initialize({
    void Function(RemoteMessage message)? onForegroundMessage,
    void Function(RemoteMessage message)? onNotificationTap,
  }) async {
    if (_initialized) return;

    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Request notification permission (Android 13+ & iOS)
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint('FCM permission status: ${settings.authorizationStatus}');

    // iOS foreground display options
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // Initialize local notifications so foreground FCM messages show as
    // native heads-up popups on Android.
    await _initLocalNotifications();
    await scheduleDailyCurrentRateReminder();
    await scheduleDailyCashierClosingReminder();

    // Fetch current FCM device token
    _fcmToken = await _messaging.getToken();
    debugPrint('========================================');
    debugPrint('FCM TOKEN: $_fcmToken');
    debugPrint('========================================');
    if (_fcmToken != null) {
      await saveTokenToSupabase(_fcmToken!);
    }

    // Keep token synced whenever Firebase refreshes it
    _messaging.onTokenRefresh.listen((newToken) async {
      _fcmToken = newToken;
      debugPrint('========================================');
      debugPrint('FCM TOKEN REFRESHED: $newToken');
      debugPrint('========================================');
      await saveTokenToSupabase(newToken);
    });

    // Foreground messages
    FirebaseMessaging.onMessage.listen((message) {
      debugPrint(
        'FCM foreground: ${message.notification?.title} — ${message.notification?.body}',
      );
      if (allowForegroundNotifications) {
        showForegroundNotification(message);
        onForegroundMessage?.call(message);
      }
    });

    // App opened by tapping a notification from background
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      onNotificationTap?.call(message);
    });

    // App opened by tapping a notification from terminated state
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      onNotificationTap?.call(initialMessage);
    }

    _initialized = true;
  }

  static Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(settings: initSettings);

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_androidChannel);

    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    } catch (_) {}
  }

  static const int _dailyRateReminderId = 9010;
  static const int _dailyCashierReminderId = 9019;

  /// Schedules a daily 7:00 PM notification reminding the Cashier to verify
  /// today's total bills and earnings.
  static Future<void> scheduleDailyCashierClosingReminder() async {
    if (kIsWeb) return;
    try {
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        19,
        0,
      );
      if (!scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }
      await _localNotifications.zonedSchedule(
        id: _dailyCashierReminderId,
        title: '7:00 PM Cashier Closing Check',
        body:
            "Check today's total bills and earnings in Bills Pending for Approval / All Bills.",
        scheduledDate: scheduled,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannel.id,
            _androidChannel.name,
            channelDescription: _androidChannel.description,
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            largeIcon: const DrawableResourceAndroidBitmap(
              '@mipmap/ic_launcher',
            ),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('Failed to schedule 7 PM cashier reminder: $e');
    }
  }

  /// Schedules a daily 10:00 AM notification reminding staff to set today's
  /// Current Rates. Pass [skipToday] = true after today's rates are saved.
  static Future<void> scheduleDailyCurrentRateReminder({
    bool skipToday = false,
  }) async {
    if (kIsWeb) return;
    try {
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        10,
        0,
      );
      if (skipToday || !scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }
      await _localNotifications.zonedSchedule(
        id: _dailyRateReminderId,
        title: 'Current Rate Reminder',
        body: "Good morning! Please set today's Gold & Silver current rates.",
        scheduledDate: scheduled,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannel.id,
            _androidChannel.name,
            channelDescription: _androidChannel.description,
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            largeIcon: const DrawableResourceAndroidBitmap(
              '@mipmap/ic_launcher',
            ),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('Failed to schedule 10 AM rate reminder: $e');
    }
  }

  /// Displays a heads-up notification while the app is in the foreground.
  static Future<void> showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    await showLocalNotification(
      id: notification.hashCode,
      title: notification.title ?? 'Subhash Jewellers',
      body: notification.body ?? '',
    );
  }

  /// Displays a local Android heads-up notification immediately.
  static Future<void> showLocalNotification({
    int? id,
    required String title,
    required String body,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _localNotifications.show(
      id: id ?? DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          largeIcon: const DrawableResourceAndroidBitmap(
            '@mipmap/ic_launcher',
          ),
        ),
      ),
    );
  }

  /// Stores the device's FCM token in Supabase for the currently signed-in
  /// Admin or Staff member.
  static Future<void> saveTokenToSupabase(String token) async {
    try {
      if (!SupabaseService.isReady) return;
      final user = SupabaseService.client.auth.currentUser;
      if (user == null) return;

      await SupabaseService.client
          .from('admin_users')
          .update({'fcm_token': token}).eq('auth_user_id', user.id);

      await SupabaseService.client
          .from('employees')
          .update({'fcm_token': token}).eq('auth_user_id', user.id);
    } catch (e) {
      debugPrint('Failed to save FCM token to Supabase: $e');
    }
  }

  /// Syncs FCM topic subscriptions and foreground popup permission
  /// based on the signed-in user's role & `NOTIFICATION -> VIEW` permission.
  static Future<void> syncSubscriptionForUser({
    required bool isAdmin,
    required bool canViewNotifications,
    String? roleCode,
  }) async {
    allowForegroundNotifications = isAdmin || canViewNotifications;
    if (!_initialized) return;
    try {
      if (isAdmin) {
        await _messaging.subscribeToTopic('admin_alerts');
        await _messaging.subscribeToTopic('staff_alerts');
        if (roleCode != null && roleCode.trim().isNotEmpty) {
          await subscribeToRole(roleCode);
        }
      } else if (canViewNotifications) {
        await _messaging.unsubscribeFromTopic('admin_alerts');
        await _messaging.subscribeToTopic('staff_alerts');
        if (roleCode != null && roleCode.trim().isNotEmpty) {
          await subscribeToRole(roleCode);
        }
      } else {
        await _messaging.unsubscribeFromTopic('admin_alerts');
        await _messaging.unsubscribeFromTopic('staff_alerts');
        if (roleCode != null && roleCode.trim().isNotEmpty) {
          final topic = roleCode
              .trim()
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z0-9_]'), '_');
          if (topic.isNotEmpty) {
            await _messaging.unsubscribeFromTopic('role_$topic');
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to sync FCM subscriptions: $e');
    }
  }

  static Future<void> subscribeToAdminAlerts() async {
    await _messaging.subscribeToTopic('admin_alerts');
  }

  static Future<void> subscribeToRole(String roleCode) async {
    final topic = roleCode.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    if (topic.isNotEmpty) {
      await _messaging.subscribeToTopic('role_$topic');
    }
  }
}
