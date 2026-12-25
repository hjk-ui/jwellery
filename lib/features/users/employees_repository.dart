import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../auth/auth_repository.dart';
import 'employee_model.dart';

class EmployeesRepository {
  const EmployeesRepository();

  Future<List<EmployeeModel>> fetchAll() async {
    final rows = await SupabaseService.client
        .from('employees')
        .select('*, roles(name, code)')
        .order('full_name');
    final mapped = List<Map<String, dynamic>>.from(rows as List);
    StaffLoginDirectory.saveFromEmployees(mapped);
    return mapped.map((r) => EmployeeModel.fromJson(r)).toList();
  }

  Future<String> save({String? id, required EmployeeModel employee}) async {
    if (id == null) {
      final inserted = await SupabaseService.client
          .from('employees')
          .insert(employee.toPayload())
          .select('id')
          .single();
      return inserted['id'] as String;
    } else {
      await SupabaseService.client
          .from('employees')
          .update(employee.toPayload())
          .eq('id', id);
      return id;
    }
  }

  Future<void> toggleActive(String id, bool isActive) async {
    await SupabaseService.client
        .from('employees')
        .update({'is_active': isActive}).eq('id', id);
  }

  Future<void> approveEmployee({
    required String id,
    required String? roleId,
  }) async {
    await SupabaseService.client.from('employees').update({
      'is_active': true,
      'role_id': roleId,
    }).eq('id', id);
  }

  Future<void> deleteEmployee(String id) async {
    await SupabaseService.client.from('employees').delete().eq('id', id);
  }
}

final employeesRepositoryProvider = Provider<EmployeesRepository>(
  (ref) => const EmployeesRepository(),
);

final employeesListProvider = FutureProvider<List<EmployeeModel>>((ref) {
  return ref.read(employeesRepositoryProvider).fetchAll();
});
