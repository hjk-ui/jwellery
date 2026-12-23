import '../../core/data/admin_static_store.dart';

class DashboardSnapshot {
  final double todaySales;
  final int totalBills;
  final int totalCustomers;
  final int newLeads;
  final int wonLeads;
  final int lostLeads;
  final int totalInventoryItems;
  final double totalIncentiveAmount;
  final double totalSalesAllTime;
  final List<Map<String, dynamic>> recentBills;
  final List<Map<String, dynamic>> recentLeads;

  const DashboardSnapshot({
    required this.todaySales,
    required this.totalBills,
    required this.totalCustomers,
    required this.newLeads,
    required this.wonLeads,
    required this.lostLeads,
    required this.totalInventoryItems,
    required this.totalIncentiveAmount,
    required this.totalSalesAllTime,
    required this.recentBills,
    required this.recentLeads,
  });
}

class DashboardRepository {
  const DashboardRepository();

  Future<DashboardSnapshot> fetch() async {
    final store = AdminStaticStore.instance;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).toIso8601String();

    double todaySales = 0;
    double allSales = 0;
    for (final b in store.bills) {
      if (b['status'] == 'cancelled') continue;
      final amt = (b['final_amount'] as num?)?.toDouble() ?? 0;
      allSales += amt;
      final dateStr = b['bill_date'] as String? ?? '';
      if (dateStr.compareTo(todayStart) >= 0) todaySales += amt;
    }

    int newLeads = 0, wonLeads = 0, lostLeads = 0;
    for (final l in store.leads) {
      final st = l['status'] as String? ?? '';
      if (st == 'new') newLeads++;
      if (st == 'won') wonLeads++;
      if (st == 'lost') lostLeads++;
    }

    final totalInc = store.incentiveTransactions
        .where((t) => t['status'] != 'reversed')
        .fold(0.0, (s, t) => s + ((t['amount'] as num?)?.toDouble() ?? 0));

    return DashboardSnapshot(
      todaySales: todaySales,
      totalBills: store.bills.where((b) => b['status'] != 'cancelled').length,
      totalCustomers: store.customers.length,
      newLeads: newLeads,
      wonLeads: wonLeads,
      lostLeads: lostLeads,
      totalInventoryItems: store.variants.length,
      totalIncentiveAmount: totalInc,
      totalSalesAllTime: allSales,
      recentBills: store.bills.take(5).toList(),
      recentLeads: store.leads.take(5).toList(),
    );
  }
}
