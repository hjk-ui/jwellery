import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/app_sync_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../users/employee_model.dart';
import 'billing_admin_screen.dart';

class BillSaveSummaryResult {
  final String phone;
  final String buyer;
  final String address;
  final String state;
  final String gstin;
  final double billLessPercent;
  final double billLessAmount;
  final double cashAmount;
  final double upiAmount;
  final double bankAmount;
  final String promiseDate;
  final String? billerId;
  final String? cashierId;
  final String notes;
  final bool isComplete;

  const BillSaveSummaryResult({
    required this.phone,
    required this.buyer,
    required this.address,
    required this.state,
    this.gstin = '',
    required this.billLessPercent,
    required this.billLessAmount,
    required this.cashAmount,
    required this.upiAmount,
    required this.bankAmount,
    required this.promiseDate,
    this.billerId,
    this.cashierId,
    this.notes = '',
    this.isComplete = false,
  });
}

class _BillSummaryDraftStore {
  _BillSummaryDraftStore._();
  static const String _prefix = 'bill_summary_draft_v1_';
  static final Map<String, Map<String, dynamic>> _cache = {};

  static String _key(String draftKey) => '$_prefix$draftKey';

  static Map<String, dynamic>? getCached(String draftKey) => _cache[draftKey];

  static Future<Map<String, dynamic>?> load(String draftKey) async {
    final cached = _cache[draftKey];
    if (cached != null) return cached;
    try {
      final raw = await AppSyncStore.getString(_key(draftKey));
      if (raw != null && raw.isNotEmpty) {
        final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        if (decoded.isEmpty) return null;
        _cache[draftKey] = decoded;
        return decoded;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> save(String draftKey, Map<String, dynamic> data) async {
    _cache[draftKey] = data;
    try {
      await AppSyncStore.setString(_key(draftKey), jsonEncode(data));
    } catch (_) {}
  }

  static Future<void> clear(String draftKey) async {
    _cache.remove(draftKey);
    try {
      await AppSyncStore.setString(_key(draftKey), '{}');
    } catch (_) {}
  }
}

class BillSaveSummaryScreen extends StatefulWidget {
  final List<DraftBillLine> lines;
  final List<EmployeeModel> employees;
  final String initialPhone;
  final String initialBuyer;
  final String initialNotes;
  final String? initialBillerId;
  final String? initialCashierId;
  final String draftKey;
  final ValueChanged<double>? onBillLessAmountChanged;
  final bool viewOnly;
  final VoidCallback? onViewNext;
  final VoidCallback? onRequestEdit;
  final Future<void> Function(BillSaveSummaryResult result)? onCompleteSave;

  const BillSaveSummaryScreen({
    super.key,
    required this.lines,
    required this.employees,
    this.initialPhone = '',
    this.initialBuyer = '',
    this.initialNotes = '',
    this.initialBillerId,
    this.initialCashierId,
    this.draftKey = 'quick_bill',
    this.onBillLessAmountChanged,
    this.viewOnly = false,
    this.onViewNext,
    this.onRequestEdit,
    this.onCompleteSave,
  });

  @override
  State<BillSaveSummaryScreen> createState() => _BillSaveSummaryScreenState();
}

class _BillSaveSummaryScreenState extends State<BillSaveSummaryScreen> {
  static const Color _yellowBtn = Color(0xFFFFEA00);

  late final TextEditingController _phoneCtrl;
  late final TextEditingController _buyerCtrl;
  final _addr1Ctrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();

  final _lessPctCtrl = TextEditingController(text: '0');
  final _lessAmtCtrl = TextEditingController(text: '0');
  final _grandTotalCtrl = TextEditingController();
  final _grandTotalFocus = FocusNode();

  final _cashCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  final _bankCtrl = TextEditingController();
  final _promiseCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _billerId;
  String? _paymentError;
  String? _promiseError;
  String? _saveError;
  bool _saving = false;
  bool _syncing = false;
  List<Map<String, dynamic>> _customers = const [];
  bool _showPhoneSuggestions = false;
  final _phoneLayerLink = LayerLink();
  final _phoneRowKey = GlobalKey();
  OverlayEntry? _phoneOverlayEntry;
  bool _showBuyerSuggestions = false;
  final _buyerLayerLink = LayerLink();
  final _buyerRowKey = GlobalKey();
  OverlayEntry? _buyerOverlayEntry;

  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
    _buyerCtrl = TextEditingController(text: widget.initialBuyer);
    _notesCtrl.text = widget.initialNotes;
    _billerId = widget.initialBillerId;
    final cached = _BillSummaryDraftStore.getCached(widget.draftKey);
    if (cached != null) {
      _applyDraft(cached);
    }
    final initialBillOffAmt = widget.lines.fold<double>(
      0,
      (s, l) => s + l.billLevelOffAmt,
    );
    final rawBase = _rawTaxableTotal;
    final initialPct = rawBase > 0 ? (initialBillOffAmt * 100 / rawBase) : 0.0;
    _lessAmtCtrl.text = initialBillOffAmt.abs() < 0.005
        ? '0'
        : _fmt(initialBillOffAmt);
    _lessPctCtrl.text = initialBillOffAmt.abs() < 0.005
        ? '0'
        : _fmt(initialPct);
    for (final ctrl in [
      _phoneCtrl,
      _buyerCtrl,
      _addr1Ctrl,
      _stateCtrl,
      _gstinCtrl,
      _cashCtrl,
      _upiCtrl,
      _bankCtrl,
      _promiseCtrl,
      _notesCtrl,
    ]) {
      ctrl.addListener(_persistLocalDraft);
    }
    if (cached == null) {
      _loadLocalDraft();
    }
    _loadCustomers();
  }

  void _applyDraft(Map<String, dynamic> d) {
    final phone = (d['phone'] as String? ?? '').trim();
    final buyer = (d['buyer'] as String? ?? '').trim();
    final addr = (d['address'] as String? ?? '').trim();
    final state = (d['state'] as String? ?? '').trim();
    final gstin = (d['gstin'] as String? ?? '').trim();
    final cash = (d['cash'] as String? ?? '').trim();
    final upi = (d['upi'] as String? ?? '').trim();
    final bank = (d['bank'] as String? ?? '').trim();
    final promise = (d['promise'] as String? ?? '').trim();
    final notes = (d['notes'] as String? ?? '').trim();
    final billerId = (d['biller_id'] as String?)?.trim();
    if (phone.isNotEmpty) _phoneCtrl.text = phone;
    if (buyer.isNotEmpty) _buyerCtrl.text = buyer;
    if (addr.isNotEmpty) _addr1Ctrl.text = addr;
    if (state.isNotEmpty) _stateCtrl.text = state;
    if (gstin.isNotEmpty) _gstinCtrl.text = gstin;
    if (cash.isNotEmpty) _cashCtrl.text = cash;
    if (upi.isNotEmpty) _upiCtrl.text = upi;
    if (bank.isNotEmpty) _bankCtrl.text = bank;
    if (promise.isNotEmpty) _promiseCtrl.text = promise;
    if (notes.isNotEmpty) _notesCtrl.text = notes;
    if (billerId != null && billerId.isNotEmpty) _billerId = billerId;
  }

  Future<void> _loadLocalDraft() async {
    final d = await _BillSummaryDraftStore.load(widget.draftKey);
    if (d == null || !mounted || _completed) return;
    setState(() => _applyDraft(d));
  }

  void _persistLocalDraft() {
    if (_completed) return;
    _BillSummaryDraftStore.save(widget.draftKey, {
      'phone': _phoneCtrl.text,
      'buyer': _buyerCtrl.text,
      'address': _addr1Ctrl.text,
      'state': _stateCtrl.text,
      'gstin': _gstinCtrl.text,
      'cash': _cashCtrl.text,
      'upi': _upiCtrl.text,
      'bank': _bankCtrl.text,
      'promise': _promiseCtrl.text,
      'notes': _notesCtrl.text,
      'biller_id': _billerId,
    });
  }

  Future<void> _loadCustomers() async {
    try {
      final rows = await SupabaseService.client
          .from('customers')
          .select('id, name, phone, address, notes')
          .order('name');
      if (!mounted) return;
      setState(() {
        _customers = List<Map<String, dynamic>>.from(rows as List);
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    if (!_completed) _persistLocalDraft();
    _removePhoneOverlay();
    _removeBuyerOverlay();
    _phoneCtrl.dispose();
    _buyerCtrl.dispose();
    _addr1Ctrl.dispose();
    _stateCtrl.dispose();
    _gstinCtrl.dispose();
    _lessPctCtrl.dispose();
    _lessAmtCtrl.dispose();
    _grandTotalCtrl.dispose();
    _grandTotalFocus.dispose();
    _cashCtrl.dispose();
    _upiCtrl.dispose();
    _bankCtrl.dispose();
    _promiseCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double _d(TextEditingController c) =>
      double.tryParse(c.text.replaceAll('-', '').trim()) ?? 0.0;

  String _fmt(double v) => v.toStringAsFixed(2);

  double get _rawTaxableTotal => widget.lines.fold<double>(
    0,
    (s, l) =>
        s +
        (l.subBeforeRoundOff - l.roundOffRupees)
            .clamp(0.0, double.infinity)
            .toDouble(),
  );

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
    widget.onBillLessAmountChanged?.call(amt);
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
    widget.onBillLessAmountChanged?.call(amt);
    setState(() {});
  }

  void _onGrandTotalEdited(
    String val,
    double rawTaxable,
    double rawGrandTotal,
  ) {
    if (_syncing) return;
    final parsed = double.tryParse(val.trim());
    if (parsed == null || parsed < 0 || rawGrandTotal <= 0) return;
    _syncing = true;
    final newTaxable = (parsed * rawTaxable / rawGrandTotal).clamp(
      0.0,
      rawTaxable,
    );
    final newLessAmt = (rawTaxable - newTaxable).clamp(0.0, rawTaxable);
    final newLessPct = rawTaxable > 0 ? (newLessAmt * 100 / rawTaxable) : 0.0;
    _lessAmtCtrl.text = newLessAmt == 0 ? '0' : _fmt(newLessAmt);
    _lessPctCtrl.text = newLessPct == 0 ? '0' : _fmt(newLessPct);
    _syncing = false;
    widget.onBillLessAmountChanged?.call(newLessAmt);
    setState(() {});
  }

  void _confirmResetAll() {
    final lessAmt = _d(_lessAmtCtrl);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Row(
          children: [
            Expanded(
              child: Text(
                lessAmt > 0
                    ? 'Reset -₹${_fmt(lessAmt)} discount?'
                    : 'Reset bill amounts?',
              ),
            ),
            TextButton(
              onPressed: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
              },
              child: const Text('No', style: TextStyle(color: Colors.white70)),
            ),
            TextButton(
              onPressed: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                _resetAll();
              },
              child: const Text(
                'Yes',
                style: TextStyle(
                  color: _yellowBtn,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _resetAll() {
    _grandTotalFocus.unfocus();
    widget.onBillLessAmountChanged?.call(0.0);
    setState(() {
      _lessPctCtrl.text = '0';
      _lessAmtCtrl.text = '0';
      _cashCtrl.clear();
      _upiCtrl.clear();
      _bankCtrl.clear();
      _promiseCtrl.clear();
      _notesCtrl.clear();
    });
  }

  static bool _isValidGstin(String raw) {
    final g = raw.trim().toUpperCase();
    if (g.isEmpty) return true;
    return RegExp(
      r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$',
    ).hasMatch(g);
  }

  static bool _isValidPromiseDate(String raw) {
    final parts = raw.trim().split('/');
    if (parts.length != 3 || parts[2].length != 2) return false;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final yy = int.tryParse(parts[2]);
    if (d == null || m == null || yy == null || m < 1 || m > 12 || d < 1) {
      return false;
    }
    final y = 2000 + yy;
    final parsed = DateTime(y, m, d);
    return parsed.year == y && parsed.month == m && parsed.day == d;
  }

  Future<void> _submitUpdate({bool isComplete = false, double grandTotal = 0}) async {
    if (_saving) return;
    final gstin = _gstinCtrl.text.trim().toUpperCase();
    if (!_isValidGstin(gstin)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a valid 15-character GSTIN (e.g. 04ABCDE1234F1Z5) or leave empty.',
          ),
        ),
      );
      return;
    }

    if (isComplete) {
      final totalPaid = _d(_cashCtrl) + _d(_upiCtrl) + _d(_bankCtrl);
      final balance = grandTotal - totalPaid;
      final promText = _promiseCtrl.text.trim();
      final hasValidPromiseDate =
          promText.isNotEmpty && _isValidPromiseDate(promText);
      final payErr =
          grandTotal > 0.01 && totalPaid <= 0.005 && !hasValidPromiseDate
          ? 'Enter Cash, UPI or Bank amount'
          : null;
      final promErr = balance > 0.01
          ? (promText.isEmpty
                ? 'Enter promise date for balance'
                : (!hasValidPromiseDate ? 'Enter valid DD/MM/YY date' : null))
          : null;
      if (payErr != null || promErr != null) {
        setState(() {
          _paymentError = payErr;
          _promiseError = promErr;
        });
        return;
      }
    }

    final addr = _addr1Ctrl.text.trim();
    final result = BillSaveSummaryResult(
      phone: _phoneCtrl.text.trim(),
      buyer: _buyerCtrl.text.trim(),
      address: addr,
      state: _stateCtrl.text.trim(),
      gstin: gstin,
      billLessPercent: _d(_lessPctCtrl),
      billLessAmount: _d(_lessAmtCtrl),
      cashAmount: _d(_cashCtrl),
      upiAmount: _d(_upiCtrl),
      bankAmount: _d(_bankCtrl),
      promiseDate:
          ((grandTotal - (_d(_cashCtrl) + _d(_upiCtrl) + _d(_bankCtrl))) <=
              0.01)
          ? ''
          : _promiseCtrl.text.trim(),
      billerId: _billerId,
      cashierId: widget.initialCashierId,
      notes: _notesCtrl.text.trim(),
      isComplete: isComplete,
    );

    if (isComplete && widget.onCompleteSave != null) {
      setState(() {
        _saving = true;
        _saveError = null;
      });
      try {
        await widget.onCompleteSave!(result);
        _completed = true;
        await _BillSummaryDraftStore.clear(widget.draftKey);
        if (mounted) Navigator.of(context).pop(result);
      } catch (e) {
        final msg = SupabaseService.readableError(e);
        if (!mounted) return;
        setState(() {
          _saving = false;
          _saveError = msg;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bill save failed: $msg')),
        );
      }
      return;
    }

    if (isComplete) {
      _completed = true;
      _BillSummaryDraftStore.clear(widget.draftKey);
    }

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final rawTaxable = _rawTaxableTotal;
    final lessAmt = _d(_lessAmtCtrl).clamp(0.0, rawTaxable);
    final taxableAfterLess = (rawTaxable - lessAmt)
        .clamp(0.0, double.infinity)
        .toDouble();
    final scale = rawTaxable > 0 ? (taxableAfterLess / rawTaxable) : 1.0;

    // Group taxable amounts by GST %
    final Map<double, double> slabTaxable = {};
    for (final l in widget.lines) {
      final gst = l.variant.gstPercent;
      final lineBase = (l.subBeforeRoundOff - l.roundOffRupees)
          .clamp(0.0, double.infinity)
          .toDouble();
      slabTaxable[gst] = (slabTaxable[gst] ?? 0) + (lineBase * scale);
    }
    final sortedSlabs = slabTaxable.keys.toList()..sort();

    double totalGstAll = 0;
    double rawGstAll = 0;
    for (final g in sortedSlabs) {
      totalGstAll += (slabTaxable[g] ?? 0) * g / 100;
      final slabBase = scale > 0
          ? ((slabTaxable[g] ?? 0) / scale)
          : widget.lines
                .where((l) => l.variant.gstPercent == g)
                .fold<double>(
                  0,
                  (s, l) =>
                      s +
                      (l.subBeforeRoundOff - l.roundOffRupees)
                          .clamp(0.0, double.infinity)
                          .toDouble(),
                );
      rawGstAll += slabBase * g / 100;
    }
    final grandTotal = taxableAfterLess + totalGstAll;
    final rawGrandTotal = rawTaxable + rawGstAll;
    if (!_grandTotalFocus.hasFocus) {
      final gtStr = _fmt(grandTotal);
      if (_grandTotalCtrl.text != gtStr) {
        _grandTotalCtrl.text = gtStr;
      }
    }

    final cash = _d(_cashCtrl);
    final upi = _d(_upiCtrl);
    final bank = _d(_bankCtrl);
    final balance = grandTotal - (cash + upi + bank);

    return Scaffold(
      backgroundColor: AdminColors.surface,
      appBar: AppBar(
        title: Text(
          widget.viewOnly
              ? 'Bill Summary & Payment (View Only)'
              : 'Bill Summary & Payment',
        ),
        actions: [
          if (widget.viewOnly) ...[
            IconButton(
              tooltip: 'Previous',
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
            IconButton(
              tooltip: 'Next',
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: widget.onViewNext,
            ),
          ],
          if (widget.viewOnly && widget.onRequestEdit != null)
            IconButton(
              tooltip: 'Edit Bill',
              icon: const Icon(Icons.edit_rounded, color: AdminColors.goldDark),
              onPressed: widget.onRequestEdit,
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          children: [
            // Customer / Buyer / Address / State grid
            TapRegion(
              groupId: 'phone_suggestions',
              onTapOutside: (_) {
                if (_showPhoneSuggestions) {
                  _showPhoneSuggestions = false;
                  _removePhoneOverlay();
                }
              },
              child: CompositedTransformTarget(
                link: _phoneLayerLink,
                child: KeyedSubtree(
                  key: _phoneRowKey,
                  child: _sheetInputRow(
                    'phone',
                    _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    onPlusTap: () {
                      _removePhoneOverlay();
                      _openCustomerPickerSheet();
                    },
                    onChanged: (val) {
                      _showPhoneSuggestions = val.trim().isNotEmpty;
                      _updatePhoneOverlay();
                    },
                  ),
                ),
              ),
            ),
            TapRegion(
              groupId: 'buyer_suggestions',
              onTapOutside: (_) {
                if (_showBuyerSuggestions) {
                  _showBuyerSuggestions = false;
                  _removeBuyerOverlay();
                }
              },
              child: CompositedTransformTarget(
                link: _buyerLayerLink,
                child: KeyedSubtree(
                  key: _buyerRowKey,
                  child: _sheetInputRow(
                    'CUSTOMER NAME',
                    _buyerCtrl,
                    onChanged: (val) {
                      _showBuyerSuggestions = val.trim().isNotEmpty;
                      _updateBuyerOverlay();
                    },
                  ),
                ),
              ),
            ),
            _sheetInputRow('ADDRESS', _addr1Ctrl),
            _sheetInputRow(
              'STATE',
              _stateCtrl,
              readOnly: true,
              hintText: 'Select State',
              onRowTap: _openIndianStatePickerSheet,
            ),
            _sheetInputRow(
              'GST NO.',
              _gstinCtrl,
              hintText: 'Optional (15-char GSTIN)',
              textCapitalization: TextCapitalization.characters,
            ),

            const Divider(height: 10),

            // TAXABLE amt after bill level less = <val>
            Row(
              children: [
                const Expanded(
                  flex: 8,
                  child: Padding(
                    padding: EdgeInsets.only(right: 6),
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
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        _fmt(taxableAfterLess),
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _confirmResetAll,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AdminColors.charcoal,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Reset -₹${_fmt(lessAmt)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 2),
                // const Spacer(),
                //const Text('-', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 2),
                _miniBox(
                  _lessPctCtrl,
                  width: 56,
                  suffix: '%',
                  onChanged: _onLessPctChanged,
                ),
                const SizedBox(width: 10),
                const Text('=', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 2),
                _miniBox(_lessAmtCtrl, width: 72, onChanged: _onLessAmtChanged),
              ],
            ),
            const Divider(height: 14, color: AdminColors.charcoal),

            // Dynamic GST Slabs (Chandigarh -> UTGST + CGST; Outside -> IGST)
            Container(
              decoration: BoxDecoration(
                color: AdminColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AdminColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: AdminColors.surfaceAlt,
                      border: Border(
                        bottom: BorderSide(color: AdminColors.border),
                      ),
                    ),
                    child: _gstGridRow(
                      c1: 'Taxable Amt',
                      c2: 'Tax',
                      c3: 'Tax Rate',
                      c4: 'Tax Amt',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.muted,
                      ),
                    ),
                  ),
                  for (var i = 0; i < sortedSlabs.length; i++)
                    Builder(
                      builder: (_) {
                        final g = sortedSlabs[i];
                        final st = _stateCtrl.text.trim().toLowerCase();
                        final isChandigarh =
                            st.isEmpty ||
                            st == '0' ||
                            st.contains('chandigarh');
                        final taxBase = slabTaxable[g] ?? 0;
                        final halfBase = taxBase / 2;
                        final halfPct = g / 2;
                        final halfTax = taxBase * halfPct / 100;
                        final fullTax = taxBase * g / 100;
                        return Container(
                          decoration: i > 0
                              ? const BoxDecoration(
                                  border: Border(
                                    top: BorderSide(
                                      color: AdminColors.border,
                                      width: 0.9,
                                    ),
                                  ),
                                )
                              : null,
                          child: Column(
                            children: [
                              if (isChandigarh) ...[
                                _gstRow(halfBase, 'UT GST', halfPct, halfTax),
                                _gstRow(halfBase, 'CGST', halfPct, halfTax),
                                _gstRow(taxBase, 'GST', g, fullTax, bold: true),
                              ] else ...[
                                _gstRow(
                                  taxBase,
                                  'IGST',
                                  g,
                                  fullTax,
                                  bold: true,
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  // Bottom totals row aligned with Taxable Amt / Tax / Tax Rate / Tax Amt
                  Container(
                    decoration: const BoxDecoration(
                      color: AdminColors.surfaceAlt,
                      border: Border(
                        top: BorderSide(
                          color: AdminColors.charcoal,
                          width: 1.2,
                        ),
                      ),
                    ),
                    child: _gstGridRow(
                      c1: _fmt(taxableAfterLess),
                      c2: 'TOTAL',
                      c3: taxableAfterLess > 0
                          ? '${(totalGstAll * 100 / taxableAfterLess).toStringAsFixed(2)}% ='
                          : '0.00% =',
                      c4: _fmt(totalGstAll),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                      bottomBorder: false,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Total Amount = [ editable grandTotal ] below the tax table
            Row(
              children: [
                const Expanded(
                  flex: 9,
                  child: Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Text(
                      'Total Amount =',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _grandTotalCtrl,
                    focusNode: _grandTotalFocus,
                    textAlign: TextAlign.right,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*\.?\d{0,2}'),
                      ),
                    ],
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: _yellowBtn.withValues(alpha: 0.45),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: const BorderSide(color: AdminColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: const BorderSide(color: AdminColors.border),
                      ),
                    ),
                    onChanged: (v) =>
                        _onGrandTotalEdited(v, rawTaxable, rawGrandTotal),
                    onTapOutside: (_) {
                      if (_grandTotalFocus.hasFocus) {
                        _grandTotalFocus.unfocus();
                        setState(() {});
                      }
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Payments & Staff: CASH, UPI, BANK, BALANCE, PROMISE DATE, biller, Cashier
            _paymentInputRow(
              'CASH =',
              _cashCtrl,
              errorText: _paymentError,
              onTap: () => _autoFillRemainingPayment(_cashCtrl, grandTotal),
            ),
            _paymentInputRow(
              'UPI =',
              _upiCtrl,
              errorText: _paymentError,
              onTap: () => _autoFillRemainingPayment(_upiCtrl, grandTotal),
            ),
            _paymentInputRow(
              'BANK =',
              _bankCtrl,
              errorText: _paymentError,
              onTap: () => _autoFillRemainingPayment(_bankCtrl, grandTotal),
            ),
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
            if (balance > 0.01)
              _paymentInputRow(
                'PROMISE DATE =',
                _promiseCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [_DateSlashInputFormatter()],
                hintText: 'DD/MM/YY',
                errorText: _promiseError,
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    const Expanded(
                      flex: 6,
                      child: Text(
                        'PROMISE DATE =',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.charcoal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 4,
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        alignment: Alignment.centerRight,
                        decoration: BoxDecoration(
                          color: AdminColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AdminColors.border),
                        ),
                        child: const Text(
                          'NA',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AdminColors.muted,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _staffDropdownRow('biller =', _billerId, (v) {
              setState(() => _billerId = v);
              _persistLocalDraft();
            }),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AdminColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AdminColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Notes',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _notesCtrl,
                    readOnly: widget.viewOnly,
                    minLines: 2,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Add bill notes (optional)',
                      isDense: true,
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(
            color: AdminColors.surface,
            border: Border(top: BorderSide(color: AdminColors.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_saveError != null && _saveError!.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AdminColors.danger.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AdminColors.danger.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: AdminColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Save failed (nothing lost): $_saveError',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(
                width: double.infinity,
                height: 46,
                child: widget.viewOnly
                    ? FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF3E6E58),
                        ),
                        onPressed: widget.onViewNext,
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: const Text(
                          'Next',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: OutlinedButton.icon(
                                onPressed: _saving
                                    ? null
                                    : () => Navigator.of(context).pop(),
                                icon: const Icon(Icons.arrow_back_rounded),
                                label: const Text(
                                  'Back',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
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
                                  backgroundColor: _saveError != null
                                      ? AdminColors.danger
                                      : const Color(0xFF3E6E58),
                                ),
                                onPressed: _saving
                                    ? null
                                    : () => _submitUpdate(
                                        isComplete: true,
                                        grandTotal: grandTotal,
                                      ),
                                icon: _saving
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.arrow_forward_rounded),
                                label: Text(
                                  _saving
                                      ? 'Saving...'
                                      : (_saveError != null
                                            ? 'Retry Save'
                                            : 'Save'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCustomerPickerSheet() async {
    final nameC = TextEditingController();
    final phoneC = TextEditingController(text: _phoneCtrl.text.trim());
    final addrC = TextEditingController();
    final gstinC = TextEditingController(text: _gstinCtrl.text.trim());
    final stateC = TextEditingController(
      text: _stateCtrl.text.trim() == '0' ? '' : _stateCtrl.text.trim(),
    );
    bool showStateList = false;

    final added = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final sq = stateC.text.trim().toLowerCase();
          final stateMatches = _indianStatesAndUTs
              .where((st) => sq.isEmpty || st.toLowerCase().contains(sq))
              .toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              MediaQuery.viewInsetsOf(sheetCtx).bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Add Customer',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameC,
                    decoration: const InputDecoration(
                      labelText: 'Customer Name',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneC,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addrC,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Address'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: gstinC,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 15,
                    decoration: const InputDecoration(
                      labelText: 'GST Number (Optional)',
                      hintText: 'e.g. 04ABCDE1234F1Z5',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: stateC,
                    onTap: () => setSheet(() => showStateList = true),
                    onChanged: (_) => setSheet(() => showStateList = true),
                    decoration: InputDecoration(
                      labelText: 'State',
                      hintText: 'Select State',
                      suffixIcon: IconButton(
                        icon: Icon(
                          showStateList
                              ? Icons.arrow_drop_up_rounded
                              : Icons.arrow_drop_down_rounded,
                        ),
                        onPressed: () =>
                            setSheet(() => showStateList = !showStateList),
                      ),
                    ),
                  ),
                  if (showStateList && stateMatches.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 140),
                      width: double.maxFinite,
                      decoration: BoxDecoration(
                        color: AdminColors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AdminColors.border),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final st in stateMatches)
                              InkWell(
                                onTap: () => setSheet(() {
                                  stateC.text = st;
                                  showStateList = false;
                                }),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    st,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () async {
                          final n = nameC.text.trim();
                          final p = phoneC.text.trim();
                          final a = addrC.text.trim();
                          final g = gstinC.text.trim().toUpperCase();
                          final s = stateC.text.trim();
                          if (!_isValidGstin(g)) {
                            ScaffoldMessenger.of(sheetCtx).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Enter a valid 15-character GSTIN (e.g. 04ABCDE1234F1Z5) or leave empty.',
                                ),
                              ),
                            );
                            return;
                          }
                          final noteParts = [
                            if (s.isNotEmpty && s != '0') 'State: $s',
                            if (g.isNotEmpty) 'GSTIN: $g',
                          ];
                          try {
                            final inserted = await SupabaseService.client
                                .from('customers')
                                .insert({
                                  'name': n,
                                  'phone': p,
                                  'address': a,
                                  if (noteParts.isNotEmpty)
                                    'notes': noteParts.join(' | '),
                                })
                                .select('id, name, phone, address, notes')
                                .single();
                            if (mounted) {
                              setState(() {
                                _customers = [..._customers, inserted];
                                _stateCtrl.text = s == '0' ? '' : s;
                                _gstinCtrl.text = g;
                              });
                            }
                            if (sheetCtx.mounted) {
                              Navigator.of(sheetCtx).pop(inserted);
                            }
                          } catch (e) {
                            if (sheetCtx.mounted) {
                              ScaffoldMessenger.of(sheetCtx).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    SupabaseService.readableError(e),
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    Future.delayed(const Duration(milliseconds: 400), () {
      nameC.dispose();
      phoneC.dispose();
      addrC.dispose();
      gstinC.dispose();
      stateC.dispose();
    });
    if (added != null && mounted) {
      _applySelectedCustomer(added);
    }
  }

  ({String state, String gstin}) _parseCustomerMeta(String? notes) {
    var state = '';
    var gstin = '';
    final raw = (notes ?? '').trim();
    if (raw.isEmpty) return (state: state, gstin: gstin);
    for (final part in raw.split('|')) {
      final p = part.trim();
      final lower = p.toLowerCase();
      if (lower.startsWith('state:')) {
        final v = p.substring(6).trim();
        if (v.isNotEmpty && v != '0') state = v;
      } else if (lower.startsWith('gstin:')) {
        gstin = p.substring(6).trim().toUpperCase();
      }
    }
    return (state: state, gstin: gstin);
  }

  void _removePhoneOverlay() {
    _phoneOverlayEntry?.remove();
    _phoneOverlayEntry = null;
  }

  List<Map<String, dynamic>> _matchingPhoneCustomers() {
    final phoneQ = _phoneCtrl.text.trim().toLowerCase();
    if (!_showPhoneSuggestions || phoneQ.isEmpty) return const [];
    final phoneDigits = phoneQ.replaceAll(RegExp(r'\D'), '');
    return _customers.where((c) {
      final p = (c['phone'] as String? ?? '').toLowerCase();
      final pDigits = p.replaceAll(RegExp(r'\D'), '');
      if (phoneDigits.isNotEmpty && pDigits.contains(phoneDigits)) {
        return true;
      }
      return p.contains(phoneQ);
    }).toList();
  }

  void _updatePhoneOverlay() {
    final matches = _matchingPhoneCustomers();
    if (matches.isEmpty || !mounted) {
      _removePhoneOverlay();
      return;
    }
    if (_phoneOverlayEntry != null) {
      _phoneOverlayEntry!.markNeedsBuild();
      return;
    }
    final box = _phoneRowKey.currentContext?.findRenderObject() as RenderBox?;
    final width = box?.size.width ?? (MediaQuery.sizeOf(context).width - 24);
    _phoneOverlayEntry = OverlayEntry(
      builder: (_) {
        final currentMatches = _matchingPhoneCustomers();
        if (currentMatches.isEmpty) return const SizedBox.shrink();
        return Positioned(
          width: width,
          child: CompositedTransformFollower(
            link: _phoneLayerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 2),
            child: TapRegion(
              groupId: 'phone_suggestions',
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(10),
                color: AdminColors.surface,
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 200),
                  decoration: BoxDecoration(
                    color: AdminColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AdminColors.border),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: currentMatches.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, thickness: 0.6),
                    itemBuilder: (_, idx) {
                      final c = currentMatches[idx];
                      final name = (c['name'] as String? ?? '').trim();
                      final phone = (c['phone'] as String? ?? '').trim();
                      final addr = (c['address'] as String? ?? '').trim();
                      final meta = _parseCustomerMeta(c['notes'] as String?);
                      final subParts = <String>[
                        if (phone.isNotEmpty) phone,
                        if (addr.isNotEmpty) addr,
                        if (meta.state.isNotEmpty) meta.state,
                      ];
                      return InkWell(
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          _removePhoneOverlay();
                          _applySelectedCustomer(c);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 18,
                                color: AdminColors.muted,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name.isEmpty ? 'Unnamed Customer' : name,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                    if (subParts.isNotEmpty)
                                      Text(
                                        subParts.join(' • '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AdminColors.muted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    Overlay.of(context).insert(_phoneOverlayEntry!);
  }

  void _removeBuyerOverlay() {
    _buyerOverlayEntry?.remove();
    _buyerOverlayEntry = null;
  }

  List<Map<String, dynamic>> _matchingBuyerCustomers() {
    final nameQ = _buyerCtrl.text.trim().toLowerCase();
    if (!_showBuyerSuggestions || nameQ.isEmpty) return const [];
    return _customers.where((c) {
      final n = (c['name'] as String? ?? '').toLowerCase();
      final p = (c['phone'] as String? ?? '').toLowerCase();
      return n.contains(nameQ) || p.contains(nameQ);
    }).toList();
  }

  void _updateBuyerOverlay() {
    final matches = _matchingBuyerCustomers();
    if (matches.isEmpty || !mounted) {
      _removeBuyerOverlay();
      return;
    }
    if (_buyerOverlayEntry != null) {
      _buyerOverlayEntry!.markNeedsBuild();
      return;
    }
    final box = _buyerRowKey.currentContext?.findRenderObject() as RenderBox?;
    final width = box?.size.width ?? (MediaQuery.sizeOf(context).width - 24);
    _buyerOverlayEntry = OverlayEntry(
      builder: (_) {
        final currentMatches = _matchingBuyerCustomers();
        if (currentMatches.isEmpty) return const SizedBox.shrink();
        return Positioned(
          width: width,
          child: CompositedTransformFollower(
            link: _buyerLayerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 2),
            child: TapRegion(
              groupId: 'buyer_suggestions',
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(10),
                color: AdminColors.surface,
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 200),
                  decoration: BoxDecoration(
                    color: AdminColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AdminColors.border),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: currentMatches.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, thickness: 0.6),
                    itemBuilder: (_, idx) {
                      final c = currentMatches[idx];
                      final name = (c['name'] as String? ?? '').trim();
                      final phone = (c['phone'] as String? ?? '').trim();
                      final addr = (c['address'] as String? ?? '').trim();
                      final meta = _parseCustomerMeta(c['notes'] as String?);
                      final subParts = <String>[
                        if (phone.isNotEmpty) phone,
                        if (addr.isNotEmpty) addr,
                        if (meta.state.isNotEmpty) meta.state,
                      ];
                      return InkWell(
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          _removeBuyerOverlay();
                          _applySelectedCustomer(c);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 18,
                                color: AdminColors.muted,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name.isEmpty ? 'Unnamed Customer' : name,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                    if (subParts.isNotEmpty)
                                      Text(
                                        subParts.join(' • '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AdminColors.muted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    Overlay.of(context).insert(_buyerOverlayEntry!);
  }

  void _applySelectedCustomer(Map<String, dynamic> c) {
    final meta = _parseCustomerMeta(c['notes'] as String?);
    setState(() {
      _phoneCtrl.text = (c['phone'] as String? ?? '').trim();
      _buyerCtrl.text = (c['name'] as String? ?? '').trim();
      final addr = (c['address'] as String? ?? '').trim();
      _addr1Ctrl.text = addr;
      _stateCtrl.text = meta.state;
      _gstinCtrl.text = meta.gstin;
      _showPhoneSuggestions = false;
      _showBuyerSuggestions = false;
    });
  }

  static const List<String> _indianStatesAndUTs = [
    'Andhra Pradesh',
    'Arunachal Pradesh',
    'Assam',
    'Bihar',
    'Chhattisgarh',
    'Goa',
    'Gujarat',
    'Haryana',
    'Himachal Pradesh',
    'Jharkhand',
    'Karnataka',
    'Kerala',
    'Madhya Pradesh',
    'Maharashtra',
    'Manipur',
    'Meghalaya',
    'Mizoram',
    'Nagaland',
    'Odisha',
    'Punjab',
    'Rajasthan',
    'Sikkim',
    'Tamil Nadu',
    'Telangana',
    'Tripura',
    'Uttar Pradesh',
    'Uttarakhand',
    'West Bengal',
    'Andaman and Nicobar Islands',
    'Chandigarh',
    'Dadra and Nagar Haveli and Daman and Diu',
    'Delhi',
    'Jammu and Kashmir',
    'Ladakh',
    'Lakshadweep',
    'Puducherry',
  ];

  Future<void> _openIndianStatePickerSheet() async {
    final searchCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = _indianStatesAndUTs
              .where((s) => q.isEmpty || s.toLowerCase().contains(q))
              .toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.65,
            minChildSize: 0.4,
            maxChildSize: 0.9,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.viewInsetsOf(sheetCtx).bottom + 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select State / UT',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    onChanged: (_) => setSheet(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search state...',
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'No matching state found.',
                              style: TextStyle(color: AdminColors.muted),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final st = filtered[idx];
                              final selected =
                                  _stateCtrl.text.trim().toLowerCase() ==
                                  st.toLowerCase();
                              return ListTile(
                                dense: true,
                                title: Text(
                                  st,
                                  style: TextStyle(
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: AdminColors.charcoal,
                                  ),
                                ),
                                trailing: selected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: AdminColors.goldDark,
                                        size: 18,
                                      )
                                    : null,
                                onTap: () {
                                  setState(() => _stateCtrl.text = st);
                                  Navigator.of(sheetCtx).pop();
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    Future.delayed(const Duration(milliseconds: 400), searchCtrl.dispose);
  }

  Widget _sheetInputRow(
    String label,
    TextEditingController ctrl, {
    bool trailingPlus = false,
    bool readOnly = false,
    VoidCallback? onPlusTap,
    VoidCallback? onRowTap,
    ValueChanged<String>? onChanged,
    TextInputType keyboardType = TextInputType.text,
    String? hintText,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return Container(
      height: 36,
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AdminColors.border, width: 0.7),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 114,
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
              readOnly: readOnly,
              onTap: onRowTap,
              onChanged: onChanged,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                isDense: true,
                hintText: hintText,
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: AdminColors.muted,
                  fontWeight: FontWeight.w400,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 6,
                ),
                suffixIcon: onRowTap != null
                    ? const Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 20,
                        color: AdminColors.muted,
                      )
                    : null,
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 24,
                  minHeight: 24,
                ),
              ),
            ),
          ),
          if (trailingPlus || onPlusTap != null)
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onPlusTap,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Text(
                  '+',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.charcoal,
                  ),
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
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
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

  Widget _gstGridRow({
    required String c1,
    required String c2,
    required String c3,
    required String c4,
    Widget? c4Widget,
    required TextStyle style,
    bool bottomBorder = false,
  }) {
    const vBorder = BorderSide(color: AdminColors.border, width: 0.7);
    return Container(
      decoration: bottomBorder
          ? const BoxDecoration(border: Border(bottom: vBorder))
          : null,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: const BoxDecoration(border: Border(right: vBorder)),
                alignment: Alignment.centerRight,
                child: Text(c1, textAlign: TextAlign.right, style: style),
              ),
            ),
            Expanded(
              flex: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: const BoxDecoration(border: Border(right: vBorder)),
                alignment: Alignment.centerLeft,
                child: Text(c2, style: style),
              ),
            ),
            Expanded(
              flex: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: const BoxDecoration(border: Border(right: vBorder)),
                alignment: Alignment.centerRight,
                child: Text(c3, textAlign: TextAlign.right, style: style),
              ),
            ),
            Expanded(
              flex: 2,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: c4Widget != null ? 4 : 8,
                  vertical: c4Widget != null ? 3 : 6,
                ),
                alignment: Alignment.centerRight,
                child:
                    c4Widget ??
                    Text(c4, textAlign: TextAlign.right, style: style),
              ),
            ),
          ],
        ),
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
    return _gstGridRow(
      c1: _fmt(baseAmt),
      c2: label,
      c3: '${pct.toStringAsFixed(2)}% =',
      c4: _fmt(taxAmt),
      style: style,
      bottomBorder: true,
    );
  }

  void _autoFillRemainingPayment(
    TextEditingController targetCtrl,
    double grandTotal,
  ) {
    if (targetCtrl.text.trim().isNotEmpty && targetCtrl.text.trim() != '0') {
      return;
    }
    final otherPaid =
        (targetCtrl != _cashCtrl ? _d(_cashCtrl) : 0.0) +
        (targetCtrl != _upiCtrl ? _d(_upiCtrl) : 0.0) +
        (targetCtrl != _bankCtrl ? _d(_bankCtrl) : 0.0);
    final remaining = (grandTotal - otherPaid)
        .clamp(0.0, double.infinity)
        .toDouble();
    if (remaining <= 0) return;
    final txt = (remaining - remaining.roundToDouble()).abs() < 0.005
        ? remaining.round().toString()
        : remaining.toStringAsFixed(2);
    setState(() {
      targetCtrl.text = txt;
      targetCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: txt.length,
      );
      _paymentError = null;
      _promiseError = null;
    });
  }

  Widget _paymentInputRow(
    String label,
    TextEditingController ctrl, {
    bool readOnly = false,
    VoidCallback? onTap,
    String? hintText,
    String? errorText,
    List<TextInputFormatter>? inputFormatters,
    TextInputType keyboardType = const TextInputType.numberWithOptions(
      decimal: true,
    ),
  }) {
    final hasError = errorText != null && errorText.isNotEmpty;
    final errorBorder = OutlineInputBorder(
      borderSide: BorderSide(color: AdminColors.danger, width: 1.5),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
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
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 32,
                  child: TextField(
                    controller: ctrl,
                    readOnly: readOnly,
                    onTap: onTap,
                    inputFormatters: inputFormatters,
                    textAlign: TextAlign.right,
                    keyboardType: keyboardType,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: hintText,
                      hintStyle: const TextStyle(
                        fontSize: 12,
                        color: AdminColors.muted,
                        fontWeight: FontWeight.w500,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      border: hasError
                          ? errorBorder
                          : const OutlineInputBorder(),
                      enabledBorder: hasError ? errorBorder : null,
                      focusedBorder: hasError ? errorBorder : null,
                      prefixIcon: readOnly && onTap != null
                          ? const Icon(
                              Icons.calendar_today_rounded,
                              size: 14,
                              color: AdminColors.muted,
                            )
                          : null,
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                    onChanged: (_) => setState(() {
                      if ((ctrl == _cashCtrl ||
                              ctrl == _upiCtrl ||
                              ctrl == _bankCtrl) &&
                          ctrl.text.trim() == '0') {
                        ctrl.clear();
                      }
                      if (_promiseCtrl.text.isNotEmpty) _promiseError = null;
                      if (_d(_cashCtrl) + _d(_upiCtrl) + _d(_bankCtrl) > 0) {
                        _paymentError = null;
                      }
                      if (_promiseCtrl.text.trim().isNotEmpty) {
                        _promiseError = null;
                        if (_isValidPromiseDate(_promiseCtrl.text.trim())) {
                          _paymentError = null;
                        }
                      }
                    }),
                  ),
                ),
                if (hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 2),
                    child: Text(
                      errorText,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.danger,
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

  Widget _staffDropdownRow(
    String label,
    String? value,
    ValueChanged<String?> onChanged, {
    String? errorText,
  }) {
    final matched = widget.employees.where((e) => e.id == value).firstOrNull;
    final displayText = matched?.fullName ?? '-';
    final hasError = errorText != null && errorText.isNotEmpty;
    final errorBorder = OutlineInputBorder(
      borderSide: BorderSide(color: AdminColors.danger, width: 1.5),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.only(top: 7),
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
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Builder(
                  builder: (btnCtx) => InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () async {
                      FocusManager.instance.primaryFocus?.unfocus();
                      final options = <({String? value, String label})>[
                        (value: null, label: '-'),
                        ...widget.employees.map(
                          (e) => (value: e.id, label: e.fullName),
                        ),
                      ];
                      final picked = await Navigator.of(context)
                          .push<({String? value})>(
                            MaterialPageRoute(
                              builder: (_) => _FullScreenStaffPicker(
                                title: 'Select Biller',
                                options: options,
                                currentValue: value,
                              ),
                            ),
                          );
                      if (picked != null) {
                        onChanged(picked.value);
                      }
                    },
                    child: SizedBox(
                      height: 34,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          border: hasError
                              ? errorBorder
                              : const OutlineInputBorder(),
                          enabledBorder: hasError ? errorBorder : null,
                          focusedBorder: hasError ? errorBorder : null,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                displayText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_drop_down,
                              size: 18,
                              color: AdminColors.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 2),
                    child: Text(
                      errorText,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.danger,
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
}

class _DateSlashInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final clamped = digits.length > 6 ? digits.substring(0, 6) : digits;
    final buf = StringBuffer();
    for (int i = 0; i < clamped.length; i++) {
      if (i == 2 || i == 4) buf.write('/');
      buf.write(clamped[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _FullScreenStaffPicker extends StatefulWidget {
  final String title;
  final List<({String? value, String label})> options;
  final String? currentValue;

  const _FullScreenStaffPicker({
    required this.title,
    required this.options,
    required this.currentValue,
  });

  @override
  State<_FullScreenStaffPicker> createState() => _FullScreenStaffPickerState();
}

class _FullScreenStaffPickerState extends State<_FullScreenStaffPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.options
        : widget.options
              .where((o) => o.label.toLowerCase().contains(q))
              .toList();
    return Scaffold(
      backgroundColor: AdminColors.background,
      appBar: AppBar(
        backgroundColor: AdminColors.surfaceAlt,
        title: Text(
          widget.title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AdminColors.charcoal,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
                filled: true,
                fillColor: AdminColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AdminColors.border),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AdminColors.border),
              itemBuilder: (ctx, i) {
                final opt = filtered[i];
                final selected = opt.value == widget.currentValue;
                return ListTile(
                  title: Text(
                    opt.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: AdminColors.charcoal,
                    ),
                  ),
                  trailing: selected
                      ? const Icon(
                          Icons.check_rounded,
                          color: AdminColors.goldDark,
                        )
                      : null,
                  onTap: () => Navigator.of(ctx).pop((value: opt.value)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
