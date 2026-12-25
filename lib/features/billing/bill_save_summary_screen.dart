import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/admin_theme.dart';
import '../users/employee_model.dart';
import 'billing_admin_screen.dart';

class BillSaveSummaryResult {
  final String phone;
  final String buyer;
  final String address;
  final String state;
  final double billLessPercent;
  final double billLessAmount;
  final double cashAmount;
  final double upiAmount;
  final double bankAmount;
  final String promiseDate;
  final String? billerId;
  final String? cashierId;
  final bool isComplete;

  const BillSaveSummaryResult({
    required this.phone,
    required this.buyer,
    required this.address,
    required this.state,
    required this.billLessPercent,
    required this.billLessAmount,
    required this.cashAmount,
    required this.upiAmount,
    required this.bankAmount,
    required this.promiseDate,
    this.billerId,
    this.cashierId,
    this.isComplete = false,
  });
}

class BillSaveSummaryScreen extends StatefulWidget {
  final List<DraftBillLine> lines;
  final List<EmployeeModel> employees;
  final String initialPhone;
  final String initialBuyer;
  final String? initialBillerId;
  final String? initialCashierId;

  const BillSaveSummaryScreen({
    super.key,
    required this.lines,
    required this.employees,
    this.initialPhone = '',
    this.initialBuyer = '',
    this.initialBillerId,
    this.initialCashierId,
  });

  @override
  State<BillSaveSummaryScreen> createState() => _BillSaveSummaryScreenState();
}

class _BillSaveSummaryScreenState extends State<BillSaveSummaryScreen> {
  static const Color _yellowBtn = Color(0xFFFFEA00);

  late final TextEditingController _phoneCtrl;
  late final TextEditingController _buyerCtrl;
  final _addr1Ctrl = TextEditingController();
  final _addr2Ctrl = TextEditingController();
  final _addr3Ctrl = TextEditingController();
  final _stateCtrl = TextEditingController(text: '0');

  final _lessPctCtrl = TextEditingController(text: '0');
  final _lessAmtCtrl = TextEditingController(text: '0');

  final _cashCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  final _bankCtrl = TextEditingController();
  final _promiseCtrl = TextEditingController(text: 'nil');

  String? _billerId;
  String? _cashierId;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
    _buyerCtrl = TextEditingController(text: widget.initialBuyer);
    _billerId = widget.initialBillerId;
    _cashierId = widget.initialCashierId;
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _buyerCtrl.dispose();
    _addr1Ctrl.dispose();
    _addr2Ctrl.dispose();
    _addr3Ctrl.dispose();
    _stateCtrl.dispose();
    _lessPctCtrl.dispose();
    _lessAmtCtrl.dispose();
    _cashCtrl.dispose();
    _upiCtrl.dispose();
    _bankCtrl.dispose();
    _promiseCtrl.dispose();
    super.dispose();
  }

  double _d(TextEditingController c) =>
      double.tryParse(c.text.replaceAll('-', '').trim()) ?? 0.0;

  String _fmt(double v) {
    if ((v - v.roundToDouble()).abs() < 0.005) return v.round().toString();
    return double.parse(v.toStringAsFixed(2)).toString();
  }

  double get _rawTaxableTotal =>
      widget.lines.fold<double>(0, (s, l) => s + l.taxableValue);

  void _onLessPctChanged(String val) {
    if (_syncing) return;
    _syncing = true;
    final pct = (double.tryParse(val.replaceAll('-', '').trim()) ?? 0.0).clamp(
      0.0,
      100.0,
    );
    final amt = _rawTaxableTotal * pct / 100;
    _lessAmtCtrl.text = amt == 0 ? '0' : _fmt(amt);
    _syncing = false;
    setState(() {});
  }

  void _onLessAmtChanged(String val) {
    if (_syncing) return;
    _syncing = true;
    final amt = (double.tryParse(val.replaceAll('-', '').trim()) ?? 0.0).clamp(
      0.0,
      _rawTaxableTotal,
    );
    final pct = _rawTaxableTotal > 0 ? (amt * 100 / _rawTaxableTotal) : 0.0;
    _lessPctCtrl.text = pct == 0 ? '0' : _fmt(pct);
    _syncing = false;
    setState(() {});
  }

  void _resetAll() {
    setState(() {
      _lessPctCtrl.text = '0';
      _lessAmtCtrl.text = '0';
      _cashCtrl.clear();
      _upiCtrl.clear();
      _bankCtrl.clear();
      _promiseCtrl.text = 'nil';
    });
  }

  void _submitUpdate({bool isComplete = false}) {
    final addr = [
      _addr1Ctrl.text.trim(),
      _addr2Ctrl.text.trim(),
      _addr3Ctrl.text.trim(),
    ].where((s) => s.isNotEmpty).join(', ');

    Navigator.of(context).pop(
      BillSaveSummaryResult(
        phone: _phoneCtrl.text.trim(),
        buyer: _buyerCtrl.text.trim(),
        address: addr,
        state: _stateCtrl.text.trim(),
        billLessPercent: _d(_lessPctCtrl),
        billLessAmount: _d(_lessAmtCtrl),
        cashAmount: _d(_cashCtrl),
        upiAmount: _d(_upiCtrl),
        bankAmount: _d(_bankCtrl),
        promiseDate: _promiseCtrl.text.trim(),
        billerId: _billerId,
        cashierId: _cashierId,
        isComplete: isComplete,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawTaxable = _rawTaxableTotal;
    final lessAmt = _d(_lessAmtCtrl).clamp(0.0, rawTaxable);
    final taxableAfterLess =
        (rawTaxable - lessAmt).clamp(0.0, double.infinity).toDouble();
    final scale = rawTaxable > 0 ? (taxableAfterLess / rawTaxable) : 1.0;

    // Group taxable amounts by GST %
    final Map<double, double> slabTaxable = {};
    for (final l in widget.lines) {
      final gst = l.variant.gstPercent;
      slabTaxable[gst] = (slabTaxable[gst] ?? 0) + (l.taxableValue * scale);
    }
    final sortedSlabs = slabTaxable.keys.toList()..sort();

    double totalGstAll = 0;
    for (final g in sortedSlabs) {
      totalGstAll += (slabTaxable[g] ?? 0) * g / 100;
    }
    final grandTotal = taxableAfterLess + totalGstAll;

    final cash = _d(_cashCtrl);
    final upi = _d(_upiCtrl);
    final bank = _d(_bankCtrl);
    final balance = grandTotal - (cash + upi + bank);

    return Scaffold(
      backgroundColor: AdminColors.surface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          children: [
            // Top compact back row
            Row(
              children: [
                InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.arrow_back_rounded, size: 20),
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Bill Summary & Payment',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.charcoal,
                  ),
                ),
              ],
            ),
            const Divider(height: 10),

            // Customer / Buyer / Address / State grid
            _sheetInputRow('phone', _phoneCtrl),
            _sheetInputRow('BUYER', _buyerCtrl),
            _sheetInputRow('ADDRESS', _addr1Ctrl),
            _sheetInputRow('ADDRESS', _addr2Ctrl),
            _sheetInputRow('ADDRESS', _addr3Ctrl),
            _sheetInputRow(
              'STATE',
              _stateCtrl,
              keyboardType: TextInputType.number,
            ),

            const Divider(height: 12),

            // TAXABLE amt after bill level less = <val>
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'TAXABLE amt after bill level less  =',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 82,
                  child: Text(
                    _fmt(taxableAfterLess),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Text('-', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 2),
                _miniBox(
                  _lessPctCtrl,
                  width: 56,
                  suffix: '%',
                  onChanged: _onLessPctChanged,
                ),
                const SizedBox(width: 10),
                const Text('-', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 2),
                _miniBox(
                  _lessAmtCtrl,
                  width: 72,
                  onChanged: _onLessAmtChanged,
                ),
              ],
            ),
            const Divider(height: 14, color: AdminColors.charcoal),

            // Dynamic GST Slabs (UT GST, IGST, GST)
            for (final g in sortedSlabs) ...[
              Builder(
                builder: (_) {
                  final taxBase = slabTaxable[g] ?? 0;
                  final halfBase = taxBase / 2;
                  final halfPct = g / 2;
                  final halfTax = taxBase * halfPct / 100;
                  final fullTax = taxBase * g / 100;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      children: [
                        _gstRow(halfBase, 'UT GST', halfPct, halfTax),
                        _gstRow(halfBase, 'IGST', halfPct, halfTax),
                        _gstRow(taxBase, 'GST', g, fullTax, bold: true),
                      ],
                    ),
                  );
                },
              ),
            ],

            // Bottom totals: <sum taxable>   <grand total>
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AdminColors.charcoal, width: 1.2),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      _fmt(taxableAfterLess),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Expanded(flex: 4, child: SizedBox()),
                  Expanded(
                    flex: 3,
                    child: Text(
                      _fmt(grandTotal),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // Yellow reset & update buttons
            Row(
              children: [
                const SizedBox(width: 48),
                InkWell(
                  onTap: _resetAll,
                  child: Container(
                    width: 84,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    color: _yellowBtn,
                    alignment: Alignment.center,
                    child: const Text(
                      'reset',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: _submitUpdate,
                  child: Container(
                    width: 96,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    color: _yellowBtn,
                    alignment: Alignment.center,
                    child: const Text(
                      'update',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
              ],
            ),

            const SizedBox(height: 12),

            // Payments & Staff: CASH, UPI, BANK, BALANCE, PROMISE DATE, biller, Cashier
            _paymentInputRow('CASH =', _cashCtrl),
            _paymentInputRow('UPI =', _upiCtrl),
            _paymentInputRow('BANK =', _bankCtrl),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Expanded(
                    flex: 6,
                    child: Text(
                      'BALANCE =',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: AdminColors.charcoal),
                        ),
                      ),
                      child: Text(
                        _fmt(balance),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: balance.abs() < 0.01
                              ? AdminColors.success
                              : AdminColors.danger,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _paymentInputRow(
              'PROMISE DATE =',
              _promiseCtrl,
              keyboardType: TextInputType.text,
            ),
            _staffDropdownRow(
              'biller =',
              _billerId,
              (v) => setState(() => _billerId = v),
            ),
            _staffDropdownRow(
              'Cashier =',
              _cashierId,
              (v) => setState(() => _cashierId = v),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF3E6E58),
                ),
                onPressed: () => _submitUpdate(isComplete: true),
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: const Text(
                  'Complete',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sheetInputRow(
    String label,
    TextEditingController ctrl, {
    bool trailingPlus = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Container(
      height: 36,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AdminColors.border, width: 0.7)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: ctrl,
              keyboardType: keyboardType,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              ),
            ),
          ),
          if (trailingPlus)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '+',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AdminColors.charcoal,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _miniBox(
    TextEditingController ctrl, {
    required double width,
    String? suffix,
    required ValueChanged<String> onChanged,
  }) {
    return SizedBox(
      width: width,
      height: 30,
      child: TextField(
        controller: ctrl,
        textAlign: TextAlign.right,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
        ],
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          isDense: true,
          suffixText: suffix,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 5,
          ),
          border: const OutlineInputBorder(),
        ),
        onChanged: onChanged,
      ),
    );
  }

  Widget _gstRow(
    double baseAmt,
    String label,
    double pct,
    double taxAmt, {
    bool bold = false,
  }) {
    final style = TextStyle(
      fontSize: 12.5,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
      color: AdminColors.charcoal,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(_fmt(baseAmt), textAlign: TextAlign.right, style: style),
          ),
          const SizedBox(width: 8),
          Expanded(flex: 3, child: Text(label, style: style)),
          Expanded(
            flex: 3,
            child: Text(
              '${pct.toStringAsFixed(2)}% =',
              textAlign: TextAlign.right,
              style: style,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(_fmt(taxAmt), textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }

  Widget _paymentInputRow(
    String label,
    TextEditingController ctrl, {
    TextInputType keyboardType = const TextInputType.numberWithOptions(
      decimal: true,
    ),
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Text(
              label,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: SizedBox(
              height: 32,
              child: TextField(
                controller: ctrl,
                textAlign: TextAlign.right,
                keyboardType: keyboardType,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _staffDropdownRow(
    String label,
    String? value,
    ValueChanged<String?> onChanged,
  ) {
    final validVal = widget.employees.any((e) => e.id == value) ? value : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Text(
              label,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: SizedBox(
              height: 34,
              child: DropdownButtonFormField<String?>(
                initialValue: validVal,
                isExpanded: true,
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('-')),
                  ...widget.employees.map(
                    (e) => DropdownMenuItem<String?>(
                      value: e.id,
                      child: Text(
                        e.fullName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
