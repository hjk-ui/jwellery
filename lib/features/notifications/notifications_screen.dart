import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String eventType;
  final String? targetRole;
  final String? targetUserId;
  final bool isRead;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.eventType,
    this.targetRole,
    this.targetUserId,
    required this.isRead,
    required this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) =>
      NotificationModel(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Notification',
        body: json['body'] as String? ?? '',
        eventType: json['event_type'] as String? ?? 'general',
        targetRole: json['target_role'] as String?,
        targetUserId: json['target_user_id'] as String?,
        isRead: json['is_read'] as bool? ?? false,
        createdAt:
            DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );
}

class NotificationsRepository {
  Future<List<NotificationModel>> fetchAll() async {
    final rows = await SupabaseService.client
        .from('notifications')
        .select('*')
        .order('created_at', ascending: false)
        .limit(150);
    return List<Map<String, dynamic>>.from(rows)
        .map(NotificationModel.fromJson)
        .toList();
  }

  Future<void> markRead(String id) async {
    await SupabaseService.client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id);
  }

  Future<void> markAllRead() async {
    await SupabaseService.client
        .from('notifications')
        .update({'is_read': true})
        .eq('is_read', false);
  }

  Future<void> createNotification({
    required String title,
    required String body,
    String eventType = 'general',
    String? targetRole,
    String? targetUserId,
  }) async {
    try {
      await SupabaseService.client.from('notifications').insert({
        'title': title,
        'body': body,
        'event_type': eventType,
        'target_role': ?targetRole,
        'target_user_id': ?targetUserId,
      });
    } catch (_) {
      // Non-blocking: avoid breaking caller if migration isn't run yet.
    }
  }
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(),
);

final notificationsListProvider =
    FutureProvider.autoDispose<List<NotificationModel>>((ref) async {
      final admin = ref.watch(adminAuthProvider).admin;
      if (admin == null) return const [];
      if (!admin.isAdmin && !admin.permissions.canViewNotifications) {
        return const [];
      }
      return ref.read(notificationsRepositoryProvider).fetchAll();
    });

final unreadNotificationsCountProvider = Provider.autoDispose<int>((ref) {
  final admin = ref.watch(adminAuthProvider).admin;
  if (admin == null) return 0;
  if (!admin.isAdmin && !admin.permissions.canViewNotifications) return 0;
  final list = ref.watch(notificationsListProvider).value ?? const [];
  return list.where((n) => !n.isRead).length;
});

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _unreadOnly = false;
  bool _markingAll = false;

  IconData _iconFor(String type) => switch (type) {
    'lead' => Icons.people_outline_rounded,
    'bill' => Icons.receipt_long_outlined,
    'payment' => Icons.payments_outlined,
    'staff' => Icons.person_add_alt_1_outlined,
    'role' => Icons.admin_panel_settings_outlined,
    _ => Icons.notifications_outlined,
  };

  Color _colorFor(String type) => switch (type) {
    'lead' => AdminColors.info,
    'bill' => AdminColors.goldDark,
    'payment' => AdminColors.success,
    'staff' => AdminColors.warning,
    _ => AdminColors.charcoal,
  };

  Color _bgFor(String type) => switch (type) {
    'lead' => AdminColors.infoSoft,
    'bill' => AdminColors.goldSoft,
    'payment' => AdminColors.successSoft,
    'staff' => AdminColors.warningSoft,
    _ => AdminColors.surfaceAlt,
  };

  Future<void> _markAllRead() async {
    setState(() => _markingAll = true);
    try {
      await ref.read(notificationsRepositoryProvider).markAllRead();
      ref.invalidate(notificationsListProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _markRead(NotificationModel n) async {
    if (n.isRead) return;
    try {
      await ref.read(notificationsRepositoryProvider).markRead(n.id);
      ref.invalidate(notificationsListProvider);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(adminAuthProvider).admin;
    final canView =
        admin == null ||
        admin.isAdmin ||
        admin.permissions.canViewNotifications;

    if (!canView) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const AdminEmptyView(
          icon: Icons.notifications_off_outlined,
          title: 'Notifications Disabled',
          subtitle:
              'Ask the Admin to grant Notification → View permission in your Access Type.',
        ),
      );
    }

    final async = ref.watch(notificationsListProvider);
    final pad = Responsive.pagePadding(context);

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(notificationsListProvider),
          ),
          TextButton(
            onPressed: _markingAll ? null : _markAllRead,
            child: Text(
              _markingAll ? '...' : 'Mark all read',
              style: const TextStyle(
                color: AdminColors.goldDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const AdminDrawerMenuButton(),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 10, pad, 6),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: !_unreadOnly,
                  onSelected: (_) => setState(() => _unreadOnly = false),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Unread'),
                  selected: _unreadOnly,
                  onSelected: (_) => setState(() => _unreadOnly = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const AdminLoadingView(
                message: 'Loading notifications...',
              ),
              error: (err, _) => AdminErrorView(
                error: err.toString(),
                onRetry: () => ref.invalidate(notificationsListProvider),
              ),
              data: (all) {
                final items = _unreadOnly
                    ? all.where((n) => !n.isRead).toList()
                    : all;

                return RefreshIndicator(
                  color: AdminColors.goldDark,
                  onRefresh: () async =>
                      ref.invalidate(notificationsListProvider),
                  child: items.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 60),
                            AdminEmptyView(
                              icon: Icons.notifications_none_rounded,
                              title: _unreadOnly
                                  ? 'No unread notifications'
                                  : 'No notifications yet',
                              subtitle:
                                  'All lead, bill, payment, and staff approval alerts will appear here.',
                            ),
                          ],
                        )
                      : ResponsiveContainer(
                          maxWidth: 780,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(pad, 6, pad, 24),
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final n = items[idx];
                              final fg = _colorFor(n.eventType);
                              final bg = _bgFor(n.eventType);

                              return Card(
                                color: n.isRead
                                    ? AdminColors.surface
                                    : AdminColors.goldSoft.withValues(
                                        alpha: 0.55,
                                      ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => _markRead(n),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: bg,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Icon(
                                            _iconFor(n.eventType),
                                            size: 19,
                                            color: fg,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      n.title,
                                                      style: TextStyle(
                                                        fontSize: 13.5,
                                                        fontWeight: n.isRead
                                                            ? FontWeight.w600
                                                            : FontWeight.w800,
                                                        color: AdminColors
                                                            .charcoal,
                                                      ),
                                                    ),
                                                  ),
                                                  if (!n.isRead)
                                                    Container(
                                                      width: 8,
                                                      height: 8,
                                                      margin:
                                                          const EdgeInsets.only(
                                                            left: 6,
                                                          ),
                                                      decoration:
                                                          const BoxDecoration(
                                                            color: AdminColors
                                                                .goldDark,
                                                            shape:
                                                                BoxShape.circle,
                                                          ),
                                                    ),
                                                ],
                                              ),
                                              if (n.body.trim().isNotEmpty) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                  n.body,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    color: AdminColors
                                                        .charcoalSoft,
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(height: 4),
                                              Text(
                                                AppFormat.dateTime(n.createdAt),
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: AdminColors.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
