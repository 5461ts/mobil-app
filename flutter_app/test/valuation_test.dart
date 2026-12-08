import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:degerim/data/il_merkezleri.dart';
import 'package:degerim/data/market.dart';
import 'package:degerim/screens/map_area_screen.dart';
import 'package:latlong2/latlong.dart';
import 'package:degerim/engine/valuation.dart';
import 'package:degerim/util/format.dart';
import 'package:flutter_test/flutter_test.dart';

extension on ValuationInput {
  ValuationInput apply(void Function(ValuationInput) f) {
    f(this);
    return this;
  }
}

void main() {
  final market = MarketData.fromJson(
    jsonDecode(File('assets/market.json').readAsStringSync()) as Map<String, dynamic>,
  );

  // Beklenen değerler Expo (React Native) sürümünün aynı girdilerle ürettiği sonuçlardır.
  test('Daire — Kadıköy, 110 m², 2+1, deniz manzaralı, site içinde', () {
    final i = ValuationInput.defaults(PropertyType.daire, il: 'İstanbul', ilce: 'Kadıköy')
      ..odaSayisi = '2+1'
      ..manzara = 'deniz'
      ..siteIcinde = true;
    expect(tl(valuate(i, market)!.deger), '14.620.106 ₺');
  });

  test('Müstakil — Bodrum, 180 m² + 300 m² bahçe, havuzlu', () {
    final i = ValuationInput.defaults(PropertyType.mustakil, il: 'Muğla', ilce: 'Bodrum')..havuz = true;
    expect(tl(valuate(i, market)!.deger), '40.912.686 ₺');
  });

  test('Arsa — Gölbaşı, 500 m², ticari, köşe, ada/parsel', () {
    final i = ValuationInput.defaults(PropertyType.arsa, il: 'Ankara', ilce: 'Gölbaşı')
      ..imar = 'ticari'
      ..koseParsel = true
      ..ada = '1234'
      ..parsel = '7';
    final r = valuate(i, market)!;
    expect(tl(r.deger), '9.963.323 ₺');
    expect(r.guven, 73);
  });

  test('Tarla — Çumra, 25 dönüm, sulu, ruhsatlı kuyu', () {
    final i = ValuationInput.defaults(PropertyType.tarla, il: 'Konya', ilce: 'Çumra')
      ..alan = 25000
      ..araziTipi = 'sulu'
      ..suKaynagi = 'kuyu';
    expect(tl(valuate(i, market)!.deger), '4.337.480 ₺');
  });

  test('Eksik girdi sonuç üretmez', () {
    expect(valuate(ValuationInput.defaults(PropertyType.daire), market), isNull);
    final i = ValuationInput.defaults(PropertyType.daire, il: 'İstanbul', ilce: 'Kadıköy')..alan = 0;
    expect(valuate(i, market), isNull);
  });

  test('Sonuç JSON ile kaydedilip geri okunabilir', () {
    final i = ValuationInput.defaults(PropertyType.arsa, il: 'Ankara', ilce: 'Gölbaşı');
    final r = valuate(i, market)!;
    final back = ValuationResult.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
    expect(back.deger, r.deger);
    expect(back.input.imar, 'konut');
    expect(back.factors.length, r.factors.length);
  });

  test('Biçimlendirme', () {
    expect(tl(1234567), '1.234.567 ₺');
    expect(tlKisa(18300000), '18,3 Mn ₺');
    expect(yuzde(1.08), '+%8');
    expect(yuzde(0.955), '−%4,5');
    expect(donum(25000), '25');
  });

  test('Satış senaryoları: hızlı < piyasa < bekleyerek', () {
    final daire = valuate(
        ValuationInput.defaults(PropertyType.daire, il: 'İstanbul', ilce: 'Kadıköy')
          ..odaSayisi = '2+1'
          ..manzara = 'deniz'
          ..siteIcinde = true,
        market)!;
    final d = satisSenaryolari(daire);
    expect(d.map((s) => s.tip), [SenaryoTip.hizli, SenaryoTip.piyasa, SenaryoTip.bekle]);
    expect(tl(d[0].fiyat), '13.450.497 ₺'); // %8 indirim
    expect(d[1].fiyat, daire.deger);
    expect(d[2].fiyat, greaterThan(daire.deger));
    expect(d[2].baslik, '6 ay bekleyerek');

    final tarla = valuate(
        ValuationInput.defaults(PropertyType.tarla, il: 'Konya', ilce: 'Çumra')..alan = 25000, market)!;
    final t = satisSenaryolari(tarla);
    expect(t[0].oran, closeTo(1 - 0.17, 1e-9)); // tarla %15 + küçük piyasa %2
    expect(t[2].baslik, '12 ay bekleyerek');
  });

  test('Haritada çizilen alan: 100 m × 100 m kare ≈ 10.000 m²', () {
    const lat = 39.0, lon = 35.0;
    final dLat = 100 / 111320, dLon = 100 / (111320 * math.cos(lat * math.pi / 180));
    final kare = [
      const LatLng(lat, lon),
      LatLng(lat, lon + dLon),
      LatLng(lat + dLat, lon + dLon),
      LatLng(lat + dLat, lon),
    ];
    expect(cokgenAlani(kare), closeTo(10000, 60));
    expect(cokgenAlani(kare.reversed.toList()), closeTo(10000, 60)); // yön fark etmez
    expect(cokgenAlani(kare.take(2).toList()), 0);
  });

  test('81 ilin hepsinin harita merkezi var', () {
    expect(ilMerkezleri.length, 81);
    for (final p in market.provinces) {
      expect(ilMerkezleri.containsKey(p.name), isTrue, reason: p.name);
    }
  });

  test('Endeksa tipi ek bilgiler fiyatı doğru yönde etkiler ve kaydedilir', () {
    ValuationInput daire() => ValuationInput.defaults(PropertyType.daire, il: 'İstanbul', ilce: 'Kadıköy');
    final temel = valuate(daire(), market)!.deger;

    double d(void Function(ValuationInput) ayar) => valuate(daire()..apply(ayar), market)!.deger;
    expect(d((x) => x.banyoSayisi = 2), greaterThan(temel));
    expect(d((x) => x.cephe = 'guney'), greaterThan(temel));
    expect(d((x) => x.cephe = 'kuzey'), lessThan(temel));
    expect(d((x) => x.netAlan = 75), lessThan(temel)); // 75/110 düşük oran
    expect(d((x) => x.tapuDurumu = 'katIrtifaki'), lessThan(temel));
    expect(d((x) => x.tapuDurumu = 'kooperatif'), lessThan(d((x) => x.tapuDurumu = 'katIrtifaki')));
    expect(d((x) => x.kullanim = 'kiracili'), lessThan(temel));
    expect(d((x) => x.binaKatSayisi = 12), temel); // bilgi amaçlı

    final tarla = ValuationInput.defaults(PropertyType.tarla, il: 'Konya', ilce: 'Çumra');
    final t0 = valuate(tarla, market)!.deger;
    expect(valuate(tarla..urunDurumu = 'dikili', market)!.deger, greaterThan(t0));

    final x = daire()
      ..netAlan = 95
      ..banyoSayisi = 2
      ..binaKatSayisi = 8
      ..cephe = 'guney'
      ..tapuDurumu = 'katIrtifaki'
      ..kullanim = 'kiracili';
    final y = ValuationInput.fromJson(jsonDecode(jsonEncode(x.toJson())) as Map<String, dynamic>);
    expect(y.toJson(), x.toJson());
  });
}
