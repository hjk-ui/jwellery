import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';

class CategoryModel {
  final String id;
  final String name;
  final String description;
  final bool isActive;

  const CategoryModel({
    required this.id,
    required this.name,
    this.description = '',
    this.isActive = true,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) => CategoryModel(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        description: json['description'] as String? ?? '',
        isActive: json['is_active'] as bool? ?? true,
      );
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
    required String description,
    required bool isActive,
  }) async {
    final payload = {
      'name': name.trim(),
      'description': description.trim(),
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

class CategoriesAdminScreen extends ConsumerWidget {
  const CategoriesAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(categoriesListProvider);

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        title: const Text('Category Master'),
        actions: const [AdminDrawerMenuButton()],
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
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(categoriesListProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final c = list[idx];
                return Card(
                  child: ListTile(
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        AdminStatusBadge.active(c.isActive),
                      ],
                    ),
                    subtitle: c.description.isNotEmpty
                        ? Text(c.description,
                            style: const TextStyle(fontSize: 12))
                        : null,
                    trailing: IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _showDialog(context, ref, existing: c),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _showDialog(
    BuildContext context,
    WidgetRef ref, {
    CategoryModel? existing,
  }) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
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
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description'),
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
                        description: descCtrl.text,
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
