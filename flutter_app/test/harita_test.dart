import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:degerim/engine/valuation.dart';
import 'package:degerim/screens/harita_screen.dart';
import 'package:degerim/services/harita.dart';
import 'package:degerim/services/tkgm_dosya.dart';
import 'package:degerim/widgets/tkgm_rehberi.dart';

import 'bos_karo.dart';

void main() {
  setUpAll(() => haritaKaroSaglayiciTest = BosKaroSaglayici());

  group('alan hesabı', () {
    test('yaklaşık 100 m × 100 m kare ≈ 10.000 m²', () {
      // Ankara civarı: 1° enlem ≈ 111.000 m; 1° boylam ≈ 111.000 × cos(39.9°)
      const e = 39.9, b = 32.8;
      const de = 100 / 111320;
      final db = 100 / (111320 * 0.76735);
      final a = jeodezikAlan([(e, b), (e, b + db), (e + de, b + db), (e + de, b)]);
      expect(a, closeTo(10000, 60));
    });

    test('köşe sırası (saat yönü) alanı değiştirmez; 3 köşeden az → 0', () {
      final k = [(39.0, 32.0), (39.001, 32.0), (39.001, 32.001), (39.0, 32.001)];
      expect(jeodezikAlan(k), closeTo(jeodezikAlan(k.reversed.toList()), 0.001));
      expect(jeodezikAlan(k.take(2).toList()), 0);
    });
  });

  test('parsel sınırı rapor kaydıyla birlikte saklanıp geri okunur', () {
    final i = ValuationInput.defaults(PropertyType.tarla, il: 'Konya', ilce: 'Çumra')
      ..sinir = const [(37.1, 32.7), (37.101, 32.7), (37.101, 32.702)];
    final geri = ValuationInput.fromJson(jsonDecode(jsonEncode(i.toJson())) as Map<String, dynamic>);
    expect(geri.sinir, i.sinir);
    // Eski kayıtlarda alan yok → null
    final eski = i.toJson()..remove('sinir');
    expect(ValuationInput.fromJson(eski).sinir, isNull);
  });

  test('TKGM GeoJSON dosyasındaki sınır (enlem, boylam) olarak gelir', () {
    final p = tkgmDosyasiniOku(
      jsonEncode({
        'type': 'Feature',
        'properties': {'Ada': '101', 'ParselNo': '5'},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [
            [
              [32.7, 37.1],
              [32.701, 37.1],
              [32.701, 37.101],
              [32.7, 37.1],
            ],
          ],
        },
      }),
    );
    expect(p.sinirlar, hasLength(1));
    expect(p.sinirlar.first.first, (37.1, 32.7));
  });

  test('arama başlıkları HTTP için geçerli (yalnızca ASCII)', () {
    for (final v in yerAramaBasliklari.values) {
      expect(v.codeUnits.every((c) => c >= 0x20 && c < 0x7f), isTrue, reason: v);
    }
  });

  test('yer arama yanıtı okunur', () {
    final l = yerSonuclariniOku(
      jsonEncode([
        {
          'lat': '39.7848',
          'lon': '32.8121',
          'display_name': 'Gölbaşı, Ankara, Türkiye',
          'boundingbox': ['39.70', '39.90', '32.70', '32.95'],
        },
        {'lat': 'x', 'lon': '1'}, // bozuk kayıt atlanır
      ]),
    );
    expect(l, hasLength(1));
    expect(l.first.ad, 'Gölbaşı, Ankara');
    expect(l.first.kutu, [39.70, 39.90, 32.70, 32.95]);
    expect(yerSonuclariniOku('{}'), isEmpty);
  });

  testWidgets('haritada dokunarak sınır çizilir, alan gösterilir, sonuç döner', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    HaritaSonucu? sonuc;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  sonuc = await Navigator.of(c)
                      .push<HaritaSonucu>(MaterialPageRoute(builder: (_) => const HaritaEkrani()));
                },
                child: const Text('aç'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();

    final dugme = find.widgetWithText(FilledButton, 'Bu sınırı kullan');
    expect(dugme, findsOneWidget);
    expect(tester.widget<FilledButton>(dugme).onPressed, isNull, reason: '3 köşe olmadan onaylanamaz');

    final harita = tester.getCenter(find.byType(FlutterMap));
    for (final d in const [Offset(-60, -60), Offset(60, -60), Offset(60, 60), Offset(-60, 60)]) {
      await tester.tapAt(harita + d);
      await tester.pump(const Duration(milliseconds: 400)); // çift dokunma yakınlaştırması sayılmasın
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('Alan:'), findsOneWidget);
    expect(find.textContaining('4 köşe'), findsOneWidget);

    // Geri al → 3 köşe
    await tester.tap(find.byTooltip('Son köşeyi geri al'));
    await tester.pumpAndSettle();
    expect(find.textContaining('3 köşe'), findsOneWidget);

    await tester.tap(dugme);
    await tester.pumpAndSettle();
    expect(sonuc!.sinir, hasLength(3));
    expect(sonuc!.tkgm, isNull);
    expect(jeodezikAlan(sonuc!.sinir), greaterThan(0));
  });

  test('konumdan adres okunur (il, ilçe adayları, mahalle)', () {
    final a = adresOku(jsonEncode({
      'address': {
        'suburb': 'Gaziosmanpaşa Mahallesi',
        'town': 'Gölbaşı',
        'province': 'Ankara',
        'country_code': 'tr',
      },
    }))!;
    expect(a.il, 'Ankara');
    expect(a.ilceAdaylari, ['Gölbaşı']);
    expect(a.mahalle, 'Gaziosmanpaşa Mah.');
    final koy = adresOku(jsonEncode({
      'address': {'village': 'Alibeyhöyüğü', 'county': 'Çumra', 'state': 'Konya', 'country_code': 'tr'},
    }))!;
    expect((koy.il, koy.mahalle), ('Konya', 'Alibeyhöyüğü'));
    expect(koy.ilceAdaylari, ['Çumra']);
    expect(adresOku(jsonEncode({'address': {'country_code': 'gr', 'state': 'Attica'}})), isNull);
    expect(adresOku(jsonEncode({'error': 'Unable to geocode'})), isNull);
  });

  test('TKGM dosyasında en büyük parça, kapanış noktası olmadan seçilir', () {
    final p = tkgmDosyasiniOku(jsonEncode({
      'type': 'Feature',
      'properties': {},
      'geometry': {
        'type': 'MultiPolygon',
        'coordinates': [
          [
            [[32.7, 37.1], [32.7001, 37.1], [32.7001, 37.1001], [32.7, 37.1]],
          ],
          [
            [[32.8, 37.2], [32.81, 37.2], [32.81, 37.21], [32.8, 37.21], [32.8, 37.2]],
          ],
        ],
      },
    }));
    expect(p.enBuyukSinir, [(37.2, 32.8), (37.2, 32.81), (37.21, 32.81), (37.21, 32.8)]);
  });

  testWidgets('TKGM rehberi: adımlar görünür, seçilen dosyadaki parsel haritaya aynen çizilir', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tkgmDosyaSeciciTest = () async => jsonEncode({
      'type': 'Feature',
      'properties': {'Ada': '101', 'ParselNo': '5', 'Alan': '1.250,50', 'Nitelik': 'TARLA'},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [[32.7, 37.1], [32.701, 37.1], [32.701, 37.101], [32.7, 37.101], [32.7, 37.1]],
        ],
      },
    });
    addTearDown(() => tkgmDosyaSeciciTest = null);

    HaritaSonucu? sonuc;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                sonuc = await Navigator.of(c).push<HaritaSonucu>(MaterialPageRoute(builder: (_) => const HaritaEkrani()));
              },
              child: const Text('aç'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();

    await tester.tap(find.text("TKGM'den parseli aynen al"));
    await tester.pumpAndSettle();
    expect(find.text("TKGM Parsel Sorgu'yu aç"), findsOneWidget);
    expect(find.textContaining('"İndir"e dokunun'), findsOneWidget);

    await tester.ensureVisible(find.text('İndirdiğim dosyayı seç'));
    await tester.tap(find.text('İndirdiğim dosyayı seç'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Ada 101 / Parsel 5'), findsOneWidget);
    expect(find.textContaining('Tapu alanı 1.251 m²'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Bu sınırı kullan'));
    await tester.pumpAndSettle();
    expect(sonuc!.sinir, hasLength(4));
    expect(sonuc!.tkgm!.parsel, '5');
  });
}
