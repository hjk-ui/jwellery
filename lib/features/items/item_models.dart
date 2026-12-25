import 'dart:convert';

class ItemModel {
  final String id;
  final String categoryId;
  final String categoryName;
  final String name;
  final String hsnCode;
  final double gstPercent;
  final String description;
  final bool isActive;

  const ItemModel({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.hsnCode,
    required this.gstPercent,
    this.description = '',
    this.isActive = true,
  });

  factory ItemModel.fromJson(Map<String, dynamic> json) {
    final cat = json['categories'] as Map<String, dynamic>?;
    return ItemModel(
      id: json['id'] as String,
      categoryId: json['category_id'] as String? ?? '',
      categoryName: cat?['name'] as String? ?? '',
      name: json['name'] as String? ?? '',
      hsnCode: json['hsn_code'] as String? ?? '',
      gstPercent: (json['gst_percent'] as num?)?.toDouble() ?? 3.0,
      description: json['description'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class VariantModel {
  final String id;
  final String categoryId;
  final String categoryName;
  final String itemId;
  final String itemName;
  final String hsnCode;
  final String variantName;
  final String pricingMode; // 'fixed' | 'weight'
  final double rate;
  final double discountPercent;
  final double valueAdditionPercent;
  final String unit;
  final double gstPercent;
  final double incentivePerPiece;
  final double weightGrams;
  final double availableQty;
  final bool isActive;

  const VariantModel({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.itemId,
    required this.itemName,
    required this.hsnCode,
    required this.variantName,
    this.pricingMode = 'fixed',
    required this.rate,
    this.discountPercent = 0,
    this.valueAdditionPercent = 0,
    this.unit = 'PC',
    this.gstPercent = 3.0,
    this.incentivePerPiece = 0,
    this.weightGrams = 0,
    this.availableQty = 0,
    this.isActive = true,
  });

  factory VariantModel.fromJson(Map<String, dynamic> json) {
    final cat = json['categories'] as Map<String, dynamic>?;
    final item = json['items'] as Map<String, dynamic>?;
    String catHsn = '';
    final catDesc = (cat?['description'] as String? ?? '').trim();
    if (catDesc.startsWith('{')) {
      try {
        final decoded = jsonDecode(catDesc);
        if (decoded is Map<String, dynamic>) {
          catHsn = (decoded['hsn'] as String? ?? '').trim();
        }
      } catch (_) {}
    }
    final itemHsn = (item?['hsn_code'] as String? ?? '').trim();
    return VariantModel(
      id: json['id'] as String,
      categoryId: json['category_id'] as String? ?? '',
      categoryName: cat?['name'] as String? ?? '',
      itemId: json['item_id'] as String? ?? '',
      itemName: item?['name'] as String? ?? '',
      hsnCode: catHsn.isNotEmpty ? catHsn : itemHsn,
      variantName: json['variant_name'] as String? ?? '',
      pricingMode: json['pricing_mode'] as String? ?? 'fixed',
      rate: (json['rate'] as num?)?.toDouble() ?? 0,
      discountPercent: (json['discount_percent'] as num?)?.toDouble() ?? 0,
      valueAdditionPercent:
          (json['value_addition_percent'] as num?)?.toDouble() ?? 0,
      unit: json['unit'] as String? ?? 'PC',
      gstPercent: (json['gst_percent'] as num?)?.toDouble() ?? 3.0,
      incentivePerPiece: (json['incentive_per_piece'] as num?)?.toDouble() ?? 0,
      weightGrams: (json['weight_grams'] as num?)?.toDouble() ?? 0,
      availableQty: (json['available_qty'] as num?)?.toDouble() ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toDraftJson() => {
    'id': id,
    'category_id': categoryId,
    'category_name': categoryName,
    'item_id': itemId,
    'item_name': itemName,
    'hsn_code': hsnCode,
    'variant_name': variantName,
    'pricing_mode': pricingMode,
    'rate': rate,
    'discount_percent': discountPercent,
    'value_addition_percent': valueAdditionPercent,
    'unit': unit,
    'gst_percent': gstPercent,
    'incentive_per_piece': incentivePerPiece,
    'weight_grams': weightGrams,
    'available_qty': availableQty,
    'is_active': isActive,
  };

  factory VariantModel.fromDraftJson(Map<String, dynamic> json) => VariantModel(
    id: json['id'] as String? ?? '',
    categoryId: json['category_id'] as String? ?? '',
    categoryName: json['category_name'] as String? ?? '',
    itemId: json['item_id'] as String? ?? '',
    itemName: json['item_name'] as String? ?? '',
    hsnCode: json['hsn_code'] as String? ?? '',
    variantName: json['variant_name'] as String? ?? '',
    pricingMode: json['pricing_mode'] as String? ?? 'fixed',
    rate: (json['rate'] as num?)?.toDouble() ?? 0,
    discountPercent: (json['discount_percent'] as num?)?.toDouble() ?? 0,
    valueAdditionPercent:
        (json['value_addition_percent'] as num?)?.toDouble() ?? 0,
    unit: json['unit'] as String? ?? 'PC',
    gstPercent: (json['gst_percent'] as num?)?.toDouble() ?? 3.0,
    incentivePerPiece: (json['incentive_per_piece'] as num?)?.toDouble() ?? 0,
    weightGrams: (json['weight_grams'] as num?)?.toDouble() ?? 0,
    availableQty: (json['available_qty'] as num?)?.toDouble() ?? 0,
    isActive: json['is_active'] as bool? ?? true,
  );
}
