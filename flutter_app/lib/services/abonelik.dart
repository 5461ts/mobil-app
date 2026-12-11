import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import 'bulut.dart';

/// Mağazada satılan bir abonelik seçeneği (fiyatlar mağazadan, kullanıcının para biriminde gelir).
class AbonelikPaketi {
  final bool yillik;
  final String fiyat;
  final double tutar;

  /// Yıllık paketin aylığa düşen tutarı, ör. "₺124,92".
  final String? aylikKarsilik;

  /// Ücretsiz deneme süresi (gün). Kullanıcı denemeyi daha önce kullandıysa null.
  final int? denemeGun;
  final Package? paket;

  const AbonelikPaketi({
    required this.yillik,
    required this.fiyat,
    required this.tutar,
    this.aylikKarsilik,
    this.denemeGun,
    this.paket,
  });

  String get ad => yillik ? 'Yıllık' : 'Aylık';
  String get donem => yillik ? 'yıl' : 'ay';
}

/// Etkin Premium aboneliğin bilgisi.
typedef PremiumBilgi = ({String urun, DateTime? bitis, bool yenilenecek});

enum SatinAlma { basarili, iptal, hata }

/// Premium üyelik. Ödemeyi App Store / Google Play alır, RevenueCat aboneliği hesaba bağlar.
/// RevenueCat anahtarı verilmemiş derlemelerde ([acik] false) bütün özellikler ücretsiz açıktır.
class Abonelik {
  Abonelik._();

  /// Premium değilse null. Ekranlar bunu dinler.
  static final bilgi = ValueNotifier<PremiumBilgi?>(null);
  static bool get premium => bilgi.value != null;

  /// Testlerde mağaza olmadan abonelik açık/kapalı ve paket listesi vermek için.
  static bool? testAcik;
  static List<AbonelikPaketi>? testPaketler;

  static String get _anahtar => switch (defaultTargetPlatform) {
        TargetPlatform.iOS => revenueCatIos,
        TargetPlatform.android => revenueCatAndroid,
        _ => '',
      };

  static bool get acik => testAcik ?? (!kIsWeb && _anahtar.isNotEmpty);

  /// Premium özellikler kullanılabilir mi? Abonelik kapalıysa her şey açıktır.
  static bool get yararlanir => !acik || premium;

  static bool _hazir = false;
  static String? _kullanici;
  static PremiumBilgi? _bildirilen;
  static bool _ilkBildirim = true;

  /// Giriş yapan hesap değişince çağrılır (çıkışta null). İlk çağrı RevenueCat'i başlatır.
  static Future<void> kullaniciDegisti(String? id) async {
    if (!acik || testAcik != null) return;
    try {
      if (!_hazir) {
        await Purchases.configure(PurchasesConfiguration(_anahtar)..appUserID = id);
        _hazir = true;
        _kullanici = id;
        Purchases.addCustomerInfoUpdateListener(_guncelle);
        _guncelle(await Purchases.getCustomerInfo());
        return;
      }
      if (id == _kullanici) return;
      _kullanici = id;
      _ilkBildirim = true;
      if (id == null) {
        bilgi.value = null;
        _guncelle(await Purchases.logOut());
      } else {
        _guncelle((await Purchases.logIn(id)).customerInfo);
      }
    } catch (_) {
      // mağazaya ulaşılamazsa bir sonraki açılışta yeniden denenir
    }
  }

  static void _guncelle(CustomerInfo info) {
    final e = info.entitlements.active[premiumYetki];
    final yeni = e == null
        ? null
        : (
            urun: e.productIdentifier,
            bitis: e.expirationDate == null ? null : DateTime.tryParse(e.expirationDate!)?.toLocal(),
            yenilenecek: e.willRenew,
          );
    bilgi.value = yeni;
    // Yönetici panelinde görünsün diye hesaba yazılır (yalnızca değişince)
    if (_kullanici != null && (_ilkBildirim || yeni != _bildirilen)) {
      _ilkBildirim = false;
      _bildirilen = yeni;
      Hesap.abonelikBildir(aktif: yeni != null, urun: yeni?.urun, bitis: yeni?.bitis);
    }
  }

  /// Satıştaki paketler (önce yıllık). Mağazaya ulaşılamazsa hata fırlatır.
  static Future<List<AbonelikPaketi>> paketler() async {
    if (testPaketler != null) return testPaketler!;
    if (!_hazir) await kullaniciDegisti(Hesap.kullaniciId);
    final o = (await Purchases.getOfferings()).current;
    if (o == null) return const [];
    final secenek = [if (o.annual != null) (o.annual!, true), if (o.monthly != null) (o.monthly!, false)];
    Map<String, IntroEligibility> uygun = const {};
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        uygun = await Purchases.checkTrialOrIntroductoryPriceEligibility(
            [for (final s in secenek) s.$1.storeProduct.identifier]);
      } catch (_) {}
    }
    return [
      for (final (p, yillik) in secenek)
        AbonelikPaketi(
          yillik: yillik,
          fiyat: p.storeProduct.priceString,
          tutar: p.storeProduct.price,
          aylikKarsilik: yillik ? p.storeProduct.pricePerMonthString : null,
          denemeGun: uygun[p.storeProduct.identifier]?.status == IntroEligibilityStatus.introEligibilityStatusIneligible
              ? null
              : _denemeGun(p.storeProduct),
          paket: p,
        ),
    ];
  }

  static int? _denemeGun(StoreProduct sp) {
    // Google Play: denemeye uygun değilse varsayılan seçenekte ücretsiz evre olmaz
    final per = sp.defaultOption?.freePhase?.billingPeriod;
    if (per != null) return _gun(per.unit, per.value);
    final ip = sp.introductoryPrice; // App Store
    if (ip != null && ip.price == 0) return _gun(ip.periodUnit, ip.periodNumberOfUnits);
    return null;
  }

  static int? _gun(PeriodUnit u, int n) => switch (u) {
        PeriodUnit.day => n,
        PeriodUnit.week => n * 7,
        PeriodUnit.month => n * 30,
        PeriodUnit.year => n * 365,
        PeriodUnit.unknown => null,
      };

  /// Mağazanın ödeme penceresini açar. Hata olursa Türkçe mesaj döner.
  static Future<(SatinAlma, String?)> satinAl(AbonelikPaketi p) async {
    try {
      _guncelle((await Purchases.purchase(PurchaseParams.package(p.paket!))).customerInfo);
      return premium
          ? (SatinAlma.basarili, null)
          : (SatinAlma.hata, 'Ödeme alındı ancak Premium henüz açılmadı. "Satın alımları geri yükle"ye dokunun.');
    } on PlatformException catch (e) {
      final k = PurchasesErrorHelper.getErrorCode(e);
      if (k == PurchasesErrorCode.purchaseCancelledError) return (SatinAlma.iptal, null);
      return (SatinAlma.hata, _hata(k));
    } catch (_) {
      return (SatinAlma.hata, _hata(PurchasesErrorCode.unknownError));
    }
  }

  /// Daha önce bu mağaza hesabıyla alınmış aboneliği geri getirir.
  static Future<String> geriYukle() async {
    try {
      if (!_hazir) await kullaniciDegisti(Hesap.kullaniciId);
      _guncelle(await Purchases.restorePurchases());
      return premium ? 'Premium üyeliğiniz geri yüklendi.' : 'Bu mağaza hesabında etkin bir Premium abonelik bulunamadı.';
    } on PlatformException catch (e) {
      return _hata(PurchasesErrorHelper.getErrorCode(e));
    } catch (_) {
      return _hata(PurchasesErrorCode.unknownError);
    }
  }

  static String _hata(PurchasesErrorCode k) => switch (k) {
        PurchasesErrorCode.networkError ||
        PurchasesErrorCode.offlineConnectionError =>
          'Mağazaya bağlanılamadı. İnternetinizi kontrol edip tekrar deneyin.',
        PurchasesErrorCode.purchaseNotAllowedError =>
          'Bu cihazda satın alma kapalı (ör. ebeveyn denetimi). Ayarlardan izin verip tekrar deneyin.',
        PurchasesErrorCode.paymentPendingError =>
          'Ödemeniz onay bekliyor. Onaylanınca Premium kendiliğinden açılır.',
        PurchasesErrorCode.productAlreadyPurchasedError =>
          'Bu abonelik zaten alınmış. "Satın alımları geri yükle"ye dokunun.',
        PurchasesErrorCode.storeProblemError => 'Mağazada geçici bir sorun var. Biraz sonra tekrar deneyin.',
        _ => 'Satın alma tamamlanamadı. Biraz sonra tekrar deneyin.',
      };
}

/// Ücretsiz üyenin aylık analiz hakkı. Sayaç sunucuda tutulur (uygulamayı silip kurmak
/// hakkı sıfırlamaz); sunucuya ulaşılamazsa cihazdaki sayaç kullanılır.
class AnalizHakki {
  AnalizHakki._();

  static String _anahtar(DateTime t) =>
      'degerim:analiz:${Hesap.kullaniciId ?? 'cihaz'}:${t.year}-${t.month.toString().padLeft(2, '0')}';

  /// Bu ay kullanılan analiz sayısı.
  static Future<int> kullanilan() async {
    final p = await SharedPreferences.getInstance();
    final yerel = p.getInt(_anahtar(DateTime.now())) ?? 0;
    final sunucu = await Hesap.analizSayisi();
    return max(yerel, sunucu ?? 0);
  }

  /// Bu ay kalan ücretsiz analiz sayısı. Premium ya da abonelik kapalıysa null (sınırsız).
  static Future<int?> kalan() async =>
      Abonelik.yararlanir ? null : max(0, ucretsizAylikAnaliz - await kullanilan());

  /// Yeni bir analiz için hak düşer. Ücretsiz hak bittiyse false döner ve sayaç artmaz.
  static Future<bool> kullan() async {
    final p = await SharedPreferences.getInstance();
    final k = _anahtar(DateTime.now());
    final yerel = p.getInt(k) ?? 0;
    final sinirsiz = Abonelik.yararlanir;
    if (!sinirsiz && yerel >= ucretsizAylikAnaliz) return false;
    final sunucu = await Hesap.analizHakkiKullan(premium: sinirsiz);
    if (sunucu == -1) {
      await p.setInt(k, max(yerel, ucretsizAylikAnaliz));
      return false;
    }
    await p.setInt(k, max(sunucu ?? 0, yerel + 1));
    return true;
  }
}
