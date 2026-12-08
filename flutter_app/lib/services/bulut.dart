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

/// Hesap işlemleri. Supabase adresi tanımlı değilse (config.dart) hesap özellikleri gizlenir
/// ve uygulama eskisi gibi yalnızca cihazda çalışır.
class Hesap {
  static bool get acik => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
  static bool _hazir = false;

  static Future<void> baslat() async {
    if (!acik || _hazir) return;
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
    _hazir = true;
  }

  static SupabaseClient? get _c => _hazir ? Supabase.instance.client : null;
  static String? get eposta => _c?.auth.currentUser?.email;
  static bool get girisYapildi => _c?.auth.currentUser != null;
  static Stream<AuthState> get degisiklikler => _c?.auth.onAuthStateChange ?? const Stream.empty();
  static BulutDepo? get depo => girisYapildi ? SupabaseDepo(_c!) : null;

  /// Hata olursa kullanıcıya gösterilecek Türkçe mesajı döner, başarılıysa null.
  static Future<String?> girisYap(String eposta, String sifre) =>
      _dene(() => _c!.auth.signInWithPassword(email: eposta.trim(), password: sifre));

  /// Kayıt. E-posta doğrulaması açıksa kullanıcıya bağlantı gider; [dogrulamaGerekli] true döner.
  static Future<({String? hata, bool dogrulamaGerekli})> kayitOl(String eposta, String sifre) async {
    AuthResponse? res;
    final hata = await _dene(() async => res = await _c!.auth.signUp(email: eposta.trim(), password: sifre));
    return (hata: hata, dogrulamaGerekli: hata == null && res?.session == null);
  }

  /// E-postaya 6 haneli sıfırlama kodu gönderir (Supabase "Reset Password" e-posta şablonunda {{ .Token }} olmalı).
  static Future<String?> sifreSifirla(String eposta) => _dene(() => _c!.auth.resetPasswordForEmail(eposta.trim()));

  /// E-postadaki kodla giriş yapar ve şifreyi değiştirir.
  static Future<String?> yeniSifre(String eposta, String kod, String sifre) => _dene(() async {
        await _c!.auth.verifyOTP(email: eposta.trim(), token: kod.trim(), type: OtpType.recovery);
        await _c!.auth.updateUser(UserAttributes(password: sifre));
        return null;
      });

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
    if (k.contains('email not confirmed')) return 'E-postanız doğrulanmamış. Gelen kutunuzdaki bağlantıya tıklayın.';
    if (k.contains('password') && (k.contains('least') || k.contains('short'))) return 'Şifre en az 6 karakter olmalı.';
    if (k.contains('valid email') || k.contains('invalid email') || k.contains('email address')) return 'Geçerli bir e-posta adresi girin.';
    if (k.contains('token') && (k.contains('expired') || k.contains('invalid'))) return 'Kod hatalı veya süresi dolmuş. Yeni kod isteyin.';
    if (k.contains('rate limit') || k.contains('too many')) return 'Çok fazla deneme yapıldı. Birkaç dakika sonra tekrar deneyin.';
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
