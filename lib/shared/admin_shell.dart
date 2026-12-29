import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/services/push_notification_service.dart';
import '../core/theme/admin_theme.dart';
import '../core/utils/responsive.dart';
import '../features/accounts/party_screen.dart';
import '../features/auth/auth_provider.dart';
import '../features/billing/billing_admin_screen.dart';
import '../features/categories/categories_screen.dart';
import '../features/dashboard/admin_dashboard_screen.dart';
import '../features/history/edit_history_screen.dart';
import '../features/incentives/incentives_screen.dart';
import '../features/inventory/inventory_catalogue_screen.dart';
import '../features/inventory/inventory_field_editor_screen.dart';
import '../features/inventory/inventory_screen.dart';
import '../features/items/items_screen.dart';
import '../features/leads/lead_editor_screen.dart';
import '../features/leads/leads_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/payments/payments_screen.dart';
import '../features/rates/rates_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/roles/permission_users_screen.dart';
import '../features/roles/roles_screen.dart';
import '../features/teams/teams_screen.dart';
import '../features/trash/trash_screen.dart';
import '../features/users/employees_screen.dart';

class AdminShellTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setTab(int idx) => state = idx;
}

final adminShellTabProvider = NotifierProvider<AdminShellTabNotifier, int>(
  AdminShellTabNotifier.new,
);

class AdminDrawerMenuButton extends StatelessWidget {
  const AdminDrawerMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (ctx) => IconButton(
        tooltip: 'Menu',
        icon: const Icon(Icons.menu_rounded),
        onPressed: () {
          final scaffold = Scaffold.maybeOf(ctx);
          if (scaffold != null && scaffold.hasDrawer) {
            scaffold.openDrawer();
            return;
          }
          ctx.findRootAncestorStateOfType<_AdminShellState>()?.openRootDrawer();
        },
      ),
    );
  }
}

class AdminDrawer extends ConsumerWidget {
  final int? activeIndex;
  final bool closeOnTap;

  const AdminDrawer({super.key, this.activeIndex, this.closeOnTap = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admin = ref.watch(adminAuthProvider).admin;
    final int currentTab = activeIndex ?? ref.watch(adminShellTabProvider);

    Widget buildScreenForIndex(int index) {
      return switch (index) {
        0 => AdminDashboardScreen(
          onNavigateModule: (t) =>
              ref.read(adminShellTabProvider.notifier).setTab(t),
          onOpenDrawer: () => Scaffold.maybeOf(context)?.openDrawer(),
        ),
        1 => const LeadsAdminScreen(),
        2 => const BillingAdminScreen(),
        3 => const ReportsAdminScreen(),
        4 => const InventoryAdminScreen(
          breadcrumb: 'Inventory › All Inventory',
        ),
        5 => const EmployeesScreen(breadcrumb: 'Staff › User'),
        6 => const RolesScreen(breadcrumb: 'Staff › Roles'),
        7 => const TeamsAdminScreen(breadcrumb: 'Staff › Teams'),
        8 => const CategoriesAdminScreen(),
        9 => const ItemsAdminScreen(),
        10 => const PaymentsAdminScreen(),
        11 => const IncentivesAdminScreen(breadcrumb: 'Staff › Incentive'),
        _ => const NotificationsScreen(),
      };
    }

    return Drawer(
      child: SafeArea(
        child: _AdminShellState._buildDrawerMenu(
          context: context,
          ref: ref,
          admin: admin,
          moduleIndex: currentTab,
          closeDrawerOnTap: closeOnTap,
          onSelectRootTab: (idx) {
            Navigator.of(context).popUntil((r) => r.isFirst);
            ref.read(adminShellTabProvider.notifier).setTab(idx);
          },
          buildScreenForIndex: buildScreenForIndex,
        ),
      ),
    );
  }
}

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String? _lastSyncedNotifKey;

  void openRootDrawer() => _scaffoldKey.currentState?.openDrawer();

  int get _moduleIndex => ref.read(adminShellTabProvider);

  static const _menuItems = <({String label, IconData icon, String? permKey})>[
    (label: 'Dashboard', icon: Icons.dashboard_outlined, permKey: null), // 0
    (label: 'Leads', icon: Icons.people_outline_rounded, permKey: 'leads'), // 1
    (
      label: 'Bills',
      icon: Icons.receipt_long_outlined,
      permKey: 'billing',
    ), // 2
    (label: 'Reports', icon: Icons.bar_chart_outlined, permKey: 'reports'), // 3
    (
      label: 'Inventory',
      icon: Icons.inventory_2_outlined,
      permKey: 'inventory',
    ), // 4
    (label: 'Staff', icon: Icons.badge_outlined, permKey: 'users'), // 5
    (
      label: 'Roles',
      icon: Icons.admin_panel_settings_outlined,
      permKey: 'roles',
    ), // 6
    (label: 'Teams', icon: Icons.groups_outlined, permKey: 'users'), // 7
    (
      label: 'Categories',
      icon: Icons.category_outlined,
      permKey: 'inventory',
    ), // 8
    (
      label: 'Items & Variants',
      icon: Icons.diamond_outlined,
      permKey: 'inventory',
    ), // 9
    (
      label: 'Payments',
      icon: Icons.payments_outlined,
      permKey: 'billing',
    ), // 10
    (
      label: 'Incentives',
      icon: Icons.workspace_premium_outlined,
      permKey: 'incentive',
    ), // 11
    (
      label: 'Notifications',
      icon: Icons.notifications_outlined,
      permKey: 'notification',
    ), // 12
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
      ref.read(adminShellTabProvider.notifier).setTab(mapped);
    } else {
      final page = _buildScreenForIndex(mapped);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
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
      4 => const InventoryAdminScreen(breadcrumb: 'Inventory › All Inventory'),
      5 => const EmployeesScreen(breadcrumb: 'Staff › User'),
      6 => const RolesScreen(breadcrumb: 'Staff › Roles'),
      7 => const TeamsAdminScreen(breadcrumb: 'Staff › Teams'),
      8 => const CategoriesAdminScreen(),
      9 => const ItemsAdminScreen(),
      10 => const PaymentsAdminScreen(),
      11 => const IncentivesAdminScreen(breadcrumb: 'Staff › Incentive'),
      _ => const NotificationsScreen(),
    };
  }

  Widget _buildActiveScreen() =>
      _buildScreenForIndex(ref.watch(adminShellTabProvider));

  static bool _canAccessStatic(dynamic perms, String? permKey) {
    if (permKey == null) return true;
    if (permKey == 'reports') return perms.canViewReports as bool;
    if (permKey == 'notification') return perms.canViewNotifications as bool;
    return perms.canView(permKey) as bool;
  }

  static Widget _buildDrawerMenu({
    required BuildContext context,
    required WidgetRef ref,
    required dynamic admin,
    required int moduleIndex,
    required bool closeDrawerOnTap,
    required ValueChanged<int> onSelectRootTab,
    required Widget Function(int) buildScreenForIndex,
  }) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          color: AdminColors.charcoal,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AdminColors.gold,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.diamond_rounded,
                  color: AdminColors.charcoal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      AppConstants.shopName,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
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
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              for (var idx = 0; idx < _menuItems.length; idx++)
                if (idx != 6 &&
                    idx != 7 &&
                    idx != 8 &&
                    idx != 9 &&
                    idx != 11 &&
                    idx != 12)
                  if (admin == null ||
                      admin.isAdmin ||
                      _canAccessStatic(
                        admin.permissions,
                        _menuItems[idx].permKey,
                      ))
                    if (idx == 4) ...[
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 10, 16, 2),
                        child: Row(
                          children: [
                            Icon(
                              Icons.folder_special_outlined,
                              size: 18,
                              color: AdminColors.goldDark,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Masters',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.goldDark,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ListTile(
                        dense: true,
                        minTileHeight: 34,
                        contentPadding: const EdgeInsets.only(
                          left: 28,
                          right: 16,
                        ),
                        visualDensity: const VisualDensity(vertical: -3),
                        leading: Icon(
                          _menuItems[idx].icon,
                          size: 19,
                          color: AdminColors.charcoalSoft,
                        ),
                        title: Text(
                          _menuItems[idx].label,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                      for (final ft in InventoryFieldType.values)
                        _drawerSubItemStatic(
                          icon: ft.icon,
                          label: ft.title,
                          onTap: () {
                            if (closeDrawerOnTap) {
                              Navigator.of(context).pop();
                            }
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => switch (ft) {
                                  InventoryFieldType.itemIndex =>
                                    const InventoryCatalogueScreen(),
                                  InventoryFieldType.category =>
                                    const CategoriesAdminScreen(),
                                  _ => InventoryFieldEditorScreen(fieldType: ft),
                                },
                              ),
                            );
                          },
                        ),
                    ] else if (idx == 5) ...[
                      ListTile(
                        dense: true,
                        minTileHeight: 34,
                        contentPadding: const EdgeInsets.only(
                          left: 28,
                          right: 16,
                        ),
                        visualDensity: const VisualDensity(vertical: -3),
                        leading: Icon(
                          _menuItems[idx].icon,
                          size: 19,
                          color: AdminColors.charcoalSoft,
                        ),
                        title: Text(
                          _menuItems[idx].label,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                      for (final sub
                          in <
                            ({
                              String label,
                              IconData icon,
                              int targetIdx,
                              String permKey,
                            })
                          >[
                            (
                              label: 'Index',
                              icon: Icons.format_list_numbered_rounded,
                              targetIdx: 6,
                              permKey: 'roles',
                            ),
                            (
                              label: 'Team Index',
                              icon: Icons.groups_outlined,
                              targetIdx: 7,
                              permKey: 'users',
                            ),
                            (
                              label: 'Permission',
                              icon: Icons.verified_user_outlined,
                              targetIdx: 6,
                              permKey: 'roles',
                            ),
                            (
                              label: 'User',
                              icon: Icons.person_outline_rounded,
                              targetIdx: 5,
                              permKey: 'users',
                            ),
                            (
                              label: 'Roles',
                              icon: Icons.admin_panel_settings_outlined,
                              targetIdx: 6,
                              permKey: 'roles',
                            ),
                            (
                              label: 'Incentive Rules',
                              icon: Icons.tune_rounded,
                              targetIdx: 11,
                              permKey: 'incentive',
                            ),
                            (
                              label: 'Incentive by Worker',
                              icon: Icons.payments_outlined,
                              targetIdx: 11,
                              permKey: '__admin_only__',
                            ),
                          ])
                        if (sub.permKey == '__admin_only__'
                            ? (admin == null || admin.isAdmin)
                            : (admin == null ||
                                  admin.isAdmin ||
                                  _canAccessStatic(
                                    admin.permissions,
                                    sub.permKey,
                                  )))
                          _drawerSubItemStatic(
                            icon: sub.icon,
                            label: sub.label,
                            onTap: () {
                              if (closeDrawerOnTap) {
                                Navigator.of(context).pop();
                              }
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => switch (sub.label) {
                                    'Index' => const PermissionUsersScreen(
                                      breadcrumb: 'Staff › Index',
                                    ),
                                    'Team Index' => const TeamsAdminScreen(
                                      breadcrumb: 'Staff › Team Index',
                                    ),
                                    'Permission' =>
                                      const PermissionUsersScreen(
                                        breadcrumb: 'Staff › Permission',
                                      ),
                                    'Incentive Rules' =>
                                      const IncentiveRulesEditorScreen(),
                                    'Incentive by Worker' =>
                                      const IncentiveByWorkerScreen(),
                                    _ => buildScreenForIndex(sub.targetIdx),
                                  },
                                ),
                              );
                            },
                          ),
                      const ListTile(
                        dense: true,
                        minTileHeight: 34,
                        contentPadding: EdgeInsets.only(left: 28, right: 16),
                        visualDensity: VisualDensity(vertical: -3),
                        leading: Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 19,
                          color: AdminColors.charcoalSoft,
                        ),
                        title: Text(
                          'Accounts',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.people_outline_rounded,
                        label: 'Party',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PartyScreen(),
                            ),
                          );
                        },
                      ),
                    ] else if (idx == 1) ...[
                      ListTile(
                        dense: true,
                        minTileHeight: 34,
                        visualDensity: const VisualDensity(vertical: -3),
                        selected: idx == moduleIndex,
                        selectedTileColor: AdminColors.goldSoft,
                        leading: Icon(
                          _menuItems[idx].icon,
                          size: 20,
                          color: idx == moduleIndex
                              ? AdminColors.goldDark
                              : AdminColors.charcoalSoft,
                        ),
                        title: Text(
                          _menuItems[idx].label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: idx == moduleIndex
                                ? AdminColors.goldDark
                                : AdminColors.charcoal,
                          ),
                        ),
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.person_add_alt_1_rounded,
                        label: 'New Leads',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const LeadEditorScreen(),
                            ),
                          );
                        },
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.today_rounded,
                        label: "Today's Lead",
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const LeadsAdminScreen(
                                onlyToday: true,
                                titleOverride: "Today's Leads",
                              ),
                            ),
                          );
                        },
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.groups_outlined,
                        label: 'All Leads',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const LeadsAdminScreen(
                                titleOverride: 'All Leads',
                              ),
                            ),
                          );
                        },
                      ),
                    ] else if (idx == 2) ...[
                      ListTile(
                        dense: true,
                        minTileHeight: 34,
                        visualDensity: const VisualDensity(vertical: -3),
                        selected: idx == moduleIndex,
                        selectedTileColor: AdminColors.goldSoft,
                        leading: Icon(
                          _menuItems[idx].icon,
                          size: 20,
                          color: idx == moduleIndex
                              ? AdminColors.goldDark
                              : AdminColors.charcoalSoft,
                        ),
                        title: Text(
                          _menuItems[idx].label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: idx == moduleIndex
                                ? AdminColors.goldDark
                                : AdminColors.charcoal,
                          ),
                        ),
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.bolt_rounded,
                        label: 'Estimate',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          onSelectRootTab(2);
                        },
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.history_rounded,
                        label: 'Recently Saved Bills',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RecentEditBillsScreen(),
                            ),
                          );
                        },
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.receipt_long_rounded,
                        label: 'All Bills',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const BillingAdminScreen(
                                initialTabIndex: 3,
                              ),
                            ),
                          );
                        },
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.assignment_late_outlined,
                        label: 'Un-assigned Bills',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const UnassignedBillsScreen(),
                            ),
                          );
                        },
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.pending_actions_rounded,
                        label: 'Bills Pending for Approval',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const BillsPendingApprovalScreen(),
                            ),
                          );
                        },
                      ),
                    ] else if (idx == 10) ...[
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 10, 16, 2),
                        child: Row(
                          children: [
                            Icon(
                              Icons.swap_horiz_rounded,
                              size: 18,
                              color: AdminColors.goldDark,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Transactions',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.goldDark,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.receipt_outlined,
                        label: 'Receipts',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PaymentsAdminScreen(
                                titleOverride: 'Receipts',
                              ),
                            ),
                          );
                        },
                      ),
                      _drawerSubItemStatic(
                        icon: Icons.payments_outlined,
                        label: 'Payment',
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PaymentsAdminScreen(
                                titleOverride: 'Payment',
                              ),
                            ),
                          );
                        },
                      ),
                    ] else ...[
                      ListTile(
                        dense: true,
                        minTileHeight: 38,
                        visualDensity: const VisualDensity(vertical: -3),
                        selected: idx == moduleIndex,
                        selectedTileColor: AdminColors.goldSoft,
                        leading: Icon(
                          _menuItems[idx].icon,
                          size: 20,
                          color: idx == moduleIndex
                              ? AdminColors.goldDark
                              : AdminColors.charcoalSoft,
                        ),
                        title: Text(
                          _menuItems[idx].label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: idx == moduleIndex
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: idx == moduleIndex
                                ? AdminColors.goldDark
                                : AdminColors.charcoal,
                          ),
                        ),
                        onTap: () {
                          if (closeDrawerOnTap) Navigator.of(context).pop();
                          if (idx <= 3) {
                            onSelectRootTab(idx);
                          } else {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => buildScreenForIndex(idx),
                              ),
                            );
                          }
                        },
                      ),
                      if (idx == 3 &&
                          (admin == null ||
                              admin.isAdmin ||
                              _canAccessStatic(admin.permissions, 'incentive')))
                        _drawerSubItemStatic(
                          icon: Icons.workspace_premium_outlined,
                          label: 'Incentive',
                          onTap: () {
                            if (closeDrawerOnTap) Navigator.of(context).pop();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const IncentivesAdminScreen(
                                  breadcrumb: 'Reports › Incentive',
                                ),
                              ),
                            );
                          },
                        ),
                      if (idx == 0)
                        ListTile(
                          dense: true,
                          minTileHeight: 38,
                          visualDensity: const VisualDensity(vertical: -3),
                          leading: const Icon(
                            Icons.currency_rupee_rounded,
                            size: 20,
                            color: AdminColors.charcoalSoft,
                          ),
                          title: const Text(
                            'Current Rate',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AdminColors.charcoal,
                            ),
                          ),
                          onTap: () {
                            if (closeDrawerOnTap) Navigator.of(context).pop();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const RatesScreen(),
                              ),
                            );
                          },
                        ),
                    ],
            ],
          ),
        ),
        const Divider(height: 1),
        ListTile(
          dense: true,
          minTileHeight: 38,
          visualDensity: const VisualDensity(vertical: -3),
          leading: const Icon(
            Icons.history_rounded,
            color: AdminColors.charcoal,
          ),
          title: const Text(
            'Edit History',
            style: TextStyle(
              color: AdminColors.charcoal,
              fontWeight: FontWeight.w700,
            ),
          ),
          onTap: () {
            if (closeDrawerOnTap) Navigator.of(context).pop();
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EditHistoryScreen()),
            );
          },
        ),
        ListTile(
          dense: true,
          minTileHeight: 38,
          visualDensity: const VisualDensity(vertical: -3),
          leading: const Icon(
            Icons.delete_outline_rounded,
            color: AdminColors.danger,
          ),
          title: const Text(
            'Trash',
            style: TextStyle(
              color: AdminColors.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
          onTap: () {
            if (closeDrawerOnTap) Navigator.of(context).pop();
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TrashScreen()),
            );
          },
        ),
        ListTile(
          dense: true,
          minTileHeight: 38,
          visualDensity: const VisualDensity(vertical: -3),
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

  static Widget _drawerSubItemStatic({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(44, 4, 16, 4),
        child: Row(
          children: [
            Icon(icon, size: 15, color: AdminColors.muted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AdminColors.charcoalSoft,
                  height: 1.2,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuContent(
    BuildContext context,
    dynamic admin, {
    required bool closeDrawerOnTap,
  }) {
    return _buildDrawerMenu(
      context: context,
      ref: ref,
      admin: admin,
      moduleIndex: ref.watch(adminShellTabProvider),
      closeDrawerOnTap: closeDrawerOnTap,
      onSelectRootTab: (idx) =>
          ref.read(adminShellTabProvider.notifier).setTab(idx),
      buildScreenForIndex: _buildScreenForIndex,
    );
  }

  Future<void> _handleRootBack(BuildContext context) async {
    if (_moduleIndex != 0) {
      ref.read(adminShellTabProvider.notifier).setTab(0);
      return;
    }
    final exit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Exit App?'),
        content: const Text('Are you sure you want to exit Subhash Jewellers?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    if (exit == true) {
      await SystemNavigator.pop();
    }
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
    final currentTab = ref.watch(adminShellTabProvider);
    final bottomIndex = switch (currentTab) {
      0 => 0, // Home / Dashboard
      1 => 1, // Leads
      2 => 2, // Billing
      3 => 3, // Reports
      _ => 0,
    };

    if (isWide) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handleRootBack(context);
        },
        child: Scaffold(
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
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleRootBack(context);
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: Drawer(
          child: SafeArea(
            child: _buildMenuContent(context, admin, closeDrawerOnTap: true),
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
              label: 'Estimate',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Reports',
            ),
          ],
        ),
      ),
    );
  }
}
