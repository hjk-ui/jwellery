import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jewelllary/features/billing/billing_admin_screen.dart';
import 'package:jewelllary/features/leads/lead_bill_index_summary.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('billed lead summary shows current bill and version count', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    for (var i = 0; i < 10; i++) {
      await BillVersionStore.recordVersion(
        billId: 'bill-index-test',
        amount: 1000,
        qty: 10,
        userName: 'seema',
        billerName: 'aman',
        cashierName: 'mukesh sir',
        items: const [],
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: LeadBillIndexSummary(
              bill: const {
                'id': 'bill-index-test',
                'bill_number': '1000',
                'bill_date': '2026-12-27T11:11:00',
                'final_amount': 1000,
                'bill_items': [
                  {'piece_count': 10, 'quantity': 10},
                ],
              },
              employeeNames: const {},
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('Bill no 1000'), findsOneWidget);
    expect(find.text('10 pc'), findsOneWidget);
    expect(find.text('1000'), findsOneWidget);
    expect(find.text('aman'), findsOneWidget);
    expect(find.text('mukesh sir'), findsOneWidget);
    expect(find.text('seema'), findsOneWidget);
    expect(find.text('versions 10'), findsOneWidget);
  });
}
