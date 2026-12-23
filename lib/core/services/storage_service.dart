// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'dart:convert';
//
// import 'package:shared_preferences/shared_preferences.dart';
//
// import '../../models/app_state.dart';
//
// class StorageService {
//   static const String _storageKey = 'asli_bill_subhash_jewellers_v1';
//
//   Future<AppStateData?> load() async {
//     final prefs = await SharedPreferences.getInstance();
//     final raw = prefs.getString(_storageKey);
//     if (raw == null || raw.isEmpty) return null;
//     try {
//       final map = jsonDecode(raw) as Map<String, dynamic>;
//       return AppStateData.fromJson(map);
//     } catch (_) {
//       return null;
//     }
//   }
//
//   Future<void> save(AppStateData state) async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.setString(_storageKey, jsonEncode(state.toJson()));
//   }
//
//   Future<void> clear() async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.remove(_storageKey);
//   }
// }
