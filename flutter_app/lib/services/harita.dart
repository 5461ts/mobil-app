import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

/// Harita karolarını isteyen uygulamayı tanıtır (OpenStreetMap kullanım politikası gereği).
const haritaUygulamaKimligi = 'com.degerim.degerim';

/// TKGM'nin kendi parsel sorgu sayfası. Uygulama TKGM'ye bağlanmaz; yalnızca kullanıcı için tarayıcıda açar.
final tkgmParselSorguAdresi = Uri.parse('https://parselsorgu.tkgm.gov.tr/');

enum HaritaKatmani { harita, uydu }

/// Karo adresleri ve zorunlu kaynak gösterimleri.
/// Uydu: Esri World Imagery. Uygulama ücretli/reklamlı yayımlanırsa Esri koşulları için bkz. yayin/YAYIN-REHBERI.md.
extension HaritaKatmaniBilgisi on HaritaKatmani {
  String get adres => switch (this) {
    HaritaKatmani.harita => 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    HaritaKatmani.uydu =>
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
  };

  String get kaynak => switch (this) {
    HaritaKatmani.harita => '© OpenStreetMap katkıcıları',
    HaritaKatmani.uydu => 'Uydu: Esri, Maxar, Earthstar Geographics',
  };

  Uri get kaynakAdresi => switch (this) {
    HaritaKatmani.harita => Uri.parse('https://www.openstreetmap.org/copyright'),
    HaritaKatmani.uydu => Uri.parse('https://www.esri.com/en-us/legal/terms/full-master-agreement'),
  };

  int get enYakinlik => switch (this) {
    HaritaKatmani.harita => 19,
    HaritaKatmani.uydu => 18,
  };
}

/// Testlerde ağ yerine kullanılacak karo sağlayıcı (null → internetten indir).
TileProvider? haritaKaroSaglayiciTest;

TileLayer haritaKarolari(HaritaKatmani k) => TileLayer(
  urlTemplate: k.adres,
  userAgentPackageName: haritaUygulamaKimligi,
  maxNativeZoom: k.enYakinlik,
  tileProvider: haritaKaroSaglayiciTest,
);

class YerSonucu {
  final String ad;
  final double enlem;
  final double boylam;

  /// Bulunan yerin kapsadığı alan [güney, kuzey, batı, doğu]; haritayı ona göre yakınlaştırmak için
  final List<double>? kutu;
  const YerSonucu(this.ad, this.enlem, this.boylam, [this.kutu]);
}

class HaritaHatasi implements Exception {
  final String mesaj;
  const HaritaHatasi(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Nominatim kullanım politikası uygulamayı tanıtan bir User-Agent ister. HTTP başlığı yalnızca ASCII olabilir.
const yerAramaBasliklari = {'User-Agent': '$haritaUygulamaKimligi (Degerim mobil uygulamasi)'};

/// Mahalle, köy, ilçe vb. adla yer arar (OpenStreetMap Nominatim). Yalnızca kullanıcı "Ara" dediğinde
/// çağrılır (yazarken otomatik arama yapılmaz; Nominatim kullanım politikası). Aranan metin dışında bilgi gönderilmez.
Future<List<YerSonucu>> yerAra(String metin, {http.Client? istemci}) async {
  final q = metin.trim();
  if (q.isEmpty) return const [];
  final c = istemci ?? http.Client();
  try {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': q,
      'format': 'jsonv2',
      'countrycodes': 'tr',
      'limit': '6',
      'accept-language': 'tr',
    });
    final r = await c
        .get(uri, headers: yerAramaBasliklari)
        .timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw const HaritaHatasi('Arama şu an yapılamıyor, biraz sonra tekrar deneyin.');
    return yerSonuclariniOku(utf8.decode(r.bodyBytes));
  } on HaritaHatasi {
    rethrow;
  } catch (_) {
    throw const HaritaHatasi('Arama yapılamadı. İnternet bağlantınızı kontrol edin.');
  } finally {
    if (istemci == null) c.close();
  }
}

/// Nominatim yanıtını okur (ayrı fonksiyon: test edilebilsin diye).
List<YerSonucu> yerSonuclariniOku(String govde) {
  final l = jsonDecode(govde);
  if (l is! List) return const [];
  return [
    for (final x in l.whereType<Map<String, dynamic>>())
      if (double.tryParse('${x['lat']}') case final e?)
        if (double.tryParse('${x['lon']}') case final b?)
          YerSonucu((x['display_name'] as String? ?? '').replaceAll(', Türkiye', ''), e, b, switch (x['boundingbox']) {
            final List<dynamic> k when k.length == 4 => [for (final v in k) double.tryParse('$v') ?? 0],
            _ => null,
          }),
  ];
}

/// Telefonun konumu (enlem, boylam). İzin yoksa ister; konum hiçbir yere gönderilmez.
Future<(double, double)> konumAl() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const HaritaHatasi('Telefonunuzun konum servisi kapalı. Ayarlardan açıp tekrar deneyin.');
  }
  var izin = await Geolocator.checkPermission();
  if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
  if (izin == LocationPermission.denied) {
    throw const HaritaHatasi('Konum izni verilmedi. Yeri haritada arayarak da bulabilirsiniz.');
  }
  if (izin == LocationPermission.deniedForever) {
    throw const HaritaHatasi('Konum izni kapalı. Telefon Ayarları → Değerim → Konum bölümünden açabilirsiniz.');
  }
  try {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
    );
    return (p.latitude, p.longitude);
  } catch (_) {
    throw const HaritaHatasi('Konum alınamadı. Açık bir alanda tekrar deneyin.');
  }
}
