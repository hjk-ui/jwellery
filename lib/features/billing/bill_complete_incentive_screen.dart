import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/admin_shell.dart';
import '../users/employees_repository.dart';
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
  bool _includeIncentiveInPdf = false;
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
    BillItemNoteStore.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    BillLinesSnapshotStore.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    BillStaffMetaStore.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    if (widget.saveFuture != null) {
      widget.saveFuture!
          .then((saved) {
            if (!mounted) return;
            setState(() {
              _bill = {...widget.bill, ...saved};
              _shares = List<Map<String, dynamic>>.from(
                saved['incentive_shares'] as List? ?? const [],
              );
              _saving = false;
            });
          })
          .catchError((Object e, StackTrace st) {
            debugPrint('FAILED TO SAVE BILL: $e\n$st');
            if (!mounted) return;
            setState(() {
              _saving = false;
              _saveError = e.toString();
            });
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Failed to save bill: $e')));
          });
    }
  }

  String get _billNo => _bill['bill_number'] as String? ?? 'BILL';
  String get _customerName {
    final raw = (_bill['customer_name'] as String? ?? '').trim();
    return raw.isEmpty ? 'Walk-in' : raw;
  }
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

  String get _resolvedBillerName {
    final billId = (_bill['id'] as String? ?? '').trim();
    final meta = BillStaffMetaStore.get(billId);
    final fromBill = (_bill['biller_name'] as String? ?? '').trim();
    if (fromBill.isNotEmpty) return fromBill;
    return meta?.billerName ?? '';
  }

  List<Map<String, dynamic>> _enrichedItems() {
    final rawItems = List<Map<String, dynamic>>.from(
      (_bill['bill_items'] as List? ?? const []).map(
        (e) => Map<String, dynamic>.from(e as Map),
      ),
    );
    final employees = ref.read(employeesListProvider).value ?? const [];
    final empNames = {for (final e in employees) e.id: e.fullName};
    final billId = (_bill['id'] as String? ?? '').trim();
    final isHistorical = _bill['_is_historical_version'] == true;
    final snapLines = isHistorical
        ? const <DraftBillLine>[]
        : BillLinesSnapshotStore.linesForBill(billId);
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < rawItems.length; i++) {
      final it = rawItems[i];
      final line = i < snapLines.length ? snapLines[i] : null;
      final smId = ((line?.salesmanId?.isNotEmpty == true
                  ? line!.salesmanId
                  : it['salesman_id'] as String?) ??
              '')
          .trim();
      final hpId = ((line?.helperId?.isNotEmpty == true
                  ? line!.helperId
                  : it['helper_id'] as String?) ??
              '')
          .trim();
      final asmId = ((line?.assemblerId?.isNotEmpty == true
                  ? line!.assemblerId
                  : it['assembler_id'] as String?) ??
              '')
          .trim();
      final rawSm = (it['salesman_name'] as String? ?? '').trim();
      final rawHp = (it['helper_name'] as String? ?? '').trim();
      final rawAsm = (it['assembler_name'] as String? ?? '').trim();
      final staffPatch = <String, dynamic>{
        if (smId.isNotEmpty) 'salesman_id': smId,
        if (hpId.isNotEmpty) 'helper_id': hpId,
        if (asmId.isNotEmpty) 'assembler_id': asmId,
        if (smId.isNotEmpty)
          'salesman_name': empNames[smId] ?? rawSm
        else if (rawSm.isNotEmpty)
          'salesman_name': rawSm,
        if (hpId.isNotEmpty)
          'helper_name': empNames[hpId] ?? rawHp
        else if (rawHp.isNotEmpty)
          'helper_name': rawHp,
        if (asmId.isNotEmpty)
          'assembler_name': empNames[asmId] ?? rawAsm
        else if (rawAsm.isNotEmpty)
          'assembler_name': rawAsm,
      };
      if (line != null) {
        final isDisc = line.less1Percent > 0 || line.less2Percent > 0;
        final rowGross = isDisc
            ? line.totalBeforeLess
            : (line.totalBeforeLess +
                  (line.va1Amt * line.effectiveQty) +
                  line.va2Amt);
        final netDelta = line.taxableValue - rowGross;
        out.add({
          ...it,
          ...staffPatch,
          'piece_count': line.effectivePieces,
          'unit': line.unit.toUpperCase(),
          'quantity': line.effectiveQty,
          'weight_grams': line.weightGrams,
          'unit_price': line.effectiveRate,
          'gross_amount': line.totalBeforeLess,
          'discount_percent': line.less1Percent + line.less2Percent,
          'discount_amount': line.lessTotal,
          'value_addition_percent': line.va1Percent + line.va2Percent,
          'value_addition_amount':
              (line.va1Amt * line.effectiveQty) + line.va2Amt,
          'taxable_amount': line.taxableValue,
          'gst_amount': line.gstAmount,
          'final_amount': line.lineFinalAmount,
          'less1_percent': line.less1Percent,
          'less1_amount': line.less1Amt * line.effectiveQty,
          'after_less1_total': line.afterLess1 * line.effectiveQty,
          'less2_percent': line.less2Percent,
          'less2_amount': line.less2Amt * line.effectiveQty,
          'va1_percent': line.va1Percent,
          'va1_amount': line.va1Amt * line.effectiveQty,
          'after_va1': line.afterVa1,
          'va2_percent': line.va2Percent,
          'va2_amount': line.va2Amt,
          'round_off_total':
              line.roundOffRupees +
              (line.applyBillLevelOff ? line.billLevelOffAmt : 0.0),
          'is_discount_mode': isDisc,
          'row_gross_total': rowGross,
          'net_delta': netDelta,
          if (line.note.trim().isNotEmpty) 'note': line.note.trim(),
        });
      } else {
        out.add({...it, ...staffPatch});
      }
    }
    return out;
  }

  String _cartFormulaLine(Map<String, dynamic> it, String Function(double) fmt) {
    final qty = (it['quantity'] as num?)?.toDouble() ?? 1;
    final wt = (it['weight_grams'] as num?)?.toDouble() ?? 0;
    final pc = (it['piece_count'] as num?)?.toDouble();
    final unitUpper = (it['unit'] as String? ?? 'PC').trim().toUpperCase();
    final isGm = unitUpper == 'GR' || unitUpper == 'GM' || wt > 0;
    final effPc = isGm
        ? (pc != null && pc > 0 ? pc : 1.0)
        : (pc != null && pc > 0 ? pc : qty);
    final effQty = qty <= 0 ? 1.0 : qty;
    final rate = (it['unit_price'] as num?)?.toDouble() ?? 0;
    final gross = (it['gross_amount'] as num?)?.toDouble() ?? (rate * effQty);
    final va1Pct = (it['va1_percent'] as num?)?.toDouble() ?? 0;
    final less1Pct = (it['less1_percent'] as num?)?.toDouble() ?? 0;
    final less2Pct = (it['less2_percent'] as num?)?.toDouble() ?? 0;
    final va2Amt = (it['va2_amount'] as num?)?.toDouble() ?? 0;
    final afterVa1 =
        (it['after_va1'] as num?)?.toDouble() ?? (rate + rate * va1Pct / 100.0);
    final afterLess1 = afterVa1 - (afterVa1 * less1Pct / 100.0);
    final afterLess2 = afterLess1 - (afterLess1 * less2Pct / 100.0);
    final isDisc =
        (it['is_discount_mode'] as bool?) ?? (less1Pct > 0 || less2Pct > 0);
    final buf = StringBuffer();
    if (isDisc) {
      buf.write(' @ ${fmt(rate)}x${fmt(effPc)}pc=${fmt(gross)}');
    } else if (isGm && wt > 0) {
      buf.write(' @${fmt(rate)}');
      if (va1Pct > 0.005) {
        buf.write(' +va${fmt(va1Pct)}% =${fmt(afterVa1)}');
      }
      final gramGross = afterLess2 * wt;
      buf.write(' x${fmt(wt)}gr =${fmt(gramGross)}');
      if (va2Amt > 0.005) {
        buf.write(' +va${fmt(va2Amt)} =${fmt(gramGross + va2Amt)}');
      }
    } else {
      buf.write(' @ ${fmt(rate)}');
      if (va1Pct > 0.005) {
        buf.write('+VA ${fmt(va1Pct)}%=${fmt(afterVa1)}');
      }
      if (less1Pct > 0.005) {
        buf.write('-${fmt(less1Pct)}%=${fmt(afterLess1)}');
      }
      if (less2Pct > 0.005) {
        buf.write('-${fmt(less2Pct)}%=${fmt(afterLess2)}');
      }
      final sumAfterQty = afterLess2 * effQty;
      buf.write(' X ${fmt(effPc)} PC=${fmt(sumAfterQty)}');
      if (va2Amt > 0.005) {
        buf.write('+VA ${fmt(va2Amt)}=${fmt(sumAfterQty + va2Amt)}');
      }
    }
    return buf.toString();
  }

  Future<Uint8List> _buildIncentivePdf() async {
    await BillLinesSnapshotStore.ensureLoaded();
    await BillItemNoteStore.ensureLoaded();
    await BillStaffMetaStore.ensureLoaded();
    final billId = (_bill['id'] as String? ?? '').trim();
    if (billId.isNotEmpty) {
      await BillApprovalStore.markPdfGenerated(billId);
    }
    final doc = pw.Document();
    final items = _enrichedItems();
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
    final paidAmt =
        (_bill['paid_amount'] as num?)?.toDouble() ??
        (upiAmt + cashAmt + bankAmt + cardAmt);
    final balanceDue = (_finalAmt - paidAmt).clamp(0.0, double.infinity);
    final savedAmt =
        (_bill['total_discount'] as num?)?.toDouble() ??
        items.fold<double>(
          0,
          (s, it) => s + ((it['discount_amount'] as num?)?.toDouble() ?? 0),
        );
    final billerName = _resolvedBillerName;
    final cashierName = (_bill['cashier_name'] as String? ?? '').trim();
    final leadNo =
        (_bill['lead_number'] as String? ?? _bill['lead_no'] as String? ?? '')
            .trim();
    final narrationParts = notes.split('|').map((p) => p.trim()).where((p) {
      final l = p.toLowerCase();
      return p.isNotEmpty &&
          !l.startsWith('address:') &&
          !l.startsWith('state:') &&
          !l.startsWith('gstin:') &&
          !l.startsWith('promise date:');
    }).toList();
    final narrationText = narrationParts.join(' | ');
    final billDt =
        DateTime.tryParse(_bill['bill_date'] as String? ?? '') ??
        DateTime.tryParse(_bill['created_at'] as String? ?? '') ??
        DateTime.now();
    final dLocal = billDt.toLocal();
    final dateStr =
        '${dLocal.day.toString().padLeft(2, '0')}-${dLocal.month.toString().padLeft(2, '0')}-${(dLocal.year % 100).toString().padLeft(2, '0')} ${dLocal.hour.toString().padLeft(2, '0')}.${dLocal.minute.toString().padLeft(2, '0')}';

    pw.Widget kvLine(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 0.8),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 48,
            child: pw.Text(
              '$label =',
              textAlign: pw.TextAlign.right,
              style: const pw.TextStyle(fontSize: 7.0),
            ),
          ),
          pw.SizedBox(width: 4),
          pw.Expanded(
            child: pw.Text(
              _pdfSafe(value),
              style: pw.TextStyle(
                fontSize: 7.0,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    pw.Widget rightStat(
      String label,
      String value, {
      bool bold = false,
      bool topBorder = false,
    }) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.0),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.end,
        children: [
          pw.Expanded(
            child: pw.Text(
              '$label =',
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 7.2,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
          pw.SizedBox(width: 5),
          pw.Container(
            width: 68,
            padding: const pw.EdgeInsets.only(top: 0.8),
            decoration: topBorder
                ? const pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: PdfColors.black, width: 0.8),
                    ),
                  )
                : null,
            child: pw.Text(
              _pdfSafe(value),
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 7.2,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );

    final estimatedHeightMm =
        165.0 + items.length * 16.0 + (_includeIncentiveInPdf ? 95.0 : 0.0);
    final roll80Format = PdfPageFormat(
      80 * PdfPageFormat.mm,
      estimatedHeightMm.clamp(160.0, 420.0) * PdfPageFormat.mm,
      marginAll: 0,
    );
    final matrix = _includeIncentiveInPdf ? _computeRoleMatrix() : null;

    doc.addPage(
      pw.MultiPage(
        pageFormat: roll80Format,
        margin: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        build: (_) => [
          pw.Text(
            'subhash jewellers',
            style: pw.TextStyle(fontSize: 13.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 1.5),
          pw.Text(
            'scf 32 sector 8, inner market chandigarh',
            style: const pw.TextStyle(fontSize: 7.0),
          ),
          pw.Text('ph 9812549668', style: const pw.TextStyle(fontSize: 7.0)),
          if (gstNo.trim().isNotEmpty)
            pw.Text(
              _pdfSafe('gst no ${gstNo.trim()}'),
              style: const pw.TextStyle(fontSize: 7.0),
            ),
          pw.SizedBox(height: 5),
          pw.Text(
            _pdfSafe('bill no $_billNo date $dateStr'),
            style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold),
          ),
          if (leadNo.isNotEmpty)
            pw.Text(
              _pdfSafe('lead no $leadNo date $dateStr'),
              style: const pw.TextStyle(fontSize: 7.0),
            ),
          pw.SizedBox(height: 4),
          pw.Divider(thickness: 0.6, height: 4),
          kvLine(
            'Buyer',
            (_customerName.trim().isEmpty ||
                    _customerName.trim().toLowerCase() == 'walk-in')
                ? 'Walk-in'
                : _customerName.trim(),
          ),
          if (custPhone.trim().isNotEmpty) kvLine('mobile', custPhone.trim()),
          if (address.trim().isNotEmpty) kvLine('address', address.trim()),
          if (state.trim().isNotEmpty && state.trim() != '0')
            kvLine('state', state.trim()),
          if (gstNo.trim().isNotEmpty) kvLine('gst', gstNo.trim()),
          pw.SizedBox(height: 5),
          if (items.isNotEmpty) ...[
            // Table Header matching screenshot (no edit/delete icons)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 3,
                vertical: 2.5,
              ),
              decoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
                border: pw.Border(
                  top: pw.BorderSide(color: PdfColors.grey700, width: 0.7),
                  left: pw.BorderSide(color: PdfColors.grey500, width: 0.5),
                  right: pw.BorderSide(color: PdfColors.grey500, width: 0.5),
                  bottom: pw.BorderSide(color: PdfColors.grey600, width: 0.5),
                ),
              ),
              child: pw.Column(
                children: [
                  pw.Row(
                    children: [
                      pw.Expanded(
                        flex: 15,
                        child: pw.Text(
                          'ITEM @',
                          style: pw.TextStyle(
                            fontSize: 5.8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        flex: 9,
                        child: pw.Text(
                          'QTY',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: 5.8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        flex: 11,
                        child: pw.Text(
                          'SUM',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            fontSize: 5.8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        flex: 10,
                        child: pw.Text(
                          'LESS',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            fontSize: 5.8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        flex: 11,
                        child: pw.Text(
                          'SUM',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            fontSize: 5.8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        flex: 10,
                        child: pw.Text(
                          'GST',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            fontSize: 5.8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        flex: 12,
                        child: pw.Text(
                          'AMT',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            fontSize: 5.8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          'Saleman',
                          style: const pw.TextStyle(
                            fontSize: 5.0,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          'Helper',
                          textAlign: pw.TextAlign.center,
                          style: const pw.TextStyle(
                            fontSize: 5.0,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          'Assembler',
                          textAlign: pw.TextAlign.right,
                          style: const pw.TextStyle(
                            fontSize: 5.0,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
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
                final isGm = unitUpper == 'GR' || unitUpper == 'GM' || wt > 0;
                final effQty = isGm
                    ? (pc != null && pc > 0 ? pc : 1.0)
                    : (pc != null && pc > 0 ? pc : qty);
                final rate = (it['unit_price'] as num?)?.toDouble() ?? 0;
                final savedBillNotes = BillItemNoteStore.notesForBill(
                  (_bill['id'] as String? ?? '').trim(),
                );
                final itemNote = _pdfSafe(
                  (it['note'] as String? ?? '').trim().isNotEmpty
                      ? (it['note'] as String).trim()
                      : (idx < savedBillNotes.length ? savedBillNotes[idx] : ''),
                );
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
                final less1Pct = (it['less1_percent'] as num?)?.toDouble() ?? 0;
                final less2Pct = (it['less2_percent'] as num?)?.toDouble() ?? 0;
                final less1Amt = (it['less1_amount'] as num?)?.toDouble() ?? 0;
                final afterLess1Tot =
                    (it['after_less1_total'] as num?)?.toDouble() ?? 0;
                final less2Amt = (it['less2_amount'] as num?)?.toDouble() ?? 0;
                final va1Pct = (it['va1_percent'] as num?)?.toDouble() ?? 0;
                final va2Pct = (it['va2_percent'] as num?)?.toDouble() ?? 0;
                final va2Amt = (it['va2_amount'] as num?)?.toDouble() ?? 0;
                final isDiscountMode =
                    (it['is_discount_mode'] as bool?) ??
                    (less1Pct > 0 || less2Pct > 0 || discPct > 0);
                final rowGrossTotal =
                    (it['row_gross_total'] as num?)?.toDouble() ??
                    (isDiscountMode ? gross : (gross + vaAmt));
                final rowUnitPrice = effQty > 0
                    ? (rowGrossTotal / effQty)
                    : rowGrossTotal;
                final netDelta =
                    (it['net_delta'] as num?)?.toDouble() ??
                    (taxable - rowGrossTotal);
                final rOff =
                    (it['round_off_total'] as num?)?.toDouble() ??
                    ((gross + vaAmt - discAmt) - taxable);
                final salesman = _pdfSafe(
                  (it['salesman_name'] as String? ?? '').trim(),
                );
                final helper = _pdfSafe(
                  (it['helper_name'] as String? ?? '').trim(),
                );
                final assembler = _pdfSafe(
                  (it['assembler_name'] as String? ?? '').trim(),
                );

                String fShort(double v) => (v - v.roundToDouble()).abs() < 0.005
                    ? v.round().toString()
                    : v.toStringAsFixed(1);

                final deltaSign = netDelta < 0 ? '-' : '+';
                final breakdownSpans = <pw.InlineSpan>[];
                final ulStyle = pw.TextStyle(
                  fontSize: 6.2,
                  fontWeight: pw.FontWeight.bold,
                  decoration: pw.TextDecoration.underline,
                );
                final eqStyle = const pw.TextStyle(
                  fontSize: 6.2,
                  color: PdfColors.grey800,
                );
                if (isDiscountMode) {
                  if (less1Pct > 0.005) {
                    breakdownSpans.add(
                      pw.TextSpan(
                        text: less1Amt > 0.005
                            ? '-${fShort(less1Pct)}%(${fShort(less1Amt)})'
                            : '-${fShort(less1Pct)}%',
                        style: ulStyle,
                      ),
                    );
                    if (afterLess1Tot > 0.005) {
                      breakdownSpans.add(
                        pw.TextSpan(
                          text: ' =${fShort(afterLess1Tot)} ',
                          style: eqStyle,
                        ),
                      );
                    } else {
                      breakdownSpans.add(pw.TextSpan(text: ' ', style: eqStyle));
                    }
                  }
                  if (less2Pct > 0.005) {
                    breakdownSpans.add(
                      pw.TextSpan(
                        text: less2Amt > 0.005
                            ? '-${fShort(less2Pct)}%(${fShort(less2Amt)}) '
                            : '-${fShort(less2Pct)}% ',
                        style: ulStyle,
                      ),
                    );
                  }
                  if (less1Pct <= 0.005 &&
                      less2Pct <= 0.005 &&
                      discPct > 0.005) {
                    breakdownSpans.add(
                      pw.TextSpan(
                        text: '-${fShort(discPct)}% ',
                        style: ulStyle,
                      ),
                    );
                  } else if (less1Pct <= 0.005 &&
                      less2Pct <= 0.005 &&
                      discAmt > 0.005) {
                    breakdownSpans.add(
                      pw.TextSpan(text: '-${fShort(discAmt)} ', style: ulStyle),
                    );
                  }
                  if (va2Amt > 0.005) {
                    breakdownSpans.add(
                      pw.TextSpan(text: '+VA${fShort(va2Amt)} ', style: ulStyle),
                    );
                  }
                } else {
                  if (va1Pct > 0.005) {
                    breakdownSpans.add(
                      pw.TextSpan(
                        text: '+va${fShort(va1Pct)}% ',
                        style: ulStyle,
                      ),
                    );
                  }
                  if (va2Pct > 0.005) {
                    breakdownSpans.add(
                      pw.TextSpan(
                        text: '+va${fShort(va2Pct)}% ',
                        style: ulStyle,
                      ),
                    );
                  } else if (va1Pct <= 0.005 && vaAmt > 0.005) {
                    breakdownSpans.add(
                      pw.TextSpan(text: '+va${fShort(vaAmt)} ', style: ulStyle),
                    );
                  }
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

                final catName = (it['category_name'] as String? ?? '').trim();
                final hsnRaw =
                    (it['hsn_code'] as String? ?? it['hsn'] as String? ?? '')
                        .trim();
                final hsnTxt = hsnRaw.isNotEmpty ? ' HSN $hsnRaw' : '';
                final gstPctVal = (it['gst_percent'] as num?)?.toDouble() ?? 0;
                final prevCat = idx > 0
                    ? (items[idx - 1]['category_name'] as String? ?? '')
                          .trim()
                          .toLowerCase()
                    : null;
                final showCatHeader =
                    catName.isNotEmpty &&
                    (idx == 0 || catName.toLowerCase() != prevCat);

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
                      if (showCatHeader)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 1.5),
                          child: pw.Text(
                            _pdfSafe(
                              'CATEGORY : ${catName.toUpperCase()}$hsnTxt  GST ${fShort(gstPctVal)}%',
                            ),
                            style: pw.TextStyle(
                              fontSize: 5.8,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                      // Line 1: 3> Silver jewellery @ 6250x10pc=62500 (single line)
                      pw.FittedBox(
                        fit: pw.BoxFit.scaleDown,
                        alignment: pw.Alignment.centerLeft,
                        child: pw.RichText(
                          maxLines: 1,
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
                                text: _cartFormulaLine(it, fShort),
                                style: const pw.TextStyle(fontSize: 6.2),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Line 2: underlined breakdown (-50%-20% +va100 -R.off100) (single line)
                      if (breakdownSpans.isNotEmpty) ...[
                        pw.SizedBox(height: 1),
                        pw.FittedBox(
                          fit: pw.BoxFit.scaleDown,
                          alignment: pw.Alignment.centerLeft,
                          child: pw.RichText(
                            maxLines: 1,
                            text: pw.TextSpan(children: breakdownSpans),
                          ),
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
                      if (itemNote.isNotEmpty) ...[
                        pw.SizedBox(height: 1),
                        pw.Text(
                          'Notes: $itemNote',
                          style: pw.TextStyle(
                            fontSize: 5.8,
                            fontStyle: pw.FontStyle.italic,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ],
                      pw.SizedBox(height: 1.5),
                      // Line 4: exact same 7-column calculation as Cart
                      pw.FittedBox(
                        fit: pw.BoxFit.scaleDown,
                        alignment: pw.Alignment.centerLeft,
                        child: pw.Row(
                          children: [
                            pw.Text(
                              '${rowUnitPrice.toStringAsFixed(2)} X ${fShort(effQty)} PC = ${rowGrossTotal.toStringAsFixed(0)} $deltaSign ',
                              style: const pw.TextStyle(fontSize: 6.0),
                            ),
                            pw.Text(
                              netDelta.abs().toStringAsFixed(0),
                              style: pw.TextStyle(
                                fontSize: 6.0,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.Text(
                              ' = ${fShort(taxable)} + ${fShort(gstAmt)} = ${finalLine.round()}',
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
                final g = (i['gross_amount'] as num?)?.toDouble() ?? (r * q);
                final dPct = (i['discount_percent'] as num?)?.toDouble() ?? 0;
                final l1Pct = (i['less1_percent'] as num?)?.toDouble() ?? 0;
                final l2Pct = (i['less2_percent'] as num?)?.toDouble() ?? 0;
                final va = (i['value_addition_amount'] as num?)?.toDouble() ?? 0;
                final isDisc =
                    (i['is_discount_mode'] as bool?) ??
                    (l1Pct > 0 || l2Pct > 0 || dPct > 0);
                final rowG =
                    (i['row_gross_total'] as num?)?.toDouble() ??
                    (isDisc ? g : (g + va));
                sumGross += rowG;
                sumTaxable += (i['taxable_amount'] as num?)?.toDouble() ?? 0;
                sumGst += (i['gst_amount'] as num?)?.toDouble() ?? 0;
                sumFinal += (i['final_amount'] as num?)?.toDouble() ?? 0;
              }
              final totPc = pcOnly + gmPcs;
              String f(double v) => (v - v.roundToDouble()).abs() < 0.005
                  ? v.round().toString()
                  : v.toStringAsFixed(1);
              final qText = (pcOnly > 0 && gmPcs > 0)
                  ? '${f(pcOnly)} pc +${f(gmPcs)} pc (${f(gmWt)}gr)= ${f(totPc)} pc'
                  : (gmPcs > 0
                        ? '${f(gmPcs)} pc (${f(gmWt)}gr)'
                        : '${f(totPc)} pc');
              final delta = sumTaxable - sumGross;
              final dText = delta < 0
                  ? delta.toStringAsFixed(0)
                  : '+${delta.toStringAsFixed(0)}';
              return pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 3,
                  vertical: 2.5,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey200,
                  border: pw.Border.all(color: PdfColors.grey700, width: 0.6),
                ),
                child: pw.Column(
                  children: [
                    pw.Row(
                      children: [
                        pw.Expanded(
                          flex: 15,
                          child: pw.Text(
                            'ITEM @',
                            style: pw.TextStyle(
                              fontSize: 5.2,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 9,
                          child: pw.Text(
                            'QTY',
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(
                              fontSize: 5.2,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 11,
                          child: pw.Text(
                            'SUM',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.2,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 10,
                          child: pw.Text(
                            'LESS',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.2,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 11,
                          child: pw.Text(
                            'SUM',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.2,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 10,
                          child: pw.Text(
                            'GST',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.2,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 12,
                          child: pw.Text(
                            'AMT',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.2,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 1.5),
                    pw.Row(
                      children: [
                        pw.Expanded(
                          flex: 24,
                          child: pw.Text(
                            qText,
                            style: pw.TextStyle(
                              fontSize: 5.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 11,
                          child: pw.Text(
                            '${sumGross.toStringAsFixed(2)} -',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.3,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 10,
                          child: pw.Text(
                            '$dText =',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.3,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 11,
                          child: pw.Text(
                            '${sumTaxable.toStringAsFixed(1)} +',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.3,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 10,
                          child: pw.Text(
                            '${sumGst.toStringAsFixed(1)} =',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.3,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 12,
                          child: pw.Text(
                            sumFinal.toStringAsFixed(1),
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 5.3,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }(),
            pw.SizedBox(height: 8),
          ],
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (cashAmt > 0) rightStat('cash', cashAmt.toStringAsFixed(0)),
              if (upiAmt > 0) rightStat('upi', upiAmt.toStringAsFixed(0)),
              if (bankAmt > 0) rightStat('bank', bankAmt.toStringAsFixed(0)),
              if (cardAmt > 0) rightStat('card', cardAmt.toStringAsFixed(0)),
              if (balanceDue > 0.01)
                rightStat(
                  'balance',
                  balanceDue.toStringAsFixed(0),
                  bold: true,
                )
              else
                rightStat(
                  'total',
                  _finalAmt.toStringAsFixed(0),
                  bold: true,
                ),
              if (balanceDue > 0.01 && promiseDate.isNotEmpty)
                rightStat('promise date', promiseDate),
              if (billerName.isNotEmpty) rightStat('biller', billerName),
              if (cashierName.isNotEmpty) rightStat('cashier', cashierName),
            ],
          ),
          if (narrationText.isNotEmpty) ...[
            pw.SizedBox(height: 5),
            pw.Text(
              _pdfSafe('narration: $narrationText'),
              style: const pw.TextStyle(fontSize: 6.8),
            ),
          ],
          pw.SizedBox(height: 8),
          pw.Text(
            'terms & conditions :',
            style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'no guarantee / no warranty',
            style: const pw.TextStyle(fontSize: 6.4),
          ),
          pw.Text(
            'no repair / no return / no exchange',
            style: const pw.TextStyle(fontSize: 6.4),
          ),
          pw.Text(
            'all disputes are subject to chandigarh jurisdiction only',
            style: const pw.TextStyle(fontSize: 6.4),
          ),
          pw.SizedBox(height: 7),
          if (savedAmt.round() > 0) ...[
            pw.Center(
              child: pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey200,
                  border: pw.Border.all(color: PdfColors.black, width: 0.9),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  'you saved Rs. ${savedAmt.toStringAsFixed(0)}',
                  style: pw.TextStyle(
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
            pw.SizedBox(height: 3),
          ],
          pw.Center(
            child: pw.Text(
              'thanks pls visit again',
              style: const pw.TextStyle(fontSize: 7.5),
            ),
          ),
          if (_includeIncentiveInPdf && matrix != null) ...[
            pw.SizedBox(height: 10),
            _buildPdfIncentiveTable(matrix),
          ],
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
    ref.watch(employeesListProvider);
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
        padding: EdgeInsets.zero,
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
          _buildReceiptPreviewCard(),
          const SizedBox(height: 10),
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(
                () => _includeIncentiveInPdf = !_includeIncentiveInPdf,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: _includeIncentiveInPdf,
                        activeColor: AdminColors.goldDark,
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                        onChanged: (v) => setState(
                          () => _includeIncentiveInPdf = v ?? false,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Include Incentive Table in PDF',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.charcoal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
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
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          decoration: const BoxDecoration(
            color: AdminColors.surface,
            border: Border(top: BorderSide(color: AdminColors.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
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
            ],
          ),
        ),
      ),
    );
  }

  ({
    List<String> staffCols,
    List<
      ({
        String code,
        String label,
        double pct,
        String nameCol,
        Map<String, String> staffVals,
      })
    >
    rowData,
    double totalPct,
  })
  _computeRoleMatrix() {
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
            if (staffVals.containsKey(entry.key)) {
              staffVals[entry.key] = _fmtPc(entry.value);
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
            'consultant' => (_bill['consultant_name'] as String? ?? '').trim(),
            'biller' => _resolvedBillerName,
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

    return (staffCols: staffCols, rowData: rowData, totalPct: totalPct);
  }

  pw.Widget _buildPdfIncentiveTable(
    ({
      List<String> staffCols,
      List<
        ({
          String code,
          String label,
          double pct,
          String nameCol,
          Map<String, String> staffVals,
        })
      >
      rowData,
      double totalPct,
    })
    matrix,
  ) {
    final staffCols = matrix.staffCols;
    final rowData = matrix.rowData;
    final totalPct = matrix.totalPct;
    const gridSide = pw.BorderSide(color: PdfColors.grey500, width: 0.45);
    const thickSide = pw.BorderSide(color: PdfColors.black, width: 1.0);
    String fmtPct(double v) =>
        v == v.roundToDouble() ? '${v.round()}%' : '${v.toStringAsFixed(1)}%';

    final colWidths = <int, pw.TableColumnWidth>{
      0: const pw.FlexColumnWidth(2.6),
      1: const pw.FlexColumnWidth(1.0),
      2: const pw.FlexColumnWidth(2.4),
      for (var i = 0; i < staffCols.length; i++)
        3 + i: const pw.FlexColumnWidth(0.95),
    };

    pw.Widget cell(
      String text, {
      pw.TextAlign align = pw.TextAlign.left,
      bool bold = false,
      double fontSize = 5.4,
      pw.EdgeInsets padding = const pw.EdgeInsets.symmetric(
        horizontal: 2,
        vertical: 1.6,
      ),
    }) => pw.Padding(
      padding: padding,
      child: pw.Text(
        _pdfSafe(text),
        textAlign: align,
        maxLines: 1,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );

    return pw.Table(
      columnWidths: colWidths,
      border: const pw.TableBorder(
        top: gridSide,
        bottom: thickSide,
        left: gridSide,
        right: gridSide,
        horizontalInside: gridSide,
        verticalInside: gridSide,
      ),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: thickSide),
          ),
          children: [
            pw.Container(
              alignment: pw.Alignment.bottomLeft,
              child: cell('roles', bold: true, fontSize: 5.8),
            ),
            pw.Container(
              alignment: pw.Alignment.bottomRight,
              child: cell(
                '%',
                align: pw.TextAlign.right,
                bold: true,
                fontSize: 5.8,
              ),
            ),
            pw.Container(
              alignment: pw.Alignment.bottomLeft,
              child: cell('NAMES', bold: true, fontSize: 5.8),
            ),
            for (final s in staffCols)
              pw.Container(
                height: 36,
                alignment: pw.Alignment.bottomCenter,
                padding: const pw.EdgeInsets.only(bottom: 1.5),
                child: pw.Transform.rotate(
                  angle: 1.5708,
                  child: pw.Text(
                    _pdfSafe(s),
                    maxLines: 1,
                    style: pw.TextStyle(
                      fontSize: 4.8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (final r in rowData)
          pw.TableRow(
            children: [
              cell(r.label, align: pw.TextAlign.right, fontSize: 5.3),
              cell(
                r.pct > 0 ? fmtPct(r.pct) : '',
                align: pw.TextAlign.right,
                fontSize: 5.3,
              ),
              cell(r.nameCol, fontSize: 5.3),
              for (final s in staffCols)
                cell(
                  r.staffVals[s] ?? '',
                  align: pw.TextAlign.center,
                  fontSize: 5.3,
                ),
            ],
          ),
        pw.TableRow(
          decoration: const pw.BoxDecoration(border: pw.Border(top: thickSide)),
          children: [
            cell('', fontSize: 5.4),
            cell(
              totalPct > 0 ? fmtPct(totalPct) : '',
              align: pw.TextAlign.right,
              bold: true,
              fontSize: 5.5,
            ),
            cell('', fontSize: 5.4),
            for (var i = 0; i < staffCols.length; i++) cell('', fontSize: 5.4),
          ],
        ),
      ],
    );
  }

  Widget _buildReceiptPreviewCard() {
    final items = _enrichedItems();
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
    final leadNo =
        (_bill['lead_number'] as String? ?? _bill['lead_no'] as String? ?? '')
            .trim();
    final narrationText = notes
        .split('|')
        .map((p) => p.trim())
        .where((p) {
          final l = p.toLowerCase();
          return p.isNotEmpty &&
              !l.startsWith('address:') &&
              !l.startsWith('state:') &&
              !l.startsWith('gstin:') &&
              !l.startsWith('promise date:');
        })
        .join(' | ');

    final upiAmt = (_bill['upi_amount'] as num?)?.toDouble() ?? 0;
    final cashAmt = (_bill['cash_amount'] as num?)?.toDouble() ?? 0;
    final bankAmt = (_bill['bank_amount'] as num?)?.toDouble() ?? 0;
    final cardAmt = (_bill['card_amount'] as num?)?.toDouble() ?? 0;
    final paidAmt =
        (_bill['paid_amount'] as num?)?.toDouble() ??
        (upiAmt + cashAmt + bankAmt + cardAmt);
    final balanceDue = (_finalAmt - paidAmt).clamp(0.0, double.infinity);
    final savedAmt =
        (_bill['total_discount'] as num?)?.toDouble() ??
        items.fold<double>(
          0,
          (s, it) => s + ((it['discount_amount'] as num?)?.toDouble() ?? 0),
        );
    final billerName = _resolvedBillerName;
    final cashierName = (_bill['cashier_name'] as String? ?? '').trim();
    final billDt =
        (DateTime.tryParse(_bill['bill_date'] as String? ?? '') ??
                DateTime.tryParse(_bill['created_at'] as String? ?? '') ??
                DateTime.now())
            .toLocal();
    final dateStr =
        '${billDt.day.toString().padLeft(2, '0')}-${billDt.month.toString().padLeft(2, '0')}-${(billDt.year % 100).toString().padLeft(2, '0')} ${billDt.hour.toString().padLeft(2, '0')}.${billDt.minute.toString().padLeft(2, '0')}';

    String fShort(double v) => (v - v.roundToDouble()).abs() < 0.005
        ? v.round().toString()
        : v.toStringAsFixed(1);

    Widget kvLine(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68,
            child: Text(
              '$label =',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 11.5,
                color: AdminColors.charcoal,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );

    Widget rightStat(
      String label,
      String value, {
      bool bold = false,
      bool topBorder = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              '$label =',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                color: AdminColors.charcoal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 96,
            padding: const EdgeInsets.only(top: 1.5),
            decoration: topBorder
                ? const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: AdminColors.charcoal, width: 1.0),
                    ),
                  )
                : null,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: AdminColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );

    double pcOnly = 0, gmPcs = 0, gmWt = 0;
    double sumGross = 0,
        sumTaxable = 0,
        sumGst = 0,
        sumFinal = 0;
    for (final i in items) {
      final q = (i['quantity'] as num?)?.toDouble() ?? 1;
      final wt = (i['weight_grams'] as num?)?.toDouble() ?? 0;
      final pc = (i['piece_count'] as num?)?.toDouble();
      final u = (i['unit'] as String? ?? 'PC').trim().toUpperCase();
      final isGm = u == 'GR' || u == 'GM' || wt > 0;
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
      final g = (i['gross_amount'] as num?)?.toDouble() ?? (r * q);
      final dPct = (i['discount_percent'] as num?)?.toDouble() ?? 0;
      final l1Pct = (i['less1_percent'] as num?)?.toDouble() ?? 0;
      final l2Pct = (i['less2_percent'] as num?)?.toDouble() ?? 0;
      final va = (i['value_addition_amount'] as num?)?.toDouble() ?? 0;
      final isDisc =
          (i['is_discount_mode'] as bool?) ??
          (l1Pct > 0 || l2Pct > 0 || dPct > 0);
      final rowG =
          (i['row_gross_total'] as num?)?.toDouble() ?? (isDisc ? g : (g + va));
      sumGross += rowG;
      sumTaxable += (i['taxable_amount'] as num?)?.toDouble() ?? 0;
      sumGst += (i['gst_amount'] as num?)?.toDouble() ?? 0;
      sumFinal += (i['final_amount'] as num?)?.toDouble() ?? 0;
    }
    final totPc = pcOnly + gmPcs;
    final footerQtyText = (pcOnly > 0 && gmPcs > 0)
        ? '${fShort(pcOnly)} pc +${fShort(gmPcs)} pc (${fShort(gmWt)}gr)= ${fShort(totPc)} pc'
        : (gmPcs > 0
              ? '${fShort(gmPcs)} pc (${fShort(gmWt)}gr)'
              : '${fShort(totPc)} pc');
    final totalDelta = sumTaxable - sumGross;
    final totalDeltaText = totalDelta < 0
        ? totalDelta.toStringAsFixed(0)
        : '+${totalDelta.toStringAsFixed(0)}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AdminColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'subhash jewellers',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AdminColors.charcoal,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'scf 32 sector 8, inner market chandigarh',
            style: TextStyle(fontSize: 11.5, color: AdminColors.charcoal),
          ),
          const Text(
            'ph 9812549668',
            style: TextStyle(fontSize: 11.5, color: AdminColors.charcoal),
          ),
          if (gstNo.isNotEmpty)
            Text(
              'gst no $gstNo',
              style: const TextStyle(
                fontSize: 11.5,
                color: AdminColors.charcoal,
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'bill no $_billNo date $dateStr',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AdminColors.charcoal,
            ),
          ),
          if (leadNo.isNotEmpty)
            Text(
              'lead no $leadNo date $dateStr',
              style: const TextStyle(
                fontSize: 11.5,
                color: AdminColors.charcoal,
              ),
            ),
          const Divider(height: 14),
          kvLine(
            'Buyer',
            (_customerName.trim().isEmpty ||
                    _customerName.trim().toLowerCase() == 'walk-in')
                ? 'Walk-in'
                : _customerName.trim(),
          ),
          if (custPhone.isNotEmpty) kvLine('mobile', custPhone),
          if (address.isNotEmpty) kvLine('address', address),
          if (state.isNotEmpty && state != '0') kvLine('state', state),
          if (gstNo.isNotEmpty) kvLine('gst', gstNo),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: AdminColors.background,
                border: Border.all(color: AdminColors.border),
              ),
              child: const Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 15,
                        child: Text(
                          'ITEM @',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 9,
                        child: Text(
                          'QTY',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 11,
                        child: Text(
                          'SUM',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          'LESS',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 11,
                        child: Text(
                          'SUM',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          'GST',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 12,
                        child: Text(
                          'AMT',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Saleman',
                          style: TextStyle(
                            fontSize: 8.5,
                            color: AdminColors.muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Helper',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 8.5,
                            color: AdminColors.muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Assembler',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 8.5,
                            color: AdminColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            for (var idx = 0; idx < items.length; idx++)
              () {
                final it = items[idx];
                final itemName = (it['item_name'] as String? ?? 'Item').trim();
                final qty = (it['quantity'] as num?)?.toDouble() ?? 1;
                final wt = (it['weight_grams'] as num?)?.toDouble() ?? 0;
                final pc = (it['piece_count'] as num?)?.toDouble();
                final unitUpper = (it['unit'] as String? ?? 'PC')
                    .trim()
                    .toUpperCase();
                final isGm = unitUpper == 'GR' || unitUpper == 'GM' || wt > 0;
                final effQty = isGm
                    ? (pc != null && pc > 0 ? pc : 1.0)
                    : (pc != null && pc > 0 ? pc : qty);
                final rate = (it['unit_price'] as num?)?.toDouble() ?? 0;
                final savedBillNotes = BillItemNoteStore.notesForBill(
                  (_bill['id'] as String? ?? '').trim(),
                );
                final itemNote = (it['note'] as String? ?? '').trim().isNotEmpty
                    ? (it['note'] as String).trim()
                    : (idx < savedBillNotes.length ? savedBillNotes[idx] : '');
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
                final less1Pct = (it['less1_percent'] as num?)?.toDouble() ?? 0;
                final less2Pct = (it['less2_percent'] as num?)?.toDouble() ?? 0;
                final less1Amt = (it['less1_amount'] as num?)?.toDouble() ?? 0;
                final afterLess1Tot =
                    (it['after_less1_total'] as num?)?.toDouble() ?? 0;
                final less2Amt = (it['less2_amount'] as num?)?.toDouble() ?? 0;
                final va1Pct = (it['va1_percent'] as num?)?.toDouble() ?? 0;
                final va2Pct = (it['va2_percent'] as num?)?.toDouble() ?? 0;
                final va2Amt = (it['va2_amount'] as num?)?.toDouble() ?? 0;
                final isDiscountMode =
                    (it['is_discount_mode'] as bool?) ??
                    (less1Pct > 0 || less2Pct > 0 || discPct > 0);
                final rowGrossTotal =
                    (it['row_gross_total'] as num?)?.toDouble() ??
                    (isDiscountMode ? gross : (gross + vaAmt));
                final rowUnitPrice = effQty > 0
                    ? (rowGrossTotal / effQty)
                    : rowGrossTotal;
                final netDelta =
                    (it['net_delta'] as num?)?.toDouble() ??
                    (taxable - rowGrossTotal);
                final rOff =
                    (it['round_off_total'] as num?)?.toDouble() ??
                    ((gross + vaAmt - discAmt) - taxable);
                final deltaSign = netDelta < 0 ? '-' : '+';
                final salesman = (it['salesman_name'] as String? ?? '').trim();
                final helper = (it['helper_name'] as String? ?? '').trim();
                final assembler = (it['assembler_name'] as String? ?? '')
                    .trim();

                final breakdownSpans = <InlineSpan>[];
                const ulStyle = TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                  color: AdminColors.charcoal,
                );
                const eqStyle = TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AdminColors.charcoalSoft,
                );
                if (isDiscountMode) {
                  if (less1Pct > 0.005) {
                    breakdownSpans.add(
                      TextSpan(
                        text: less1Amt > 0.005
                            ? '-${fShort(less1Pct)}%(${fShort(less1Amt)})'
                            : '-${fShort(less1Pct)}%',
                        style: ulStyle,
                      ),
                    );
                    if (afterLess1Tot > 0.005) {
                      breakdownSpans.add(
                        TextSpan(
                          text: ' =${fShort(afterLess1Tot)} ',
                          style: eqStyle,
                        ),
                      );
                    } else {
                      breakdownSpans.add(
                        const TextSpan(text: ' ', style: eqStyle),
                      );
                    }
                  }
                  if (less2Pct > 0.005) {
                    breakdownSpans.add(
                      TextSpan(
                        text: less2Amt > 0.005
                            ? '-${fShort(less2Pct)}%(${fShort(less2Amt)}) '
                            : '-${fShort(less2Pct)}% ',
                        style: ulStyle,
                      ),
                    );
                  }
                  if (less1Pct <= 0.005 &&
                      less2Pct <= 0.005 &&
                      discPct > 0.005) {
                    breakdownSpans.add(
                      TextSpan(
                        text: '-${fShort(discPct)}% ',
                        style: ulStyle,
                      ),
                    );
                  } else if (less1Pct <= 0.005 &&
                      less2Pct <= 0.005 &&
                      discAmt > 0.005) {
                    breakdownSpans.add(
                      TextSpan(text: '-${fShort(discAmt)} ', style: ulStyle),
                    );
                  }
                  if (va2Amt > 0.005) {
                    breakdownSpans.add(
                      TextSpan(text: '+VA${fShort(va2Amt)} ', style: ulStyle),
                    );
                  }
                } else {
                  if (va1Pct > 0.005) {
                    breakdownSpans.add(
                      TextSpan(text: '+va${fShort(va1Pct)}% ', style: ulStyle),
                    );
                  }
                  if (va2Pct > 0.005) {
                    breakdownSpans.add(
                      TextSpan(text: '+va${fShort(va2Pct)}% ', style: ulStyle),
                    );
                  } else if (va1Pct <= 0.005 && vaAmt > 0.005) {
                    breakdownSpans.add(
                      TextSpan(text: '+va${fShort(vaAmt)} ', style: ulStyle),
                    );
                  }
                }
                if (rOff.abs() > 0.05) {
                  breakdownSpans.add(
                    TextSpan(
                      text: rOff > 0
                          ? '-R.off${fShort(rOff)}'
                          : '+R.off${fShort(rOff.abs())}',
                      style: ulStyle,
                    ),
                  );
                }

                final catName = (it['category_name'] as String? ?? '').trim();
                final hsnRaw =
                    (it['hsn_code'] as String? ?? it['hsn'] as String? ?? '')
                        .trim();
                final hsnTxt = hsnRaw.isNotEmpty ? ' HSN $hsnRaw' : '';
                final gstPctVal = (it['gst_percent'] as num?)?.toDouble() ?? 0;
                final prevCat = idx > 0
                    ? (items[idx - 1]['category_name'] as String? ?? '')
                          .trim()
                          .toLowerCase()
                    : null;
                final showCatHeader =
                    catName.isNotEmpty &&
                    (idx == 0 || catName.toLowerCase() != prevCat);

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: AdminColors.border),
                      right: BorderSide(color: AdminColors.border),
                      bottom: BorderSide(color: AdminColors.border),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showCatHeader)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            'CATEGORY : ${catName.toUpperCase()}$hsnTxt  GST ${fShort(gstPctVal)}%',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AdminColors.muted,
                            ),
                          ),
                        ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          maxLines: 1,
                          softWrap: false,
                          TextSpan(
                            style: const TextStyle(color: AdminColors.charcoal),
                            children: [
                              TextSpan(
                                text: '${idx + 1}> $itemName',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: _cartFormulaLine(it, fShort),
                                style: const TextStyle(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (breakdownSpans.isNotEmpty) ...[
                        const SizedBox(height: 1.5),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: RichText(
                            maxLines: 1,
                            softWrap: false,
                            text: TextSpan(children: breakdownSpans),
                          ),
                        ),
                      ],

                      if (itemNote.isNotEmpty) ...[
                        const SizedBox(height: 1.5),
                        Text(
                          'Notes: $itemNote',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontStyle: FontStyle.italic,
                            color: AdminColors.muted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            style: const TextStyle(
                              fontSize: 10,
                              color: AdminColors.charcoal,
                            ),
                            children: [
                              TextSpan(
                                text:
                                    '${rowUnitPrice.toStringAsFixed(2)} X ${fShort(effQty)} PC = ${rowGrossTotal.toStringAsFixed(0)} $deltaSign ',
                              ),
                              TextSpan(
                                text: netDelta.abs().toStringAsFixed(0),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text:
                                    ' = ${fShort(taxable)} + ${fShort(gstAmt)} = ${finalLine.round()}',
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (salesman.isNotEmpty ||
                          helper.isNotEmpty ||
                          assembler.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                salesman,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: AdminColors.charcoalSoft,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                helper,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: AdminColors.charcoalSoft,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                assembler,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: AdminColors.charcoalSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              }(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: AdminColors.background,
                border: Border.all(color: AdminColors.charcoal, width: 0.8),
              ),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Expanded(
                        flex: 15,
                        child: Text(
                          'ITEM @',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 9,
                        child: Text(
                          'QTY',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 11,
                        child: Text(
                          'SUM',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          'LESS',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 11,
                        child: Text(
                          'SUM',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          'GST',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 12,
                        child: Text(
                          'AMT',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        flex: 24,
                        child: Text(
                          footerQtyText,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 11,
                        child: Text(
                          '${sumGross.toStringAsFixed(2)} -',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          '$totalDeltaText =',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 11,
                        child: Text(
                          '${sumTaxable.toStringAsFixed(1)} +',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          '${sumGst.toStringAsFixed(1)} =',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 12,
                        child: Text(
                          sumFinal.toStringAsFixed(1),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (cashAmt > 0) rightStat('cash', cashAmt.toStringAsFixed(0)),
          if (upiAmt > 0) rightStat('upi', upiAmt.toStringAsFixed(0)),
          if (bankAmt > 0) rightStat('bank', bankAmt.toStringAsFixed(0)),
          if (cardAmt > 0) rightStat('card', cardAmt.toStringAsFixed(0)),
          if (balanceDue > 0.01)
            rightStat(
              'balance',
              balanceDue.toStringAsFixed(0),
              bold: true,
            )
          else
            rightStat(
              'total',
              _finalAmt.toStringAsFixed(0),
              bold: true,
            ),
          if (balanceDue > 0.01 && promiseDate.isNotEmpty)
            rightStat('promise date', promiseDate),
          if (billerName.isNotEmpty) rightStat('biller', billerName),
          if (cashierName.isNotEmpty) rightStat('cashier', cashierName),
          if (narrationText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'narration: $narrationText',
              style: const TextStyle(
                fontSize: 11.5,
                color: AdminColors.charcoal,
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'terms & conditions :',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AdminColors.charcoal,
            ),
          ),
          const Text(
            'no guarantee / no warranty',
            style: TextStyle(fontSize: 10.5, color: AdminColors.charcoalSoft),
          ),
          const Text(
            'no repair / no return / no exchange',
            style: TextStyle(fontSize: 10.5, color: AdminColors.charcoalSoft),
          ),
          const Text(
            'all disputes are subject to chandigarh jurisdiction only',
            style: TextStyle(fontSize: 10.5, color: AdminColors.charcoalSoft),
          ),
          const SizedBox(height: 10),
          if (savedAmt.round() > 0) ...[
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AdminColors.goldSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AdminColors.goldDark,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  'you saved ₹ ${savedAmt.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AdminColors.charcoal,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
          const Center(
            child: Text(
              'thanks pls visit again',
              style: TextStyle(fontSize: 12, color: AdminColors.charcoal),
            ),
          ),
        ],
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
            'consultant' => (_bill['consultant_name'] as String? ?? '').trim(),
            'biller' => _resolvedBillerName,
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
                    border: Border(right: gridSide, bottom: thickSide),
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
                      border: Border(right: gridSide, bottom: gridSide),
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
                    border: Border(right: gridSide, top: thickSide),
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
      await Printing.sharePdf(bytes: widget.bytes, filename: widget.fileName);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Share failed: $e')));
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Print failed: $e')));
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
