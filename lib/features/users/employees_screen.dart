import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/widgets/admin_widgets.dart';
import 'employee_form_screen.dart';
import 'employees_repository.dart';

class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final empAsync = ref.watch(employeesListProvider);
    final q = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Employees (Admin Only)')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const EmployeeFormScreen()),
        ),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add Employee'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search employee name, phone or role...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: empAsync.when(
              loading: () => const AdminLoadingView(),
              error: (e, _) => AdminErrorView(
                error: e.toString(),
                onRetry: () => ref.invalidate(employeesListProvider),
              ),
              data: (list) {
                final filtered = list.where((e) {
                  if (q.isEmpty) return true;
                  return e.fullName.toLowerCase().contains(q) ||
                      e.phone.toLowerCase().contains(q) ||
                      (e.roleName ?? '').toLowerCase().contains(q);
                }).toList();

                if (filtered.isEmpty) {
                  return AdminEmptyView(
                    icon: Icons.badge_outlined,
                    title: 'No employees found',
                    subtitle:
                        'Add staff records with KYC docs (Aadhaar, PAN) for teams, leads, and incentives.',
                    actionLabel: 'Add Employee',
                    onAction: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const EmployeeFormScreen(),
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(employeesListProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 90),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final e = filtered[idx];
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: e.isActive
                                ? AdminColors.goldSoft
                                : AdminColors.surfaceAlt,
                            child: Text(
                              e.fullName.isNotEmpty
                                  ? e.fullName.characters.first.toUpperCase()
                                  : '?',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: e.isActive
                                    ? AdminColors.goldDark
                                    : AdminColors.muted,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  e.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              AdminStatusBadge.active(e.isActive),
                            ],
                          ),
                          subtitle: Text(
                            '${e.roleName ?? "No Role"}  •  ${e.phone}\n${e.aadhaarNumber.isNotEmpty ? "Aadhaar ✓" : "Aadhaar -"}  •  ${e.panNumber.isNotEmpty ? "PAN ✓" : "PAN -"}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    EmployeeFormScreen(existing: e),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
