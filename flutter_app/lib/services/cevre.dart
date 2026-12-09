import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/valuation.dart';
import 'harita.dart' show yerAramaBasliklari, HaritaHatasi;

/// Çevre analizinde bakılan yer türleri. Mesafeler parselin orta noktasından kuş uçuşudur.
enum CevreTuru {
  anaYol('Ana yol', 3000, 300, 1500),
  otoyol('Otoyol bağlantısı', 30000, 5000, 15000),
  sehir('İlçe / şehir merkezi', 60000, 5000, 20000),
  yerlesim('Köy / mahalle merkezi', 10000, 1000, 4000),
  okul('Okul', 5000, 1000, 3000),
  saglik('Hastane / sağlık', 15000, 2000, 7000),
  market('Market', 5000, 800, 2500),
  eczane('Eczane', 5000, 800, 2500),
  toplu('Toplu taşıma durağı', 1500, 400, 1000);

  final String ad;

  /// Arama yarıçapı, "çok yakın" ve "yakın" sınırları (metre)
  final double yaricap;
  final double cokYakin;
  final double yakin;
  const CevreTuru(this.ad, this.yaricap, this.cokYakin, this.yakin);

  /// 0–1 arası yakınlık puanı (bulunamadıysa 0)
  double puan(double? mesafe) {
    if (mesafe == null) return 0;
    if (mesafe <= cokYakin) return 1;
    if (mesafe <= yakin) return 1 - 0.4 * (mesafe - cokYakin) / (yakin - cokYakin);
    return math.max(0, 0.6 * (1 - (mesafe - yakin) / (yaricap - yakin)));
  }

  String derece(double? mesafe) {
    if (mesafe == null) return 'Yakında yok';
    if (mesafe <= cokYakin) return 'Çok yakın';
    if (mesafe <= yakin) return 'Yakın';
    return 'Uzak';
  }

  /// Konum puanındaki ağırlığı: arsa/konut için gündelik ihtiyaçlar, tarla için ulaşım ve yerleşim önemlidir.
  double agirlik(PropertyType t) => switch (t) {
    PropertyType.tarla => switch (this) {
      anaYol => 3,
      otoyol => 1.5,
      sehir => 2,
      yerlesim => 2,
      saglik => 0.4,
      market => 0.4,
      okul => 0.3,
      toplu => 0.3,
      eczane => 0.2,
    },
    _ => switch (this) {
      anaYol => 2,
      otoyol => 1,
      sehir => 1.5,
      yerlesim => 0.5,
      okul => 1.5,
      saglik => 1,
      market => 1.5,
      eczane => 0.5,
      toplu => 1.5,
    },
  };
}

class EnYakin {
  final String? ad;
  final double mesafe; // metre
  final double enlem;
  final double boylam;
  const EnYakin(this.ad, this.mesafe, this.enlem, this.boylam);

  List<Object?> toJson() => [ad, mesafe.round(), enlem, boylam];
  factory EnYakin.fromJson(List<dynamic> j) =>
      EnYakin(j[0] as String?, (j[1] as num).toDouble(), (j[2] as num).toDouble(), (j[3] as num).toDouble());
}

class CevreAnalizi {
  final Map<CevreTuru, EnYakin> enYakinlar;
  const CevreAnalizi(this.enYakinlar);

  Map<String, dynamic> toJson() => {for (final e in enYakinlar.entries) e.key.name: e.value.toJson()};
  factory CevreAnalizi.fromJson(Map<String, dynamic> j) => CevreAnalizi({
    for (final t in CevreTuru.values)
      if (j[t.name] case final List<dynamic> l) t: EnYakin.fromJson(l),
  });

  /// 0–100 konum puanı, gayrimenkul tipine göre ağırlıklı
  int puan(PropertyType t) {
    var toplam = 0.0, agirlik = 0.0;
    for (final c in CevreTuru.values) {
      toplam += c.agirlik(t) * c.puan(enYakinlar[c]?.mesafe);
      agirlik += c.agirlik(t);
    }
    return (100 * toplam / agirlik).round();
  }
}

/// Testlerde ağ yerine kullanılacak çevre analizi (null → OpenStreetMap'e sor).
Future<CevreAnalizi> Function(double enlem, double boylam)? cevreAnaliziTest;

final _onbellek = <String, CevreAnalizi>{};

/// Ücretsiz, herkese açık Overpass sunucuları; biri yoğunsa sıradakine geçilir.
/// Kullanıcı sayısı artınca ücretli/kendi sunucusuna geçilmelidir (README).
const overpassSunuculari = [
  'https://overpass-api.de/api/interpreter',
  'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
];

/// Parselin çevresini OpenStreetMap (Overpass API) verisinden çıkarır. Gönderilen tek bilgi noktanın koordinatıdır.
/// Sonuç telefonda saklanır; aynı parsel için tekrar sorulmaz.
Future<CevreAnalizi> cevreAnalizi(double enlem, double boylam, {http.Client? istemci}) async {
  if (cevreAnaliziTest case final t?) return t(enlem, boylam);
  final anahtar = '${enlem.toStringAsFixed(4)},${boylam.toStringAsFixed(4)}';
  if (_onbellek[anahtar] case final a?) return a;
  final kayitAnahtari = 'degerim:cevre:v1:$anahtar';
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
    if (prefs.getString(kayitAnahtari) case final kayit?) {
      return _onbellek[anahtar] = CevreAnalizi.fromJson(jsonDecode(kayit) as Map<String, dynamic>);
    }
  } catch (_) {
    // kayıt okunamazsa internetten alınır
  }

  final c = istemci ?? http.Client();
  try {
    final sorgu = overpassSorgusu(enlem, boylam);
    for (final sunucu in overpassSunuculari) {
      try {
        final r = await c
            .post(Uri.parse(sunucu), headers: yerAramaBasliklari, body: {'data': sorgu})
            .timeout(const Duration(seconds: 45));
        if (r.statusCode != 200) continue;
        final govde = utf8.decode(r.bodyBytes);
        if (!govde.trimLeft().startsWith('{')) continue; // sunucu hata sayfası döndürdü
        final a = cevreYanitiniOku(govde, enlem, boylam);
        _onbellek[anahtar] = a;
        await prefs?.setString(kayitAnahtari, jsonEncode(a.toJson()));
        return a;
      } catch (_) {
        continue;
      }
    }
    throw const HaritaHatasi('Harita verisi sunucuları şu an yoğun ya da internet yok. Biraz sonra tekrar deneyin.');
  } finally {
    if (istemci == null) c.close();
  }
}

String overpassSorgusu(double enlem, double boylam) {
  final p = '${enlem.toStringAsFixed(6)},${boylam.toStringAsFixed(6)}';
  String r(CevreTuru t) => t.yaricap.round().toString();
  return '[out:json][timeout:30];\n'
      '(\n'
      '  nwr["amenity"~"^(school|kindergarten)\$"](around:${r(CevreTuru.okul)},$p);\n'
      '  nwr["amenity"~"^(hospital|clinic)\$"](around:${r(CevreTuru.saglik)},$p);\n'
      '  nwr["shop"~"^(supermarket|convenience)\$"](around:${r(CevreTuru.market)},$p);\n'
      '  nwr["amenity"="pharmacy"](around:${r(CevreTuru.eczane)},$p);\n'
      '  node["highway"="motorway_junction"](around:${r(CevreTuru.otoyol)},$p);\n'
      '  node["highway"="bus_stop"](around:${r(CevreTuru.toplu)},$p);\n'
      '  nwr["railway"~"^(station|halt|tram_stop)\$"](around:${r(CevreTuru.toplu)},$p);\n'
      '  node["place"~"^(village|hamlet|neighbourhood|suburb|quarter)\$"](around:${r(CevreTuru.yerlesim)},$p);\n'
      '  node["place"~"^(city|town)\$"](around:${r(CevreTuru.sehir)},$p);\n'
      ');\n'
      'out center tags;\n'
      'way["highway"~"^(trunk|primary|secondary)\$"](around:${r(CevreTuru.anaYol)},$p);\n'
      'out geom tags;\n';
}

CevreTuru? _tur(Map<String, dynamic> t) {
  final amenity = t['amenity'], shop = t['shop'], highway = t['highway'], place = t['place'], railway = t['railway'];
  if (highway == 'trunk' || highway == 'primary' || highway == 'secondary') return CevreTuru.anaYol;
  if (highway == 'motorway_junction') return CevreTuru.otoyol;
  if (highway == 'bus_stop' || railway == 'station' || railway == 'halt' || railway == 'tram_stop') {
    return CevreTuru.toplu;
  }
  if (amenity == 'school' || amenity == 'kindergarten') return CevreTuru.okul;
  if (amenity == 'hospital' || amenity == 'clinic') return CevreTuru.saglik;
  if (amenity == 'pharmacy') return CevreTuru.eczane;
  if (shop == 'supermarket' || shop == 'convenience') return CevreTuru.market;
  if (place == 'city' || place == 'town') return CevreTuru.sehir;
  if (place != null) return CevreTuru.yerlesim;
  return null;
}

/// Overpass yanıtından her tür için en yakın yeri bulur (ayrı fonksiyon: test edilebilsin diye).
CevreAnalizi cevreYanitiniOku(String govde, double enlem, double boylam) {
  final j = jsonDecode(govde);
  final enYakin = <CevreTuru, EnYakin>{};
  for (final e in ((j is Map ? j['elements'] : null) as List? ?? const []).whereType<Map<String, dynamic>>()) {
    final tags = (e['tags'] as Map?)?.cast<String, dynamic>() ?? const {};
    final tur = _tur(tags);
    if (tur == null) continue;
    final ad = (tags['name:tr'] ?? tags['name'] ?? tags['ref']) as String?;

    // En yakın nokta: yol çizgisi için çizgi üzerindeki en yakın nokta, diğerleri için nokta / merkez
    (double, double, double)? aday; // mesafe, enlem, boylam
    if (e['geometry'] case final List<dynamic> g when g.length >= 2) {
      final noktalar = [
        for (final p in g.whereType<Map<String, dynamic>>())
          ((p['lat'] as num).toDouble(), (p['lon'] as num).toDouble()),
      ];
      for (var k = 0; k + 1 < noktalar.length; k++) {
        final s = _parcayaUzaklik(enlem, boylam, noktalar[k], noktalar[k + 1]);
        if (aday == null || s.$1 < aday.$1) aday = s;
      }
    } else {
      final m = (e['center'] as Map?) ?? e;
      if (m['lat'] case final num la) {
        if (m['lon'] case final num lo) {
          aday = (mesafe(enlem, boylam, la.toDouble(), lo.toDouble()), la.toDouble(), lo.toDouble());
        }
      }
    }
    if (aday == null || aday.$1 > tur.yaricap * 1.05) continue;
    final simdiki = enYakin[tur];
    if (simdiki == null || aday.$1 < simdiki.mesafe) enYakin[tur] = EnYakin(ad, aday.$1, aday.$2, aday.$3);
  }
  return CevreAnalizi(enYakin);
}

/// İki nokta arası mesafe (metre, haversine)
double mesafe(double e1, double b1, double e2, double b2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final de = rad(e2 - e1), db = rad(b2 - b1);
  final a = math.pow(math.sin(de / 2), 2) + math.cos(rad(e1)) * math.cos(rad(e2)) * math.pow(math.sin(db / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// Noktanın [a]–[b] doğru parçasına en yakın noktası ve uzaklığı (küçük mesafelerde düzlem yaklaşımı)
(double, double, double) _parcayaUzaklik(double e, double b, (double, double) a, (double, double) c) {
  final kx = math.cos(e * math.pi / 180);
  final ax = (a.$2 - b) * kx, ay = a.$1 - e, cx = (c.$2 - b) * kx, cy = c.$1 - e;
  final dx = cx - ax, dy = cy - ay;
  final l2 = dx * dx + dy * dy;
  final t = l2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / l2).clamp(0.0, 1.0);
  final pe = a.$1 + t * (c.$1 - a.$1), pb = a.$2 + t * (c.$2 - a.$2);
  return (mesafe(e, b, pe, pb), pe, pb);
}

/// Bir sınırın (enlem, boylam) ağırlık merkezi
(double, double) sinirMerkezi(List<(double, double)> s) =>
    (s.fold<double>(0, (t, k) => t + k.$1) / s.length, s.fold<double>(0, (t, k) => t + k.$2) / s.length);
