import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';

enum AdminReportKind {
  dailySales('Daily Sales'),
  monthlySales('Monthly Sales'),
  bills('Bill Reports'),
  itemSales('Item-wise Sales'),
  categorySales('Category-wise Sales'),
  employeeSales('Employee-wise Sales'),
  teamSales('Team-wise Sales'),
  leads('Lead Reports'),
  wonLostLeads('Won / Lost Leads'),
  inventory('Inventory Report'),
  gst('GST Report'),
  incentives('Incentive Report'),
  payments('Payment Report');

  const AdminReportKind(this.label);
  final String label;
}

class ReportRowItem {
  final String title;
  final String subtitle;
  final String valueText;
  final double rawValue;
  const ReportRowItem({
    required this.title,
    required this.subtitle,
    required this.valueText,
    required this.rawValue,
  });
}

class ReportsRepository {
  const ReportsRepository();

  Future<List<ReportRowItem>> runReport({
    required AdminReportKind kind,
    required DateTime start,
    required DateTime end,
  }) async {
    final c = SupabaseService.client;
    final startIso = DateTime(start.year, start.month, start.day).toIso8601String();
    final endIso = DateTime(end.year, end.month, end.day, 23, 59, 59).toIso8601String();

    switch (kind) {
      case AdminReportKind.dailySales:
      case AdminReportKind.monthlySales:
      case AdminReportKind.bills:
      case AdminReportKind.gst:
        final rows = await c
            .from('bills')
            .select()
            .gte('bill_date', startIso)
            .lte('bill_date', endIso)
            .order('bill_date', ascending: false);
        final list = List<Map<String, dynamic>>.from(rows as List)
            .where((b) => (b['status'] as String?) != 'cancelled')
            .toList();
        if (kind == AdminReportKind.dailySales ||
            kind == AdminReportKind.monthlySales) {
          final bucket = <String, double>{};
          for (final b in list) {
            final dt = DateTime.tryParse(b['bill_date'] as String? ?? '') ??
                DateTime.now();
            final key = kind == AdminReportKind.dailySales
                ? AppFormat.date(dt)
                : '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
            bucket[key] =
                (bucket[key] ?? 0) + ((b['final_amount'] as num?)?.toDouble() ?? 0);
          }
          return bucket.entries
              .map((e) => ReportRowItem(
                    title: e.key,
                    subtitle: kind.label,
                    valueText: AppFormat.inrExact(e.value),
                    rawValue: e.value,
                  ))
              .toList();
        }
        return list
            .map((b) => ReportRowItem(
                  title: '${b['bill_number']} • ${b['customer_name']}',
                  subtitle: kind == AdminReportKind.gst
                      ? 'Taxable: ${AppFormat.inrExact((b['taxable_amount'] as num?)?.toDouble() ?? 0)} • GST: ${AppFormat.inrExact((b['gst_amount'] as num?)?.toDouble() ?? 0)}'
                      : 'Status: ${b['payment_status']} • Paid: ${AppFormat.inrExact((b['paid_amount'] as num?)?.toDouble() ?? 0)}',
                  valueText: AppFormat.inrExact(
                    kind == AdminReportKind.gst
                        ? (b['gst_amount'] as num?)?.toDouble() ?? 0
                        : (b['final_amount'] as num?)?.toDouble() ?? 0,
                  ),
                  rawValue: kind == AdminReportKind.gst
                      ? (b['gst_amount'] as num?)?.toDouble() ?? 0
                      : (b['final_amount'] as num?)?.toDouble() ?? 0,
                ))
            .toList();

      case AdminReportKind.itemSales:
      case AdminReportKind.categorySales:
        final rows = await c
            .from('bill_items')
            .select()
            .gte('created_at', startIso)
            .lte('created_at', endIso);
        final bucket = <String, ({double sales, double qty})>{};
        for (final r in (rows as List)) {
          final key = kind == AdminReportKind.itemSales
              ? r['item_name'] as String? ?? 'Item'
              : r['category_name'] as String? ?? 'Category';
          final prev = bucket[key] ?? (sales: 0.0, qty: 0.0);
          bucket[key] = (
            sales: prev.sales + ((r['final_amount'] as num?)?.toDouble() ?? 0),
            qty: prev.qty + ((r['quantity'] as num?)?.toDouble() ?? 0),
          );
        }
        return bucket.entries
            .map((e) => ReportRowItem(
                  title: e.key,
                  subtitle: 'Qty: ${e.value.qty}',
                  valueText: AppFormat.inrExact(e.value.sales),
                  rawValue: e.value.sales,
                ))
            .toList();

      case AdminReportKind.employeeSales:
      case AdminReportKind.teamSales:
      case AdminReportKind.incentives:
        final rows = await c
            .from('incentive_transactions')
            .select()
            .gte('created_at', startIso)
            .lte('created_at', endIso)
            .neq('status', 'reversed');
        final bucket = <String, ({double inc, double base})>{};
        for (final r in (rows as List)) {
          final key = kind == AdminReportKind.teamSales
              ? ((r['team_name'] as String? ?? '').isEmpty
                  ? 'Unassigned Team'
                  : r['team_name'] as String)
              : '${r['employee_name']} (${r['role_name']})';
          final prev = bucket[key] ?? (inc: 0.0, base: 0.0);
          bucket[key] = (
            inc: prev.inc + ((r['amount'] as num?)?.toDouble() ?? 0),
            base: prev.base + ((r['base_amount'] as num?)?.toDouble() ?? 0),
          );
        }
        return bucket.entries
            .map((e) => ReportRowItem(
                  title: e.key,
                  subtitle: 'Base: ${AppFormat.inrExact(e.value.base)}',
                  valueText: AppFormat.inrExact(e.value.inc),
                  rawValue: e.value.inc,
                ))
            .toList();

      case AdminReportKind.leads:
      case AdminReportKind.wonLostLeads:
        final rows = await c
            .from('leads')
            .select()
            .gte('lead_date', startIso)
            .lte('lead_date', endIso)
            .order('lead_date', ascending: false);
        final list = List<Map<String, dynamic>>.from(rows as List)
            .where((l) =>
                kind == AdminReportKind.leads ||
                l['status'] == 'won' ||
                l['status'] == 'lost')
            .toList();
        return list
            .map((l) => ReportRowItem(
                  title: '${l['lead_number']} • ${l['customer_name']}',
                  subtitle: '${l['requirement']} • ${l['customer_phone']}',
                  valueText: (l['status'] as String? ?? '').toUpperCase(),
                  rawValue: 1,
                ))
            .toList();

      case AdminReportKind.inventory:
        final rows = await c
            .from('inventory')
            .select('quantity, low_stock_threshold, item_variants(variant_name, items(name))')
            .order('quantity');
        return (rows as List).map((r) {
          final v = r['item_variants'] as Map<String, dynamic>?;
          final item = v?['items'] as Map<String, dynamic>?;
          final qty = (r['quantity'] as num?)?.toDouble() ?? 0;
          return ReportRowItem(
            title: '${item?['name'] ?? ''} — ${v?['variant_name'] ?? ''}',
            subtitle: 'Alert threshold: ${r['low_stock_threshold']}',
            valueText: qty.toStringAsFixed(qty % 1 == 0 ? 0 : 2),
            rawValue: qty,
          );
        }).toList();

      case AdminReportKind.payments:
        final rows = await c
            .from('payments')
            .select('*, bills(bill_number, customer_name)')
            .gte('paid_at', startIso)
            .lte('paid_at', endIso)
            .order('paid_at', ascending: false);
        return (rows as List).map((p) {
          final b = p['bills'] as Map<String, dynamic>?;
          final amt = (p['amount'] as num?)?.toDouble() ?? 0;
          return ReportRowItem(
            title:
                '${b?['bill_number'] ?? '-'} • ${p['method'].toString().toUpperCase()}',
            subtitle: b?['customer_name'] as String? ?? '',
            valueText: AppFormat.inrExact(amt),
            rawValue: amt,
          );
        }).toList();
    }
  }
}

final reportsRepositoryProvider = Provider<ReportsRepository>(
  (ref) => const ReportsRepository(),
);

class ReportsAdminScreen extends ConsumerStatefulWidget {
  const ReportsAdminScreen({super.key});

  @override
  ConsumerState<ReportsAdminScreen> createState() => _ReportsAdminScreenState();
}

class _ReportsAdminScreenState extends ConsumerState<ReportsAdminScreen> {
  AdminReportKind _kind = AdminReportKind.dailySales;
  DateTime _start = DateTime.now().subtract(const Duration(days: 30));
  DateTime _end = DateTime.now();
  bool _loading = false;
  String? _error;
  List<ReportRowItem> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref
          .read(reportsRepositoryProvider)
          .runReport(kind: _kind, start: _start, end: _end);
      setState(() => _rows = rows);
    } catch (e) {
      setState(() => _error = SupabaseService.readableError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDates() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (picked != null) {
      setState(() {
        _start = picked.start;
        _end = picked.end;
      });
      await _load();
    }
  }

  Future<void> _exportPdf() async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text(
            '${AppConstants.shopName} — ${_kind.label}',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'Period: ${AppFormat.date(_start)} to ${AppFormat.date(_end)}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: ['Title', 'Details', 'Value'],
            data: _rows
                .map((r) => [r.title, r.subtitle, r.valueText])
                .toList(),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: 'SJ_${_kind.name}.pdf',
    );
  }

  void _exportCsv() {
    final buf = StringBuffer()
      ..writeln('${AppConstants.shopName} - ${_kind.label}')
      ..writeln('Title,Details,Value');
    for (final r in _rows) {
      buf.writeln(
        '${AppFormat.csvCell(r.title)},${AppFormat.csvCell(r.subtitle)},${AppFormat.csvCell(r.valueText)}',
      );
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Excel CSV copied to clipboard.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _rows.fold(0.0, (s, r) => s + r.rawValue);

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: const Text('Reports & Exports'),
        actions: [
          IconButton(
            tooltip: 'Copy Excel CSV',
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: _rows.isEmpty ? null : _exportCsv,
          ),
          IconButton(
            tooltip: 'Export PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _rows.isEmpty ? null : _exportPdf,
          ),
          const BackButton(),
        ],
      ),
      body: RefreshIndicator(
        color: AdminColors.goldDark,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(14),
        children: [
          // Compact single-row filter bar: Report dropdown + Date range button
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<AdminReportKind>(
                  initialValue: _kind,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Report Type',
                    prefixIcon: Icon(Icons.filter_list_rounded, size: 18),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                  items: AdminReportKind.values
                      .map(
                        (k) => DropdownMenuItem(
                          value: k,
                          child: Text(
                            k.label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (k) {
                    if (k != null) {
                      setState(() => _kind = k);
                      _load();
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pickDates,
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AdminColors.goldSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AdminColors.gold.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.date_range_outlined,
                        size: 17,
                        color: AdminColors.goldDark,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${AppFormat.dateShort(_start)}–${AppFormat.dateShort(_end)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const SizedBox(height: 360, child: AdminLoadingView(itemCount: 4))
          else if (_error != null)
            AdminErrorView(error: _error!, onRetry: _load)
          else if (_rows.isEmpty)
            const AdminEmptyView(
              icon: Icons.bar_chart_rounded,
              title: 'No records in selected period',
              subtitle: 'Try adjusting the date range or report type.',
            )
          else ...[
            if (_kind != AdminReportKind.leads &&
                _kind != AdminReportKind.wonLostLeads)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AdminColors.charcoal,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_kind.label} Total',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    Text(
                      _kind == AdminReportKind.inventory
                          ? total.toStringAsFixed(0)
                          : AppFormat.inrExact(total),
                      style: const TextStyle(
                        color: AdminColors.goldLight,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ..._rows.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      r.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: r.subtitle.isNotEmpty
                        ? Text(r.subtitle, style: const TextStyle(fontSize: 12))
                        : null,
                    trailing: Text(
                      r.valueText,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AdminColors.goldDark,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
        ),
      ),
    );
  }
}
