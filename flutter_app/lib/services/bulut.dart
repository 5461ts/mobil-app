import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../engine/valuation.dart';

/// Raporların bulutta saklandığı yer. Supabase dışında bir sağlayıcıya geçmek için
/// yalnızca bu arayüzün yeni bir uygulaması yazılır.
abstract class BulutDepo {
  Future<List<ValuationResult>> hepsi();
  Future<void> kaydet(ValuationResult r);
  Future<void> sil(String id);
}

class SupabaseDepo implements BulutDepo {
  final SupabaseClient _c;
  SupabaseDepo(this._c);

  @override
  Future<List<ValuationResult>> hepsi() async {
    final rows = await _c.from('raporlar').select('veri').order('olusturma', ascending: false);
    final out = <ValuationResult>[];
    for (final row in rows) {
      try {
        out.add(ValuationResult.fromJson(Map<String, dynamic>.from(row['veri'] as Map)));
      } catch (_) {
        // eski/bozuk kayıt atlanır
      }
    }
    return out;
  }

  @override
  Future<void> kaydet(ValuationResult r) => _c.from('raporlar').upsert({
        'id': r.id,
        'veri': r.toJson(),
        'olusturma': r.createdAt.toUtc().toIso8601String(),
      }, onConflict: 'user_id,id');

  @override
  Future<void> sil(String id) => _c.from('raporlar').delete().eq('id', id);
}

/// Yerel liste ile buluttakini birleştirir.
///  - Yerelde olup bulutta olmayanlar buluta yüklenir.
///  - Bulutta olup yerelde olmayanlar indirilir.
///  - Çevrimdışıyken silinenler ([silinenler]) buluttan da silinir, geri gelmez.
/// Dönen liste en yeni rapor başta olacak şekilde sıralıdır.
Future<List<ValuationResult>> senkronize({
  required List<ValuationResult> yerel,
  required Set<String> silinenler,
  required BulutDepo depo,
}) async {
  for (final id in silinenler) {
    await depo.sil(id);
  }
  final bulut = await depo.hepsi();
  final bulutIds = {for (final r in bulut) r.id};
  for (final r in yerel) {
    if (!bulutIds.contains(r.id) && !silinenler.contains(r.id)) await depo.kaydet(r);
  }
  final hepsi = <String, ValuationResult>{
    for (final r in bulut)
      if (!silinenler.contains(r.id)) r.id: r,
    for (final r in yerel)
      if (!silinenler.contains(r.id)) r.id: r,
  };
  return hepsi.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

/// Kullanıcının profili. Supabase'de hesabın "user_metadata" alanında saklanır;
/// ayrı tablo gerekmez, yalnızca kullanıcının kendisi okuyup değiştirebilir.
class Profil {
  final String adSoyad;
  final String eposta;
  final String telefon; // boş olabilir
  final String tur; // [turler] anahtarlarından biri
  final String il; // boş olabilir
  final DateTime? uyelik;

  const Profil({
    required this.adSoyad,
    required this.eposta,
    this.telefon = '',
    this.tur = 'bireysel',
    this.il = '',
    this.uyelik,
  });

  static const turler = [
    ('bireysel', 'Bireysel'),
    ('emlak', 'Emlak danışmanı'),
    ('yatirimci', 'Yatırımcı'),
    ('ciftci', 'Çiftçi / üretici'),
    ('diger', 'Diğer'),
  ];

  String get turAdi => turler.firstWhere((t) => t.$1 == tur, orElse: () => turler.first).$2;

  /// Ad yoksa e-postanın @ öncesi kullanılır.
  String get gorunenAd => adSoyad.trim().isNotEmpty ? adSoyad.trim() : eposta.split('@').first;

  String get ilkAd => gorunenAd.split(RegExp(r'\s+')).first;

  /// Profil resmi yerine gösterilen baş harfler (en fazla 2).
  String get basHarfler {
    final p = gorunenAd.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (p.isEmpty) return '?';
    final h = p.length == 1 ? p.first.substring(0, 1) : p.first.substring(0, 1) + p.last.substring(0, 1);
    return h.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
  }

  Profil kopya({String? adSoyad, String? telefon, String? tur, String? il}) => Profil(
        adSoyad: adSoyad ?? this.adSoyad,
        eposta: eposta,
        telefon: telefon ?? this.telefon,
        tur: tur ?? this.tur,
        il: il ?? this.il,
        uyelik: uyelik,
      );

  Map<String, dynamic> toMetadata() => {'ad_soyad': adSoyad.trim(), 'telefon': telefon.trim(), 'tur': tur, 'il': il};

  factory Profil.oku(Map<String, dynamic>? m, {required String eposta, String? olusturma}) => Profil(
        adSoyad: (m?['ad_soyad'] as String?) ?? '',
        eposta: eposta,
        telefon: (m?['telefon'] as String?) ?? '',
        tur: (m?['tur'] as String?) ?? 'bireysel',
        il: (m?['il'] as String?) ?? '',
        uyelik: olusturma == null ? null : DateTime.tryParse(olusturma)?.toLocal(),
      );

  /// Form denetimi: sorun varsa Türkçe mesaj, yoksa null.
  static String? denetle({required String adSoyad, required String telefon}) {
    if (adSoyad.trim().length < 3 || !adSoyad.trim().contains(RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]'))) {
      return 'Adınızı ve soyadınızı yazın.';
    }
    final rakam = telefon.replaceAll(RegExp(r'\D'), '');
    if (rakam.isNotEmpty && (rakam.length < 10 || rakam.length > 12)) {
      return 'Telefon numarası 0 5xx xxx xx xx biçiminde olmalı (isterseniz boş bırakın).';
    }
    return null;
  }
}

/// Hesap işlemleri. Supabase adresi tanımlı değilse (config.dart) hesap özellikleri gizlenir
/// ve uygulama eskisi gibi yalnızca cihazda, girişsiz çalışır. Tanımlıysa giriş zorunludur.
class Hesap {
  static bool get acik => testGiris != null || (supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty);
  static bool _hazir = false;

  /// Testlerde sunucu olmadan giriş durumu ve profil vermek için.
  static bool? testGiris;
  static Profil? testProfil;

  static Future<void> baslat() async {
    if (!acik || _hazir || testGiris != null) return;
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
    _hazir = true;
  }

  static SupabaseClient? get _c => _hazir ? Supabase.instance.client : null;

  /// Supabase başlatıldıysa istemci (giriş gerekmeyen işler için, ör. hata kaydı), değilse null.
  static SupabaseClient? get istemci => _c;
  static String? get eposta => testProfil?.eposta ?? _c?.auth.currentUser?.email;
  static bool get girisYapildi => testGiris ?? _c?.auth.currentUser != null;

  static Profil? get profil {
    if (testGiris != null) return testGiris! ? testProfil : null;
    final u = _c?.auth.currentUser;
    if (u == null) return null;
    return Profil.oku(u.userMetadata, eposta: u.email ?? '', olusturma: u.createdAt);
  }
  static Stream<AuthState> get degisiklikler => _c?.auth.onAuthStateChange ?? const Stream.empty();
  static BulutDepo? get depo => girisYapildi ? SupabaseDepo(_c!) : null;

  /// Hata olursa kullanıcıya gösterilecek Türkçe mesajı döner, başarılıysa null.
  static Future<String?> girisYap(String eposta, String sifre) =>
      _dene(() => _c!.auth.signInWithPassword(email: eposta.trim(), password: sifre));

  /// Kayıt. E-posta doğrulaması açıksa kullanıcıya bağlantı gider; [dogrulamaGerekli] true döner.
  static Future<({String? hata, bool dogrulamaGerekli})> kayitOl(String eposta, String sifre, {Profil? profil}) async {
    AuthResponse? res;
    final hata = await _dene(
        () async => res = await _c!.auth.signUp(email: eposta.trim(), password: sifre, data: profil?.toMetadata()));
    // E-posta zaten kayıtlıysa Supabase hata vermez ve e-posta da göndermez;
    // bunu boş "identities" listesinden anlıyoruz.
    if (hata == null && res?.session == null && (res?.user?.identities?.isEmpty ?? false)) {
      return (
        hata: 'Bu e-posta adresiyle zaten bir hesap var. "Giriş yap" ile girin; '
            'şifrenizi hatırlamıyorsanız "Şifremi unuttum"u kullanın.',
        dogrulamaGerekli: false,
      );
    }
    return (hata: hata, dogrulamaGerekli: hata == null && res?.session == null);
  }

  /// Kayıttan sonra e-postaya gelen 6 haneli kodla hesabı doğrular ve giriş yapar
  /// (Supabase "Confirm signup" e-posta şablonunda {{ .Token }} olmalı).
  static Future<String?> kayitDogrula(String eposta, String kod) =>
      _dene(() => _c!.auth.verifyOTP(email: eposta.trim(), token: kod.trim(), type: OtpType.signup));

  /// Doğrulama kodunu yeniden gönderir.
  static Future<String?> koduYenidenGonder(String eposta) =>
      _dene(() => _c!.auth.resend(type: OtpType.signup, email: eposta.trim()));

  /// E-postaya 6 haneli sıfırlama kodu gönderir (Supabase "Reset Password" e-posta şablonunda {{ .Token }} olmalı).
  static Future<String?> sifreSifirla(String eposta) => _dene(() => _c!.auth.resetPasswordForEmail(eposta.trim()));

  /// E-postadaki kodla giriş yapar ve şifreyi değiştirir.
  static Future<String?> yeniSifre(String eposta, String kod, String sifre) => _dene(() async {
        await _c!.auth.verifyOTP(email: eposta.trim(), token: kod.trim(), type: OtpType.recovery);
        await _c!.auth.updateUser(UserAttributes(password: sifre));
        return null;
      });

  /// Ad, telefon, kullanıcı türü ve il bilgisini kaydeder.
  static Future<String?> profiliGuncelle(Profil p) =>
      _dene(() => _c!.auth.updateUser(UserAttributes(data: p.toMetadata())));

  /// Giriş yapmışken şifre değiştirme.
  static Future<String?> sifreDegistir(String yeni) => _dene(() => _c!.auth.updateUser(UserAttributes(password: yeni)));

  /// Hesabın kalıcı kimliği (abonelik bu kimliğe bağlanır).
  static String? get kullaniciId => testGiris == true ? 'test-kullanici' : _c?.auth.currentUser?.id;

  /// Bu ayın analiz sayacını bir artırır ve yeni sayıyı döner.
  /// Ücretsiz üyenin aylık hakkı dolmuşsa sayaç artmaz ve -1 döner.
  /// Sunucuya ulaşılamazsa null döner (uygulama cihazdaki sayaçla devam eder).
  static Future<int?> analizHakkiKullan({required bool premium}) async {
    final c = _c;
    if (c == null || c.auth.currentUser == null) return null;
    try {
      final v = await c.rpc('analiz_hakki_kullan', params: {'premium': premium});
      return (v as num).toInt();
    } catch (_) {
      return null;
    }
  }

  /// Bu ay kullanılan analiz sayısı; sunucuya ulaşılamazsa null.
  static Future<int?> analizSayisi() async {
    final c = _c;
    if (c == null || c.auth.currentUser == null) return null;
    try {
      return ((await c.rpc('analiz_sayisi')) as num).toInt();
    } catch (_) {
      return null;
    }
  }

  /// Yönetici panelinde görünmesi için abonelik durumunu hesaba yazar.
  /// Yalnızca bilgi amaçlıdır; özelliklerin açılıp açılmadığına mağaza/RevenueCat karar verir.
  static Future<void> abonelikBildir({required bool aktif, String? urun, DateTime? bitis}) async {
    final c = _c;
    if (c == null || c.auth.currentUser == null) return;
    try {
      await c.rpc('abonelik_bildir', params: {
        'p_aktif': aktif,
        'p_urun': urun,
        'p_bitis': bitis?.toUtc().toIso8601String(),
      });
    } catch (_) {
      // bir sonraki açılışta yeniden denenir
    }
  }

  /// Kullanıcının bildirdiği gerçek satış / ilan fiyatını gönderir (yönetici onayından sonra fiyatlara katılır).
  /// Başarılıysa null, değilse kullanıcıya gösterilecek hata mesajı döner.
  static Future<String?> emsalBildir(EmsalBildirimi e) async {
    final c = _c;
    if (c == null || c.auth.currentUser == null) return 'Bildirim göndermek için giriş yapın.';
    try {
      await c.rpc('emsal_bildir', params: {
        'p_il': e.il,
        'p_ilce': e.ilce,
        'p_mahalle': e.mahalle,
        'p_tip': e.tip,
        'p_tur': e.tur,
        'p_alan': e.alan,
        'p_fiyat': e.fiyat,
        'p_tarih': e.tarih,
        'p_aciklama': e.aciklama,
      });
      return null;
    } on PostgrestException catch (x) {
      return x.code == 'P0001' ? x.message : 'Sunucu hatası: ${x.message}';
    } catch (_) {
      return _baglantiYok;
    }
  }

  /// Kullanıcının kendi bildirimleri (en yeni önce); sunucuya ulaşılamazsa null.
  static Future<List<EmsalBildirimi>?> emsalBildirimlerim() async {
    final c = _c;
    if (c == null || c.auth.currentUser == null) return const [];
    try {
      final rows = await c.rpc('emsal_bildirimlerim') as List;
      return [for (final r in rows) EmsalBildirimi.fromJson(Map<String, dynamic>.from(r as Map))];
    } catch (_) {
      return null;
    }
  }

  static Future<void> cikisYap() async => _c?.auth.signOut();

  static Future<String?> hesabiSil() => _dene(() async {
        await _c!.rpc('hesabimi_sil');
        await _c!.auth.signOut();
        return null;
      });

  static Future<String?> _dene(Future<Object?> Function() f) async {
    try {
      await f();
      return null;
    } on AuthRetryableFetchException {
      return _baglantiYok;
    } on AuthException catch (e) {
      return _turkce(e.message);
    } on PostgrestException catch (e) {
      return 'Sunucu hatası: ${e.message}';
    } catch (_) {
      return _baglantiYok;
    }
  }

  static const _baglantiYok = 'Sunucuya bağlanılamadı. İnternetinizi kontrol edip tekrar deneyin.';

  static String _turkce(String m) {
    final k = m.toLowerCase();
    if (k.contains('failed to fetch') || k.contains('clientexception') || k.contains('socket')) return _baglantiYok;
    if (k.contains('invalid login')) return 'E-posta veya şifre hatalı.';
    if (k.contains('already registered') || k.contains('already been registered')) return 'Bu e-posta ile zaten bir hesap var. Giriş yapın.';
    if (k.contains('email not confirmed')) return 'E-postanız henüz doğrulanmadı. Kayıt ol sekmesinden kodu yeniden isteyebilirsiniz.';
    if (k.contains('password') && (k.contains('least') || k.contains('short'))) return 'Şifre en az 6 karakter olmalı.';
    if (k.contains('valid email') || k.contains('invalid email') || k.contains('email address')) return 'Geçerli bir e-posta adresi girin.';
    if (k.contains('token') && (k.contains('expired') || k.contains('invalid'))) return 'Kod hatalı veya süresi dolmuş. Yeni kod isteyin.';
    if (k.contains('rate limit') || k.contains('too many')) return 'Çok fazla deneme yapıldı. Birkaç dakika sonra tekrar deneyin.';
    if (k.contains('different from the old')) return 'Yeni şifre eskisiyle aynı olamaz.';
    if (k.contains('weak') || k.contains('pwned')) return 'Bu şifre çok kolay tahmin edilebilir. Daha güçlü bir şifre seçin.';
    return m;
  }
}

/// Çevrimdışıyken silinen raporların kimlikleri (senkronizasyonda buluttan da silinir).
class SilinenlerDeposu {
  static const _key = 'degerim:silinenler:v1';

  static Future<Set<String>> oku() async {
    final p = await SharedPreferences.getInstance();
    return (p.getStringList(_key) ?? const []).toSet();
  }

  static Future<void> yaz(Set<String> ids) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_key, ids.toList());
  }
}

/// Kullanıcının bildirdiği bir gerçek satış veya ilan fiyatı.
class EmsalBildirimi {
  final String il;
  final String ilce;
  final String? mahalle;
  final String tip; // arsa | tarla
  final String tur; // satis | ilan
  final double alan; // m²
  final double fiyat; // toplam TL
  final String tarih; // YYYY-AA
  final String? aciklama;
  final String durum; // beklemede | onaylandi | reddedildi
  const EmsalBildirimi({
    required this.il,
    required this.ilce,
    this.mahalle,
    required this.tip,
    required this.tur,
    required this.alan,
    required this.fiyat,
    required this.tarih,
    this.aciklama,
    this.durum = 'beklemede',
  });

  factory EmsalBildirimi.fromJson(Map<String, dynamic> j) => EmsalBildirimi(
        il: j['il'] as String? ?? '',
        ilce: j['ilce'] as String? ?? '',
        tip: j['tip'] as String? ?? 'arsa',
        tur: j['tur'] as String? ?? 'satis',
        alan: (j['alan_m2'] as num?)?.toDouble() ?? 0,
        fiyat: (j['fiyat_tl'] as num?)?.toDouble() ?? 0,
        tarih: j['tarih'] as String? ?? '',
        durum: j['durum'] as String? ?? 'beklemede',
      );

  double get m2Fiyat => alan > 0 ? fiyat / alan : 0;
}
