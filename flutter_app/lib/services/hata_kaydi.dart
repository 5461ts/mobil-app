import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config.dart';
import 'bulut.dart';

/// Beklenmeyen uygulama hatalarını (çökme kayıtları) Supabase'deki `hata_kayitlari` tablosuna
/// ANONİM olarak yazar (supabase/hatalar.sql). Kullanıcı kimliği, e-posta veya rapor içeriği gönderilmez;
/// yalnızca hata mesajı, teknik iz, platform ve derleme numarası.
///
/// - Yalnızca yayın (release) derlemelerinde gönderir; geliştirirken konsola yazar.
/// - Aynı mesaj bir oturumda bir kez, bir oturumda en fazla [enFazla] kayıt gönderilir.
/// - Supabase tanımlı değilse (config.dart) ya da [hataKaydiAcik] false ise hiçbir şey gönderilmez.
/// - Gönderim başarısız olursa sessizce vazgeçilir; kayıt işlemi asla yeni bir hataya yol açmaz.
class HataKaydi {
  static const enFazla = 5;
  static const _mesajSiniri = 1000;
  static const _yiginSiniri = 8000;

  /// Derleme numarası (GitHub derlemeleri `--dart-define=SURUM=...` ile verir).
  static const surum = String.fromEnvironment('SURUM');

  static int _gonderilen = 0;
  static final _gorulen = <String>{};

  /// Testlerde gönderimi yakalamak için; verilirse sunucu yerine bu çağrılır (derleme türü fark etmez).
  @visibleForTesting
  static Future<void> Function(Map<String, Object?> kayit)? gonderici;

  @visibleForTesting
  static void sifirla() {
    _gonderilen = 0;
    _gorulen.clear();
  }

  /// Flutter çerçeve hatalarını ve yakalanmamış asenkron hataları dinlemeye başlar. main() içinde bir kez çağrılır.
  static void kur() {
    final onceki = FlutterError.onError;
    FlutterError.onError = (ayrinti) {
      onceki?.call(ayrinti);
      kaydet(ayrinti.exception, ayrinti.stack, kaynak: 'flutter');
    };
    PlatformDispatcher.instance.onError = (hata, yigin) {
      kaydet(hata, yigin, kaynak: 'platform');
      return true;
    };
  }

  /// Bir hatayı kaydeder. Elle yakalanan ama bilinmesi istenen hatalar için de çağrılabilir.
  static void kaydet(Object hata, StackTrace? yigin, {String kaynak = 'elle'}) {
    if (!kReleaseMode && gonderici == null) {
      debugPrint('HataKaydi ($kaynak): $hata');
      return;
    }
    if (!hataKaydiAcik) return;
    final mesaj = _kirp('$hata', _mesajSiniri);
    if (_gonderilen >= enFazla || !_gorulen.add(mesaj)) return;
    _gonderilen++;
    final kayit = <String, Object?>{
      'kaynak': kaynak,
      'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      'surum': surum.isEmpty ? null : _kirp(surum, 30),
      'mesaj': mesaj,
      'yigin': yigin == null ? null : _kirp('$yigin', _yiginSiniri),
    };
    unawaited(_gonder(kayit).catchError((Object _) {}));
  }

  static Future<void> _gonder(Map<String, Object?> kayit) async {
    final test = gonderici;
    if (test != null) return test(kayit);
    final istemci = Hesap.istemci;
    if (istemci == null) return;
    await istemci.from('hata_kayitlari').insert(kayit).timeout(const Duration(seconds: 10));
  }

  static String _kirp(String s, int sinir) => s.length <= sinir ? s : s.substring(0, sinir);
}
