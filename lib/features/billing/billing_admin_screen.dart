import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/admin_calculators.dart';
import '../../core/services/app_sync_store.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/edit_history_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/trash_store.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../categories/categories_screen.dart';
import '../incentives/incentives_screen.dart';
import '../inventory/inventory_screen.dart';
import '../items/item_models.dart';
import '../items/items_repository.dart';
import '../leads/lead_bill_index_summary.dart';
import '../leads/lead_editor_screen.dart';
import '../leads/leads_screen.dart';
import '../payments/payments_screen.dart';
import '../rates/rates_screen.dart';
import '../roles/roles_screen.dart';
import '../teams/teams_screen.dart';
import '../users/employee_model.dart';
import '../users/employees_repository.dart';
import 'bill_complete_incentive_screen.dart';
import 'bill_line_editor_screen.dart';
import 'bill_save_summary_screen.dart';

int _estimateIdSeq = 0;
String _newScopedId(String prefix) {
  _estimateIdSeq = (_estimateIdSeq + 1) % 1000000;
  return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_estimateIdSeq';
}

class DraftBillLine {
  final String cartItemId;
  final VariantModel variant;
  final double quantity;
  final double weightGrams;
  final double discountPercent;
  final double valueAdditionPercent;
  final String? salesmanId;
  final String? helperId;
  final String? assemblerId;
  final String? teamId;

  // Extended POS breakdown fields (used by BillLineEditorScreen)
  final double? customRate;
  final double va1Percent;
  final double less1Percent;
  final double less2Percent;
  final double va2Percent;
  final bool va2PerPiece;
  final double va2FlatAmount;
  final double roundOffPercent;
  final double roundOffRupees;
  final double billLevelOffPercent;
  final String unit;
  final String? rateSource;
  final double? incentivePerPieceOverride;
  final bool incentiveByPercent;
  final double incentivePercent;
  final double pieceCount;
  final bool applyBillLevelOff;
  final double? manualTotalOverride;
  final String? variantNameOverride;
  final String note;

  const DraftBillLine({
    this.cartItemId = '',
    required this.variant,
    required this.quantity,
    required this.weightGrams,
    required this.discountPercent,
    required this.valueAdditionPercent,
    this.salesmanId,
    this.helperId,
    this.assemblerId,
    this.teamId,
    this.customRate,
    this.va1Percent = 0,
    this.less1Percent = 0,
    this.less2Percent = 0,
    this.va2Percent = 0,
    this.va2PerPiece = true,
    this.va2FlatAmount = 0,
    this.roundOffPercent = 0,
    this.roundOffRupees = 0,
    this.billLevelOffPercent = 0,
    this.unit = 'pc',
    this.rateSource,
    this.incentivePerPieceOverride,
    this.incentiveByPercent = false,
    this.incentivePercent = 0,
    this.pieceCount = 1,
    this.applyBillLevelOff = true,
    this.manualTotalOverride,
    this.variantNameOverride,
    this.note = '',
  });

  double get effectiveRate => customRate ?? variant.rate;
  double get va1Amt => effectiveRate * va1Percent / 100;
  double get afterVa1 => effectiveRate + va1Amt;
  double get less1Amt => afterVa1 * less1Percent / 100;
  double get afterLess1 =>
      (afterVa1 - less1Amt).clamp(0, double.infinity).toDouble();
  double get less2Amt => afterLess1 * less2Percent / 100;
  double get afterLess2 =>
      (afterLess1 - less2Amt).clamp(0, double.infinity).toDouble();
  double get itemAt => afterLess2;
  double get effectiveQty => quantity <= 0 ? 1.0 : quantity;
  double get totalBeforeLess => effectiveRate * effectiveQty;
  double get sumAfterQty => itemAt * effectiveQty;
  double get va2Amt =>
      va2PerPiece ? va2FlatAmount : (sumAfterQty * va2Percent / 100);
  double get subBeforeRoundOff => sumAfterQty + va2Amt;
  double get billLevelOffAmt =>
      applyBillLevelOff ? (subBeforeRoundOff * billLevelOffPercent / 100) : 0.0;
  double get lessTotal =>
      (less1Amt + less2Amt) * effectiveQty + roundOffRupees + billLevelOffAmt;
  double get taxableValue =>
      (subBeforeRoundOff - roundOffRupees - billLevelOffAmt)
          .clamp(0, double.infinity)
          .toDouble();
  double get gstAmount => taxableValue * variant.gstPercent / 100;
  double get computedTotal => taxableValue + gstAmount;
  double get lineFinalAmount =>
      (manualTotalOverride ?? computedTotal).roundToDouble();
  bool get isGramUnit =>
      unit.toLowerCase() == 'gr' ||
      unit.toLowerCase() == 'gm' ||
      variant.pricingMode == 'weight';
  double get effectivePieces => isGramUnit
      ? (pieceCount > 0 ? pieceCount : 1.0)
      : (pieceCount > 1 ? pieceCount : effectiveQty);
  double get effectiveIncentivePool {
    final calcMeta = VariantCalcMetaStore.get(variant.id);
    if (incentiveByPercent && incentivePercent > 0) {
      return lineFinalAmount * (incentivePercent / 100.0);
    }
    if (calcMeta?.incentiveByPercent == true &&
        calcMeta!.incentivePercent > 0) {
      return lineFinalAmount * (calcMeta.incentivePercent / 100.0);
    }
    final perPc = (!incentiveByPercent && incentivePerPieceOverride != null)
        ? incentivePerPieceOverride!
        : (variant.incentivePerPiece > 0
              ? variant.incentivePerPiece
              : (calcMeta?.incentivePerPiece ?? 0));
    return perPc * effectivePieces;
  }

  DraftBillLine copyWith({
    String? cartItemId,
    VariantModel? variant,
    double? quantity,
    double? weightGrams,
    double? discountPercent,
    double? valueAdditionPercent,
    String? salesmanId,
    String? helperId,
    String? assemblerId,
    String? teamId,
    double? customRate,
    double? va1Percent,
    double? less1Percent,
    double? less2Percent,
    double? va2Percent,
    bool? va2PerPiece,
    double? va2FlatAmount,
    double? roundOffPercent,
    double? roundOffRupees,
    double? billLevelOffPercent,
    String? unit,
    String? rateSource,
    double? incentivePerPieceOverride,
    bool? incentiveByPercent,
    double? incentivePercent,
    double? pieceCount,
    bool? applyBillLevelOff,
    double? manualTotalOverride,
    String? variantNameOverride,
    String? note,
    bool clearSalesman = false,
    bool clearHelper = false,
    bool clearAssembler = false,
    bool clearManualTotal = false,
  }) {
    return DraftBillLine(
      cartItemId: cartItemId ?? this.cartItemId,
      variant: variant ?? this.variant,
      quantity: quantity ?? this.quantity,
      weightGrams: weightGrams ?? this.weightGrams,
      discountPercent: discountPercent ?? this.discountPercent,
      valueAdditionPercent: valueAdditionPercent ?? this.valueAdditionPercent,
      salesmanId: clearSalesman ? null : (salesmanId ?? this.salesmanId),
      helperId: clearHelper ? null : (helperId ?? this.helperId),
      assemblerId: clearAssembler ? null : (assemblerId ?? this.assemblerId),
      teamId: teamId ?? this.teamId,
      customRate: customRate ?? this.customRate,
      va1Percent: va1Percent ?? this.va1Percent,
      less1Percent: less1Percent ?? this.less1Percent,
      less2Percent: less2Percent ?? this.less2Percent,
      va2Percent: va2Percent ?? this.va2Percent,
      va2PerPiece: va2PerPiece ?? this.va2PerPiece,
      va2FlatAmount: va2FlatAmount ?? this.va2FlatAmount,
      roundOffPercent: roundOffPercent ?? this.roundOffPercent,
      roundOffRupees: roundOffRupees ?? this.roundOffRupees,
      billLevelOffPercent: billLevelOffPercent ?? this.billLevelOffPercent,
      unit: unit ?? this.unit,
      rateSource: rateSource ?? this.rateSource,
      incentivePerPieceOverride:
          incentivePerPieceOverride ?? this.incentivePerPieceOverride,
      incentiveByPercent: incentiveByPercent ?? this.incentiveByPercent,
      incentivePercent: incentivePercent ?? this.incentivePercent,
      pieceCount: pieceCount ?? this.pieceCount,
      applyBillLevelOff: applyBillLevelOff ?? this.applyBillLevelOff,
      manualTotalOverride: clearManualTotal
          ? null
          : (manualTotalOverride ?? this.manualTotalOverride),
      variantNameOverride: variantNameOverride ?? this.variantNameOverride,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
    if (cartItemId.isNotEmpty) 'cart_item_id': cartItemId,
    'variant': variant.toDraftJson(),
    'quantity': quantity,
    'weight_grams': weightGrams,
    'discount_percent': discountPercent,
    'value_addition_percent': valueAdditionPercent,
    'salesman_id': salesmanId,
    'helper_id': helperId,
    'assembler_id': assemblerId,
    'team_id': teamId,
    'custom_rate': customRate,
    'va1_percent': va1Percent,
    'less1_percent': less1Percent,
    'less2_percent': less2Percent,
    'va2_percent': va2Percent,
    'va2_per_piece': va2PerPiece,
    'va2_flat_amount': va2FlatAmount,
    'round_off_percent': roundOffPercent,
    'round_off_rupees': roundOffRupees,
    'bill_level_off_percent': billLevelOffPercent,
    'unit': unit,
    'rate_source': rateSource,
    'incentive_per_piece_override': incentivePerPieceOverride,
    'incentive_by_percent': incentiveByPercent,
    'incentive_percent': incentivePercent,
    'piece_count': pieceCount,
    'apply_bill_level_off': applyBillLevelOff,
    'manual_total_override': manualTotalOverride,
    'variant_name_override': variantNameOverride,
    'note': note,
  };

  factory DraftBillLine.fromJson(Map<String, dynamic> j) => DraftBillLine(
    cartItemId: (j['cart_item_id'] as String? ?? '').trim(),
    variant: VariantModel.fromDraftJson(
      Map<String, dynamic>.from(j['variant'] as Map? ?? const {}),
    ),
    quantity: (j['quantity'] as num?)?.toDouble() ?? 1,
    weightGrams: (j['weight_grams'] as num?)?.toDouble() ?? 0,
    discountPercent: (j['discount_percent'] as num?)?.toDouble() ?? 0,
    valueAdditionPercent:
        (j['value_addition_percent'] as num?)?.toDouble() ?? 0,
    salesmanId: j['salesman_id'] as String?,
    helperId: j['helper_id'] as String?,
    assemblerId: j['assembler_id'] as String?,
    teamId: j['team_id'] as String?,
    customRate: (j['custom_rate'] as num?)?.toDouble(),
    va1Percent: (j['va1_percent'] as num?)?.toDouble() ?? 0,
    less1Percent: (j['less1_percent'] as num?)?.toDouble() ?? 0,
    less2Percent: (j['less2_percent'] as num?)?.toDouble() ?? 0,
    va2Percent: (j['va2_percent'] as num?)?.toDouble() ?? 0,
    va2PerPiece: j['va2_per_piece'] as bool? ?? true,
    va2FlatAmount: (j['va2_flat_amount'] as num?)?.toDouble() ?? 0,
    roundOffPercent: (j['round_off_percent'] as num?)?.toDouble() ?? 0,
    roundOffRupees: (j['round_off_rupees'] as num?)?.toDouble() ?? 0,
    billLevelOffPercent: (j['bill_level_off_percent'] as num?)?.toDouble() ?? 0,
    unit: j['unit'] as String? ?? 'pc',
    rateSource: j['rate_source'] as String?,
    incentivePerPieceOverride: (j['incentive_per_piece_override'] as num?)
        ?.toDouble(),
    incentiveByPercent: j['incentive_by_percent'] as bool? ?? false,
    incentivePercent: (j['incentive_percent'] as num?)?.toDouble() ?? 0,
    pieceCount: (j['piece_count'] as num?)?.toDouble() ?? 1,
    applyBillLevelOff: j['apply_bill_level_off'] as bool? ?? true,
    manualTotalOverride: (j['manual_total_override'] as num?)?.toDouble(),
    variantNameOverride: j['variant_name_override'] as String?,
    note: j['note'] as String? ?? '',
  );

  CalculatedBillLine get calc => AdminBillingCalculator.calculateLine(
    pricingMode: variant.pricingMode,
    quantity: quantity,
    weightGrams: weightGrams,
    unitPrice: effectiveRate,
    discountPercent: less1Percent + less2Percent > 0
        ? (less1Percent + less2Percent).clamp(0, 100).toDouble()
        : discountPercent,
    valueAdditionPercent: va1Percent + va2Percent > 0
        ? va1Percent + va2Percent
        : valueAdditionPercent,
    gstPercent: variant.gstPercent,
    incentivePerPiece: variant.incentivePerPiece,
  );
}

class BillingRepository {
  const BillingRepository();

  Future<List<Map<String, dynamic>>> fetchBills() async {
    await Future.wait([
      BillVersionStore.ensureLoaded(),
      BillStaffMetaStore.ensureLoaded(force: true),
      BillLinesSnapshotStore.ensureLoaded(force: true),
      BillItemNoteStore.ensureLoaded(force: true),
    ]);
    final rows = await SupabaseService.client
        .from('bills')
        .select('*, bill_items(*), payments(*)')
        .order('bill_date', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<Map<String, dynamic>> createBill({
    String? existingBillId,
    required String customerName,
    required String customerPhone,
    String? leadId,
    String? rmId,
    String? receptionistId,
    String? consultantId,
    String? billerId,
    String billerName = '',
    String? cashierId,
    required List<DraftBillLine> lines,
    required bool roundToNearestRupee,
    required List<({String method, double amount, String ref})> payments,
    String notes = '',
  }) async {
    final c = SupabaseService.client;
    final subtotal = lines.fold<double>(0, (s, l) => s + l.totalBeforeLess);
    final totalDiscount = lines.fold<double>(0, (s, l) => s + l.lessTotal);
    final totalVa = lines.fold<double>(
      0,
      (s, l) => s + (l.va1Amt * l.effectiveQty) + l.va2Amt,
    );
    final taxableAmount = lines.fold<double>(0, (s, l) => s + l.taxableValue);
    final gstAmount = lines.fold<double>(0, (s, l) => s + l.gstAmount);
    final rawTotal = lines.fold<double>(0, (s, l) => s + l.lineFinalAmount);
    final finalAmount = roundToNearestRupee
        ? rawTotal.roundToDouble()
        : rawTotal;
    final roundOff = finalAmount - rawTotal;

    // Upsert customer by phone if provided
    String? custId;
    final phone = customerPhone.trim();
    if (phone.isNotEmpty) {
      final existingCust = await c
          .from('customers')
          .select('id')
          .eq('phone', phone)
          .maybeSingle();
      if (existingCust != null) {
        custId = existingCust['id'] as String;
      } else {
        final created = await c
            .from('customers')
            .insert({'name': customerName.trim(), 'phone': phone})
            .select('id')
            .single();
        custId = created['id'] as String;
      }
    }

    final paidTotal = payments.fold(0.0, (s, p) => s + p.amount);
    final payStatus = paidTotal >= finalAmount - 0.01
        ? 'paid'
        : paidTotal > 0
        ? 'partial'
        : 'unpaid';

    final uuidRe = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    String? cleanUuid(String? v) {
      final t = v?.trim() ?? '';
      return uuidRe.hasMatch(t) ? t : null;
    }

    final cleanLeadId = cleanUuid(leadId);
    final cleanExistingBillId = cleanUuid(existingBillId);
    final nowIst = AppFormat.istIso(DateTime.now());
    final billPayload = {
      'lead_id': cleanLeadId,
      'customer_id': ?custId,
      'customer_name': customerName.trim(),
      'customer_phone': phone,
      'rm_id': cleanUuid(rmId),
      'receptionist_id': cleanUuid(receptionistId),
      'consultant_id': cleanUuid(consultantId),
      'cashier_id': cleanUuid(cashierId),
      'subtotal': subtotal,
      'total_discount': totalDiscount,
      'total_value_addition': totalVa,
      'taxable_amount': taxableAmount,
      'gst_amount': gstAmount,
      'round_off': roundOff,
      'final_amount': finalAmount,
      'paid_amount': paidTotal,
      'payment_status': payStatus,
      'status': 'confirmed',
      'notes': notes.trim(),
      'updated_at': nowIst,
      if (cleanExistingBillId == null) 'bill_date': nowIst,
    };

    final Map<String, dynamic> billRow;
    if (cleanExistingBillId != null) {
      await c
          .from('incentive_transactions')
          .delete()
          .eq('bill_id', cleanExistingBillId);
      await c.from('bill_items').delete().eq('bill_id', cleanExistingBillId);
      await c.from('payments').delete().eq('bill_id', cleanExistingBillId);
      billRow = await c
          .from('bills')
          .update(billPayload)
          .eq('id', cleanExistingBillId)
          .select()
          .single();
    } else {
      billRow = await c.from('bills').insert(billPayload).select().single();
    }

    final billId = billRow['id'] as String;
    final billNo = billRow['bill_number'] as String;

    try {
      // Fetch live incentive rules, employees, and teams in parallel
      final lookupResults = await Future.wait<dynamic>([
        c.from('incentive_settings').select().eq('is_active', true),
        c.from('employees').select('id, full_name'),
        c.from('teams').select('id, name, leader_id'),
      ]);
      final rulesRows = lookupResults[0] as List;
      final empRows = lookupResults[1] as List;
      final teamRows = lookupResults[2] as List;

      final rules = rulesRows
          .map(
            (r) => IncentiveRuleInput(
              roleCode: r['role_code'] as String,
              roleName: r['role_name'] as String,
              itemId: r['item_id'] as String?,
              percentage: (r['percentage'] as num?)?.toDouble() ?? 0,
              perPieceAmount: (r['per_piece_amount'] as num?)?.toDouble() ?? 0,
              incentiveBase: r['incentive_base'] as String? ?? 'variant_pool',
              isActive: r['is_active'] as bool? ?? true,
            ),
          )
          .toList();

      final empNames = {
        for (final e in empRows) e['id'] as String: e['full_name'] as String,
      };
      final teamNames = {
        for (final t in teamRows) t['id'] as String: t['name'] as String,
      };
      final teamLeaders = {
        for (final t in teamRows)
          if (t['leader_id'] != null)
            t['id'] as String: t['leader_id'] as String,
      };

      // Batch-insert all bill_items in a single request
      final itemPayloads = lines.map((line) {
        final incentivePool = line.effectiveIncentivePool;
        return {
          'bill_id': billId,
          'category_id': cleanUuid(line.variant.categoryId),
          'item_id': cleanUuid(line.variant.itemId),
          'variant_id': cleanUuid(line.variant.id),
          'category_name': line.variant.categoryName,
          'item_name': line.variant.itemName,
          'variant_name': line.variant.variantName,
          'hsn_code': line.variant.hsnCode,
          'unit': line.unit.toUpperCase(),
          'pricing_mode': line.variant.pricingMode,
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
          'gst_percent': line.variant.gstPercent,
          'gst_amount': line.gstAmount,
          'final_amount': line.lineFinalAmount,
          'incentive_pool': incentivePool,
          'salesman_id': cleanUuid(line.salesmanId),
          'helper_id': cleanUuid(line.helperId),
          'assembler_id': cleanUuid(line.assemblerId),
          'team_id': cleanUuid(line.teamId),
        };
      }).toList();

      final insertedItems = List<Map<String, dynamic>>.from(
        await c.from('bill_items').insert(itemPayloads).select() as List,
      );

      // Prepare batched inventory, incentive, and payment writes
      final allInsertedShares = <Map<String, dynamic>>[];
      final invTxRows = <Map<String, dynamic>>[];
      final stockFutures = <Future<dynamic>>[];

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final itemRow = insertedItems[i];
        final incentivePool = line.effectiveIncentivePool;

        final nextQty = (line.variant.availableQty - line.effectiveQty).clamp(
          0.0,
          9999999.0,
        );
        final cleanVariantId = cleanUuid(line.variant.id);
        if (cleanVariantId != null) {
          stockFutures.add(
            c
                .from('item_variants')
                .update({'available_qty': nextQty})
                .eq('id', cleanVariantId),
          );
          stockFutures.add(
            c.from('inventory').upsert({
              'variant_id': cleanVariantId,
              'quantity': nextQty,
            }, onConflict: 'variant_id'),
          );
          invTxRows.add({
            'variant_id': cleanVariantId,
            'tx_type': 'sale',
            'quantity_change': -line.effectiveQty,
            'balance_after': nextQty,
            'reference_type': 'bill',
            'reference_id': billId,
            'notes': 'Sold on $billNo',
          });
        }

        final assigned = <String, ({String id, String name})>{};
        void addRole(String code, String? id) {
          final cleanId = cleanUuid(id);
          if (cleanId != null && empNames.containsKey(cleanId)) {
            assigned[code] = (id: cleanId, name: empNames[cleanId]!);
          }
        }

        addRole('rm', rmId);
        addRole('receptionist', receptionistId);
        addRole('consultant', consultantId);
        addRole('biller', billerId);
        addRole('cashier', cashierId);
        addRole('salesman', line.salesmanId);
        addRole('helper', line.helperId);
        addRole('assembler', line.assemblerId);
        final tId = cleanUuid(line.teamId);
        if (tId != null && teamNames.containsKey(tId)) {
          final tLeader = teamLeaders[tId];
          if (tLeader != null && empNames.containsKey(tLeader)) {
            assigned['team'] = (id: tLeader, name: teamNames[tId]!);
          }
        }

        final shares = AdminIncentiveCalculator.distributeForBillItem(
          rules: rules,
          assignedByRole: assigned,
          itemId: line.variant.itemId,
          quantity: line.effectivePieces,
          incentivePool: incentivePool,
          taxableAmount: line.taxableValue,
          finalAmount: line.lineFinalAmount,
        );

        if (shares.isNotEmpty) {
          allInsertedShares.addAll(
            shares
                .where((s) => cleanUuid(s.employeeId) != null)
                .map(
                  (s) => {
                    'bill_id': billId,
                    'bill_item_id': itemRow['id'],
                    'bill_number': billNo,
                    'employee_id': cleanUuid(s.employeeId),
                    'employee_name': s.employeeName,
                    'role_code': s.roleCode,
                    'role_name': s.roleName,
                    'team_id': tId,
                    'team_name': teamNames[tId ?? ''] ?? '',
                    'item_id': cleanUuid(line.variant.itemId),
                    'item_name': line.variant.itemName,
                    'category_id': cleanUuid(line.variant.categoryId),
                    'category_name': line.variant.categoryName,
                    'base_amount': s.baseAmount,
                    'percentage_applied': s.percentageApplied,
                    'amount': s.amount,
                    'status': 'pending',
                  },
                ),
          );
        }
      }

      final paymentRows = payments
          .where((p) => p.amount > 0)
          .map(
            (p) => {
              'bill_id': billId,
              'method': p.method,
              'amount': p.amount,
              'reference_no': p.ref,
            },
          )
          .toList();

      await Future.wait<dynamic>([
        ...stockFutures,
        if (invTxRows.isNotEmpty)
          c.from('inventory_transactions').insert(invTxRows),
        if (allInsertedShares.isNotEmpty)
          c.from('incentive_transactions').insert(allInsertedShares),
        if (paymentRows.isNotEmpty) c.from('payments').insert(paymentRows),
        if (cleanLeadId != null)
          c.from('leads').update({'status': 'won'}).eq('id', cleanLeadId),
      ]);

      final cleanBillerId = cleanUuid(billerId);
      final resolvedBillerName = cleanBillerId != null
          ? (empNames[cleanBillerId] ?? billerName.trim())
          : billerName.trim();
      final cleanCashierId = cleanUuid(cashierId);
      final resolvedCashierName = cleanCashierId != null
          ? (empNames[cleanCashierId] ?? '')
          : '';

      await Future.wait([
        BillItemNoteStore.saveForBill(billId, lines),
        BillLinesSnapshotStore.saveForBill(billId, lines),
        BillStaffMetaStore.saveForBill(
          billId,
          billerId: cleanBillerId,
          billerName: resolvedBillerName,
          cashierId: cleanCashierId,
          cashierName: resolvedCashierName,
        ),
      ]);

      for (var i = 0; i < insertedItems.length && i < lines.length; i++) {
        final line = lines[i];
        final isDisc = line.less1Percent > 0 || line.less2Percent > 0;
        final rowGross = isDisc
            ? line.totalBeforeLess
            : (line.totalBeforeLess +
                  (line.va1Amt * line.effectiveQty) +
                  line.va2Amt);
        final netDelta = line.taxableValue - rowGross;
        insertedItems[i] = {
          ...insertedItems[i],
          'piece_count': line.effectivePieces,
          'salesman_name': empNames[line.salesmanId ?? ''] ?? '',
          'helper_name': empNames[line.helperId ?? ''] ?? '',
          'assembler_name': empNames[line.assemblerId ?? ''] ?? '',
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
        };
      }

      return {
        ...billRow,
        'biller_id': ?cleanBillerId,
        if (resolvedBillerName.isNotEmpty) 'biller_name': resolvedBillerName,
        if (resolvedCashierName.isNotEmpty) 'cashier_name': resolvedCashierName,
        'bill_items': insertedItems,
        'incentive_shares': allInsertedShares,
      };
    } catch (_) {
      // Never leave an orphaned partial bill row when a new bill save fails.
      if (cleanExistingBillId == null) {
        try {
          await c.from('bills').delete().eq('id', billId);
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<void> printBillPdf(Map<String, dynamic> bill) async {
    final billId = (bill['id'] as String? ?? '').trim();
    if (billId.isNotEmpty) {
      await BillApprovalStore.markPdfGenerated(billId);
    }
    final doc = pw.Document();
    var items = List<Map<String, dynamic>>.from(
      bill['bill_items'] as List? ?? [],
    );
    if (items.isEmpty && bill['id'] != null) {
      try {
        final rows = await SupabaseService.client
            .from('bill_items')
            .select()
            .eq('bill_id', bill['id'] as String);
        items = List<Map<String, dynamic>>.from(rows as List);
      } catch (_) {}
    }

    final custName = (bill['customer_name'] as String? ?? 'Walk-in').trim();
    final custPhone = (bill['customer_phone'] as String? ?? '').trim();
    final notes = (bill['notes'] as String? ?? '').trim();
    final taxableAmt = (bill['taxable_amount'] as num?)?.toDouble() ?? 0;
    final gstAmt = (bill['gst_amount'] as num?)?.toDouble() ?? 0;
    final roundOffAmt = (bill['round_off'] as num?)?.toDouble() ?? 0;
    final finalAmt = (bill['final_amount'] as num?)?.toDouble() ?? 0;
    final paidAmt = (bill['paid_amount'] as num?)?.toDouble() ?? 0;
    final balanceDue = (finalAmt - paidAmt).clamp(0.0, double.infinity);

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
              AppConstants.shopName.toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 12.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Center(
            child: pw.Text(
              AppConstants.shopAddress,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7),
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Center(
            child: pw.Text(
              'TAX INVOICE',
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '${bill['bill_number'] ?? 'BILL'}',
                style: pw.TextStyle(
                  fontSize: 7.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                AppFormat.dateTime(
                  DateTime.tryParse(bill['bill_date'] as String? ?? '') ??
                      DateTime.tryParse(bill['created_at'] as String? ?? '') ??
                      DateTime.now(),
                ),
                style: const pw.TextStyle(fontSize: 7),
              ),
            ],
          ),
          pw.Divider(thickness: 0.6),
          pw.Text(
            'Customer: $custName${custPhone.isNotEmpty ? ' | $custPhone' : ''}',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 7.5),
          ),
          if (notes.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(notes, style: const pw.TextStyle(fontSize: 7)),
          ],
          pw.SizedBox(height: 6),
          if (items.isEmpty)
            pw.Text(
              'No line items recorded on this bill.',
              style: const pw.TextStyle(fontSize: 7),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 5.5,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 5.5),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 1.5,
                vertical: 2,
              ),
              headerPadding: const pw.EdgeInsets.symmetric(
                horizontal: 1.5,
                vertical: 2,
              ),
              headers: [
                'Item',
                'HSN',
                'Qty',
                'Rate',
                'Disc',
                'VA',
                'Sum',
                'GST',
                'Total',
              ],
              data: items
                  .map(
                    (i) => [
                      '${i['item_name'] ?? ''}${(i['variant_name'] as String? ?? '').isNotEmpty ? ' - ${i['variant_name']}' : ''}',
                      '${i['hsn_code'] ?? ''}',
                      '${i['quantity'] ?? 1}${i['unit'] ?? ''}',
                      ((i['unit_price'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(0),
                      ((i['discount_amount'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(0),
                      ((i['value_addition_amount'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(0),
                      ((i['taxable_amount'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(1),
                      ((i['gst_amount'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(1),
                      ((i['final_amount'] as num?)?.toDouble() ?? 0)
                          .toStringAsFixed(0),
                    ],
                  )
                  .toList(),
            ),
          if (items.isNotEmpty)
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
                sumGross += (i['gross_amount'] as num?)?.toDouble() ?? (r * q);
                sumDisc += (i['discount_amount'] as num?)?.toDouble() ?? 0;
                sumVa += (i['value_addition_amount'] as num?)?.toDouble() ?? 0;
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
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'Taxable: Rs.${taxableAmt.toStringAsFixed(2)} | GST: Rs.${gstAmt.toStringAsFixed(2)}',
                  style: const pw.TextStyle(fontSize: 6.8),
                ),
                pw.Text(
                  'Round Off: Rs.${roundOffAmt.toStringAsFixed(2)}',
                  style: const pw.TextStyle(fontSize: 6.8),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Total: Rs.${finalAmt.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'Paid: Rs.${paidAmt.toStringAsFixed(2)} | Bal: Rs.${balanceDue.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: 7.2,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: '${bill['bill_number'] ?? 'bill'}.pdf',
    );
  }

  Future<void> deleteBill(String billId) async {
    final c = SupabaseService.client;
    try {
      await c.from('incentive_shares').delete().eq('bill_id', billId);
    } catch (_) {}
    try {
      await c.from('payments').delete().eq('bill_id', billId);
    } catch (_) {}
    try {
      await c.from('bill_items').delete().eq('bill_id', billId);
    } catch (_) {}
    await c.from('bills').delete().eq('id', billId);
  }
}

final billingRepositoryProvider = Provider<BillingRepository>(
  (ref) => const BillingRepository(),
);

final billsListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(billingRepositoryProvider).fetchBills();
});

class BillingAdminScreen extends ConsumerStatefulWidget {
  final LeadModel? initialLead;
  final Map<String, dynamic>? existingBill;
  final int initialTabIndex;
  final bool viewOnly;
  final bool openCartDirectly;
  final bool startNewEstimate;
  final String? draftEstimateId;
  const BillingAdminScreen({
    super.key,
    this.initialLead,
    this.existingBill,
    this.initialTabIndex = 0,
    this.viewOnly = false,
    this.openCartDirectly = false,
    this.startNewEstimate = false,
    this.draftEstimateId,
  });

  @override
  ConsumerState<BillingAdminScreen> createState() => _BillingAdminScreenState();
}

class _BillingAdminScreenState extends ConsumerState<BillingAdminScreen> {
  final _quickBillViewKey = GlobalKey<_QuickBillTabState>();

  @override
  Widget build(BuildContext context) {
    final initialLead = widget.initialLead;
    final existingBill = widget.existingBill;
    final initialTabIndex = widget.initialTabIndex;
    final viewOnly = widget.viewOnly;
    final openCartDirectly = widget.openCartDirectly;
    final startNewEstimate = widget.startNewEstimate;
    final draftEstimateId = widget.draftEstimateId;
    // When opened from a Lead's "Create Bill" / "Update Bill" button (or Version → View), go straight to the POS Bill editor.
    if (initialLead != null) {
      return PopScope(
        canPop: viewOnly,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop || viewOnly) return;
          FocusManager.instance.primaryFocus?.unfocus();
          final exit = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Exit Bill?'),
              content: const Text('Are you sure you want to exit bill?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('No, Stay'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AdminColors.danger,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Yes, Exit'),
                ),
              ],
            ),
          );
          if (exit == true && context.mounted) {
            FocusManager.instance.primaryFocus?.unfocus();
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              ref.read(adminShellTabProvider.notifier).setTab(0);
            }
          }
        },
        child: Scaffold(
          drawer: const AdminDrawer(),
          appBar: !viewOnly
              ? null
              : AppBar(
            leading: const AdminDrawerMenuButton(),
            title: Text(
              viewOnly
                  ? 'Estimate (View Only)'
                  : (existingBill != null ? 'Draft Bill' : 'Estimate'),
            ),
            actions: [
              if (viewOnly) ...[
                IconButton(
                  tooltip: 'Previous',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      ref.read(adminShellTabProvider.notifier).setTab(0);
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Next',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () =>
                      _quickBillViewKey.currentState?._openViewSummary(),
                ),
                IconButton(
                  tooltip: 'Edit Bill',
                  icon: const Icon(
                    Icons.edit_rounded,
                    color: AdminColors.goldDark,
                  ),
                  onPressed: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => BillingAdminScreen(
                          initialLead: initialLead,
                          existingBill: existingBill,
                          viewOnly: false,
                          draftEstimateId: draftEstimateId,
                        ),
                      ),
                    );
                  },
                ),
              ],
              if (!viewOnly &&
                  existingBill != null &&
                  existingBill['id'] != null)
                IconButton(
                  tooltip: 'Delete Bill',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AdminColors.danger,
                  ),
                  onPressed: () {
                    final billId = existingBill['id'] as String;
                    final billNo =
                        (existingBill['bill_number'] as String? ?? 'Bill')
                            .trim();
                    confirmDeleteWithSnackBar(
                      context,
                      label: billNo,
                      onConfirm: () async {
                        try {
                          await ref
                              .read(billingRepositoryProvider)
                              .deleteBill(billId);
                          await TrashStore.addItem(
                            entityType: 'bill',
                            label: billNo,
                            subtitle:
                                (existingBill['customer_name'] as String? ?? '')
                                    .trim(),
                            payload: Map<String, dynamic>.from(existingBill),
                            deletedBy:
                                ref.read(adminAuthProvider).admin?.fullName ??
                                '',
                          );
                          ref.invalidate(billsListProvider);
                          if (context.mounted) {
                            AppNotifier.showSuccess('$billNo deleted');
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            } else {
                              ref.read(adminShellTabProvider.notifier).setTab(0);
                            }
                          }
                        } catch (e) {
                          if (context.mounted) {
                            AppNotifier.showError(e, context: context);
                          }
                        }
                      },
                    );
                  },
                ),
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
          body: SafeArea(
            top: !viewOnly,
            bottom: false,
            child: _QuickBillTab(
              key: viewOnly ? _quickBillViewKey : null,
              initialLead: initialLead,
              existingBill: existingBill,
              viewOnly: viewOnly,
              showInlineHeaderIcons: !viewOnly,
              startNewEstimate: startNewEstimate,
              draftEstimateId: draftEstimateId,
              onDeleteBill:
                  (!viewOnly &&
                      existingBill != null &&
                      existingBill['id'] != null)
                  ? () {
                      final billId = existingBill['id'] as String;
                      final billNo =
                          (existingBill['bill_number'] as String? ?? 'Bill')
                              .trim();
                      confirmDeleteWithSnackBar(
                        context,
                        label: billNo,
                        onConfirm: () async {
                          try {
                            await ref
                                .read(billingRepositoryProvider)
                                .deleteBill(billId);
                            await TrashStore.addItem(
                              entityType: 'bill',
                              label: billNo,
                              subtitle:
                                  (existingBill['customer_name'] as String? ??
                                          '')
                                      .trim(),
                              payload: Map<String, dynamic>.from(existingBill),
                              deletedBy:
                                  ref.read(adminAuthProvider).admin?.fullName ??
                                  '',
                            );
                            ref.invalidate(billsListProvider);
                            if (context.mounted) {
                              AppNotifier.showSuccess('$billNo deleted');
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              } else {
                                ref
                                    .read(adminShellTabProvider.notifier)
                                    .setTab(0);
                              }
                            }
                          } catch (e) {
                            if (context.mounted) {
                              AppNotifier.showError(e, context: context);
                            }
                          }
                        },
                      );
                    }
                  : null,
            ),
          ),
        ),
      );
    }

    // Opened directly as "All Bills" from the drawer
    if (initialTabIndex == 3) {
      return Scaffold(
        drawer: const AdminDrawer(),
        appBar: AppBar(
          leading: const AdminDrawerMenuButton(),
          title: const Text('All Bills'),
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
        body: const _BillsListTab(),
      );
    }

    // Estimate screen: show list of created estimate bills (drafts);
    // tapping an estimate or "+ New Estimate" navigates to the cart screen.
    if (openCartDirectly) {
      return Scaffold(
        drawer: const AdminDrawer(),
        body: SafeArea(
          bottom: false,
          child: _QuickBillTab(
            showInlineHeaderIcons: true,
            startNewEstimate: startNewEstimate,
            draftEstimateId: draftEstimateId,
          ),
        ),
      );
    }

    return const _EstimateBillsListScreen();
  }
}

class _EstimateBillsListScreen extends ConsumerStatefulWidget {
  const _EstimateBillsListScreen();

  @override
  ConsumerState<_EstimateBillsListScreen> createState() =>
      _EstimateBillsListScreenState();
}

class _EstimateBillsListScreenState
    extends ConsumerState<_EstimateBillsListScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _QuickBillDraftStore.ensureLoaded(force: true).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leads = ref.watch(leadsListProvider).value ?? [];
    final leadById = {for (final l in leads) l.id: l};
    final employees = ref.watch(employeesListProvider).value ?? [];
    final empById = {for (final e in employees) e.id: e.fullName};
    final adminName = ref.watch(adminAuthProvider).admin?.fullName ?? '';
    final q = _searchCtrl.text.trim().toLowerCase();

    final drafts = List<_QuickBillDraft>.from(_QuickBillDraftStore.allDrafts)
      ..sort(
        (a, b) => (b.savedAt ?? DateTime(2000)).compareTo(
          a.savedAt ?? DateTime(2000),
        ),
      );

    final filtered = drafts.where((d) {
      if (q.isEmpty) return true;
      final lead = d.leadId != null ? leadById[d.leadId] : null;
      final itemsText = d.lines
          .map((l) => '${l.variant.itemName} ${l.variant.variantName}')
          .join(' ');
      final hay = [
        d.customerName,
        d.customerPhone,
        d.notes,
        lead?.leadNumber ?? '',
        lead?.requirement ?? '',
        itemsText,
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: const Text('Estimate'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () async {
              await _QuickBillDraftStore.ensureLoaded(force: true);
              ref.invalidate(leadsListProvider);
              if (mounted) setState(() {});
            },
          ),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const BillingAdminScreen(
                openCartDirectly: true,
                startNewEstimate: true,
              ),
            ),
          );
          if (mounted) setState(() {});
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Estimate'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search estimate by customer, item, lead #...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? AdminEmptyView(
                    icon: Icons.receipt_long_outlined,
                    title: 'No estimate bills yet',
                    subtitle: 'Tap New Estimate to create an estimate bill.',
                    actionLabel: 'New Estimate',
                    onAction: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const BillingAdminScreen(
                            openCartDirectly: true,
                            startNewEstimate: true,
                          ),
                        ),
                      );
                      if (mounted) setState(() {});
                    },
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      await _QuickBillDraftStore.ensureLoaded(force: true);
                      ref.invalidate(leadsListProvider);
                      if (mounted) setState(() {});
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final d = filtered[idx];
                        final lead = d.leadId != null
                            ? leadById[d.leadId]
                            : null;
                        final custName = d.customerName.trim().isNotEmpty
                            ? d.customerName.trim()
                            : (lead?.customerName.trim().isNotEmpty == true
                                  ? lead!.customerName.trim()
                                  : 'Walk-in');
                        final totalAmt = d.lines.fold<double>(
                          0,
                          (s, l) => s + l.lineFinalAmount,
                        );
                        final dt = d.savedAt ?? DateTime.now();
                        final billNo = lead?.leadNumber.trim().isNotEmpty == true
                            ? lead!.leadNumber.trim()
                            : 'EST ${idx + 1}';
                        final draftBill = <String, dynamic>{
                          'bill_number': billNo,
                          'customer_name': custName,
                          'customer_phone': d.customerPhone.trim(),
                          'notes': d.notes.trim(),
                          'bill_date': AppFormat.istIso(dt),
                          'final_amount': totalAmt,
                          'biller_id': d.salesId ?? d.rmId,
                          'biller_name':
                              empById[d.salesId ?? d.rmId ?? ''] ?? adminName,
                          'cashier_id': d.cashierId,
                          'cashier_name': empById[d.cashierId ?? ''] ?? '',
                          'bill_items': d.lines
                              .map(
                                (l) => <String, dynamic>{
                                  'variant_id': l.variant.id,
                                  'item_id': l.variant.itemId,
                                  'item_name': l.variant.itemName,
                                  'category_id': l.variant.categoryId,
                                  'category_name': l.variant.categoryName,
                                  'hsn_code': l.variant.hsnCode,
                                  'gst_percent': l.variant.gstPercent,
                                  'variant_name': l.variant.variantName,
                                  'unit': l.unit.toUpperCase(),
                                  'quantity': l.effectiveQty,
                                  'piece_count': l.effectivePieces,
                                  'weight_grams': l.weightGrams,
                                  'unit_price': l.effectiveRate,
                                  'discount_percent':
                                      l.less1Percent + l.less2Percent,
                                  'discount_amount': l.lessTotal,
                                  'value_addition_percent':
                                      l.va1Percent + l.va2Percent,
                                  'value_addition_amount':
                                      (l.va1Amt * l.effectiveQty) + l.va2Amt,
                                  'taxable_amount': l.taxableValue,
                                  'gst_amount': l.gstAmount,
                                  'final_amount': l.lineFinalAmount,
                                  'salesman_id': l.salesmanId,
                                  'helper_id': l.helperId,
                                  'assembler_id': l.assemblerId,
                                  'team_id': l.teamId,
                                  'gross_amount': l.totalBeforeLess,
                                  'less1_percent': l.less1Percent,
                                  'less1_amount': l.less1Amt * l.effectiveQty,
                                  'after_less1_total':
                                      l.afterLess1 * l.effectiveQty,
                                  'less2_percent': l.less2Percent,
                                  'less2_amount': l.less2Amt * l.effectiveQty,
                                  'va1_percent': l.va1Percent,
                                  'va1_amount': l.va1Amt * l.effectiveQty,
                                  'after_va1': l.afterVa1,
                                  'va2_percent': l.va2Percent,
                                  'va2_per_piece': l.va2PerPiece,
                                  'va2_flat_amount': l.va2FlatAmount,
                                  'va2_amount': l.va2Amt,
                                  'round_off_percent': l.roundOffPercent,
                                  'round_off_rupees': l.roundOffRupees,
                                  'round_off_total':
                                      l.roundOffRupees +
                                      (l.applyBillLevelOff
                                          ? l.billLevelOffAmt
                                          : 0.0),
                                  'bill_level_off_percent':
                                      l.billLevelOffPercent,
                                  'apply_bill_level_off': l.applyBillLevelOff,
                                  'manual_total_override':
                                      l.manualTotalOverride,
                                  'is_discount_mode':
                                      l.less1Percent > 0 || l.less2Percent > 0,
                                  'row_gross_total':
                                      (l.less1Percent > 0 || l.less2Percent > 0)
                                      ? l.totalBeforeLess
                                      : (l.totalBeforeLess +
                                            (l.va1Amt * l.effectiveQty) +
                                            l.va2Amt),
                                  'net_delta':
                                      l.taxableValue -
                                      ((l.less1Percent > 0 ||
                                              l.less2Percent > 0)
                                          ? l.totalBeforeLess
                                          : (l.totalBeforeLess +
                                                (l.va1Amt * l.effectiveQty) +
                                                l.va2Amt)),
                                  if (l.note.trim().isNotEmpty)
                                    'note': l.note.trim(),
                                },
                              )
                              .toList(),
                        };

                        return InkWell(
                          onTap: () async {
                            final targetLead =
                                lead ??
                                LeadModel(
                                  id: '',
                                  leadNumber: billNo,
                                  customerName: d.customerName.trim(),
                                  customerPhone: d.customerPhone.trim(),
                                  requirement: '',
                                  status: 'open',
                                  leadDate: dt,
                                );
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => BillingAdminScreen(
                                  initialLead: targetLead,
                                  existingBill: draftBill,
                                  viewOnly: true,
                                  draftEstimateId: d.estimateId,
                                ),
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                          child: LeadBillIndexSummary(
                            bill: draftBill,
                            employeeNames: empById,
                            isEstimate: true,
                            versionsTrailing: IconButton(
                              tooltip: 'Delete Estimate',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: AdminColors.danger,
                              ),
                              onPressed: () {
                                confirmDeleteWithSnackBar(
                                  context,
                                  label: custName,
                                  onConfirm: () {
                                    TrashStore.addItem(
                                      entityType: 'estimate',
                                      label: custName,
                                      subtitle: '$billNo • ₹${totalAmt.round()}',
                                      payload: draftBill,
                                      deletedBy: adminName,
                                    );
                                    _QuickBillDraftStore.clearByEstimateId(
                                      d.estimateId,
                                    );
                                    if (mounted) setState(() {});
                                  },
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _QuickBillTab extends ConsumerStatefulWidget {
  final LeadModel? initialLead;
  final Map<String, dynamic>? existingBill;
  final bool viewOnly;
  final bool showInlineHeaderIcons;
  final bool startNewEstimate;
  final String? draftEstimateId;
  final VoidCallback? onDeleteBill;
  const _QuickBillTab({
    super.key,
    this.initialLead,
    this.existingBill,
    this.viewOnly = false,
    this.showInlineHeaderIcons = false,
    this.startNewEstimate = false,
    this.draftEstimateId,
    this.onDeleteBill,
  });

  @override
  ConsumerState<_QuickBillTab> createState() => _QuickBillTabState();
}

class _QuickBillDraft {
  final String estimateId;
  final String cartId;
  final String? leadId;
  final String customerName;
  final String customerPhone;
  final String notes;
  final String payAmt;
  final String payRef;
  final String payMethod;
  final bool roundOff;
  final String? rmId;
  final String? recId;
  final String? consId;
  final String? salesId;
  final String? helpId;
  final String? asmId;
  final String? teamId;
  final String? cashierId;
  final DateTime? savedAt;
  final List<DraftBillLine> lines;

  const _QuickBillDraft({
    required this.estimateId,
    required this.cartId,
    required this.leadId,
    required this.customerName,
    required this.customerPhone,
    required this.notes,
    required this.payAmt,
    required this.payRef,
    required this.payMethod,
    required this.roundOff,
    this.rmId,
    this.recId,
    this.consId,
    this.salesId,
    this.helpId,
    this.asmId,
    this.teamId,
    this.cashierId,
    this.savedAt,
    required this.lines,
  });

  Map<String, dynamic> toJson() {
    final nowIso = AppFormat.istIso(savedAt ?? DateTime.now());
    final itemsMap = <String, dynamic>{};
    final normalizedLines = <Map<String, dynamic>>[];
    for (final l in lines) {
      final cid = l.cartItemId.trim().isNotEmpty
          ? l.cartItemId.trim()
          : _newScopedId('ci');
      final lineJson = {
        ...l.toJson(),
        'cart_item_id': cid,
      };
      normalizedLines.add(lineJson);
      itemsMap[cid] = {
        'cart_item_id': cid,
        'cart_id': cartId,
        'estimate_id': estimateId,
        'updated_at': nowIso,
        ...lineJson,
      };
    }
    return {
      'estimate_id': estimateId,
      'cart_id': cartId,
      'lead_id': leadId,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'notes': notes,
      'pay_amt': payAmt,
      'pay_ref': payRef,
      'pay_method': payMethod,
      'round_off': roundOff,
      'rm_id': rmId,
      'rec_id': recId,
      'cons_id': consId,
      'sales_id': salesId,
      'help_id': helpId,
      'asm_id': asmId,
      'team_id': teamId,
      'cashier_id': cashierId,
      'saved_at': nowIso,
      'cart': {
        'cart_id': cartId,
        'estimate_id': estimateId,
        'updated_at': nowIso,
        'items': itemsMap,
      },
      'lines': normalizedLines,
    };
  }

  factory _QuickBillDraft.fromJson(Map<String, dynamic> j) {
    final cart = j['cart'] is Map
        ? Map<String, dynamic>.from(j['cart'] as Map)
        : const <String, dynamic>{};
    final estId = (j['estimate_id'] as String? ?? '').trim().isNotEmpty
        ? (j['estimate_id'] as String).trim()
        : ((j['lead_id'] as String? ?? '').trim().isNotEmpty
              ? (j['lead_id'] as String).trim()
              : _newScopedId('est'));
    final cId = (j['cart_id'] as String? ?? '').trim().isNotEmpty
        ? (j['cart_id'] as String).trim()
        : ((cart['cart_id'] as String? ?? '').trim().isNotEmpty
              ? (cart['cart_id'] as String).trim()
              : _newScopedId('cart'));
    final parsedLines = <DraftBillLine>[];
    final cartItems = cart['items'];
    if (cartItems is Map && cartItems.isNotEmpty) {
      for (final entry in cartItems.entries) {
        if (entry.value is Map) {
          final m = Map<String, dynamic>.from(entry.value as Map);
          if ((m['cart_item_id'] as String? ?? '').trim().isEmpty) {
            m['cart_item_id'] = entry.key.toString();
          }
          parsedLines.add(DraftBillLine.fromJson(m));
        }
      }
    } else {
      for (final e in (j['lines'] as List? ?? const [])) {
        if (e is Map) {
          final m = Map<String, dynamic>.from(e);
          if ((m['cart_item_id'] as String? ?? '').trim().isEmpty) {
            m['cart_item_id'] = _newScopedId('ci');
          }
          parsedLines.add(DraftBillLine.fromJson(m));
        }
      }
    }
    return _QuickBillDraft(
      estimateId: estId,
      cartId: cId,
      leadId: j['lead_id'] as String?,
      customerName: j['customer_name'] as String? ?? '',
      customerPhone: j['customer_phone'] as String? ?? '',
      notes: j['notes'] as String? ?? '',
      payAmt: j['pay_amt'] as String? ?? '',
      payRef: j['pay_ref'] as String? ?? '',
      payMethod: j['pay_method'] as String? ?? 'cash',
      roundOff: j['round_off'] as bool? ?? true,
      rmId: j['rm_id'] as String?,
      recId: j['rec_id'] as String?,
      consId: j['cons_id'] as String?,
      salesId: j['sales_id'] as String?,
      helpId: j['help_id'] as String?,
      asmId: j['asm_id'] as String?,
      teamId: j['team_id'] as String?,
      cashierId: j['cashier_id'] as String?,
      savedAt: DateTime.tryParse(j['saved_at'] as String? ?? ''),
      lines: parsedLines,
    );
  }
}

class _QuickBillDraftStore {
  _QuickBillDraftStore._();
  static const String _prefsKey = 'quick_bill_drafts_v1';
  static const String _docPrefix = 'estimate_doc:';
  static final Map<String, _QuickBillDraft> _drafts = {};
  static bool _loaded = false;

  static String _docKey(String estimateId) => '$_docPrefix$estimateId';

  static Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    _loaded = true;
    // Load per-estimate remote documents from app_settings_store first.
    try {
      final rows = await SupabaseService.client
          .from('app_settings_store')
          .select('key, value')
          .like('key', '$_docPrefix%');
      final remote = <String, _QuickBillDraft>{};
      for (final rawRow in (rows as List)) {
        final row = rawRow as Map;
        final val = row['value'];
        if (val is Map) {
          final draft = _QuickBillDraft.fromJson(
            Map<String, dynamic>.from(val),
          );
          remote[draft.estimateId] = draft;
        }
      }
      if (remote.isNotEmpty || force) {
        _drafts
          ..clear()
          ..addAll(remote);
      }
    } catch (_) {}
    // Also merge any legacy drafts stored under quick_bill_drafts_v1.
    try {
      final raw = await AppSyncStore.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          if (entry.value is Map) {
            final draft = _QuickBillDraft.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            );
            _drafts.putIfAbsent(draft.estimateId, () => draft);
          }
        }
      }
    } catch (_) {}
  }

  static void _persistLocalSnapshot() {
    final map = {
      for (final entry in _drafts.entries) entry.key: entry.value.toJson(),
    };
    AppSyncStore.setString(_prefsKey, jsonEncode(map));
  }

  static bool _isDraftEmpty(_QuickBillDraft draft) =>
      draft.lines.isEmpty &&
      draft.payRef.trim().isEmpty &&
      draft.customerName.trim().isEmpty &&
      draft.customerPhone.trim().isEmpty;

  static void save(_QuickBillDraft draft) {
    if (_isDraftEmpty(draft)) {
      _drafts.remove(draft.estimateId);
      _persistLocalSnapshot();
      SupabaseService.client
          .from('app_settings_store')
          .delete()
          .eq('key', _docKey(draft.estimateId))
          .then((_) {}, onError: (_) {});
      return;
    }
    _drafts[draft.estimateId] = draft;
    _persistLocalSnapshot();
  }

  /// Directly hits Supabase `app_settings_store` under `estimate_doc:<estimateId>`
  /// with nested `estimate_id` -> `cart_id` -> `cart.items[cart_item_id]`.
  static Future<void> saveAndSyncToApi(_QuickBillDraft draft) async {
    if (_isDraftEmpty(draft)) {
      await clearByEstimateId(draft.estimateId);
      return;
    }
    final payload = draft.toJson();
    _drafts[draft.estimateId] = _QuickBillDraft.fromJson(payload);
    _persistLocalSnapshot();
    await SupabaseService.client.from('app_settings_store').upsert({
      'key': _docKey(draft.estimateId),
      'value': payload,
      'updated_at': AppFormat.istIso(DateTime.now()),
    }, onConflict: 'key');
  }

  static _QuickBillDraft? getByEstimateId(String? estimateId) {
    final id = estimateId?.trim() ?? '';
    if (id.isEmpty) return null;
    return _drafts[id];
  }

  static _QuickBillDraft? get(String? leadId) {
    final id = leadId?.trim() ?? '';
    if (id.isEmpty) return null;
    final matches = _drafts.values.where((d) => d.leadId == id).toList()
      ..sort(
        (a, b) => (b.savedAt ?? DateTime(2000)).compareTo(
          a.savedAt ?? DateTime(2000),
        ),
      );
    return matches.isEmpty ? null : matches.first;
  }

  static List<_QuickBillDraft> get allDrafts => _drafts.values.toList();

  static Future<void> clearByEstimateId(String? estimateId) async {
    final id = estimateId?.trim() ?? '';
    if (id.isEmpty) return;
    _drafts.remove(id);
    _persistLocalSnapshot();
    try {
      await SupabaseService.client
          .from('app_settings_store')
          .delete()
          .eq('key', _docKey(id));
    } catch (_) {}
  }

  static void clear(String? leadId) {
    final id = leadId?.trim() ?? '';
    if (id.isEmpty) return;
    final toRemove = _drafts.values
        .where((d) => d.leadId == id)
        .map((d) => d.estimateId)
        .toList();
    for (final estId in toRemove) {
      clearByEstimateId(estId);
    }
  }
}

class _QuickBillTabState extends ConsumerState<_QuickBillTab> {
  static final List<VariantModel> _recentVariants = [];

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _payAmtCtrl = TextEditingController();
  final _payRefCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _grandTotalCtrl = TextEditingController();
  final _grandTotalFocus = FocusNode();
  final _cartScrollCtrl = ScrollController();

  String _estimateId = _newScopedId('est');
  String _cartId = _newScopedId('cart');
  String? _leadId;
  String? _rmId;
  String? _recId;
  String? _consId;
  String? _salesId;
  String? _helpId;
  String? _asmId;
  String? _teamId;
  String? _billerId;
  String? _cashierId;

  bool _showRecent = false;
  String? _selectedCategoryId;
  String? _selectedItemId;

  String _payMethod = 'cash';
  bool _roundOff = true;
  bool _saving = false;
  final List<DraftBillLine> _lines = [];

  @override
  void initState() {
    super.initState();
    _initDraftOrLead();
  }

  static const String _catOrderPrefsKey = 'inventory_category_order_v1';
  List<String> _categoryOrder = const [];
  String? _dragHoverCatId;
  final ScrollController _catStripScrollCtrl = ScrollController();
  final GlobalKey _catStripKey = GlobalKey();
  Timer? _catAutoScrollTimer;
  double _catAutoScrollSpeed = 0;

  void _handleCatDragUpdate(DragUpdateDetails details) {
    final ctx = _catStripKey.currentContext;
    if (ctx == null || !_catStripScrollCtrl.hasClients) {
      _stopCatAutoScroll();
      return;
    }
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      _stopCatAutoScroll();
      return;
    }
    final localX = box.globalToLocal(details.globalPosition).dx;
    final width = box.size.width;
    const edgeZone = 60.0;
    const maxSpeed = 12.0;

    double speed = 0;
    if (localX < edgeZone) {
      final factor = ((edgeZone - localX) / edgeZone).clamp(0.15, 1.0);
      speed = -maxSpeed * factor;
    } else if (localX > width - edgeZone) {
      final factor = ((localX - (width - edgeZone)) / edgeZone).clamp(0.15, 1.0);
      speed = maxSpeed * factor;
    }

    if (speed == 0) {
      _stopCatAutoScroll();
      return;
    }
    _catAutoScrollSpeed = speed;
    _catAutoScrollTimer ??= Timer.periodic(
      const Duration(milliseconds: 16),
      (_) {
        if (!mounted ||
            !_catStripScrollCtrl.hasClients ||
            _catAutoScrollSpeed == 0) {
          _stopCatAutoScroll();
          return;
        }
        final pos = _catStripScrollCtrl.position;
        final next = (pos.pixels + _catAutoScrollSpeed).clamp(
          pos.minScrollExtent,
          pos.maxScrollExtent,
        );
        if (next != pos.pixels) {
          _catStripScrollCtrl.jumpTo(next);
        }
      },
    );
  }

  void _stopCatAutoScroll() {
    _catAutoScrollSpeed = 0;
    _catAutoScrollTimer?.cancel();
    _catAutoScrollTimer = null;
  }

  Future<void> _loadCategoryOrder() async {
    try {
      final saved = await AppSyncStore.getStringList(_catOrderPrefsKey);
      if (saved != null && mounted) {
        setState(() => _categoryOrder = saved);
      }
    } catch (_) {}
  }

  Future<void> _reorderCategory(
    List<CategoryModel> currentList,
    String draggedId,
    String targetId,
  ) async {
    if (draggedId == targetId) return;
    final ids = currentList.map((c) => c.id).toList();
    final oldIdx = ids.indexOf(draggedId);
    final newIdx = ids.indexOf(targetId);
    if (oldIdx < 0 || newIdx < 0) return;
    ids.removeAt(oldIdx);
    ids.insert(newIdx, draggedId);
    _stopCatAutoScroll();
    setState(() {
      _categoryOrder = ids;
      _dragHoverCatId = null;
    });
    await AppSyncStore.setStringList(_catOrderPrefsKey, ids);
  }

  Future<void> _initDraftOrLead() async {
    await _QuickBillDraftStore.ensureLoaded(force: widget.draftEstimateId != null);
    await DynamicRateVariantStore.ensureLoaded();
    await Future.wait([
      BillItemNoteStore.ensureLoaded(),
      BillLinesSnapshotStore.ensureLoaded(force: widget.existingBill != null),
      BillStaffMetaStore.ensureLoaded(force: widget.existingBill != null),
    ]);
    await _loadCategoryOrder();
    if (!mounted) return;
    if (widget.startNewEstimate) {
      _estimateId = _newScopedId('est');
      _cartId = _newScopedId('cart');
      _leadId = null;
      _nameCtrl.clear();
      _phoneCtrl.clear();
      _notesCtrl.clear();
      _payAmtCtrl.clear();
      _payRefCtrl.clear();
      _billerId = null;
      _cashierId = null;
      _lines.clear();
      if (mounted) setState(() {});
      return;
    }
    final estId = widget.draftEstimateId?.trim() ?? '';
    if (estId.isNotEmpty) {
      final restoredEst = _restoreDraftByEstimateId(estId);
      if (restoredEst) {
        if (mounted) setState(() {});
        return;
      }
    }
    final l = widget.initialLead;
    if (l != null) {
      if (widget.viewOnly || widget.existingBill != null) {
        _applyLead(l);
        if (widget.existingBill != null) {
          _applyExistingBill(widget.existingBill!);
        }
      } else {
        final restored = _restoreDraftFor(l.id);
        if (!restored) {
          _applyLead(l);
          if (widget.existingBill != null) {
            _applyExistingBill(widget.existingBill!);
          }
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Restored saved draft for ${l.leadNumber}'),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          });
        }
      }
    } else if (widget.existingBill != null) {
      _applyExistingBill(widget.existingBill!);
    }
    if (mounted) setState(() {});
  }

  void _applyExistingBill(Map<String, dynamic> bill) {
    final name = (bill['customer_name'] as String? ?? '').trim();
    if (name.isNotEmpty) _nameCtrl.text = name;
    final phone = (bill['customer_phone'] as String? ?? '').trim();
    if (phone.isNotEmpty) _phoneCtrl.text = phone;
    final notes = (bill['notes'] as String? ?? '').trim();
    if (notes.isNotEmpty) _notesCtrl.text = notes;
    final paid = (bill['paid_amount'] as num?)?.toDouble() ?? 0;
    if (paid > 0) _payAmtCtrl.text = paid.toStringAsFixed(0);
    _rmId = bill['rm_id'] as String? ?? _rmId;
    _recId = bill['receptionist_id'] as String? ?? _recId;
    _consId = bill['consultant_id'] as String? ?? _consId;
    final billId = (bill['id'] as String? ?? '').trim();
    final staffMeta = BillStaffMetaStore.get(billId);
    final rawBillerId = (bill['biller_id'] as String? ?? '').trim();
    _billerId = (staffMeta?.billerId?.isNotEmpty == true)
        ? staffMeta!.billerId
        : (rawBillerId.isNotEmpty ? rawBillerId : _billerId);
    final rawCashierId = (bill['cashier_id'] as String? ?? '').trim();
    _cashierId = rawCashierId.isNotEmpty
        ? rawCashierId
        : ((staffMeta?.cashierId?.isNotEmpty == true)
              ? staffMeta!.cashierId
              : _cashierId);
    final isHistorical = bill['_is_historical_version'] == true;
    final snapshotLines = isHistorical
        ? const <DraftBillLine>[]
        : BillLinesSnapshotStore.linesForBill(billId);
    if (snapshotLines.isNotEmpty) {
      _lines
        ..clear()
        ..addAll(snapshotLines);
      return;
    }

    final rawItems = List<Map<String, dynamic>>.from(
      bill['bill_items'] as List? ?? const [],
    );
    final savedNotes = BillItemNoteStore.notesForBill(billId);
    _lines.clear();
    for (var i = 0; i < rawItems.length; i++) {
      final it = rawItems[i];
      final itemNote = (it['note'] as String? ?? '').trim().isNotEmpty
          ? (it['note'] as String).trim()
          : (i < savedNotes.length ? savedNotes[i] : '');
      final qty = (it['quantity'] as num?)?.toDouble() ?? 1;
      final wt = (it['weight_grams'] as num?)?.toDouble() ?? 0;
      final unitPrice = (it['unit_price'] as num?)?.toDouble() ?? 0;
      final gstPct = (it['gst_percent'] as num?)?.toDouble() ?? 3;
      final discPct = (it['discount_percent'] as num?)?.toDouble() ?? 0;
      final vaPct = (it['value_addition_percent'] as num?)?.toDouble() ?? 0;
      final hasBreakdown =
          it.containsKey('va1_percent') ||
          it.containsKey('less1_percent') ||
          it.containsKey('less2_percent') ||
          it.containsKey('va2_percent') ||
          it.containsKey('round_off_total');
      final less1Pct = hasBreakdown
          ? ((it['less1_percent'] as num?)?.toDouble() ?? 0)
          : discPct;
      final less2Pct = hasBreakdown
          ? ((it['less2_percent'] as num?)?.toDouble() ?? 0)
          : 0.0;
      final va1Pct = hasBreakdown
          ? ((it['va1_percent'] as num?)?.toDouble() ?? 0)
          : vaPct;
      final va2Pct = (it['va2_percent'] as num?)?.toDouble() ?? 0;
      final va2PerPc = it['va2_per_piece'] as bool? ?? (va2Pct == 0);
      final va2Flat =
          (it['va2_flat_amount'] as num?)?.toDouble() ??
          (va2PerPc ? ((it['va2_amount'] as num?)?.toDouble() ?? 0) : 0.0);
      final roundRs =
          (it['round_off_rupees'] as num?)?.toDouble() ??
          ((it['round_off_total'] as num?)?.toDouble() ?? 0);
      final roundPct = (it['round_off_percent'] as num?)?.toDouble() ?? 0;
      final billOffPct =
          (it['bill_level_off_percent'] as num?)?.toDouble() ?? 0;
      final applyBillOff = it['apply_bill_level_off'] as bool? ?? true;
      final pieceCount = (it['piece_count'] as num?)?.toDouble() ?? 1.0;
      final manualTotal = (it['manual_total_override'] as num?)?.toDouble();
      final rawIncPerPc = (it['incentive_per_piece'] as num?)?.toDouble();
      final incPool = (it['incentive_pool'] as num?)?.toDouble() ?? 0;
      final incPerPiece = rawIncPerPc ?? (qty > 0 ? incPool / qty : incPool);
      final variant = VariantModel(
        id: it['variant_id'] as String? ?? '',
        itemId: it['item_id'] as String? ?? '',
        itemName: it['item_name'] as String? ?? 'Item',
        categoryId: it['category_id'] as String? ?? '',
        categoryName: it['category_name'] as String? ?? '',
        hsnCode: it['hsn_code'] as String? ?? '',
        gstPercent: gstPct,
        variantName: it['variant_name'] as String? ?? '',
        pricingMode: wt > 0 ? 'weight' : 'piece',
        rate: unitPrice,
        incentivePerPiece: incPerPiece,
        availableQty: 0,
        isActive: true,
      );
      _lines.add(
        DraftBillLine(
          variant: variant,
          quantity: qty,
          weightGrams: wt,
          discountPercent: discPct,
          valueAdditionPercent: vaPct,
          customRate: unitPrice > 0 ? unitPrice : null,
          rateSource: 'static',
          less1Percent: less1Pct,
          less2Percent: less2Pct,
          va1Percent: va1Pct,
          va2Percent: va2Pct,
          va2PerPiece: va2PerPc,
          va2FlatAmount: va2Flat,
          roundOffPercent: roundPct,
          roundOffRupees: roundRs,
          billLevelOffPercent: billOffPct,
          applyBillLevelOff: applyBillOff,
          manualTotalOverride: manualTotal,
          pieceCount: pieceCount,
          salesmanId: it['salesman_id'] as String?,
          helperId: it['helper_id'] as String?,
          assemblerId: it['assembler_id'] as String?,
          teamId: it['team_id'] as String?,
          unit: wt > 0 ? 'gr' : 'pc',
          note: itemNote,
        ),
      );
    }
  }

  _QuickBillDraft _buildCurrentDraft({List<DraftBillLine>? overrideLines}) {
    final sourceLines = overrideLines ?? _lines;
    final ensuredLines = sourceLines
        .map(
          (l) => l.cartItemId.trim().isNotEmpty
              ? l
              : l.copyWith(cartItemId: _newScopedId('ci')),
        )
        .toList();
    return _QuickBillDraft(
      estimateId: _estimateId,
      cartId: _cartId,
      leadId: _leadId,
      customerName: _nameCtrl.text,
      customerPhone: _phoneCtrl.text,
      notes: _notesCtrl.text,
      payAmt: _payAmtCtrl.text,
      payRef: _payRefCtrl.text,
      payMethod: _payMethod,
      roundOff: _roundOff,
      rmId: _rmId,
      recId: _recId,
      consId: _consId,
      salesId: _salesId,
      helpId: _helpId,
      asmId: _asmId,
      teamId: _teamId,
      cashierId: _cashierId,
      savedAt: DateTime.now(),
      lines: ensuredLines,
    );
  }

  void _saveDraft() {
    if (widget.viewOnly ||
        (widget.existingBill != null && widget.draftEstimateId == null)) {
      return;
    }
    final draft = _buildCurrentDraft();
    _QuickBillDraftStore.save(draft);
  }

  Future<void> _saveDraftToApi({List<DraftBillLine>? overrideLines}) async {
    if (widget.viewOnly ||
        (widget.existingBill != null && widget.draftEstimateId == null)) {
      return;
    }
    final draft = _buildCurrentDraft(overrideLines: overrideLines);
    await _QuickBillDraftStore.saveAndSyncToApi(draft);
  }

  void _applyDraftObject(_QuickBillDraft draft) {
    _estimateId = draft.estimateId;
    _cartId = draft.cartId;
    _leadId = draft.leadId;
    _nameCtrl.text = draft.customerName;
    _phoneCtrl.text = draft.customerPhone;
    _notesCtrl.text = draft.notes;
    _payAmtCtrl.text = draft.payAmt;
    _payRefCtrl.text = draft.payRef;
    _payMethod = draft.payMethod;
    _roundOff = draft.roundOff;
    _rmId = draft.rmId;
    _recId = draft.recId;
    _consId = draft.consId;
    _salesId = draft.salesId;
    _helpId = draft.helpId;
    _asmId = draft.asmId;
    _teamId = draft.teamId;
    _cashierId = draft.cashierId;
    _lines
      ..clear()
      ..addAll(draft.lines);
  }

  bool _restoreDraftByEstimateId(String estimateId) {
    final draft = _QuickBillDraftStore.getByEstimateId(estimateId);
    if (draft == null) return false;
    _applyDraftObject(draft);
    return true;
  }

  bool _restoreDraftFor(String? leadId) {
    final draft = _QuickBillDraftStore.get(leadId);
    if (draft == null) return false;
    _applyDraftObject(draft);
    return true;
  }

  void _applyLead(LeadModel l) {
    _leadId = l.id.trim().isEmpty ? null : l.id.trim();
    _nameCtrl.text = l.customerName;
    _phoneCtrl.text = l.customerPhone;
    _notesCtrl.text = l.notes.trim();
    _payAmtCtrl.clear();
    _payRefCtrl.clear();
    _rmId = l.rmId;
    _recId = l.receptionistId;
    _consId = l.consultantId;
    _salesId = l.salesmanId;
    _helpId = l.helperId;
    _asmId = l.assemblerId;
    _teamId = l.teamId;
    _billerId = (l.billerId?.trim().isNotEmpty == true)
        ? l.billerId!.trim()
        : null;
    _cashierId = (l.cashierId?.trim().isNotEmpty == true)
        ? l.cashierId!.trim()
        : null;
    _lines.clear();
  }

  @override
  void dispose() {
    _saveDraft();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _payAmtCtrl.dispose();
    _payRefCtrl.dispose();
    _notesCtrl.dispose();
    _grandTotalCtrl.dispose();
    _grandTotalFocus.dispose();
    _cartScrollCtrl.dispose();
    _stopCatAutoScroll();
    _catStripScrollCtrl.dispose();
    super.dispose();
  }

  String _fmtNum(double v) {
    if ((v - v.roundToDouble()).abs() < 0.005) return v.round().toString();
    return v.toStringAsFixed(1);
  }

  String _empName(List<dynamic> employees, String? id) {
    if (id == null) return '-';
    for (final e in employees) {
      if (e.id == id) return e.fullName as String;
    }
    return '-';
  }

  void _showDuplicateLineSheet(int idx) {
    final l = _lines[idx];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.variant.itemName.toUpperCase(),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AdminColors.charcoal,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: AdminColors.goldSoft,
                  child: Icon(
                    Icons.copy_all_rounded,
                    color: AdminColors.goldDark,
                  ),
                ),
                title: const Text(
                  'Add one More Same Item',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: const Text(
                  'Copy this item with all rates, VA, less, staff & notes',
                  style: TextStyle(fontSize: 12),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  setState(() {
                    for (var i = 0; i < _lines.length; i++) {
                      if (_lines[i].billLevelOffPercent != 0 ||
                          _lines[i].manualTotalOverride != null) {
                        _lines[i] = _lines[i].copyWith(
                          billLevelOffPercent: 0,
                          clearManualTotal: true,
                        );
                      }
                    }
                    _lines.insert(
                      idx + 1,
                      l.copyWith(
                        cartItemId: _newScopedId('ci'),
                        billLevelOffPercent: 0,
                        clearManualTotal: true,
                      ),
                    );
                  });
                  _saveDraftToApi().catchError((_) {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${l.variant.itemName} copied & added'),
                      duration: const Duration(seconds: 1),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editLine(int index) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final employees = ref.read(employeesListProvider).value ?? [];
    final allItems = ref.read(itemsListProvider).value ?? [];
    final allVariants = ref.read(variantsListProvider).value ?? [];
    final activeVariants = allVariants.where((v) => v.isActive).toList()
      ..sort((a, b) => a.rate.compareTo(b.rate));
    final existingLine = _lines[index].cartItemId.trim().isNotEmpty
        ? _lines[index]
        : _lines[index].copyWith(cartItemId: _newScopedId('ci'));
    if (existingLine.cartItemId != _lines[index].cartItemId) {
      _lines[index] = existingLine;
    }
    final isDraftEstimate =
        widget.existingBill == null || widget.draftEstimateId != null;
    final updated = await Navigator.of(context).push<DraftBillLine>(
      MaterialPageRoute(
        builder: (_) => BillLineEditorScreen(
          line: existingLine,
          employees: employees,
          availableItems: allItems,
          availableVariants: activeVariants,
          onSave: isDraftEstimate
              ? (nextLine) async {
                  final nextLines = List<DraftBillLine>.from(_lines);
                  nextLines[index] = nextLine.cartItemId.trim().isNotEmpty
                      ? nextLine
                      : nextLine.copyWith(cartItemId: existingLine.cartItemId);
                  await _saveDraftToApi(overrideLines: nextLines);
                }
              : null,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _lines[index] = updated);
      if (!isDraftEstimate) {
        _saveDraft();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Updated ${updated.variant.itemName} in estimate',
            ),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    }
  }

  Future<void> _addFromVariant(VariantModel v) async {
    _recentVariants.removeWhere((x) => x.id == v.id);
    _recentVariants.insert(0, v);
    if (_recentVariants.length > 12) {
      _recentVariants.removeRange(12, _recentVariants.length);
    }
    await DynamicRateVariantStore.ensureLoaded();
    await VariantCalcMetaStore.ensureLoaded();
    final u = v.unit.toLowerCase().isEmpty ? 'pc' : v.unit.toLowerCase();
    final isGram = u == 'gr' || u == 'gm';
    final initialQty = (isGram && v.weightGrams > 0) ? v.weightGrams : 1.0;

    final meta = VariantCalcMetaStore.get(v.id);
    final storedPm = DynamicRateVariantStore.get(v.id);
    var pm = storedPm ?? v.pricingMode;
    var isDynamic =
        pm == 'dynamic_gold' ||
        pm == 'dynamic_silver' ||
        pm.startsWith('dynamic:');
    double? resolvedRate;
    if (isDynamic || (storedPm == null && isGram)) {
      final rates =
          ref.read(ratesListProvider).value ??
          await ref.read(ratesRepositoryProvider).fetchRates();
      if (!isDynamic && isGram) {
        final inferred = inferGramRateSource(
          v.categoryName,
          v.itemName,
          v.variantName,
          rates,
        );
        if (inferred != null) {
          pm = inferred;
          isDynamic = true;
        }
      }
      if (isDynamic) {
        resolvedRate = resolveDynamicRate(rates, pm);
      }
    }

    final newLine = DraftBillLine(
      cartItemId: _newScopedId('ci'),
      variant: v,
      quantity: initialQty,
      weightGrams: v.weightGrams,
      discountPercent: v.discountPercent,
      valueAdditionPercent: v.valueAdditionPercent,
      customRate: resolvedRate,
      rateSource: isDynamic ? pm : null,
      less1Percent: meta?.less1 ?? v.discountPercent,
      less2Percent: meta?.less2 ?? 0,
      va1Percent: meta?.va1 ?? v.valueAdditionPercent,
      va2Percent: meta?.va2 ?? 0,
      va2PerPiece: meta?.va2PerPiece ?? true,
      va2FlatAmount: meta?.va2FlatAmount ?? 0,
      roundOffPercent: meta?.roundPct ?? 0,
      roundOffRupees: meta?.roundRs ?? 0,
      incentiveByPercent: meta?.incentiveByPercent ?? false,
      incentivePercent: meta?.incentivePercent ?? 0,
      unit: u,
      salesmanId: _salesId,
      helperId: _helpId,
      assemblerId: _asmId,
      teamId: _teamId,
    );
    setState(() {
      for (var i = 0; i < _lines.length; i++) {
        if (_lines[i].billLevelOffPercent != 0 ||
            _lines[i].manualTotalOverride != null) {
          _lines[i] = _lines[i].copyWith(
            billLevelOffPercent: 0,
            clearManualTotal: true,
          );
        }
      }
      _lines.add(newLine);
    });
    _saveDraftToApi().catchError((_) {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 50), () {
        if (mounted && _cartScrollCtrl.hasClients) {
          _cartScrollCtrl.animateTo(
            _cartScrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    });
    if (v.rate <= 0) {
      await _editLine(_lines.length - 1);
    }
  }

  Widget _posBarIconButton({
    required IconData icon,
    required Color bg,
    VoidCallback? onTap,
  }) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          child: Icon(icon, size: 19, color: Colors.white),
        ),
      ),
    );
  }

  void _openQuickItemSearch(List<VariantModel> variants) {
    final searchCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final q = searchCtrl.text.trim().toLowerCase();
          final matches = variants.where((v) {
            if (!v.isActive) return false;
            if (q.isEmpty) return true;
            return v.itemName.toLowerCase().contains(q) ||
                v.variantName.toLowerCase().contains(q) ||
                v.categoryName.toLowerCase().contains(q) ||
                v.hsnCode.toLowerCase().contains(q);
          }).toList();

          return AlertDialog(
            title: const Text('Search Item'),
            content: SizedBox(
              width: 420,
              height: 360,
              child: Column(
                children: [
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    onChanged: (_) => setLocal(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search item, category, variant...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: matches.isEmpty
                        ? const Center(
                            child: Text(
                              'No matching items found.',
                              style: TextStyle(color: AdminColors.muted),
                            ),
                          )
                        : ListView.separated(
                            itemCount: matches.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final v = matches[idx];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  '${v.itemName} (${v.variantName})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${v.categoryName} • HSN ${v.hsnCode} • ₹${_fmtNum(v.rate)}',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onTap: () {
                                  FocusScope.of(ctx).unfocus();
                                  Navigator.of(ctx).pop();
                                  _addFromVariant(v);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  FocusScope.of(ctx).unfocus();
                  Navigator.of(ctx).pop();
                },
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(searchCtrl.dispose);
  }

  void _applyGrandTotal(double newTotal) {
    if (_lines.isEmpty || newTotal < 0) return;

    final eligibleIndices = <int>[];
    double fixedTotal = 0;
    double baseEligibleTotal = 0;

    for (var i = 0; i < _lines.length; i++) {
      final l = _lines[i];
      if (l.applyBillLevelOff) {
        eligibleIndices.add(i);
        final baseTaxable = (l.subBeforeRoundOff - l.roundOffRupees)
            .clamp(0, double.infinity)
            .toDouble();
        baseEligibleTotal += baseTaxable * (1 + l.variant.gstPercent / 100);
      } else {
        fixedTotal += l.lineFinalAmount;
      }
    }

    if (eligibleIndices.isEmpty) {
      for (var i = 0; i < _lines.length; i++) {
        eligibleIndices.add(i);
        final l = _lines[i];
        final baseTaxable = (l.subBeforeRoundOff - l.roundOffRupees)
            .clamp(0, double.infinity)
            .toDouble();
        baseEligibleTotal += baseTaxable * (1 + l.variant.gstPercent / 100);
      }
      fixedTotal = 0;
    }

    final targetEligibleTotal = (newTotal - fixedTotal)
        .clamp(0, double.infinity)
        .toDouble();
    final discountFraction = baseEligibleTotal > 0
        ? ((baseEligibleTotal - targetEligibleTotal) / baseEligibleTotal)
        : 0.0;

    setState(() {
      for (final i in eligibleIndices) {
        final l = _lines[i];
        final baseTaxable = (l.subBeforeRoundOff - l.roundOffRupees)
            .clamp(0, double.infinity)
            .toDouble();
        final baseLineFinal = baseTaxable * (1 + l.variant.gstPercent / 100);
        final targetLineFinal = (baseLineFinal * (1 - discountFraction))
            .clamp(0, double.infinity)
            .toDouble();
        final requiredTaxable =
            targetLineFinal / (1 + l.variant.gstPercent / 100);
        final neededBillOffAmt = baseTaxable - requiredTaxable;
        final billOffPct = l.subBeforeRoundOff > 0
            ? (neededBillOffAmt * 100 / l.subBeforeRoundOff)
            : 0.0;
        _lines[i] = l.copyWith(
          applyBillLevelOff: true,
          billLevelOffPercent: billOffPct,
          clearManualTotal: true,
        );
      }
    });
    _saveDraft();
  }

  void _applyGrandTotalFromInput() {
    if (_lines.isEmpty) return;
    final raw = _grandTotalCtrl.text.replaceAll('=', '').trim();
    final newTotal = double.tryParse(raw);
    if (newTotal == null || newTotal < 0) return;
    _applyGrandTotal(newTotal);
  }

  void _applyBillLessAmount(double lessAmt) {
    if (_lines.isEmpty || !mounted) return;
    final eligibleIndices = <int>[];
    double eligibleSubTotal = 0;
    for (var i = 0; i < _lines.length; i++) {
      if (_lines[i].applyBillLevelOff) {
        eligibleIndices.add(i);
        eligibleSubTotal += _lines[i].subBeforeRoundOff;
      }
    }
    if (eligibleIndices.isEmpty) {
      for (var i = 0; i < _lines.length; i++) {
        eligibleIndices.add(i);
        eligibleSubTotal += _lines[i].subBeforeRoundOff;
      }
    }
    final pct = eligibleSubTotal > 0 ? (lessAmt * 100 / eligibleSubTotal) : 0.0;
    setState(() {
      for (final i in eligibleIndices) {
        _lines[i] = _lines[i].copyWith(
          applyBillLevelOff: true,
          billLevelOffPercent: pct,
          clearManualTotal: true,
        );
      }
    });
    _saveDraft();
  }

  void _resetBillAmounts() {
    if (_lines.isEmpty) return;
    final billOffTotal = _lines.fold<double>(
      0,
      (s, l) => s + l.billLevelOffAmt,
    );
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Row(
          children: [
            Expanded(
              child: Text(
                billOffTotal.abs() >= 0.01
                    ? 'Reset -₹${_fmtNum(billOffTotal)} discount?'
                    : 'Reset bill amount?',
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
                if (!mounted) return;
                setState(() {
                  for (var i = 0; i < _lines.length; i++) {
                    _lines[i] = _lines[i].copyWith(
                      billLevelOffPercent: 0,
                      clearManualTotal: true,
                    );
                  }
                });
                _saveDraft();
              },
              child: const Text(
                'Yes',
                style: TextStyle(
                  color: Color(0xFFFFEA00),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _cleanBillNotes(String raw) {
    return raw
        .split('|')
        .map((s) => s.trim())
        .where((s) {
          final l = s.toLowerCase();
          return s.isNotEmpty &&
              !l.startsWith('address:') &&
              !l.startsWith('state:') &&
              !l.startsWith('gstin:') &&
              !l.startsWith('promise date:');
        })
        .join(' | ');
  }

  Future<void> _openViewSummary() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final employees = ref.read(employeesListProvider).value ?? [];
    final bill = widget.existingBill;
    final billId = (bill?['id'] as String? ?? '').trim();
    final staffMeta = BillStaffMetaStore.get(billId);
    final currentAdmin = ref.read(adminAuthProvider).admin;
    final empNames = {for (final e in employees) e.id: e.fullName};
    final resolvedBillerId = (staffMeta?.billerId?.isNotEmpty == true)
        ? staffMeta!.billerId
        : ((bill?['biller_id'] as String?)?.trim().isNotEmpty == true
              ? (bill!['biller_id'] as String).trim()
              : (_billerId ?? currentAdmin?.id));
    final resolvedBillerName = (staffMeta?.billerName.isNotEmpty == true)
        ? staffMeta!.billerName
        : ((bill?['biller_name'] as String?)?.trim().isNotEmpty == true
              ? (bill!['biller_name'] as String).trim()
              : (empNames[resolvedBillerId ?? ''] ??
                    currentAdmin?.fullName ??
                    ''));
    final resolvedCashierName = (bill?['cashier_name'] as String?)
                ?.trim()
                .isNotEmpty ==
            true
        ? (bill!['cashier_name'] as String).trim()
        : (empNames[_cashierId ?? ''] ?? staffMeta?.cashierName ?? '');
    final rawBillItems = List<Map<String, dynamic>>.from(
      (bill?['bill_items'] as List? ?? const []).map(
        (e) => Map<String, dynamic>.from(e as Map),
      ),
    );
    final enrichedBillItems = rawBillItems.asMap().entries.map((entry) {
      final i = entry.key;
      final it = entry.value;
      final line = i < _lines.length ? _lines[i] : null;
      final smId = (line?.salesmanId?.isNotEmpty == true
              ? line!.salesmanId
              : it['salesman_id'] as String?) ??
          '';
      final hpId = (line?.helperId?.isNotEmpty == true
              ? line!.helperId
              : it['helper_id'] as String?) ??
          '';
      final asmId = (line?.assemblerId?.isNotEmpty == true
              ? line!.assemblerId
              : it['assembler_id'] as String?) ??
          '';
      return <String, dynamic>{
        ...it,
        if (smId.isNotEmpty) 'salesman_id': smId,
        if (hpId.isNotEmpty) 'helper_id': hpId,
        if (asmId.isNotEmpty) 'assembler_id': asmId,
        if ((it['salesman_name'] as String? ?? '').trim().isEmpty &&
            smId.isNotEmpty)
          'salesman_name': empNames[smId] ?? '',
        if ((it['helper_name'] as String? ?? '').trim().isEmpty &&
            hpId.isNotEmpty)
          'helper_name': empNames[hpId] ?? '',
        if ((it['assembler_name'] as String? ?? '').trim().isEmpty &&
            asmId.isNotEmpty)
          'assembler_name': empNames[asmId] ?? '',
      };
    }).toList();
    final previewBill = <String, dynamic>{
      ...?bill,
      if (enrichedBillItems.isNotEmpty) 'bill_items': enrichedBillItems,
      'bill_number': (bill?['bill_number'] as String?) ?? '-',
      'customer_name': _nameCtrl.text.trim(),
      'customer_phone': _phoneCtrl.text.trim(),
      if (resolvedBillerId != null && resolvedBillerId.isNotEmpty)
        'biller_id': resolvedBillerId,
      'biller_name': resolvedBillerName,
      'cashier_name': resolvedCashierName,
    };
    final nav = Navigator.of(context);
    final lead = widget.initialLead;
    final existing = widget.existingBill;
    void switchToEdit() {
      nav.pushReplacement(
        MaterialPageRoute(
          builder: (_) => BillingAdminScreen(
            initialLead: lead,
            existingBill: existing,
            viewOnly: false,
            draftEstimateId: widget.draftEstimateId,
          ),
        ),
      );
    }

    await nav.push(
      MaterialPageRoute(
        builder: (_) => BillSaveSummaryScreen(
          lines: List<DraftBillLine>.from(_lines),
          employees: employees,
          initialPhone: _phoneCtrl.text.trim(),
          initialBuyer: _nameCtrl.text.trim(),
          initialNotes: _cleanBillNotes(
            (bill?['notes'] as String?) ?? _notesCtrl.text,
          ),
          initialBillerId: resolvedBillerId,
          initialCashierId: _cashierId,
          draftKey: (bill?['id'] as String?) ?? _leadId ?? 'view_bill',
          viewOnly: true,
          onRequestEdit: switchToEdit,
          onViewNext: () {
            nav.push(
              MaterialPageRoute(
                builder: (_) => BillCompleteIncentiveScreen(
                  bill: previewBill,
                  incentiveShares: const [],
                  itemCount: _lines.length,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openSaveSummaryAndSave() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one bill item.')),
      );
      return;
    }
    final employees = ref.read(employeesListProvider).value ?? [];
    final currentAdmin = ref.read(adminAuthProvider).admin;
    final existingId = (widget.existingBill?['id'] as String? ?? '').trim();
    final staffMeta = BillStaffMetaStore.get(existingId);
    final savedBillerId = (staffMeta?.billerId?.isNotEmpty == true)
        ? staffMeta!.billerId
        : ((_billerId?.isNotEmpty == true)
              ? _billerId
              : ((widget.existingBill?['biller_id'] as String?)
                            ?.trim()
                            .isNotEmpty ==
                        true
                    ? (widget.existingBill!['biller_id'] as String).trim()
                    : currentAdmin?.id));
    ({
      Map<String, dynamic> bill,
      List<Map<String, dynamic>> shares,
      int itemCount,
    })? savedOutcome;
    final res = await Navigator.of(context).push<BillSaveSummaryResult>(
      MaterialPageRoute(
        builder: (_) => BillSaveSummaryScreen(
          lines: List<DraftBillLine>.from(_lines),
          employees: employees,
          initialPhone: _phoneCtrl.text.trim(),
          initialBuyer: _nameCtrl.text.trim(),
          initialNotes: _cleanBillNotes(
            _notesCtrl.text.trim().isNotEmpty
                ? _notesCtrl.text
                : (widget.existingBill?['notes'] as String? ?? ''),
          ),
          initialBillerId: savedBillerId,
          initialCashierId: _cashierId,
          draftKey:
              existingId.isNotEmpty
                  ? existingId
                  : (_leadId ?? 'quick_bill'),
          onBillLessAmountChanged: _applyBillLessAmount,
          onCompleteSave: (summary) async {
            savedOutcome = await _persistBillFromSummary(summary);
          },
        ),
      ),
    );
    if (!mounted) return;
    final outcome = savedOutcome;
    if (outcome != null) {
      final anotherBill = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => BillCompleteIncentiveScreen(
            bill: outcome.bill,
            incentiveShares: outcome.shares,
            itemCount: outcome.itemCount,
          ),
        ),
      );
      if (anotherBill != true && mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }
    if (res == null) return;
    if (res.buyer.trim().isNotEmpty) _nameCtrl.text = res.buyer.trim();
    if (res.phone.trim().isNotEmpty) _phoneCtrl.text = res.phone.trim();
    _billerId = res.billerId ?? _billerId;
    _cashierId = res.cashierId ?? _cashierId;
    _notesCtrl.text = res.notes.trim();
    _saveDraft();
    await _saveBill(summary: res);
  }

  Future<
    ({
      Map<String, dynamic> bill,
      List<Map<String, dynamic>> shares,
      int itemCount,
    })
  >
  _persistBillFromSummary(BillSaveSummaryResult summary) async {
    final leads = ref.read(leadsListProvider).value ?? [];
    final selectedLead =
        leads.where((x) => x.id == _leadId).firstOrNull ?? widget.initialLead;
    final hasEmptyLeadName =
        selectedLead != null && selectedLead.customerName.trim().isEmpty;
    final effectiveName = summary.buyer.trim().isNotEmpty
        ? summary.buyer.trim()
        : _nameCtrl.text.trim();
    final effectivePhone = summary.phone.trim().isNotEmpty
        ? summary.phone.trim()
        : (_phoneCtrl.text.trim().isNotEmpty
              ? _phoneCtrl.text.trim()
              : (selectedLead?.customerPhone.trim() ?? ''));
    final linesToSave = List<DraftBillLine>.from(_lines);
    final paymentsToSave = <({String method, double amount, String ref})>[
      if (summary.cashAmount > 0)
        (method: 'cash', amount: summary.cashAmount, ref: ''),
      if (summary.upiAmount > 0)
        (method: 'upi', amount: summary.upiAmount, ref: ''),
      if (summary.bankAmount > 0)
        (method: 'bank_transfer', amount: summary.bankAmount, ref: ''),
    ];
    final extraNotes = [
      if (summary.notes.trim().isNotEmpty) summary.notes.trim(),
      if (summary.notes.trim().isEmpty && _notesCtrl.text.trim().isNotEmpty)
        _notesCtrl.text.trim(),
      if (summary.address.isNotEmpty) 'Address: ${summary.address}',
      if (summary.state.isNotEmpty && summary.state != '0')
        'State: ${summary.state}',
      if (summary.gstin.isNotEmpty) 'GSTIN: ${summary.gstin}',
      if (summary.promiseDate.isNotEmpty &&
          summary.promiseDate.toLowerCase() != 'nil')
        'Promise Date: ${summary.promiseDate}',
    ].join(' | ');
    final leadReq = (selectedLead?.requirement ?? '').trim();
    final isReqAsName =
        hasEmptyLeadName &&
        leadReq.isNotEmpty &&
        effectiveName.toLowerCase() == leadReq.toLowerCase();
    final resolvedName = (effectiveName.isEmpty || isReqAsName)
        ? 'Walk-in'
        : effectiveName;
    final resolvedCashierId = summary.cashierId ?? _cashierId;
    final resolvedBillerId = summary.billerId ?? _billerId;
    final savedLeadId = (_leadId != null && _leadId!.trim().isNotEmpty)
        ? _leadId!.trim()
        : null;
    final rawExistingId = (widget.existingBill?['id'] as String?)?.trim();
    final cleanExistingId =
        (rawExistingId != null && rawExistingId.isNotEmpty)
        ? rawExistingId
        : null;

    final employees = ref.read(employeesListProvider).value ?? const [];
    final empNames = {for (final e in employees) e.id: e.fullName};
    final teams = ref.read(teamsListProvider).value ?? const [];
    final selectedTeamObj = teams.where((t) => t.id == _teamId).firstOrNull;
    final rawTotal = linesToSave.fold<double>(
      0,
      (s, l) => s + l.lineFinalAmount,
    );
    final previewFinalAmt = _roundOff ? rawTotal.roundToDouble() : rawTotal;
    final previewTaxable = linesToSave.fold<double>(
      0,
      (s, l) => s + l.taxableValue,
    );
    final previewGst = linesToSave.fold<double>(0, (s, l) => s + l.gstAmount);
    final previewPaid = paymentsToSave.fold<double>(0, (s, p) => s + p.amount);
    final previewDiscount = linesToSave.fold<double>(
      0,
      (s, l) => s + l.lessTotal,
    );
    final rmName = empNames[_rmId ?? ''] ?? (selectedLead?.rmName ?? '');
    final recName =
        empNames[_recId ?? ''] ?? (selectedLead?.receptionistName ?? '');
    final consName =
        empNames[_consId ?? ''] ?? (selectedLead?.consultantName ?? '');
    final billerName =
        empNames[resolvedBillerId ?? ''] ??
        ref.read(adminAuthProvider).admin?.fullName ??
        empNames[_salesId ?? _rmId ?? ''] ??
        '';
    final cashierName = empNames[resolvedCashierId ?? ''] ?? '';
    final teamName = selectedTeamObj?.name ?? (selectedLead?.teamName ?? '');
    final inchargeName =
        empNames[selectedTeamObj?.leaderId ??
            selectedLead?.teamLeaderId ??
            ''] ??
        (selectedLead?.teamLeaderName ?? '');
    final versionItems = linesToSave
        .map(
          (line) => <String, dynamic>{
            'item_name': line.variant.itemName,
            'variant_name': line.variant.variantName,
            'hsn_code': line.variant.hsnCode,
            'unit': line.unit.toUpperCase(),
            'quantity': line.effectiveQty,
            'piece_count': line.effectivePieces,
            'weight_grams': line.weightGrams,
            'unit_price': line.effectiveRate,
            'discount_amount': line.lessTotal,
            'value_addition_amount':
                (line.va1Amt * line.effectiveQty) + line.va2Amt,
            'taxable_amount': line.taxableValue,
            'gst_percent': line.variant.gstPercent,
            'gst_amount': line.gstAmount,
            'final_amount': line.lineFinalAmount,
            'salesman_id': line.salesmanId,
            'helper_id': line.helperId,
            'assembler_id': line.assemblerId,
            'salesman_name': empNames[line.salesmanId ?? ''] ?? '',
            'helper_name': empNames[line.helperId ?? ''] ?? '',
            'assembler_name': empNames[line.assemblerId ?? ''] ?? '',
            'gross_amount': line.totalBeforeLess,
            'discount_percent': line.less1Percent + line.less2Percent,
            'value_addition_percent': line.va1Percent + line.va2Percent,
            'less1_percent': line.less1Percent,
            'less1_amount': line.less1Amt * line.effectiveQty,
            'after_less1_total': line.afterLess1 * line.effectiveQty,
            'less2_percent': line.less2Percent,
            'less2_amount': line.less2Amt * line.effectiveQty,
            'va1_percent': line.va1Percent,
            'va1_amount': line.va1Amt * line.effectiveQty,
            'after_va1': line.afterVa1,
            'va2_percent': line.va2Percent,
            'va2_per_piece': line.va2PerPiece,
            'va2_flat_amount': line.va2FlatAmount,
            'va2_amount': line.va2Amt,
            'round_off_percent': line.roundOffPercent,
            'round_off_rupees': line.roundOffRupees,
            'round_off_total':
                line.roundOffRupees +
                (line.applyBillLevelOff ? line.billLevelOffAmt : 0.0),
            'bill_level_off_percent': line.billLevelOffPercent,
            'apply_bill_level_off': line.applyBillLevelOff,
            'manual_total_override': line.manualTotalOverride,
            'is_discount_mode':
                line.less1Percent > 0 || line.less2Percent > 0,
            'row_gross_total':
                (line.less1Percent > 0 || line.less2Percent > 0)
                ? line.totalBeforeLess
                : (line.totalBeforeLess +
                      (line.va1Amt * line.effectiveQty) +
                      line.va2Amt),
            'net_delta':
                line.taxableValue -
                ((line.less1Percent > 0 || line.less2Percent > 0)
                    ? line.totalBeforeLess
                    : (line.totalBeforeLess +
                          (line.va1Amt * line.effectiveQty) +
                          line.va2Amt)),
            if (line.note.trim().isNotEmpty) 'note': line.note.trim(),
          },
        )
        .toList();

    // Await save BEFORE clearing cart, customer details, or drafts.
    final Map<String, dynamic> saved;
    try {
      saved = await ref
          .read(billingRepositoryProvider)
          .createBill(
            existingBillId: cleanExistingId,
            customerName: resolvedName,
            customerPhone: effectivePhone,
            leadId: savedLeadId,
            rmId: _rmId,
            receptionistId: _recId,
            consultantId: _consId,
            billerId: resolvedBillerId,
            billerName: billerName,
            cashierId: resolvedCashierId,
            lines: linesToSave,
            roundToNearestRupee: _roundOff,
            payments: paymentsToSave,
            notes: extraNotes,
          );
    } catch (e, st) {
      debugPrint('FAILED TO SAVE BILL: $e\n$st');
      rethrow;
    }

    final savedBillId = saved['id'] as String? ?? '';
    if (savedBillId.isNotEmpty) {
      await BillVersionStore.recordVersion(
        billId: savedBillId,
        amount:
            (saved['final_amount'] as num?)?.toDouble() ?? previewFinalAmt,
        qty: linesToSave.fold<double>(0, (s, l) => s + l.effectivePieces),
        userName: ref.read(adminAuthProvider).admin?.fullName ?? billerName,
        billerName: billerName,
        cashierName: cashierName,
        items: versionItems,
      );
    }
    ref.invalidate(billsListProvider);
    ref.invalidate(inventoryListProvider);
    ref.invalidate(inventoryTxProvider);
    ref.invalidate(variantsListProvider);
    ref.invalidate(incentiveTxListProvider);
    ref.invalidate(paymentsListProvider);
    ref.invalidate(leadsListProvider);

    // Clear draft & cart only after save has succeeded.
    await _QuickBillDraftStore.clearByEstimateId(_estimateId);
    _QuickBillDraftStore.clear(savedLeadId);
    if (mounted) {
      setState(() {
        _estimateId = _newScopedId('est');
        _cartId = _newScopedId('cart');
        _nameCtrl.clear();
        _phoneCtrl.clear();
        _payAmtCtrl.clear();
        _payRefCtrl.clear();
        _notesCtrl.clear();
        _leadId = null;
        _billerId = null;
        _lines.clear();
      });
    }

    final mergedBill = <String, dynamic>{
      'lead_number': selectedLead?.leadNumber ?? '',
      'customer_name': resolvedName,
      'customer_phone': effectivePhone,
      'address': summary.address,
      'state': summary.state,
      'gstin': summary.gstin,
      'promise_date': summary.promiseDate,
      'cash_amount': summary.cashAmount,
      'upi_amount': summary.upiAmount,
      'bank_amount': summary.bankAmount,
      'card_amount': 0.0,
      'rm_name': rmName,
      'receptionist_name': recName,
      'consultant_name': consName,
      'biller_name': billerName,
      'cashier_name': cashierName,
      'team_name': teamName,
      'incharge_name': inchargeName,
      'total_discount': previewDiscount,
      'notes': extraNotes,
      'taxable_amount': previewTaxable,
      'gst_amount': previewGst,
      'round_off': previewFinalAmt - rawTotal,
      'final_amount': previewFinalAmt,
      'paid_amount': previewPaid,
      ...saved,
    };
    final savedShares = List<Map<String, dynamic>>.from(
      saved['incentive_shares'] as List? ?? const [],
    );
    return (
      bill: mergedBill,
      shares: savedShares,
      itemCount: linesToSave.length,
    );
  }

  Future<void> _saveBill({BillSaveSummaryResult? summary}) async {
    final leads = ref.read(leadsListProvider).value ?? [];
    final selectedLead =
        leads.where((x) => x.id == _leadId).firstOrNull ?? widget.initialLead;
    final hasEmptyLeadName =
        selectedLead != null && selectedLead.customerName.trim().isEmpty;

    final effectiveName = (summary?.buyer.isNotEmpty == true)
        ? summary!.buyer
        : _nameCtrl.text.trim();
    final effectivePhone = (summary?.phone.isNotEmpty == true)
        ? summary!.phone
        : (_phoneCtrl.text.trim().isNotEmpty
              ? _phoneCtrl.text.trim()
              : (selectedLead?.customerPhone.trim() ?? ''));

    if (!hasEmptyLeadName &&
        summary == null &&
        (effectiveName.isEmpty || effectivePhone.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Customer name and phone are required.')),
      );
      return;
    }
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one bill item.')),
      );
      return;
    }

    final linesToSave = List<DraftBillLine>.from(_lines);

    final List<({String method, double amount, String ref})> paymentsToSave;
    if (summary != null) {
      paymentsToSave = [
        if (summary.cashAmount > 0)
          (method: 'cash', amount: summary.cashAmount, ref: ''),
        if (summary.upiAmount > 0)
          (method: 'upi', amount: summary.upiAmount, ref: ''),
        if (summary.bankAmount > 0)
          (method: 'bank_transfer', amount: summary.bankAmount, ref: ''),
      ];
    } else {
      final totalAmt = linesToSave.fold<double>(
        0,
        (s, l) => s + l.lineFinalAmount,
      );
      final finalAmount = _roundOff ? totalAmt.roundToDouble() : totalAmt;
      final rawAmt = _payAmtCtrl.text.trim();
      final paidAmt = rawAmt.isEmpty
          ? finalAmount
          : (double.tryParse(rawAmt) ?? 0);
      paymentsToSave = paidAmt > 0
          ? [(method: _payMethod, amount: paidAmt, ref: _payRefCtrl.text)]
          : [];
    }

    final extraNotes = [
      if (_notesCtrl.text.trim().isNotEmpty) _notesCtrl.text.trim(),
      if (summary != null &&
          summary.notes.isNotEmpty &&
          summary.notes.trim() != _notesCtrl.text.trim())
        summary.notes,
      if (summary != null && summary.address.isNotEmpty)
        'Address: ${summary.address}',
      if (summary != null && summary.state.isNotEmpty && summary.state != '0')
        'State: ${summary.state}',
      if (summary != null && summary.gstin.isNotEmpty)
        'GSTIN: ${summary.gstin}',
      if (summary != null &&
          summary.promiseDate.isNotEmpty &&
          summary.promiseDate.toLowerCase() != 'nil')
        'Promise Date: ${summary.promiseDate}',
    ].join(' | ');

    final leadReq = (selectedLead?.requirement ?? '').trim();
    final isReqAsName =
        hasEmptyLeadName &&
        leadReq.isNotEmpty &&
        effectiveName.toLowerCase() == leadReq.toLowerCase();
    final resolvedName = (effectiveName.isEmpty || isReqAsName)
        ? 'Walk-in'
        : effectiveName;
    final resolvedCashierId = summary?.cashierId ?? _cashierId;
    final resolvedBillerId = summary?.billerId ?? _billerId;

    if (summary?.isComplete == true) {
      final savedItemCount = linesToSave.length;
    final savedLeadId = (_leadId != null && _leadId!.trim().isNotEmpty)
        ? _leadId!.trim()
        : null;
    final rawExistingId = (widget.existingBill?['id'] as String?)?.trim();
    final cleanExistingId =
        (rawExistingId != null && rawExistingId.isNotEmpty)
        ? rawExistingId
        : null;
      final rawTotal = linesToSave.fold<double>(
        0,
        (s, l) => s + l.lineFinalAmount,
      );
      final previewFinalAmt = _roundOff ? rawTotal.roundToDouble() : rawTotal;

      // Compute instant preview incentive shares from cached rules & employees
      final employees = ref.read(employeesListProvider).value ?? const [];
      final empNames = {for (final e in employees) e.id: e.fullName};
      final rawRules = ref.read(incentiveSettingsProvider).value ?? const [];
      final rules = rawRules
          .where((r) => (r['is_active'] as bool? ?? true))
          .map(
            (r) => IncentiveRuleInput(
              roleCode: r['role_code'] as String? ?? '',
              roleName: r['role_name'] as String? ?? '',
              itemId: r['item_id'] as String?,
              percentage: (r['percentage'] as num?)?.toDouble() ?? 0,
              perPieceAmount: (r['per_piece_amount'] as num?)?.toDouble() ?? 0,
              incentiveBase: r['incentive_base'] as String? ?? 'variant_pool',
              isActive: r['is_active'] as bool? ?? true,
            ),
          )
          .toList();

      final teams = ref.read(teamsListProvider).value ?? const [];
      final selectedTeamObj = teams.where((t) => t.id == _teamId).firstOrNull;
      final previewShares = <Map<String, dynamic>>[];
      for (final line in linesToSave) {
        final incentivePool = line.effectiveIncentivePool;
        final assigned = <String, ({String id, String name})>{};
        void addRole(String code, String? id) {
          if (id != null && empNames.containsKey(id)) {
            assigned[code] = (id: id, name: empNames[id]!);
          }
        }

        addRole('rm', _rmId);
        addRole('receptionist', _recId);
        addRole('consultant', _consId);
        addRole('cashier', resolvedCashierId);
        addRole('biller', resolvedBillerId);
        addRole('salesman', line.salesmanId);
        addRole('helper', line.helperId);
        addRole('assembler', line.assemblerId);
        final lineTeam = teams
            .where((t) => t.id == (line.teamId ?? _teamId))
            .firstOrNull;
        if (lineTeam != null) {
          assigned['team'] = (
            id: lineTeam.leaderId ?? lineTeam.id,
            name: lineTeam.name,
          );
          if (lineTeam.leaderId != null) {
            addRole('incharge', lineTeam.leaderId);
          }
        } else if (selectedLead?.teamLeaderId != null) {
          addRole('incharge', selectedLead!.teamLeaderId);
        }

        final shares = AdminIncentiveCalculator.distributeForBillItem(
          rules: rules,
          assignedByRole: assigned,
          itemId: line.variant.itemId,
          quantity: line.effectivePieces,
          incentivePool: incentivePool,
          taxableAmount: line.taxableValue,
          finalAmount: line.lineFinalAmount,
        );
        for (final s in shares) {
          previewShares.add({
            'item_name': line.variant.itemName,
            'employee_name': s.employeeName,
            'role_code': s.roleCode,
            'role_name': s.roleName,
            'quantity': line.effectivePieces,
            'piece_count': line.effectivePieces,
            'percentage_applied': s.percentageApplied,
            'amount': s.amount,
          });
        }
      }

      final previewTaxable = linesToSave.fold<double>(
        0,
        (s, l) => s + l.taxableValue,
      );
      final previewGst = linesToSave.fold<double>(0, (s, l) => s + l.gstAmount);
      final previewPaid = paymentsToSave.fold<double>(
        0,
        (s, p) => s + p.amount,
      );
      final previewItems = linesToSave
          .map(
            (line) => <String, dynamic>{
              'item_name': line.variant.itemName,
              'variant_name': line.variant.variantName,
              'hsn_code': line.variant.hsnCode,
              'unit': line.unit.toUpperCase(),
              'quantity': line.effectiveQty,
              'piece_count': line.effectivePieces,
              'weight_grams': line.weightGrams,
              'unit_price': line.effectiveRate,
              'discount_amount': line.lessTotal,
              'value_addition_amount':
                  (line.va1Amt * line.effectiveQty) + line.va2Amt,
              'taxable_amount': line.taxableValue,
              'gst_percent': line.variant.gstPercent,
              'gst_amount': line.gstAmount,
              'final_amount': line.lineFinalAmount,
              'salesman_id': line.salesmanId,
              'helper_id': line.helperId,
              'assembler_id': line.assemblerId,
              'salesman_name': empNames[line.salesmanId ?? ''] ?? '',
              'helper_name': empNames[line.helperId ?? ''] ?? '',
              'assembler_name': empNames[line.assemblerId ?? ''] ?? '',
              'gross_amount': line.totalBeforeLess,
              'discount_percent': line.less1Percent + line.less2Percent,
              'value_addition_percent': line.va1Percent + line.va2Percent,
              'less1_percent': line.less1Percent,
              'less1_amount': line.less1Amt * line.effectiveQty,
              'after_less1_total': line.afterLess1 * line.effectiveQty,
              'less2_percent': line.less2Percent,
              'less2_amount': line.less2Amt * line.effectiveQty,
              'va1_percent': line.va1Percent,
              'va1_amount': line.va1Amt * line.effectiveQty,
              'after_va1': line.afterVa1,
              'va2_percent': line.va2Percent,
              'va2_per_piece': line.va2PerPiece,
              'va2_flat_amount': line.va2FlatAmount,
              'va2_amount': line.va2Amt,
              'round_off_percent': line.roundOffPercent,
              'round_off_rupees': line.roundOffRupees,
              'round_off_total':
                  line.roundOffRupees +
                  (line.applyBillLevelOff ? line.billLevelOffAmt : 0.0),
              'bill_level_off_percent': line.billLevelOffPercent,
              'apply_bill_level_off': line.applyBillLevelOff,
              'manual_total_override': line.manualTotalOverride,
              'is_discount_mode':
                  line.less1Percent > 0 || line.less2Percent > 0,
              'row_gross_total': (line.less1Percent > 0 || line.less2Percent > 0)
                  ? line.totalBeforeLess
                  : (line.totalBeforeLess +
                        (line.va1Amt * line.effectiveQty) +
                        line.va2Amt),
              'net_delta':
                  line.taxableValue -
                  ((line.less1Percent > 0 || line.less2Percent > 0)
                      ? line.totalBeforeLess
                      : (line.totalBeforeLess +
                            (line.va1Amt * line.effectiveQty) +
                            line.va2Amt)),
              if (line.note.trim().isNotEmpty) 'note': line.note.trim(),
            },
          )
          .toList();

      final previewDiscount = linesToSave.fold<double>(
        0,
        (s, l) => s + l.lessTotal,
      );
      final rmName = empNames[_rmId ?? ''] ?? (selectedLead?.rmName ?? '');
      final recName =
          empNames[_recId ?? ''] ?? (selectedLead?.receptionistName ?? '');
      final consName =
          empNames[_consId ?? ''] ?? (selectedLead?.consultantName ?? '');
      final billerName =
          empNames[resolvedBillerId ?? ''] ??
          ref.read(adminAuthProvider).admin?.fullName ??
          empNames[_salesId ?? _rmId ?? ''] ??
          '';
      final cashierName = empNames[resolvedCashierId ?? ''] ?? '';
      final teamName = selectedTeamObj?.name ?? (selectedLead?.teamName ?? '');
      final inchargeName =
          empNames[selectedTeamObj?.leaderId ??
              selectedLead?.teamLeaderId ??
              ''] ??
          (selectedLead?.teamLeaderName ?? '');

      final previewBill = <String, dynamic>{
        'bill_number':
            (widget.existingBill?['bill_number'] as String?) ?? 'SAVING...',
        'lead_number': selectedLead?.leadNumber ?? '',
        'customer_name': resolvedName,
        'customer_phone': effectivePhone,
        'address': summary?.address ?? '',
        'state': summary?.state ?? '',
        'gstin': summary?.gstin ?? '',
        'promise_date': summary?.promiseDate ?? '',
        'cash_amount': summary?.cashAmount ?? previewPaid,
        'upi_amount': summary?.upiAmount ?? 0.0,
        'bank_amount': summary?.bankAmount ?? 0.0,
        'card_amount': 0.0,
        'rm_name': rmName,
        'receptionist_name': recName,
        'consultant_name': consName,
        'biller_name': billerName,
        'cashier_name': cashierName,
        'team_name': teamName,
        'incharge_name': inchargeName,
        'total_discount': previewDiscount,
        'notes': extraNotes,
        'taxable_amount': previewTaxable,
        'gst_amount': previewGst,
        'round_off': previewFinalAmt - rawTotal,
        'final_amount': previewFinalAmt,
        'paid_amount': previewPaid,
        'bill_items': previewItems,
      };

      final saveFuture = ref
          .read(billingRepositoryProvider)
          .createBill(
            existingBillId: cleanExistingId,
            customerName: resolvedName,
            customerPhone: effectivePhone,
            leadId: savedLeadId,
            rmId: _rmId,
            receptionistId: _recId,
            consultantId: _consId,
            billerId: resolvedBillerId,
            billerName: billerName,
            cashierId: resolvedCashierId,
            lines: linesToSave,
            roundToNearestRupee: _roundOff,
            payments: paymentsToSave,
            notes: extraNotes,
          )
          .then((saved) async {
            final billId = saved['id'] as String? ?? '';
            if (billId.isNotEmpty) {
              await BillVersionStore.recordVersion(
                billId: billId,
                amount:
                    (saved['final_amount'] as num?)?.toDouble() ??
                    previewFinalAmt,
                qty: linesToSave.fold<double>(
                  0,
                  (s, l) => s + l.effectivePieces,
                ),
                userName:
                    ref.read(adminAuthProvider).admin?.fullName ?? billerName,
                billerName: billerName,
                cashierName: cashierName,
                items: previewItems,
              );
            }
            ref.invalidate(billsListProvider);
            ref.invalidate(inventoryListProvider);
            ref.invalidate(inventoryTxProvider);
            ref.invalidate(variantsListProvider);
            ref.invalidate(incentiveTxListProvider);
            ref.invalidate(paymentsListProvider);
            ref.invalidate(leadsListProvider);
            return saved;
          });

      _QuickBillDraftStore.clearByEstimateId(_estimateId);
      _QuickBillDraftStore.clear(savedLeadId);
      setState(() {
        _estimateId = _newScopedId('est');
        _cartId = _newScopedId('cart');
        _nameCtrl.clear();
        _phoneCtrl.clear();
        _payAmtCtrl.clear();
        _payRefCtrl.clear();
        _notesCtrl.clear();
        _leadId = null;
        _lines.clear();
      });

      final anotherBill = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => BillCompleteIncentiveScreen(
            bill: previewBill,
            incentiveShares: previewShares,
            itemCount: savedItemCount,
            saveFuture: saveFuture,
          ),
        ),
      );
      if (anotherBill != true && mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }

    setState(() => _saving = true);
    try {
      final employees = ref.read(employeesListProvider).value ?? const [];
      final empNames = {for (final e in employees) e.id: e.fullName};
      final adminName = ref.read(adminAuthProvider).admin?.fullName ?? '';
      final savedBillerName =
          empNames[resolvedBillerId ?? ''] ??
          (adminName.isNotEmpty
              ? adminName
              : (empNames[_salesId ?? _rmId ?? ''] ?? ''));
      final saved = await ref
          .read(billingRepositoryProvider)
          .createBill(
            existingBillId:
                ((widget.existingBill?['id'] as String?)?.trim().isNotEmpty ==
                    true)
                ? (widget.existingBill!['id'] as String).trim()
                : null,
            customerName: resolvedName,
            customerPhone: effectivePhone,
            leadId: _leadId,
            rmId: _rmId,
            receptionistId: _recId,
            consultantId: _consId,
            billerId: resolvedBillerId,
            billerName: savedBillerName,
            cashierId: resolvedCashierId,
            lines: linesToSave,
            roundToNearestRupee: _roundOff,
            payments: paymentsToSave,
            notes: extraNotes,
          );
      final savedId = saved['id'] as String? ?? '';
      if (savedId.isNotEmpty) {
        await BillVersionStore.recordVersion(
          billId: savedId,
          amount: (saved['final_amount'] as num?)?.toDouble() ?? 0,
          qty: linesToSave.fold<double>(0, (s, l) => s + l.effectivePieces),
          userName: adminName,
          billerName: savedBillerName,
          cashierName: empNames[resolvedCashierId ?? ''] ?? '',
          items: linesToSave
              .map(
                (l) => {
                  'item_name': l.variant.itemName,
                  'unit_price': l.effectiveRate,
                  'quantity': l.effectivePieces,
                  'unit': l.unit.toUpperCase(),
                  'total_amount': l.lineFinalAmount,
                },
              )
              .toList(),
        );
      }
      final savedLeadId = (_leadId != null && _leadId!.trim().isNotEmpty)
          ? _leadId!.trim()
          : null;
      _QuickBillDraftStore.clearByEstimateId(_estimateId);
      _QuickBillDraftStore.clear(savedLeadId);
      setState(() {
        _estimateId = _newScopedId('est');
        _cartId = _newScopedId('cart');
        _nameCtrl.clear();
        _phoneCtrl.clear();
        _payAmtCtrl.clear();
        _payRefCtrl.clear();
        _notesCtrl.clear();
        _leadId = null;
        _lines.clear();
      });
      ref.invalidate(billsListProvider);
      ref.invalidate(inventoryListProvider);
      ref.invalidate(inventoryTxProvider);
      ref.invalidate(variantsListProvider);
      ref.invalidate(incentiveTxListProvider);
      ref.invalidate(paymentsListProvider);
      ref.invalidate(leadsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.existingBill != null
                  ? 'Bill updated & saved!'
                  : 'Bill saved, stock updated & incentives calculated!',
            ),
          ),
        );
        if (widget.existingBill != null && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final leads = ref.watch(leadsListProvider).value ?? [];
    final rawCategories = ref.watch(categoriesListProvider).value ?? [];
    final catOrderIndex = <String, int>{
      for (var i = 0; i < _categoryOrder.length; i++) _categoryOrder[i]: i,
    };
    final categories = [...rawCategories]
      ..sort((a, b) {
        final activeCmp = (b.isActive ? 1 : 0).compareTo(a.isActive ? 1 : 0);
        if (activeCmp != 0) return activeCmp;
        final ia = catOrderIndex[a.id] ?? 100000;
        final ib = catOrderIndex[b.id] ?? 100000;
        if (ia != ib) return ia.compareTo(ib);
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    final items = ref.watch(itemsListProvider).value ?? [];
    final variants = ref.watch(variantsListProvider).value ?? [];
    final employees = ref.watch(employeesListProvider).value ?? [];
    final rates = ref.watch(ratesListProvider).value ?? [];
    ref.watch(incentiveSettingsProvider);
    ref.watch(teamsListProvider);

    // Ensure valid category & item selections for quick picker
    final activeCategoryId = categories.any((c) => c.id == _selectedCategoryId)
        ? _selectedCategoryId
        : (categories.isNotEmpty ? categories.first.id : null);

    final filteredItems = activeCategoryId == null
        ? items
        : items.where((i) => i.categoryId == activeCategoryId).toList();

    final activeItemId = filteredItems.any((i) => i.id == _selectedItemId)
        ? _selectedItemId
        : (filteredItems.isNotEmpty ? filteredItems.first.id : null);

    final filteredVariants = activeItemId == null
        ? <VariantModel>[]
        : (variants
              .where((v) => v.itemId == activeItemId && v.isActive)
              .toList()
            ..sort((a, b) => a.rate.compareTo(b.rate)));

    final selectedLead =
        leads.where((x) => x.id == _leadId).firstOrNull ?? widget.initialLead;

    // Totals (match per-row AMT & +/- columns)
    final totalRowGross = _lines.fold<double>(0, (s, l) {
      final isDiscountMode = l.less1Percent > 0 || l.less2Percent > 0;
      final totalWithVa =
          l.totalBeforeLess + (l.va1Amt * l.effectiveQty) + l.va2Amt;
      return s + (isDiscountMode ? l.totalBeforeLess : totalWithVa);
    });
    final totalNetDelta = _lines.fold<double>(0, (s, l) {
      final isDiscountMode = l.less1Percent > 0 || l.less2Percent > 0;
      final totalWithVa =
          l.totalBeforeLess + (l.va1Amt * l.effectiveQty) + l.va2Amt;
      final rowGross = isDiscountMode ? l.totalBeforeLess : totalWithVa;
      return s + (l.taxableValue - rowGross);
    });
    final totalDeltaText = totalNetDelta >= 0
        ? '+${totalNetDelta.toStringAsFixed(0)}'
        : '-${totalNetDelta.abs().toStringAsFixed(0)}';
    final totalSum = _lines.fold<double>(0, (s, l) => s + l.taxableValue);
    final totalGst = _lines.fold<double>(0, (s, l) => s + l.gstAmount);
    final grandTotal = _lines.fold<double>(0, (s, l) => s + l.lineFinalAmount);
    double pcOnlyCount = 0;
    double gramItemPcs = 0;
    double totalGrams = 0;
    for (final l in _lines) {
      final isGramLine = l.isGramUnit || l.weightGrams > 0;
      if (isGramLine) {
        gramItemPcs += l.effectivePieces;
        totalGrams += l.weightGrams > 0 ? l.weightGrams : l.effectiveQty;
      } else {
        pcOnlyCount += l.effectivePieces;
      }
    }
    final totalPcs = pcOnlyCount + gramItemPcs;
    final String qtySummaryText;
    if (pcOnlyCount > 0 && gramItemPcs > 0) {
      qtySummaryText =
          '${_fmtNum(pcOnlyCount)} pc +${_fmtNum(gramItemPcs)} pc (${_fmtNum(totalGrams)}gr)= ${_fmtNum(totalPcs)} pc';
    } else if (gramItemPcs > 0) {
      qtySummaryText = '${_fmtNum(gramItemPcs)} pc (${_fmtNum(totalGrams)}gr)';
    } else {
      qtySummaryText = '${_fmtNum(totalPcs)} pc';
    }
    if (!_grandTotalFocus.hasFocus) {
      final formatted = grandTotal.round().toString();
      if (_grandTotalCtrl.text != formatted) {
        _grandTotalCtrl.text = formatted;
      }
    }

    return Column(
      children: [
        // Header: "Bill" + Checkout button
        Container(
          color: AdminColors.surface,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Column(
            children: [
              const SizedBox(height: 4),

              // Inline Menu + Lead Selector Pill + Delete/Back icons
              Row(
                children: [
                  if (widget.showInlineHeaderIcons) ...[
                    const AdminDrawerMenuButton(),
                    const SizedBox(width: 2),
                  ],
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AdminColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AdminColors.border),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: Builder(
                          builder: (_) {
                            final empMap = {
                              for (final e in employees) e.id: e.fullName,
                            };
                            String? resolveRoleName(String? name, String? id) {
                              final n = (name ?? '').trim();
                              if (n.isNotEmpty) return n;
                              if (id != null) {
                                final e = (empMap[id] ?? '').trim();
                                if (e.isNotEmpty) return e;
                              }
                              return null;
                            }

                            List<InlineSpan> shortRoleSpans(
                              LeadModel l, {
                              bool includeTeam = false,
                              bool includeRm = false,
                            }) {
                              final spans = <InlineSpan>[];
                              void addSpan(String heading, String value) {
                                if (spans.isNotEmpty) {
                                  spans.add(
                                    const TextSpan(
                                      text: ' • ',
                                      style: TextStyle(color: Colors.black54),
                                    ),
                                  );
                                }
                                spans.add(
                                  TextSpan(
                                    text: '$heading: ',
                                    style: const TextStyle(
                                      color: AdminColors.goldDark,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                                spans.add(
                                  TextSpan(
                                    text: value,
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              }

                              if (includeTeam) {
                                final t = (l.teamName ?? '').trim();
                                if (t.isNotEmpty) addSpan('Team', t);
                              }
                              void addRole(
                                String shortLabel,
                                String? name,
                                String? id,
                              ) {
                                final resolved = resolveRoleName(name, id);
                                if (resolved != null) {
                                  addSpan(shortLabel, resolved);
                                }
                              }

                              if (includeRm) {
                                addRole('RM', l.rmName, l.rmId);
                              }
                              addRole(
                                'RC',
                                l.receptionistName,
                                l.receptionistId,
                              );
                              addRole('IN', l.teamLeaderName, l.teamLeaderId);
                              addRole('CO', l.consultantName, l.consultantId);
                              addRole('SM', l.salesmanName, l.salesmanId);
                              addRole('HP', null, l.helperId);
                              return spans;
                            }

                            Widget selectedLeadView(LeadModel? l) {
                              if (l == null) {
                                return const Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Unassigned',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                );
                              }
                              final label = l.customerName.trim().isEmpty
                                  ? l.requirement
                                  : l.customerName;
                              final rmName = resolveRoleName(l.rmName, l.rmId);
                              final spans = shortRoleSpans(l);
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text:
                                                '${l.leadNumber} · $label  ${AppFormat.time(l.leadDate)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AdminColors.charcoal,
                                            ),
                                          ),
                                          if (rmName != null) ...[
                                            const TextSpan(
                                              text: '  •  RM: ',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: AdminColors.goldDark,
                                              ),
                                            ),
                                            TextSpan(
                                              text: rmName,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (spans.isNotEmpty)
                                      Text.rich(
                                        TextSpan(children: spans),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                  ],
                                ),
                              );
                            }

                            return DropdownButton<String?>(
                              value: leads.any((x) => x.id == _leadId)
                                  ? _leadId
                                  : null,
                              isExpanded: true,
                              itemHeight: null,
                              selectedItemBuilder: (_) => [
                                selectedLeadView(null),
                                ...leads.map(selectedLeadView),
                              ],
                              hint: Row(
                                children: [
                                  const Icon(
                                    Icons.person_outline_rounded,
                                    size: 18,
                                    color: AdminColors.charcoal,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: selectedLeadView(selectedLead),
                                  ),
                                ],
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('Unassigned'),
                                ),
                                ...leads.map((l) {
                                  final label = l.customerName.trim().isEmpty
                                      ? l.requirement
                                      : l.customerName;
                                  final spans = shortRoleSpans(
                                    l,
                                    includeRm: true,
                                  );

                                  return DropdownMenuItem<String?>(
                                    value: l.id,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Padding(
                                            padding: EdgeInsets.only(top: 2),
                                            child: Icon(
                                              Icons.person_outline_rounded,
                                              size: 16,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${l.leadNumber} · $label',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                if (spans.isNotEmpty)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          top: 2,
                                                        ),
                                                    child: Text.rich(
                                                      TextSpan(children: spans),
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            AppFormat.time(l.leadDate),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                              onChanged: (id) {
                                _saveDraft();
                                setState(() {
                                  if (!_restoreDraftFor(id)) {
                                    if (id == null) {
                                      _leadId = null;
                                      _nameCtrl.clear();
                                      _phoneCtrl.clear();
                                      _notesCtrl.clear();
                                      _payAmtCtrl.clear();
                                      _payRefCtrl.clear();
                                      _lines.clear();
                                    } else {
                                      final l = leads
                                          .where((x) => x.id == id)
                                          .firstOrNull;
                                      if (l != null) _applyLead(l);
                                    }
                                  }
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  if (widget.showInlineHeaderIcons) ...[
                    if (widget.onDeleteBill != null)
                      IconButton(
                        tooltip: 'Delete Bill',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AdminColors.danger,
                        ),
                        onPressed: widget.onDeleteBill,
                      ),
                    IconButton(
                      tooltip: 'Back',
                      visualDensity: VisualDensity.compact,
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
                ],
              ),
            ],
          ),
        ),

        // Zoomable Cart Table Header + Scrollable Cart Lines (shows ~3 items, rest scroll)
        Builder(
          builder: (context) {
            final tableWidget = InteractiveViewer(
              minScale: 1.0,
              maxScale: 3.0,
              panEnabled: true,
              scaleEnabled: true,
              boundaryMargin: EdgeInsets.zero,
              child: Column(
                children: [
                  // Compact Cart Table Header
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: const BoxDecoration(
                      color: AdminColors.surfaceAlt,
                      border: Border(
                        top: BorderSide(color: AdminColors.border),
                        bottom: BorderSide(color: AdminColors.border),
                      ),
                    ),
                    child: const Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              flex: 15,
                              child: Text('ITEM', style: _tableHdrStyle),
                            ),
                            Expanded(
                              flex: 8,
                              child: Text(
                                'QTY',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            Expanded(
                              flex: 11,
                              child: Text(
                                'AMT',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: Text(
                                '+/-',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              flex: 11,
                              child: Text(
                                'SUM',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: Text(
                                'GST',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              flex: 12,
                              child: Text(
                                'AMT',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text('Salesman', style: _tableSubHdrStyle),
                            ),
                            Expanded(
                              child: Text(
                                'Helper',
                                style: _tableSubHdrStyle,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Assembler',
                                style: _tableSubHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Scrollable Cart Lines
                  Expanded(
                    child: _lines.isEmpty
                        ? Center(
                            child: Text(
                              'Tap an item below to add to bill',
                              style: TextStyle(
                                color: AdminColors.muted.withValues(alpha: 0.8),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: _cartScrollCtrl,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            itemCount: _lines.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 6),
                            itemBuilder: (_, idx) {
                              final l = _lines[idx];
                              final cat = categories
                                  .where((c) => c.id == l.variant.categoryId)
                                  .firstOrNull;
                              final rawHsn =
                                  (cat != null && cat.hsnCode.trim().isNotEmpty)
                                  ? cat.hsnCode.trim()
                                  : l.variant.hsnCode.trim();
                              final hsn = rawHsn.isNotEmpty
                                  ? '  HSN $rawHsn'
                                  : '';
                              final unitUpper = l.unit.trim().isEmpty
                                  ? 'PC'
                                  : l.unit.toUpperCase();
                              final isGram =
                                  l.variant.pricingMode == 'weight' ||
                                  unitUpper == 'GM' ||
                                  unitUpper == 'GR';

                              final isDiscountMode =
                                  l.less1Percent > 0 || l.less2Percent > 0;
                              final totalWithVa =
                                  l.totalBeforeLess +
                                  (l.va1Amt * l.effectiveQty) +
                                  l.va2Amt;
                              final rowGrossTotal = isDiscountMode
                                  ? l.totalBeforeLess
                                  : totalWithVa;
                              final netDelta = l.taxableValue - rowGrossTotal;
                              final deltaText = netDelta >= 0
                                  ? '+${netDelta.toStringAsFixed(0)}'
                                  : '-${netDelta.abs().toStringAsFixed(0)}';

                              // Build inline formula title exactly like the invoice preview
                              final titleText =
                                  '${idx + 1}>${l.variant.itemName.toUpperCase()}';
                              final formulaBuf = StringBuffer(
                                ' @ ${_fmtNum(l.effectiveRate)}',
                              );
                              final isByWeight = isGram && l.weightGrams > 0;
                              if (isDiscountMode) {
                                formulaBuf.clear();
                                formulaBuf.write(
                                  ' @ ${_fmtNum(l.effectiveRate)}x${_fmtNum(l.effectivePieces)}pc=${_fmtNum(l.totalBeforeLess)}',
                                );
                              } else if (isByWeight) {
                                formulaBuf.clear();
                                formulaBuf.write(
                                  ' @${_fmtNum(l.effectiveRate)}',
                                );
                                if (l.va1Percent > 0) {
                                  formulaBuf.write(
                                    ' +va${_fmtNum(l.va1Percent)}% =${_fmtNum(l.afterVa1)}',
                                  );
                                }
                                final gramGross = l.itemAt * l.weightGrams;
                                formulaBuf.write(
                                  ' x${_fmtNum(l.weightGrams)}gr =${_fmtNum(gramGross)}',
                                );
                                if (l.va2Amt > 0) {
                                  formulaBuf.write(
                                    ' +va${_fmtNum(l.va2Amt)} =${_fmtNum(gramGross + l.va2Amt)}',
                                  );
                                }
                              } else {
                                if (l.va1Percent > 0) {
                                  formulaBuf.write(
                                    '+VA ${_fmtNum(l.va1Percent)}%=${_fmtNum(l.afterVa1)}',
                                  );
                                }
                                if (l.less1Percent > 0) {
                                  formulaBuf.write(
                                    '-${_fmtNum(l.less1Percent)}%=${_fmtNum(l.afterLess1)}',
                                  );
                                }
                                if (l.less2Percent > 0) {
                                  formulaBuf.write(
                                    '-${_fmtNum(l.less2Percent)}%=${_fmtNum(l.afterLess2)}',
                                  );
                                }
                                formulaBuf.write(
                                  ' X ${_fmtNum(l.effectivePieces)} PC=${_fmtNum(l.sumAfterQty)}',
                                );
                                if (l.va2Amt > 0) {
                                  formulaBuf.write(
                                    '+VA ${_fmtNum(l.va2Amt)}=${_fmtNum(l.sumAfterQty + l.va2Amt)}',
                                  );
                                }
                              }
                              final prevCat = idx > 0
                                  ? _lines[idx - 1].variant.categoryName
                                        .trim()
                                        .toLowerCase()
                                  : null;
                              final showCategoryHeader =
                                  idx == 0 ||
                                  l.variant.categoryName.trim().toLowerCase() !=
                                      prevCat;

                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onLongPress: () => _showDuplicateLineSheet(idx),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (showCategoryHeader)
                                      Text(
                                        'CATEGORY : ${l.variant.categoryName.toUpperCase()}$hsn  GST ${_fmtNum(l.variant.gstPercent)}%',
                                        style: const TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.muted,
                                        ),
                                      ),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Text.rich(
                                            TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: titleText,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: AdminColors.charcoal,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: formulaBuf.toString(),
                                                  style: const TextStyle(
                                                    fontSize: 10.0,
                                                    fontWeight: FontWeight.w600,
                                                    color: AdminColors
                                                        .charcoalSoft,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (!widget.viewOnly) ...[
                                          InkWell(
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            onTap: () => _editLine(idx),
                                            child: const Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              child: Icon(
                                                Icons.edit_outlined,
                                                size: 17,
                                                color: AdminColors.charcoalSoft,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            onTap: () {
                                              final itemName =
                                                  l.variant.itemName;
                                              confirmDeleteWithSnackBar(
                                                context,
                                                label: itemName,
                                                onConfirm: () {
                                                  setState(
                                                    () => _lines.removeAt(idx),
                                                  );
                                                  _saveDraftToApi().catchError(
                                                    (_) {},
                                                  );
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        '$itemName deleted',
                                                      ),
                                                    ),
                                                  );
                                                },
                                              );
                                            },
                                            child: const Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 4,
                                                vertical: 2,
                                              ),
                                              child: Icon(
                                                Icons.delete_outline_rounded,
                                                size: 17,
                                                color: AdminColors.danger,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (isDiscountMode)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 1,
                                          bottom: 2,
                                        ),
                                        child: Builder(
                                          builder: (_) {
                                            const ulStyle = TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: AdminColors.charcoal,
                                              decoration:
                                                  TextDecoration.underline,
                                              decorationThickness: 1.5,
                                            );
                                            const eqStyle = TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: AdminColors.charcoalSoft,
                                            );
                                            final spans = <InlineSpan>[];
                                            if (l.less1Percent > 0) {
                                              final l1Tot =
                                                  l.less1Amt * l.effectiveQty;
                                              final s1Tot =
                                                  l.afterLess1 * l.effectiveQty;
                                              spans.add(
                                                TextSpan(
                                                  text:
                                                      '-${_fmtNum(l.less1Percent)}%(${_fmtNum(l1Tot)})',
                                                  style: ulStyle,
                                                ),
                                              );
                                              spans.add(
                                                TextSpan(
                                                  text: ' =${_fmtNum(s1Tot)} ',
                                                  style: eqStyle,
                                                ),
                                              );
                                            }
                                            if (l.less2Percent > 0) {
                                              final l2Tot =
                                                  l.less2Amt * l.effectiveQty;
                                              spans.add(
                                                TextSpan(
                                                  text:
                                                      '-${_fmtNum(l.less2Percent)}%(${_fmtNum(l2Tot)})',
                                                  style: ulStyle,
                                                ),
                                              );
                                              spans.add(
                                                const TextSpan(
                                                  text: ' ',
                                                  style: eqStyle,
                                                ),
                                              );
                                            }
                                            if (l.va2Amt > 0) {
                                              spans.add(
                                                TextSpan(
                                                  text:
                                                      '+VA${_fmtNum(l.va2Amt)}',
                                                  style: ulStyle,
                                                ),
                                              );
                                              spans.add(
                                                const TextSpan(
                                                  text: ' ',
                                                  style: eqStyle,
                                                ),
                                              );
                                            }
                                            final totalROff =
                                                l.roundOffRupees +
                                                (l.applyBillLevelOff
                                                    ? l.billLevelOffAmt
                                                    : 0.0);
                                            if (totalROff > 0.005) {
                                              spans.add(
                                                TextSpan(
                                                  text:
                                                      '-R.off${_fmtNum(totalROff)}',
                                                  style: ulStyle,
                                                ),
                                              );
                                            } else if (totalROff < -0.005) {
                                              spans.add(
                                                TextSpan(
                                                  text:
                                                      '+R.off${_fmtNum(totalROff.abs())}',
                                                  style: ulStyle,
                                                ),
                                              );
                                            }
                                            return Text.rich(
                                              TextSpan(children: spans),
                                            );
                                          },
                                        ),
                                      ),
                                    if (l.note.trim().isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 2,
                                        ),
                                        child: Text(
                                          'Notes: ${l.note.trim()}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontStyle: FontStyle.italic,
                                            color: AdminColors.muted,
                                          ),
                                        ),
                                      ),
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 15,
                                          child: _fitTableCell(
                                            (rowGrossTotal / l.effectivePieces)
                                                .toStringAsFixed(2),
                                            _tableValStyle,
                                            Alignment.centerLeft,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 8,
                                          child: _fitTableCell(
                                            'X ${_fmtNum(l.effectivePieces)} PC',
                                            _tableValStyle.copyWith(
                                              fontSize: 10.5,
                                            ),
                                            Alignment.center,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 11,
                                          child: _fitTableCell(
                                            '=${rowGrossTotal.toStringAsFixed(0)}',
                                            _tableValStyle,
                                            Alignment.centerRight,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 10,
                                          child: _fitTableCell(
                                            deltaText,
                                            _tableValStyle.copyWith(
                                              color: netDelta < 0
                                                  ? AdminColors.danger
                                                  : (netDelta > 0
                                                        ? AdminColors.success
                                                        : AdminColors.muted),
                                            ),
                                            Alignment.centerRight,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 11,
                                          child: _fitTableCell(
                                            '=${_fmtNum(l.taxableValue)}',
                                            _tableValStyle,
                                            Alignment.centerRight,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 10,
                                          child: _fitTableCell(
                                            '+${_fmtNum(l.gstAmount)}',
                                            _tableValStyle,
                                            Alignment.centerRight,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 12,
                                          child: _fitTableCell(
                                            '=${l.lineFinalAmount.round()}',
                                            _tableValStyle.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                            Alignment.centerRight,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _empName(employees, l.salesmanId),
                                            style: _staffValStyle,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Expanded(
                                          child: Text(
                                            _empName(employees, l.helperId),
                                            style: _staffValStyle,
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Expanded(
                                          child: Text(
                                            _empName(employees, l.assemblerId),
                                            style: _staffValStyle,
                                            textAlign: TextAlign.right,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  // Totals Summary Row (zooms together with table header & lines)
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                    decoration: const BoxDecoration(
                      color: AdminColors.surface,
                      border: Border(
                        top: BorderSide(color: AdminColors.border),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            Expanded(
                              flex: 15,
                              child: Text('ITEM', style: _tableHdrStyle),
                            ),
                            Expanded(
                              flex: 8,
                              child: Text(
                                'QTY',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            Expanded(
                              flex: 11,
                              child: Text(
                                'AMT',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: Text(
                                '+/-',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              flex: 11,
                              child: Text(
                                'SUM',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: Text(
                                'GST',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              flex: 12,
                              child: Text(
                                'AMT',
                                style: _tableHdrStyle,
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Expanded(
                              flex: 23,
                              child: _fitTableCell(
                                qtySummaryText,
                                const TextStyle(
                                  fontSize: 12,
                                  color: AdminColors.charcoal,
                                  fontWeight: FontWeight.w600,
                                ),
                                Alignment.centerLeft,
                              ),
                            ),
                            Expanded(
                              flex: 11,
                              child: _fitTableCell(
                                totalRowGross.toStringAsFixed(0),
                                _tableValStyle.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                Alignment.centerRight,
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: _fitTableCell(
                                totalDeltaText,
                                _tableValStyle.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                Alignment.centerRight,
                              ),
                            ),
                            Expanded(
                              flex: 11,
                              child: _fitTableCell(
                                '=${_fmtNum(totalSum)}',
                                _tableValStyle.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                Alignment.centerRight,
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: _fitTableCell(
                                '+${_fmtNum(totalGst)}',
                                _tableValStyle.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                Alignment.centerRight,
                              ),
                            ),
                            Expanded(
                              flex: 12,
                              child: _fitTableCell(
                                '=${grandTotal.round()}',
                                _tableValStyle.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                                Alignment.centerRight,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
            return Expanded(child: tableWidget);
          },
        ),

        // Bottom Action Bar
        () {
          final actionBar = Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            decoration: const BoxDecoration(
              color: AdminColors.surface,
              border: Border(top: BorderSide(color: AdminColors.border)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    _posBarIconButton(
                      icon: Icons.remove_shopping_cart_outlined,
                      bg: const Color(0xFF8C2D2D),
                      onTap: widget.viewOnly
                          ? null
                          : () async {
                              if (_lines.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Cart is already empty'),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                                return;
                              }
                              final firstConfirm = await showDialog<bool>(
                                context: context,
                                builder: (dCtx) => AlertDialog(
                                  title: const Text('Clear Cart?'),
                                  content: const Text(
                                    'Are you sure you want to clear cart?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(dCtx).pop(false),
                                      child: const Text('No'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AdminColors.danger,
                                      ),
                                      onPressed: () =>
                                          Navigator.of(dCtx).pop(true),
                                      child: const Text('Yes'),
                                    ),
                                  ],
                                ),
                              );
                              if (firstConfirm != true || !context.mounted)
                                return;

                              final secondConfirm = await showDialog<bool>(
                                context: context,
                                builder: (dCtx) => AlertDialog(
                                  title: const Text('Confirm Clear Cart'),
                                  content: const Text(
                                    'Are you really sure you want to clear all items from the cart?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(dCtx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AdminColors.danger,
                                      ),
                                      onPressed: () =>
                                          Navigator.of(dCtx).pop(true),
                                      child: const Text('Yes, Clear'),
                                    ),
                                  ],
                                ),
                              );
                              if (secondConfirm != true || !context.mounted)
                                return;

                              setState(() => _lines.clear());
                              _QuickBillDraftStore.clearByEstimateId(
                                _estimateId,
                              );
                              _QuickBillDraftStore.clear(_leadId);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Cart cleared'),
                                  duration: Duration(seconds: 1),
                                ),
                              );
                            },
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: Builder(
                        builder: (_) {
                          final billOffTotal = _lines.fold<double>(
                            0,
                            (s, l) => s + l.billLevelOffAmt,
                          );
                          final hasAmt = billOffTotal.abs() >= 0.01;
                          final amtText = billOffTotal > 0
                              ? '₹${_fmtNum(billOffTotal)}'
                              : '-₹${_fmtNum(billOffTotal.abs())}';
                          return Material(
                            color: const Color(0xFF6B7280),
                            borderRadius: BorderRadius.circular(9),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: widget.viewOnly ? null : _resetBillAmounts,
                              child: Container(
                                height: 36,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                alignment: Alignment.center,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Reset',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          height: 1.05,
                                        ),
                                      ),
                                      if (hasAmt)
                                        Text(
                                          amtText,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            height: 1.05,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: SizedBox(
                        height: 36,
                        child: TextField(
                          controller: _grandTotalCtrl,
                          focusNode: _grandTotalFocus,
                          enabled: !widget.viewOnly && _lines.isNotEmpty,
                          textAlign: TextAlign.right,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.done,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            prefixText: '₹ ',
                            prefixStyle: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AdminColors.muted,
                            ),
                            hintText: '0',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            filled: true,
                            fillColor: AdminColors.goldSoft,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                              borderSide: BorderSide(
                                color: AdminColors.gold.withValues(alpha: 0.7),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                              borderSide: BorderSide(
                                color: AdminColors.gold.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                          onChanged: (val) {
                            final parsed = double.tryParse(val.trim());
                            if (parsed != null && parsed > 0) {
                              _applyGrandTotal(parsed);
                            }
                          },
                          onSubmitted: (_) => _applyGrandTotalFromInput(),
                          onTapOutside: (_) {
                            if (_grandTotalFocus.hasFocus) {
                              _grandTotalFocus.unfocus();
                              _applyGrandTotalFromInput();
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!widget.viewOnly)
                      _posBarIconButton(
                        icon: Icons.arrow_forward_rounded,
                        bg: const Color(0xFF3E6E58),
                        onTap: _saving
                            ? null
                            : () {
                                final admin = ref.read(adminAuthProvider).admin;
                                final allowed =
                                    admin == null ||
                                    admin.isAdmin ||
                                    (widget.existingBill != null
                                        ? admin.permissions.canEdit('billing')
                                        : admin.permissions.canAdd('billing'));
                                if (!allowed) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'You do not have billing permission.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                _openSaveSummaryAndSave();
                              },
                      ),
                    const SizedBox(width: 6),
                    _posBarIconButton(
                      icon: Icons.search_rounded,
                      bg: const Color(0xFFE8931E),
                      onTap: widget.viewOnly
                          ? null
                          : () => _openQuickItemSearch(variants),
                    ),
                  ],
                ),
              ],
            ),
          );
          if (!widget.viewOnly) return actionBar;
          return Container(
            padding: const EdgeInsets.fromLTRB(0, 0, 12, 0),
            decoration: const BoxDecoration(
              color: AdminColors.surface,
              border: Border(top: BorderSide(color: AdminColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      AbsorbPointer(
                        absorbing: true,
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(
                            sigmaX: 2.0,
                            sigmaY: 2.0,
                          ),
                          child: Opacity(opacity: 0.65, child: actionBar),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Container(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Material(
                  color: const Color(0xFF3E6E58),
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: _openViewSummary,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Next',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 17,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }(),

        // Quick Item Picker (Category pills -> Item pills -> 3-col Variant tiles)
        // Hidden while soft keyboard is open or viewport is too tight to prevent overflow.
        if (MediaQuery.viewInsetsOf(context).bottom == 0 &&
            MediaQuery.sizeOf(context).height >= 540)
          Expanded(
            child: LayoutBuilder(
              builder: (_, constraints) {
                if (constraints.maxHeight < 130) {
                  return const SizedBox.shrink();
                }
                final picker = Container(
                  color: AdminColors.background,
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Recent pill + Category pills
                      SizedBox(
                        key: _catStripKey,
                        height: 34,
                        child: SingleChildScrollView(
                          controller: _catStripScrollCtrl,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(categories.length + 1, (idx) {
                            if (idx == 0) {
                              return InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => setState(() => _showRecent = true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _showRecent
                                        ? AdminColors.goldDark
                                        : AdminColors.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: _showRecent
                                          ? AdminColors.goldDark
                                          : AdminColors.border,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.history_rounded,
                                        size: 14,
                                        color: _showRecent
                                            ? Colors.white
                                            : AdminColors.charcoal,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Recent',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: _showRecent
                                              ? Colors.white
                                              : AdminColors.charcoal,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            final cat = categories[idx - 1];
                            final selected =
                                !_showRecent && cat.id == activeCategoryId;
                            final isDropTarget = _dragHoverCatId == cat.id;
                            final chip = Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected
                                    ? AdminColors.charcoal
                                    : AdminColors.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isDropTarget
                                      ? AdminColors.goldDark
                                      : (selected
                                            ? AdminColors.charcoal
                                            : AdminColors.border),
                                  width: isDropTarget ? 2.2 : 1,
                                ),
                              ),
                              child: Text(
                                cat.name,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : AdminColors.charcoal,
                                ),
                              ),
                            );
                            return Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: DragTarget<String>(
                              onWillAcceptWithDetails: (details) =>
                                  details.data != cat.id,
                              onMove: (_) {
                                if (_dragHoverCatId != cat.id) {
                                  setState(() => _dragHoverCatId = cat.id);
                                }
                              },
                              onLeave: (_) {
                                if (_dragHoverCatId == cat.id) {
                                  setState(() => _dragHoverCatId = null);
                                }
                              },
                              onAcceptWithDetails: (details) {
                                _reorderCategory(
                                  categories,
                                  details.data,
                                  cat.id,
                                );
                              },
                              builder: (_, _, _) => LongPressDraggable<String>(
                                data: cat.id,
                                feedback: Material(
                                  color: Colors.transparent,
                                  child: SizedBox(
                                    height: 34,
                                    child: Opacity(opacity: 0.9, child: chip),
                                  ),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.35,
                                  child: chip,
                                ),
                                onDragUpdate: _handleCatDragUpdate,
                                onDragCompleted: _stopCatAutoScroll,
                                onDraggableCanceled: (_, _) =>
                                    _stopCatAutoScroll(),
                                onDragEnd: (_) {
                                  _stopCatAutoScroll();
                                  if (_dragHoverCatId != null) {
                                    setState(() => _dragHoverCatId = null);
                                  }
                                },
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () => setState(() {
                                    _showRecent = false;
                                    _selectedCategoryId = cat.id;
                                    _selectedItemId = null;
                                  }),
                                  child: chip,
                                ),
                              ),
                            ),
                            );
                          }),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Item pills (hidden when Recent is selected)
                      if (!_showRecent) ...[
                        SizedBox(
                          height: 32,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: filteredItems.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final item = filteredItems[idx];
                              final selected = item.id == activeItemId;
                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () =>
                                    setState(() => _selectedItemId = item.id),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AdminColors.charcoal
                                        : AdminColors.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selected
                                          ? AdminColors.charcoal
                                          : AdminColors.border,
                                    ),
                                  ),
                                  child: Text(
                                    item.name,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? Colors.white
                                          : AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],

                      // 3-column Variant Grid (Recent or selected Item)
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final gridVariants = _showRecent
                                ? _recentVariants
                                      .where((v) => v.isActive)
                                      .toList()
                                : filteredVariants;
                            return gridVariants.isEmpty
                                ? Center(
                                    child: Text(
                                      _showRecent
                                          ? 'No recent items added yet'
                                          : 'No variants in this item',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AdminColors.muted,
                                      ),
                                    ),
                                  )
                                : GridView.builder(
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 3,
                                          crossAxisSpacing: 8,
                                          mainAxisSpacing: 8,
                                          childAspectRatio: 1.55,
                                        ),
                                    itemCount: gridVariants.length,
                                    itemBuilder: (_, idx) {
                                      final v = gridVariants[idx];
                                      final pm =
                                          DynamicRateVariantStore.get(v.id) ??
                                          v.pricingMode;
                                      final dynRate =
                                          (pm == 'dynamic_gold' ||
                                              pm == 'dynamic_silver' ||
                                              pm.startsWith('dynamic:'))
                                          ? resolveDynamicRate(rates, pm)
                                          : null;
                                      final effectiveCardRate =
                                          dynRate ?? v.rate;
                                      final rateLabel = effectiveCardRate <= 0
                                          ? '@ open'
                                          : '@ ${_fmtNum(effectiveCardRate)}';
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => _addFromVariant(v),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AdminColors.surface,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: AdminColors.border,
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  v.variantName
                                                          .trim()
                                                          .isNotEmpty
                                                      ? v.variantName
                                                      : v.itemName
                                                            .toUpperCase(),
                                                  maxLines: 2,
                                                  textAlign: TextAlign.center,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    height: 1.15,
                                                    fontWeight: FontWeight.w800,
                                                    color: AdminColors.charcoal,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                rateLabel,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AdminColors.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  );
                          },
                        ),
                      ),
                    ],
                  ),
                );
                if (!widget.viewOnly) return picker;
                return Stack(
                  children: [
                    AbsorbPointer(
                      absorbing: true,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
                        child: Opacity(opacity: 0.65, child: picker),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

const TextStyle _tableHdrStyle = TextStyle(
  fontSize: 9.5,
  fontWeight: FontWeight.w700,
  color: AdminColors.muted,
);

const TextStyle _tableSubHdrStyle = TextStyle(
  fontSize: 9,
  fontWeight: FontWeight.w600,
  color: AdminColors.hint,
);

const TextStyle _tableValStyle = TextStyle(
  fontSize: 11.5,
  fontWeight: FontWeight.w600,
  color: AdminColors.charcoal,
);

const TextStyle _staffValStyle = TextStyle(
  fontSize: 10.5,
  fontWeight: FontWeight.w500,
  color: AdminColors.muted,
);

Widget _fitTableCell(String text, TextStyle style, Alignment alignment) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 1),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(text, style: style, maxLines: 1, softWrap: false),
    ),
  );
}

class _BillRegisterRow {
  final String dateText;
  final String? statusText;
  final Color? statusColor;
  final String vNo;
  final String lNo;
  final String need;
  final String amt;
  final String biller;
  final String cashier;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onApproveTap;
  final VoidCallback? onRejectTap;

  const _BillRegisterRow({
    required this.dateText,
    this.statusText,
    this.statusColor,
    required this.vNo,
    required this.lNo,
    required this.need,
    required this.amt,
    required this.biller,
    required this.cashier,
    required this.onTap,
    this.onLongPress,
    this.onApproveTap,
    this.onRejectTap,
  });
}

String _fmtRegisterDateTime(DateTime dt) {
  final local = dt.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  final y = (local.year % 100).toString().padLeft(2, '0');
  final hr24 = local.hour;
  final hr12 = (hr24 % 12 == 0 ? 12 : hr24 % 12).toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  final ampm = hr24 >= 12 ? 'PM' : 'AM';
  return '$d$m$y $hr12:$min $ampm';
}

class _BillsRegisterTable extends StatelessWidget {
  final String heading;
  final List<_BillRegisterRow> rows;
  final Future<void> Function() onRefresh;

  const _BillsRegisterTable({
    required this.heading,
    required this.rows,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    const hStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w800,
      color: AdminColors.charcoal,
    );
    const cellStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: AdminColors.charcoal,
    );
    const gridSide = BorderSide(color: AdminColors.border, width: 0.7);
    const thickSide = BorderSide(color: AdminColors.charcoal, width: 1.4);

    const double sNoW = 46;
    const double vNoW = 112;
    const double lNoW = 112;
    const double needW = 190;
    const double amtW = 90;
    const double billerW = 120;
    const double cashierW = 120;
    const double tableW =
        sNoW + vNoW + lNoW + needW + amtW + billerW + cashierW;

    Widget gridCell(
      String text, {
      required double width,
      required TextStyle style,
      TextAlign align = TextAlign.left,
      bool rightBorder = true,
    }) {
      return SizedBox(
        width: width,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          decoration: BoxDecoration(
            border: rightBorder ? const Border(right: gridSide) : null,
          ),
          alignment: align == TextAlign.right
              ? Alignment.centerRight
              : (align == TextAlign.center
                    ? Alignment.center
                    : Alignment.centerLeft),
          child: Text(text, textAlign: align, style: style),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            decoration: BoxDecoration(
              color: AdminColors.surface,
              border: Border.all(color: AdminColors.border),
              borderRadius: BorderRadius.circular(10),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: const BoxDecoration(
                    color: AdminColors.surfaceAlt,
                    border: Border(bottom: gridSide),
                  ),
                  child: Text(
                    heading,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(bottom: gridSide),
                          ),
                          child: const Text('DATE', style: hStyle),
                        ),
                        Container(
                          decoration: const BoxDecoration(
                            color: AdminColors.surfaceAlt,
                            border: Border(bottom: thickSide),
                          ),
                          child: IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                gridCell(
                                  'S.NO',
                                  width: sNoW,
                                  style: hStyle,
                                  align: TextAlign.center,
                                ),
                                gridCell(
                                  'V NO',
                                  width: vNoW,
                                  style: hStyle,
                                  align: TextAlign.right,
                                ),
                                gridCell(
                                  'L.NO',
                                  width: lNoW,
                                  style: hStyle,
                                  align: TextAlign.right,
                                ),
                                gridCell('NEED', width: needW, style: hStyle),
                                gridCell(
                                  'AMT',
                                  width: amtW,
                                  style: hStyle,
                                  align: TextAlign.right,
                                ),
                                gridCell(
                                  'BILLER',
                                  width: billerW,
                                  style: hStyle,
                                ),
                                gridCell(
                                  'CASHIER',
                                  width: cashierW,
                                  style: hStyle,
                                  rightBorder: false,
                                ),
                              ],
                            ),
                          ),
                        ),
                        for (var i = 0; i < rows.length; i++)
                          InkWell(
                            onTap: rows[i].onTap,
                            onLongPress: rows[i].onLongPress,
                            child: Container(
                              decoration: const BoxDecoration(
                                color: AdminColors.surface,
                                border: Border(bottom: gridSide),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(
                                      8,
                                      4,
                                      4,
                                      3,
                                    ),
                                    decoration: const BoxDecoration(
                                      border: Border(bottom: gridSide),
                                    ),
                                    child: Row(
                                      children: [
                                        Text(
                                          rows[i].dateText,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: AdminColors.charcoal,
                                          ),
                                        ),
                                        if (rows[i].statusText != null) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            rows[i].statusText!,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color:
                                                  rows[i].statusColor ??
                                                  AdminColors.goldDark,
                                            ),
                                          ),
                                        ],
                                        const Spacer(),
                                      ],
                                    ),
                                  ),
                                  IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        gridCell(
                                          '${i + 1}',
                                          width: sNoW,
                                          style: cellStyle,
                                          align: TextAlign.center,
                                        ),
                                        gridCell(
                                          rows[i].vNo,
                                          width: vNoW,
                                          style: cellStyle,
                                          align: TextAlign.right,
                                        ),
                                        gridCell(
                                          rows[i].lNo,
                                          width: lNoW,
                                          style: cellStyle,
                                          align: TextAlign.right,
                                        ),
                                        gridCell(
                                          rows[i].need,
                                          width: needW,
                                          style: cellStyle,
                                        ),
                                        gridCell(
                                          rows[i].amt,
                                          width: amtW,
                                          style: cellStyle,
                                          align: TextAlign.right,
                                        ),
                                        gridCell(
                                          rows[i].biller,
                                          width: billerW,
                                          style: cellStyle,
                                        ),
                                        gridCell(
                                          rows[i].cashier,
                                          width: cashierW,
                                          style: cellStyle,
                                          rightBorder: false,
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
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: const BoxDecoration(
                    color: AdminColors.surfaceAlt,
                    border: Border(top: thickSide),
                  ),
                  child: Text(
                    'TOTAL BILLS ${rows.length}',
                    style: const TextStyle(
                      fontSize: 13,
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
}

class BillApprovalStore {
  BillApprovalStore._();
  static const String _prefsKey = 'bill_approvals_v2';
  static const String _pdfPrefsKey = 'bill_pdf_generated_v1';
  static const String _closingPrefsKey = 'bill_daily_closing_v1';

  static final Map<String, ({String status, String byName, DateTime at})>
  _decisions = {};
  static final Set<String> _pdfGenerated = {};
  static final Map<String, ({bool isCorrect, String byName, DateTime at})>
  _dailyClosing = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = await AppSyncStore.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        for (final e in decoded.entries) {
          final m = Map<String, dynamic>.from(e.value as Map);
          _decisions[e.key] = (
            status: m['status'] as String? ?? 'approved',
            byName: m['by'] as String? ?? 'Cashier',
            at: DateTime.tryParse(m['at'] as String? ?? '') ?? DateTime.now(),
          );
        }
      }
      final pdfList = await AppSyncStore.getStringList(_pdfPrefsKey);
      if (pdfList != null) {
        _pdfGenerated.addAll(pdfList);
      }
      final closingRaw = await AppSyncStore.getString(_closingPrefsKey);
      if (closingRaw != null && closingRaw.isNotEmpty) {
        final decoded = jsonDecode(closingRaw) as Map<String, dynamic>;
        for (final e in decoded.entries) {
          final m = Map<String, dynamic>.from(e.value as Map);
          _dailyClosing[e.key] = (
            isCorrect: m['correct'] as bool? ?? true,
            byName: m['by'] as String? ?? 'Cashier',
            at: DateTime.tryParse(m['at'] as String? ?? '') ?? DateTime.now(),
          );
        }
      }
    } catch (_) {}
  }

  static ({String status, String byName, DateTime at})? get(String billId) =>
      billId.isEmpty ? null : _decisions[billId];

  static bool isPdfGenerated(String billId) =>
      billId.isEmpty ? false : _pdfGenerated.contains(billId);

  static Future<void> markPdfGenerated(String billId) async {
    if (billId.isEmpty) return;
    await ensureLoaded();
    if (_pdfGenerated.add(billId)) {
      await AppSyncStore.setStringList(_pdfPrefsKey, _pdfGenerated.toList());
    }
  }

  static Future<void> approve(String billId, String byName) =>
      _setDecision(billId, 'approved', byName);

  static Future<void> reject(String billId, String byName) =>
      _setDecision(billId, 'rejected', byName);

  static Future<void> _setDecision(
    String billId,
    String status,
    String byName,
  ) async {
    if (billId.isEmpty) return;
    await ensureLoaded();
    _decisions[billId] = (status: status, byName: byName, at: DateTime.now());
    final encoded = {
      for (final e in _decisions.entries)
        e.key: {
          'status': e.value.status,
          'by': e.value.byName,
          'at': AppFormat.istIso(e.value.at),
        },
    };
    await AppSyncStore.setString(_prefsKey, jsonEncode(encoded));
  }

  static String todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static ({bool isCorrect, String byName, DateTime at})? getDailyClosing(
    String dateKey,
  ) => _dailyClosing[dateKey];

  static Future<void> setDailyClosing(
    String dateKey,
    bool isCorrect,
    String byName,
  ) async {
    await ensureLoaded();
    _dailyClosing[dateKey] = (
      isCorrect: isCorrect,
      byName: byName,
      at: DateTime.now(),
    );
    final encoded = {
      for (final e in _dailyClosing.entries)
        e.key: {
          'correct': e.value.isCorrect,
          'by': e.value.byName,
          'at': AppFormat.istIso(e.value.at),
        },
    };
    await AppSyncStore.setString(_closingPrefsKey, jsonEncode(encoded));
  }
}

class BillVersionEntry {
  final int version;
  final DateTime timestamp;
  final double amount;
  final double qty;
  final String userName;
  final String billerName;
  final String cashierName;
  final List<Map<String, dynamic>> items;

  const BillVersionEntry({
    required this.version,
    required this.timestamp,
    required this.amount,
    required this.qty,
    required this.userName,
    required this.billerName,
    required this.cashierName,
    required this.items,
  });

  Map<String, dynamic> toJson() => {
    'version': version,
    'timestamp': AppFormat.istIso(timestamp),
    'amount': amount,
    'qty': qty,
    'user_name': userName,
    'biller_name': billerName,
    'cashier_name': cashierName,
    'items': items,
  };

  factory BillVersionEntry.fromJson(Map<String, dynamic> j) => BillVersionEntry(
    version: (j['version'] as num?)?.toInt() ?? 1,
    timestamp:
        DateTime.tryParse(j['timestamp'] as String? ?? '') ?? DateTime.now(),
    amount: (j['amount'] as num?)?.toDouble() ?? 0,
    qty: (j['qty'] as num?)?.toDouble() ?? 0,
    userName: j['user_name'] as String? ?? '',
    billerName: j['biller_name'] as String? ?? '',
    cashierName: j['cashier_name'] as String? ?? '',
    items: List<Map<String, dynamic>>.from(
      (j['items'] as List? ?? const []).map(
        (e) => Map<String, dynamic>.from(e as Map),
      ),
    ),
  );
}

class BillItemNoteStore {
  BillItemNoteStore._();
  static const String _prefsKey = 'bill_item_notes_v1';
  static final Map<String, List<String>> _map = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    _loaded = true;
    try {
      final raw = await AppSyncStore.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _map.clear();
        for (final e in decoded.entries) {
          if (e.value is List) {
            _map[e.key] = (e.value as List).map((x) => x.toString()).toList();
          }
        }
      }
    } catch (_) {}
  }

  static List<String> notesForBill(String billId) {
    if (billId.isEmpty) return const [];
    return _map[billId] ?? const [];
  }

  static Future<void> saveForBill(
    String billId,
    List<DraftBillLine> lines,
  ) async {
    if (billId.isEmpty) return;
    await ensureLoaded();
    final notes = lines.map((l) => l.note.trim()).toList();
    if (notes.every((n) => n.isEmpty)) {
      if (_map.remove(billId) == null) return;
    } else {
      _map[billId] = notes;
    }
    try {
      await AppSyncStore.setString(_prefsKey, jsonEncode(_map));
    } catch (_) {}
  }
}

class BillStaffMetaStore {
  BillStaffMetaStore._();
  static const String _prefsKey = 'bill_staff_meta_v1';
  static final Map<String, Map<String, dynamic>> _map = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    _loaded = true;
    try {
      final raw = await AppSyncStore.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _map.clear();
        for (final e in decoded.entries) {
          if (e.value is Map) {
            _map[e.key] = Map<String, dynamic>.from(e.value as Map);
          }
        }
      }
    } catch (_) {}
  }

  static ({
    String? billerId,
    String billerName,
    String? cashierId,
    String cashierName,
  })? get(String billId) {
    if (billId.isEmpty) return null;
    final m = _map[billId];
    if (m == null) return null;
    final bId = (m['biller_id'] as String? ?? '').trim();
    final cId = (m['cashier_id'] as String? ?? '').trim();
    return (
      billerId: bId.isEmpty ? null : bId,
      billerName: (m['biller_name'] as String? ?? '').trim(),
      cashierId: cId.isEmpty ? null : cId,
      cashierName: (m['cashier_name'] as String? ?? '').trim(),
    );
  }

  static Future<void> saveForBill(
    String billId, {
    String? billerId,
    String billerName = '',
    String? cashierId,
    String cashierName = '',
  }) async {
    if (billId.isEmpty) return;
    await ensureLoaded();
    _map[billId] = {
      if ((billerId ?? '').trim().isNotEmpty) 'biller_id': billerId!.trim(),
      if (billerName.trim().isNotEmpty) 'biller_name': billerName.trim(),
      if ((cashierId ?? '').trim().isNotEmpty) 'cashier_id': cashierId!.trim(),
      if (cashierName.trim().isNotEmpty) 'cashier_name': cashierName.trim(),
    };
    if (_map.length > 300) {
      final keysToRemove = _map.keys.take(_map.length - 300).toList();
      for (final k in keysToRemove) {
        _map.remove(k);
      }
    }
    try {
      await AppSyncStore.setString(_prefsKey, jsonEncode(_map));
    } catch (_) {}
  }
}

class BillLinesSnapshotStore {
  BillLinesSnapshotStore._();
  static const String _prefsKey = 'bill_lines_snapshot_v1';
  static final Map<String, List<Map<String, dynamic>>> _map = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    _loaded = true;
    try {
      final raw = await AppSyncStore.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _map.clear();
        for (final e in decoded.entries) {
          if (e.value is List) {
            _map[e.key] = (e.value as List)
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList();
          }
        }
      }
    } catch (_) {}
  }

  static List<DraftBillLine> linesForBill(String billId) {
    if (billId.isEmpty) return const [];
    final rawList = _map[billId];
    if (rawList == null || rawList.isEmpty) return const [];
    try {
      return rawList.map(DraftBillLine.fromJson).toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> saveForBill(
    String billId,
    List<DraftBillLine> lines,
  ) async {
    if (billId.isEmpty) return;
    await ensureLoaded();
    _map[billId] = lines.map((l) => l.toJson()).toList();
    // Keep snapshot store bounded to the 120 most recent entries.
    if (_map.length > 120) {
      final keysToRemove = _map.keys.take(_map.length - 120).toList();
      for (final k in keysToRemove) {
        _map.remove(k);
      }
    }
    try {
      await AppSyncStore.setString(_prefsKey, jsonEncode(_map));
    } catch (_) {}
  }
}

class BillVersionStore {
  BillVersionStore._();
  static const String _prefsKey = 'bill_versions_v1';
  static final Map<String, List<BillVersionEntry>> _versions = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = await AppSyncStore.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        for (final e in decoded.entries) {
          final list = (e.value as List)
              .map(
                (item) => BillVersionEntry.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
              )
              .toList();
          _versions[e.key] = list;
        }
      }
    } catch (_) {}
  }

  static Future<void> recordVersion({
    required String billId,
    required double amount,
    required double qty,
    required String userName,
    required String billerName,
    required String cashierName,
    required List<Map<String, dynamic>> items,
  }) async {
    await ensureLoaded();
    final list = _versions.putIfAbsent(billId, () => []);
    list.add(
      BillVersionEntry(
        version: list.length + 1,
        timestamp: DateTime.now(),
        amount: amount,
        qty: qty,
        userName: userName,
        billerName: billerName,
        cashierName: cashierName,
        items: items.map((e) => Map<String, dynamic>.from(e)).toList(),
      ),
    );
    final encoded = {
      for (final e in _versions.entries)
        e.key: e.value.map((v) => v.toJson()).toList(),
    };
    await AppSyncStore.setString(_prefsKey, jsonEncode(encoded));
  }

  static List<BillVersionEntry> versionsFor(
    Map<String, dynamic> bill, {
    String fallbackBiller = '',
    String fallbackCashier = '',
    String fallbackUser = '',
    double fallbackQty = 0,
  }) {
    final billId = bill['id'] as String? ?? '';
    final stored = _versions[billId];
    if (stored != null && stored.isNotEmpty) {
      return List<BillVersionEntry>.from(stored);
    }
    final ts =
        DateTime.tryParse(
          bill['updated_at'] as String? ??
              bill['bill_date'] as String? ??
              bill['created_at'] as String? ??
              '',
        ) ??
        DateTime.now();
    return [
      BillVersionEntry(
        version: 1,
        timestamp: ts,
        amount: (bill['final_amount'] as num?)?.toDouble() ?? 0,
        qty: fallbackQty,
        userName: fallbackUser.isNotEmpty ? fallbackUser : fallbackBiller,
        billerName: fallbackBiller,
        cashierName: fallbackCashier,
        items: List<Map<String, dynamic>>.from(
          (bill['bill_items'] as List? ?? const []).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        ),
      ),
    ];
  }
}

class BillsPendingApprovalScreen extends ConsumerStatefulWidget {
  final bool embedded;
  final String? titleOverride;
  const BillsPendingApprovalScreen({
    super.key,
    this.embedded = false,
    this.titleOverride,
  });

  @override
  ConsumerState<BillsPendingApprovalScreen> createState() =>
      _BillsPendingApprovalScreenState();
}

class _BillsPendingApprovalScreenState
    extends ConsumerState<BillsPendingApprovalScreen> {
  @override
  void initState() {
    super.initState();
    BillApprovalStore.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return _UniversalBillsListView(
      title: widget.titleOverride ?? 'Bills Pending for Approval',
      embedded: widget.embedded,
      showApprovalFilters: true,
      enableApprovalActions: true,
      initialApprovalFilter: 'pending',
      emptyTitle: 'No pending bills',
      emptySubtitle: 'All bills have been reviewed.',
    );
  }
}

class _UniversalBillsListView extends ConsumerStatefulWidget {
  final String title;
  final bool embedded;
  final bool unassignedOnly;
  final bool showApprovalFilters;
  final bool enableApprovalActions;
  final String initialApprovalFilter;
  final int? maxItems;
  final String emptyTitle;
  final String emptySubtitle;

  const _UniversalBillsListView({
    required this.title,
    this.embedded = false,
    this.unassignedOnly = false,
    this.showApprovalFilters = false,
    this.enableApprovalActions = false,
    this.initialApprovalFilter = 'all',
    this.maxItems,
    this.emptyTitle = 'No bills found',
    this.emptySubtitle = 'Saved bills will appear here.',
  });

  @override
  ConsumerState<_UniversalBillsListView> createState() =>
      _UniversalBillsListViewState();
}

class _UniversalBillsListViewState
    extends ConsumerState<_UniversalBillsListView> {
  static const int _pageSize = 20;
  final _searchCtrl = TextEditingController();
  late String _approvalFilter;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _approvalFilter = widget.initialApprovalFilter;
    BillStaffMetaStore.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _showCashierApproveSheet(
    Map<String, dynamic> bill,
    List<EmployeeModel> employees,
  ) async {
    final billId = (bill['id'] as String? ?? '').trim();
    if (billId.isEmpty) return;
    final billNo = (bill['bill_number'] as String? ?? 'Bill').trim();
    var roles = ref.read(rolesListProvider).value ?? const [];
    if (roles.isEmpty) {
      try {
        roles = await ref.read(rolesListProvider.future);
      } catch (_) {}
    }
    if (!mounted) return;
    final cashierRoleIds = <String>{};
    final cashierRoleNames = <String>{};
    for (final r in roles) {
      final rName = r.name.trim().toLowerCase();
      bool hasCashierPerm = rName.contains('cashier');
      if (!hasCashierPerm && r.description.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(r.description);
          if (decoded is Map<String, dynamic>) {
            final matrix = decoded['matrix'];
            if (matrix is Map<String, dynamic>) {
              final row = matrix['cashier'];
              if (row is Map<String, dynamic>) {
                hasCashierPerm = row.values.any((v) => v == true);
              }
            }
          }
        } catch (_) {}
      }
      if (hasCashierPerm) {
        cashierRoleIds.add(r.id);
        cashierRoleNames.add(rName);
      }
    }
    final cashierOnly = employees.where((e) {
      final role = (e.roleName ?? '').trim().toLowerCase();
      return role.contains('cashier') ||
          (e.roleId != null && cashierRoleIds.contains(e.roleId)) ||
          cashierRoleNames.contains(role);
    }).toList();
    final selected = await showModalBottomSheet<EmployeeModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) {
        final searchCtrl = TextEditingController();
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final list = cashierOnly.where((e) {
              if (q.isEmpty) return true;
              return e.fullName.toLowerCase().contains(q) ||
                  (e.roleName ?? '').toLowerCase().contains(q);
            }).toList();
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  14,
                  16,
                  16 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select Cashier to Approve $billNo',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search cashier...',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: list.isEmpty
                            ? const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text(
                                    'No user with Cashier permission found. Enable CASHIER permission in Staff › Permission.',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                itemCount: list.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (_, idx) {
                                  final emp = list[idx];
                                  return ListTile(
                                    dense: true,
                                    leading: const CircleAvatar(
                                      radius: 16,
                                      backgroundColor: AdminColors.goldSoft,
                                      child: Icon(
                                        Icons.person_outline_rounded,
                                        size: 18,
                                        color: AdminColors.goldDark,
                                      ),
                                    ),
                                    title: Text(
                                      emp.fullName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: (emp.roleName ?? '').isNotEmpty
                                        ? Text(emp.roleName!)
                                        : null,
                                    onTap: () => Navigator.of(ctx).pop(emp),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (selected == null || !mounted) return;
    await BillApprovalStore.approve(billId, selected.fullName);
    try {
      await SupabaseService.client
          .from('bills')
          .update({'cashier_id': selected.id, 'status': 'approved'})
          .eq('id', billId);
    } catch (_) {
      try {
        await SupabaseService.client
            .from('bills')
            .update({'cashier_id': selected.id})
            .eq('id', billId);
      } catch (_) {}
    }
    ref.invalidate(billsListProvider);
    if (mounted) {
      setState(() {});
      AppNotifier.showSuccess('$billNo approved by ${selected.fullName}');
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int _billSerial(Map<String, dynamic> b) {
    final rawNo = (b['bill_number'] as String? ?? '').trim();
    final digits = RegExp(
      r'\d+',
    ).allMatches(rawNo).map((m) => m.group(0)!).join();
    return int.tryParse(digits) ?? 0;
  }

  String _decision(Map<String, dynamic> b) {
    final id = b['id'] as String? ?? '';
    final dec = BillApprovalStore.get(id);
    if (dec != null) return dec.status;
    final st = (b['status'] as String? ?? '').toLowerCase();
    if (st == 'approved') return 'approved';
    if (st == 'rejected') return 'rejected';
    return 'pending';
  }

  @override
  Widget build(BuildContext context) {
    final billsAsync = ref.watch(billsListProvider);
    final leads = ref.watch(leadsListProvider).value ?? [];
    final employees = ref.watch(employeesListProvider).value ?? [];
    final empById = {for (final e in employees) e.id: e.fullName};
    final leadById = {for (final l in leads) l.id: l};
    final adminName = ref.watch(adminAuthProvider).admin?.fullName ?? '-';
    final q = _searchCtrl.text.trim().toLowerCase();

    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() => _currentPage = 0),
            decoration: const InputDecoration(
              hintText: 'Search bill #, customer, item, staff, date, amount...',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
          ),
        ),
        if (widget.showApprovalFilters && billsAsync.hasValue)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Builder(
              builder: (_) {
                final allBills = billsAsync.value ?? const [];
                final approved = allBills
                    .where((b) => _decision(b) == 'approved')
                    .length;
                final pending = allBills
                    .where((b) => _decision(b) == 'pending')
                    .length;
                final rejected = allBills
                    .where((b) => _decision(b) == 'rejected')
                    .length;
                Widget chip(String key, String label, int count) {
                  final sel = _approvalFilter == key;
                  return Expanded(
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$label ($count)',
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      showCheckmark: false,
                      visualDensity: const VisualDensity(
                        horizontal: -4,
                        vertical: -3,
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      selected: sel,
                      onSelected: (_) => setState(() {
                        _approvalFilter = key;
                        _currentPage = 0;
                      }),
                    ),
                  );
                }

                return Row(
                  children: [
                    chip('all', 'ALL', allBills.length),
                    const SizedBox(width: 5),
                    chip('approved', 'APPROVED', approved),
                    const SizedBox(width: 5),
                    chip('pending', 'PENDING', pending),
                    const SizedBox(width: 5),
                    chip('rejected', 'REJECTED', rejected),
                  ],
                );
              },
            ),
          ),
        Expanded(
          child: billsAsync.when(
            loading: () => const AdminLoadingView(),
            error: (e, _) => AdminErrorView(
              error: e.toString(),
              onRetry: () => ref.invalidate(billsListProvider),
            ),
            data: (bills) {
              final sorted = List<Map<String, dynamic>>.from(bills)
                ..sort((a, b) {
                  final sa = _billSerial(a);
                  final sb = _billSerial(b);
                  if (sa != sb) return sb.compareTo(sa);
                  final na = (a['bill_number'] as String? ?? '').trim();
                  final nb = (b['bill_number'] as String? ?? '').trim();
                  return nb.compareTo(na);
                });

              final filtered = sorted.where((raw) {
                final leadId = (raw['lead_id'] as String? ?? '').trim();
                if (widget.unassignedOnly && leadId.isNotEmpty) return false;
                if (widget.showApprovalFilters && _approvalFilter != 'all') {
                  if (_decision(raw) != _approvalFilter) {
                    return false;
                  }
                }
                if (q.isEmpty) return true;
                final lead = leadId.isNotEmpty ? leadById[leadId] : null;
                final rawId = (raw['id'] as String? ?? '').trim();
                final staffMeta = BillStaffMetaStore.get(rawId);
                final billerId = (staffMeta?.billerId?.isNotEmpty == true)
                    ? staffMeta!.billerId!
                    : (raw['biller_id'] as String? ?? '').trim();
                final cashierId = (raw['cashier_id'] as String? ?? '').trim().isNotEmpty
                    ? (raw['cashier_id'] as String).trim()
                    : (staffMeta?.cashierId ?? '');
                final biller =
                    (staffMeta?.billerName.isNotEmpty == true)
                    ? staffMeta!.billerName
                    : ((raw['biller_name'] as String? ?? '').trim().isNotEmpty
                          ? (raw['biller_name'] as String).trim()
                          : (empById[billerId] ?? adminName));
                final cashier =
                    (raw['cashier_name'] as String? ?? '').trim().isNotEmpty
                    ? (raw['cashier_name'] as String).trim()
                    : (empById[cashierId] ?? staffMeta?.cashierName ?? '');
                final itemsText = (raw['bill_items'] as List? ?? const [])
                    .map((it) {
                      final m = it as Map;
                      return '${m['item_name'] ?? ''} ${m['variant_name'] ?? ''}';
                    })
                    .join(' ');
                final dt =
                    DateTime.tryParse(raw['bill_date'] as String? ?? '') ??
                    DateTime.tryParse(raw['created_at'] as String? ?? '');
                final dtText = dt == null ? '' : _fmtRegisterDateTime(dt);
                final hay = [
                  raw['bill_number'] ?? '',
                  raw['customer_name'] ?? '',
                  raw['customer_phone'] ?? '',
                  raw['notes'] ?? '',
                  raw['final_amount'] ?? '',
                  raw['status'] ?? '',
                  _decision(raw),
                  lead?.leadNumber ?? '',
                  lead?.requirement ?? '',
                  biller,
                  cashier,
                  itemsText,
                  dtText,
                ].join(' ').toLowerCase();
                return hay.contains(q);
              }).toList();

              final displayBills = widget.maxItems != null && q.isEmpty
                  ? filtered.take(widget.maxItems!).toList()
                  : filtered;

              if (displayBills.isEmpty) {
                return AdminEmptyView(
                  icon: Icons.receipt_long_outlined,
                  title: widget.emptyTitle,
                  subtitle: widget.emptySubtitle,
                );
              }

              final totalItems = displayBills.length;
              final totalPages = (totalItems / _pageSize).ceil();
              final safePage = _currentPage.clamp(0, totalPages - 1);
              final startIdx = safePage * _pageSize;
              final endIdx = (startIdx + _pageSize).clamp(0, totalItems);
              final pageBills = displayBills.sublist(startIdx, endIdx);

              return Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(billsListProvider);
                        ref.invalidate(leadsListProvider);
                        ref.invalidate(employeesListProvider);
                      },
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        itemCount: pageBills.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final raw = pageBills[idx];
                          final leadId = raw['lead_id'] as String?;
                          final lead = leadId != null ? leadById[leadId] : null;
                          final rawId = (raw['id'] as String? ?? '').trim();
                          final staffMeta = BillStaffMetaStore.get(rawId);
                          final billerId =
                              (staffMeta?.billerId?.isNotEmpty == true)
                              ? staffMeta!.billerId!
                              : (raw['biller_id'] as String? ?? '').trim();
                          final cashierId =
                              (raw['cashier_id'] as String? ?? '')
                                  .trim()
                                  .isNotEmpty
                              ? (raw['cashier_id'] as String).trim()
                              : (staffMeta?.cashierId ?? '');
                          final rawCustName =
                              (raw['customer_name'] as String? ?? '').trim();
                          final leadReq = (lead?.requirement ?? '').trim();
                          final leadHasEmptyName =
                              lead != null && lead.customerName.trim().isEmpty;
                          final cleanCustName =
                              (rawCustName.isEmpty ||
                                  (leadHasEmptyName &&
                                      leadReq.isNotEmpty &&
                                      rawCustName.toLowerCase() ==
                                          leadReq.toLowerCase()))
                              ? 'Walk-in'
                              : rawCustName;
                          final resolvedBillerName =
                              (staffMeta?.billerName.isNotEmpty == true)
                              ? staffMeta!.billerName
                              : ((raw['biller_name'] as String? ?? '')
                                        .trim()
                                        .isNotEmpty
                                    ? (raw['biller_name'] as String).trim()
                                    : (empById[billerId] ?? adminName));
                          final resolvedCashierName =
                              (raw['cashier_name'] as String? ?? '')
                                  .trim()
                                  .isNotEmpty
                              ? (raw['cashier_name'] as String).trim()
                              : (empById[cashierId] ??
                                    staffMeta?.cashierName ??
                                    '');
                          final enriched = <String, dynamic>{
                            ...raw,
                            'customer_name': cleanCustName,
                            if (billerId.isNotEmpty) 'biller_id': billerId,
                            'biller_name': resolvedBillerName,
                            'cashier_name': resolvedCashierName,
                          };
                          final dt =
                              DateTime.tryParse(
                                raw['created_at'] as String? ?? '',
                              ) ??
                              DateTime.tryParse(
                                raw['bill_date'] as String? ?? '',
                              ) ??
                              DateTime.now();
                          final vNo = (raw['bill_number'] as String? ?? '')
                              .trim();
                          final custName =
                              (raw['customer_name'] as String? ?? '').trim();

                          final targetLead =
                              lead ??
                              LeadModel(
                                id: leadId ?? '',
                                leadNumber: vNo.isNotEmpty ? vNo : 'BILL',
                                customerName: custName,
                                customerPhone:
                                    raw['customer_phone'] as String? ?? '',
                                requirement: '',
                                status: 'won',
                                leadDate: dt,
                              );

                          final billItems =
                              (raw['bill_items'] as List? ?? const []);
                          final totalQty = billItems.fold<double>(0, (
                            sum,
                            item,
                          ) {
                            final m = item as Map;
                            final pc =
                                (m['piece_count'] as num?)?.toDouble() ?? 0;
                            if (pc > 0) return sum + pc;
                            final u = (m['unit'] as String? ?? 'pc')
                                .trim()
                                .toLowerCase();
                            if (u == 'gr' || u == 'gm') return sum + 1;
                            return sum +
                                ((m['quantity'] as num?)?.toDouble() ?? 0);
                          });
                          final versions = BillVersionStore.versionsFor(
                            enriched,
                            fallbackBiller:
                                (enriched['biller_name'] as String? ?? '')
                                    .trim(),
                            fallbackCashier:
                                (enriched['cashier_name'] as String? ?? '')
                                    .trim(),
                            fallbackQty: totalQty,
                          );

                          return InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => BillingAdminScreen(
                                    initialLead: targetLead,
                                    existingBill: enriched,
                                    viewOnly: true,
                                  ),
                                ),
                              );
                            },
                            child: LeadBillIndexSummary(
                              bill: enriched,
                              employeeNames: empById,
                              timeOnly: true,
                              versionsTrailing:
                                  widget.enableApprovalActions &&
                                      _decision(enriched) == 'pending'
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          onTap: () => _showCashierApproveSheet(
                                            enriched,
                                            employees,
                                          ),
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            child: Icon(
                                              Icons.check_circle_rounded,
                                              size: 24,
                                              color: AdminColors.success,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          onTap: () async {
                                            final billId =
                                                (enriched['id'] as String? ??
                                                        '')
                                                    .trim();
                                            final billNo =
                                                (enriched['bill_number']
                                                            as String? ??
                                                        'Bill')
                                                    .trim();
                                            if (billId.isEmpty) return;
                                            await BillApprovalStore.reject(
                                              billId,
                                              adminName,
                                            );
                                            try {
                                              await SupabaseService.client
                                                  .from('bills')
                                                  .update({
                                                    'status': 'rejected',
                                                  })
                                                  .eq('id', billId);
                                            } catch (_) {}
                                            ref.invalidate(billsListProvider);
                                            if (mounted) {
                                              setState(() {});
                                              AppNotifier.showSuccess(
                                                '$billNo rejected',
                                              );
                                            }
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            child: Icon(
                                              Icons.cancel_rounded,
                                              size: 24,
                                              color: AdminColors.danger,
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : null,
                              onVersionsTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => BillVersionsScreen(
                                      bill: enriched,
                                      lead: targetLead,
                                      versions: versions,
                                      onEdited: () {
                                        ref.invalidate(billsListProvider);
                                        ref.invalidate(leadsListProvider);
                                        ref.invalidate(employeesListProvider);
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  if (totalPages > 1)
                    SafeArea(
                      top: false,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: const BoxDecoration(
                          color: AdminColors.surface,
                          border: Border(
                            top: BorderSide(color: AdminColors.border),
                          ),
                        ),
                        child: Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: safePage > 0
                                  ? () => setState(
                                      () => _currentPage = safePage - 1,
                                    )
                                  : null,
                              icon: const Icon(
                                Icons.chevron_left_rounded,
                                size: 18,
                              ),
                              label: const Text('Prev'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                '${startIdx + 1}–$endIdx of $totalItems  (${safePage + 1}/$totalPages)',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: safePage < totalPages - 1
                                  ? () => setState(
                                      () => _currentPage = safePage + 1,
                                    )
                                  : null,
                              icon: const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                              ),
                              label: const Text('Next'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );

    if (widget.embedded) return body;

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.invalidate(billsListProvider);
              ref.invalidate(leadsListProvider);
              ref.invalidate(employeesListProvider);
            },
          ),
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
      body: body,
    );
  }
}

class RecentEditBillsScreen extends ConsumerWidget {
  final bool embedded;
  const RecentEditBillsScreen({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _UniversalBillsListView(
      title: 'Recently Saved Bills',
      embedded: embedded,
      maxItems: 30,
      emptyTitle: 'No recently saved bills',
      emptySubtitle: 'Saved bills will appear here.',
    );
  }
}

class _BillsListTab extends ConsumerWidget {
  const _BillsListTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const _UniversalBillsListView(
      title: 'All Bills',
      embedded: true,
      showApprovalFilters: true,
      emptyTitle: 'No bills found',
      emptySubtitle: 'Saved bills will appear here.',
    );
  }
}

class UnassignedBillsScreen extends ConsumerWidget {
  const UnassignedBillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const _UniversalBillsListView(
      title: 'Un-assigned Bills',
      unassignedOnly: true,
      emptyTitle: 'No un-assigned bills',
      emptySubtitle: 'Bills not linked to any lead will appear here.',
    );
  }
}

class BillsOnHoldScreen extends ConsumerStatefulWidget {
  final bool embedded;
  const BillsOnHoldScreen({super.key, this.embedded = false});

  @override
  ConsumerState<BillsOnHoldScreen> createState() => _BillsOnHoldScreenState();
}

class _BillsOnHoldScreenState extends ConsumerState<BillsOnHoldScreen> {
  @override
  void initState() {
    super.initState();
    _QuickBillDraftStore.ensureLoaded(force: true).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final leads = ref.watch(leadsListProvider).value ?? [];
    final employees = ref.watch(employeesListProvider).value ?? [];
    final empById = {for (final e in employees) e.id: e.fullName};
    final leadById = {for (final l in leads) l.id: l};
    final drafts = _QuickBillDraftStore.allDrafts;
    final adminName = ref.watch(adminAuthProvider).admin?.fullName ?? '-';

    final body = drafts.isEmpty
        ? const AdminEmptyView(
            icon: Icons.pause_circle_outline_rounded,
            title: 'No bills in draft',
            subtitle:
                'Draft bills saved when you leave or close the app will appear here until you save or delete them.',
          )
        : _BillsRegisterTable(
            heading: 'RECENT BILLS IN DRAFT',
            onRefresh: () async {
              await _QuickBillDraftStore.ensureLoaded(force: true);
              ref.invalidate(leadsListProvider);
              ref.invalidate(employeesListProvider);
              if (mounted) setState(() {});
            },
            rows: drafts.asMap().entries.map((entry) {
              final idx = entry.key;
              final d = entry.value;
              final lead = d.leadId != null ? leadById[d.leadId] : null;
              final totalAmt = d.lines.fold<double>(
                0,
                (s, l) => s + l.lineFinalAmount,
              );
              final itemSummary = d.lines
                  .map((l) => l.variant.itemName.trim())
                  .where((s) => s.isNotEmpty)
                  .toSet()
                  .join(', ');
              final need = itemSummary.isNotEmpty
                  ? itemSummary
                  : (lead?.requirement.trim().isNotEmpty == true
                        ? lead!.requirement.trim()
                        : '-');
              final lNo = (lead?.leadNumber ?? '').trim();
              final biller = empById[d.salesId ?? d.rmId ?? ''] ?? adminName;
              final cashier = empById[d.cashierId ?? ''] ?? '-';

              Future<void> openDraft() async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BillingAdminScreen(
                      initialLead: lead,
                      draftEstimateId: d.estimateId,
                      openCartDirectly: lead == null,
                    ),
                  ),
                );
                if (mounted) setState(() {});
              }

              Future<void> deleteDraft() async {
                final label = d.customerName.trim().isNotEmpty
                    ? d.customerName.trim()
                    : (lNo.isNotEmpty ? lNo : 'Draft #${idx + 1}');
                confirmDeleteWithSnackBar(
                  context,
                  label: label,
                  onConfirm: () {
                    EditHistoryStore.log(
                      category: 'estimate',
                      action: 'Deleted',
                      title: 'Estimate Draft: $label',
                      changes:
                          'Deleted draft • Amt: ₹${totalAmt.round()} • Items: ${d.lines.length}',
                      changedBy: adminName,
                    );
                    _QuickBillDraftStore.clearByEstimateId(d.estimateId);
                    if (mounted) setState(() {});
                  },
                );
              }

              return _BillRegisterRow(
                dateText: _fmtRegisterDateTime(d.savedAt ?? DateTime.now()),
                statusText: 'STATUS DRAFT',
                statusColor: AdminColors.goldDark,
                vNo: '${idx + 1}',
                lNo: lNo.isEmpty ? '-' : lNo,
                need: need,
                amt: totalAmt.round().toString(),
                biller: biller.isEmpty ? '-' : biller.toUpperCase(),
                cashier: cashier.toUpperCase(),
                onTap: openDraft,
                onLongPress: deleteDraft,
                onApproveTap: openDraft,
                onRejectTap: deleteDraft,
              );
            }).toList(),
          );

    if (widget.embedded) return body;

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        centerTitle: true,
        leading: const AdminDrawerMenuButton(),
        title: const Text('Recent Bills in Draft'),
      ),
      body: body,
    );
  }
}
