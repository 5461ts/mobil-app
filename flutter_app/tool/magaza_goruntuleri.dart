// Mağaza ekran görüntülerini (ham hâliyle) üretir: uygulamanın gerçek ekranları, gerçek yazı tipleriyle,
// iPhone 6.9" çözünürlüğünde (440x956 nokta × 3 = 1320x2868 piksel).
//
// Çalıştırma (flutter_app klasöründe):
//   flutter test tool/magaza_goruntuleri.dart
// Çıktı: ../yayin/gorseller/ekran/ham/NN-ad.png
// Ardından mağaza ölçülerine ve başlıklı zemine yerleştirmek için (depo kökünde):
//   python scripts/magaza-ekran-goruntusu.py yayin/gorseller/ekran/ham
//
// test/ klasöründe değildir; GitHub'daki testlerle birlikte çalışmaz.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:degerim/app_state.dart';
import 'package:degerim/data/market.dart';
import 'package:degerim/engine/valuation.dart';
import 'package:degerim/main.dart';
import 'package:degerim/screens/result_screen.dart';
import 'package:degerim/services/bulut.dart';
import 'package:degerim/services/cevre.dart';
import 'package:degerim/services/harita.dart';

import '../test/bos_karo.dart';
import '../test/rapor_analiz_test.dart' show ornekCevre;

const _boyut = Size(440, 956);
const _oran = 3.0;
const _cikti = '../yayin/gorseller/ekran/ham';

Future<void> _yaziTipleriniYukle() async {
  final p = File(Platform.resolvedExecutable).parent.path.replaceAll('\\', '/');
  final i = p.indexOf('/bin/cache/');
  final kok = Platform.environment['FLUTTER_ROOT'] ?? (i > 0 ? p.substring(0, i) : p);
  final klasor = '$kok/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final ad in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf', 'roboto-black.ttf']) {
    roboto.addFont(Future.value(ByteData.sublistView(File('$klasor/$ad').readAsBytesSync())));
  }
  await roboto.load();
  final ikon = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(File('$klasor/materialicons-regular.otf').readAsBytesSync())));
  await ikon.load();
}

void main() {
  late MarketData market;
  late List<ValuationResult> ornekler;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _yaziTipleriniYukle();
    market = MarketData.fromJson(jsonDecode(File('assets/market.json').readAsStringSync()) as Map<String, dynamic>);
    ValuationResult deger(PropertyType t, String il, String ilce, void Function(ValuationInput) ayar) {
      final g = ValuationInput.defaults(t, il: il, ilce: ilce);
      ayar(g);
      return valuate(g, market)!;
    }

    ornekler = [
      deger(PropertyType.arsa, 'Ankara', 'Gölbaşı', (g) {
        g.imar = 'ticari';
        g.koseParsel = true;
        g.sinir = const [(39.7840, 32.8020), (39.7846, 32.8031), (39.7838, 32.8037), (39.7833, 32.8025)];
      }),
      deger(PropertyType.arsa, 'İzmir', 'Urla', (_) {}),
      deger(PropertyType.tarla, 'Konya', 'Çumra', (_) {}),
    ];
    haritaKaroSaglayiciTest = BosKaroSaglayici();
    cevreAnaliziTest = (_, _) async => ornekCevre;
    Hesap.testGiris = true;
    Hesap.testProfil = Profil(
      adSoyad: 'Ayşe Yılmaz',
      eposta: 'ayse@ornek.com',
      tur: 'yatirimci',
      il: 'Ankara',
      uyelik: DateTime(2026, 12, 1),
    );
    Directory(_cikti).createSync(recursive: true);
  });

  testWidgets('mağaza ekran görüntüleri', (tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = _boyut * _oran;
    tester.view.devicePixelRatio = _oran;
    addTearDown(tester.view.reset);

    final anahtar = GlobalKey();
    final state = AppState(MarketStore(market))..saved = [...ornekler];
    await tester.pumpWidget(RepaintBoundary(key: anahtar, child: DegerimApp(state: state)));
    await tester.pumpAndSettle();

    Future<void> resimleriYukle() async {
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pumpAndSettle();
    }

    Future<void> cek(String ad) async {
      await resimleriYukle();
      final sinir = tester.renderObject<RenderRepaintBoundary>(find.byKey(anahtar));
      final bayt = await tester.runAsync(() async {
        final img = await sinir.toImage(pixelRatio: _oran);
        final veri = await img.toByteData(format: ui.ImageByteFormat.png);
        return veri!.buffer.asUint8List();
      });
      File('$_cikti/$ad.png').writeAsBytesSync(bayt!);
      // ignore: avoid_print
      print('yazıldı: $_cikti/$ad.png');
    }

    Future<void> sekme(String etiket) async {
      await tester.tap(find.text(etiket).last);
      await tester.pumpAndSettle();
    }

    await cek('01-ana-sayfa');

    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => ResultScreen(result: ornekler.first, onNew: (_) {})));
    await tester.pumpAndSettle();
    await cek('02-rapor');
    // Raporun devamı (grafikler ve senaryolar)
    final kaydir = find.byType(Scrollable).first;
    final konum = tester.state<ScrollableState>(kaydir).position;
    konum.jumpTo((konum.maxScrollExtent * 0.35).clamp(0, konum.maxScrollExtent));
    await tester.pumpAndSettle();
    await cek('03-rapor-detay');
    nav.pop();
    await tester.pumpAndSettle();

    await sekme('Değerle');
    await cek('04-degerle');
    await sekme('Bölgeler');
    await cek('05-bolgeler');
    await sekme('Portföy');
    await cek('06-portfoy');
  });
}
