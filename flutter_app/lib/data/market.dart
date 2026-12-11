// Piyasa verisi katmanı.
//
// Veri `assets/market.json` dosyasından gelir. Bu dosya depo kökündeki
// `scripts/update-market-data.mjs` ile `data/fiyatlar.csv` + TCMB EVDS
// Konut Fiyat Endeksi'nden üretilir (Expo uygulamasıyla aynı veri).
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/foundation.dart';

class YearValue {
  final int yil;
  final double deger;
  const YearValue(this.yil, this.deger);

  factory YearValue.fromJson(Map<String, dynamic> j) =>
      YearValue((j['yil'] as num).toInt(), (j['deger'] as num).toDouble());
  Map<String, dynamic> toJson() => {'yil': yil, 'deger': deger};
}

class KfeSeries {
  final String? ad;
  final String lastPeriod;
  final double lastValue;
  final double? annualChange;
  final List<YearValue> yearly;

  KfeSeries({this.ad, required this.lastPeriod, required this.lastValue, this.annualChange, required this.yearly});

  factory KfeSeries.fromJson(Map<String, dynamic> j) => KfeSeries(
        ad: j['ad'] as String?,
        lastPeriod: j['lastPeriod'] as String,
        lastValue: (j['lastValue'] as num).toDouble(),
        annualChange: (j['annualChange'] as num?)?.toDouble(),
        yearly: [for (final y in (j['yearly'] as List)) YearValue.fromJson(y as Map<String, dynamic>)],
      );
}

class District {
  final String name;
  final double konut;
  final double arsa;
  final double tarla;
  final double trend;
  final double kiraGetirisi;
  final String? bolge;
  final String trendKaynagi; // 'kfe' | 'kfe-turkiye' (bölge endeksi yok) | 'csv'
  final String kaynak;
  final String? veriTarihi;

  /// Fiyat örnek tahminden mi geliyor (data/fiyatlar.csv'de kaynak = ornek-tahmin)
  final bool tahmini;

  /// Gerçek emsal kaydı sayısı, tip başına: {'konut': 4, 'arsa': 1, 'tarla': 0}
  final Map<String, int> emsal;

  const District({
    required this.name,
    required this.konut,
    required this.arsa,
    required this.tarla,
    required this.trend,
    required this.kiraGetirisi,
    this.bolge,
    this.trendKaynagi = 'csv',
    this.kaynak = 'belirtilmemiş',
    this.veriTarihi,
    this.tahmini = false,
    this.emsal = const {},
  });

  double metric(String key) => switch (key) {
        'konut' => konut,
        'arsa' => arsa,
        'tarla' => tarla,
        _ => trend,
      };

  factory District.fromJson(Map<String, dynamic> j) => District(
        name: (j['ilce'] ?? j['name']) as String,
        konut: (j['konut'] as num).toDouble(),
        arsa: (j['arsa'] as num).toDouble(),
        tarla: (j['tarla'] as num).toDouble(),
        trend: (j['trend'] as num).toDouble(),
        kiraGetirisi: (j['kiraGetirisi'] as num).toDouble(),
        bolge: j['bolge'] as String?,
        trendKaynagi: (j['trendKaynagi'] as String?) ?? 'csv',
        kaynak: (j['kaynak'] as String?) ?? 'belirtilmemiş',
        veriTarihi: j['veriTarihi'] as String?,
        tahmini: (j['tahmini'] as bool?) ?? false,
        emsal: {
          for (final e in ((j['emsal'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt(),
        },
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'konut': konut,
        'arsa': arsa,
        'tarla': tarla,
        'trend': trend,
        'kiraGetirisi': kiraGetirisi,
        'bolge': bolge,
        'trendKaynagi': trendKaynagi,
        'kaynak': kaynak,
        'veriTarihi': veriTarihi,
        if (tahmini) 'tahmini': true,
        if (emsal.isNotEmpty) 'emsal': emsal,
      };
}

class Province {
  final String name;
  final List<District> districts;
  const Province(this.name, this.districts);

  double average(String key) =>
      districts.fold<double>(0, (s, d) => s + d.metric(key)) / districts.length;
}

class MarketData {
  final String olusturulma;
  final String? kfeKaynak;
  final String? kfeSonDonem;
  final KfeSeries? turkiye;
  final Map<String, KfeSeries> bolgeler;
  final List<Province> provinces;

  MarketData({
    required this.olusturulma,
    this.kfeKaynak,
    this.kfeSonDonem,
    this.turkiye,
    required this.bolgeler,
    required this.provinces,
  });

  factory MarketData.fromJson(Map<String, dynamic> j) {
    final fiyatlar = (j['fiyatlar'] as List).cast<Map<String, dynamic>>();
    if (fiyatlar.isEmpty) throw const FormatException('fiyatlar boş');
    final byIl = <String, List<District>>{};
    for (final f in fiyatlar) {
      byIl.putIfAbsent(f['il'] as String, () => []).add(District.fromJson(f));
    }
    final kfe = j['kfe'] as Map<String, dynamic>?;
    return MarketData(
      olusturulma: j['olusturulma'] as String,
      kfeKaynak: kfe?['kaynak'] as String?,
      kfeSonDonem: kfe?['sonDonem'] as String?,
      turkiye: kfe?['turkiye'] == null ? null : KfeSeries.fromJson(kfe!['turkiye'] as Map<String, dynamic>),
      bolgeler: {
        for (final e in ((kfe?['bolgeler'] as Map<String, dynamic>?) ?? {}).entries)
          e.key: KfeSeries.fromJson(e.value as Map<String, dynamic>),
      },
      provinces: [for (final e in byIl.entries) Province(e.key, e.value)],
    );
  }

  List<District> get allDistricts => [for (final p in provinces) ...p.districts];

  Province? province(String il) {
    for (final p in provinces) {
      if (p.name == il) return p;
    }
    return null;
  }

  District? findDistrict(String il, String ilce) {
    for (final d in province(il)?.districts ?? const <District>[]) {
      if (d.name == ilce) return d;
    }
    return null;
  }

  double nationalAverage(String key) {
    final all = allDistricts;
    return all.fold<double>(0, (s, d) => s + d.metric(key)) / all.length;
  }

  KfeSeries? regionKfe(String? bolge) => bolge == null ? null : bolgeler[bolge];

  /// Bugünkü değeri [current] olan fiyatın son yıllardaki karşılığı.
  /// KFE varsa gerçek bölge endeksi, yoksa yıllık trendden türetilmiş tahmin.
  ({List<YearValue> data, String kaynak}) priceHistory(double current, String? bolge, double trend, {int years = 6}) {
    final kfe = regionKfe(bolge);
    if (kfe != null && kfe.yearly.length >= 2) {
      final last = kfe.yearly.last.deger;
      final slice = kfe.yearly.length > years ? kfe.yearly.sublist(kfe.yearly.length - years) : kfe.yearly;
      return (data: [for (final y in slice) YearValue(y.yil, current * y.deger / last)], kaynak: 'kfe');
    }
    final now = DateTime.now().year;
    const back = [1.0, 1.45, 1.9, 1.3, 0.9, 0.8];
    final data = <YearValue>[YearValue(now, current)];
    var v = current;
    for (var k = 0; k < years - 1; k++) {
      v = v / (1 + trend * back[k] / 100);
      data.insert(0, YearValue(now - k - 1, v));
    }
    return (data: data, kaynak: 'tahmin');
  }

  ({String? kfe, String fiyat, bool ornek, String tarih}) sourceSummary() {
    final hepsi = allDistricts.toList();
    final emsalli = hepsi.where((d) => d.emsal.isNotEmpty).length;
    final tahmini = hepsi.where((d) => d.tahmini && d.emsal.isEmpty).length;
    final ornek = emsalli == 0 && tahmini == hepsi.length;
    return (
      kfe: kfeSonDonem == null ? null : 'TCMB Konut Fiyat Endeksi · $kfeSonDonem',
      fiyat: ornek
          ? 'Örnek tahmini fiyatlar (doğrulanmamış)'
          : '$emsalli ilçede gerçek emsal kaydı, $tahmini ilçe hâlâ tahmini',
      ornek: ornek,
      tarih: olusturulma.substring(0, 10),
    );
  }

  static Future<MarketData> loadBundled() async => parse(await rootBundle.loadString('assets/market.json'));

  /// JSON ayrı bir iş parçacığında çözülür; açılış ekranı ve arayüz takılmaz.
  static Future<MarketData> parse(String raw) => compute(_coz, raw);

  static MarketData _coz(String raw) => MarketData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// Uygulama genelinde paylaşılan veri; uzaktan güncellenince dinleyiciler yeniden çizilir.
class MarketStore extends ChangeNotifier {
  MarketData _data;
  MarketStore(this._data);

  MarketData get data => _data;

  void replace(MarketData d) {
    _data = d;
    notifyListeners();
  }
}
