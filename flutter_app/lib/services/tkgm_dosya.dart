import 'dart:convert';
import 'dart:math' as math;

/// TKGM Parsel Sorgu'nun "İndir" sekmesinden kullanıcının kendi indirdiği
/// GeoJSON veya KML dosyasını okur. Uygulama TKGM servislerine hiçbir şekilde
/// bağlanmaz (TKGM kullanım koşulları m.3); yalnızca kullanıcının seçtiği dosyayı işler.
class ParselBilgisi {
  final String? il;
  final String? ilce;
  final String? mahalle;
  final String? ada;
  final String? parsel;
  final String? nitelik; // Tarla, Arsa, Bağ, Zeytinlik …
  final String? mevkii;
  final String? pafta;

  /// Tapudaki yüzölçümü (m²); dosyada yoksa sınırdan hesaplanan alan
  final double? alan;
  final bool alanHesaplandi;

  /// Parselin ağırlık merkezi (WGS84)
  final double? enlem;
  final double? boylam;

  /// Parsel sınırının dış halkaları (enlem, boylam); haritada çizilir
  final List<List<(double, double)>> sinirlar;

  const ParselBilgisi({
    this.il,
    this.ilce,
    this.mahalle,
    this.ada,
    this.parsel,
    this.nitelik,
    this.mevkii,
    this.pafta,
    this.alan,
    this.alanHesaplandi = false,
    this.enlem,
    this.boylam,
    this.sinirlar = const [],
  });

  /// Nitelikten gayrimenkul tipi önerisi: 'arsa' | 'tarla' | null
  String? get tipOnerisi {
    final n = _kucuk(nitelik ?? '');
    if (n.isEmpty) return null;
    if (n.contains('arsa')) return 'arsa';
    const tarimsal = ['tarla', 'bağ', 'bahçe', 'bahce', 'zeytin', 'çayır', 'cayir', 'mera', 'fındık', 'findik', 'fıstık', 'meyve', 'sebze', 'tarım', 'tarim'];
    if (tarimsal.any(n.contains)) return 'tarla';
    return null;
  }

  /// Nitelikten tarla arazi tipi önerisi (ValuationInput.araziTipi değerleri)
  String? get araziTipiOnerisi {
    final n = _kucuk(nitelik ?? '');
    if (n.contains('zeytin')) return 'zeytinlik';
    if (n.contains('bağ') || n.contains('bahçe') || n.contains('bahce') || n.contains('fındık') || n.contains('meyve')) return 'bahce';
    if (n.contains('çayır') || n.contains('cayir') || n.contains('mera')) return 'cayir';
    if (n.contains('sulu')) return 'sulu';
    if (n.contains('tarla')) return 'kuru';
    return null;
  }

  bool get bos => [il, ilce, ada, parsel, alan].every((x) => x == null);

  /// Haritada gösterilecek sınır: birden çok parça varsa en büyüğü, kapanış noktası (ilk = son) olmadan.
  List<(double, double)>? get enBuyukSinir {
    if (sinirlar.isEmpty) return null;
    final h = [...sinirlar.reduce((a, b) => jeodezikAlan(a) >= jeodezikAlan(b) ? a : b)];
    if (h.length > 1 && h.first == h.last) h.removeLast();
    return h.length >= 3 ? h : null;
  }
}

class TkgmDosyaHatasi implements Exception {
  final String mesaj;
  const TkgmDosyaHatasi(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Dosya içeriğini (GeoJSON ya da KML) okur. Biçim içerikten anlaşılır.
ParselBilgisi tkgmDosyasiniOku(String icerik) {
  final t = icerik.trimLeft().replaceFirst('﻿', '');
  final ParselBilgisi p;
  if (t.startsWith('{') || t.startsWith('[')) {
    p = _geojson(t);
  } else if (t.startsWith('<')) {
    p = _kml(t);
  } else {
    throw const TkgmDosyaHatasi('Dosya GeoJSON veya KML değil. TKGM Parsel Sorgu → İndir → GeoJSON ya da KML seçin.');
  }
  if (p.bos) throw const TkgmDosyaHatasi('Dosyada parsel bilgisi bulunamadı.');
  return p;
}

// ---------------- GeoJSON ----------------

ParselBilgisi _geojson(String t) {
  final Object? j;
  try {
    j = jsonDecode(t);
  } catch (_) {
    throw const TkgmDosyaHatasi('GeoJSON dosyası okunamadı (bozuk olabilir).');
  }
  Map<String, dynamic>? feature;
  if (j is Map<String, dynamic>) {
    if (j['type'] == 'FeatureCollection' && j['features'] is List && (j['features'] as List).isNotEmpty) {
      feature = (j['features'] as List).first as Map<String, dynamic>;
    } else if (j['type'] == 'Feature') {
      feature = j;
    } else if (j['geometry'] != null || j['properties'] != null) {
      feature = j;
    }
  } else if (j is List && j.isNotEmpty && j.first is Map) {
    feature = j.first as Map<String, dynamic>;
  }
  if (feature == null) throw const TkgmDosyaHatasi('GeoJSON içinde parsel (Feature) yok.');

  final props = <String, String>{};
  final raw = feature['properties'];
  if (raw is Map) {
    raw.forEach((k, v) {
      if (v != null && v is! Map && v is! List) props[k.toString()] = v.toString();
    });
  }
  final halkalar = _geojsonHalkalar(feature['geometry']);
  return _olustur(props, halkalar);
}

/// Polygon / MultiPolygon dış halkaları: [[boylam, enlem], …]
List<List<List<double>>> _geojsonHalkalar(Object? g) {
  if (g is! Map) return const [];
  List<List<double>> halka(Object? r) => [
        for (final c in (r as List))
          if (c is List && c.length >= 2) [(c[0] as num).toDouble(), (c[1] as num).toDouble()],
      ];
  try {
    switch (g['type']) {
      case 'Polygon':
        return [halka((g['coordinates'] as List).first)];
      case 'MultiPolygon':
        return [for (final poly in g['coordinates'] as List) halka((poly as List).first)];
      case 'GeometryCollection':
        return [for (final x in g['geometries'] as List) ..._geojsonHalkalar(x)];
    }
  } catch (_) {}
  return const [];
}

// ---------------- KML ----------------

ParselBilgisi _kml(String t) {
  final props = <String, String>{};
  String temiz(String s) => _htmlCoz(s.replaceAll(RegExp(r'<!\[CDATA\[|\]\]>'), '').replaceAll(RegExp(r'<[^>]+>'), ' ')).trim();

  // <Data name="Alan"><value>…</value></Data>
  for (final m in RegExp(r'<Data\s+name="([^"]+)"[^>]*>\s*(?:<displayName>.*?</displayName>\s*)?<value>(.*?)</value>', dotAll: true).allMatches(t)) {
    props[m[1]!] = temiz(m[2]!);
  }
  // <SimpleData name="Alan">…</SimpleData>
  for (final m in RegExp(r'<SimpleData\s+name="([^"]+)"[^>]*>(.*?)</SimpleData>', dotAll: true).allMatches(t)) {
    props[m[1]!] = temiz(m[2]!);
  }
  // <description> içindeki tablo: <td>Alan</td><td>1.234,56</td>
  final desc = RegExp(r'<description>(.*?)</description>', dotAll: true).firstMatch(t)?[1];
  if (desc != null) {
    final html = desc.replaceAll(RegExp(r'<!\[CDATA\[|\]\]>'), '');
    final hucre = RegExp(r'<t[dh][^>]*>(.*?)</t[dh]>', dotAll: true).allMatches(_htmlCoz(html)).map((m) => temiz(m[1]!)).toList();
    for (var k = 0; k + 1 < hucre.length; k += 2) {
      props.putIfAbsent(hucre[k].replaceAll(':', '').trim(), () => hucre[k + 1]);
    }
    // "Alan: 1.234,56" biçimindeki satırlar
    for (final m in RegExp(r'([A-Za-zÇĞİÖŞÜçğıöşü ]{2,20})\s*:\s*([^<\n]+)').allMatches(temiz(html))) {
      props.putIfAbsent(m[1]!.trim(), () => m[2]!.trim());
    }
  }
  final name = RegExp(r'<Placemark[^>]*>.*?<name>(.*?)</name>', dotAll: true).firstMatch(t)?[1];
  if (name != null) props.putIfAbsent('_ad', () => temiz(name));

  final halkalar = <List<List<double>>>[];
  for (final m in RegExp(r'<outerBoundaryIs>.*?<coordinates>(.*?)</coordinates>', dotAll: true).allMatches(t)) {
    halkalar.add(_kmlKoordinat(m[1]!));
  }
  if (halkalar.isEmpty) {
    for (final m in RegExp(r'<coordinates>(.*?)</coordinates>', dotAll: true).allMatches(t)) {
      final h = _kmlKoordinat(m[1]!);
      if (h.length >= 3) halkalar.add(h);
    }
  }
  return _olustur(props, halkalar);
}

List<List<double>> _kmlKoordinat(String s) => [
      for (final p in s.trim().split(RegExp(r'\s+')))
        if (p.split(',').length >= 2)
          [double.tryParse(p.split(',')[0]) ?? double.nan, double.tryParse(p.split(',')[1]) ?? double.nan],
    ].where((c) => c.every((x) => x.isFinite)).toList();

String _htmlCoz(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&');

// ---------------- Ortak ----------------

String _kucuk(String s) => s
    .replaceAll('I', 'ı')
    .replaceAll('İ', 'i')
    .toLowerCase()
    .trim();

/// Alan adlarını sadeleştirir: "İlçe Adı" → "ilceadi", "ParselNo" → "parselno"
String _anahtar(String s) => _kucuk(s)
    .replaceAll('ç', 'c')
    .replaceAll('ğ', 'g')
    .replaceAll('ı', 'i')
    .replaceAll('ö', 'o')
    .replaceAll('ş', 's')
    .replaceAll('ü', 'u')
    .replaceAll(RegExp(r'[^a-z0-9]'), '');

ParselBilgisi _olustur(Map<String, String> ham, List<List<List<double>>> halkalar) {
  final p = {for (final e in ham.entries) _anahtar(e.key): e.value.trim()};
  String? al(List<String> adlar) {
    for (final a in adlar) {
      final v = p[a];
      if (v != null && v.isNotEmpty && v != '-' && _kucuk(v) != 'null') return v;
    }
    return null;
  }

  var ada = al(['ada', 'adano', 'adanumarasi']);
  var parsel = al(['parsel', 'parselno', 'parselnumarasi']);
  // KML adı çoğu zaman "123/45" ya da "Ada 123 Parsel 45"
  final ad = p['ad'] ?? '';
  final adParca = RegExp(r'(\d+)\s*(?:/|parsel)\s*(\d+)', caseSensitive: false).firstMatch(ad);
  if (adParca != null) {
    ada ??= adParca[1];
    parsel ??= adParca[2];
  }

  final alanYazi = al(['alan', 'yuzolcumu', 'yuzolcum', 'tapualani', 'tapualan', 'parselalani']);
  var alan = alanYazi == null ? null : sayiOku(alanYazi);
  final hesap = halkalar.fold<double>(0, (s, h) => s + _jeodezikAlan(h));
  var hesaplandi = false;
  if ((alan == null || alan <= 0) && hesap > 0) {
    alan = (hesap * 100).round() / 100;
    hesaplandi = true;
  }

  final merkez = _merkez(halkalar);
  return ParselBilgisi(
    il: _ozelIsim(al(['il', 'iladi', 'ilad', 'sehir'])),
    ilce: _ozelIsim(al(['ilce', 'ilceadi', 'ilcead'])),
    mahalle: _ozelIsim(al(['mahalle', 'mahalleadi', 'mahallead', 'koy', 'mahallekoy'])),
    ada: ada,
    parsel: parsel,
    nitelik: _ozelIsim(al(['nitelik', 'cins', 'tapucinsi', 'zeminnitelik'])),
    mevkii: _ozelIsim(al(['mevkii', 'mevki'])),
    pafta: al(['pafta', 'paftano']),
    alan: alan,
    alanHesaplandi: hesaplandi,
    enlem: merkez?.$2,
    boylam: merkez?.$1,
    sinirlar: [
      for (final h in halkalar) [for (final c in h) (c[1], c[0])],
    ],
  );
}

/// "12.345,67" → 12345.67 · "12345.67" → 12345.67 · "1.234" → 1234 · "1,234.5" → 1234.5
double? sayiOku(String s) {
  var t = s.replaceAll(RegExp(r'[^0-9.,]'), '');
  if (t.isEmpty) return null;
  final virgul = t.lastIndexOf(','), nokta = t.lastIndexOf('.');
  if (virgul >= 0 && nokta >= 0) {
    t = virgul > nokta ? t.replaceAll('.', '').replaceAll(',', '.') : t.replaceAll(',', '');
  } else if (virgul >= 0) {
    t = t.replaceAll(',', '.');
  } else if (nokta >= 0 && RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t)) {
    t = t.replaceAll('.', ''); // binlik ayıracı
  }
  return double.tryParse(t);
}

/// "ÇUMRA" → "Çumra", "KONYA" → "Konya", "ALİBEYHÖYÜĞÜ MAH." → "Alibeyhöyüğü Mah."
String? _ozelIsim(String? s) {
  if (s == null) return null;
  return s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map((w) {
    final k = _kucuk(w);
    final ilk = k.substring(0, 1);
    final buyuk = ilk == 'i' ? 'İ' : (ilk == 'ı' ? 'I' : ilk.toUpperCase());
    return buyuk + k.substring(1);
  }).join(' ');
}

/// Köşeleri (enlem, boylam) verilen çokgenin alanı (m²); haritada çizilen sınır için.
double jeodezikAlan(List<(double, double)> koseler) => _jeodezikAlan([for (final (e, b) in koseler) [b, e]]);

/// WGS84 halkasının yaklaşık alanı (m²), küresel çokgen formülü (parsel ölçeğinde hata < %0,5)
double _jeodezikAlan(List<List<double>> h) {
  if (h.length < 3) return 0;
  const r = 6378137.0;
  double rad(double d) => d * math.pi / 180;
  var toplam = 0.0;
  for (var k = 0; k < h.length; k++) {
    final a = h[k], b = h[(k + 1) % h.length];
    toplam += rad(b[0] - a[0]) * (2 + math.sin(rad(a[1])) + math.sin(rad(b[1])));
  }
  return (toplam * r * r / 2).abs();
}

(double, double)? _merkez(List<List<List<double>>> halkalar) {
  final noktalar = [for (final h in halkalar) ...h];
  if (noktalar.isEmpty) return null;
  final x = noktalar.fold<double>(0, (s, c) => s + c[0]) / noktalar.length;
  final y = noktalar.fold<double>(0, (s, c) => s + c[1]) / noktalar.length;
  return (x, y);
}
