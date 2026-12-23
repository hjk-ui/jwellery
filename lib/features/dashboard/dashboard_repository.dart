import '../../core/services/supabase_service.dart';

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
    final c = SupabaseService.client;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).toIso8601String();

    final results = await Future.wait([
      c.from('bills').select('id, bill_number, customer_name, final_amount, payment_status, status, bill_date').order('bill_date', ascending: false),
      c.from('customers').select('id'),
      c.from('leads').select('id, lead_number, customer_name, requirement, status, lead_date').order('lead_date', ascending: false),
      c.from('item_variants').select('id, available_qty'),
      c.from('incentive_transactions').select('amount, status'),
    ]);

    final bills = List<Map<String, dynamic>>.from(results[0] as List);
    final customers = results[1] as List;
    final leads = List<Map<String, dynamic>>.from(results[2] as List);
    final variants = results[3] as List;
    final incentives = List<Map<String, dynamic>>.from(results[4] as List);

    double todaySales = 0;
    double allSales = 0;
    for (final b in bills) {
      if (b['status'] == 'cancelled') continue;
      final amt = (b['final_amount'] as num?)?.toDouble() ?? 0;
      allSales += amt;
      final dateStr = b['bill_date'] as String? ?? '';
      if (dateStr.compareTo(todayStart) >= 0) todaySales += amt;
    }

    int newLeads = 0, wonLeads = 0, lostLeads = 0;
    for (final l in leads) {
      final st = l['status'] as String? ?? '';
      if (st == 'new') newLeads++;
      if (st == 'won') wonLeads++;
      if (st == 'lost') lostLeads++;
    }

    final totalInc = incentives
        .where((t) => t['status'] != 'reversed')
        .fold(0.0, (s, t) => s + ((t['amount'] as num?)?.toDouble() ?? 0));

    return DashboardSnapshot(
      todaySales: todaySales,
      totalBills: bills.where((b) => b['status'] != 'cancelled').length,
      totalCustomers: customers.length,
      newLeads: newLeads,
      wonLeads: wonLeads,
      lostLeads: lostLeads,
      totalInventoryItems: variants.length,
      totalIncentiveAmount: totalInc,
      totalSalesAllTime: allSales,
      recentBills: bills.take(5).toList(),
      recentLeads: leads.take(5).toList(),
    );
  }
}
