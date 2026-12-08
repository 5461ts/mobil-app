import 'dart:convert';
import 'dart:io';

import 'package:degerim/data/market.dart';
import 'package:degerim/engine/valuation.dart';
import 'package:degerim/util/format.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
