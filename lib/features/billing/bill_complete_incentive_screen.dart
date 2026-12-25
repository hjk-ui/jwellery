import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/admin_shell.dart';
import 'billing_admin_screen.dart';

class BillCompleteIncentiveScreen extends StatefulWidget {
  final Map<String, dynamic> bill;
  final List<Map<String, dynamic>> incentiveShares;
  final int itemCount;
  final Future<Map<String, dynamic>>? saveFuture;

  const BillCompleteIncentiveScreen({
    super.key,
    required this.bill,
    required this.incentiveShares,
    required this.itemCount,
    this.saveFuture,
  });

  @override
  State<BillCompleteIncentiveScreen> createState() =>
      _BillCompleteIncentiveScreenState();
}

class _BillCompleteIncentiveScreenState
    extends State<BillCompleteIncentiveScreen> {
  bool _busy = false;
  late Map<String, dynamic> _bill;
  late List<Map<String, dynamic>> _shares;
  late bool _saving;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _bill = widget.bill;
    _shares = widget.incentiveShares;
    _saving = widget.saveFuture != null;
    if (widget.saveFuture != null) {
      widget.saveFuture!.then((saved) {
        if (!mounted) return;
        setState(() {
          _bill = {...widget.bill, ...saved};
          _shares = List<Map<String, dynamic>>.from(
            saved['incentive_shares'] as List? ?? const [],
          );
          _saving = false;
        });
      }).catchError((Object e) {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _saveError = e.toString();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save bill: $e')),
        );
      });
    }
  }

  String get _billNo => _bill['bill_number'] as String? ?? 'BILL';
  String get _customerName =>
      (_bill['customer_name'] as String? ?? 'Walk-in').trim();
  double get _finalAmt => (_bill['final_amount'] as num?)?.toDouble() ?? 0;

  double get _totalIncentive => _shares.fold<double>(
    0,
    (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0),
  );

  String _pdfSafe(String s) => s
      .replaceAll('—', '-')
      .replaceAll('–', '-')
      .replaceAll('₹', 'Rs.')
      .replaceAll('•', '*')
      .replaceAll(RegExp(r'[^\x00-\x7F]'), ' ');

  Future<Uint8List> _buildIncentivePdf() async {
    final billId = (_bill['id'] as String? ?? '').trim();
    if (billId.isNotEmpty) {
      await BillApprovalStore.markPdfGenerated(billId);
    }
    final doc = pw.Document();
    final items = List<Map<String, dynamic>>.from(
      _bill['bill_items'] as List? ?? const [],
    );
    final custPhone = (_bill['customer_phone'] as String? ?? '').trim();
    final notes = (_bill['notes'] as String? ?? '').trim();

    String extractTag(String prefix) {
      for (final part in notes.split('|')) {
        final t = part.trim();
        if (t.toLowerCase().startsWith(prefix.toLowerCase())) {
          return t.substring(prefix.length).trim();
        }
      }
      return '';
    }

    final address = (_bill['address'] as String? ?? '').trim().isNotEmpty
        ? (_bill['address'] as String).trim()
        : extractTag('Address:');
    final state = (_bill['state'] as String? ?? '').trim().isNotEmpty
        ? (_bill['state'] as String).trim()
        : extractTag('State:');
    final gstNo = (_bill['gstin'] as String? ?? '').trim().isNotEmpty
        ? (_bill['gstin'] as String).trim()
        : extractTag('GSTIN:');
    final promiseDate =
        (_bill['promise_date'] as String? ?? '').trim().isNotEmpty
        ? (_bill['promise_date'] as String).trim()
        : extractTag('Promise Date:');

    final upiAmt = (_bill['upi_amount'] as num?)?.toDouble() ?? 0;
    final cashAmt = (_bill['cash_amount'] as num?)?.toDouble() ?? 0;
    final bankAmt = (_bill['bank_amount'] as num?)?.toDouble() ?? 0;
    final cardAmt = (_bill['card_amount'] as num?)?.toDouble() ?? 0;
    final paidAmt = (_bill['paid_amount'] as num?)?.toDouble() ??
        (upiAmt + cashAmt + bankAmt + cardAmt);
    final balanceDue = (_finalAmt - paidAmt).clamp(0.0, double.infinity);
    final savedAmt =
        (_bill['total_discount'] as num?)?.toDouble() ??
        items.fold<double>(
          0,
          (s, it) => s + ((it['discount_amount'] as num?)?.toDouble() ?? 0),
        );
    final billerName = (_bill['biller_name'] as String? ?? '').trim();
    final cashierName = (_bill['cashier_name'] as String? ?? '').trim();
    final billDt =
        DateTime.tryParse(_bill['bill_date'] as String? ?? '') ??
        DateTime.tryParse(_bill['created_at'] as String? ?? '') ??
        DateTime.now();
    final dateStr =
        '${billDt.day.toString().padLeft(2, '0')}/${billDt.month.toString().padLeft(2, '0')}/${(billDt.year % 100).toString().padLeft(2, '0')}';

    pw.Widget kvLine(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 85,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 10.5)),
          ),
          pw.Expanded(
            child: pw.Text(
              _pdfSafe(value),
              style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    pw.Widget rightStat(String label, String value, {bool bold = false}) =>
        pw.Container(
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.6),
            ),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                flex: 3,
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      right: pw.BorderSide(
                        color: PdfColors.grey600,
                        width: 0.7,
                      ),
                    ),
                  ),
                  child: pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: bold
                          ? pw.FontWeight.bold
                          : pw.FontWeight.normal,
                    ),
                  ),
                ),
              ),
              pw.Expanded(
                flex: 2,
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: pw.Text(
                    _pdfSafe(value),
                    textAlign: pw.TextAlign.right,
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: bold
                          ? pw.FontWeight.bold
                          : pw.FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        build: (_) => [
          pw.Text(
            'subhash jewellers',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'scf 31-32 sector 8.b inner market chandigarh',
            style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'ph 7087140688',
            style: const pw.TextStyle(fontSize: 10.5),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Row(
                children: [
                  pw.SizedBox(
                    width: 85,
                    child: pw.Text(
                      'date',
                      style: const pw.TextStyle(fontSize: 10.5),
                    ),
                  ),
                  pw.Text(dateStr, style: const pw.TextStyle(fontSize: 10.5)),
                ],
              ),
              pw.Text(
                _pdfSafe('V.no $_billNo'),
                style: pw.TextStyle(
                  fontSize: 10.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
          kvLine('buyer', _customerName),
          kvLine('mobile no', custPhone),
          kvLine('address', address),
          kvLine('state', state == '0' ? '' : state),
          kvLine('gst no', gstNo),
          kvLine('phone', custPhone),
          pw.SizedBox(height: 12),
          if (items.isNotEmpty) ...[
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9.5),
              headers: ['Item', 'Qty', 'Rate', 'Disc', 'GST', 'Total'],
              data: items
                  .map(
                    (i) => [
                      _pdfSafe(
                        '${i['item_name'] ?? ''}${(i['variant_name'] as String? ?? '').isNotEmpty ? ' (${i['variant_name']})' : ''}',
                      ),
                      _pdfSafe('${i['quantity'] ?? 1} ${i['unit'] ?? ''}'),
                      ((i['unit_price'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(0),
                      ((i['discount_amount'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(0),
                      ((i['gst_amount'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(0),
                      ((i['final_amount'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(0),
                    ],
                  )
                  .toList(),
            ),
            pw.SizedBox(height: 14),
          ],
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              width: 220,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey700, width: 0.9),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  rightStat('total =', _finalAmt.toStringAsFixed(0), bold: true),
                  if (upiAmt > 0) rightStat('upi', upiAmt.toStringAsFixed(0)),
                  if (cashAmt > 0) rightStat('cash', cashAmt.toStringAsFixed(0)),
                  if (bankAmt > 0) rightStat('bank', bankAmt.toStringAsFixed(0)),
                  if (cardAmt > 0) rightStat('card', cardAmt.toStringAsFixed(0)),
                  rightStat('balance', balanceDue.toStringAsFixed(0)),
                  if (promiseDate.isNotEmpty)
                    rightStat('promise date', promiseDate),
                  if (billerName.isNotEmpty) rightStat('biller', billerName),
                  if (cashierName.isNotEmpty) rightStat('cashier', cashierName),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 14),
          if (savedAmt.round() > 0) ...[
            pw.Center(
              child: pw.Text(
                'you saved = ${savedAmt.toStringAsFixed(0)}',
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 4),
          ],
          pw.Center(
            child: pw.Text(
              'thanks for shopping',
              style: const pw.TextStyle(fontSize: 10.5),
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'terms & conditions',
            style: pw.TextStyle(
              fontSize: 10.5,
              decoration: pw.TextDecoration.underline,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'goods once sold will not be taken back',
            style: const pw.TextStyle(fontSize: 9.5),
          ),
          pw.Text(
            'all disputes are subject to chandigarh jurisdiction only',
            style: const pw.TextStyle(fontSize: 9.5),
          ),
          pw.Text(
            'no guarantee, no warranty, no return, no exchange, no repair',
            style: const pw.TextStyle(fontSize: 9.5),
          ),
        ],
      ),
    );
    return doc.save();
  }

  String _buildWhatsAppText() {
    final buf = StringBuffer()
      ..writeln('*${AppConstants.shopName} — Bill & Incentive*')
      ..writeln('Bill #: $_billNo')
      ..writeln('Customer: $_customerName')
      ..writeln('Bill Total: ${AppFormat.inrExact(_finalAmt)}')
      ..writeln('Items: ${widget.itemCount}');
    if (_shares.isNotEmpty) {
      buf.writeln('\n*Incentives:*');
      for (final r in _shares) {
        final amt = (r['amount'] as num?)?.toDouble() ?? 0;
        buf.writeln(
          '• ${r['item_name']} — ${r['employee_name']} (${r['role_name']}): ${AppFormat.inrExact(amt)}',
        );
      }
    }
    buf.writeln('\n*Total Incentive: ${AppFormat.inrExact(_totalIncentive)}*');
    return buf.toString();
  }

  Future<void> _onShareAndPrint() async {
    setState(() => _busy = true);
    try {
      if (_saving && widget.saveFuture != null) {
        try {
          final saved = await widget.saveFuture!;
          if (mounted) {
            setState(() {
              _bill = {...widget.bill, ...saved};
              _shares = List<Map<String, dynamic>>.from(
                saved['incentive_shares'] as List? ?? _shares,
              );
              _saving = false;
            });
          }
        } catch (_) {}
      }
      final bytes = await _buildIncentivePdf();
      // 1. First print the incentive
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: '${_billNo}_incentive.pdf',
      );
      if (!mounted) return;

      // 2. Then show the share popup sheet (WhatsApp & other apps)
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AdminColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (sheetCtx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Share Incentive & Bill',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.charcoal,
                  ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AdminColors.successSoft,
                    child: Icon(Icons.share_rounded, color: AdminColors.success),
                  ),
                  title: const Text(
                    'Share PDF (WhatsApp & Other Apps)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Opens WhatsApp, Gmail, Telegram & installed apps',
                  ),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await Printing.sharePdf(
                      bytes: bytes,
                      filename: '${_billNo}_incentive.pdf',
                    );
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AdminColors.goldSoft,
                    child: Icon(
                      Icons.chat_outlined,
                      color: AdminColors.goldDark,
                    ),
                  ),
                  title: const Text(
                    'Send Summary on WhatsApp',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Share text summary directly to WhatsApp'),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    final uri = Uri.parse(
                      'https://wa.me/?text=${Uri.encodeComponent(_buildWhatsAppText())}',
                    );
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: const Text('Bill Incentive'),
        actions: const [BackButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: _saveError != null
                ? AdminColors.dangerSoft
                : AdminColors.successSoft,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: _saveError != null
                        ? AdminColors.danger
                        : AdminColors.success,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            _saveError != null
                                ? Icons.error_outline_rounded
                                : Icons.check_rounded,
                            color: Colors.white,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _saveError != null
                              ? 'Bill Save Error'
                              : (_saving
                                    ? 'Completing & Saving Bill...'
                                    : 'Bill Completed Successfully'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_billNo • $_customerName • ${AppFormat.inrExact(_finalAmt)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.charcoalSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Bill Incentive Summary',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AdminColors.goldSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Total: ${AppFormat.inrExact(_totalIncentive)}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  if (_shares.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          'No staff incentives assigned for these products.',
                          style: TextStyle(color: AdminColors.muted),
                        ),
                      ),
                    )
                  else ...[
                    // 1. Easy Staff-wise Summary: how much each person gets
                    Builder(
                      builder: (_) {
                        final byEmp =
                            <
                              String,
                              ({
                                String name,
                                Set<String> roles,
                                Set<String> items,
                                double total,
                              })
                            >{};
                        for (final r in _shares) {
                          final name =
                              (r['employee_name'] as String? ?? 'Staff').trim();
                          final key = name.toLowerCase();
                          final role = (r['role_name'] as String? ?? '').trim();
                          final item = (r['item_name'] as String? ?? '').trim();
                          final amt = (r['amount'] as num?)?.toDouble() ?? 0;
                          final prev = byEmp[key];
                          if (prev == null) {
                            byEmp[key] = (
                              name: name,
                              roles: {if (role.isNotEmpty) role},
                              items: {if (item.isNotEmpty) item},
                              total: amt,
                            );
                          } else {
                            if (role.isNotEmpty) prev.roles.add(role);
                            if (item.isNotEmpty) prev.items.add(item);
                            byEmp[key] = (
                              name: prev.name,
                              roles: prev.roles,
                              items: prev.items,
                              total: prev.total + amt,
                            );
                          }
                        }
                        final empSummaries = byEmp.values.toList()
                          ..sort((a, b) => b.total.compareTo(a.total));

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Staff Earnings',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.muted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            for (final emp in empSummaries)
                              Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AdminColors.border),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            emp.name,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: AdminColors.charcoal,
                                            ),
                                          ),
                                          if (emp.roles.isNotEmpty ||
                                              emp.items.isNotEmpty)
                                            Text(
                                              '${emp.roles.join(', ')}${emp.roles.isNotEmpty && emp.items.isNotEmpty ? ' • ' : ''}${emp.items.join(', ')}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AdminColors.muted,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AdminColors.successSoft,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        AppFormat.inrExact(emp.total),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.success,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    // 2. Item-wise Breakdown Table
                    const Text(
                      'Item-wise Breakdown',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: AdminColors.border),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          Container(
                            color: AdminColors.surfaceAlt,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 7,
                            ),
                            child: const Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    'Item',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 4,
                                  child: Text(
                                    'Staff (Role)',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    '%',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'Amt',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          for (var i = 0; i < _shares.length; i++)
                            Container(
                              color: i.isEven
                                  ? AdminColors.surface
                                  : AdminColors.background,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 7,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      '${_shares[i]['item_name'] ?? ''}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 4,
                                    child: Text(
                                      '${_shares[i]['employee_name'] ?? ''} (${_shares[i]['role_name'] ?? ''})',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AdminColors.muted,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '${((_shares[i]['percentage_applied'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)}%',
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      AppFormat.inrExact(
                                        (_shares[i]['amount'] as num?)
                                                ?.toDouble() ??
                                            0,
                                      ),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.success,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: const BoxDecoration(
            color: AdminColors.surface,
            border: Border(top: BorderSide(color: AdminColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AdminColors.goldDark,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: _busy ? null : _onShareAndPrint,
                    icon: const Icon(Icons.print_rounded, size: 17),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Share / Print',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AdminColors.danger),
                    ),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(
                      'Exit',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AdminColors.danger,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3E6E58),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Another Bill',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
