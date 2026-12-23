import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jewelllary/core/services/admin_calculators.dart';
import 'package:jewelllary/main.dart';

void main() {
  group('AdminBillingCalculator', () {
    test('calculates fixed-price item with VA %, discount %, and GST %', () {
      final line = AdminBillingCalculator.calculateLine(
        pricingMode: 'fixed',
        quantity: 2,
        weightGrams: 0,
        unitPrice: 1000,
        discountPercent: 10,
        valueAdditionPercent: 5,
        gstPercent: 3,
        incentivePerPiece: 50,
      );

      // gross = 2000, VA = 100, base = 2100, disc = 210, taxable = 1890, gst = 56.70
      expect(line.grossAmount, 2000.0);
      expect(line.valueAdditionAmount, 100.0);
      expect(line.discountAmount, 210.0);
      expect(line.taxableAmount, 1890.0);
      expect(line.gstAmount, 56.7);
      expect(line.finalAmount, 1946.7);
      expect(line.incentivePool, 100.0);
    });

    test('summarizes lines with configurable round-off', () {
      final l1 = AdminBillingCalculator.calculateLine(
        pricingMode: 'fixed',
        quantity: 1,
        weightGrams: 0,
        unitPrice: 1100,
        discountPercent: 0,
        valueAdditionPercent: 0,
        gstPercent: 3,
        incentivePerPiece: 100,
      );
      final summary = AdminBillingCalculator.summarize(
        [l1],
        roundToNearestRupee: true,
      );
      expect(summary.taxableAmount, 1100.0);
      expect(summary.gstAmount, 33.0);
      expect(summary.finalAmount, 1133.0);
      expect(summary.roundOff, 0.0);
    });
  });

  group('AdminIncentiveCalculator', () {
    test('distributes exact reference 100% pool across all 7 roles', () {
      const rules = [
        IncentiveRuleInput(
            roleCode: 'rm',
            roleName: 'RM – Admin',
            percentage: 0,
            perPieceAmount: 0,
            incentiveBase: 'variant_pool'),
        IncentiveRuleInput(
            roleCode: 'receptionist',
            roleName: 'Receptionist',
            percentage: 10,
            perPieceAmount: 0,
            incentiveBase: 'variant_pool'),
        IncentiveRuleInput(
            roleCode: 'consultant',
            roleName: 'Consultant',
            percentage: 20,
            perPieceAmount: 0,
            incentiveBase: 'variant_pool'),
        IncentiveRuleInput(
            roleCode: 'salesman',
            roleName: 'Salesman',
            percentage: 50,
            perPieceAmount: 0,
            incentiveBase: 'variant_pool'),
        IncentiveRuleInput(
            roleCode: 'helper',
            roleName: 'Helper',
            percentage: 9.5,
            perPieceAmount: 0,
            incentiveBase: 'variant_pool'),
        IncentiveRuleInput(
            roleCode: 'assembler',
            roleName: 'Assembler',
            percentage: 9.5,
            perPieceAmount: 0,
            incentiveBase: 'variant_pool'),
        IncentiveRuleInput(
            roleCode: 'cashier',
            roleName: 'Cashier',
            percentage: 1,
            perPieceAmount: 0,
            incentiveBase: 'variant_pool'),
      ];

      final shares = AdminIncentiveCalculator.distributeForBillItem(
        rules: rules,
        assignedByRole: {
          'rm': (id: '1', name: 'RM'),
          'receptionist': (id: '2', name: 'Rec'),
          'consultant': (id: '3', name: 'Cons'),
          'salesman': (id: '4', name: 'Sales'),
          'helper': (id: '5', name: 'Help'),
          'assembler': (id: '6', name: 'Asm'),
          'cashier': (id: '7', name: 'Cash'),
        },
        itemId: 'item_1',
        quantity: 1,
        incentivePool: 1000,
        taxableAmount: 10000,
        finalAmount: 10300,
      );

      final total = shares.fold(0.0, (s, x) => s + x.amount);
      expect(total, 1000.0);
      expect(shares.firstWhere((s) => s.roleCode == 'salesman').amount, 500.0);
      expect(shares.firstWhere((s) => s.roleCode == 'helper').amount, 95.0);
      expect(shares.firstWhere((s) => s.roleCode == 'cashier').amount, 10.0);
    });
  });

  testWidgets('Admin Panel boots straight into static Dashboard without Supabase',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: SubhashJewellersAdminApp()));
    await tester.pumpAndSettle();

    expect(find.text('Subhash Jewellers'), findsWidgets);
    expect(find.text("Today's Total Sales"), findsOneWidget);
    expect(find.text('Quick Bill'), findsOneWidget);
  });
}
