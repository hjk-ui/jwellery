import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/admin_theme.dart';
import '../features/auth/auth_provider.dart';
import '../features/billing/billing_admin_screen.dart';
import '../features/categories/categories_screen.dart';
import '../features/dashboard/admin_dashboard_screen.dart';
import '../features/incentives/incentives_screen.dart';
import '../features/inventory/inventory_screen.dart';
import '../features/items/items_screen.dart';
import '../features/leads/leads_screen.dart';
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

  static const _menuItems = <({String label, IconData icon})>[
    (label: 'Dashboard', icon: Icons.dashboard_outlined), // 0
    (label: 'Employees', icon: Icons.badge_outlined), // 1
    (label: 'Roles', icon: Icons.admin_panel_settings_outlined), // 2
    (label: 'Teams', icon: Icons.groups_outlined), // 3
    (label: 'Leads', icon: Icons.people_outline_rounded), // 5 -> 4
    (label: 'Categories', icon: Icons.category_outlined), // 5
    (label: 'Items & Variants', icon: Icons.diamond_outlined), // 6
    (label: 'Inventory', icon: Icons.inventory_2_outlined), // 7
    (label: 'Quick Billing', icon: Icons.receipt_long_outlined), // 8
    (label: 'Payments', icon: Icons.payments_outlined), // 9
    (label: 'Incentives', icon: Icons.workspace_premium_outlined), // 10
    (label: 'Reports', icon: Icons.bar_chart_outlined), // 11
  ];

  // Maps dashboard shortcut IDs cleanly to drawer indices
  void _navigate(int target) {
    final mapped = switch (target) {
      5 => 4, // Leads
      8 => 7, // Inventory
      9 => 8, // Billing
      11 => 10, // Incentives
      12 => 11, // Reports
      _ => target.clamp(0, _menuItems.length - 1),
    };
    setState(() => _moduleIndex = mapped);
  }

  Widget _buildActiveScreen() {
    return switch (_moduleIndex) {
      0 => AdminDashboardScreen(
          onNavigateModule: _navigate,
          onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
        ),
      1 => const EmployeesScreen(),
      2 => const RolesScreen(),
      3 => const TeamsAdminScreen(),
      4 => const LeadsAdminScreen(),
      5 => const CategoriesAdminScreen(),
      6 => const ItemsAdminScreen(),
      7 => const InventoryAdminScreen(),
      8 => const BillingAdminScreen(),
      9 => const PaymentsAdminScreen(),
      10 => const IncentivesAdminScreen(),
      _ => const ReportsAdminScreen(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(adminAuthProvider).admin;

    // Quick bottom nav maps to top 5 daily admin screens
    final bottomIndex = switch (_moduleIndex) {
      0 => 0,
      4 => 1,
      8 => 2,
      11 => 3,
      _ => 4,
    };

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        child: SafeArea(
          child: Column(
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
                      admin?.email ?? AppConstants.phaseLabel,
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
                child: ListView.builder(
                  itemCount: _menuItems.length,
                  itemBuilder: (_, idx) {
                    final item = _menuItems[idx];
                    final selected = idx == _moduleIndex;
                    return ListTile(
                      selected: selected,
                      selectedTileColor: AdminColors.goldSoft,
                      leading: Icon(
                        item.icon,
                        color: selected
                            ? AdminColors.goldDark
                            : AdminColors.charcoalSoft,
                      ),
                      title: Text(
                        item.label,
                        style: TextStyle(
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? AdminColors.goldDark
                              : AdminColors.charcoal,
                        ),
                      ),
                      onTap: () {
                        setState(() => _moduleIndex = idx);
                        Navigator.of(context).pop();
                      },
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading:
                    const Icon(Icons.logout_rounded, color: AdminColors.danger),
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
          ),
        ),
      ),
      body: _buildActiveScreen(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: bottomIndex,
        onDestinationSelected: (idx) {
          switch (idx) {
            case 0:
              setState(() => _moduleIndex = 0);
            case 1:
              setState(() => _moduleIndex = 4);
            case 2:
              setState(() => _moduleIndex = 8);
            case 3:
              setState(() => _moduleIndex = 11);
            case 4:
              _scaffoldKey.currentState?.openDrawer();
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
          NavigationDestination(
            icon: Icon(Icons.menu_rounded),
            label: 'Menu',
          ),
        ],
      ),
    );
  }
}
