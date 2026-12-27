import 'dart:convert';

import 'app_sync_store.dart';

class TrashItem {
  final String id;
  final String entityType; // bill, estimate, lead, category, item, variant, etc.
  final String label;
  final String subtitle;
  final Map<String, dynamic> payload;
  final DateTime deletedAt;
  final String deletedBy;

  const TrashItem({
    required this.id,
    required this.entityType,
    required this.label,
    this.subtitle = '',
    this.payload = const {},
    required this.deletedAt,
    this.deletedBy = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'entity_type': entityType,
    'label': label,
    'subtitle': subtitle,
    'payload': payload,
    'deleted_at': deletedAt.toIso8601String(),
    'deleted_by': deletedBy,
  };

  factory TrashItem.fromJson(Map<String, dynamic> j) => TrashItem(
    id: (j['id'] as String? ?? '').trim(),
    entityType: (j['entity_type'] as String? ?? 'other').trim().toLowerCase(),
    label: (j['label'] as String? ?? 'Deleted Item').trim(),
    subtitle: (j['subtitle'] as String? ?? '').trim(),
    payload: j['payload'] is Map
        ? Map<String, dynamic>.from(j['payload'] as Map)
        : const {},
    deletedAt:
        DateTime.tryParse(j['deleted_at'] as String? ?? '') ?? DateTime.now(),
    deletedBy: (j['deleted_by'] as String? ?? '').trim(),
  );
}

/// Synced Trash bin backed by Supabase `app_settings_store` via [AppSyncStore]
/// with local offline fallback.
class TrashStore {
  TrashStore._();

  static const String _storeKey = 'sj_trash_items_v1';
  static final List<TrashItem> _items = [];
  static bool _loaded = false;

  static List<TrashItem> get items => List.unmodifiable(_items);

  static Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    _loaded = true;
    try {
      final raw = await AppSyncStore.getString(_storeKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _items
            ..clear()
            ..addAll(
              decoded
                  .whereType<Map>()
                  .map((m) => TrashItem.fromJson(Map<String, dynamic>.from(m))),
            );
          _items.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
        }
      }
    } catch (_) {}
  }

  static Future<void> _persist() async {
    try {
      await AppSyncStore.setString(
        _storeKey,
        jsonEncode(_items.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<void> addItem({
    required String entityType,
    required String label,
    String subtitle = '',
    Map<String, dynamic> payload = const {},
    String deletedBy = '',
  }) async {
    await ensureLoaded();
    final item = TrashItem(
      id: '${DateTime.now().microsecondsSinceEpoch}_${entityType}_${label.hashCode}',
      entityType: entityType.toLowerCase(),
      label: label.trim().isEmpty ? 'Deleted $entityType' : label.trim(),
      subtitle: subtitle.trim(),
      payload: payload,
      deletedAt: DateTime.now(),
      deletedBy: deletedBy.trim(),
    );
    _items.insert(0, item);
    await _persist();
  }

  static Future<void> removePermanently(String id) async {
    await ensureLoaded();
    _items.removeWhere((e) => e.id == id);
    await _persist();
  }

  static Future<void> clearAll() async {
    await ensureLoaded();
    _items.clear();
    await _persist();
  }
}
