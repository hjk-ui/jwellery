import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/push_notification_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../items/items_repository.dart';

class RateHistoryPoint {
  final double rate;
  final DateTime updatedAt;
  final String updatedBy;

  const RateHistoryPoint({
    required this.rate,
    required this.updatedAt,
    required this.updatedBy,
  });

  Map<String, dynamic> toJson() => {
    'rate': rate,
    'updated_at': updatedAt.toIso8601String(),
    'updated_by': updatedBy,
  };

  factory RateHistoryPoint.fromJson(Map<String, dynamic> j) => RateHistoryPoint(
    rate: (j['rate'] as num?)?.toDouble() ?? 0,
    updatedAt:
        DateTime.tryParse(j['updated_at'] as String? ?? '') ?? DateTime.now(),
    updatedBy: j['updated_by'] as String? ?? 'Admin',
  );
}

class RateEntry {
  final String id;
  final String category;
  final String commodity;
  final String unit; // '/gr' or '/pc'
  final double todayRate;
  final DateTime todayUpdatedAt;
  final String todayUpdatedBy;
  final double? historyRate;
  final DateTime? historyUpdatedAt;
  final String? historyUpdatedBy;
  final List<RateHistoryPoint> historyLog;

  const RateEntry({
    required this.id,
    required this.category,
    required this.commodity,
    required this.unit,
    required this.todayRate,
    required this.todayUpdatedAt,
    required this.todayUpdatedBy,
    this.historyRate,
    this.historyUpdatedAt,
    this.historyUpdatedBy,
    this.historyLog = const [],
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'commodity': commodity,
    'unit': unit,
    'today_rate': todayRate,
    'today_updated_at': todayUpdatedAt.toIso8601String(),
    'today_updated_by': todayUpdatedBy,
    'history_rate': historyRate,
    'history_updated_at': historyUpdatedAt?.toIso8601String(),
    'history_updated_by': historyUpdatedBy,
    'history_log': historyLog.map((e) => e.toJson()).toList(),
  };

  factory RateEntry.fromJson(Map<String, dynamic> j) {
    final rawLog = j['history_log'] as List?;
    final parsedLog = rawLog != null
        ? rawLog
              .map(
                (e) => RateHistoryPoint.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList()
        : <RateHistoryPoint>[];
    final hRate = (j['history_rate'] as num?)?.toDouble();
    final hAt = j['history_updated_at'] != null
        ? DateTime.tryParse(j['history_updated_at'] as String)
        : null;
    final hBy = j['history_updated_by'] as String?;
    if (parsedLog.isEmpty && hRate != null && hAt != null) {
      parsedLog.add(
        RateHistoryPoint(
          rate: hRate,
          updatedAt: hAt,
          updatedBy: hBy ?? 'Admin',
        ),
      );
    }
    return RateEntry(
      id: j['id'] as String? ?? '',
      category: j['category'] as String? ?? '',
      commodity: j['commodity'] as String? ?? '',
      unit: j['unit'] as String? ?? '/gr',
      todayRate: (j['today_rate'] as num?)?.toDouble() ?? 0,
      todayUpdatedAt:
          DateTime.tryParse(j['today_updated_at'] as String? ?? '') ??
          DateTime.now(),
      todayUpdatedBy: j['today_updated_by'] as String? ?? 'Admin',
      historyRate: hRate,
      historyUpdatedAt: hAt,
      historyUpdatedBy: hBy,
      historyLog: parsedLog,
    );
  }

  RateEntry copyWith({
    String? category,
    String? commodity,
    String? unit,
    double? todayRate,
    DateTime? todayUpdatedAt,
    String? todayUpdatedBy,
    double? historyRate,
    DateTime? historyUpdatedAt,
    String? historyUpdatedBy,
    List<RateHistoryPoint>? historyLog,
  }) => RateEntry(
    id: id,
    category: category ?? this.category,
    commodity: commodity ?? this.commodity,
    unit: unit ?? this.unit,
    todayRate: todayRate ?? this.todayRate,
    todayUpdatedAt: todayUpdatedAt ?? this.todayUpdatedAt,
    todayUpdatedBy: todayUpdatedBy ?? this.todayUpdatedBy,
    historyRate: historyRate ?? this.historyRate,
    historyUpdatedAt: historyUpdatedAt ?? this.historyUpdatedAt,
    historyUpdatedBy: historyUpdatedBy ?? this.historyUpdatedBy,
    historyLog: historyLog ?? this.historyLog,
  );
}

class RatesRepository {
  static const String _prefKey = 'sj_metal_rates_v1';
  static const String _lastUpdatedDateKey = 'sj_rates_last_updated_date';
  static const String _lastPromptDateKey = 'sj_rates_last_prompt_date';

  const RatesRepository();

  String get _todayKey => DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<bool> areRatesUpdatedToday() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastUpdatedDateKey) == _todayKey;
  }

  Future<bool> wasPromptedToday() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastPromptDateKey) == _todayKey;
  }

  Future<void> markPromptedToday() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastPromptDateKey, _todayKey);
  }

  Future<void> markUpdatedToday() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastUpdatedDateKey, _todayKey);
  }

  List<RateEntry> _defaults() {
    final now = DateTime.now();
    return [
      RateEntry(
        id: 'rate_silver_items',
        category: 'silver',
        commodity: 'silver items',
        unit: '/gr',
        todayRate: 152,
        todayUpdatedAt: now,
        todayUpdatedBy: 'Admin',
      ),
      RateEntry(
        id: 'rate_silver_bar',
        category: 'silver',
        commodity: 'silver bar',
        unit: '/gr',
        todayRate: 11800,
        todayUpdatedAt: now,
        todayUpdatedBy: 'Admin',
      ),
      RateEntry(
        id: 'rate_gold_items',
        category: 'gold',
        commodity: 'gold items',
        unit: '/gr',
        todayRate: 11800,
        todayUpdatedAt: now,
        todayUpdatedBy: 'Admin',
      ),
      RateEntry(
        id: 'rate_gold_bar',
        category: 'gold',
        commodity: 'gold bar',
        unit: '/gr',
        todayRate: 12000,
        todayUpdatedAt: now,
        todayUpdatedBy: 'Admin',
      ),
      RateEntry(
        id: 'rate_mmtc_silver_10gr',
        category: 'mmtc',
        commodity: 'silver 10 gr',
        unit: '/pc',
        todayRate: 1900,
        todayUpdatedAt: now,
        todayUpdatedBy: 'Admin',
      ),
    ];
  }

  Future<List<RateEntry>> fetchRates() async {
    try {
      final rows = await SupabaseService.client
          .from('metal_rates')
          .select()
          .order('category');
      final list = (rows as List)
          .map((r) => RateEntry.fromJson(Map<String, dynamic>.from(r as Map)))
          .toList();
      if (list.isNotEmpty) {
        await _saveLocal(list);
        return list;
      }
    } catch (_) {
      // Fallback to local storage if table doesn't exist yet or offline
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .map((e) => RateEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final defs = _defaults();
    await _saveLocal(defs);
    return defs;
  }

  Future<void> _saveLocal(List<RateEntry> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> saveAll(List<RateEntry> list) async {
    await _saveLocal(list);
    try {
      await SupabaseService.client
          .from('metal_rates')
          .upsert(list.map((e) => e.toJson()).toList());
    } catch (_) {
      // Local persistence already succeeded
    }
  }

  Future<void> deleteRate(String id, List<RateEntry> current) async {
    final remaining = current.where((r) => r.id != id).toList();
    await _saveLocal(remaining);
    try {
      await SupabaseService.client.from('metal_rates').delete().eq('id', id);
    } catch (_) {
      // Local deletion already succeeded
    }
  }
}

final ratesRepositoryProvider = Provider<RatesRepository>(
  (ref) => const RatesRepository(),
);

final ratesListProvider = FutureProvider<List<RateEntry>>((ref) {
  return ref.read(ratesRepositoryProvider).fetchRates();
});

final ratesUpdatedTodayProvider = FutureProvider<bool>((ref) {
  return ref.read(ratesRepositoryProvider).areRatesUpdatedToday();
});

RateEntry? resolveDynamicRateEntry(List<RateEntry> rates, String rateSource) {
  if (rateSource.startsWith('dynamic:')) {
    final targetId = rateSource.substring('dynamic:'.length);
    return rates.where((r) => r.id == targetId).firstOrNull;
  }
  if (rateSource == 'dynamic_gold') {
    return rates
            .where((r) => r.commodity.toLowerCase().contains('gold items'))
            .firstOrNull ??
        rates.where((r) => r.category.toLowerCase() == 'gold').firstOrNull ??
        rates
            .where((r) => r.commodity.toLowerCase().contains('gold'))
            .firstOrNull;
  }
  if (rateSource == 'dynamic_silver') {
    return rates
            .where((r) => r.commodity.toLowerCase().contains('silver items'))
            .firstOrNull ??
        rates.where((r) => r.category.toLowerCase() == 'silver').firstOrNull ??
        rates
            .where((r) => r.commodity.toLowerCase().contains('silver'))
            .firstOrNull;
  }
  return null;
}

double? resolveDynamicRate(List<RateEntry> rates, String rateSource) =>
    resolveDynamicRateEntry(rates, rateSource)?.todayRate;

/// Infers a daily rate source (`dynamic_gold`, `dynamic_silver`, or `dynamic:<id>`)
/// for gram-based items using category, item, or variant names.
String? inferGramRateSource(
  String categoryName,
  String itemName,
  String variantName,
  List<RateEntry> rates,
) {
  final haystack = '$categoryName $itemName $variantName'.toLowerCase();
  if (haystack.contains('gold')) return 'dynamic_gold';
  if (haystack.contains('silver')) return 'dynamic_silver';
  for (final r in rates) {
    final cat = r.category.trim().toLowerCase();
    final com = r.commodity.trim().toLowerCase();
    if ((cat.isNotEmpty && haystack.contains(cat)) ||
        (com.isNotEmpty && haystack.contains(com))) {
      return 'dynamic:${r.id}';
    }
  }
  return null;
}

class DynamicRateVariantStore {
  DynamicRateVariantStore._();
  static const String _prefsKey = 'sj_variant_dynamic_rates_v1';
  static final Map<String, String> _map = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      for (final e in decoded.entries) {
        if (e.value is String && (e.value as String).isNotEmpty) {
          _map[e.key] = e.value as String;
        }
      }
    } catch (_) {}
  }

  static String? get(String variantId) =>
      variantId.isEmpty ? null : _map[variantId];

  static Future<bool> isRateUsed(String rateId) async {
    await ensureLoaded();
    if (_map.values.any((v) => v == 'dynamic:$rateId')) return true;
    if (rateId == 'rate_gold_items' && _map.values.contains('dynamic_gold')) {
      return true;
    }
    if (rateId == 'rate_silver_items' &&
        _map.values.contains('dynamic_silver')) {
      return true;
    }
    return false;
  }

  static Future<void> set(String variantId, String? rateSource) async {
    if (variantId.isEmpty) return;
    await ensureLoaded();
    if (rateSource == null || rateSource.isEmpty || rateSource == 'static') {
      _map.remove(variantId);
    } else {
      _map[variantId] = rateSource;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_map));
    } catch (_) {}
  }

  static Future<void> syncVariantRates(List<RateEntry> rates) async {
    await ensureLoaded();
    if (_map.isEmpty) return;
    final c = SupabaseService.client;
    for (final entry in _map.entries) {
      final match = resolveDynamicRateEntry(rates, entry.value);
      final newRate = match?.todayRate;
      if (newRate != null && newRate > 0) {
        try {
          await c
              .from('item_variants')
              .update({'rate': newRate})
              .eq('id', entry.key);
        } catch (_) {}
      }
    }
  }
}

class VariantCalcMeta {
  final double less1;
  final double less2;
  final double va1;
  final double va2;
  final bool va2PerPiece;
  final double va2FlatAmount;
  final double roundPct;
  final double roundRs;
  final String description;
  final bool incentiveByPercent;
  final double incentivePercent;
  final double incentivePerPiece;

  const VariantCalcMeta({
    this.less1 = 0,
    this.less2 = 0,
    this.va1 = 0,
    this.va2 = 0,
    this.va2PerPiece = false,
    this.va2FlatAmount = 0,
    this.roundPct = 0,
    this.roundRs = 0,
    this.description = '',
    this.incentiveByPercent = false,
    this.incentivePercent = 0,
    this.incentivePerPiece = 0,
  });

  Map<String, dynamic> toJson() => {
    'less1': less1,
    'less2': less2,
    'va1': va1,
    'va2': va2,
    if (va2PerPiece) 'va2_per_piece': va2PerPiece,
    if (va2FlatAmount > 0) 'va2_flat_amount': va2FlatAmount,
    'round_pct': roundPct,
    'round_rs': roundRs,
    if (description.isNotEmpty) 'description': description,
    if (incentiveByPercent) 'incentive_by_percent': incentiveByPercent,
    if (incentivePercent > 0) 'incentive_percent': incentivePercent,
    if (incentivePerPiece > 0) 'incentive_per_piece': incentivePerPiece,
  };

  factory VariantCalcMeta.fromJson(Map<String, dynamic> j) => VariantCalcMeta(
    less1: (j['less1'] as num?)?.toDouble() ?? 0,
    less2: (j['less2'] as num?)?.toDouble() ?? 0,
    va1: (j['va1'] as num?)?.toDouble() ?? 0,
    va2: (j['va2'] as num?)?.toDouble() ?? 0,
    va2PerPiece: j['va2_per_piece'] as bool? ?? false,
    va2FlatAmount: (j['va2_flat_amount'] as num?)?.toDouble() ?? 0,
    roundPct: (j['round_pct'] as num?)?.toDouble() ?? 0,
    roundRs: (j['round_rs'] as num?)?.toDouble() ?? 0,
    description: (j['description'] as String? ?? '').trim(),
    incentiveByPercent: j['incentive_by_percent'] as bool? ?? false,
    incentivePercent: (j['incentive_percent'] as num?)?.toDouble() ?? 0,
    incentivePerPiece: (j['incentive_per_piece'] as num?)?.toDouble() ?? 0,
  );
}

class VariantCalcMetaStore {
  VariantCalcMetaStore._();
  static const String _prefsKey = 'sj_variant_calc_meta_v1';
  static final Map<String, VariantCalcMeta> _map = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      for (final e in decoded.entries) {
        if (e.value is Map) {
          _map[e.key] = VariantCalcMeta.fromJson(
            Map<String, dynamic>.from(e.value as Map),
          );
        }
      }
    } catch (_) {}
  }

  static VariantCalcMeta? get(String variantId) =>
      variantId.isEmpty ? null : _map[variantId];

  static Future<void> set(String variantId, VariantCalcMeta meta) async {
    if (variantId.isEmpty) return;
    await ensureLoaded();
    _map[variantId] = meta;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({for (final e in _map.entries) e.key: e.value.toJson()}),
      );
    } catch (_) {}
  }
}

class RatesScreen extends ConsumerStatefulWidget {
  final bool pickMode;
  final String? initialSelectedRateId;

  const RatesScreen({
    super.key,
    this.pickMode = false,
    this.initialSelectedRateId,
  });

  @override
  ConsumerState<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends ConsumerState<RatesScreen> {
  static const Color _pinkCell = Color(0xFFFADAE8);
  static const Color _pinkHeader = Color(0xFFF5C6DA);

  static const String _catOrderKey = 'sj_rates_cat_order_v1';
  static const String _comOrderKey = 'sj_rates_com_order_v1';

  final _searchCtrl = TextEditingController();
  final Map<String, TextEditingController> _rateCtrls = {};
  final Set<String> _dirtyIds = {};
  String _filterMode = 'all';
  bool _saving = false;
  String? _pickedRateId;
  List<String> _categoryOrder = [];
  List<String> _commodityOrder = [];

  @override
  void initState() {
    super.initState();
    _pickedRateId = widget.initialSelectedRateId;
    _loadCustomOrder();
  }

  Future<void> _loadCustomOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final catList = prefs.getStringList(_catOrderKey);
      final comList = prefs.getStringList(_comOrderKey);
      if (!mounted) return;
      setState(() {
        if (catList != null) _categoryOrder = catList;
        if (comList != null) _commodityOrder = comList;
      });
    } catch (_) {}
  }

  Future<void> _saveCustomOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_catOrderKey, _categoryOrder);
      await prefs.setStringList(_comOrderKey, _commodityOrder);
    } catch (_) {}
  }

  void _reorderCategory(
    String draggedCat,
    String targetCat,
    Iterable<String> visibleCats,
  ) {
    if (draggedCat == targetCat) return;
    final current = [
      ..._categoryOrder.where((c) => visibleCats.contains(c)),
      ...visibleCats.where((c) => !_categoryOrder.contains(c)),
    ];
    current.remove(draggedCat);
    final idx = current.indexOf(targetCat);
    if (idx < 0) return;
    current.insert(idx, draggedCat);
    setState(() => _categoryOrder = current);
    _saveCustomOrder();
  }

  void _reorderCommodity(
    String draggedId,
    String targetId,
    Iterable<String> visibleIds,
  ) {
    if (draggedId == targetId) return;
    final current = [
      ..._commodityOrder.where((id) => visibleIds.contains(id)),
      ...visibleIds.where((id) => !_commodityOrder.contains(id)),
    ];
    current.remove(draggedId);
    final idx = current.indexOf(targetId);
    if (idx < 0) return;
    current.insert(idx, draggedId);
    setState(() => _commodityOrder = current);
    _saveCustomOrder();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    for (final c in _rateCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmtNum(double v) {
    if ((v - v.roundToDouble()).abs() < 0.005) return v.round().toString();
    return v.toStringAsFixed(2);
  }

  String _fmtDate(DateTime? d) =>
      d == null ? '-' : DateFormat('dd/MM/yy').format(d);

  String _fmtTime(DateTime? d) =>
      d == null ? '-' : DateFormat('hh:mm a').format(d);

  TextEditingController _ctrlFor(RateEntry r) {
    return _rateCtrls.putIfAbsent(
      r.id,
      () => TextEditingController(text: _fmtNum(r.todayRate)),
    );
  }

  Future<void> _saveChanges(List<RateEntry> allRates) async {
    if (_dirtyIds.isEmpty) return;
    setState(() => _saving = true);
    final adminName = ref.read(adminAuthProvider).admin?.fullName ?? 'Admin';
    final now = DateTime.now();

    final updated = allRates.map((r) {
      if (!_dirtyIds.contains(r.id)) return r;
      final newRate = double.tryParse(_ctrlFor(r).text.trim()) ?? r.todayRate;
      if ((newRate - r.todayRate).abs() < 0.001) return r;
      final nextLog = <RateHistoryPoint>[
        RateHistoryPoint(
          rate: r.todayRate,
          updatedAt: r.todayUpdatedAt,
          updatedBy: r.todayUpdatedBy,
        ),
        ...r.historyLog,
      ].take(30).toList();
      return r.copyWith(
        historyRate: r.todayRate,
        historyUpdatedAt: r.todayUpdatedAt,
        historyUpdatedBy: r.todayUpdatedBy,
        historyLog: nextLog,
        todayRate: newRate,
        todayUpdatedAt: now,
        todayUpdatedBy: adminName,
      );
    }).toList();

    await ref.read(ratesRepositoryProvider).saveAll(updated);
    await ref.read(ratesRepositoryProvider).markUpdatedToday();
    await PushNotificationService.scheduleDailyCurrentRateReminder(
      skipToday: true,
    );
    await DynamicRateVariantStore.syncVariantRates(updated);
    _dirtyIds.clear();
    ref.invalidate(ratesListProvider);
    ref.invalidate(ratesUpdatedTodayProvider);
    ref.invalidate(variantsListProvider);
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Rates updated!')));
    }
  }

  Future<void> _editCategoryName(
    String oldCategory,
    List<RateEntry> allRates,
  ) async {
    final ctrl = TextEditingController(text: oldCategory);
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Category'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Category Name *'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = ctrl.text.trim().toLowerCase();
              if (val.isNotEmpty) Navigator.of(ctx).pop(val);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 400), ctrl.dispose);

    if (nextName == null || nextName == oldCategory || !mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Change'),
        content: Text(
          'Are you sure you want to rename category "$oldCategory" to "$nextName"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final updated = allRates
        .map(
          (r) => r.category == oldCategory ? r.copyWith(category: nextName) : r,
        )
        .toList();
    await ref.read(ratesRepositoryProvider).saveAll(updated);
    ref.invalidate(ratesListProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Category renamed to "$nextName"')),
      );
    }
  }

  Future<void> _editCommodity(RateEntry item, List<RateEntry> allRates) async {
    final ctrl = TextEditingController(text: item.commodity);
    String unit = item.unit;

    final result = await showDialog<({String name, String unit})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Edit Commodity'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Commodity Name *',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: unit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: const [
                  DropdownMenuItem(value: '/gr', child: Text('/gr')),
                  DropdownMenuItem(value: '/pc', child: Text('/pc')),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => unit = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AdminColors.danger),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Delete'),
              onPressed: () async {
                final inUse = await DynamicRateVariantStore.isRateUsed(item.id);
                if (!ctx.mounted) return;
                if (inUse) {
                  await showDialog<void>(
                    context: ctx,
                    builder: (eCtx) => AlertDialog(
                      title: const Text('Cannot Delete'),
                      content: Text(
                        '"${item.commodity}" is currently used in an item variant and cannot be deleted.',
                      ),
                      actions: [
                        FilledButton(
                          onPressed: () => Navigator.of(eCtx).pop(),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  );
                  return;
                }
                final ok = await showDialog<bool>(
                  context: ctx,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('Delete Commodity?'),
                    content: Text(
                      'Are you sure you want to delete "${item.commodity}"?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dCtx).pop(false),
                        child: const Text('No'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AdminColors.danger,
                        ),
                        onPressed: () => Navigator.of(dCtx).pop(true),
                        child: const Text('Yes'),
                      ),
                    ],
                  ),
                );
                if (ok != true) return;
                await ref
                    .read(ratesRepositoryProvider)
                    .deleteRate(item.id, allRates);
                ref.invalidate(ratesListProvider);
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('"${item.commodity}" deleted')),
                  );
                }
              },
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final val = ctrl.text.trim().toLowerCase();
                if (val.isNotEmpty) {
                  Navigator.of(ctx).pop((name: val, unit: unit));
                }
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
    Future.delayed(const Duration(milliseconds: 400), ctrl.dispose);

    if (result == null ||
        (result.name == item.commodity && result.unit == item.unit) ||
        !mounted) {
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Change'),
        content: Text(
          'Are you sure you want to update "${item.commodity}" to "${result.name} (${result.unit})"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final updated = allRates
        .map(
          (r) => r.id == item.id
              ? r.copyWith(commodity: result.name, unit: result.unit)
              : r,
        )
        .toList();
    await ref.read(ratesRepositoryProvider).saveAll(updated);
    ref.invalidate(ratesListProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Commodity updated to "${result.name}"')),
      );
    }
  }

  Future<void> _showAddRateDialog(List<RateEntry> existing) async {
    final existingCats = <String>{
      for (final r in existing) r.category.trim().toLowerCase(),
    }.where((s) => s.isNotEmpty).toList()..sort();
    final existingComs = <String>{
      for (final r in existing) r.commodity.trim().toLowerCase(),
    }.where((s) => s.isNotEmpty).toList()..sort();
    final catCtrl = TextEditingController();
    final comCtrl = TextEditingController();
    final rateCtrl = TextEditingController();
    String unit = '/gr';
    bool showCatSuggestions = true;
    bool showComSuggestions = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final q = catCtrl.text.trim().toLowerCase();
          final matches = q.isEmpty
              ? existingCats
              : existingCats.where((c) => c.contains(q)).toList();
          final exactExists = q.isNotEmpty && existingCats.contains(q);

          final comQ = comCtrl.text.trim().toLowerCase();
          final comMatches = comQ.isEmpty
              ? existingComs
              : existingComs.where((c) => c.contains(comQ)).toList();
          final exactComExists = comQ.isNotEmpty && existingComs.contains(comQ);

          return AlertDialog(
            title: const Text('Add Rate'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: catCtrl,
                          onTap: () => setLocal(() {
                            showCatSuggestions = true;
                            showComSuggestions = false;
                          }),
                          onChanged: (_) => setLocal(() {
                            showCatSuggestions = true;
                            showComSuggestions = false;
                          }),
                          decoration: InputDecoration(
                            labelText: 'Category *',
                            hintText: 'Search or type category...',
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                showCatSuggestions
                                    ? Icons.arrow_drop_up_rounded
                                    : Icons.arrow_drop_down_rounded,
                              ),
                              onPressed: () => setLocal(
                                () => showCatSuggestions = !showCatSuggestions,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (q.isNotEmpty && !exactExists) ...[
                        const SizedBox(width: 6),
                        IconButton.filled(
                          tooltip: 'Add "$q"',
                          style: IconButton.styleFrom(
                            backgroundColor: AdminColors.goldDark,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 20),
                          onPressed: () {
                            setLocal(() {
                              if (!existingCats.contains(q)) {
                                existingCats.add(q);
                                existingCats.sort();
                              }
                              catCtrl.text = q;
                              showCatSuggestions = false;
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                  if (showCatSuggestions && matches.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 120),
                      width: double.maxFinite,
                      decoration: BoxDecoration(
                        color: AdminColors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AdminColors.border),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final c in matches)
                              InkWell(
                                onTap: () => setLocal(() {
                                  catCtrl.text = c;
                                  showCatSuggestions = false;
                                }),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    c,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: c == q
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: comCtrl,
                          onTap: () => setLocal(() {
                            showComSuggestions = true;
                            showCatSuggestions = false;
                          }),
                          onChanged: (_) => setLocal(() {
                            showComSuggestions = true;
                            showCatSuggestions = false;
                          }),
                          decoration: InputDecoration(
                            labelText: 'Commodity *',
                            hintText: 'Search or type commodity...',
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                showComSuggestions
                                    ? Icons.arrow_drop_up_rounded
                                    : Icons.arrow_drop_down_rounded,
                              ),
                              onPressed: () => setLocal(
                                () => showComSuggestions = !showComSuggestions,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (comQ.isNotEmpty && !exactComExists) ...[
                        const SizedBox(width: 6),
                        IconButton.filled(
                          tooltip: 'Add "$comQ"',
                          style: IconButton.styleFrom(
                            backgroundColor: AdminColors.goldDark,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 20),
                          onPressed: () {
                            setLocal(() {
                              if (!existingComs.contains(comQ)) {
                                existingComs.add(comQ);
                                existingComs.sort();
                              }
                              comCtrl.text = comQ;
                              showComSuggestions = false;
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                  if (showComSuggestions && comMatches.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 120),
                      width: double.maxFinite,
                      decoration: BoxDecoration(
                        color: AdminColors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AdminColors.border),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final c in comMatches)
                              InkWell(
                                onTap: () => setLocal(() {
                                  comCtrl.text = c;
                                  showComSuggestions = false;
                                }),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    c,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: c == comQ
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: rateCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: "Today's Rate",
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      DropdownButton<String>(
                        value: unit,
                        items: const [
                          DropdownMenuItem(value: '/gr', child: Text('/gr')),
                          DropdownMenuItem(value: '/pc', child: Text('/pc')),
                        ],
                        onChanged: (v) {
                          if (v != null) setLocal(() => unit = v);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (catCtrl.text.trim().isEmpty ||
                      comCtrl.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                child: const Text('Add'),
              ),
            ],
          );
        },
      ),
    );

    if (ok == true) {
      final adminName = ref.read(adminAuthProvider).admin?.fullName ?? 'Admin';
      final newEntry = RateEntry(
        id: 'rate_${DateTime.now().millisecondsSinceEpoch}',
        category: catCtrl.text.trim().toLowerCase(),
        commodity: comCtrl.text.trim().toLowerCase(),
        unit: unit,
        todayRate: double.tryParse(rateCtrl.text.trim()) ?? 0,
        todayUpdatedAt: DateTime.now(),
        todayUpdatedBy: adminName,
      );
      await ref.read(ratesRepositoryProvider).saveAll([...existing, newEntry]);
      ref.invalidate(ratesListProvider);
    }

    Future.delayed(const Duration(milliseconds: 400), () {
      catCtrl.dispose();
      comCtrl.dispose();
      rateCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ratesListProvider);

    return Scaffold(
      drawer: widget.pickMode ? null : const AdminDrawer(),
      appBar: AppBar(
        leading: widget.pickMode
            ? const SizedBox.shrink()
            : const AdminDrawerMenuButton(),
        title: Text(widget.pickMode ? 'Select Dynamic Rate' : 'Rates'),
        actions: [
          IconButton(
            tooltip: 'Add Rate',
            icon: const Icon(Icons.add_rounded),
            onPressed: () {
              final list = async.value ?? const <RateEntry>[];
              _showAddRateDialog(list);
            },
          ),

          const BackButton(),
        ],
      ),
      bottomNavigationBar: widget.pickMode && _pickedRateId != null
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(
                  color: AdminColors.surface,
                  border: Border(top: BorderSide(color: AdminColors.border)),
                ),
                child: SizedBox(
                  height: 46,
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AdminColors.charcoal,
                    ),
                    onPressed: () {
                      final all = async.value ?? const <RateEntry>[];
                      final picked = all
                          .where((r) => r.id == _pickedRateId)
                          .firstOrNull;
                      Navigator.of(context).pop(picked);
                    },
                    child: const Text(
                      'OK',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (allRates) {
          final q = _searchCtrl.text.trim().toLowerCase();
          final filtered = allRates.where((r) {
            if (_filterMode == 'gr' && r.unit.toLowerCase() != '/gr') {
              return false;
            }
            if (_filterMode == 'pc' && r.unit.toLowerCase() != '/pc') {
              return false;
            }
            if (q.isEmpty) return true;

            final allDates = <DateTime>[
              r.todayUpdatedAt,
              ...r.historyLog.map((h) => h.updatedAt),
            ];
            final dateText = allDates
                .map(
                  (d) =>
                      '${DateFormat('ddMMyy').format(d)} ${DateFormat('dd/MM/yyyy').format(d)} ${DateFormat('dd-MM-yyyy').format(d)} ${DateFormat('yyyy-MM-dd').format(d)}',
                )
                .join(' ')
                .toLowerCase();
            final yearText = allDates.map((d) => '${d.year}').join(' ');
            final timeText = allDates
                .map((d) => DateFormat('hh:mm a HH:mm').format(d))
                .join(' ')
                .toLowerCase();

            return switch (_filterMode) {
              'date' => dateText.contains(q),
              'year' => yearText.contains(q),
              'time' => timeText.contains(q),
              'commodity' => r.commodity.toLowerCase().contains(q),
              'category' => r.category.toLowerCase().contains(q),
              _ =>
                r.category.toLowerCase().contains(q) ||
                    r.commodity.toLowerCase().contains(q) ||
                    r.unit.toLowerCase().contains(q) ||
                    (r.unit.toLowerCase() == '/gr' && 'gram'.contains(q)) ||
                    (r.unit.toLowerCase() == '/pc' && 'piece'.contains(q)) ||
                    _fmtNum(r.todayRate).contains(q) ||
                    r.todayUpdatedBy.toLowerCase().contains(q) ||
                    dateText.contains(q) ||
                    yearText.contains(q) ||
                    timeText.contains(q),
            };
          }).toList();

          // Group by category, respecting custom drag-and-drop order
          final Map<String, List<RateEntry>> rawGrouped = {};
          for (final r in filtered) {
            rawGrouped.putIfAbsent(r.category, () => []).add(r);
          }
          final sortedCats = rawGrouped.keys.toList()
            ..sort((a, b) {
              final ia = _categoryOrder.indexOf(a);
              final ib = _categoryOrder.indexOf(b);
              if (ia == -1 && ib == -1) return 0;
              if (ia == -1) return 1;
              if (ib == -1) return -1;
              return ia.compareTo(ib);
            });
          final Map<String, List<RateEntry>> grouped = {
            for (final c in sortedCats)
              c: ([...rawGrouped[c]!]
                ..sort((a, b) {
                  final ia = _commodityOrder.indexOf(a.id);
                  final ib = _commodityOrder.indexOf(b.id);
                  if (ia == -1 && ib == -1) return 0;
                  if (ia == -1) return 1;
                  if (ib == -1) return -1;
                  return ia.compareTo(ib);
                })),
          };

          RateEntry? latestToday;
          int maxHistoryCols = 3;
          for (final r in allRates) {
            if (latestToday == null ||
                r.todayUpdatedAt.isAfter(latestToday.todayUpdatedAt)) {
              latestToday = r;
            }
            if (r.historyLog.length > maxHistoryCols) {
              maxHistoryCols = r.historyLog.length;
            }
          }

          // Rates Spreadsheet Table: Fixed left Category/Commodity column + scrollable right rates/history
          const double headerH = 92;
          const double catRowH = 30;
          const double itemRowH = 44;
          final verticalSep = BorderSide(
            color: AdminColors.charcoal.withValues(alpha: 0.45),
            width: 1.0,
          );

          return RefreshIndicator(
            color: AdminColors.goldDark,
            onRefresh: () async {
              ref.invalidate(ratesListProvider);
              await ref.read(ratesListProvider.future);
            },
            child: ResponsiveContainer(
              maxWidth: 900,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(Responsive.pagePadding(context)),
                children: [
                  // Universal Search & Filter Mode Dropdown
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: switch (_filterMode) {
                              'date' => 'Search date (e.g. 251226)...',
                              'year' => 'Search year (e.g. 2026)...',
                              'time' => 'Search time (e.g. 03:30 pm)...',
                              'commodity' => 'Search commodity...',
                              'category' => 'Search category...',
                              'gr' => 'Search gram items...',
                              'pc' => 'Search pc items...',
                              _ => 'Universal search...',
                            },
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                            ),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.clear_rounded,
                                      size: 16,
                                    ),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: _filterMode,
                          isExpanded: true,
                          isDense: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'all',
                              child: Text(
                                'Universal',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'date',
                              child: Text(
                                'By Date',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'year',
                              child: Text(
                                'By Year',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'time',
                              child: Text(
                                'By Time',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'commodity',
                              child: Text(
                                'By Commodity',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'category',
                              child: Text(
                                'By Category',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'gr',
                              child: Text(
                                'By Gram',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'pc',
                              child: Text(
                                'By Pc',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _filterMode = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tableW = constraints.maxWidth;
                      final leftColW = (tableW * 0.28).clamp(96.0, 140.0);
                      final todayColW = (tableW * 0.28).clamp(96.0, 132.0);
                      const double histColW = 92.0;

                      return Container(
                        decoration: BoxDecoration(
                          color: AdminColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AdminColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // FIXED LEFT COLUMN: Category / Commodity
                            SizedBox(
                              width: leftColW,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    height: headerH,
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      color: AdminColors.background,
                                      border: Border(
                                        bottom: BorderSide(
                                          color: AdminColors.charcoal,
                                          width: 1.2,
                                        ),
                                        right: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                      ),
                                    ),
                                    child: const Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          'category',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          'commodity',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: AdminColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  for (final entry in grouped.entries) ...[
                                    DragTarget<String>(
                                      onWillAcceptWithDetails: (details) =>
                                          details.data.startsWith('cat:') &&
                                          details.data != 'cat:${entry.key}',
                                      onAcceptWithDetails: (details) {
                                        final dragged = details.data.substring(
                                          'cat:'.length,
                                        );
                                        _reorderCategory(
                                          dragged,
                                          entry.key,
                                          grouped.keys,
                                        );
                                      },
                                      builder: (ctx, candidate, _) =>
                                          LongPressDraggable<String>(
                                            data: 'cat:${entry.key}',
                                            feedback: Material(
                                              elevation: 4,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 6,
                                                    ),
                                                color: AdminColors.surfaceAlt,
                                                child: Text(
                                                  entry.key,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                    color: AdminColors.charcoal,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            child: Container(
                                              height: catRowH,
                                              alignment: Alignment.centerLeft,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: candidate.isNotEmpty
                                                    ? AdminColors.goldSoft
                                                    : AdminColors.surfaceAlt,
                                                border: const Border(
                                                  bottom: BorderSide(
                                                    color: AdminColors.border,
                                                  ),
                                                  right: BorderSide(
                                                    color: AdminColors.border,
                                                  ),
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  const Padding(
                                                    padding: EdgeInsets.only(
                                                      right: 4,
                                                    ),
                                                    child: Icon(
                                                      Icons
                                                          .drag_indicator_rounded,
                                                      size: 14,
                                                      color: AdminColors.muted,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    child: Text(
                                                      entry.key,
                                                      maxLines: 2,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: AdminColors
                                                            .charcoal,
                                                      ),
                                                    ),
                                                  ),
                                                  InkWell(
                                                    onTap: () =>
                                                        _editCategoryName(
                                                          entry.key,
                                                          allRates,
                                                        ),
                                                    child: const Padding(
                                                      padding: EdgeInsets.all(
                                                        2,
                                                      ),
                                                      child: Icon(
                                                        Icons.edit_outlined,
                                                        size: 14,
                                                        color:
                                                            AdminColors.muted,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                    ),
                                    for (final r in entry.value)
                                      DragTarget<String>(
                                        onWillAcceptWithDetails: (details) =>
                                            details.data.startsWith(
                                              'com:${r.category}:',
                                            ) &&
                                            details.data !=
                                                'com:${r.category}:${r.id}',
                                        onAcceptWithDetails: (details) {
                                          final prefix = 'com:${r.category}:';
                                          final dragged = details.data
                                              .substring(prefix.length);
                                          _reorderCommodity(
                                            dragged,
                                            r.id,
                                            entry.value.map((x) => x.id),
                                          );
                                        },
                                        builder: (ctx, candidate, _) {
                                          final rowContent = GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: widget.pickMode
                                                ? () => setState(
                                                    () => _pickedRateId = r.id,
                                                  )
                                                : null,
                                            child: Container(
                                              height: itemRowH,
                                              alignment: Alignment.centerLeft,
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    4,
                                                    4,
                                                    6,
                                                    4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: candidate.isNotEmpty
                                                    ? AdminColors.goldSoft
                                                    : (widget.pickMode &&
                                                              _pickedRateId ==
                                                                  r.id
                                                          ? AdminColors.goldSoft
                                                          : null),
                                                border: const Border(
                                                  bottom: BorderSide(
                                                    color: AdminColors.border,
                                                    width: 0.7,
                                                  ),
                                                  right: BorderSide(
                                                    color: AdminColors.border,
                                                  ),
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  if (!widget.pickMode)
                                                    const Padding(
                                                      padding: EdgeInsets.only(
                                                        right: 4,
                                                      ),
                                                      child: Icon(
                                                        Icons
                                                            .drag_indicator_rounded,
                                                        size: 13,
                                                        color:
                                                            AdminColors.muted,
                                                      ),
                                                    ),
                                                  if (widget.pickMode)
                                                    SizedBox(
                                                      width: 26,
                                                      height: 26,
                                                      child: Checkbox(
                                                        value:
                                                            _pickedRateId ==
                                                            r.id,
                                                        activeColor: AdminColors
                                                            .charcoal,
                                                        materialTapTargetSize:
                                                            MaterialTapTargetSize
                                                                .shrinkWrap,
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        onChanged: (_) =>
                                                            setState(
                                                              () =>
                                                                  _pickedRateId =
                                                                      r.id,
                                                            ),
                                                      ),
                                                    ),
                                                  Expanded(
                                                    child: Text(
                                                      r.commodity,
                                                      maxLines: 2,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                  if (!widget.pickMode)
                                                    InkWell(
                                                      onTap: () =>
                                                          _editCommodity(
                                                            r,
                                                            allRates,
                                                          ),
                                                      child: const Padding(
                                                        padding: EdgeInsets.all(
                                                          2,
                                                        ),
                                                        child: Icon(
                                                          Icons.edit_outlined,
                                                          size: 13,
                                                          color:
                                                              AdminColors.muted,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (widget.pickMode) {
                                            return rowContent;
                                          }
                                          return LongPressDraggable<String>(
                                            data: 'com:${r.category}:${r.id}',
                                            feedback: Material(
                                              elevation: 4,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 6,
                                                    ),
                                                color: AdminColors.surface,
                                                child: Text(
                                                  r.commodity,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: AdminColors.charcoal,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            child: rowContent,
                                          );
                                        },
                                      ),
                                  ],
                                ],
                              ),
                            ),

                            // SCROLLABLE RIGHT COLUMNS: Today's Rates + History 1..N
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width:
                                      todayColW + (maxHistoryCols * histColW),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Header Row
                                      Container(
                                        height: headerH,
                                        decoration: const BoxDecoration(
                                          border: Border(
                                            bottom: BorderSide(
                                              color: AdminColors.charcoal,
                                              width: 1.2,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: todayColW,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 6,
                                                  ),
                                              color: _pinkHeader,
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                alignment: Alignment.topLeft,
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    const Text(
                                                      "today's rates",
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                    Text(
                                                      _fmtDate(
                                                        latestToday
                                                            ?.todayUpdatedAt,
                                                      ),
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                    Text(
                                                      _fmtTime(
                                                        latestToday
                                                            ?.todayUpdatedAt,
                                                      ),
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                    Text(
                                                      'by ${latestToday?.todayUpdatedBy ?? '-'}',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            for (
                                              var h = 0;
                                              h < maxHistoryCols;
                                              h++
                                            )
                                              Builder(
                                                builder: (_) {
                                                  RateHistoryPoint? pt;
                                                  for (final r in allRates) {
                                                    if (r.historyLog.length >
                                                        h) {
                                                      final cand =
                                                          r.historyLog[h];
                                                      if (pt == null ||
                                                          cand.updatedAt
                                                              .isAfter(
                                                                pt.updatedAt,
                                                              )) {
                                                        pt = cand;
                                                      }
                                                    }
                                                  }
                                                  return Container(
                                                    width: histColW,
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 5,
                                                          vertical: 6,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: _pinkHeader,
                                                      border: Border(
                                                        left: verticalSep,
                                                      ),
                                                    ),
                                                    child: FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      alignment:
                                                          Alignment.topLeft,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            'history #${h + 1}',
                                                            style:
                                                                const TextStyle(
                                                                  fontSize:
                                                                      11.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                ),
                                                          ),
                                                          Text(
                                                            _fmtDate(
                                                              pt?.updatedAt,
                                                            ),
                                                            style:
                                                                const TextStyle(
                                                                  fontSize:
                                                                      10.5,
                                                                ),
                                                          ),
                                                          Text(
                                                            _fmtTime(
                                                              pt?.updatedAt,
                                                            ),
                                                            style:
                                                                const TextStyle(
                                                                  fontSize:
                                                                      10.5,
                                                                ),
                                                          ),
                                                          Text(
                                                            'by ${pt?.updatedBy ?? '-'}',
                                                            style:
                                                                const TextStyle(
                                                                  fontSize:
                                                                      10.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                          ],
                                        ),
                                      ),

                                      // Grouped rows matching fixed left heights
                                      for (final entry in grouped.entries) ...[
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onLongPress: () => _editCategoryName(
                                            entry.key,
                                            allRates,
                                          ),
                                          child: Container(
                                            height: catRowH,
                                            decoration: const BoxDecoration(
                                              color: AdminColors.surfaceAlt,
                                              border: Border(
                                                bottom: BorderSide(
                                                  color: AdminColors.border,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(width: todayColW),
                                                for (
                                                  var h = 0;
                                                  h < maxHistoryCols;
                                                  h++
                                                )
                                                  Container(
                                                    width: histColW,
                                                    height: catRowH,
                                                    decoration: BoxDecoration(
                                                      border: Border(
                                                        left: verticalSep,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        for (final r in entry.value)
                                          Builder(
                                            builder: (_) {
                                              final typedVal = double.tryParse(
                                                _ctrlFor(r).text.trim(),
                                              );
                                              final isEditingChanged =
                                                  _dirtyIds.contains(r.id) &&
                                                  typedVal != null &&
                                                  (typedVal - r.todayRate)
                                                          .abs() >=
                                                      0.001;
                                              final isChangedFromPrev =
                                                  r.historyLog.isNotEmpty &&
                                                  (r.todayRate -
                                                              r
                                                                  .historyLog
                                                                  .first
                                                                  .rate)
                                                          .abs() >=
                                                      0.001;
                                              final highlightToday =
                                                  isEditingChanged ||
                                                  isChangedFromPrev;
                                              return Container(
                                                height: itemRowH,
                                                decoration: const BoxDecoration(
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: AdminColors.border,
                                                      width: 0.7,
                                                    ),
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: todayColW,
                                                      height: itemRowH,
                                                      color: highlightToday
                                                          ? const Color(
                                                              0xFFFFF59D,
                                                            )
                                                          : _pinkCell,
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 4,
                                                          ),
                                                      child: Row(
                                                        children: [
                                                          Expanded(
                                                            child: SizedBox(
                                                              height: 30,
                                                              child: TextField(
                                                                controller:
                                                                    _ctrlFor(r),
                                                                textAlign:
                                                                    TextAlign
                                                                        .right,
                                                                keyboardType:
                                                                    const TextInputType.numberWithOptions(
                                                                      decimal:
                                                                          true,
                                                                    ),
                                                                inputFormatters: [
                                                                  FilteringTextInputFormatter.allow(
                                                                    RegExp(
                                                                      r'[0-9.]',
                                                                    ),
                                                                  ),
                                                                ],
                                                                style: const TextStyle(
                                                                  fontSize:
                                                                      12.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                ),
                                                                decoration: InputDecoration(
                                                                  isDense: true,
                                                                  contentPadding:
                                                                      const EdgeInsets.symmetric(
                                                                        horizontal:
                                                                            4,
                                                                        vertical:
                                                                            5,
                                                                      ),
                                                                  border:
                                                                      const OutlineInputBorder(),
                                                                  filled: true,
                                                                  fillColor:
                                                                      highlightToday
                                                                      ? const Color(
                                                                          0xFFFFEA00,
                                                                        )
                                                                      : Colors
                                                                            .white,
                                                                ),
                                                                onChanged: (_) =>
                                                                    setState(
                                                                      () => _dirtyIds
                                                                          .add(
                                                                            r.id,
                                                                          ),
                                                                    ),
                                                              ),
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 3,
                                                          ),
                                                          Text(
                                                            r.unit,
                                                            style: const TextStyle(
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: AdminColors
                                                                  .charcoalSoft,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    for (
                                                      var h = 0;
                                                      h < maxHistoryCols;
                                                      h++
                                                    )
                                                      Builder(
                                                        builder: (_) {
                                                          final hasVal =
                                                              r
                                                                  .historyLog
                                                                  .length >
                                                              h;
                                                          final hRate = hasVal
                                                              ? r
                                                                    .historyLog[h]
                                                                    .rate
                                                              : null;
                                                          final prevRate =
                                                              (hasVal &&
                                                                  r.historyLog.length >
                                                                      h + 1)
                                                              ? r
                                                                    .historyLog[h +
                                                                        1]
                                                                    .rate
                                                              : null;
                                                          final histChanged =
                                                              hasVal &&
                                                              ((h == 0 &&
                                                                      (r.todayRate -
                                                                                  hRate!)
                                                                              .abs() >=
                                                                          0.001) ||
                                                                  (prevRate !=
                                                                          null &&
                                                                      (hRate! - prevRate)
                                                                              .abs() >=
                                                                          0.001));
                                                          return Container(
                                                            width: histColW,
                                                            height: itemRowH,
                                                            alignment: Alignment
                                                                .centerRight,
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 5,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color: histChanged
                                                                  ? const Color(
                                                                      0xFFFFF59D,
                                                                    )
                                                                  : _pinkCell,
                                                              border: Border(
                                                                left:
                                                                    verticalSep,
                                                              ),
                                                            ),
                                                            child: FittedBox(
                                                              fit: BoxFit
                                                                  .scaleDown,
                                                              alignment: Alignment
                                                                  .centerRight,
                                                              child: Text(
                                                                hasVal
                                                                    ? '${_fmtNum(hRate!)} ${r.unit}'
                                                                    : r.unit,
                                                                maxLines: 1,
                                                                style: TextStyle(
                                                                  fontSize:
                                                                      11.5,
                                                                  fontWeight:
                                                                      histChanged
                                                                      ? FontWeight
                                                                            .w800
                                                                      : FontWeight
                                                                            .w600,
                                                                  color:
                                                                      histChanged
                                                                      ? AdminColors
                                                                            .charcoal
                                                                      : AdminColors
                                                                            .charcoalSoft,
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  if (_dirtyIds.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 46,
                      child: FilledButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _saveChanges(allRates),
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: Text(_saving ? 'Updating...' : 'Update Rates'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
