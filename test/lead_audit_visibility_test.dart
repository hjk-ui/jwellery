import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jewelllary/features/auth/auth_provider.dart';
import 'package:jewelllary/features/billing/billing_admin_screen.dart';
import 'package:jewelllary/features/leads/lead_lost_screen.dart';
import 'package:jewelllary/features/leads/leads_screen.dart';
import 'package:jewelllary/features/users/employees_repository.dart';

class _TestAuthNotifier extends AdminAuthNotifier {
  @override
  AuthState build() => const AuthState(status: AuthStatus.authenticated);
}

class _TestLeadsRepository extends LeadsRepository {
  bool requested = false;

  @override
  Future<void> requestLostApproval({
    required LeadModel lead,
    required String reason,
    required String requestedBy,
    required List<String> assignedEmployeeIds,
  }) async {
    requested = true;
  }

  @override
  Future<List<LeadModel>> fetchAll() async => const [];
}

void main() {
  testWidgets('Audit replaces Mark Lost after a Lost request is submitted', (
    tester,
  ) async {
    final repository = _TestLeadsRepository();
    final lead = LeadModel(
      id: 'lead-1',
      leadNumber: 'LD-1',
      leadDate: DateTime(2026, 12, 27),
      customerName: 'Customer',
      customerPhone: '1234567890',
      requirement: 'Ring',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminAuthProvider.overrideWith(_TestAuthNotifier.new),
          leadsRepositoryProvider.overrideWithValue(repository),
          billsListProvider.overrideWith((ref) async => const []),
          employeesListProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(home: LeadLostScreen(lead: lead)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('mark lost'), findsOneWidget);
    expect(find.text('audit'), findsNothing);

    await tester.ensureVisible(find.text('mark lost'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('mark lost'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Customer cancelled');
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(repository.requested, isTrue);
    expect(find.text('mark lost'), findsNothing);
    expect(find.text('audit'), findsOneWidget);
  });
}
