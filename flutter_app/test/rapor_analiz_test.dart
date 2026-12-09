import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:degerim/data/market.dart';
import 'package:degerim/engine/karsilastirma.dart';
import 'package:degerim/engine/valuation.dart';
import 'package:degerim/services/cevre.dart';

/// Test ve ekran testleri için örnek çevre analizi
const ornekCevre = CevreAnalizi({
  CevreTuru.anaYol: EnYakin('Konya Yolu', 240, 39.7842, 32.8050),
  CevreTuru.otoyol: EnYakin('Gölbaşı Kavşağı', 6200, 39.80, 32.86),
  CevreTuru.sehir: EnYakin('Gölbaşı', 3100, 39.79, 32.81),
  CevreTuru.okul: EnYakin('Atatürk İlkokulu ve uzun bir okul adı denemesi', 850, 39.785, 32.806),
  CevreTuru.market: EnYakin(null, 1900, 39.79, 32.80),
  CevreTuru.toplu: EnYakin('Durak', 520, 39.783, 32.803),
});

void main() {
  late MarketData market;
  setUpAll(() {
    market = MarketData.fromJson(jsonDecode(File('assets/market.json').readAsStringSync()) as Map<String, dynamic>);
  });

  group('bölge karşılaştırması', () {
    test('ilçe, il ve Türkiye ortalamaları, sıra ve en pahalı/ucuz ilçeler', () {
      final r = valuate(ValuationInput.defaults(PropertyType.arsa, il: 'Ankara', ilce: 'Gölbaşı'), market)!;
      final k = bolgeKarsilastir(r, market)!;
      final ankara = market.province('Ankara')!;
      expect(k.ilceFiyati, market.findDistrict('Ankara', 'Gölbaşı')!.arsa);
      expect(k.ilOrtalamasi, closeTo(ankara.average('arsa'), 0.01));
      expect(k.turkiyeOrtalamasi, closeTo(market.nationalAverage('arsa'), 0.01));
      expect(k.ilceSayisi, ankara.districts.length);
      expect(k.sira, inInclusiveRange(1, k.ilceSayisi));
      expect(k.enPahali, hasLength(3));
      expect(k.enPahali.first.fiyat, greaterThanOrEqualTo(k.enPahali.last.fiyat));
      expect(k.enUcuz.first.fiyat, lessThanOrEqualTo(k.enUcuz.last.fiyat));
      expect(k.enPahali.first.fiyat, greaterThanOrEqualTo(k.ilceFiyati));
      expect(k.turkiyeYuzdeligi, inInclusiveRange(0, 100));
    });

    test('tarlada tarla fiyatları kullanılır; bilinmeyen il → null', () {
      final r = valuate(ValuationInput.defaults(PropertyType.tarla, il: 'Konya', ilce: 'Çumra'), market)!;
      expect(bolgeKarsilastir(r, market)!.ilceFiyati, market.findDistrict('Konya', 'Çumra')!.tarla);
      final baska = ValuationResult.fromJson(r.toJson()..['input'] = (r.input.toJson()..['il'] = 'Yok'));
      expect(bolgeKarsilastir(baska, market), isNull);
    });

    test('fark yüzdesi', () {
      expect(BolgeKarsilastirmasi.fark(110, 100), closeTo(10, 1e-9));
      expect(BolgeKarsilastirmasi.fark(90, 100), closeTo(-10, 1e-9));
      expect(BolgeKarsilastirmasi.fark(5, 0), 0);
    });
  });

  group('çevre analizi', () {
    test('Overpass yanıtından her tür için en yakın yer bulunur (yol çizgisine dik mesafe)', () {
      const e = 39.784, b = 32.802;
      final a = cevreYanitiniOku(
        jsonEncode({
          'elements': [
            {
              'type': 'node',
              'lat': 39.790,
              'lon': 32.802,
              'tags': {'amenity': 'school', 'name': 'Uzak Okul'},
            },
            {
              'type': 'way',
              'center': {'lat': 39.786, 'lon': 32.802},
              'tags': {'amenity': 'school', 'name': 'Yakın Okul'},
            },
            {
              'type': 'node',
              'lat': 39.784,
              'lon': 32.83,
              'tags': {'place': 'town', 'name': 'Kasaba'},
            },
            {
              'type': 'node',
              'lat': 39.70,
              'lon': 32.802,
              'tags': {'shop': 'bakery'},
            }, // ilgisiz
            {
              // Parselin 0,001° doğusundan kuzey-güney geçen yol: uç noktalar uzak, çizgi yakın
              'type': 'way',
              'geometry': [
                {'lat': 39.77, 'lon': 32.803},
                {'lat': 39.80, 'lon': 32.803},
              ],
              'tags': {'highway': 'primary', 'ref': 'D750'},
            },
          ],
        }),
        e,
        b,
      );
      expect(a.enYakinlar[CevreTuru.okul]!.ad, 'Yakın Okul');
      expect(a.enYakinlar[CevreTuru.okul]!.mesafe, closeTo(222, 3));
      expect(a.enYakinlar[CevreTuru.anaYol]!.mesafe, closeTo(85, 3)); // 0,001° boylam × cos(39,8°)
      expect(a.enYakinlar[CevreTuru.anaYol]!.ad, 'D750');
      expect(a.enYakinlar[CevreTuru.sehir]!.ad, 'Kasaba');
      expect(a.enYakinlar.containsKey(CevreTuru.market), isFalse);
      expect(cevreYanitiniOku('{}', e, b).enYakinlar, isEmpty);
    });

    test('yakınlık puanı mesafe arttıkça azalır; konum puanı 0–100', () {
      for (final t in CevreTuru.values) {
        expect(t.puan(0), 1);
        expect(t.puan(t.cokYakin), 1);
        expect(t.puan(t.yakin), lessThan(1));
        expect(t.puan(t.yakin), greaterThan(t.puan(t.yaricap)));
        expect(t.puan(null), 0);
      }
      expect(const CevreAnalizi({}).puan(PropertyType.arsa), 0);
      final hepsiYakin = CevreAnalizi({for (final t in CevreTuru.values) t: const EnYakin(null, 10, 0, 0)});
      expect(hepsiYakin.puan(PropertyType.tarla), 100);
      expect(ornekCevre.puan(PropertyType.arsa), inInclusiveRange(1, 99));
    });

    test('saklanıp geri okunur', () {
      final geri = CevreAnalizi.fromJson(jsonDecode(jsonEncode(ornekCevre.toJson())) as Map<String, dynamic>);
      expect(geri.enYakinlar.keys, ornekCevre.enYakinlar.keys);
      expect(geri.enYakinlar[CevreTuru.okul]!.ad, ornekCevre.enYakinlar[CevreTuru.okul]!.ad);
      expect(geri.puan(PropertyType.arsa), ornekCevre.puan(PropertyType.arsa));
    });

    test('sorgu tüm türleri ve parsel koordinatını içerir', () {
      final q = overpassSorgusu(39.784, 32.802);
      for (final x in [
        'school',
        'hospital',
        'supermarket',
        'pharmacy',
        'motorway_junction',
        'bus_stop',
        'place',
        'primary',
      ]) {
        expect(q, contains(x));
      }
      expect(q, contains('39.784000,32.802000'));
    });
  });
}
