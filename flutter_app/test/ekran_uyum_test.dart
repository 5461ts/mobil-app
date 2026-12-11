// Her ekranın farklı telefon boyutlarında ve büyük yazı ayarında taşmadan çizildiğini doğrular.
// Taşma (sarı-siyah şerit) ya da çizim hatası olursa hangi ekran/boyut/yazı ölçeğinde olduğunu yazar.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:degerim/app_state.dart';
import 'package:degerim/data/market.dart';
import 'package:degerim/engine/valuation.dart';
import 'package:degerim/main.dart';
import 'package:degerim/screens/about_screen.dart';
import 'package:degerim/screens/harita_screen.dart';
import 'package:degerim/services/abonelik.dart';
import 'package:degerim/services/bulut.dart';
import 'package:degerim/screens/emsal_screen.dart';
import 'package:degerim/screens/premium_screen.dart';
import 'package:degerim/services/cevre.dart';
import 'package:degerim/services/harita.dart';

import 'bos_karo.dart';
import 'rapor_analiz_test.dart' show ornekCevre;
import 'package:degerim/screens/account_screen.dart';
import 'package:degerim/screens/giris_screen.dart';
import 'package:degerim/screens/result_screen.dart';

/// Gerçek yazı tipi yüklenir; test yazı tipi her harfi kare çizer ve sonuçları yanıltır.
Future<void> _yaziTipleriniYukle() async {
  final kok = Platform.environment['FLUTTER_ROOT'] ?? _flutterKoku();
  final klasor = '$kok/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final ad in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf', 'roboto-black.ttf']) {
    final f = File('$klasor/$ad');
    if (f.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await roboto.load();
  if (Platform.environment['GITHUB_ACTIONS'] == 'true') {
    // ignore: avoid_print
    print('::notice title=ekran-uyum yazı tipi::$klasor bulundu=${File('$klasor/roboto-regular.ttf').existsSync()}');
  }
  final ikon = FontLoader('MaterialIcons');
  final f = File('$klasor/materialicons-regular.otf');
  if (f.existsSync()) ikon.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await ikon.load();
}

String _flutterKoku() {
  // flutter_tester'ın yolundan SDK kökü: <kök>/bin/cache/artifacts/engine/<platform>/flutter_tester
  final p = File(Platform.resolvedExecutable).parent.path.replaceAll('\\', '/');
  final i = p.indexOf('/bin/cache/');
  return i > 0 ? p.substring(0, i) : p;
}

const _boyutlar = <String, Size>{
  'küçük iPhone (SE 1)': Size(320, 568),
  'küçük Android': Size(360, 640),
  'iPhone SE 2/3': Size(375, 667),
  'iPhone 15': Size(393, 852),
  'iPhone Pro Max': Size(430, 932),
  'uzun Android': Size(360, 800),
  'yatay telefon': Size(740, 360),
  'tablet / katlanabilir': Size(800, 1280),
};

const _yaziOlcekleri = [1.0, 1.3, 2.0];

void main() {
  late MarketData market;
  late ValuationResult ornek;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _yaziTipleriniYukle();
    market = MarketData.fromJson(jsonDecode(File('assets/market.json').readAsStringSync()) as Map<String, dynamic>);
    final i = ValuationInput.defaults(PropertyType.arsa, il: 'Ankara', ilce: 'Gölbaşı')
      ..imar = 'ticari'
      ..koseParsel = true
      ..sinir = const [(39.7840, 32.8020), (39.7846, 32.8031), (39.7838, 32.8037), (39.7833, 32.8025)];
    ornek = valuate(i, market)!;
    haritaKaroSaglayiciTest = BosKaroSaglayici();
    cevreAnaliziTest = (_, _) async => ornekCevre;
    // Abonelik açık, kullanıcı ücretsiz üyede (mağazasız örnek fiyatlarla)
    Abonelik.testAcik = true;
    Abonelik.testPaketler = const [
      AbonelikPaketi(yillik: true, fiyat: '₺1.499,99', tutar: 1499.99, aylikKarsilik: '₺125,00', denemeGun: 7),
      AbonelikPaketi(yillik: false, fiyat: '₺199,99', tutar: 199.99, denemeGun: 7),
    ];
    // Giriş yapılmış kullanıcı (sunucusuz); en uzun ad ve tür ile
    Hesap.testGiris = true;
    Hesap.testProfil = Profil(
      adSoyad: 'Abdurrahmangazi Karamustafaoğulları',
      eposta: 'uzun.bir.eposta.adresi@ornekalanadi.com.tr',
      telefon: '0 532 123 45 67',
      tur: 'ciftci',
      il: 'Kahramanmaraş',
      uyelik: DateTime(2026, 12, 10),
    );
  });

  final senaryolar = [
    for (final MapEntry(key: ad, value: boyut) in _boyutlar.entries)
      for (final olcek in _yaziOlcekleri) (ad, boyut, olcek, false),
    // Klavye açıkken (ekranın alt ~yarısı kapanır) küçük telefonlarda formlar
    ('küçük iPhone (SE 1), klavye açık', const Size(320, 568), 1.0, true),
    ('küçük Android, klavye açık', const Size(360, 640), 1.3, true),
  ];

  for (final (ad, boyut, olcek, klavye) in senaryolar) {
    testWidgets('$ad ${boyut.width.toInt()}x${boyut.height.toInt()}, yazı x$olcek', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = boyut * 3;
      tester.view.devicePixelRatio = 3;
      if (klavye) tester.view.viewInsets = const FakeViewPadding(bottom: 290 * 3);
      tester.platformDispatcher.textScaleFactorTestValue = olcek;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final hatalar = <String>[];
      var ekran = 'başlangıç';
      final eski = FlutterError.onError;
      FlutterError.onError = (d) {
        final yer = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(d.toString())?.group(0) ?? '?';
        hatalar.add('[$ekran] ${d.exceptionAsString().split('\n').first} ($yer)');
      };
      try {
        final state = AppState(MarketStore(market))..saved = [ornek];
        await tester.pumpWidget(DegerimApp(state: state));
        await tester.pumpAndSettle();

        Future<void> gez(String ad) async {
          ekran = ad;
          await tester.pumpAndSettle();
          // Ekranı sonuna dek kaydırarak bütün parçaların çizilmesini sağla
          for (var k = 0; k < 40; k++) {
            final s = find.byType(Scrollable);
            if (s.evaluate().isEmpty) break;
            final konum = tester.state<ScrollableState>(s.first).position;
            if (konum.pixels >= konum.maxScrollExtent) break;
            konum.jumpTo((konum.pixels + boyut.height * 0.6).clamp(0, konum.maxScrollExtent));
            await tester.pump();
          }
        }

        Future<void> sekme(String etiket) async {
          await tester.tap(find.text(etiket).last);
          await gez(etiket);
        }

        await gez('Ana Sayfa');
        await sekme('Değerle');
        await sekme('Bölgeler');
        await sekme('Portföy');
        await sekme('Profil');

        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        for (final (ekranAdi, sayfa) in [
          ('Sonuç', ResultScreen(result: ornek, onNew: (_) {})),
          ('Hakkında', const AboutScreen()),
          ('Profil (sayfa)', const AccountScreen()),
          ('Profili düzenle', ProfilDuzenleEkrani(profil: Hesap.testProfil!)),
          ('Giriş', const GirisEkrani()),
          ('Harita', HaritaEkrani(sinir: ornek.input.sinir)),
          ('Premium', const PremiumScreen(neden: 'Bu ayki 3 ücretsiz analiz hakkınızı kullandınız. Premium ile sınırsız analiz yapabilirsiniz.')),
          ('Satış bildir', const EmsalScreen(il: 'İstanbul', ilce: 'Çekmeköy', tip: 'arsa')),
        ]) {
          nav.push(MaterialPageRoute<void>(builder: (_) => sayfa));
          await gez(ekranAdi);
          if (ekranAdi == 'Giriş') {
            // Kayıt formu ve şifre sıfırlama da çizilir
            await tester.ensureVisible(find.text('Kayıt ol').first);
            await tester.pumpAndSettle();
            await tester.tap(find.text('Kayıt ol').first);
            await gez('Kayıt');
            await tester.ensureVisible(find.text('Giriş yap').first);
            await tester.pumpAndSettle();
            await tester.tap(find.text('Giriş yap').first);
            await tester.pumpAndSettle();
            await tester.ensureVisible(find.text('Şifremi unuttum'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Şifremi unuttum'));
            await gez('Şifre sıfırlama');
          }
          nav.pop();
          await tester.pumpAndSettle();
        }
      } catch (e) {
        hatalar.add('[$ekran] ${e.toString().split('\n').first}');
      } finally {
        FlutterError.onError = eski;
      }

      if (hatalar.isNotEmpty && Platform.environment['GITHUB_ACTIONS'] == 'true') {
        // GitHub'da hata özeti herkese açık not olarak görünür
        // ignore: avoid_print
        print('::error title=ekran-uyum $ad x$olcek::${hatalar.toSet().join(' | ')}');
      }
      expect(hatalar, isEmpty, reason: hatalar.toSet().join('\n'));
    });
  }
}
