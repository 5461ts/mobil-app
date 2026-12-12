import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:degerim/screens/result_screen.dart';

void main() {
  test('rayiç sorgu adresi ilçe belediyesini e-Devlet\'te arar', () {
    final u = rayicSorguAdresi('Konya', 'Selçuklu');
    expect(u.host, 'www.turkiye.gov.tr');
    expect(u.queryParameters['aranan'], 'Selçuklu arsa');
    expect(rayicSorguAdresi('Bilecik', 'Merkez').queryParameters['aranan'], 'Bilecik arsa');
  });

  testWidgets('rayiç kartı ilçe adını gösterir', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: RayicKarti(il: 'Konya', ilce: 'Çumra'))));
    expect(find.text('Resmî taban değer (belediye rayici)'), findsOneWidget);
    expect(find.textContaining('Çumra belediyesinin'), findsOneWidget);
  });
}
