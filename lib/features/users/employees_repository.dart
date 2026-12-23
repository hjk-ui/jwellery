import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/admin_static_store.dart';
import 'employee_model.dart';

class EmployeesRepository {
  const EmployeesRepository();

  Future<List<EmployeeModel>> fetchAll() async {
    final store = AdminStaticStore.instance;
    return store.employees.map((e) {
      final role = store.findById(store.roles, e['role_id'] as String?);
      return EmployeeModel.fromJson({
        ...e,
        'roles': role == null
            ? null
            : {'name': role['name'], 'code': role['code']},
      });
    }).toList();
  }

  Future<void> save({String? id, required EmployeeModel employee}) async {
    final store = AdminStaticStore.instance;
    if (id == null) {
      store.employees.add({'id': store.nextId(), ...employee.toPayload()});
    } else {
      final row = store.findById(store.employees, id);
      if (row != null) row.addAll(employee.toPayload());
    }
  }

  Future<void> toggleActive(String id, bool isActive) async {
    final row = AdminStaticStore.instance
        .findById(AdminStaticStore.instance.employees, id);
    if (row != null) row['is_active'] = isActive;
  }
}

final employeesRepositoryProvider = Provider<EmployeesRepository>(
  (ref) => const EmployeesRepository(),
);

final employeesListProvider = FutureProvider<List<EmployeeModel>>((ref) {
  return ref.read(employeesRepositoryProvider).fetchAll();
});
