import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../data/market.dart';

const _cacheKey = 'degerim:market:v1';

/// Açılışta kullanılacak veri: paket içindeki ile daha önce indirilip önbelleğe alınandan yeni olanı.
/// İkisi aynı anda, arayüzü bekletmeden ayrı iş parçacıklarında çözülür. Böylece ilk ekran
/// doğrudan güncel veriyle açılır, sonradan değişip yeniden çizilmez.
Future<MarketData> baslangicVerisi() async {
  final paket = MarketData.loadBundled();
  MarketData? onbellek;
  try {
    final raw = (await SharedPreferences.getInstance()).getString(_cacheKey);
    if (raw != null) onbellek = await MarketData.parse(raw);
  } catch (_) {
    // bozuk önbellek yok sayılır
  }
  final p = await paket;
  return (onbellek != null && onbellek.olusturulma.compareTo(p.olusturulma) > 0) ? onbellek : p;
}

/// [marketDataUrl] tanımlıysa güncel veriyi indirir, doğrular ve önbelleğe alır.
/// Hata olursa sessizce eldeki veriyle devam eder.
Future<void> refreshMarketData(MarketStore store) async {
  if (marketDataUrl.isEmpty) return;
  try {
    final res = await http.get(Uri.parse(marketDataUrl)).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return;
    final body = utf8.decode(res.bodyBytes);
    final m = await MarketData.parse(body);
    if (m.olusturulma.compareTo(store.data.olusturulma) <= 0) return;
    store.replace(m);
    await (await SharedPreferences.getInstance()).setString(_cacheKey, body);
  } catch (_) {
    // ağ yoksa eldeki veri kullanılır
  }
}
