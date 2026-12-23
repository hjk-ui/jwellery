import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/admin_static_store.dart';
import 'item_models.dart';

class ItemsRepository {
  const ItemsRepository();

  Future<List<ItemModel>> fetchItems() async {
    final store = AdminStaticStore.instance;
    return store.items.map((i) {
      final cat = store.findById(store.categories, i['category_id'] as String?);
      return ItemModel.fromJson({
        ...i,
        'categories': cat == null ? null : {'name': cat['name']},
      });
    }).toList();
  }

  Future<void> saveItem({
    String? id,
    required String categoryId,
    required String name,
    required String hsnCode,
    required double gstPercent,
    required String description,
    required bool isActive,
  }) async {
    final store = AdminStaticStore.instance;
    final payload = {
      'category_id': categoryId,
      'name': name.trim(),
      'hsn_code': hsnCode.trim(),
      'gst_percent': gstPercent,
      'description': description.trim(),
      'is_active': isActive,
    };
    if (id == null) {
      store.items.add({'id': store.nextId(), ...payload});
    } else {
      final row = store.findById(store.items, id);
      if (row != null) row.addAll(payload);
    }
  }

  Future<List<VariantModel>> fetchVariants({String? itemId}) async {
    final store = AdminStaticStore.instance;
    return store.variants
        .where((v) => itemId == null || v['item_id'] == itemId)
        .map((v) {
      final cat = store.findById(store.categories, v['category_id'] as String?);
      final item = store.findById(store.items, v['item_id'] as String?);
      return VariantModel.fromJson({
        ...v,
        'categories': cat == null ? null : {'name': cat['name']},
        'items': item == null
            ? null
            : {'name': item['name'], 'hsn_code': item['hsn_code']},
      });
    }).toList();
  }

  Future<void> saveVariant({
    String? id,
    required String categoryId,
    required String itemId,
    required String variantName,
    required String pricingMode,
    required double rate,
    required double discountPercent,
    required double valueAdditionPercent,
    required String unit,
    required double gstPercent,
    required double incentivePerPiece,
    required double weightGrams,
    required double availableQty,
    required bool isActive,
  }) async {
    final store = AdminStaticStore.instance;
    final payload = {
      'category_id': categoryId,
      'item_id': itemId,
      'variant_name': variantName.trim(),
      'pricing_mode': pricingMode,
      'rate': rate,
      'discount_percent': discountPercent,
      'value_addition_percent': valueAdditionPercent,
      'unit': unit.trim().toUpperCase(),
      'gst_percent': gstPercent,
      'incentive_per_piece': incentivePerPiece,
      'weight_grams': weightGrams,
      'available_qty': availableQty,
      'is_active': isActive,
    };

    if (id == null) {
      final vid = store.nextId();
      store.variants.add({'id': vid, ...payload});
      store.inventory.add({
        'id': 'inv_$vid',
        'variant_id': vid,
        'quantity': availableQty,
        'low_stock_threshold': 5.0,
      });
      if (availableQty > 0) {
        store.inventoryTransactions.insert(0, {
          'id': store.nextId(),
          'variant_id': vid,
          'tx_type': 'stock_in',
          'quantity_change': availableQty,
          'balance_after': availableQty,
          'reference_type': 'opening_stock',
          'notes': 'Opening stock on variant creation',
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    } else {
      final v = store.findById(store.variants, id);
      if (v != null) v.addAll(payload);
      final inv =
          store.inventory.where((x) => x['variant_id'] == id).firstOrNull;
      if (inv != null) inv['quantity'] = availableQty;
    }
  }
}

final itemsRepositoryProvider = Provider<ItemsRepository>(
  (ref) => const ItemsRepository(),
);

final itemsListProvider = FutureProvider<List<ItemModel>>((ref) {
  return ref.read(itemsRepositoryProvider).fetchItems();
});

final variantsListProvider = FutureProvider<List<VariantModel>>((ref) {
  return ref.read(itemsRepositoryProvider).fetchVariants();
});
