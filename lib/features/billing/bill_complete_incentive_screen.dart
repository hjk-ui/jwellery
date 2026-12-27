import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/admin_shell.dart';
import 'billing_admin_screen.dart';

class BillCompleteIncentiveScreen extends ConsumerStatefulWidget {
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
  ConsumerState<BillCompleteIncentiveScreen> createState() =>
      _BillCompleteIncentiveScreenState();
}

class _BillCompleteIncentiveScreenState
    extends ConsumerState<BillCompleteIncentiveScreen> {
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

  double get _totalPieces {
    final items = List<Map<String, dynamic>>.from(
      _bill['bill_items'] as List? ?? const [],
    );
    if (items.isNotEmpty) {
      final sum = items.fold<double>(
        0,
        (s, it) =>
            s +
            ((it['piece_count'] as num?)?.toDouble() ??
                (it['quantity'] as num?)?.toDouble() ??
                1),
      );
      if (sum > 0) return sum;
    }
    return widget.itemCount.toDouble();
  }

  String _fmtPc(double v) => (v - v.roundToDouble()).abs() < 0.005
      ? v.round().toString()
      : v.toStringAsFixed(1);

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
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 52,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 7.5)),
          ),
          pw.Expanded(
            child: pw.Text(
              _pdfSafe(value),
              style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    pw.Widget rightStat(String label, String value, {bool bold = false}) =>
        pw.Container(
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
            ),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                flex: 3,
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2.5,
                  ),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      right: pw.BorderSide(
                        color: PdfColors.grey600,
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 7.5,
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
                    horizontal: 5,
                    vertical: 2.5,
                  ),
                  child: pw.Text(
                    _pdfSafe(value),
                    textAlign: pw.TextAlign.right,
                    style: pw.TextStyle(
                      fontSize: 7.5,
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
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        build: (_) => [
          pw.Center(
            child: pw.Text(
              'subhash jewellers',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 1.5),
          pw.Center(
            child: pw.Text(
              'scf 31-32 sector 8.b inner market chandigarh',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Center(
            child: pw.Text(
              'ph 7087140688',
              style: const pw.TextStyle(fontSize: 7.2),
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Divider(thickness: 0.6),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'date: $dateStr',
                style: const pw.TextStyle(fontSize: 7.5),
              ),
              pw.Text(
                _pdfSafe('V.no $_billNo'),
                style: pw.TextStyle(
                  fontSize: 7.5,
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
          pw.SizedBox(height: 6),
          if (items.isNotEmpty) ...[
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 6.2,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 6.2),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 2,
                vertical: 2,
              ),
              headerPadding: const pw.EdgeInsets.symmetric(
                horizontal: 2,
                vertical: 2.5,
              ),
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
            () {
              double pcOnly = 0;
              double gmPcs = 0;
              double gmWt = 0;
              double sumGross = 0;
              double sumDisc = 0;
              double sumVa = 0;
              double sumTaxable = 0;
              double sumGst = 0;
              double sumFinal = 0;
              for (final i in items) {
                final u = (i['unit'] as String? ?? '').trim().toLowerCase();
                final wt = (i['weight_grams'] as num?)?.toDouble() ?? 0;
                final q = (i['quantity'] as num?)?.toDouble() ?? 1;
                final pc = (i['piece_count'] as num?)?.toDouble();
                final isGm = u == 'gr' || u == 'gm' || wt > 0;
                final effPc = isGm
                    ? (pc != null && pc > 0 ? pc : 1.0)
                    : (pc != null && pc > 0 ? pc : q);
                if (isGm) {
                  gmPcs += effPc;
                  gmWt += wt > 0 ? wt : q;
                } else {
                  pcOnly += effPc;
                }
                final r = (i['unit_price'] as num?)?.toDouble() ?? 0;
                sumGross +=
                    (i['gross_amount'] as num?)?.toDouble() ?? (r * q);
                sumDisc += (i['discount_amount'] as num?)?.toDouble() ?? 0;
                sumVa +=
                    (i['value_addition_amount'] as num?)?.toDouble() ?? 0;
                sumTaxable += (i['taxable_amount'] as num?)?.toDouble() ?? 0;
                sumGst += (i['gst_amount'] as num?)?.toDouble() ?? 0;
                sumFinal += (i['final_amount'] as num?)?.toDouble() ?? 0;
              }
              final totPc = pcOnly + gmPcs;
              String f(double v) =>
                  (v - v.roundToDouble()).abs() < 0.005
                      ? v.round().toString()
                      : v.toStringAsFixed(1);
              final qText = (pcOnly > 0 && gmPcs > 0)
                  ? '${f(pcOnly)} pc +${f(gmPcs)} pc (${f(gmWt)}gr)= ${f(totPc)} pc'
                  : (gmPcs > 0
                        ? '${f(gmPcs)} pc (${f(gmWt)}gr)'
                        : '${f(totPc)} pc');
              final delta = sumVa - sumDisc;
              final dText = delta < 0
                  ? delta.toStringAsFixed(0)
                  : '+${delta.toStringAsFixed(0)}';
              return pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 3,
                  vertical: 3,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey200,
                  border: pw.Border.all(color: PdfColors.grey700, width: 0.6),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      flex: 28,
                      child: pw.Text(
                        qText,
                        style: pw.TextStyle(
                          fontSize: 5.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.Expanded(
                      flex: 10,
                      child: pw.Text(
                        (sumGross + sumVa).toStringAsFixed(0),
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: 5.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.Expanded(
                      flex: 9,
                      child: pw.Text(
                        dText,
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: 5.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.Expanded(
                      flex: 11,
                      child: pw.Text(
                        '=${sumTaxable.toStringAsFixed(1)}',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: 5.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.Expanded(
                      flex: 9,
                      child: pw.Text(
                        '+${sumGst.toStringAsFixed(1)}',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: 5.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.Expanded(
                      flex: 11,
                      child: pw.Text(
                        '=${sumFinal.round()}',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: 5.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }(),
            pw.SizedBox(height: 8),
          ],
          pw.Container(
            width: double.infinity,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey700, width: 0.7),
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
          pw.SizedBox(height: 8),
          if (savedAmt.round() > 0) ...[
            pw.Center(
              child: pw.Text(
                'you saved = ${savedAmt.toStringAsFixed(0)}',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 2),
          ],
          pw.Center(
            child: pw.Text(
              'thanks for shopping',
              style: const pw.TextStyle(fontSize: 7.5),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'terms & conditions',
            style: pw.TextStyle(
              fontSize: 7.2,
              decoration: pw.TextDecoration.underline,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'goods once sold will not be taken back',
            style: const pw.TextStyle(fontSize: 6.5),
          ),
          pw.Text(
            'all disputes are subject to chandigarh jurisdiction only',
            style: const pw.TextStyle(fontSize: 6.5),
          ),
          pw.Text(
            'no guarantee, no warranty, no return, no exchange, no repair',
            style: const pw.TextStyle(fontSize: 6.5),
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
                          'Total: ${_fmtPc(_totalPieces)} pc',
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
                  if (_shares.isEmpty &&
                      (_bill['bill_items'] as List? ?? const []).isEmpty)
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
                    _buildRoleMatrixTable(),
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
                    onPressed: () {
                      ref.read(adminShellTabProvider.notifier).setTab(0);
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    },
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
                    onPressed: () {
                      ref.read(adminShellTabProvider.notifier).setTab(2);
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    },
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

  Widget _buildRoleMatrixTable() {
    const roleOrder = <({String code, String label})>[
      (code: 'rm', label: 'RM'),
      (code: 'receptionist', label: 'RECEPTIONIST'),
      (code: 'team', label: 'TEAM'),
      (code: 'incharge', label: 'INCHARGE'),
      (code: 'consultant', label: 'CONSULTANT'),
      (code: 'salesman', label: 'SALESMAN'),
      (code: 'helper', label: 'HELPER'),
      (code: 'assembler', label: 'ASSEMBLER'),
      (code: 'biller', label: 'BILLER'),
      (code: 'cashier', label: 'CASHIER'),
      (code: 'all_team_members', label: 'all members'),
    ];

    String normRole(Map<String, dynamic> r) {
      final code = (r['role_code'] as String? ?? '').trim().toLowerCase();
      if (code.isNotEmpty) return code;
      final name = (r['role_name'] as String? ?? '').trim().toLowerCase();
      if (name.contains('all')) return 'all_team_members';
      if (name.contains('recept')) return 'receptionist';
      if (name.contains('bill')) return 'biller';
      return name;
    }

    const splitRoles = {'salesman', 'helper', 'assembler'};
    final billItems = List<Map<String, dynamic>>.from(
      _bill['bill_items'] as List? ?? const [],
    );

    // Compute per-role per-worker piece counts directly from bill_items first,
    // so items with 0 incentive still count toward worker pc totals.
    final itemQtyByRoleStaff = <String, Map<String, double>>{
      'salesman': {},
      'helper': {},
      'assembler': {},
    };
    for (final it in billItems) {
      final q =
          (it['piece_count'] as num?)?.toDouble() ??
          (it['quantity'] as num?)?.toDouble() ??
          1.0;
      void addItemStaff(String role, String nameKey) {
        final name = (it[nameKey] as String? ?? '').trim().toUpperCase();
        if (name.isEmpty) return;
        itemQtyByRoleStaff[role]![name] =
            (itemQtyByRoleStaff[role]![name] ?? 0) + q;
      }

      addItemStaff('salesman', 'salesman_name');
      addItemStaff('helper', 'helper_name');
      addItemStaff('assembler', 'assembler_name');
    }

    final staffCols = <String>[];
    for (final role in ['salesman', 'helper', 'assembler']) {
      for (final emp in itemQtyByRoleStaff[role]!.keys) {
        if (!staffCols.contains(emp)) staffCols.add(emp);
      }
    }
    for (final r in _shares) {
      final rc = normRole(r);
      if (splitRoles.contains(rc)) {
        final emp = (r['employee_name'] as String? ?? '').trim().toUpperCase();
        if (emp.isNotEmpty && !staffCols.contains(emp)) {
          staffCols.add(emp);
        }
      }
    }

    double totalPct = 0;
    final totalByStaff = <String, double>{for (final s in staffCols) s: 0};

    // Precompute per-role data
    final rowData =
        <
          ({
            String code,
            String label,
            double pct,
            String nameCol,
            Map<String, String> staffVals,
          })
        >[];

    for (final role in roleOrder) {
      final matches = _shares.where((r) => normRole(r) == role.code).toList();
      final pct = matches.isNotEmpty
          ? ((matches.first['percentage_applied'] as num?)?.toDouble() ?? 0)
          : 0.0;
      totalPct += pct;

      String nameCol = '';
      final staffVals = <String, String>{for (final s in staffCols) s: ''};

      if (role.code == 'all_team_members') {
        nameCol = 'all members';
      } else if (splitRoles.contains(role.code)) {
        if (role.code == 'salesman') {
          final pcs = _totalPieces;
          nameCol = pcs > 0 ? '${_fmtPc(pcs)} pc' : '';
        }
        final fromItems = itemQtyByRoleStaff[role.code] ?? const {};
        if (fromItems.isNotEmpty) {
          for (final entry in fromItems.entries) {
            final emp = entry.key;
            final qty = entry.value;
            if (staffVals.containsKey(emp)) {
              totalByStaff[emp] = (totalByStaff[emp] ?? 0) + qty;
              staffVals[emp] = _fmtPc(qty);
            }
          }
        } else {
          final qtyByStaff = <String, double>{for (final s in staffCols) s: 0};
          for (final m in matches) {
            final emp = (m['employee_name'] as String? ?? '')
                .trim()
                .toUpperCase();
            final qty =
                (m['piece_count'] as num?)?.toDouble() ??
                (m['quantity'] as num?)?.toDouble() ??
                1.0;
            if (emp.isNotEmpty && staffVals.containsKey(emp)) {
              totalByStaff[emp] = (totalByStaff[emp] ?? 0) + qty;
              qtyByStaff[emp] = (qtyByStaff[emp] ?? 0) + qty;
              staffVals[emp] = _fmtPc(qtyByStaff[emp]!);
            }
          }
        }
      } else {
        final names = matches
            .map((m) => (m['employee_name'] as String? ?? '').trim())
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList();
        if (names.isEmpty) {
          final fallback = switch (role.code) {
            'rm' => (_bill['rm_name'] as String? ?? '').trim(),
            'receptionist' =>
              (_bill['receptionist_name'] as String? ?? '').trim(),
            'team' => (_bill['team_name'] as String? ?? '').trim(),
            'incharge' => (_bill['incharge_name'] as String? ?? '').trim(),
            'consultant' =>
              (_bill['consultant_name'] as String? ?? '').trim(),
            'biller' => (_bill['biller_name'] as String? ?? '').trim(),
            'cashier' => (_bill['cashier_name'] as String? ?? '').trim(),
            _ => '',
          };
          if (fallback.isNotEmpty) names.add(fallback);
        }
        nameCol = names.join(', ');
      }

      rowData.add((
        code: role.code,
        label: role.label,
        pct: pct,
        nameCol: nameCol,
        staffVals: staffVals,
      ));
    }

    const gridSide = BorderSide(color: AdminColors.border, width: 0.8);
    const thickSide = BorderSide(color: AdminColors.charcoal, width: 1.5);
    const cellStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AdminColors.charcoal,
    );
    const hdrStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      color: AdminColors.charcoal,
    );

    Widget boxCell(
      Widget child, {
      required double width,
      Alignment alignment = Alignment.centerLeft,
      bool rightBorder = true,
      bool bottomBorder = true,
      EdgeInsets padding = const EdgeInsets.symmetric(
        horizontal: 6,
        vertical: 5,
      ),
    }) {
      return Container(
        width: width,
        padding: padding,
        alignment: alignment,
        decoration: BoxDecoration(
          border: Border(
            right: rightBorder ? gridSide : BorderSide.none,
            bottom: bottomBorder ? gridSide : BorderSide.none,
          ),
        ),
        child: child,
      );
    }

    const double roleW = 104;
    const double pctW = 54;
    const double nameW = 108;
    const double staffW = 46;
    const double rowH = 32;
    const double footerH = 32;
    final maxStaffNameLen = staffCols.fold<int>(
      0,
      (m, s) => s.length > m ? s.length : m,
    );
    final headerH = (maxStaffNameLen * 7.2 + 20).clamp(48.0, 130.0);

    return Container(
      decoration: BoxDecoration(
        color: AdminColors.surface,
        border: Border.all(color: AdminColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Frozen left column: roles
          SizedBox(
            width: roleW,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: headerH,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                  alignment: Alignment.bottomLeft,
                  decoration: const BoxDecoration(
                    color: AdminColors.surfaceAlt,
                    border: Border(
                      right: gridSide,
                      bottom: thickSide,
                    ),
                  ),
                  child: const Text('roles', style: hdrStyle),
                ),
                for (final row in rowData)
                  Container(
                    height: rowH,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    alignment: Alignment.centerRight,
                    decoration: const BoxDecoration(
                      border: Border(
                        right: gridSide,
                        bottom: gridSide,
                      ),
                    ),
                    child: Text(
                      row.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: cellStyle,
                    ),
                  ),
                Container(
                  height: footerH,
                  decoration: const BoxDecoration(
                    color: AdminColors.surfaceAlt,
                    border: Border(
                      right: gridSide,
                      top: thickSide,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Scrollable right columns: %, NAMES, staff columns
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row with vertical staff names
                  Container(
                    height: headerH,
                    decoration: const BoxDecoration(
                      color: AdminColors.surfaceAlt,
                      border: Border(bottom: thickSide),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        boxCell(
                          const Text('%', style: hdrStyle),
                          width: pctW,
                          alignment: Alignment.bottomRight,
                          bottomBorder: false,
                        ),
                        boxCell(
                          const Text('NAMES', style: hdrStyle),
                          width: nameW,
                          alignment: Alignment.bottomLeft,
                          bottomBorder: false,
                          rightBorder: staffCols.isNotEmpty,
                        ),
                        for (var idx = 0; idx < staffCols.length; idx++)
                          boxCell(
                            RotatedBox(
                              quarterTurns: 3,
                              child: Text(
                                staffCols[idx],
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                            width: staffW,
                            alignment: Alignment.bottomCenter,
                            bottomBorder: false,
                            rightBorder: idx < staffCols.length - 1,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // 11 role rows
                  for (final row in rowData)
                    SizedBox(
                      height: rowH,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          boxCell(
                            Text(
                              '${row.pct == row.pct.roundToDouble() ? row.pct.round() : row.pct.toStringAsFixed(1)}%',
                              textAlign: TextAlign.right,
                              style: cellStyle,
                            ),
                            width: pctW,
                            alignment: Alignment.centerRight,
                          ),
                          boxCell(
                            Text(
                              row.nameCol,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: splitRoles.contains(row.code)
                                  ? TextAlign.center
                                  : TextAlign.left,
                              style: cellStyle,
                            ),
                            width: nameW,
                            alignment: splitRoles.contains(row.code)
                                ? Alignment.center
                                : Alignment.centerLeft,
                            rightBorder: staffCols.isNotEmpty,
                          ),
                          for (var idx = 0; idx < staffCols.length; idx++)
                            boxCell(
                              Text(
                                row.staffVals[staffCols[idx]] ?? '',
                                textAlign: TextAlign.right,
                                style: cellStyle,
                              ),
                              width: staffW,
                              alignment: Alignment.centerRight,
                              rightBorder: idx < staffCols.length - 1,
                            ),
                        ],
                      ),
                    ),
                  // Footer row: total % & per-staff ₹ totals
                  Container(
                    height: footerH,
                    decoration: const BoxDecoration(
                      color: AdminColors.surfaceAlt,
                      border: Border(top: thickSide),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        boxCell(
                          Text(
                            '${totalPct == totalPct.roundToDouble() ? totalPct.round() : totalPct.toStringAsFixed(1)}%',
                            textAlign: TextAlign.right,
                            style: hdrStyle,
                          ),
                          width: pctW,
                          alignment: Alignment.centerRight,
                          bottomBorder: false,
                        ),
                        boxCell(
                          const SizedBox(),
                          width: nameW,
                          bottomBorder: false,
                          rightBorder: staffCols.isNotEmpty,
                        ),
                        for (var idx = 0; idx < staffCols.length; idx++)
                          boxCell(
                            Text(
                              _fmtPc(totalByStaff[staffCols[idx]] ?? 0),
                              textAlign: TextAlign.right,
                              style: hdrStyle,
                            ),
                            width: staffW,
                            alignment: Alignment.centerRight,
                            bottomBorder: false,
                            rightBorder: idx < staffCols.length - 1,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
