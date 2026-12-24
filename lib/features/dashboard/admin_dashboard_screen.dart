import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../auth/auth_provider.dart';
import 'dashboard_provider.dart';

class AdminDashboardScreen extends ConsumerWidget {
  final ValueChanged<int> onNavigateModule;
  final VoidCallback onOpenDrawer;

  const AdminDashboardScreen({
    super.key,
    required this.onNavigateModule,
    required this.onOpenDrawer,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(dashboardProvider);
    final admin = ref.watch(adminAuthProvider).admin;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: onOpenDrawer,
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppConstants.shopName, style: TextStyle(fontSize: 17)),
            Text(
              'Admin Dashboard  •  Sector 8, Chandigarh',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AdminColors.goldDark,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(dashboardProvider),
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(adminAuthProvider.notifier).signOut(),
          ),
        ],
      ),
      body: snapAsync.when(
        loading: () => const AdminDashboardSkeleton(),
        error: (err, _) => AdminErrorView(
          error: err.toString(),
          onRetry: () => ref.invalidate(dashboardProvider),
        ),
        data: (d) => RefreshIndicator(
          color: AdminColors.goldDark,
          onRefresh: () async => ref.invalidate(dashboardProvider),
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              // Welcome / Sales Summary Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AdminColors.charcoal,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AdminColors.gold.withValues(alpha: 0.55),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AdminColors.gold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.diamond_rounded,
                            color: AdminColors.goldLight,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Welcome, ${admin?.fullName ?? "Admin"}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const Text(
                                AppConstants.phaseLabel,
                                style: TextStyle(
                                  color: AdminColors.goldLight,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      "Today's Total Sales",
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppFormat.inrExact(d.todaySales),
                      style: const TextStyle(
                        color: AdminColors.goldLight,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'All-time sales: ${AppFormat.inrExact(d.totalSalesAllTime)}  •  ${d.totalBills} confirmed bills',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Quick Action Buttons
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _QuickBtn(
                    icon: Icons.receipt_long_rounded,
                    label: 'Quick Bill',
                    highlight: true,
                    onTap: () => onNavigateModule(9), // Billing
                  ),
                  _QuickBtn(
                    icon: Icons.person_add_alt_1_rounded,
                    label: 'New Lead',
                    onTap: () => onNavigateModule(5), // Leads
                  ),
                  _QuickBtn(
                    icon: Icons.inventory_2_outlined,
                    label: 'Inventory',
                    onTap: () => onNavigateModule(8), // Inventory
                  ),
                  _QuickBtn(
                    icon: Icons.bar_chart_rounded,
                    label: 'Reports',
                    onTap: () => onNavigateModule(12), // Reports
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // KPI Grid
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 680 ? 4 : 2;
                  return GridView.count(
                    crossAxisCount: cols,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: cols == 4 ? 1.25 : 1.4,
                    children: [
                      AdminKpiCard(
                        label: 'Total Bills',
                        value: '${d.totalBills}',
                        icon: Icons.receipt_outlined,
                        onTap: () => onNavigateModule(9),
                      ),
                      AdminKpiCard(
                        label: 'Customers',
                        value: '${d.totalCustomers}',
                        icon: Icons.people_outline_rounded,
                      ),
                      AdminKpiCard(
                        label: 'New Leads',
                        value: '${d.newLeads}',
                        icon: Icons.fiber_new_rounded,
                        accent: AdminColors.info,
                        accentBg: AdminColors.infoSoft,
                        onTap: () => onNavigateModule(5),
                      ),
                      AdminKpiCard(
                        label: 'Won Leads',
                        value: '${d.wonLeads}',
                        icon: Icons.check_circle_outline_rounded,
                        accent: AdminColors.success,
                        accentBg: AdminColors.successSoft,
                        onTap: () => onNavigateModule(5),
                      ),
                      AdminKpiCard(
                        label: 'Lost Leads',
                        value: '${d.lostLeads}',
                        icon: Icons.cancel_outlined,
                        accent: AdminColors.danger,
                        accentBg: AdminColors.dangerSoft,
                        onTap: () => onNavigateModule(5),
                      ),
                      AdminKpiCard(
                        label: 'Inventory Items',
                        value: '${d.totalInventoryItems}',
                        icon: Icons.inventory_2_outlined,
                        onTap: () => onNavigateModule(8),
                      ),
                      AdminKpiCard(
                        label: 'Total Incentives',
                        value: AppFormat.inrWhole(d.totalIncentiveAmount),
                        icon: Icons.workspace_premium_outlined,
                        onTap: () => onNavigateModule(11),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),

              AdminSectionHeader(
                title: 'Recent Bills',
                actionLabel: 'View All',
                onAction: () => onNavigateModule(9),
              ),
              if (d.recentBills.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No bills created yet.',
                      style: TextStyle(color: AdminColors.muted),
                    ),
                  ),
                )
              else
                ...d.recentBills.map(
                  (b) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AdminColors.goldSoft,
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            color: AdminColors.goldDark,
                            size: 20,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${b['bill_number']} • ${b['customer_name']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            AdminStatusBadge.payment(
                              b['payment_status'] as String? ?? 'unpaid',
                            ),
                          ],
                        ),
                        subtitle: Text(
                          AppFormat.dateTime(
                            DateTime.tryParse(b['bill_date'] as String? ?? '') ??
                                DateTime.now(),
                          ),
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Text(
                          AppFormat.inrExact(
                            (b['final_amount'] as num?)?.toDouble() ?? 0,
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 14),
              AdminSectionHeader(
                title: 'Recent Leads',
                actionLabel: 'View All',
                onAction: () => onNavigateModule(5),
              ),
              if (d.recentLeads.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No leads recorded yet.',
                      style: TextStyle(color: AdminColors.muted),
                    ),
                  ),
                )
              else
                ...d.recentLeads.map(
                  (l) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AdminColors.surfaceAlt,
                          child: const Icon(
                            Icons.person_outline_rounded,
                            color: AdminColors.charcoal,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          '${l['lead_number']} • ${l['customer_name']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          l['requirement'] as String? ?? '',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: AdminStatusBadge.lead(
                          l['status'] as String? ?? 'new',
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;
  final VoidCallback onTap;

  const _QuickBtn({
    required this.icon,
    required this.label,
    this.highlight = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlight ? AdminColors.gold : AdminColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: highlight ? AdminColors.gold : AdminColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: AdminColors.charcoal),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AdminColors.charcoal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
