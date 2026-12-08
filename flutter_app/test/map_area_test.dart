import 'package:degerim/screens/map_area_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Haritada 4 köşeye dokununca alan hesaplanır ve geri döner', (tester) async {
    tester.view.physicalSize = const Size(420, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    double? sonuc;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => sonuc = await Navigator.of(ctx).push<double>(
                MaterialPageRoute(builder: (_) => const MapAreaScreen(il: 'Konya', hedef: 'Yüzölçümü')),
              ),
              child: const Text('aç'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();

    for (final o in const [Offset(140, 330), Offset(290, 320), Offset(300, 480), Offset(150, 500)]) {
      await tester.tapAt(o);
      await tester.pump(const Duration(milliseconds: 400)); // çift dokunma (yakınlaştırma) sayılmasın
    }
    await tester.pumpAndSettle();

    final metin = find.textContaining(' m²').evaluate().map((e) => (e.widget as Text).data).toList();
    // ignore: avoid_print
    print(metin);
    expect(find.textContaining('4 köşe'), findsOneWidget);
    expect(find.text('0 m²'), findsNothing);

    await tester.tap(find.textContaining('kullan'));
    await tester.pumpAndSettle();
    expect(sonuc, isNotNull);
    expect(sonuc, greaterThan(100000)); // zoom 13'te ~150×170 px ≈ birkaç yüz dönüm
  });
}
