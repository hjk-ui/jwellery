import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../items/items_repository.dart';

class CategoryModel {
  final String id;
  final String name;
  final String description;
  final String hsnCode;
  final double gstPercent;
  final bool isActive;

  const CategoryModel({
    required this.id,
    required this.name,
    this.description = '',
    this.hsnCode = '',
    this.gstPercent = 3.0,
    this.isActive = true,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawDesc = json['description'] as String? ?? '';
    String parsedHsn = (json['hsn_code'] as String? ?? '').trim();
    double parsedGst = (json['gst_percent'] as num?)?.toDouble() ?? 3.0;
    if (rawDesc.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(rawDesc);
        if (decoded is Map<String, dynamic>) {
          if (parsedHsn.isEmpty) {
            parsedHsn = (decoded['hsn'] as String? ?? '').trim();
          }
          if (decoded['gst'] != null) {
            parsedGst = (decoded['gst'] as num).toDouble();
          }
        }
      } catch (_) {}
    }
    return CategoryModel(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: rawDesc,
      hsnCode: parsedHsn,
      gstPercent: parsedGst,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class CategoriesRepository {
  const CategoriesRepository();

  Future<List<CategoryModel>> fetchAll() async {
    final rows = await SupabaseService.client
        .from('categories')
        .select()
        .order('name');
    return (rows as List)
        .map((r) => CategoryModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> save({
    String? id,
    required String name,
    String description = '',
    String hsnCode = '',
    double gstPercent = 3.0,
    required bool isActive,
  }) async {
    final encodedMeta = jsonEncode({
      'hsn': hsnCode.trim(),
      'gst': gstPercent,
    });
    final payload = {
      'name': name.trim(),
      'description': encodedMeta,
      'is_active': isActive,
    };
    if (id == null) {
      await SupabaseService.client.from('categories').insert(payload);
    } else {
      await SupabaseService.client
          .from('categories')
          .update(payload)
          .eq('id', id);
    }
  }

  Future<void> deleteCategory(String id) async {
    final c = SupabaseService.client;
    final vars =
        await c.from('item_variants').select('id').eq('category_id', id);
    for (final v in (vars as List)) {
      final vid = v['id'] as String;
      await c.from('inventory_transactions').delete().eq('variant_id', vid);
      await c.from('inventory').delete().eq('variant_id', vid);
    }
    await c.from('item_variants').delete().eq('category_id', id);
    await c.from('items').delete().eq('category_id', id);
    await c.from('categories').delete().eq('id', id);
  }
}

final categoriesRepositoryProvider = Provider<CategoriesRepository>(
  (ref) => const CategoriesRepository(),
);

final categoriesListProvider = FutureProvider<List<CategoryModel>>((ref) {
  return ref.read(categoriesRepositoryProvider).fetchAll();
});

class CategoriesAdminScreen extends ConsumerStatefulWidget {
  const CategoriesAdminScreen({super.key});

  @override
  ConsumerState<CategoriesAdminScreen> createState() =>
      _CategoriesAdminScreenState();
}

class _CategoriesAdminScreenState extends ConsumerState<CategoriesAdminScreen> {
  final _searchCtrl = TextEditingController();
  bool? _activeFilter; // null = All, true = Active, false = Inactive

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(categoriesListProvider);
    final q = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: const Text('Category Master'),
        actions: const [BackButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Category'),
      ),
      body: async.when(
        loading: () => const AdminLoadingView(),
        error: (e, _) => AdminErrorView(
          error: e.toString(),
          onRetry: () => ref.invalidate(categoriesListProvider),
        ),
        data: (list) {
          if (list.isEmpty) {
            return AdminEmptyView(
              icon: Icons.category_outlined,
              title: 'No categories yet',
              subtitle:
                  'Create Gold, Silver, Diamond, Artificial, MMTC Gold, MMTC Silver.',
              actionLabel: 'Add Category',
              onAction: () => _showDialog(context, ref),
            );
          }

          final filtered = list.where((c) {
            if (_activeFilter != null && c.isActive != _activeFilter) {
              return false;
            }
            if (q.isNotEmpty) {
              final matchesName = c.name.toLowerCase().contains(q);
              final matchesHsn = c.hsnCode.toLowerCase().contains(q);
              final matchesGst = c.gstPercent.toString().contains(q);
              if (!matchesName && !matchesHsn && !matchesGst) return false;
            }
            return true;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search category by name, HSN or GST...',
                        isDense: true,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchCtrl.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _filterChip('All (${list.length})', null),
                        const SizedBox(width: 6),
                        _filterChip(
                          'Active (${list.where((c) => c.isActive).length})',
                          true,
                        ),
                        const SizedBox(width: 6),
                        _filterChip(
                          'Inactive (${list.where((c) => !c.isActive).length})',
                          false,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => ref.invalidate(categoriesListProvider),
                  child: filtered.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 60),
                            Center(
                              child: Text(
                                'No categories match your filter.',
                                style: TextStyle(color: AdminColors.muted),
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, idx) {
                            final c = filtered[idx];
                            final sNo = idx + 1;
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: AdminColors.goldSoft,
                                  child: Text(
                                    '$sNo',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: AdminColors.goldDark,
                                    ),
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        c.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    AdminStatusBadge.active(c.isActive),
                                  ],
                                ),
                                subtitle: Text(
                                  'HSN: ${c.hsnCode.isEmpty ? "-" : c.hsnCode}  •  GST: ${c.gstPercent}%',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: IconButton(
                                  tooltip: 'Edit',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => confirmEditWithSnackBar(
                                    context,
                                    label: c.name,
                                    onConfirm: () =>
                                        _showDialog(context, ref, existing: c),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _filterChip(String label, bool? activeVal) {
    final selected = _activeFilter == activeVal;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? AdminColors.goldDark : AdminColors.charcoal,
        ),
      ),
      selected: selected,
      selectedColor: AdminColors.goldSoft,
      onSelected: (_) => setState(() => _activeFilter = activeVal),
    );
  }

  void _showDialog(
    BuildContext context,
    WidgetRef ref, {
    CategoryModel? existing,
  }) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final hsnCtrl = TextEditingController(text: existing?.hsnCode ?? '');
    final gstCtrl = TextEditingController(
      text: (existing?.gstPercent ?? 3.0).toString(),
    );
    bool active = existing?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add Category' : 'Edit Category'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Category Name *'),
                  validator: (v) => AppValidators.requiredField(v, 'Name'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: hsnCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'HSN Code',
                    hintText: 'e.g. 7114',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: gstCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'GST Rate (%)',
                    hintText: 'e.g. 3',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: active,
                  onChanged: (v) => setLocal(() => active = v),
                ),
              ],
            ),
          ),
          actions: [
            if (existing != null)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AdminColors.danger,
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete'),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: ctx,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Delete Category?'),
                      content: Text(
                        'Delete "${existing.name}" and its items/variants?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dCtx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AdminColors.danger,
                          ),
                          onPressed: () => Navigator.of(dCtx).pop(true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  try {
                    await ref
                        .read(categoriesRepositoryProvider)
                        .deleteCategory(existing.id);
                    ref.invalidate(categoriesListProvider);
                    ref.invalidate(itemsListProvider);
                    ref.invalidate(variantsListProvider);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${existing.name} deleted.')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(SupabaseService.readableError(e)),
                        ),
                      );
                    }
                  }
                },
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await ref.read(categoriesRepositoryProvider).save(
                        id: existing?.id,
                        name: nameCtrl.text,
                        hsnCode: hsnCtrl.text,
                        gstPercent: double.tryParse(gstCtrl.text.trim()) ?? 3.0,
                        isActive: active,
                      );
                  ref.invalidate(categoriesListProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(SupabaseService.readableError(e)),
                      ),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
