import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/admin_shell.dart';
import '../items/item_models.dart';
import '../rates/rates_screen.dart';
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
  final List<({String roleCode, String roleName, double percentage})>
  incentiveRules;
  final List<VariantModel> availableVariants;
  final List<ItemModel> availableItems;

  const BillLineEditorScreen({
    super.key,
    required this.line,
    required this.employees,
    this.isCatalogueMode = false,
    this.titleOverride,
    this.onDelete,
    this.incentiveRules = const [],
    this.availableVariants = const [],
    this.availableItems = const [],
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
  late final TextEditingController _pcCountCtrl;
  late final TextEditingController _incentivePerPcCtrl;
  late final TextEditingController _variantNameCtrl;
  late final TextEditingController _noteCtrl;

  String? _salesmanId;
  String? _helperId;
  String? _assemblerId;
  double? _manualTotalOverride;
  bool _billLevelOff = true;
  bool _va2PerPiece = false;
  bool _incentiveByPercent = false;
  bool _syncing = false;
  late String _unit;
  late String _calcMode;
  late String _rateSource;
  late VariantModel _selectedVariant;
  List<RateEntry> _dailyRates = const [];
  String? _selectedRateCategory;
  String? _selectedCommodityName;
  final Map<String, TextEditingController> _rolePctCtrls = {};
  final Map<String, TextEditingController> _roleAmtCtrls = {};

  static const _defaultIncentiveRoles = <({String code, String label})>[
    (code: 'rm', label: 'rm'),
    (code: 'receptionist', label: 'receptionist'),
    (code: 'team', label: 'team'),
    (code: 'incharge', label: 'incharge'),
    (code: 'consultant', label: 'consultant'),
    (code: 'salesman', label: 'salesman'),
    (code: 'helper', label: 'helper'),
    (code: 'assembler', label: 'assembler'),
    (code: 'biller', label: 'biller'),
    (code: 'cashier', label: 'cashier'),
    (code: 'all_team_members', label: 'all teams members'),
  ];

  @override
  void initState() {
    super.initState();
    final l = widget.line;
    _selectedVariant = l.variant;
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
    _va2PerPiece = l.va2PerPiece;
    _va2AmtCtrl = TextEditingController(
      text: l.va2PerPiece ? _fmt2(l.va2FlatAmount) : '',
    );
    _roundPctCtrl = TextEditingController(text: _fmtClean(l.roundOffPercent));
    _roundAmtCtrl = TextEditingController();
    _billOffPctCtrl = TextEditingController(
      text: _fmtClean(l.billLevelOffPercent),
    );
    _totalCtrl = TextEditingController();

    _salesmanId = l.salesmanId;
    _helperId = l.helperId;
    _assemblerId = l.assemblerId;
    _billLevelOff = widget.isCatalogueMode ? false : l.applyBillLevelOff;
    _manualTotalOverride = l.manualTotalOverride;
    final rawUnit = l.unit.toLowerCase();
    _unit = (rawUnit == 'gr' || rawUnit == 'gm') ? 'gr' : 'pc';
    if (l.less1Percent > 0 || l.less2Percent > 0) {
      _calcMode = 'discount';
    } else if (_unit == 'gr') {
      _calcMode = 'weight';
    } else {
      _calcMode = 'pc';
    }
    final pm = l.variant.pricingMode;
    _rateSource =
        (pm == 'dynamic_gold' ||
            pm == 'dynamic_silver' ||
            pm.startsWith('dynamic:'))
        ? pm
        : (l.rateSource ?? 'static');
    _pcCountCtrl = TextEditingController(
      text: l.pieceCount > 0 ? _fmtClean(l.pieceCount) : '1',
    );
    _incentivePerPcCtrl = TextEditingController(
      text: _fmtClean(
        l.incentivePerPieceOverride ?? l.variant.incentivePerPiece,
      ),
    );
    _variantNameCtrl = TextEditingController(
      text: l.variantNameOverride ?? l.variant.variantName,
    );
    _noteCtrl = TextEditingController(text: l.note);
    final initialPool = _d(_incentivePerPcCtrl);
    for (final r in _defaultIncentiveRoles) {
      final found = widget.incentiveRules
          .where((rule) => rule.roleCode.toLowerCase() == r.code)
          .firstOrNull;
      final pct = found?.percentage ?? 0;
      final amt = initialPool * pct / 100;
      _rolePctCtrls[r.code] = TextEditingController(text: _fmtClean(pct));
      _roleAmtCtrls[r.code] = TextEditingController(text: _fmtClean(amt));
    }

    _cascadeFromTop(
      fromStage: 1,
      preserveOverride: _manualTotalOverride != null,
    );
    _loadDailyRates();
  }

  bool get _isDynamicRate =>
      _rateSource == 'dynamic' ||
      _rateSource == 'dynamic_gold' ||
      _rateSource == 'dynamic_silver' ||
      _rateSource.startsWith('dynamic:');

  Future<void> _loadDailyRates() async {
    await DynamicRateVariantStore.ensureLoaded();
    await VariantCalcMetaStore.ensureLoaded();
    final storedMeta = VariantCalcMetaStore.get(_selectedVariant.id);
    if (widget.isCatalogueMode && storedMeta != null && mounted) {
      setState(() {
        if (_noteCtrl.text.isEmpty && storedMeta.description.isNotEmpty) {
          _noteCtrl.text = storedMeta.description;
        }
        if (storedMeta.incentiveByPercent) {
          _incentiveByPercent = true;
          _incentivePerPcCtrl.text = _fmtClean(storedMeta.incentivePercent);
        }
        if (storedMeta.va2PerPiece) {
          _va2PerPiece = true;
          _va2AmtCtrl.text = _fmt2(storedMeta.va2FlatAmount);
          _cascadeFromTop(
            fromStage: 1,
            preserveOverride: _manualTotalOverride != null,
          );
        }
      });
      _syncRoleAmountsFromPool();
    }
    final storedSource = DynamicRateVariantStore.get(_selectedVariant.id);
    if (storedSource != null && !_isDynamicRate) {
      _rateSource = storedSource;
    }
    final rates = await const RatesRepository().fetchRates();
    if (!mounted) return;
    _dailyRates = rates;
    if (!_isDynamicRate &&
        (_unit == 'gr' || _unit == 'gm') &&
        (_d(_rateCtrl) == 0 || _selectedVariant.id.isEmpty)) {
      final inferred = inferGramRateSource(
        _selectedVariant.categoryName,
        _selectedVariant.itemName,
        _selectedVariant.variantName,
        _dailyRates,
      );
      if (inferred != null) {
        _rateSource = inferred;
      }
    }
    if (_isDynamicRate) {
      final match = resolveDynamicRateEntry(_dailyRates, _rateSource);
      final dyn = match?.todayRate;
      setState(() {
        if (match != null) {
          _selectedRateCategory = match.category;
          _selectedCommodityName = match.commodity;
        }
        if (dyn != null &&
            dyn > 0 &&
            (widget.line.customRate == null || _d(_rateCtrl) <= 0)) {
          _rateCtrl.text = _fmtClean(dyn);
          _cascadeFromTop(fromStage: 0);
        }
      });
    }
  }

  Future<void> _pickDynamicRate() async {
    final currentId = _rateSource.startsWith('dynamic:')
        ? _rateSource.substring('dynamic:'.length)
        : null;
    final picked = await Navigator.of(context).push<RateEntry>(
      MaterialPageRoute(
        builder: (_) =>
            RatesScreen(pickMode: true, initialSelectedRateId: currentId),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _rateSource = 'dynamic:${picked.id}';
        _selectedRateCategory = picked.category;
        _selectedCommodityName = picked.commodity;
        _rateCtrl.text = _fmtClean(picked.todayRate);
        _cascadeFromTop(fromStage: 0);
      });
    }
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
    _pcCountCtrl.dispose();
    _incentivePerPcCtrl.dispose();
    _variantNameCtrl.dispose();
    _noteCtrl.dispose();
    for (final c in _rolePctCtrls.values) {
      c.dispose();
    }
    for (final c in _roleAmtCtrls.values) {
      c.dispose();
    }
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

  /// Recalculates every downstream amount box from percentages in real order:
  /// RATE -> VA 1 -> SUB TOTAL (afterVa1) -> Less 1 -> SUB TOTAL (sub1) -> Less 2 -> SUB TOTAL (unitRate).
  void _cascadeFromTop({int fromStage = 0, bool preserveOverride = false}) {
    if (_syncing) return;
    _syncing = true;

    final rate = _d(_rateCtrl);

    // Stage 1: VA 1 (on rate; skipped in discount mode)
    double va1Amt = _calcMode == 'discount' ? 0.0 : _d(_va1AmtCtrl);
    if (_calcMode == 'discount') {
      _va1PctCtrl.text = '0';
      _va1AmtCtrl.text = '0';
    } else if (fromStage <= 1) {
      va1Amt = rate * _d(_va1PctCtrl) / 100;
      _va1AmtCtrl.text = _fmtClean(va1Amt);
    }
    final afterVa1 = rate + va1Amt;

    // Stage 2: Less 1 (on afterVa1; active only in discount mode)
    double less1Amt = _calcMode != 'discount' ? 0.0 : _d(_less1AmtCtrl);
    if (_calcMode != 'discount') {
      _less1PctCtrl.text = '0';
      _less1AmtCtrl.text = '0';
    } else if (fromStage <= 2) {
      less1Amt = afterVa1 * _d(_less1PctCtrl) / 100;
      _less1AmtCtrl.text = _fmtClean(less1Amt);
    }
    final sub1 = (afterVa1 - less1Amt).clamp(0, double.infinity).toDouble();

    // Stage 3: Less 2 (on sub1; active only in discount mode)
    double less2Amt = _calcMode != 'discount' ? 0.0 : _d(_less2AmtCtrl);
    if (_calcMode != 'discount') {
      _less2PctCtrl.text = '0';
      _less2AmtCtrl.text = '0';
    } else if (fromStage <= 3) {
      less2Amt = sub1 * _d(_less2PctCtrl) / 100;
      _less2AmtCtrl.text = _fmtClean(less2Amt);
    }
    final sub2 = (sub1 - less2Amt).clamp(0, double.infinity).toDouble();
    final unitRate = sub2;

    // Stage 4: Qty multiplication
    final qty = _d(_qtyCtrl) <= 0 ? 1.0 : _d(_qtyCtrl);
    final qtyTotal = unitRate * qty;

    // Stage 5: VA 2 (on qtyTotal; when _va2PerPiece is checked, only flat amount is added without %)
    double va2Amt = _d(_va2AmtCtrl);
    if (fromStage <= 5 && !_va2PerPiece) {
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
    final taxableSub = (sub3 - roundAmt - billOffAmt)
        .clamp(0, double.infinity)
        .toDouble();

    // Stage 7: IGST + UTGST
    final halfGstPct = _selectedVariant.gstPercent / 2;
    final igstAmt = taxableSub * halfGstPct / 100;
    final utgstAmt = taxableSub * halfGstPct / 100;
    final computedTotal = taxableSub + igstAmt + utgstAmt;

    if (!preserveOverride) {
      _manualTotalOverride = null;
    }
    final finalTotal = _manualTotalOverride ?? computedTotal;
    _totalCtrl.text = finalTotal.round().toString();

    _syncRoleAmountsQuiet(
      _incentiveByPercent
          ? ((qty > 0 ? (finalTotal / qty) : finalTotal) *
                _d(_incentivePerPcCtrl) /
                100.0)
          : _d(_incentivePerPcCtrl),
    );

    _syncing = false;
  }

  _CartItemCalc _compute() {
    final rate = _d(_rateCtrl);
    final va1Amt = _d(_va1AmtCtrl);
    final afterVa1 = rate + va1Amt;

    final less1Amt = _d(_less1AmtCtrl);
    final sub1 = (afterVa1 - less1Amt).clamp(0, double.infinity).toDouble();

    final less2Amt = _d(_less2AmtCtrl);
    final sub2 = (sub1 - less2Amt).clamp(0, double.infinity).toDouble();

    final unitRate = sub2;

    final qty = _d(_qtyCtrl) <= 0 ? 1.0 : _d(_qtyCtrl);
    final qtyTotal = unitRate * qty;

    final va2Amt = _d(_va2AmtCtrl);
    final sub3 = qtyTotal + va2Amt;

    final roundAmt = _dSigned(_roundAmtCtrl);
    final billOffPct = _billLevelOff ? _d(_billOffPctCtrl) : 0.0;
    final billOffAmt = sub3 * billOffPct / 100;
    final taxableSub = (sub3 - roundAmt - billOffAmt)
        .clamp(0, double.infinity)
        .toDouble();

    final halfGstPct = _selectedVariant.gstPercent / 2;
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
    if (stage == 5 && _va2PerPiece) {
      _cascadeFromTop(fromStage: stage + 1);
      setState(() {});
      return;
    }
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
    final va1Amt = _d(_va1AmtCtrl);
    final afterVa1 = rate + va1Amt;
    final less1Amt = _d(_less1AmtCtrl);
    final sub1 = (afterVa1 - less1Amt).clamp(0, double.infinity).toDouble();
    final less2Amt = _d(_less2AmtCtrl);
    final sub2 = (sub1 - less2Amt).clamp(0, double.infinity).toDouble();
    final unitRate = sub2;
    final qty = _d(_qtyCtrl) <= 0 ? 1.0 : _d(_qtyCtrl);
    final qtyTotal = unitRate * qty;
    final va2Amt = _d(_va2AmtCtrl);
    final sub3 = qtyTotal + va2Amt;

    final gstPct = _selectedVariant.gstPercent;
    final billOffPct = _billLevelOff ? _d(_billOffPctCtrl) : 0.0;
    final billOffAmt = sub3 * billOffPct / 100;
    final requiredTaxable = targetTotal / (1 + gstPct / 100);
    final roundAmt =
        sub3 -
        billOffAmt -
        requiredTaxable; // >0 means discount, <0 means add-on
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
    _syncRoleAmountsQuiet(
      _incentiveByPercent
          ? ((qty > 0 ? (targetTotal / qty) : targetTotal) *
                _d(_incentivePerPcCtrl) /
                100.0)
          : _d(_incentivePerPcCtrl),
    );
    _syncing = false;
    setState(() {});
  }

  void _onUpdate() {
    final c = _compute();
    final editedVariantName = _variantNameCtrl.text.trim();
    final updated = widget.line.copyWith(
      variant: _selectedVariant,
      variantNameOverride:
          widget.isCatalogueMode && editedVariantName.isNotEmpty
          ? editedVariantName
          : null,
      customRate: c.rate,
      less1Percent: _calcMode == 'discount' ? _d(_less1PctCtrl) : 0.0,
      less2Percent: _calcMode == 'discount' ? _d(_less2PctCtrl) : 0.0,
      va1Percent: _calcMode == 'discount' ? 0.0 : _d(_va1PctCtrl),
      quantity: c.qty,
      unit: _unit,
      rateSource: _rateSource,
      incentivePerPieceOverride: _effectiveIncentivePool(c),
      incentiveByPercent: _incentiveByPercent,
      incentivePercent: _incentiveByPercent ? _d(_incentivePerPcCtrl) : 0.0,
      pieceCount: _unit == 'gr'
          ? (_d(_pcCountCtrl) <= 0 ? 1.0 : _d(_pcCountCtrl))
          : c.qty,
      weightGrams: (_unit == 'gr' || _unit == 'gm')
          ? c.qty
          : widget.line.weightGrams,
      va2Percent: _va2PerPiece
          ? (c.qtyTotal > 0 ? (c.va2Amt * 100 / c.qtyTotal) : 0.0)
          : _d(_va2PctCtrl),
      va2PerPiece: _va2PerPiece,
      va2FlatAmount: _va2PerPiece ? c.va2Amt : 0.0,
      roundOffPercent: _dSigned(_roundPctCtrl),
      roundOffRupees: c.roundAmt,
      billLevelOffPercent: _d(_billOffPctCtrl),
      applyBillLevelOff: _billLevelOff,
      manualTotalOverride: _manualTotalOverride,
      note: _noteCtrl.text.trim(),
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
    final v = _selectedVariant;
    final c = _compute();
    final unitLabel = _unit;

    return Scaffold(
      backgroundColor: AdminColors.background,
      drawer: const AdminDrawer(),
      appBar: AppBar(
        backgroundColor: AdminColors.surfaceAlt,
        elevation: 0,
        leading: const AdminDrawerMenuButton(),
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
          const BackButton(),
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
                  if (widget.isCatalogueMode &&
                      widget.availableItems.isNotEmpty)
                    _catalogueCategoryRow(v)
                  else
                    _readOnlyLeftRow(
                      v.categoryName.toUpperCase(),
                      '= CATEGORY',
                    ),
                  const SizedBox(height: 8),

                  // 2. ITEM (below CATEGORY)
                  if (widget.isCatalogueMode &&
                      widget.availableItems.isNotEmpty)
                    _catalogueItemRow(v)
                  else
                    _readOnlyLeftRow(v.itemName.toUpperCase(), '= ITEM'),
                  if (widget.isCatalogueMode) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(
                          width: 112,
                          height: 36,
                          child: TextField(
                            controller: _variantNameCtrl,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AdminColors.charcoal,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              hintText: 'Variant Name',
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: AdminColors.border,
                                  width: 1.2,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: _accentGreen,
                                  width: 1.4,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('= VARIANT NAME', style: _rowLabelStyle),
                      ],
                    ),
                  ],
                  if (!widget.isCatalogueMode &&
                      widget.availableVariants.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _variantPickerRow(),
                  ],
                  const SizedBox(height: 8),
                  if (widget.isCatalogueMode)
                    Row(
                      children: [
                        Container(
                          width: 112,
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: AdminColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AdminColors.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _calcMode,
                              isExpanded: true,
                              isDense: true,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AdminColors.charcoal,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'weight',
                                  child: Text('by wt'),
                                ),
                                DropdownMenuItem(
                                  value: 'pc',
                                  child: Text('by pc'),
                                ),
                                DropdownMenuItem(
                                  value: 'discount',
                                  child: Text('By Discount'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val == null || val == _calcMode) return;
                                setState(() {
                                  _calcMode = val;
                                  _unit = val == 'weight' ? 'gr' : 'pc';
                                });
                                _cascadeFromTop(fromStage: 1);
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('= FORMULA', style: _rowLabelStyle),
                      ],
                    )
                  else
                    _readOnlyLeftRow(
                      _calcMode == 'weight'
                          ? 'by wt'
                          : (_calcMode == 'discount' ? 'By Discount' : 'by pc'),
                      '= FORMULA',
                    ),
                  const SizedBox(height: 10),

                  // 3. RATE (+ Static / Dynamic Gold / Dynamic Silver dropdown in Catalogue mode)
                  Row(
                    children: [
                      _compactBox(
                        _rateCtrl,
                        width: 112,
                        onChanged: (_) {
                          if (_isDynamicRate) {
                            _rateSource = 'static';
                            _selectedRateCategory = null;
                            _selectedCommodityName = null;
                          }
                          _onPercentEdited(1);
                        },
                      ),
                      const SizedBox(width: 8),
                      const Text('= RATE', style: _rowLabelStyle),
                      if (widget.isCatalogueMode) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                height: 30,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.surface,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AdminColors.border),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _isDynamicRate
                                        ? 'dynamic'
                                        : 'static',
                                    isExpanded: true,
                                    isDense: true,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.charcoal,
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'static',
                                        child: Text(
                                          'Static Rate',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'dynamic',
                                        child: Text(
                                          'Dynamic',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                    onChanged: (val) async {
                                      if (val == null) return;
                                      if (val == 'static') {
                                        setState(() {
                                          _rateSource = 'static';
                                          _selectedRateCategory = null;
                                          _selectedCommodityName = null;
                                        });
                                      } else {
                                        await _pickDynamicRate();
                                      }
                                    },
                                  ),
                                ),
                              ),
                              if (_isDynamicRate &&
                                  _selectedCommodityName != null &&
                                  _selectedCommodityName!.isNotEmpty)
                                InkWell(
                                  onTap: _pickDynamicRate,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'cat = ${_selectedRateCategory ?? ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: AdminColors.goldDark,
                                          ),
                                        ),
                                        Text(
                                          'com = ${_selectedCommodityName!}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 10.5,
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
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_calcMode != 'discount') ...[
                    Row(
                      children: [
                        _compactBox(
                          _va1AmtCtrl,
                          width: 112,
                          onChanged: (_) => _onAmountEdited(
                            stage: 1,
                            base: c.rate,
                            pctCtrl: _va1PctCtrl,
                            amtCtrl: _va1AmtCtrl,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('+ VA ', style: _rowLabelStyle),
                        _smallPctBox(
                          _va1PctCtrl,
                          onChanged: (_) => _onPercentEdited(1),
                        ),
                        const Text(' %', style: _rowLabelStyle),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (_calcMode == 'discount') ...[
                    // 4. Less 1
                    Row(
                      children: [
                        _compactBox(
                          _less1AmtCtrl,
                          width: 112,
                          onChanged: (_) => _onAmountEdited(
                            stage: 2,
                            base: c.rate + c.va1Amt,
                            pctCtrl: _less1PctCtrl,
                            amtCtrl: _less1AmtCtrl,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('- Less ', style: _rowLabelStyle),
                        _smallPctBox(
                          _less1PctCtrl,
                          onChanged: (_) => _onPercentEdited(2),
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
                            stage: 3,
                            base: c.sub1,
                            pctCtrl: _less2PctCtrl,
                            amtCtrl: _less2AmtCtrl,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('- Less ', style: _rowLabelStyle),
                        _smallPctBox(
                          _less2PctCtrl,
                          onChanged: (_) => _onPercentEdited(3),
                        ),
                        const Text(' %', style: _rowLabelStyle),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],

                  // 7. SUB TOTAL 2
                  // _subTotalLeftLine(_fmtClean(c.sub2), '= SUB TOTAL'),
                  // const SizedBox(height: 8),

                  // 8. VA 1 (adds into price!)
                  const SizedBox(height: 6),

                  // 10. unitRate X [ qty ] pc/gr = [ qtyTotal ]
                  if (_unit == 'gr') ...[
                    _splitCalcRow(
                      left: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 112,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(color: AdminColors.border),
                                ),
                                child: Text(
                                  _fmtClean(c.unitRate),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.danger,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Text('  x', style: _rowLabelStyle),
                        ],
                      ),
                      right: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _smallPctBox(
                            _qtyCtrl,
                            width: 48,
                            onChanged: (_) => _onPercentEdited(4),
                          ),
                          if (widget.isCatalogueMode) ...[
                            const SizedBox(width: 4),
                            _unitPicker(),
                            const SizedBox(
                              width: 16,
                              child: Text(
                                '=',
                                textAlign: TextAlign.center,
                                style: _rowLabelStyle,
                              ),
                            ),
                          ] else
                            const SizedBox(
                              width: 46,
                              child: Text(
                                'gr =',
                                textAlign: TextAlign.center,
                                style: _rowLabelStyle,
                              ),
                            ),
                          const SizedBox(width: 8),
                          _readOnlyAmtBox(_fmtClean(c.qtyTotal), width: 108),
                        ],
                      ),
                    ),
                  ] else
                    _splitCalcRow(
                      left: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 112,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            alignment: Alignment.centerRight,
                            child: Text(
                              _fmtClean(c.unitRate),
                              style: _rowLabelStyle.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const Text('  x', style: _rowLabelStyle),
                        ],
                      ),
                      right: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _smallPctBox(
                            _qtyCtrl,
                            width: 48,
                            onChanged: (_) => _onPercentEdited(4),
                          ),
                          if (widget.isCatalogueMode) ...[
                            const SizedBox(width: 4),
                            _unitPicker(),
                            const SizedBox(
                              width: 16,
                              child: Text(
                                '=',
                                textAlign: TextAlign.center,
                                style: _rowLabelStyle,
                              ),
                            ),
                          ] else
                            SizedBox(
                              width: 46,
                              child: Text(
                                '$unitLabel =',
                                textAlign: TextAlign.center,
                                style: _rowLabelStyle,
                              ),
                            ),
                          const SizedBox(width: 8),
                          _readOnlyAmtBox(_fmt2(c.qtyTotal), width: 108),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),

                  // 11. value addition 2: checkbox (flat pp amount vs %)
                  Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _va2PerPiece,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              activeColor: AdminColors.goldDark,
                              onChanged: (v) {
                                final next = v ?? false;
                                final curAmt = _d(_va2AmtCtrl);
                                setState(() {
                                  _va2PerPiece = next;
                                  if (!next) {
                                    _va2PctCtrl.text = c.qtyTotal > 0
                                        ? _fmtClean(curAmt * 100 / c.qtyTotal)
                                        : '0';
                                  }
                                });
                                _cascadeFromTop(fromStage: next ? 6 : 5);
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Text('VA ', style: _rowLabelStyle),
                          if (!_va2PerPiece)
                            _smallPctBox(
                              _va2PctCtrl,
                              width: 48,
                              onChanged: (_) => _onPercentEdited(5),
                            )
                          else
                            Container(
                              width: 48,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AdminColors.surfaceAlt,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AdminColors.border),
                              ),
                              child: const Text(
                                'NA',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ),
                          const SizedBox(
                            width: 46,
                            child: Text(
                              '% =',
                              textAlign: TextAlign.center,
                              style: _rowLabelStyle,
                            ),
                          ),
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
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 12. SUB TOTAL = (after VA 2) or @perPc x pc = sub3 for gram items
                  if (_unit == 'gr')
                    _splitCalcRow(
                      left: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 112,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(color: AdminColors.border),
                                ),
                                child: Text(
                                  '@${_fmtClean(c.sub3 / ((_d(_pcCountCtrl) <= 0) ? 1 : _d(_pcCountCtrl)))}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.danger,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Text('  x', style: _rowLabelStyle),
                        ],
                      ),
                      right: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 48,
                            height: 32,
                            child: TextField(
                              controller: _pcCountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.charcoal,
                              ),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: true,
                                fillColor: AdminColors.surface,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: const BorderSide(
                                    color: AdminColors.border,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: const BorderSide(
                                    color: AdminColors.charcoal,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(
                            width: 46,
                            child: Text(
                              'pc =',
                              textAlign: TextAlign.center,
                              style: _rowLabelStyle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _readOnlyAmtBox(_fmtClean(c.sub3), width: 108),
                        ],
                      ),
                    )
                  else
                    _summaryRightRow('SUM =', _fmt2(c.sub3)),
                  const SizedBox(height: 8),

                  // 13. Round off [ % ] % = [ -amt ] (right-aligned)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Text('round off ', style: _rowLabelStyle),
                      _smallPctBox(
                        _roundPctCtrl,
                        width: 48,
                        onChanged: (_) => _onPercentEdited(6),
                      ),
                      const SizedBox(
                        width: 46,
                        child: Text(
                          '% =',
                          textAlign: TextAlign.center,
                          style: _rowLabelStyle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _compactBox(
                        _roundAmtCtrl,
                        width: 108,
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
                          width: 48,
                          onChanged: (_) => _onPercentEdited(6),
                        ),
                        const SizedBox(
                          width: 46,
                          child: Text(
                            '% =',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AdminColors.muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 108,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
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
                    '+ igst ${_fmtClean(c.halfGstPct)}% =',
                    _fmt2(c.igstAmt),
                  ),
                  const SizedBox(height: 4),

                  // 16. utgst
                  _summaryRightRow(
                    '+ utgst ${_fmtClean(c.halfGstPct)}% =',
                    _fmt2(c.utgstAmt),
                  ),
                  const SizedBox(height: 4),

                  // 16b. Decimal Round off
                  Builder(
                    builder: (_) {
                      final decDiff =
                          c.grandTotal.roundToDouble() - c.grandTotal;
                      final decText = decDiff.abs() < 0.005
                          ? '0.00'
                          : (decDiff > 0
                                ? '+ ${_fmt2(decDiff)}'
                                : '- ${_fmt2(decDiff.abs())}');
                      return _summaryRightRow('Round off =', decText);
                    },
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
                            //  fillColor: _yellowBox,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: AdminColors.border,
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

            if (widget.isCatalogueMode) ...[
              const SizedBox(height: 12),
              _buildCatalogueIncentiveCard(),
            ] else ...[
              const SizedBox(height: 14),

              // Notes field above salesman container
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AdminColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AdminColors.border),
                ),
                child: TextField(
                  controller: _noteCtrl,
                  minLines: 2,
                  maxLines: 4,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AdminColors.charcoal,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Notes',
                    hintText: 'Add item note...',
                    isDense: true,
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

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

  double _effectiveIncentivePool(_CartItemCalc c) {
    final val = _d(_incentivePerPcCtrl);
    if (!_incentiveByPercent) return val;
    final perPcTotal = c.qty > 0 ? (c.grandTotal / c.qty) : c.grandTotal;
    return perPcTotal * val / 100.0;
  }

  void _syncRoleAmountsQuiet(double pool) {
    if (_rolePctCtrls.isEmpty || _roleAmtCtrls.isEmpty) return;
    for (final r in _defaultIncentiveRoles) {
      final pctCtrl = _rolePctCtrls[r.code];
      final amtCtrl = _roleAmtCtrls[r.code];
      if (pctCtrl == null || amtCtrl == null) continue;
      final pct = _d(pctCtrl);
      amtCtrl.text = (pool * pct / 100).toStringAsFixed(2);
    }
  }

  void _syncRoleAmountsFromPool() {
    _syncRoleAmountsQuiet(_effectiveIncentivePool(_compute()));
    setState(() {});
  }

  void _onRolePctChanged(String code) {
    final pool = _effectiveIncentivePool(_compute());
    final pct = _d(_rolePctCtrls[code]!);
    _roleAmtCtrls[code]!.text = (pool * pct / 100).toStringAsFixed(2);
    setState(() {});
  }

  void _onRoleAmtChanged(String code) {
    double sum = 0;
    for (final r in _defaultIncentiveRoles) {
      sum += _d(_roleAmtCtrls[r.code]!);
    }
    if (_incentiveByPercent) {
      final c = _compute();
      final perPcTotal = c.qty > 0 ? (c.grandTotal / c.qty) : c.grandTotal;
      _incentivePerPcCtrl.text = perPcTotal > 0
          ? _fmtClean(sum * 100 / perPcTotal)
          : '0';
    } else {
      _incentivePerPcCtrl.text = _fmtClean(sum);
    }
    setState(() {});
  }

  Widget _buildCatalogueIncentiveCard() {
    double totalPct = 0;
    double totalAmt = 0;
    for (final r in _defaultIncentiveRoles) {
      totalPct += _d(_rolePctCtrls[r.code]!);
      totalAmt += _d(_roleAmtCtrls[r.code]!);
    }
    final calcPool = _effectiveIncentivePool(_compute());

    return Container(
      decoration: BoxDecoration(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Checkbox(
                    value: _incentiveByPercent,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    activeColor: AdminColors.goldDark,
                    onChanged: (v) {
                      final next = v ?? false;
                      final c = _compute();
                      final perPcTotal = c.qty > 0
                          ? (c.grandTotal / c.qty)
                          : c.grandTotal;
                      final curVal = _d(_incentivePerPcCtrl);
                      setState(() {
                        _incentiveByPercent = next;
                        if (next) {
                          _incentivePerPcCtrl.text = perPcTotal > 0
                              ? _fmtClean(curVal * 100 / perPcTotal)
                              : '0';
                        } else {
                          _incentivePerPcCtrl.text = _fmtClean(
                            perPcTotal * curVal / 100,
                          );
                        }
                      });
                      _syncRoleAmountsFromPool();
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _incentiveByPercent
                            ? 'incentive % wise'
                            : 'incentive per piece',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      if (_incentiveByPercent)
                        Text(
                          '= ₹${_fmtClean(calcPool)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AdminColors.goldDark,
                          ),
                        ),
                    ],
                  ),
                ),
                _compactBox(
                  _incentivePerPcCtrl,
                  width: 84,
                  yellow: true,
                  onChanged: (_) => _syncRoleAmountsFromPool(),
                ),
                const SizedBox(width: 4),
                Text(
                  _incentiveByPercent ? '%' : '₹',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.charcoal,
                  ),
                ),
              ],
            ),
          ),
          // Header: roles | percentage | amt
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: AdminColors.background,
              border: Border(
                top: BorderSide(color: AdminColors.border),
                bottom: BorderSide(color: AdminColors.charcoal, width: 1.2),
              ),
            ),
            child: const Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    'roles',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'percentage',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Text(
                    'amt',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final r in _defaultIncentiveRoles)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AdminColors.border, width: 0.6),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      r.label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Flexible(
                          child: _compactBox(
                            _rolePctCtrls[r.code]!,
                            width: 58,
                            onChanged: (_) => _onRolePctChanged(r.code),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Text(
                          '%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Flexible(
                          child: _compactBox(
                            _roleAmtCtrls[r.code]!,
                            width: 64,
                            onChanged: (_) => _onRoleAmtChanged(r.code),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Text(
                          '₹',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          // Footer: total | <sum %> | ₹ <sum amt>
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: const BoxDecoration(
              color: AdminColors.surfaceAlt,
              border: Border(
                top: BorderSide(color: AdminColors.charcoal, width: 1.2),
              ),
            ),
            child: Row(
              children: [
                const Expanded(
                  flex: 4,
                  child: Text(
                    'total',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    '${totalPct.toStringAsFixed(2)}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Text(
                    '${totalAmt.toStringAsFixed(2)} ₹',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _variantPickerRow() {
    final itemVars = widget.availableVariants
        .where((x) => x.itemId == _selectedVariant.itemId)
        .toList();
    final list = itemVars.isNotEmpty ? itemVars : widget.availableVariants;
    final currentId = list.any((x) => x.id == _selectedVariant.id)
        ? _selectedVariant.id
        : list.first.id;
    return Row(
      children: [
        Container(
          width: 200,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: AdminColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AdminColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currentId,
              isExpanded: true,
              isDense: true,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
              items: list
                  .map(
                    (vr) => DropdownMenuItem<String>(
                      value: vr.id,
                      child: Text(
                        vr.variantName,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (id) {
                if (id == null) return;
                final chosen = list.where((x) => x.id == id).firstOrNull;
                if (chosen == null) return;
                setState(() {
                  _selectedVariant = chosen;
                  _rateCtrl.text = _fmtClean(chosen.rate);
                  _less1PctCtrl.text = _fmtClean(chosen.discountPercent);
                  _va1PctCtrl.text = _fmtClean(chosen.valueAdditionPercent);
                  final u = chosen.unit.toLowerCase();
                  _unit = (u == 'gr' || u == 'gm') ? 'gr' : 'pc';
                  _manualTotalOverride = null;
                  _cascadeFromTop(fromStage: 1);
                });
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text('= VARIANT', style: _rowLabelStyle),
      ],
    );
  }

  Widget _unitPicker() {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AdminColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _unit,
          isDense: true,
          style: _rowLabelStyle,
          items: const [
            DropdownMenuItem(value: 'pc', child: Text('pc')),
            DropdownMenuItem(value: 'gr', child: Text('gr')),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _unit = val;
                if (val == 'gr') {
                  _calcMode = 'weight';
                } else if (_calcMode == 'weight') {
                  _calcMode = 'pc';
                }
                if (val == 'gr' && !_isDynamicRate && _dailyRates.isNotEmpty) {
                  final inferred = inferGramRateSource(
                    _selectedVariant.categoryName,
                    _selectedVariant.itemName,
                    _selectedVariant.variantName,
                    _dailyRates,
                  );
                  if (inferred != null) {
                    final match = resolveDynamicRateEntry(
                      _dailyRates,
                      inferred,
                    );
                    if (match != null && match.todayRate > 0) {
                      _rateSource = inferred;
                      _selectedRateCategory = match.category;
                      _selectedCommodityName = match.commodity;
                      _rateCtrl.text = _fmtClean(match.todayRate);
                      _cascadeFromTop(fromStage: 0);
                    }
                  }
                }
              });
            }
          },
        ),
      ),
    );
  }

  Widget _catalogueCategoryRow(VariantModel v) {
    final seenIds = <String>{};
    final cats = <({String id, String name})>[];
    for (final it in widget.availableItems) {
      if (seenIds.add(it.categoryId)) {
        cats.add((
          id: it.categoryId,
          name: it.categoryName.trim().isEmpty
              ? 'UNCATEGORIZED'
              : it.categoryName.trim().toUpperCase(),
        ));
      }
    }
    cats.sort((a, b) => a.name.compareTo(b.name));
    final currentCatId = cats.any((c) => c.id == v.categoryId)
        ? v.categoryId
        : (cats.isNotEmpty ? cats.first.id : null);

    return Row(
      children: [
        Container(
          width: 112,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AdminColors.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AdminColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currentCatId,
              isExpanded: true,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
              items: cats
                  .map(
                    (c) => DropdownMenuItem(
                      value: c.id,
                      child: Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (newCatId) {
                if (newCatId == null) return;
                final matchingItems =
                    widget.availableItems
                        .where((it) => it.categoryId == newCatId)
                        .toList()
                      ..sort(
                        (a, b) => a.name.toLowerCase().compareTo(
                          b.name.toLowerCase(),
                        ),
                      );
                if (matchingItems.isEmpty) return;
                final picked = matchingItems.first;
                _applyPickedItem(picked, v);
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text('= CATEGORY', style: _rowLabelStyle),
      ],
    );
  }

  Widget _catalogueItemRow(VariantModel v) {
    final catItems =
        widget.availableItems
            .where((it) => it.categoryId == v.categoryId)
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    final currentItemId = catItems.any((it) => it.id == v.itemId)
        ? v.itemId
        : (catItems.isNotEmpty ? catItems.first.id : null);

    return Row(
      children: [
        Container(
          width: 112,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AdminColors.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AdminColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currentItemId,
              isExpanded: true,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
              items: catItems
                  .map(
                    (it) => DropdownMenuItem(
                      value: it.id,
                      child: Text(
                        it.name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (newItemId) {
                if (newItemId == null) return;
                final picked = catItems
                    .where((it) => it.id == newItemId)
                    .firstOrNull;
                if (picked == null) return;
                _applyPickedItem(picked, v);
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text('= ITEM', style: _rowLabelStyle),
      ],
    );
  }

  void _applyPickedItem(ItemModel picked, VariantModel v) {
    if (!widget.isCatalogueMode && widget.availableVariants.isNotEmpty) {
      final matchedVar = widget.availableVariants
          .where((x) => x.itemId == picked.id)
          .firstOrNull;
      if (matchedVar != null) {
        setState(() {
          _selectedVariant = matchedVar;
          _rateCtrl.text = _fmtClean(matchedVar.rate);
          _less1PctCtrl.text = _fmtClean(matchedVar.discountPercent);
          _va1PctCtrl.text = _fmtClean(matchedVar.valueAdditionPercent);
          final u = matchedVar.unit.toLowerCase();
          _unit = (u == 'gr' || u == 'gm') ? 'gr' : 'pc';
          _manualTotalOverride = null;
          _cascadeFromTop(fromStage: 1);
        });
        return;
      }
    }
    setState(() {
      _selectedVariant = VariantModel(
        id: v.id,
        categoryId: picked.categoryId,
        categoryName: picked.categoryName,
        itemId: picked.id,
        itemName: picked.name,
        hsnCode: picked.hsnCode.isNotEmpty ? picked.hsnCode : v.hsnCode,
        variantName: v.variantName,
        pricingMode: v.pricingMode,
        rate: v.rate,
        discountPercent: v.discountPercent,
        valueAdditionPercent: v.valueAdditionPercent,
        unit: v.unit,
        gstPercent: picked.gstPercent > 0 ? picked.gstPercent : v.gstPercent,
        incentivePerPiece: v.incentivePerPiece,
        weightGrams: v.weightGrams,
        availableQty: v.availableQty,
        isActive: v.isActive,
      );
    });
  }

  Widget _splitCalcRow({required Widget left, required Widget right}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minW = constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: minW),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [left, const SizedBox(width: 8), right],
            ),
          ),
        );
      },
    );
  }

  Widget _readOnlyLeftRow(String value, String label) {
    return Row(
      children: [
        Container(
          width: 200,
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

  Widget _summaryRightRow(
    String label,
    String value, {
    Color? valueColor,
    bool yellowBox = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(label, style: _rowLabelStyle),
        const SizedBox(width: 8),
        yellowBox
            ? Container(
                width: 108,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                alignment: Alignment.centerRight,
                decoration: BoxDecoration(
                  color: _yellowBox,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _yellowBorder, width: 1.4),
                ),
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.charcoal,
                  ),
                ),
              )
            : Container(
                width: 108,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: valueColor != null
                        ? FontWeight.w800
                        : FontWeight.w700,
                    color: valueColor ?? AdminColors.charcoal,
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
          //  fillColor: yellow ? _yellowBox : AdminColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: AdminColors.border,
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
          fillColor: AdminColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 4,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(
              color: AdminColors.border,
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
