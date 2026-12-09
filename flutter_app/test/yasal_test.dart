import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:degerim/config.dart';
import 'package:degerim/screens/about_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('yasal metinler', () {
    for (final m in YasalMetin.values) {
      test('${m.name} yüklenir ve yer tutucuları doldurulur', () async {
        final metin = await m.yukle(rootBundle);
        expect(metin.trimLeft(), startsWith('# '));
        expect(metin, isNot(contains('{{')), reason: 'doldurulmamış yer tutucu kaldı');
      });
    }

    test('gizlilik politikası iletişim ve veri sorumlusunu içerir', () async {
      final metin = await YasalMetin.gizlilik.yukle(rootBundle);
      expect(metin, contains(destekEposta));
      expect(metin, contains(yayinciAdi));
      expect(metin, contains('Hesabımı sil'));
    });
  });

  test('kalın yazı ayrıştırılır', () {
    final s = kalinYazi('a **b** c');
    expect(s.map((t) => t.text), ['a ', 'b', ' c']);
    expect(s[1].style?.fontWeight, FontWeight.w700);
    expect(s[0].style, isNull);
  });

  test('markdown blokları: başlık, alt başlık, madde ve paragraf', () {
    final w = markdownBloklari('# Başlık\n\n## Alt\n\n- bir\n- iki\n\nsatır bir\nsatır iki\n');
    expect(w, hasLength(5)); // başlık + alt başlık + 2 madde + 1 birleşik paragraf
  });

  testWidgets('Hakkında ekranından gizlilik politikası açılır', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    expect(find.text('Hakkında'), findsOneWidget);
    expect(find.text('Gizlilik politikası'), findsOneWidget);

    await tester.tap(find.text('Gizlilik politikası'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1)); // sayfa geçişi
    // Metin dosyası gerçek G/Ç ile okunur; yüklenene kadar gerçek zamanda bekle
    final baslik = find.text('Gizlilik Politikası ve KVKK Aydınlatma Metni');
    for (var k = 0; k < 40 && baslik.evaluate().isEmpty; k++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(baslik, findsOneWidget);
    expect(find.textContaining('6698 sayılı'), findsOneWidget);
  });
}
