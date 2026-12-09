// Bölge karşılaştırması: parselin m² fiyatını ilçe, il ve Türkiye ortalamasıyla yan yana koyar.
import '../data/market.dart';
import 'valuation.dart';

String fiyatAnahtari(PropertyType t) => switch (t) {
  PropertyType.arsa => 'arsa',
  PropertyType.tarla => 'tarla',
  _ => 'konut',
};

class IlceFiyati {
  final String ad;
  final double fiyat;
  const IlceFiyati(this.ad, this.fiyat);
}

class BolgeKarsilastirmasi {
  final String il;
  final String ilce;

  /// m² fiyatları (₺)
  final double parsel;
  final double ilceFiyati;
  final double ilOrtalamasi;
  final double turkiyeOrtalamasi;

  /// İlçenin ildeki sırası (1 = en pahalı) ve ildeki ilçe sayısı
  final int sira;
  final int ilceSayisi;

  /// Türkiye'deki tüm ilçeler içinde ilçeden ucuz olanların oranı (0–100)
  final int turkiyeYuzdeligi;

  final List<IlceFiyati> enPahali;
  final List<IlceFiyati> enUcuz;

  /// Yıllık artış (%)
  final double ilceArtis;
  final double ilArtis;
  final double turkiyeArtis;

  /// Fiyatlar örnek tahmine mi dayanıyor (gerçek emsal yok)
  final bool tahmini;

  const BolgeKarsilastirmasi({
    required this.il,
    required this.ilce,
    required this.parsel,
    required this.ilceFiyati,
    required this.ilOrtalamasi,
    required this.turkiyeOrtalamasi,
    required this.sira,
    required this.ilceSayisi,
    required this.turkiyeYuzdeligi,
    required this.enPahali,
    required this.enUcuz,
    required this.ilceArtis,
    required this.ilArtis,
    required this.turkiyeArtis,
    required this.tahmini,
  });

  /// a, b'den yüzde kaç farklı (+ pahalı, − ucuz)
  static double fark(double a, double b) => b <= 0 ? 0 : (a / b - 1) * 100;
}

/// Raporun bölge karşılaştırması. İl/ilçe güncel piyasa verisinde yoksa null.
BolgeKarsilastirmasi? bolgeKarsilastir(ValuationResult r, MarketData m, {int ilk = 3}) {
  final il = m.province(r.input.il);
  if (il == null || il.districts.isEmpty) return null;
  final anahtar = fiyatAnahtari(r.input.type);
  double f(District d) => d.metric(anahtar);

  final ilce = il.districts.where((d) => d.name == r.input.ilce).firstOrNull ?? r.district;
  final sirali = [...il.districts]..sort((a, b) => f(b).compareTo(f(a)));
  final sira = sirali.indexWhere((d) => d.name == ilce.name) + 1;

  final hepsi = m.allDistricts;
  final ucuzlar = hepsi.where((d) => f(d) < f(ilce)).length;

  double ortalama(Iterable<District> l, double Function(District) g) {
    final x = l.toList();
    return x.isEmpty ? 0 : x.fold<double>(0, (s, d) => s + g(d)) / x.length;
  }

  final n = sirali.length;
  final k = n < ilk * 2 ? (n / 2).floor() : ilk;
  return BolgeKarsilastirmasi(
    il: il.name,
    ilce: ilce.name,
    parsel: r.birimFiyat,
    ilceFiyati: f(ilce),
    ilOrtalamasi: il.average(anahtar),
    turkiyeOrtalamasi: m.nationalAverage(anahtar),
    sira: sira == 0 ? n : sira,
    ilceSayisi: n,
    turkiyeYuzdeligi: hepsi.isEmpty ? 0 : (ucuzlar * 100 / hepsi.length).round(),
    enPahali: [for (final d in sirali.take(k)) IlceFiyati(d.name, f(d))],
    enUcuz: [for (final d in sirali.reversed.take(k)) IlceFiyati(d.name, f(d))],
    ilceArtis: ilce.trend,
    ilArtis: ortalama(il.districts, (d) => d.trend),
    turkiyeArtis: ortalama(hepsi, (d) => d.trend),
    tahmini: ilce.tahmini && (ilce.emsal[anahtar] ?? 0) == 0,
  );
}
