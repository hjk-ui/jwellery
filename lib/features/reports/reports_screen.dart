import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/app_constants.dart';
import '../../core/data/admin_static_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';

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
    final store = AdminStaticStore.instance;
    final startDt = DateTime(start.year, start.month, start.day);
    final endDt = DateTime(end.year, end.month, end.day, 23, 59, 59);
    bool inRange(String? iso) {
      final dt = DateTime.tryParse(iso ?? '');
      if (dt == null) return true;
      return !dt.isBefore(startDt) && !dt.isAfter(endDt);
    }

    switch (kind) {
      case AdminReportKind.dailySales:
      case AdminReportKind.monthlySales:
      case AdminReportKind.bills:
      case AdminReportKind.gst:
        final list = store.bills
            .where((b) =>
                b['status'] != 'cancelled' && inRange(b['bill_date'] as String?))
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
            bucket[key] = (bucket[key] ?? 0) +
                ((b['final_amount'] as num?)?.toDouble() ?? 0);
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
        final bucket = <String, ({double sales, double qty})>{};
        for (final b in store.bills) {
          if (b['status'] == 'cancelled') continue;
          if (!inRange(b['bill_date'] as String?)) continue;
          for (final r in (b['bill_items'] as List? ?? [])) {
            final row = r as Map<String, dynamic>;
            final key = kind == AdminReportKind.itemSales
                ? row['item_name'] as String? ?? 'Item'
                : row['category_name'] as String? ?? 'Category';
            final prev = bucket[key] ?? (sales: 0.0, qty: 0.0);
            bucket[key] = (
              sales:
                  prev.sales + ((row['final_amount'] as num?)?.toDouble() ?? 0),
              qty: prev.qty + ((row['quantity'] as num?)?.toDouble() ?? 0),
            );
          }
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
        final bucket = <String, ({double inc, double base})>{};
        for (final r in store.incentiveTransactions) {
          if (r['status'] == 'reversed') continue;
          if (!inRange(r['created_at'] as String?)) continue;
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
        final list = store.leads
            .where((l) =>
                inRange(l['lead_date'] as String?) &&
                (kind == AdminReportKind.leads ||
                    l['status'] == 'won' ||
                    l['status'] == 'lost'))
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
        return store.inventory.map((r) {
          final v = store.findById(store.variants, r['variant_id'] as String?);
          final item = store.findById(store.items, v?['item_id'] as String?);
          final qty = (r['quantity'] as num?)?.toDouble() ?? 0;
          return ReportRowItem(
            title: '${item?['name'] ?? ''} — ${v?['variant_name'] ?? ''}',
            subtitle: 'Alert threshold: ${r['low_stock_threshold']}',
            valueText: qty.toStringAsFixed(qty % 1 == 0 ? 0 : 2),
            rawValue: qty,
          );
        }).toList();

      case AdminReportKind.payments:
        return store.payments
            .where((p) => inRange(p['paid_at'] as String?))
            .map((p) {
          final b = store.findById(store.bills, p['bill_id'] as String?);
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
      appBar: AppBar(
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
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: AdminReportKind.values.map((k) {
              final sel = k == _kind;
              return ChoiceChip(
                label: Text(k.label, style: const TextStyle(fontSize: 12)),
                selected: sel,
                selectedColor: AdminColors.goldSoft,
                onSelected: (_) {
                  setState(() => _kind = k);
                  _load();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.date_range_outlined,
                  color: AdminColors.goldDark),
              title: Text(
                '${AppFormat.date(_start)}  →  ${AppFormat.date(_end)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: TextButton(
                onPressed: _pickDates,
                child: const Text('Change'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const AdminLoadingView()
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
    );
  }
}
