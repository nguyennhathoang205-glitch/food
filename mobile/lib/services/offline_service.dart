// ============================================================
// OFFLINE SERVICE - quet/ghi bua an khi khong co mang
//  - OfflineFoods : bang dinh duong 88 mon dong goi san trong app
//  - OfflineMealQueue : hang doi bua an chua gui, tu dong dong bo khi co mang
// ============================================================

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/explorer_catalog_data.dart';

class OfflineFood {
  final int classId;
  final String nameVi;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;
  final int portionG;

  const OfflineFood({
    required this.classId,
    required this.nameVi,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
    required this.portionG,
  });

  factory OfflineFood.fromJson(Map<String, dynamic> j) => OfflineFood(
        classId: (j['class_id'] as num?)?.toInt() ?? 0,
        nameVi: (j['name_vi'] ?? '').toString(),
        calories: (j['calories'] as num?)?.toDouble() ?? 0,
        proteinG: (j['protein_g'] as num?)?.toDouble() ?? 0,
        fatG: (j['fat_g'] as num?)?.toDouble() ?? 0,
        carbsG: (j['carbs_g'] as num?)?.toDouble() ?? 0,
        portionG: (j['portion_g'] as num?)?.toInt() ?? 250,
      );
}

/// True neu loi la loi mang (mat ket noi, backend tat, timeout, loi DNS/SSL luc song yeu).
bool isNetworkError(Object e) {
  final s = e.toString().toLowerCase();
  return s.contains('socketexception') ||
      s.contains('clientexception') ||
      s.contains('handshakeexception') ||
      s.contains('httpexception') ||
      s.contains('oserror') ||
      s.contains('failed to fetch') ||
      s.contains('failed host lookup') ||
      s.contains('network is unreachable') ||
      s.contains('timeoutexception') ||
      s.contains('connection');
}

class OfflineFoods {
  static List<OfflineFood>? _cache;
  static List<OfflineFood>? _expandedCache;
  static Map<String, int>? _normalizedNameToId;

  static String _normName(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static Future<List<OfflineFood>> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString('assets/foods_offline.json');
    final list = (jsonDecode(raw) as List)
        .whereType<Map<String, dynamic>>()
        .map(OfflineFood.fromJson)
        .where((f) => f.nameVi.isNotEmpty)
        .toList();
    _cache = list;
    final map = <String, int>{};
    for (final f in list) {
      map.putIfAbsent(_normName(f.nameVi), () => f.classId);
    }
    _normalizedNameToId = map;
    return list;
  }

  /// Nap toan bo kho 150+ mon luu san trong may (88 mon TFLite + 43 mon mo rong
  /// + 26 cong thuc Viet) de nguoi dung chon/tim khi mat mang ma khong bi go bo.
  static Future<List<OfflineFood>> loadAllSearchable() async {
    final cached = _expandedCache;
    if (cached != null) return cached;
    final base = await load();
    final merged = <OfflineFood>[...base];
    final seenNames = <String>{
      for (final f in base) foldVietnameseText(f.nameVi),
    };
    var synthId = 20000;
    for (final item in [...kExtraExploreFoods, ...kBuiltInVietnameseRecipes]) {
      final key = foldVietnameseText(item.title);
      if (key.isEmpty || seenNames.contains(key)) continue;
      seenNames.add(key);
      merged.add(
        OfflineFood(
          classId: item.classId ?? synthId++,
          nameVi: item.title,
          calories: item.calories,
          proteinG: item.proteinG,
          fatG: item.fatG,
          carbsG: item.carbsG,
          portionG: item.baseGrams,
        ),
      );
    }
    _expandedCache = merged;
    return merged;
  }

  /// Tim nhanh mon trong 88 mon TFLite theo [classId].
  static OfflineFood? byClassIdSync(int classId) {
    final list = _cache;
    if (list == null) return null;
    for (final f in list) {
      if (f.classId == classId) return f;
    }
    return null;
  }

  /// Khop nhanh ten mon/thanh phan voi classId anh thu nho da xac minh (neu co).
  static int? matchClassIdSync(String rawName) {
    final map = _normalizedNameToId;
    if (map == null || map.isEmpty) return null;
    final key = _normName(rawName);
    if (key.length < 3) return null;
    final exact = map[key];
    if (exact != null) return exact;

    // Chi khop theo chuoi con cho cac ten mon ro nghia (>= 4 ky tu) de tranh nham.
    int? bestId;
    int bestLen = 0;
    for (final entry in map.entries) {
      if (entry.key.length < 4) continue;
      if (key.contains(entry.key) && entry.key.length > bestLen) {
        bestId = entry.value;
        bestLen = entry.key.length;
      }
    }
    return bestId;
  }
}

class OfflineMealQueue {
  static const _key = 'offline_meal_queue_v1';

  static Future<List<Map<String, dynamic>>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List).whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _write(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(items));
  }

  static Future<int> count() async => (await _read()).length;

  static Future<void> enqueue(Map<String, dynamic> mealJson) async {
    final items = await _read();
    items.add({...mealJson, 'queued_at': DateTime.now().toIso8601String()});
    await _write(items);
  }

  /// Gui lai cac bua da luu offline. [send] tra true neu gui thanh cong.
  /// Tra ve so bua da dong bo.
  static Future<int> flush(
    Future<bool> Function(Map<String, dynamic> meal) send,
  ) async {
    final items = await _read();
    if (items.isEmpty) return 0;
    final remaining = <Map<String, dynamic>>[];
    var synced = 0;
    for (final m in items) {
      var ok = false;
      try {
        ok = await send(m);
      } catch (_) {
        ok = false;
      }
      if (ok) {
        synced++;
      } else {
        remaining.add(m);
      }
    }
    await _write(remaining);
    return synced;
  }
}

