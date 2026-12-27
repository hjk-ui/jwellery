import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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

    final roll80Format = PdfPageFormat(
      80 * PdfPageFormat.mm,
      (160 + items.length * 14).clamp(150, 297) * PdfPageFormat.mm,
      marginAll: 0,
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: roll80Format,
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
          if (_customerName.trim().isNotEmpty &&
              _customerName.trim().toLowerCase() != 'walk-in')
            kvLine('buyer', _customerName.trim()),
          if (custPhone.trim().isNotEmpty) kvLine('phone', custPhone.trim()),
          if (address.trim().isNotEmpty) kvLine('address', address.trim()),
          if (state.trim().isNotEmpty && state.trim() != '0')
            kvLine('state', state.trim()),
          if (gstNo.trim().isNotEmpty) kvLine('gst no', gstNo.trim()),
          pw.SizedBox(height: 6),
          if (items.isNotEmpty) ...[
            for (var idx = 0; idx < items.length; idx++)
              () {
                final it = items[idx];
                final itemName = _pdfSafe(
                  (it['item_name'] as String? ?? 'Item').trim(),
                );
                final varName = _pdfSafe(
                  (it['variant_name'] as String? ?? '').trim(),
                );
                final qty = (it['quantity'] as num?)?.toDouble() ?? 1;
                final wt = (it['weight_grams'] as num?)?.toDouble() ?? 0;
                final pc = (it['piece_count'] as num?)?.toDouble();
                final unitUpper = (it['unit'] as String? ?? 'PC')
                    .trim()
                    .toUpperCase();
                final isGm =
                    unitUpper == 'GR' || unitUpper == 'GM' || wt > 0;
                final effQty = isGm
                    ? (pc != null && pc > 0 ? pc : 1.0)
                    : (pc != null && pc > 0 ? pc : qty);
                final unitShort = isGm ? 'gr' : 'pc';
                final rate = (it['unit_price'] as num?)?.toDouble() ?? 0;
                final gross =
                    (it['gross_amount'] as num?)?.toDouble() ?? (rate * qty);
                final discPct =
                    (it['discount_percent'] as num?)?.toDouble() ?? 0;
                final discAmt =
                    (it['discount_amount'] as num?)?.toDouble() ?? 0;
                final vaAmt =
                    (it['value_addition_amount'] as num?)?.toDouble() ?? 0;
                final taxable =
                    (it['taxable_amount'] as num?)?.toDouble() ??
                    (gross + vaAmt - discAmt);
                final gstAmt = (it['gst_amount'] as num?)?.toDouble() ?? 0;
                final finalLine =
                    (it['final_amount'] as num?)?.toDouble() ??
                    (taxable + gstAmt);
                final rOff = (gross + vaAmt - discAmt) - taxable;
                final salesman = _pdfSafe(
                  (it['salesman_name'] as String? ?? '').trim(),
                );
                final helper = _pdfSafe(
                  (it['helper_name'] as String? ?? '').trim(),
                );
                final assembler = _pdfSafe(
                  (it['assembler_name'] as String? ?? '').trim(),
                );

                String fShort(double v) =>
                    (v - v.roundToDouble()).abs() < 0.005
                        ? v.round().toString()
                        : v.toStringAsFixed(1);

                final netDelta = vaAmt - discAmt;
                final deltaSign = netDelta < 0 ? '-' : '+';
                final breakdownSpans = <pw.InlineSpan>[];
                final ulStyle = pw.TextStyle(
                  fontSize: 6.2,
                  fontWeight: pw.FontWeight.bold,
                  decoration: pw.TextDecoration.underline,
                );
                const plainStyle = pw.TextStyle(fontSize: 6.2);
                if (discAmt > 0.005) {
                  breakdownSpans.add(
                    pw.TextSpan(
                      text: discPct > 0
                          ? '-${fShort(discPct)}%(${fShort(discAmt)}) '
                          : '-${fShort(discAmt)} ',
                      style: ulStyle,
                    ),
                  );
                  breakdownSpans.add(
                    pw.TextSpan(
                      text: '=${fShort(gross - discAmt)} ',
                      style: plainStyle,
                    ),
                  );
                }
                if (vaAmt > 0.005) {
                  breakdownSpans.add(
                    pw.TextSpan(
                      text: '+VA${fShort(vaAmt)} ',
                      style: ulStyle,
                    ),
                  );
                }
                if (rOff.abs() > 0.05) {
                  breakdownSpans.add(
                    pw.TextSpan(
                      text: rOff > 0
                          ? '-R.off${fShort(rOff)}'
                          : '+R.off${fShort(rOff.abs())}',
                      style: ulStyle,
                    ),
                  );
                }

                return pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 3.5,
                  ),
                  decoration: pw.BoxDecoration(
                    border: pw.Border(
                      top: idx == 0
                          ? const pw.BorderSide(
                              color: PdfColors.grey700,
                              width: 0.7,
                            )
                          : pw.BorderSide.none,
                      left: const pw.BorderSide(
                        color: PdfColors.grey500,
                        width: 0.5,
                      ),
                      right: const pw.BorderSide(
                        color: PdfColors.grey500,
                        width: 0.5,
                      ),
                      bottom: const pw.BorderSide(
                        color: PdfColors.grey500,
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      // Line 1: 3> Silver jewellery @ 6250x10pc=62500
                      pw.RichText(
                        text: pw.TextSpan(
                          children: [
                            pw.TextSpan(
                              text: '${idx + 1}> $itemName',
                              style: pw.TextStyle(
                                fontSize: 7.5,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.TextSpan(
                              text:
                                  ' @ ${fShort(rate)}x${fShort(isGm && wt > 0 ? wt : effQty)}$unitShort=${fShort(gross)}',
                              style: const pw.TextStyle(fontSize: 6.2),
                            ),
                          ],
                        ),
                      ),
                      // Line 2: underlined breakdown (-50%(31250) =31250 +VA100 -R.off100)
                      if (breakdownSpans.isNotEmpty) ...[
                        pw.SizedBox(height: 1),
                        pw.RichText(
                          text: pw.TextSpan(children: breakdownSpans),
                        ),
                      ],
                      // Line 3: gray variant sub-label (e.g. payal)
                      if (varName.isNotEmpty) ...[
                        pw.SizedBox(height: 1),
                        pw.Text(
                          varName,
                          style: const pw.TextStyle(
                            fontSize: 6,
                            color: PdfColors.grey600,
                          ),
                        ),
                      ],
                      pw.SizedBox(height: 1.5),
                      // Line 4: 6250.00 X 10.00 PC = 62500.00 - 37500.00 = 25000.00 + 750.00 = 25750.00
                      pw.FittedBox(
                        fit: pw.BoxFit.scaleDown,
                        alignment: pw.Alignment.centerLeft,
                        child: pw.Row(
                          children: [
                            pw.Text(
                              '${rate.toStringAsFixed(2)} X ${effQty.toStringAsFixed(2)} $unitUpper = ${gross.toStringAsFixed(2)} $deltaSign ',
                              style: const pw.TextStyle(fontSize: 6.0),
                            ),
                            pw.Text(
                              netDelta.abs().toStringAsFixed(2),
                              style: pw.TextStyle(
                                fontSize: 6.0,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.Text(
                              ' = ${taxable.toStringAsFixed(2)} + ${gstAmt.toStringAsFixed(2)} = ${finalLine.toStringAsFixed(2)}',
                              style: const pw.TextStyle(fontSize: 6.0),
                            ),
                          ],
                        ),
                      ),
                      // Line 5: staff row (salesman | helper | assembler)
                      if (salesman.isNotEmpty ||
                          helper.isNotEmpty ||
                          assembler.isNotEmpty) ...[
                        pw.SizedBox(height: 1.5),
                        pw.Row(
                          children: [
                            pw.Expanded(
                              child: pw.Text(
                                salesman,
                                style: const pw.TextStyle(fontSize: 6.0),
                              ),
                            ),
                            pw.Expanded(
                              child: pw.Text(
                                helper,
                                textAlign: pw.TextAlign.center,
                                style: const pw.TextStyle(fontSize: 6.0),
                              ),
                            ),
                            pw.Expanded(
                              child: pw.Text(
                                assembler,
                                textAlign: pw.TextAlign.right,
                                style: const pw.TextStyle(fontSize: 6.0),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              }(),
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
                if (balanceDue > 0.01)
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
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _IncentivePdfPreviewScreen(
            bytes: bytes,
            fileName: '${_billNo}_incentive.pdf',
            title: 'Bill $_billNo Preview',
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
        actions: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                ref.read(adminShellTabProvider.notifier).setTab(0);
              }
            },
          ),
        ],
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

class _IncentivePdfPreviewScreen extends StatefulWidget {
  final Uint8List bytes;
  final String fileName;
  final String title;

  const _IncentivePdfPreviewScreen({
    required this.bytes,
    required this.fileName,
    required this.title,
  });

  @override
  State<_IncentivePdfPreviewScreen> createState() =>
      _IncentivePdfPreviewScreenState();
}

class _IncentivePdfPreviewScreenState
    extends State<_IncentivePdfPreviewScreen> {
  final List<Uint8List> _pages = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _renderPages();
  }

  Future<void> _renderPages() async {
    try {
      final rendered = <Uint8List>[];
      await for (final page in Printing.raster(widget.bytes, dpi: 200)) {
        rendered.add(await page.toPng());
      }
      if (mounted) {
        setState(() {
          _pages
            ..clear()
            ..addAll(rendered);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _share() async {
    try {
      await Printing.sharePdf(
        bytes: widget.bytes,
        filename: widget.fileName,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Share failed: $e')),
        );
      }
    }
  }

  Future<void> _print() async {
    try {
      await Printing.layoutPdf(
        onLayout: (_) async => widget.bytes,
        name: widget.fileName,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Print failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminColors.background,
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Share',
            icon: const Icon(Icons.share_rounded),
            onPressed: _share,
          ),
          IconButton(
            tooltip: 'Print',
            icon: const Icon(Icons.print_rounded),
            onPressed: _print,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Could not preview PDF: $_error',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.5,
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: _pages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, idx) => Center(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AdminColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.memory(_pages[idx], fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(
            color: AdminColors.surface,
            border: Border(top: BorderSide(color: AdminColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _share,
                    icon: const Icon(Icons.share_rounded),
                    label: const Text(
                      'Share',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3E6E58),
                    ),
                    onPressed: _print,
                    icon: const Icon(Icons.print_rounded),
                    label: const Text(
                      'Print',
                      style: TextStyle(fontWeight: FontWeight.w800),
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
