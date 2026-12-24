import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/services/push_notification_service.dart';
import '../core/theme/admin_theme.dart';
import '../core/utils/responsive.dart';
import '../features/auth/auth_provider.dart';
import '../features/billing/billing_admin_screen.dart';
import '../features/categories/categories_screen.dart';
import '../features/dashboard/admin_dashboard_screen.dart';
import '../features/incentives/incentives_screen.dart';
import '../features/inventory/inventory_screen.dart';
import '../features/items/items_screen.dart';
import '../features/leads/leads_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/payments/payments_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/roles/roles_screen.dart';
import '../features/teams/teams_screen.dart';
import '../features/users/employees_screen.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _moduleIndex = 0;
  String? _lastSyncedNotifKey;

  static const _menuItems = <({String label, IconData icon, String? permKey})>[
    (label: 'Dashboard', icon: Icons.dashboard_outlined, permKey: null), // 0
    (label: 'Leads', icon: Icons.people_outline_rounded, permKey: 'leads'), // 1
    (label: 'Billing', icon: Icons.receipt_long_outlined, permKey: 'billing'), // 2
    (label: 'Reports', icon: Icons.bar_chart_outlined, permKey: 'reports'), // 3
    (label: 'Inventory', icon: Icons.inventory_2_outlined, permKey: 'inventory'), // 4
    (label: 'Staff', icon: Icons.badge_outlined, permKey: 'users'), // 5
    (label: 'Roles', icon: Icons.admin_panel_settings_outlined, permKey: 'roles'), // 6
    (label: 'Teams', icon: Icons.groups_outlined, permKey: 'users'), // 7
    (label: 'Categories', icon: Icons.category_outlined, permKey: 'inventory'), // 8
    (label: 'Items & Variants', icon: Icons.diamond_outlined, permKey: 'inventory'), // 9
    (label: 'Payments', icon: Icons.payments_outlined, permKey: 'billing'), // 10
    (label: 'Incentives', icon: Icons.workspace_premium_outlined, permKey: 'incentive'), // 11
    (label: 'Notifications', icon: Icons.notifications_outlined, permKey: 'notification'), // 12
  ];

  bool _canAccess(dynamic perms, String? permKey) {
    if (permKey == null) return true;
    if (permKey == 'reports') return perms.canViewReports as bool;
    if (permKey == 'notification') return perms.canViewNotifications as bool;
    return perms.canView(permKey) as bool;
  }

  // Maps dashboard shortcut IDs cleanly to drawer indices (respecting role permissions)
  void _navigate(int target) {
    final mapped = switch (target) {
      5 => 1, // Leads
      8 => 4, // Inventory
      9 => 2, // Billing
      11 => 11, // Incentives
      12 => 3, // Reports
      13 => 12, // Notifications
      _ => target.clamp(0, _menuItems.length - 1),
    };
    final admin = ref.read(adminAuthProvider).admin;
    if (admin != null &&
        !admin.isAdmin &&
        !_canAccess(admin.permissions, _menuItems[mapped].permKey)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You do not have permission to open this module.'),
        ),
      );
      return;
    }
    if (mapped <= 3) {
      setState(() => _moduleIndex = mapped);
    } else {
      final page = _buildScreenForIndex(mapped);
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => page),
      );
    }
  }

  Widget _buildScreenForIndex(int index) {
    return switch (index) {
      0 => AdminDashboardScreen(
          onNavigateModule: _navigate,
          onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
        ),
      1 => const LeadsAdminScreen(),
      2 => const BillingAdminScreen(),
      3 => const ReportsAdminScreen(),
      4 => const InventoryAdminScreen(),
      5 => const EmployeesScreen(),
      6 => const RolesScreen(),
      7 => const TeamsAdminScreen(),
      8 => const CategoriesAdminScreen(),
      9 => const ItemsAdminScreen(),
      10 => const PaymentsAdminScreen(),
      11 => const IncentivesAdminScreen(),
      _ => const NotificationsScreen(),
    };
  }

  Widget _buildActiveScreen() => _buildScreenForIndex(_moduleIndex);

  Widget _buildMenuContent(
    BuildContext context,
    dynamic admin, {
    required bool closeDrawerOnTap,
  }) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          color: AdminColors.charcoal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AdminColors.gold,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.diamond_rounded,
                  color: AdminColors.charcoal,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                AppConstants.shopName,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                admin == null
                    ? AppConstants.phaseLabel
                    : (admin.isAdmin
                        ? admin.email
                        : '${admin.fullName} (${admin.roleName ?? "Staff"})'),
                style: const TextStyle(
                  color: AdminColors.goldLight,
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            children: [
              for (var idx = 0; idx < _menuItems.length; idx++)
                if (admin == null ||
                    admin.isAdmin ||
                    _canAccess(admin.permissions, _menuItems[idx].permKey))
                  ListTile(
                    selected: idx == _moduleIndex,
                    selectedTileColor: AdminColors.goldSoft,
                    leading: Icon(
                      _menuItems[idx].icon,
                      color: idx == _moduleIndex
                          ? AdminColors.goldDark
                          : AdminColors.charcoalSoft,
                    ),
                    title: Text(
                      _menuItems[idx].label,
                      style: TextStyle(
                        fontWeight: idx == _moduleIndex
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: idx == _moduleIndex
                            ? AdminColors.goldDark
                            : AdminColors.charcoal,
                      ),
                    ),
                    onTap: () {
                      if (closeDrawerOnTap) Navigator.of(context).pop();
                      if (idx <= 3) {
                        setState(() => _moduleIndex = idx);
                      } else {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => _buildScreenForIndex(idx),
                          ),
                        );
                      }
                    },
                  ),
            ],
          ),
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.logout_rounded, color: AdminColors.danger),
          title: const Text(
            'Logout',
            style: TextStyle(
              color: AdminColors.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
          onTap: () => ref.read(adminAuthProvider.notifier).signOut(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(adminAuthProvider).admin;
    final isWide = Responsive.isExpanded(context);

    // Keep FCM push notification subscription synced with role permissions.
    if (admin != null) {
      final syncKey =
          '${admin.authUserId}|${admin.isAdmin}|${admin.permissions.canViewNotifications}|${admin.roleName}';
      if (_lastSyncedNotifKey != syncKey) {
        _lastSyncedNotifKey = syncKey;
        PushNotificationService.syncSubscriptionForUser(
          isAdmin: admin.isAdmin,
          canViewNotifications: admin.permissions.canViewNotifications,
          roleCode: admin.roleName,
        );
      }
    }

    // Quick bottom nav maps to top 4 daily admin screens
    final bottomIndex = switch (_moduleIndex) {
      0 => 0, // Home / Dashboard
      1 => 1, // Leads
      2 => 2, // Billing
      3 => 3, // Reports
      _ => 0,
    };

    if (isWide) {
      return Scaffold(
        key: _scaffoldKey,
        body: Row(
          children: [
            Container(
              width: 248,
              decoration: const BoxDecoration(
                color: AdminColors.surface,
                border: Border(right: BorderSide(color: AdminColors.border)),
              ),
              child: SafeArea(
                child: _buildMenuContent(
                  context,
                  admin,
                  closeDrawerOnTap: false,
                ),
              ),
            ),
            Expanded(child: _buildActiveScreen()),
          ],
        ),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        child: SafeArea(
          child: _buildMenuContent(
            context,
            admin,
            closeDrawerOnTap: true,
          ),
        ),
      ),
      body: _buildActiveScreen(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: bottomIndex,
        onDestinationSelected: (idx) {
          switch (idx) {
            case 0:
              _navigate(0); // Dashboard
            case 1:
              _navigate(5); // Leads
            case 2:
              _navigate(9); // Billing
            case 3:
              _navigate(12); // Reports
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Leads',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Billing',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Reports',
          ),
        ],
      ),
    );
  }
}
