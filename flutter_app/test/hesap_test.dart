import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:degerim/app_state.dart';
import 'package:degerim/data/market.dart';
import 'package:degerim/main.dart';
import 'package:degerim/screens/account_screen.dart';
import 'package:degerim/screens/giris_screen.dart';
import 'package:degerim/services/bulut.dart';

void main() {
  late MarketData market;

  setUpAll(() {
    market = MarketData.fromJson(jsonDecode(File('assets/market.json').readAsStringSync()) as Map<String, dynamic>);
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  tearDown(() {
    Hesap.testGiris = null;
    Hesap.testProfil = null;
  });

  group('Profil', () {
    test('baş harfler Türkçe büyük harfle', () {
      expect(const Profil(adSoyad: 'ayşe yılmaz', eposta: 'a@b.co').basHarfler, 'AY');
      expect(const Profil(adSoyad: 'ismail', eposta: 'a@b.co').basHarfler, 'İ');
      expect(const Profil(adSoyad: 'Ali Rıza ışık', eposta: 'a@b.co').basHarfler, 'AI');
      expect(const Profil(adSoyad: '  ', eposta: 'mehmet@b.co').basHarfler, 'M');
    });

    test('ad yoksa e-postanın baş kısmı görünür', () {
      const p = Profil(adSoyad: '', eposta: 'mehmet.k@b.co');
      expect(p.gorunenAd, 'mehmet.k');
      expect(const Profil(adSoyad: 'Zeynep Kaya', eposta: 'z@b.co').ilkAd, 'Zeynep');
    });

    test('hesap bilgisine yazılıp aynen okunur', () {
      const p = Profil(adSoyad: 'Zeynep Kaya', eposta: 'z@b.co', telefon: '05321234567', tur: 'emlak', il: 'İzmir');
      final q = Profil.oku(p.toMetadata(), eposta: 'z@b.co', olusturma: '2026-03-05T10:00:00Z');
      expect((q.adSoyad, q.telefon, q.tur, q.il, q.turAdi), ('Zeynep Kaya', '05321234567', 'emlak', 'İzmir', 'Emlak danışmanı'));
      expect(q.uyelik!.year, 2026);
      // eski hesaplarda bilgi yoksa varsayılanlar
      final bos = Profil.oku(null, eposta: 'x@y.co');
      expect((bos.adSoyad, bos.tur, bos.uyelik), ('', 'bireysel', null));
    });

    test('form denetimi', () {
      expect(Profil.denetle(adSoyad: 'Al', telefon: ''), isNotNull);
      expect(Profil.denetle(adSoyad: '12345', telefon: ''), isNotNull);
      expect(Profil.denetle(adSoyad: 'Ali Veli', telefon: ''), isNull);
      expect(Profil.denetle(adSoyad: 'Ali Veli', telefon: '0 532 123 45 67'), isNull);
      expect(Profil.denetle(adSoyad: 'Ali Veli', telefon: '532 12'), isNotNull);
    });
  });

  group('İsteğe bağlı giriş', () {
    testWidgets('giriş yapılmadan uygulama açılır; Profil sekmesi giriş ekranını gösterir', (tester) async {
      Hesap.testGiris = false;
      await tester.pumpWidget(DegerimApp(state: AppState(MarketStore(market))));
      await tester.pumpAndSettle();
      // Değer hesaplama ve diğer sekmeler girişsiz kullanılabilir (App Store 5.1.1).
      expect(find.byType(GirisEkrani), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.tap(find.text('Değerle'));
      await tester.pumpAndSettle();
      expect(find.byType(GirisEkrani), findsNothing);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.byType(GirisEkrani), findsOneWidget);
      expect(find.text('Hoş geldiniz'), findsOneWidget);
      expect(find.textContaining('Değer hesaplamak için hesap gerekmez'), findsOneWidget);
    });

    testWidgets('kayıt formu eksik bilgiyi Türkçe uyarır', (tester) async {
      Hesap.testGiris = false;
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(DegerimApp(state: AppState(MarketStore(market))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kayıt ol'));
      await tester.pumpAndSettle();
      expect(find.text('Hesap oluşturun'), findsOneWidget);
      expect(find.text('Ad soyad'), findsOneWidget);

      Future<void> gonder() async {
        await tester.ensureVisible(find.text('Hesap oluştur'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hesap oluştur'));
        await tester.pumpAndSettle();
      }

      await gonder();
      expect(find.text('Adınızı ve soyadınızı yazın.'), findsOneWidget);

      final alanlar = find.byType(TextField);
      await tester.enterText(alanlar.at(0), 'Ayşe Yılmaz');
      await tester.enterText(alanlar.at(1), 'ayse@ornek.com');
      await tester.enterText(alanlar.at(3), 'gizli123');
      await tester.enterText(alanlar.at(4), 'gizli124');
      await gonder();
      expect(find.text('Şifreler birbirini tutmuyor.'), findsOneWidget);

      await tester.enterText(alanlar.at(4), 'gizli123');
      await gonder();
      expect(find.text('Devam etmek için kullanım koşullarını kabul edin.'), findsOneWidget);

      // Kullanım koşulları ve aydınlatma metni ayrı ayrı onaylanır.
      expect(find.byType(Checkbox), findsNWidgets(2));
      await tester.ensureVisible(find.byType(Checkbox).first);
      await tester.tap(find.byType(Checkbox).first);
      await gonder();
      expect(find.textContaining('aydınlatma metni) okuduğunuzu onaylayın'), findsOneWidget);
    });

    testWidgets('giriş yapılmışsa uygulama, Profil sekmesi ve selamlama görünür', (tester) async {
      Hesap.testGiris = true;
      Hesap.testProfil = const Profil(adSoyad: 'Ayşe Yılmaz', eposta: 'ayse@ornek.com', tur: 'yatirimci');
      await tester.pumpWidget(DegerimApp(state: AppState(MarketStore(market))));
      await tester.pumpAndSettle();
      expect(find.byType(GirisEkrani), findsNothing);
      expect(find.text('Merhaba, Ayşe'), findsOneWidget);
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(find.text('Ayşe Yılmaz'), findsOneWidget);
      expect(find.text('AY'), findsOneWidget);
      expect(find.textContaining('Yatırımcı'), findsOneWidget);
    });

    testWidgets('hesap sistemi kapalıysa giriş istenmez, Profil sekmesi olmaz', (tester) async {
      await tester.pumpWidget(DegerimApp(state: AppState(MarketStore(market))));
      await tester.pumpAndSettle();
      expect(find.byType(GirisEkrani), findsNothing);
      expect(find.text('Profil'), findsNothing);
      expect(find.text('DEĞERİM'), findsOneWidget);
    });
  });
}
