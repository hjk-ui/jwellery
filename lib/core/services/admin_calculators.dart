/// Pure, testable billing math engine for Subhash Jewellers Admin Panel.
/// Supports fixed-price and weight-based items, discounts, value addition %,
/// GST calculation, and configurable round-off.
class CalculatedBillLine {
  final double grossAmount;
  final double discountAmount;
  final double valueAdditionAmount;
  final double taxableAmount;
  final double gstAmount;
  final double finalAmount;
  final double incentivePool;

  const CalculatedBillLine({
    required this.grossAmount,
    required this.discountAmount,
    required this.valueAdditionAmount,
    required this.taxableAmount,
    required this.gstAmount,
    required this.finalAmount,
    required this.incentivePool,
  });
}

class CalculatedBillSummary {
  final double subtotal;
  final double totalDiscount;
  final double totalValueAddition;
  final double taxableAmount;
  final double gstAmount;
  final double roundOff;
  final double finalAmount;

  const CalculatedBillSummary({
    required this.subtotal,
    required this.totalDiscount,
    required this.totalValueAddition,
    required this.taxableAmount,
    required this.gstAmount,
    required this.roundOff,
    required this.finalAmount,
  });
}

class AdminBillingCalculator {
  AdminBillingCalculator._();

  static double _r2(double v) => (v * 100).roundToDouble() / 100.0;

  static CalculatedBillLine calculateLine({
    required String pricingMode, // 'fixed' or 'weight'
    required double quantity,
    required double weightGrams,
    required double unitPrice,
    required double discountPercent,
    required double valueAdditionPercent,
    required double gstPercent,
    required double incentivePerPiece,
  }) {
    final safeQty = quantity <= 0 ? 1.0 : quantity;
    final gross = pricingMode == 'weight'
        ? (weightGrams > 0 ? weightGrams : safeQty) * unitPrice
        : safeQty * unitPrice;

    final vaAmt = gross * (valueAdditionPercent.clamp(0, 200) / 100.0);
    final baseBeforeDisc = gross + vaAmt;
    final discAmt = baseBeforeDisc * (discountPercent.clamp(0, 100) / 100.0);
    final taxable = (baseBeforeDisc - discAmt).clamp(0.0, double.infinity);
    final gst = taxable * (gstPercent.clamp(0, 100) / 100.0);
    final total = taxable + gst;
    // Gram/weight items: (incentivePerGram * weightGrams) / pieceCount
    // Fixed/piece items: incentivePerPiece * pieceCount
    final incPool = (pricingMode == 'weight' && weightGrams > 0)
        ? (incentivePerPiece * weightGrams) / safeQty
        : incentivePerPiece * safeQty;

    return CalculatedBillLine(
      grossAmount: _r2(gross),
      discountAmount: _r2(discAmt),
      valueAdditionAmount: _r2(vaAmt),
      taxableAmount: _r2(taxable),
      gstAmount: _r2(gst),
      finalAmount: _r2(total),
      incentivePool: _r2(incPool),
    );
  }

  static CalculatedBillSummary summarize(
    List<CalculatedBillLine> lines, {
    bool roundToNearestRupee = true,
  }) {
    final sub = lines.fold(0.0, (s, l) => s + l.grossAmount);
    final disc = lines.fold(0.0, (s, l) => s + l.discountAmount);
    final va = lines.fold(0.0, (s, l) => s + l.valueAdditionAmount);
    final taxable = lines.fold(0.0, (s, l) => s + l.taxableAmount);
    final gst = lines.fold(0.0, (s, l) => s + l.gstAmount);
    final rawTotal = taxable + gst;
    final rounded = roundToNearestRupee ? rawTotal.roundToDouble() : _r2(rawTotal);
    final roundOff = _r2(rounded - rawTotal);

    return CalculatedBillSummary(
      subtotal: _r2(sub),
      totalDiscount: _r2(disc),
      totalValueAddition: _r2(va),
      taxableAmount: _r2(taxable),
      gstAmount: _r2(gst),
      roundOff: roundOff,
      finalAmount: rounded,
    );
  }
}

/// Configurable incentive distribution engine.
/// Never hardcodes role percentages — always consumes `incentive_settings` from DB.
class IncentiveRuleInput {
  final String roleCode;
  final String roleName;
  final String? itemId;
  final double percentage;
  final double perPieceAmount;
  final String incentiveBase; // 'variant_pool' | 'taxable_amount' | 'final_amount' | 'per_piece'
  final bool isActive;

  const IncentiveRuleInput({
    required this.roleCode,
    required this.roleName,
    this.itemId,
    required this.percentage,
    required this.perPieceAmount,
    required this.incentiveBase,
    this.isActive = true,
  });
}

class ComputedIncentiveShare {
  final String roleCode;
  final String roleName;
  final String employeeId;
  final String employeeName;
  final double baseAmount;
  final double percentageApplied;
  final double amount;

  const ComputedIncentiveShare({
    required this.roleCode,
    required this.roleName,
    required this.employeeId,
    required this.employeeName,
    required this.baseAmount,
    required this.percentageApplied,
    required this.amount,
  });
}

class AdminIncentiveCalculator {
  AdminIncentiveCalculator._();

  static double _r2(double v) => (v * 100).roundToDouble() / 100.0;

  static IncentiveRuleInput? resolveRule({
    required List<IncentiveRuleInput> rules,
    required String roleCode,
    String? itemId,
  }) {
    final matching = rules
        .where((r) => r.isActive && r.roleCode == roleCode)
        .toList();
    if (matching.isEmpty) return null;
    if (itemId != null) {
      for (final r in matching) {
        if (r.itemId == itemId) return r;
      }
    }
    for (final r in matching) {
      if (r.itemId == null) return r;
    }
    return matching.first;
  }

  static List<ComputedIncentiveShare> distributeForBillItem({
    required List<IncentiveRuleInput> rules,
    required Map<String, ({String id, String name})> assignedByRole,
    required String? itemId,
    required double quantity,
    required double incentivePool,
    required double taxableAmount,
    required double finalAmount,
  }) {
    final results = <ComputedIncentiveShare>[];

    assignedByRole.forEach((roleCode, emp) {
      final rule = resolveRule(
        rules: rules,
        roleCode: roleCode,
        itemId: itemId,
      );
      if (rule == null) return;

      double base = 0;
      double amount = 0;
      switch (rule.incentiveBase) {
        case 'taxable_amount':
          base = taxableAmount;
          amount = taxableAmount * (rule.percentage / 100.0);
          break;
        case 'final_amount':
          base = finalAmount;
          amount = finalAmount * (rule.percentage / 100.0);
          break;
        case 'per_piece':
          base = quantity;
          amount = quantity * rule.perPieceAmount;
          break;
        case 'variant_pool':
        default:
          base = incentivePool;
          amount = incentivePool * (rule.percentage / 100.0);
          break;
      }

      final rounded = _r2(amount);
      if (rounded <= 0) return;

      results.add(
        ComputedIncentiveShare(
          roleCode: roleCode,
          roleName: rule.roleName,
          employeeId: emp.id,
          employeeName: emp.name,
          baseAmount: _r2(base),
          percentageApplied: rule.percentage,
          amount: rounded,
        ),
      );
    });

    return results;
  }
}
