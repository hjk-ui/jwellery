import 'dart:convert';

import 'app_sync_store.dart';

/// A single edit/change record displayed in the global Edit History screen.
///
/// Categories:
/// `leads` | `estimate` | `sales` | `inventory` | `staff` | `account` | `other`
class EditHistoryEntry {
  final String id;
  final String category;
  final String action;
  final String title;
  final String changes;
  final String changedBy;
  final DateTime changedAt;

  const EditHistoryEntry({
    required this.id,
    required this.category,
    required this.action,
    required this.title,
    this.changes = '',
    this.changedBy = '',
    required this.changedAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'action': action,
    'title': title,
    'changes': changes,
    'changed_by': changedBy,
    'changed_at': changedAt.toIso8601String(),
  };

  factory EditHistoryEntry.fromJson(Map<String, dynamic> j) => EditHistoryEntry(
    id: (j['id'] as String? ?? '').trim(),
    category: _normalizeCategory(j['category'] as String? ?? 'other'),
    action: (j['action'] as String? ?? 'Updated').trim(),
    title: (j['title'] as String? ?? 'Change').trim(),
    changes: (j['changes'] as String? ?? '').trim(),
    changedBy: (j['changed_by'] as String? ?? '').trim(),
    changedAt:
        DateTime.tryParse(j['changed_at'] as String? ?? '') ?? DateTime.now(),
  );

  static String _normalizeCategory(String raw) {
    final c = raw.trim().toLowerCase();
    return switch (c) {
      'lead' || 'leads' => 'leads',
      'estimate' || 'estimates' || 'draft' => 'estimate',
      'sale' || 'sales' || 'bill' || 'bills' || 'payment' => 'sales',
      'inventory' || 'category' || 'item' || 'variant' || 'stock' => 'inventory',
      'staff' || 'employee' || 'role' || 'team' || 'user' => 'staff',
      'account' || 'accounts' || 'party' || 'rate' || 'rates' => 'account',
      _ => 'other',
    };
  }
}

/// Synced Edit History log backed by Supabase `app_settings_store` via
/// [AppSyncStore] with local offline fallback.
class EditHistoryStore {
  EditHistoryStore._();

  static const String _storeKey = 'sj_edit_history_v1';
  static const int _maxEntries = 300;
  static final List<EditHistoryEntry> _entries = [];
  static bool _loaded = false;

  static List<EditHistoryEntry> get entries => List.unmodifiable(_entries);

  static Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    _loaded = true;
    try {
      final raw = await AppSyncStore.getString(_storeKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _entries
            ..clear()
            ..addAll(
              decoded.whereType<Map>().map(
                (m) => EditHistoryEntry.fromJson(Map<String, dynamic>.from(m)),
              ),
            );
          _entries.sort((a, b) => b.changedAt.compareTo(a.changedAt));
        }
      }
    } catch (_) {}
  }

  static Future<void> _persist() async {
    try {
      await AppSyncStore.setString(
        _storeKey,
        jsonEncode(_entries.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Records a change without ever throwing so callers never fail a save/delete.
  static Future<void> log({
    required String category,
    required String action,
    required String title,
    String changes = '',
    String changedBy = '',
  }) async {
    try {
      await ensureLoaded();
      final cat = EditHistoryEntry._normalizeCategory(category);
      final entry = EditHistoryEntry(
        id: '${DateTime.now().microsecondsSinceEpoch}_${cat}_${title.hashCode}',
        category: cat,
        action: action.trim().isEmpty ? 'Updated' : action.trim(),
        title: title.trim().isEmpty ? 'Change' : title.trim(),
        changes: changes.trim(),
        changedBy: changedBy.trim(),
        changedAt: DateTime.now(),
      );
      _entries.insert(0, entry);
      if (_entries.length > _maxEntries) {
        _entries.removeRange(_maxEntries, _entries.length);
      }
      await _persist();
    } catch (_) {}
  }
}
