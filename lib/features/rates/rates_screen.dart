import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';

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

class RatesScreen extends ConsumerStatefulWidget {
  const RatesScreen({super.key});

  @override
  ConsumerState<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends ConsumerState<RatesScreen> {
  static const Color _pinkCell = Color(0xFFFADAE8);
  static const Color _pinkHeader = Color(0xFFF5C6DA);

  final _searchCtrl = TextEditingController();
  final Map<String, TextEditingController> _rateCtrls = {};
  final Set<String> _dirtyIds = {};
  String _selectedCategory = 'All';
  bool _saving = false;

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
    _dirtyIds.clear();
    ref.invalidate(ratesListProvider);
    ref.invalidate(ratesUpdatedTodayProvider);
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
    if (_selectedCategory == oldCategory) {
      setState(() => _selectedCategory = nextName);
    }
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
    final catCtrl = TextEditingController();
    final comCtrl = TextEditingController();
    final rateCtrl = TextEditingController();
    String unit = '/gr';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Add Rate'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: catCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Category (e.g. silver, gold, mmtc)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: comCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Commodity (e.g. silver items)',
                  ),
                ),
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
        ),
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
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Rates'),
        actions: [
          IconButton(
            tooltip: 'Add Rate',
            icon: const Icon(Icons.add_rounded),
            onPressed: () {
              final list = async.value ?? const <RateEntry>[];
              _showAddRateDialog(list);
            },
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(ratesListProvider),
          ),
          const AdminDrawerMenuButton(),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (allRates) {
          final categories = <String>{
            'All',
            ...allRates.map((r) => r.category),
          }.toList();
          if (!categories.contains(_selectedCategory)) {
            _selectedCategory = 'All';
          }

          final q = _searchCtrl.text.trim().toLowerCase();
          final filtered = allRates.where((r) {
            final matchCat =
                _selectedCategory == 'All' || r.category == _selectedCategory;
            final matchQ =
                q.isEmpty ||
                r.category.toLowerCase().contains(q) ||
                r.commodity.toLowerCase().contains(q);
            return matchCat && matchQ;
          }).toList();

          // Group by category
          final Map<String, List<RateEntry>> grouped = {};
          for (final r in filtered) {
            grouped.putIfAbsent(r.category, () => []).add(r);
          }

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
                  // Search & Dropdown Filter
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search commodity...',
                            prefixIcon: Icon(Icons.search_rounded, size: 18),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedCategory,
                          isExpanded: true,
                          isDense: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                          ),
                          items: categories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(
                                    c,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedCategory = v);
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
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
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onLongPress: () =>
                                      _editCategoryName(entry.key, allRates),
                                  child: Container(
                                    height: catRowH,
                                    alignment: Alignment.centerLeft,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: AdminColors.surfaceAlt,
                                      border: Border(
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
                                        Expanded(
                                          child: Text(
                                            entry.key,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: AdminColors.charcoal,
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () => _editCategoryName(
                                            entry.key,
                                            allRates,
                                          ),
                                          child: const Padding(
                                            padding: EdgeInsets.all(2),
                                            child: Icon(
                                              Icons.edit_outlined,
                                              size: 14,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                for (final r in entry.value)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onLongPress: () =>
                                        _editCommodity(r, allRates),
                                    child: Container(
                                      height: itemRowH,
                                      alignment: Alignment.centerLeft,
                                      padding: const EdgeInsets.fromLTRB(
                                        10,
                                        4,
                                        6,
                                        4,
                                      ),
                                      decoration: const BoxDecoration(
                                        border: Border(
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
                                          Expanded(
                                            child: Text(
                                              r.commodity,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () =>
                                                _editCommodity(r, allRates),
                                            child: const Padding(
                                              padding: EdgeInsets.all(2),
                                              child: Icon(
                                                Icons.edit_outlined,
                                                size: 13,
                                                color: AdminColors.muted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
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
                              width: todayColW + (maxHistoryCols * histColW),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                          padding: const EdgeInsets.symmetric(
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
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                Text(
                                                  _fmtDate(
                                                    latestToday?.todayUpdatedAt,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                  ),
                                                ),
                                                Text(
                                                  _fmtTime(
                                                    latestToday?.todayUpdatedAt,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                  ),
                                                ),
                                                Text(
                                                  'by ${latestToday?.todayUpdatedBy ?? '-'}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        for (var h = 0; h < maxHistoryCols; h++)
                                          Builder(
                                            builder: (_) {
                                              RateHistoryPoint? pt;
                                              for (final r in allRates) {
                                                if (r.historyLog.length > h) {
                                                  final cand = r.historyLog[h];
                                                  if (pt == null ||
                                                      cand.updatedAt.isAfter(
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
                                                  alignment: Alignment.topLeft,
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        'history #${h + 1}',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                      Text(
                                                        _fmtDate(pt?.updatedAt),
                                                        style: const TextStyle(
                                                          fontSize: 10.5,
                                                        ),
                                                      ),
                                                      Text(
                                                        _fmtTime(pt?.updatedAt),
                                                        style: const TextStyle(
                                                          fontSize: 10.5,
                                                        ),
                                                      ),
                                                      Text(
                                                        'by ${pt?.updatedBy ?? '-'}',
                                                        style: const TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w600,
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
                                              (typedVal - r.todayRate).abs() >=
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
                                                      ? const Color(0xFFFFF59D)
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
                                                                TextAlign.right,
                                                            keyboardType:
                                                                const TextInputType.numberWithOptions(
                                                                  decimal: true,
                                                                ),
                                                            inputFormatters: [
                                                              FilteringTextInputFormatter.allow(
                                                                RegExp(
                                                                  r'[0-9.]',
                                                                ),
                                                              ),
                                                            ],
                                                            style:
                                                                const TextStyle(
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
                                                                    vertical: 5,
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
                                                      const SizedBox(width: 3),
                                                      Text(
                                                        r.unit,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w600,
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
                                                          r.historyLog.length >
                                                          h;
                                                      final hRate = hasVal
                                                          ? r.historyLog[h].rate
                                                          : null;
                                                      final prevRate =
                                                          (hasVal &&
                                                              r
                                                                      .historyLog
                                                                      .length >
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
                                                            left: verticalSep,
                                                          ),
                                                        ),
                                                        child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          alignment: Alignment
                                                              .centerRight,
                                                          child: Text(
                                                            hasVal
                                                                ? '${_fmtNum(hRate!)} ${r.unit}'
                                                                : r.unit,
                                                            maxLines: 1,
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                                  histChanged
                                                                  ? FontWeight
                                                                        .w800
                                                                  : FontWeight
                                                                        .w600,
                                                              color: histChanged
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
