import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../data/market.dart';

const _cacheKey = 'degerim:market:v1';

/// 1) Önbellekteki veri paket içindekinden yeniyse onu kullanır.
/// 2) [marketDataUrl] tanımlıysa güncel veriyi indirir, doğrular ve önbelleğe alır.
/// Hata olursa sessizce paket içi veriyle devam eder.
Future<void> refreshMarketData(MarketStore store) async {
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      final m = MarketData.fromJson(jsonDecode(cached) as Map<String, dynamic>);
      if (m.olusturulma.compareTo(store.data.olusturulma) > 0) store.replace(m);
    }
  } catch (_) {
    // bozuk önbellek yok sayılır
  }

  if (marketDataUrl.isEmpty) return;
  try {
    final res = await http.get(Uri.parse(marketDataUrl)).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return;
    final body = utf8.decode(res.bodyBytes);
    final m = MarketData.fromJson(jsonDecode(body) as Map<String, dynamic>);
    if (m.olusturulma.compareTo(store.data.olusturulma) <= 0) return;
    store.replace(m);
    await prefs?.setString(_cacheKey, body);
  } catch (_) {
    // ağ yoksa paket içi veri kullanılır
  }
}
