import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import 'item_models.dart';

class ItemsRepository {
  const ItemsRepository();

  Future<List<ItemModel>> fetchItems() async {
    final rows = await SupabaseService.client
        .from('items')
        .select('*, categories(name, description)')
        .order('name');
    return (rows as List)
        .map((r) => ItemModel.fromJson(r as Map<String, dynamic>))
        .toList();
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
    final payload = {
      'category_id': categoryId,
      'name': name.trim(),
      'hsn_code': hsnCode.trim(),
      'gst_percent': gstPercent,
      'description': description.trim(),
      'is_active': isActive,
    };
    if (id == null) {
      await SupabaseService.client.from('items').insert(payload);
    } else {
      await SupabaseService.client.from('items').update(payload).eq('id', id);
    }
  }

  Future<List<VariantModel>> fetchVariants({String? itemId}) async {
    var query = SupabaseService.client
        .from('item_variants')
        .select('*, categories(name, description), items(name, hsn_code)');
    if (itemId != null) {
      query = query.eq('item_id', itemId);
    }
    final rows = await query.order('variant_name');
    return (rows as List)
        .map((r) => VariantModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<String> saveVariant({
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
    final c = SupabaseService.client;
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
      final created = await c
          .from('item_variants')
          .insert(payload)
          .select('id')
          .single();
      final vid = created['id'] as String;
      await c.from('inventory').upsert({
        'variant_id': vid,
        'quantity': availableQty,
        'low_stock_threshold': 5,
      }, onConflict: 'variant_id');
      if (availableQty > 0) {
        await c.from('inventory_transactions').insert({
          'variant_id': vid,
          'tx_type': 'stock_in',
          'quantity_change': availableQty,
          'balance_after': availableQty,
          'reference_type': 'opening_stock',
          'notes': 'Opening stock on variant creation',
        });
      }
      return vid;
    } else {
      await c.from('item_variants').update(payload).eq('id', id);
      await c.from('inventory').upsert({
        'variant_id': id,
        'quantity': availableQty,
      }, onConflict: 'variant_id');
      return id;
    }
  }

  Future<bool> isVariantUsedInBill(String variantId) async {
    final rows = await SupabaseService.client
        .from('bill_items')
        .select('id')
        .eq('variant_id', variantId)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  Future<bool> isItemUsedInBill(String itemId) async {
    final rows = await SupabaseService.client
        .from('bill_items')
        .select('id')
        .eq('item_id', itemId)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  Future<bool> isCategoryUsedInBill(String categoryId) async {
    final rows = await SupabaseService.client
        .from('bill_items')
        .select('id')
        .eq('category_id', categoryId)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  Future<void> deleteVariant(String id) async {
    final c = SupabaseService.client;
    await c.from('inventory_transactions').delete().eq('variant_id', id);
    await c.from('inventory').delete().eq('variant_id', id);
    await c.from('item_variants').delete().eq('id', id);
  }

  Future<void> deleteItem(String id) async {
    final c = SupabaseService.client;
    final vars =
        await c.from('item_variants').select('id').eq('item_id', id);
    for (final v in (vars as List)) {
      final vid = v['id'] as String;
      await c.from('inventory_transactions').delete().eq('variant_id', vid);
      await c.from('inventory').delete().eq('variant_id', vid);
    }
    await c.from('item_variants').delete().eq('item_id', id);
    await c.from('items').delete().eq('id', id);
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
