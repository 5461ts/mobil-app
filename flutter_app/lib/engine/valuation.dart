// Değerleme motoru: Bölge m² fiyatı × Π(faktör çarpanları) × Alan.
// Expo sürümündeki src/engine/valuation.ts ile aynı formülleri kullanır.
import 'dart:math' as math;

import '../data/market.dart';
import '../util/format.dart';

enum PropertyType { daire, mustakil, arsa, tarla }

const propertyLabels = {
  PropertyType.daire: 'Daire',
  PropertyType.mustakil: 'Müstakil / Villa',
  PropertyType.arsa: 'Arsa',
  PropertyType.tarla: 'Tarla',
};

class ValuationInput {
  PropertyType type;
  String il;
  String ilce;
  String? mahalle;
  String? ada;
  String? parsel;
  double alan;

  /// Parsel sınırı (enlem, boylam) — haritada çizilen ya da TKGM dosyasından gelen. Değeri etkilemez;
  /// raporda haritada gösterilir.
  List<(double, double)>? sinir;

  // Konut
  String odaSayisi;
  double binaYasi;
  String kat; // bodrum | zemin | ara | enUst | dubleks
  String isitma; // kombi | merkezi | yerden | soba | klima
  bool siteIcinde;
  bool otopark;
  bool asansor;
  bool havuz;
  String manzara; // yok | sehir | doga | deniz
  double? bahceAlani;
  double? netAlan; // isteğe bağlı; brüt alan [alan]
  int banyoSayisi;
  int? binaKatSayisi; // daire: binanın toplam kat sayısı
  String cephe; // belirsiz | guney | dogu | bati | kuzey
  String tapuDurumu; // katMulkiyeti | katIrtifaki | hisseli | kooperatif (daire)
  String kullanim; // bos | mulkSahibi | kiracili

  // Arsa
  String imar; // konut | ticari | konutTicari | turizm | sanayi | imarsiz
  double emsal;
  bool koseParsel;

  // Tarla
  String araziTipi; // kuru | sulu | bahce | zeytinlik | cayir
  String suKaynagi; // yok | kanal | kuyu
  String toprak; // iyi | orta | zayif
  double merkezeUzaklik;
  bool elektrik;
  String urunDurumu; // bos | ekili | dikili

  // Ortak arazi
  bool yolCephesi;
  bool altyapi;
  String egim; // duz | hafif | dik
  bool hisseli;

  ValuationInput({
    required this.type,
    this.il = '',
    this.ilce = '',
    this.mahalle,
    this.ada,
    this.parsel,
    this.alan = 0,
    this.sinir,
    this.odaSayisi = '3+1',
    this.binaYasi = 10,
    this.kat = 'ara',
    this.isitma = 'kombi',
    this.siteIcinde = false,
    this.otopark = false,
    this.asansor = true,
    this.havuz = false,
    this.manzara = 'yok',
    this.bahceAlani,
    this.netAlan,
    this.banyoSayisi = 1,
    this.binaKatSayisi,
    this.cephe = 'belirsiz',
    this.tapuDurumu = 'katMulkiyeti',
    this.kullanim = 'bos',
    this.imar = 'konut',
    this.emsal = 1.5,
    this.koseParsel = false,
    this.araziTipi = 'kuru',
    this.suKaynagi = 'yok',
    this.toprak = 'orta',
    this.merkezeUzaklik = 20,
    this.elektrik = false,
    this.urunDurumu = 'bos',
    this.yolCephesi = true,
    this.altyapi = true,
    this.egim = 'duz',
    this.hisseli = false,
  });

  /// Tipe göre makul varsayılanlar; il/ilçe korunur.
  factory ValuationInput.defaults(PropertyType t, {String il = '', String ilce = ''}) => switch (t) {
        PropertyType.daire => ValuationInput(type: t, il: il, ilce: ilce, alan: 110, odaSayisi: '3+1', binaYasi: 8),
        PropertyType.mustakil => ValuationInput(
            type: t, il: il, ilce: ilce, alan: 180, odaSayisi: '4+1', binaYasi: 10, bahceAlani: 300, otopark: true),
        PropertyType.arsa => ValuationInput(type: t, il: il, ilce: ilce, alan: 500),
        PropertyType.tarla => ValuationInput(type: t, il: il, ilce: ilce, alan: 10000, altyapi: false),
      };

  bool get isKonut => type == PropertyType.daire || type == PropertyType.mustakil;

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'il': il,
        'ilce': ilce,
        'mahalle': mahalle,
        'ada': ada,
        'parsel': parsel,
        'alan': alan,
        if (sinir != null) 'sinir': [for (final (e, b) in sinir!) [e, b]],
        'odaSayisi': odaSayisi,
        'binaYasi': binaYasi,
        'kat': kat,
        'isitma': isitma,
        'siteIcinde': siteIcinde,
        'otopark': otopark,
        'asansor': asansor,
        'havuz': havuz,
        'manzara': manzara,
        'bahceAlani': bahceAlani,
        'netAlan': netAlan,
        'banyoSayisi': banyoSayisi,
        'binaKatSayisi': binaKatSayisi,
        'cephe': cephe,
        'tapuDurumu': tapuDurumu,
        'kullanim': kullanim,
        'imar': imar,
        'emsal': emsal,
        'koseParsel': koseParsel,
        'araziTipi': araziTipi,
        'suKaynagi': suKaynagi,
        'toprak': toprak,
        'merkezeUzaklik': merkezeUzaklik,
        'elektrik': elektrik,
        'urunDurumu': urunDurumu,
        'yolCephesi': yolCephesi,
        'altyapi': altyapi,
        'egim': egim,
        'hisseli': hisseli,
      };

  factory ValuationInput.fromJson(Map<String, dynamic> j) {
    double d(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    return ValuationInput(
      type: PropertyType.values.byName(j['type'] as String),
      il: j['il'] as String,
      ilce: j['ilce'] as String,
      mahalle: j['mahalle'] as String?,
      ada: j['ada'] as String?,
      parsel: j['parsel'] as String?,
      alan: d('alan', 0),
      sinir: switch (j['sinir']) {
        final List<dynamic> l => [for (final k in l.cast<List<dynamic>>()) ((k[0] as num).toDouble(), (k[1] as num).toDouble())],
        _ => null,
      },
      odaSayisi: (j['odaSayisi'] as String?) ?? '3+1',
      binaYasi: d('binaYasi', 10),
      kat: (j['kat'] as String?) ?? 'ara',
      isitma: (j['isitma'] as String?) ?? 'kombi',
      siteIcinde: j['siteIcinde'] == true,
      otopark: j['otopark'] == true,
      asansor: j['asansor'] != false,
      havuz: j['havuz'] == true,
      manzara: (j['manzara'] as String?) ?? 'yok',
      bahceAlani: (j['bahceAlani'] as num?)?.toDouble(),
      netAlan: (j['netAlan'] as num?)?.toDouble(),
      banyoSayisi: (j['banyoSayisi'] as num?)?.toInt() ?? 1,
      binaKatSayisi: (j['binaKatSayisi'] as num?)?.toInt(),
      cephe: (j['cephe'] as String?) ?? 'belirsiz',
      tapuDurumu: (j['tapuDurumu'] as String?) ?? 'katMulkiyeti',
      kullanim: (j['kullanim'] as String?) ?? 'bos',
      imar: (j['imar'] as String?) ?? 'konut',
      emsal: d('emsal', 1.5),
      koseParsel: j['koseParsel'] == true,
      araziTipi: (j['araziTipi'] as String?) ?? 'kuru',
      suKaynagi: (j['suKaynagi'] as String?) ?? 'yok',
      toprak: (j['toprak'] as String?) ?? 'orta',
      merkezeUzaklik: d('merkezeUzaklik', 20),
      elektrik: j['elektrik'] == true,
      urunDurumu: (j['urunDurumu'] as String?) ?? 'bos',
      yolCephesi: j['yolCephesi'] != false,
      altyapi: j['altyapi'] != false,
      egim: (j['egim'] as String?) ?? 'duz',
      hisseli: j['hisseli'] == true,
    );
  }
}

class Factor {
  final String label;
  final double multiplier;
  const Factor(this.label, this.multiplier);

  Map<String, dynamic> toJson() => {'label': label, 'multiplier': multiplier};
  factory Factor.fromJson(Map<String, dynamic> j) =>
      Factor(j['label'] as String, (j['multiplier'] as num).toDouble());
}

class ValuationResult {
  final String id;
  final DateTime createdAt;
  final ValuationInput input;
  final District district;
  final double bolgeBirimFiyat;
  final double birimFiyat;
  final double deger;
  final double altSinir;
  final double ustSinir;
  final int guven;
  final List<Factor> factors;
  final double? aylikKira;
  final double? amortisman;
  final List<YearValue> gecmis;
  final String gecmisKaynagi; // kfe | tahmin
  final List<YearValue> projeksiyon;
  final int yatirimSkoru;

  ValuationResult({
    required this.id,
    required this.createdAt,
    required this.input,
    required this.district,
    required this.bolgeBirimFiyat,
    required this.birimFiyat,
    required this.deger,
    required this.altSinir,
    required this.ustSinir,
    required this.guven,
    required this.factors,
    this.aylikKira,
    this.amortisman,
    required this.gecmis,
    required this.gecmisKaynagi,
    required this.projeksiyon,
    required this.yatirimSkoru,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'input': input.toJson(),
        'district': district.toJson(),
        'bolgeBirimFiyat': bolgeBirimFiyat,
        'birimFiyat': birimFiyat,
        'deger': deger,
        'altSinir': altSinir,
        'ustSinir': ustSinir,
        'guven': guven,
        'factors': [for (final f in factors) f.toJson()],
        'aylikKira': aylikKira,
        'amortisman': amortisman,
        'gecmis': [for (final y in gecmis) y.toJson()],
        'gecmisKaynagi': gecmisKaynagi,
        'projeksiyon': [for (final y in projeksiyon) y.toJson()],
        'yatirimSkoru': yatirimSkoru,
      };

  factory ValuationResult.fromJson(Map<String, dynamic> j) {
    List<YearValue> years(String k) =>
        [for (final y in (j[k] as List)) YearValue.fromJson(y as Map<String, dynamic>)];
    return ValuationResult(
      id: j['id'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch((j['createdAt'] as num).toInt()),
      input: ValuationInput.fromJson(j['input'] as Map<String, dynamic>),
      district: District.fromJson(j['district'] as Map<String, dynamic>),
      bolgeBirimFiyat: (j['bolgeBirimFiyat'] as num).toDouble(),
      birimFiyat: (j['birimFiyat'] as num).toDouble(),
      deger: (j['deger'] as num).toDouble(),
      altSinir: (j['altSinir'] as num).toDouble(),
      ustSinir: (j['ustSinir'] as num).toDouble(),
      guven: (j['guven'] as num).toInt(),
      factors: [for (final f in (j['factors'] as List)) Factor.fromJson(f as Map<String, dynamic>)],
      aylikKira: (j['aylikKira'] as num?)?.toDouble(),
      amortisman: (j['amortisman'] as num?)?.toDouble(),
      gecmis: years('gecmis'),
      gecmisKaynagi: (j['gecmisKaynagi'] as String?) ?? 'tahmin',
      projeksiyon: years('projeksiyon'),
      yatirimSkoru: (j['yatirimSkoru'] as num).toInt(),
    );
  }
}

double _pct(double x) => 1 + x / 100;

/// Büyük alanlarda birim fiyat düşer (ölçek etkisi).
double _sizeFactor(double alan, double referans, double elastisite) {
  if (alan <= 0) return 1;
  return math.pow(referans / alan, elastisite).toDouble().clamp(0.6, 1.25);
}

List<Factor> _konutFactors(ValuationInput i) {
  final f = <Factor>[];
  if (i.type == PropertyType.mustakil) f.add(Factor('Müstakil yapı', _pct(12)));

  final yas = i.binaYasi;
  if (yas <= 2) {
    f.add(Factor('Yeni bina (0-2 yaş)', _pct(12)));
  } else if (yas <= 5) {
    f.add(Factor('Bina yaşı 3-5', _pct(7)));
  } else if (yas <= 10) {
    f.add(Factor('Bina yaşı 6-10', _pct(1)));
  } else if (yas <= 20) {
    f.add(Factor('Bina yaşı 11-20', _pct(-7)));
  } else if (yas <= 30) {
    f.add(Factor('Bina yaşı 21-30', _pct(-15)));
  } else {
    f.add(Factor('Bina yaşı 30+', _pct(-24)));
  }

  if (i.type == PropertyType.daire) {
    final k = switch (i.kat) {
      'bodrum' => Factor('Bodrum kat', _pct(-18)),
      'zemin' => Factor('Zemin / bahçe katı', _pct(-6)),
      'enUst' => Factor('En üst kat', _pct(-3)),
      'dubleks' => Factor('Dubleks', _pct(6)),
      _ => null,
    };
    if (k != null) f.add(k);
    if (!i.asansor && i.kat != 'zemin' && i.kat != 'bodrum') {
      f.add(Factor('Asansör yok', _pct(-5)));
    } else if (i.asansor) {
      f.add(Factor('Asansör', _pct(1)));
    }
  }

  final isi = switch (i.isitma) {
    'merkezi' => Factor('Merkezi ısıtma', _pct(1)),
    'yerden' => Factor('Yerden ısıtma', _pct(3)),
    'klima' => Factor('Klima ile ısıtma', _pct(-3)),
    'soba' => Factor('Sobalı', _pct(-12)),
    _ => null,
  };
  if (isi != null) f.add(isi);

  if (i.siteIcinde && i.type == PropertyType.daire) f.add(Factor('Site içinde', _pct(8)));
  if (i.havuz) f.add(Factor('Havuz', _pct(4)));
  if (i.otopark) f.add(Factor('Otopark', _pct(3)));

  final m = switch (i.manzara) {
    'sehir' => Factor('Şehir manzarası', _pct(3)),
    'doga' => Factor('Doğa manzarası', _pct(4)),
    'deniz' => Factor('Deniz manzarası', _pct(16)),
    _ => null,
  };
  if (m != null) f.add(m);

  if (i.odaSayisi == '1+0' || i.odaSayisi == '1+1') f.add(Factor('Küçük daire talebi', _pct(4)));
  if (i.odaSayisi == '5+1' || i.odaSayisi == '6+') f.add(Factor('Geniş tip (dar alıcı kitlesi)', _pct(-3)));

  // Net / brüt oranı: ortak alan payı yüksekse kullanılabilir alan azdır
  final net = i.netAlan;
  if (net != null && net > 0 && i.alan > 0) {
    final oran = net / i.alan;
    if (oran < 0.75) {
      f.add(Factor('Düşük net/brüt oranı (%${(oran * 100).round()})', _pct(-3)));
    } else if (oran >= 0.85) {
      f.add(Factor('Yüksek net/brüt oranı (%${(oran * 100).round()})', _pct(2)));
    }
  }
  if (i.banyoSayisi >= 2) f.add(Factor('${i.banyoSayisi} banyo', _pct(2)));

  final c = switch (i.cephe) {
    'guney' => Factor('Güney cephe', _pct(2)),
    'kuzey' => Factor('Kuzey cephe', _pct(-2)),
    _ => null,
  };
  if (c != null) f.add(c);

  if (i.type == PropertyType.daire) {
    final t = switch (i.tapuDurumu) {
      'katIrtifaki' => Factor('Kat irtifakı (iskân yok)', _pct(-3)),
      'hisseli' => Factor('Hisseli tapu', _pct(-15)),
      'kooperatif' => Factor('Kooperatif / tapusu yok', _pct(-12)),
      _ => null,
    };
    if (t != null) f.add(t);
  } else if (i.hisseli) {
    f.add(Factor('Hisseli tapu', _pct(-15)));
  }
  if (i.kullanim == 'kiracili') f.add(Factor('Kiracılı (boş teslim değil)', _pct(-2)));

  f.add(Factor('Alan ölçek etkisi', _sizeFactor(i.alan, 110, 0.1)));
  return f;
}

List<Factor> _ortakArazi(ValuationInput i, double yolPct, double altyapiPct) {
  final f = <Factor>[];
  f.add(i.yolCephesi ? Factor('Yola cephe', _pct(yolPct)) : Factor('Yola cephesi yok', _pct(-yolPct)));
  if (altyapiPct > 0 && i.altyapi) f.add(Factor('Altyapı (su, elektrik, kanalizasyon)', _pct(altyapiPct)));
  if (i.egim == 'hafif') f.add(Factor('Hafif eğimli', _pct(-5)));
  if (i.egim == 'dik') f.add(Factor('Dik eğimli', _pct(-18)));
  if (i.hisseli) f.add(Factor('Hisseli tapu', _pct(-28)));
  return f;
}

List<Factor> _arsaFactors(ValuationInput i) {
  final f = <Factor>[
    switch (i.imar) {
      'ticari' => Factor('Ticari imarlı', _pct(35)),
      'konutTicari' => Factor('Konut + ticari imar', _pct(22)),
      'turizm' => Factor('Turizm imarlı', _pct(18)),
      'sanayi' => Factor('Sanayi imarlı', _pct(-18)),
      'imarsiz' => Factor('İmarsız', _pct(-62)),
      _ => const Factor('Konut imarlı', 1),
    },
  ];
  if (i.imar != 'imarsiz') {
    final ef = math.pow(math.max(0.1, i.emsal) / 1.5, 0.55).toDouble().clamp(0.45, 1.8);
    f.add(Factor('Emsal (KAKS) ${i.emsal.toStringAsFixed(2)}', ef));
  }
  if (i.koseParsel) f.add(Factor('Köşe parsel', _pct(7)));
  f.addAll(_ortakArazi(i, 6, 8));
  f.add(Factor('Alan ölçek etkisi', _sizeFactor(i.alan, 500, 0.12)));
  return f;
}

List<Factor> _tarlaFactors(ValuationInput i) {
  final f = <Factor>[
    switch (i.araziTipi) {
      'sulu' => Factor('Sulu tarım arazisi', _pct(30)),
      'bahce' => Factor('Bağ / bahçe', _pct(40)),
      'zeytinlik' => Factor('Zeytinlik', _pct(45)),
      'cayir' => Factor('Çayır', _pct(-30)),
      _ => const Factor('Kuru tarım arazisi', 1),
    },
  ];
  if (i.suKaynagi == 'kuyu') f.add(Factor('Ruhsatlı kuyu', _pct(15)));
  if (i.suKaynagi == 'kanal') f.add(Factor('Sulama kanalı', _pct(10)));
  if (i.toprak == 'iyi') f.add(Factor('Verimli toprak', _pct(10)));
  if (i.toprak == 'zayif') f.add(Factor('Zayıf toprak', _pct(-15)));
  if (i.elektrik) f.add(Factor('Elektrik mevcut', _pct(8)));
  // Ürün / kullanım durumu (bağ, bahçe, zeytinlikte ağaç değeri zaten arazi tipinde)
  final agacli = i.araziTipi == 'bahce' || i.araziTipi == 'zeytinlik';
  if (i.urunDurumu == 'ekili') f.add(Factor('Ekili (yıllık ürün)', _pct(2)));
  if (i.urunDurumu == 'dikili' && !agacli) f.add(Factor('Dikili ağaçlı', _pct(8)));

  final km = i.merkezeUzaklik;
  if (km <= 5) {
    f.add(Factor('Merkeze çok yakın (≤5 km)', _pct(40)));
  } else if (km <= 15) {
    f.add(Factor('Merkeze yakın (5-15 km)', _pct(15)));
  } else if (km <= 30) {
    f.add(const Factor('Merkeze orta mesafe (15-30 km)', 1));
  } else if (km <= 60) {
    f.add(Factor('Merkeze uzak (30-60 km)', _pct(-20)));
  } else {
    f.add(Factor('Merkeze çok uzak (60+ km)', _pct(-35)));
  }

  f.addAll(_ortakArazi(i, 10, 0));
  f.add(Factor('Alan ölçek etkisi', _sizeFactor(i.alan, 5000, 0.08)));
  return f;
}

/// Bu mülk tipi için ilçede kaç gerçek emsal (satış/ilan) kaydı var.
int emsalSayisi(District d, PropertyType t) =>
    d.emsal[t == PropertyType.daire || t == PropertyType.mustakil ? 'konut' : t.name] ?? 0;

/// m² fiyatı bu tip için gerçek kayda dayanmıyor, sadece tahmin.
bool fiyatTahmini(District d, PropertyType t) => d.tahmini && emsalSayisi(d, t) == 0;

int _confidence(ValuationInput i, List<Factor> factors, District d) {
  var g = 82.0;
  // Veri kalitesi: örnek tahmin fiyatına güven düşük, gerçek emsal arttıkça yükselir
  final n = emsalSayisi(d, i.type);
  if (d.tahmini && n == 0) g -= 12;
  if (d.tahmini && n > 0 && n < 3) g -= 6;
  if (n >= 3) g += 3;
  if (n >= 10) g += 3;
  if (i.type == PropertyType.tarla) g -= 8;
  if (i.type == PropertyType.arsa) g -= 4;
  if (i.hisseli || i.tapuDurumu == 'hisseli' && i.type == PropertyType.daire) g -= 8;
  if (i.type == PropertyType.daire && i.tapuDurumu == 'kooperatif') g -= 6;
  if ((i.netAlan ?? 0) > 0) g += 2;
  if (i.type == PropertyType.arsa && i.imar == 'imarsiz') g -= 6;
  final total = factors.fold<double>(1, (p, x) => p * x.multiplier);
  g -= math.min(20, math.log(total).abs() * 18);
  if ((i.ada ?? '').isNotEmpty && (i.parsel ?? '').isNotEmpty) g += 4;
  return g.clamp(45, 92).round();
}

ValuationResult? valuate(ValuationInput input, MarketData market) {
  final district = market.findDistrict(input.il, input.ilce);
  if (district == null || input.alan <= 0) return null;

  final base = input.isKonut
      ? district.konut
      : (input.type == PropertyType.arsa ? district.arsa : district.tarla);
  final factors = switch (input.type) {
    PropertyType.arsa => _arsaFactors(input),
    PropertyType.tarla => _tarlaFactors(input),
    _ => _konutFactors(input),
  };
  final carpan = factors.fold<double>(1, (p, x) => p * x.multiplier);
  final birimFiyat = base * carpan;

  var deger = birimFiyat * input.alan;
  // Müstakil evde bahçe/arsa payı
  if (input.type == PropertyType.mustakil && (input.bahceAlani ?? 0) > 0) {
    deger += input.bahceAlani! * district.arsa * 0.55;
  }

  final guven = _confidence(input, factors, district);
  final sapma = (100 - guven) / 100 * 0.6 + 0.04;

  double? aylikKira;
  double? amortisman;
  if (input.isKonut) {
    aylikKira = deger * (district.kiraGetirisi / 100) / 12;
    amortisman = deger / (aylikKira * 12);
  }

  final hist = market.priceHistory(birimFiyat, district.bolge, district.trend);
  final now = hist.data.last.yil;
  final projeksiyon = <YearValue>[];
  var p = deger;
  for (final (k, oran) in [0.85, 0.72, 0.62].indexed) {
    p = p * _pct(district.trend * oran);
    projeksiyon.add(YearValue(now + k + 1, p));
  }

  // Yatırım skoru: değer artışı + kira getirisi + bölgeye göre fiyat avantajı
  final trendPuan = math.min(45.0, district.trend / 40 * 45);
  final getiriPuan = input.isKonut ? math.min(25.0, district.kiraGetirisi / 6.5 * 25) : 15.0;
  final fiyatAvantaji = (15 + (1 - carpan) * 40).clamp(0.0, 30.0);
  final skor = (trendPuan + getiriPuan + fiyatAvantaji).clamp(0, 100).round();

  final now2 = DateTime.now();
  return ValuationResult(
    id: '${now2.microsecondsSinceEpoch}',
    createdAt: now2,
    input: ValuationInput.fromJson(input.toJson()), // form sonradan değişse de rapor sabit kalsın
    district: district,
    bolgeBirimFiyat: base,
    birimFiyat: birimFiyat,
    deger: deger,
    altSinir: deger * (1 - sapma),
    ustSinir: deger * (1 + sapma),
    guven: guven,
    factors: factors,
    aylikKira: aylikKira,
    amortisman: amortisman,
    gecmis: hist.data,
    gecmisKaynagi: hist.kaynak,
    projeksiyon: projeksiyon,
    yatirimSkoru: skor,
  );
}

// ---------- Satış senaryoları ----------

enum SenaryoTip { hizli, piyasa, bekle }

class SatisSenaryosu {
  final SenaryoTip tip;
  final String baslik;
  final double fiyat;

  /// Değer tahminine göre fark (çarpan, 1 = aynı)
  final double oran;
  final String sure;
  final String aciklama;
  const SatisSenaryosu(this.tip, this.baslik, this.fiyat, this.oran, this.sure, this.aciklama);
}

const _hizliIndirim = {PropertyType.daire: 8, PropertyType.mustakil: 10, PropertyType.arsa: 12, PropertyType.tarla: 15};
const _hizliSure = {
  PropertyType.daire: '2–4 hafta',
  PropertyType.mustakil: '1–2 ay',
  PropertyType.arsa: '1–2 ay',
  PropertyType.tarla: '1–3 ay',
};
const _piyasaSure = {
  PropertyType.daire: '1–3 ay',
  PropertyType.mustakil: '2–4 ay',
  PropertyType.arsa: '3–6 ay',
  PropertyType.tarla: '4–8 ay',
};
const _bekleAy = {PropertyType.daire: 6, PropertyType.mustakil: 6, PropertyType.arsa: 9, PropertyType.tarla: 12};

/// Aynı gayrimenkul için üç satış senaryosu (Expo: satisSenaryolari ile aynı):
///  1. Hızlı satış: alıcıyı çabuk bulmak için piyasanın altında fiyat (likiditeye göre indirim)
///  2. Piyasa fiyatı: normal pazarlıkla ulaşılan değer + önerilen ilan fiyatı
///  3. Bekleyerek satış: birkaç ay bölge artışı sürerse ve doğru alıcı beklenirse
List<SatisSenaryosu> satisSenaryolari(ValuationResult r) {
  final t = r.input.type;
  // Küçük/sakin piyasalarda ve hisseli tapuda alıcı bulmak daha zor
  var indirim = _hizliIndirim[t]!;
  if (r.district.konut < 15000) indirim += 2;
  if (r.input.hisseli) indirim += 3;
  if (r.guven < 70) indirim += 2;
  final hizli = r.deger * (1 - indirim / 100);

  final ay = _bekleAy[t]!;
  final trend = r.district.trend.clamp(0, 60) / 100;
  final bekle = r.deger * math.pow(1 + trend, ay / 12) * 1.03; // +%3 doğru alıcıyı bekleme primi
  final ilan = r.deger * 1.07;

  return [
    SatisSenaryosu(SenaryoTip.hizli, 'Hızlı satış', hizli, hizli / r.deger, _hizliSure[t]!,
        'Bu fiyata kısa sürede alıcı bulursunuz (piyasanın ~%$indirim altı).'),
    SatisSenaryosu(SenaryoTip.piyasa, 'Piyasa fiyatı', r.deger, 1, _piyasaSure[t]!,
        'Normal pazarlıkla gideceği fiyat. İlana ~${tlKisa(ilan)} ile çıkılabilir.'),
    SatisSenaryosu(SenaryoTip.bekle, '$ay ay bekleyerek', bekle, bekle / r.deger, '~$ay ay',
        'Bölgedeki yıllık %${(trend * 100).round()} artış sürerse ve acele etmezseniz.'),
  ];
}
