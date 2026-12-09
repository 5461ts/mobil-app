import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:degerim/engine/valuation.dart';
import 'package:degerim/screens/harita_screen.dart';
import 'package:degerim/services/harita.dart';
import 'package:degerim/services/tkgm_dosya.dart';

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
    List<(double, double)>? sonuc;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  sonuc = await Navigator.of(c)
                      .push<List<(double, double)>>(MaterialPageRoute(builder: (_) => const HaritaEkrani()));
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
    expect(sonuc, hasLength(3));
    expect(jeodezikAlan(sonuc!), greaterThan(0));
  });
}
