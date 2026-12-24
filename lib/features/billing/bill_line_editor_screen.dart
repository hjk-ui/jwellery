import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../users/employee_model.dart';
import 'billing_admin_screen.dart';

/// Edit Item in Cart with real cascading calculation flow:
/// CATEGORY → ITEM → RATE → Less 1 → SUB TOTAL → Less 2 → SUB TOTAL →
/// VA 1 → SUB TOTAL (unit rate) → qty X unit = → VA 2 → SUB TOTAL →
/// Round off (yellow) → SUB TOTAL (taxable) → igst → utgst →
/// TOTAL (yellow) → salesman / helper / Assembler → CANCEL / UPDATE.
class BillLineEditorScreen extends StatefulWidget {
  final DraftBillLine line;
  final List<EmployeeModel> employees;
  final bool isCatalogueMode;
  final String? titleOverride;
  final Future<void> Function()? onDelete;

  const BillLineEditorScreen({
    super.key,
    required this.line,
    required this.employees,
    this.isCatalogueMode = false,
    this.titleOverride,
    this.onDelete,
  });

  @override
  State<BillLineEditorScreen> createState() => _BillLineEditorScreenState();
}

class _BillLineEditorScreenState extends State<BillLineEditorScreen> {
  static const Color _yellowBox = Color(0xFFFFEA00);
  static const Color _yellowBorder = Color(0xFF9E8C00);
  static const Color _accentGreen = Color(0xFF3E6E58);

  late final TextEditingController _rateCtrl;
  late final TextEditingController _less1AmtCtrl;
  late final TextEditingController _less1PctCtrl;
  late final TextEditingController _less2AmtCtrl;
  late final TextEditingController _less2PctCtrl;
  late final TextEditingController _va1AmtCtrl;
  late final TextEditingController _va1PctCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _va2PctCtrl;
  late final TextEditingController _va2AmtCtrl;
  late final TextEditingController _roundPctCtrl;
  late final TextEditingController _roundAmtCtrl;
  late final TextEditingController _billOffPctCtrl;
  late final TextEditingController _totalCtrl;

  String? _salesmanId;
  String? _helperId;
  String? _assemblerId;
  double? _manualTotalOverride;
  bool _billLevelOff = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    final l = widget.line;
    final rate = l.effectiveRate;

    _rateCtrl = TextEditingController(text: _fmtClean(rate));
    _less1PctCtrl = TextEditingController(text: _fmtClean(l.less1Percent));
    _less1AmtCtrl = TextEditingController();
    _less2PctCtrl = TextEditingController(text: _fmtClean(l.less2Percent));
    _less2AmtCtrl = TextEditingController();
    _va1PctCtrl = TextEditingController(text: _fmtClean(l.va1Percent));
    _va1AmtCtrl = TextEditingController();
    _qtyCtrl = TextEditingController(
      text: _fmtClean(l.quantity <= 0 ? 1.0 : l.quantity),
    );
    _va2PctCtrl = TextEditingController(text: _fmtClean(l.va2Percent));
    _va2AmtCtrl = TextEditingController();
    _roundPctCtrl = TextEditingController(text: _fmtClean(l.roundOffPercent));
    _roundAmtCtrl = TextEditingController();
    _billOffPctCtrl =
        TextEditingController(text: _fmtClean(l.billLevelOffPercent));
    _totalCtrl = TextEditingController();

    _salesmanId = l.salesmanId;
    _helperId = l.helperId;
    _assemblerId = l.assemblerId;
    _billLevelOff = widget.isCatalogueMode ? false : l.applyBillLevelOff;
    _manualTotalOverride = l.manualTotalOverride;

    _cascadeFromTop(preserveOverride: _manualTotalOverride != null);
  }

  @override
  void dispose() {
    _rateCtrl.dispose();
    _less1AmtCtrl.dispose();
    _less1PctCtrl.dispose();
    _less2AmtCtrl.dispose();
    _less2PctCtrl.dispose();
    _va1AmtCtrl.dispose();
    _va1PctCtrl.dispose();
    _qtyCtrl.dispose();
    _va2PctCtrl.dispose();
    _va2AmtCtrl.dispose();
    _roundPctCtrl.dispose();
    _roundAmtCtrl.dispose();
    _billOffPctCtrl.dispose();
    _totalCtrl.dispose();
    super.dispose();
  }

  double _d(TextEditingController c) {
    final cleaned = c.text
        .replaceAll('-', '')
        .replaceAll('+', '')
        .replaceAll(' ', '')
        .trim();
    return double.tryParse(cleaned) ?? 0;
  }

  /// Signed parser used for Round off (positive = deduction, negative = addition).
  double _dSigned(TextEditingController c) {
    final raw = c.text.replaceAll(' ', '').trim();
    if (raw.isEmpty) return 0;
    if (raw.startsWith('-')) {
      return double.tryParse(raw.substring(1)) ?? 0;
    }
    if (raw.startsWith('+')) {
      return -(double.tryParse(raw.substring(1)) ?? 0);
    }
    return double.tryParse(raw) ?? 0;
  }

  String _fmtClean(double v) {
    if ((v - v.roundToDouble()).abs() < 0.005) {
      return v.round().toString();
    }
    return v.toStringAsFixed(2);
  }

  String _fmt2(double v) => v.toStringAsFixed(2);

  /// Recalculates every downstream amount box from percentages in real order.
  void _cascadeFromTop({int fromStage = 0, bool preserveOverride = false}) {
    if (_syncing) return;
    _syncing = true;

    final rate = _d(_rateCtrl);

    // Stage 1: Less 1 (on rate)
    double less1Amt = _d(_less1AmtCtrl);
    if (fromStage <= 1) {
      less1Amt = rate * _d(_less1PctCtrl) / 100;
      _less1AmtCtrl.text = _fmtClean(less1Amt);
    }
    final sub1 = (rate - less1Amt).clamp(0, double.infinity).toDouble();

    // Stage 2: Less 2 (on sub1)
    double less2Amt = _d(_less2AmtCtrl);
    if (fromStage <= 2) {
      less2Amt = sub1 * _d(_less2PctCtrl) / 100;
      _less2AmtCtrl.text = _fmtClean(less2Amt);
    }
    final sub2 = (sub1 - less2Amt).clamp(0, double.infinity).toDouble();

    // Stage 3: VA 1 (on sub2) -> ADDS into unitRate!
    double va1Amt = _d(_va1AmtCtrl);
    if (fromStage <= 3) {
      va1Amt = sub2 * _d(_va1PctCtrl) / 100;
      _va1AmtCtrl.text = _fmtClean(va1Amt);
    }
    final unitRate = sub2 + va1Amt;

    // Stage 4: Qty multiplication
    final qty = _d(_qtyCtrl) <= 0 ? 1.0 : _d(_qtyCtrl);
    final qtyTotal = unitRate * qty;

    // Stage 5: VA 2 (on qtyTotal)
    double va2Amt = _d(_va2AmtCtrl);
    if (fromStage <= 5) {
      va2Amt = qtyTotal * _d(_va2PctCtrl) / 100;
      _va2AmtCtrl.text = _fmt2(va2Amt);
    }
    final sub3 = qtyTotal + va2Amt;

    // Stage 6: Round off (on sub3; positive = discount, negative = add-on)
    double roundAmt = _dSigned(_roundAmtCtrl);
    if (fromStage <= 6) {
      roundAmt = sub3 * _dSigned(_roundPctCtrl) / 100;
      if (roundAmt.abs() < 0.005) {
        _roundAmtCtrl.text = '0.00';
      } else if (roundAmt > 0) {
        _roundAmtCtrl.text = '- ${_fmt2(roundAmt)}';
      } else {
        _roundAmtCtrl.text = '+ ${_fmt2(roundAmt.abs())}';
      }
    }
    final billOffPct = _billLevelOff ? _d(_billOffPctCtrl) : 0.0;
    final billOffAmt = sub3 * billOffPct / 100;
    final taxableSub =
        (sub3 - roundAmt - billOffAmt).clamp(0, double.infinity).toDouble();

    // Stage 7: IGST + UTGST
    final halfGstPct = widget.line.variant.gstPercent / 2;
    final igstAmt = taxableSub * halfGstPct / 100;
    final utgstAmt = taxableSub * halfGstPct / 100;
    final computedTotal = taxableSub + igstAmt + utgstAmt;

    if (!preserveOverride) {
      _manualTotalOverride = null;
    }
    final finalTotal = _manualTotalOverride ?? computedTotal;
    _totalCtrl.text = _fmt2(finalTotal);

    _syncing = false;
  }

  _CartItemCalc _compute() {
    final rate = _d(_rateCtrl);
    final less1Amt = _d(_less1AmtCtrl);
    final sub1 = (rate - less1Amt).clamp(0, double.infinity).toDouble();

    final less2Amt = _d(_less2AmtCtrl);
    final sub2 = (sub1 - less2Amt).clamp(0, double.infinity).toDouble();

    final va1Amt = _d(_va1AmtCtrl);
    final unitRate = sub2 + va1Amt;

    final qty = _d(_qtyCtrl) <= 0 ? 1.0 : _d(_qtyCtrl);
    final qtyTotal = unitRate * qty;

    final va2Amt = _d(_va2AmtCtrl);
    final sub3 = qtyTotal + va2Amt;

    final roundAmt = _dSigned(_roundAmtCtrl);
    final billOffPct = _billLevelOff ? _d(_billOffPctCtrl) : 0.0;
    final billOffAmt = sub3 * billOffPct / 100;
    final taxableSub =
        (sub3 - roundAmt - billOffAmt).clamp(0, double.infinity).toDouble();

    final halfGstPct = widget.line.variant.gstPercent / 2;
    final igstAmt = taxableSub * halfGstPct / 100;
    final utgstAmt = taxableSub * halfGstPct / 100;
    final computedTotal = taxableSub + igstAmt + utgstAmt;
    final grandTotal = _manualTotalOverride ?? computedTotal;

    return _CartItemCalc(
      rate: rate,
      less1Amt: less1Amt,
      sub1: sub1,
      less2Amt: less2Amt,
      sub2: sub2,
      va1Amt: va1Amt,
      unitRate: unitRate,
      qty: qty,
      qtyTotal: qtyTotal,
      va2Amt: va2Amt,
      sub3: sub3,
      roundAmt: roundAmt,
      taxableSub: taxableSub,
      halfGstPct: halfGstPct,
      igstAmt: igstAmt,
      utgstAmt: utgstAmt,
      grandTotal: grandTotal,
    );
  }

  void _onAmountEdited({
    required int stage,
    required double base,
    required TextEditingController pctCtrl,
    required TextEditingController amtCtrl,
  }) {
    if (_syncing) return;
    _syncing = true;
    final amt = _d(amtCtrl);
    pctCtrl.text = base > 0 ? _fmtClean(amt * 100 / base) : '0';
    _syncing = false;
    _cascadeFromTop(fromStage: stage + 1);
    setState(() {});
  }

  void _onPercentEdited(int stage) {
    _cascadeFromTop(fromStage: stage);
    setState(() {});
  }

  /// Reverse-calculates Round off (including GST) whenever user edits TOTAL.
  void _onTotalEdited(String val) {
    if (_syncing) return;
    final targetTotal = double.tryParse(val.trim());
    if (targetTotal == null || targetTotal < 0) return;

    _syncing = true;
    final rate = _d(_rateCtrl);
    final less1Amt = _d(_less1AmtCtrl);
    final sub1 = (rate - less1Amt).clamp(0, double.infinity).toDouble();
    final less2Amt = _d(_less2AmtCtrl);
    final sub2 = (sub1 - less2Amt).clamp(0, double.infinity).toDouble();
    final va1Amt = _d(_va1AmtCtrl);
    final unitRate = sub2 + va1Amt;
    final qty = _d(_qtyCtrl) <= 0 ? 1.0 : _d(_qtyCtrl);
    final qtyTotal = unitRate * qty;
    final va2Amt = _d(_va2AmtCtrl);
    final sub3 = qtyTotal + va2Amt;

    final gstPct = widget.line.variant.gstPercent;
    final billOffPct = _billLevelOff ? _d(_billOffPctCtrl) : 0.0;
    final billOffAmt = sub3 * billOffPct / 100;
    final requiredTaxable = targetTotal / (1 + gstPct / 100);
    final roundAmt =
        sub3 - billOffAmt - requiredTaxable; // >0 means discount, <0 means add-on
    final roundPct = sub3 > 0 ? (roundAmt * 100 / sub3) : 0.0;

    if (roundAmt.abs() < 0.005) {
      _roundAmtCtrl.text = '0.00';
      _roundPctCtrl.text = '0';
    } else if (roundAmt > 0) {
      _roundAmtCtrl.text = '- ${_fmt2(roundAmt)}';
      _roundPctCtrl.text = _fmtClean(roundPct);
    } else {
      _roundAmtCtrl.text = '+ ${_fmt2(roundAmt.abs())}';
      _roundPctCtrl.text = '-${_fmtClean(roundPct.abs())}';
    }

    _manualTotalOverride = targetTotal;
    _syncing = false;
    setState(() {});
  }

  void _onUpdate() {
    final c = _compute();
    final updated = widget.line.copyWith(
      customRate: c.rate,
      less1Percent: _d(_less1PctCtrl),
      less2Percent: _d(_less2PctCtrl),
      va1Percent: _d(_va1PctCtrl),
      quantity: c.qty,
      weightGrams: widget.line.unit.toLowerCase() == 'gm'
          ? c.qty
          : widget.line.weightGrams,
      va2Percent: _d(_va2PctCtrl),
      roundOffPercent: _dSigned(_roundPctCtrl),
      roundOffRupees: c.roundAmt,
      billLevelOffPercent: _d(_billOffPctCtrl),
      applyBillLevelOff: _billLevelOff,
      manualTotalOverride: _manualTotalOverride,
      salesmanId: _salesmanId,
      helperId: _helperId,
      assemblerId: _assemblerId,
      clearSalesman: _salesmanId == null,
      clearHelper: _helperId == null,
      clearAssembler: _assemblerId == null,
      clearManualTotal: _manualTotalOverride == null,
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.line.variant;
    final c = _compute();
    final unitLabel = widget.line.unit.toLowerCase().isEmpty
        ? 'pc'
        : widget.line.unit.toLowerCase();

    return Scaffold(
      backgroundColor: AdminColors.background,
      appBar: AppBar(
        backgroundColor: AdminColors.surfaceAlt,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_circle_left_rounded,
            size: 28,
            color: AdminColors.charcoal,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.titleOverride ??
              (widget.isCatalogueMode ? 'EDIT VARIANT' : 'EDIT ITEM IN CART'),
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: AdminColors.charcoal,
          ),
        ),
        centerTitle: true,
        actions: [
          if (widget.onDelete != null)
            IconButton(
              tooltip: 'Delete Variant',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AdminColors.danger,
              ),
              onPressed: () async {
                await widget.onDelete!.call();
              },
            ),
        ],
      ),
      body: ResponsiveContainer(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            decoration: BoxDecoration(
              color: AdminColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AdminColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. CATEGORY (above ITEM)
                _readOnlyLeftRow(v.categoryName.toUpperCase(), '= CATEGORY'),
                const SizedBox(height: 8),

                // 2. ITEM (below CATEGORY)
                _readOnlyLeftRow(v.itemName.toUpperCase(), '= ITEM'),
                const SizedBox(height: 10),

                // 3. RATE
                Row(
                  children: [
                    _compactBox(
                      _rateCtrl,
                      width: 112,
                      onChanged: (_) => _onPercentEdited(1),
                    ),
                    const SizedBox(width: 8),
                    const Text('= RATE', style: _rowLabelStyle),
                  ],
                ),
                const SizedBox(height: 8),

                // 4. Less 1
                Row(
                  children: [
                    _compactBox(
                      _less1AmtCtrl,
                      width: 112,
                      onChanged: (_) => _onAmountEdited(
                        stage: 1,
                        base: c.rate,
                        pctCtrl: _less1PctCtrl,
                        amtCtrl: _less1AmtCtrl,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('= Less ', style: _rowLabelStyle),
                    _smallPctBox(
                      _less1PctCtrl,
                      onChanged: (_) => _onPercentEdited(1),
                    ),
                    const Text(' %', style: _rowLabelStyle),
                  ],
                ),
                const SizedBox(height: 6),

                // 5. SUB TOTAL 1
                _subTotalLeftLine(_fmtClean(c.sub1), '= SUB TOTAL'),
                const SizedBox(height: 8),

                // 6. Less 2
                Row(
                  children: [
                    _compactBox(
                      _less2AmtCtrl,
                      width: 112,
                      onChanged: (_) => _onAmountEdited(
                        stage: 2,
                        base: c.sub1,
                        pctCtrl: _less2PctCtrl,
                        amtCtrl: _less2AmtCtrl,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('= Less ', style: _rowLabelStyle),
                    _smallPctBox(
                      _less2PctCtrl,
                      onChanged: (_) => _onPercentEdited(2),
                    ),
                    const Text(' %', style: _rowLabelStyle),
                  ],
                ),
                const SizedBox(height: 6),

                // 7. SUB TOTAL 2
                _subTotalLeftLine(_fmtClean(c.sub2), '= SUB TOTAL'),
                const SizedBox(height: 8),

                // 8. VA 1 (adds into price!)
                Row(
                  children: [
                    _compactBox(
                      _va1AmtCtrl,
                      width: 112,
                      onChanged: (_) => _onAmountEdited(
                        stage: 3,
                        base: c.sub2,
                        pctCtrl: _va1PctCtrl,
                        amtCtrl: _va1AmtCtrl,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('= VA ', style: _rowLabelStyle),
                    _smallPctBox(
                      _va1PctCtrl,
                      onChanged: (_) => _onPercentEdited(3),
                    ),
                    const Text(' %', style: _rowLabelStyle),
                  ],
                ),
                const SizedBox(height: 6),

                // 10. unitRate X [ qty ] pc = [ qtyTotal ] (right-aligned)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${_fmtClean(c.unitRate)}  X  ',
                      style: _rowLabelStyle,
                    ),
                    _smallPctBox(
                      _qtyCtrl,
                      width: 48,
                      onChanged: (_) => _onPercentEdited(4),
                    ),
                    Text('  $unitLabel =', style: _rowLabelStyle),
                    const SizedBox(width: 8),
                    _readOnlyAmtBox(_fmt2(c.qtyTotal), width: 108),
                  ],
                ),
                const SizedBox(height: 8),

                // 11. value addition 2 [ % ] % = [ amt ] (right-aligned)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Text('value addition ', style: _rowLabelStyle),
                    _smallPctBox(
                      _va2PctCtrl,
                      width: 44,
                      onChanged: (_) => _onPercentEdited(5),
                    ),
                    const Text(' % =', style: _rowLabelStyle),
                    const SizedBox(width: 8),
                    _compactBox(
                      _va2AmtCtrl,
                      width: 108,
                      onChanged: (_) => _onAmountEdited(
                        stage: 5,
                        base: c.qtyTotal,
                        pctCtrl: _va2PctCtrl,
                        amtCtrl: _va2AmtCtrl,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 12. SUB TOTAL = (after VA 2)
                _summaryRightRow('SUB TOTAL =', _fmt2(c.sub3)),
                const SizedBox(height: 8),

                // 13. Round off [ % ] % = [ -amt ] (Yellow highlight, right-aligned)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Text('Round off ', style: _rowLabelStyle),
                    _smallPctBox(
                      _roundPctCtrl,
                      width: 44,
                      yellow: true,
                      onChanged: (_) => _onPercentEdited(6),
                    ),
                    const Text(' % =', style: _rowLabelStyle),
                    const SizedBox(width: 8),
                    _compactBox(
                      _roundAmtCtrl,
                      width: 108,
                      yellow: true,
                      allowMinus: true,
                      onChanged: (_) => _onAmountEdited(
                        stage: 6,
                        base: c.sub3,
                        pctCtrl: _roundPctCtrl,
                        amtCtrl: _roundAmtCtrl,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // 13b. Bill level off [ % ] % small checkbox + calculated amount
                if (!widget.isCatalogueMode)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: Transform.scale(
                          scale: 0.85,
                          child: Checkbox(
                            value: _billLevelOff,
                            activeColor: _accentGreen,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            onChanged: (v) {
                              setState(() => _billLevelOff = v ?? true);
                              _onPercentEdited(6);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Bill level off ',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AdminColors.muted,
                        ),
                      ),
                      _smallPctBox(
                        _billOffPctCtrl,
                        width: 42,
                        onChanged: (_) => _onPercentEdited(6),
                      ),
                      const Text(
                        ' %',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AdminColors.muted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 108,
                        child: Text(
                          (_billLevelOff &&
                                  c.sub3 * _d(_billOffPctCtrl) / 100 > 0)
                              ? '- ${_fmt2(c.sub3 * _d(_billOffPctCtrl) / 100)}'
                              : '0.00',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 8),

                // 14. SUB TOTAL = (taxable value)
                _summaryRightRow('SUB TOTAL =', _fmt2(c.taxableSub)),
                const SizedBox(height: 4),

                // 15. igst
                _summaryRightRow(
                  'igst ${_fmtClean(c.halfGstPct)}% =',
                  _fmt2(c.igstAmt),
                ),
                const SizedBox(height: 4),

                // 16. utgst
                _summaryRightRow(
                  'utgst ${_fmtClean(c.halfGstPct)}% =',
                  _fmt2(c.utgstAmt),
                ),
                const SizedBox(height: 10),

                // 17. TOTAL = [ amt ] (Yellow highlight, bold, right-aligned)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Text(
                      'TOTAL =',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AdminColors.charcoal,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 132,
                      height: 42,
                      child: TextField(
                        controller: _totalCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}'),
                          ),
                        ],
                        textAlign: TextAlign.right,
                        onChanged: _onTotalEdited,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AdminColors.charcoal,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: _yellowBox,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: _yellowBorder,
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: AdminColors.charcoal,
                              width: 1.6,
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

          if (!widget.isCatalogueMode) ...[
            const SizedBox(height: 14),

            // Staff dropdowns: salesman, helper, Assembler
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AdminColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AdminColors.border),
              ),
              child: Column(
                children: [
                  _staffRow(
                    'salesman =',
                    _salesmanId,
                    (val) => setState(() => _salesmanId = val),
                  ),
                  const SizedBox(height: 8),
                  _staffRow(
                    'helper =',
                    _helperId,
                    (val) => setState(() => _helperId = val),
                  ),
                  const SizedBox(height: 8),
                  _staffRow(
                    'Assembler =',
                    _assemblerId,
                    (val) => setState(() => _assemblerId = val),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: const BoxDecoration(
            color: AdminColors.surface,
            border: Border(top: BorderSide(color: AdminColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AdminColors.charcoal),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'CANCEL',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton(
                    onPressed: _onUpdate,
                    style: FilledButton.styleFrom(
                      backgroundColor: _accentGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'UPDATE',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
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

  Widget _readOnlyLeftRow(String value, String label) {
    return Row(
      children: [
        Container(
          width: 158,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: AdminColors.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AdminColors.border),
          ),
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AdminColors.charcoal,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: _rowLabelStyle),
      ],
    );
  }

  Widget _subTotalLeftLine(String value, String label) {
    return Row(
      children: [
        SizedBox(
          width: 112,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AdminColors.charcoal,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: _rowLabelStyle.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _summaryRightRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(label, style: _rowLabelStyle),
        const SizedBox(width: 8),
        SizedBox(
          width: 108,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AdminColors.charcoal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _readOnlyAmtBox(String value, {double width = 108}) {
    return Container(
      width: width,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        color: AdminColors.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AdminColors.border),
      ),
      child: Text(
        value,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AdminColors.charcoal,
        ),
      ),
    );
  }

  Widget _compactBox(
    TextEditingController ctrl, {
    required double width,
    required ValueChanged<String> onChanged,
    bool yellow = false,
    bool allowMinus = false,
  }) {
    return SizedBox(
      width: width,
      height: 36,
      child: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            allowMinus
                ? RegExp(r'^-?\s?\d*\.?\d{0,2}')
                : RegExp(r'^\d*\.?\d{0,2}'),
          ),
        ],
        textAlign: TextAlign.right,
        onChanged: onChanged,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AdminColors.charcoal,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: yellow ? _yellowBox : AdminColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: yellow ? _yellowBorder : AdminColors.border,
              width: yellow ? 1.4 : 1,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _accentGreen, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _smallPctBox(
    TextEditingController ctrl, {
    required ValueChanged<String> onChanged,
    double width = 46,
    bool yellow = false,
  }) {
    return SizedBox(
      width: width,
      height: 32,
      child: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
        ],
        textAlign: TextAlign.center,
        onChanged: onChanged,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AdminColors.charcoal,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: yellow ? _yellowBox : AdminColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 4,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(
              color: yellow ? _yellowBorder : AdminColors.border,
              width: yellow ? 1.4 : 1,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: _accentGreen, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _staffRow(
    String label,
    String? value,
    ValueChanged<String?> onChanged,
  ) {
    final safeValue = widget.employees.any((e) => e.id == value) ? value : null;
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AdminColors.charcoal,
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AdminColors.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AdminColors.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                value: safeValue,
                isExpanded: true,
                hint: const Text(
                  'Select',
                  style: TextStyle(color: AdminColors.muted),
                ),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AdminColors.charcoal,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('None'),
                  ),
                  ...widget.employees.map(
                    (e) => DropdownMenuItem<String?>(
                      value: e.id,
                      child: Text(e.fullName, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

const TextStyle _rowLabelStyle = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w600,
  color: AdminColors.charcoal,
);

class _CartItemCalc {
  final double rate;
  final double less1Amt;
  final double sub1;
  final double less2Amt;
  final double sub2;
  final double va1Amt;
  final double unitRate;
  final double qty;
  final double qtyTotal;
  final double va2Amt;
  final double sub3;
  final double roundAmt;
  final double taxableSub;
  final double halfGstPct;
  final double igstAmt;
  final double utgstAmt;
  final double grandTotal;

  const _CartItemCalc({
    required this.rate,
    required this.less1Amt,
    required this.sub1,
    required this.less2Amt,
    required this.sub2,
    required this.va1Amt,
    required this.unitRate,
    required this.qty,
    required this.qtyTotal,
    required this.va2Amt,
    required this.sub3,
    required this.roundAmt,
    required this.taxableSub,
    required this.halfGstPct,
    required this.igstAmt,
    required this.utgstAmt,
    required this.grandTotal,
  });
}
