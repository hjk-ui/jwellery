import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/admin_widgets.dart';
import '../auth/auth_provider.dart';
import '../notifications/notifications_screen.dart';
import '../rates/rates_screen.dart';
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
    final isWide = Responsive.isExpanded(context);
    final isSmall = Responsive.isSmallPhone(context);
    final pad = Responsive.pagePadding(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !isWide,
        leading: isWide
            ? null
            : IconButton(
                icon: const Icon(Icons.menu_rounded),
                onPressed: onOpenDrawer,
              ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppConstants.shopName,
              style: TextStyle(fontSize: isSmall ? 15.5 : 17),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Admin Dashboard  •  Sector 8, Chandigarh',
              style: TextStyle(
                fontSize: isSmall ? 10 : 11,
                fontWeight: FontWeight.w500,
                color: AdminColors.goldDark,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (admin == null ||
              admin.isAdmin ||
              admin.permissions.canViewNotifications)
            Consumer(
              builder: (context, ref, _) {
                final unread = ref.watch(unreadNotificationsCountProvider);
                return IconButton(
                  tooltip: 'Notifications',
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text('$unread'),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                  },
                );
              },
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
          onRefresh: () async {
            ref.invalidate(dashboardProvider);
            ref.invalidate(ratesListProvider);
            ref.invalidate(ratesUpdatedTodayProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(pad),
            child: ResponsiveContainer(
              maxWidth: Responsive.expanded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _MorningRatesBanner(),

                  // Welcome / Sales Summary Card
                  Container(
                    padding: EdgeInsets.all(isSmall ? 14 : 18),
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
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            AppFormat.inrExact(d.todaySales),
                            style: TextStyle(
                              color: AdminColors.goldLight,
                              fontSize: isSmall ? 24 : 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'All-time sales: ${AppFormat.inrExact(d.totalSalesAllTime)}  •  ${d.totalBills} confirmed bills',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // KPI Grid
                  GridView(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: Responsive.kpiColumns(context),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      mainAxisExtent: Responsive.kpiTileHeight(context),
                    ),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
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
                  ),
                  const SizedBox(height: 18),

                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _RecentBillsSection(
                            bills: d.recentBills,
                            onViewAll: () => onNavigateModule(9),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _RecentLeadsSection(
                            leads: d.recentLeads,
                            onViewAll: () => onNavigateModule(5),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _RecentBillsSection(
                      bills: d.recentBills,
                      onViewAll: () => onNavigateModule(9),
                    ),
                    const SizedBox(height: 14),
                    _RecentLeadsSection(
                      leads: d.recentLeads,
                      onViewAll: () => onNavigateModule(5),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentBillsSection extends StatelessWidget {
  final List<Map<String, dynamic>> bills;
  final VoidCallback onViewAll;
  const _RecentBillsSection({required this.bills, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'Recent Bills',
          actionLabel: 'View All',
          onAction: onViewAll,
        ),
        if (bills.isEmpty)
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
          ...bills.map(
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
                      const SizedBox(width: 6),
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
      ],
    );
  }
}

class _RecentLeadsSection extends StatelessWidget {
  final List<Map<String, dynamic>> leads;
  final VoidCallback onViewAll;
  const _RecentLeadsSection({required this.leads, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'Recent Leads',
          actionLabel: 'View All',
          onAction: onViewAll,
        ),
        if (leads.isEmpty)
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
          ...leads.map(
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
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    l['requirement'] as String? ?? '',
                    style: const TextStyle(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: AdminStatusBadge.lead(
                    l['status'] as String? ?? 'new',
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MorningRatesBanner extends ConsumerStatefulWidget {
  const _MorningRatesBanner();

  @override
  ConsumerState<_MorningRatesBanner> createState() =>
      _MorningRatesBannerState();
}

class _MorningRatesBannerState extends ConsumerState<_MorningRatesBanner> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkMorningPrompt());
  }

  Future<void> _checkMorningPrompt() async {
    if (_checked || !mounted) return;
    _checked = true;
    final repo = ref.read(ratesRepositoryProvider);
    final updatedToday = await repo.areRatesUpdatedToday();
    final promptedToday = await repo.wasPromptedToday();
    if (updatedToday || promptedToday || !mounted) return;

    await repo.markPromptedToday();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AdminColors.goldSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.wb_sunny_rounded,
                    color: AdminColors.goldDark,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    "Good Morning! Add Today's Rates",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              "Please update today's Gold, Silver, and MMTC rates before starting billing.",
              style: TextStyle(fontSize: 13.5, color: AdminColors.muted),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Later'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RatesScreen()),
                      );
                    },
                    icon: const Icon(Icons.currency_rupee_rounded, size: 18),
                    label: const Text('Add Rates'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(adminAuthProvider).admin;
    final canEditRates = admin == null || admin.isAdmin;
    final updatedToday = ref.watch(ratesUpdatedTodayProvider).value ?? false;
    final rates = ref.watch(ratesListProvider).value ?? const <RateEntry>[];

    if (updatedToday && rates.isNotEmpty) {
      final latest = rates.reduce(
        (a, b) => a.todayUpdatedAt.isAfter(b.todayUpdatedAt) ? a : b,
      );
      final updatedBy = latest.todayUpdatedBy.trim().isNotEmpty
          ? latest.todayUpdatedBy.trim()
          : 'Admin';
      final updatedTime = DateFormat(
        'dd MMM, hh:mm a',
      ).format(latest.todayUpdatedAt.toLocal());

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        decoration: BoxDecoration(
          color: AdminColors.successSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AdminColors.success.withValues(alpha: 0.45),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.verified_rounded,
                  color: AdminColors.success,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Today's Rates Updated",
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      Text(
                        'Updated by $updatedBy • $updatedTime',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AdminColors.charcoalSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const RatesScreen()),
                    );
                  },
                  child: const Text(
                    'View',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: rates.take(5).map((r) {
                final rateStr = r.todayRate == r.todayRate.roundToDouble()
                    ? r.todayRate.round().toString()
                    : r.todayRate.toStringAsFixed(2);
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AdminColors.border),
                  ),
                  child: Text(
                    '${r.commodity}: ₹$rateStr${r.unit}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.charcoal,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );
    }

    if (!canEditRates) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AdminColors.goldSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminColors.gold),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.wb_sunny_outlined,
            color: AdminColors.goldDark,
            size: 22,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Add Today's Rates",
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.charcoal,
                  ),
                ),
                Text(
                  "Today's Gold & Silver rates are not updated yet.",
                  style: TextStyle(fontSize: 11.5, color: AdminColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RatesScreen()),
              );
            },
            child: const Text('Add Rates', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
