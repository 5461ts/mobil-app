import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:degerim/config.dart';
import 'package:degerim/data/market.dart';
import 'package:degerim/engine/valuation.dart';
import 'package:degerim/screens/premium_screen.dart';
import 'package:degerim/services/abonelik.dart';
import 'package:degerim/services/rapor_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MarketData market;

  setUpAll(() {
    market = MarketData.fromJson(jsonDecode(File('assets/market.json').readAsStringSync()) as Map<String, dynamic>);
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  tearDown(() {
    Abonelik.testAcik = null;
    Abonelik.bilgi.value = null;
  });

  group('Aylık analiz hakkı', () {
    test('abonelik kapalıyken (RevenueCat anahtarı yok) sınır yok', () async {
      Abonelik.testAcik = false;
      expect(await AnalizHakki.kalan(), isNull);
      for (var k = 0; k < ucretsizAylikAnaliz + 3; k++) {
        expect(await AnalizHakki.kullan(), isTrue);
      }
    });

    test('ücretsiz üye ayda $ucretsizAylikAnaliz analiz yapar, sonra durur', () async {
      Abonelik.testAcik = true;
      expect(await AnalizHakki.kalan(), ucretsizAylikAnaliz);
      for (var k = 0; k < ucretsizAylikAnaliz; k++) {
        expect(await AnalizHakki.kullan(), isTrue);
      }
      expect(await AnalizHakki.kalan(), 0);
      expect(await AnalizHakki.kullan(), isFalse);
      expect(await AnalizHakki.kalan(), 0);
    });

    test('Premium üye sınırsız', () async {
      Abonelik.testAcik = true;
      for (var k = 0; k < ucretsizAylikAnaliz; k++) {
        await AnalizHakki.kullan();
      }
      Abonelik.bilgi.value = (urun: 'degerim_premium_yillik', bitis: DateTime(2027, 12, 11), yenilenecek: true);
      expect(await AnalizHakki.kalan(), isNull);
      expect(await AnalizHakki.kullan(), isTrue);
      expect(Abonelik.yararlanir, isTrue);
    });
  });

  test('Premium durum metni', () {
    expect(premiumDurumMetni((urun: 'degerim_premium_yillik', bitis: DateTime(2027, 12, 11), yenilenecek: true)),
        startsWith('Yıllık plan · '));
    expect(premiumDurumMetni((urun: 'degerim_premium_aylik', bitis: DateTime(2027, 1, 11), yenilenecek: false)),
        allOf(startsWith('Aylık plan'), endsWith('(yenilenmeyecek)')));
  });

  group('PDF rapor', () {
    late ValuationResult r;
    setUp(() => r = valuate(ValuationInput.defaults(PropertyType.arsa, il: 'İstanbul', ilce: 'Çekmeköy'), market)!);

    test('geçerli bir PDF üretir', () async {
      final veri = await raporPdf(r);
      expect(ascii.decode(veri.sublist(0, 5)), '%PDF-');
      expect(veri.length, greaterThan(5000));
    });

    test('dosya adı Türkçe harfsiz ve .pdf ile biter', () {
      final ad = raporDosyaAdi(r);
      expect(ad, matches(RegExp(r'^degerim-cekmekoy-istanbul-\d{4}-\d{2}-\d{2}\.pdf$')));
    });
  });
}
