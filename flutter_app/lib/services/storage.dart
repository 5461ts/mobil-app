import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../engine/valuation.dart';

/// Kaydedilen analizler (portföy) cihazda saklanır.
class SavedStore {
  static const _key = 'degerim:analizler:v1';

  static Future<List<ValuationResult>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return [];
      return [
        for (final j in (jsonDecode(raw) as List)) ValuationResult.fromJson(j as Map<String, dynamic>),
      ];
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<ValuationResult> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode([for (final r in list) r.toJson()]));
    } catch (_) {
      // depolama hatası uygulamayı durdurmamalı
    }
  }
}
