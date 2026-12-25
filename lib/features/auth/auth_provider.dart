import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/connectivity_service.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/services/supabase_service.dart';
import '../notifications/notifications_screen.dart';
import 'auth_models.dart';
import 'auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => const AuthRepository(),
);

enum AuthStatus { initializing, needsSupabaseConfig, unauthenticated, authenticated }

class AuthState {
  final AuthStatus status;
  final AdminUser? admin;
  final bool loading;
  final String? error;

  const AuthState({
    required this.status,
    this.admin,
    this.loading = false,
    this.error,
  });

  AuthState copyWith({
    AuthStatus? status,
    AdminUser? admin,
    bool clearAdmin = false,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      admin: clearAdmin ? null : (admin ?? this.admin),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final adminAuthProvider =
    NotifierProvider<AdminAuthNotifier, AuthState>(AdminAuthNotifier.new);

class AdminAuthNotifier extends Notifier<AuthState> {
  late final AuthRepository _repo;
  RealtimeChannel? _liveChannel;
  Timer? _pollTimer;
  AppLifecycleListener? _lifecycleListener;
  String? _liveUserId;

  @override
  AuthState build() {
    _repo = ref.read(authRepositoryProvider);
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        if (state.status == AuthStatus.authenticated) {
          refreshProfile();
        }
      },
    );
    ref.onDispose(() {
      _stopLiveSync();
      _lifecycleListener?.dispose();
      _lifecycleListener = null;
    });
    _bootstrap();
    return const AuthState(status: AuthStatus.initializing);
  }

  void _startLiveSync(AdminUser admin) {
    if (!SupabaseService.isReady) return;
    if (_liveUserId == admin.authUserId && _liveChannel != null) return;
    _stopLiveSync();
    _liveUserId = admin.authUserId;

    final client = SupabaseService.client;
    _liveChannel = client
        .channel('live_sync_${admin.authUserId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'roles',
          callback: (_) => refreshProfile(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'employees',
          callback: (payload) {
            final newId = payload.newRecord['id'] as String?;
            final oldId = payload.oldRecord['id'] as String?;
            if (admin.employeeId != null &&
                (newId == admin.employeeId || oldId == admin.employeeId)) {
              refreshProfile();
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) => _handleLiveNotification(payload.newRecord),
        )
        .subscribe();

    // Lightweight fallback sync every 12s in case mobile network drops WebSocket.
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (state.status == AuthStatus.authenticated) {
        refreshProfile();
      }
    });
  }

  void _stopLiveSync() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (_liveChannel != null && SupabaseService.isReady) {
      try {
        SupabaseService.client.removeChannel(_liveChannel!);
      } catch (_) {}
    }
    _liveChannel = null;
    _liveUserId = null;
  }

  Future<void> refreshProfile() async {
    try {
      final prev = state.admin;
      final latest = await _repo.currentAdmin();
      if (latest == null) {
        _stopLiveSync();
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }
      final changed = prev == null ||
          prev.roleName != latest.roleName ||
          prev.permissions.rawSignature != latest.permissions.rawSignature ||
          prev.isActive != latest.isActive ||
          prev.fullName != latest.fullName;
      if (!changed) return;

      state = AuthState(status: AuthStatus.authenticated, admin: latest);
      if (prev != null &&
          !latest.isAdmin &&
          (prev.roleName != latest.roleName ||
              prev.permissions.rawSignature != latest.permissions.rawSignature)) {
        AppNotifier.showSuccess(
          'Your "${latest.roleName ?? "Staff"}" permissions were updated live!',
        );
      }
    } catch (e) {
      debugPrint('refreshProfile error: $e');
    }
  }

  void _handleLiveNotification(Map<String, dynamic> record) {
    final current = state.admin;
    if (current == null) return;

    final targetUserId = record['target_user_id'] as String?;
    final targetRole = (record['target_role'] as String? ?? '').trim().toLowerCase();
    final myRole = (current.roleName ?? '').trim().toLowerCase();

    final isTargetedToMe =
        (targetUserId != null && targetUserId == current.authUserId) ||
        (targetUserId == null &&
            targetRole.isNotEmpty &&
            targetRole == myRole);

    final isGeneralBroadcast =
        targetUserId == null &&
        targetRole.isEmpty &&
        (current.isAdmin || current.permissions.canViewNotifications);

    if (!current.isAdmin && !isTargetedToMe && !isGeneralBroadcast) {
      return;
    }

    ref.container.invalidate(notificationsListProvider);

    final title = record['title'] as String? ?? 'Notification';
    final body = record['body'] as String? ?? '';
    PushNotificationService.showLocalNotification(title: title, body: body);
    AppNotifier.showInfo(body.isEmpty ? title : '$title — $body');
  }

  Future<void> _bootstrap() async {
    try {
      final ready = await SupabaseService.initializeFromSaved();
      if (!ready) {
        state = const AuthState(status: AuthStatus.needsSupabaseConfig);
        return;
      }
      final admin = await _repo.currentAdmin();
      if (admin != null) {
        _startLiveSync(admin);
        state = AuthState(status: AuthStatus.authenticated, admin: admin);
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    } catch (e) {
      state = AuthState(
        status: AuthStatus.needsSupabaseConfig,
        error: SupabaseService.readableError(e),
      );
    }
  }

  Future<void> configureSupabase(String url, String anonKey) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      await SupabaseService.configureAndInit(url, anonKey);
      final admin = await _repo.currentAdmin();
      if (admin != null) _startLiveSync(admin);
      state = AuthState(
        status: admin != null
            ? AuthStatus.authenticated
            : AuthStatus.unauthenticated,
        admin: admin,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: SupabaseService.readableError(e),
      );
    }
  }

  Future<void> signIn(String email, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final admin = await _repo.signIn(identifier: email, password: password);
      _startLiveSync(admin);
      state = AuthState(status: AuthStatus.authenticated, admin: admin);
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        loading: false,
        error: SupabaseService.readableError(e),
      );
    }
  }

  Future<String?> forgotPassword(String email) async {
    try {
      await _repo.sendPasswordReset(email);
      return null;
    } catch (e) {
      return SupabaseService.readableError(e);
    }
  }

  Future<void> signOut() async {
    _stopLiveSync();
    await _repo.signOut();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}
