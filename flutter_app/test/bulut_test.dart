import 'dart:convert';
import 'dart:io';

import 'package:degerim/data/market.dart';
import 'package:degerim/engine/valuation.dart';
import 'package:degerim/services/bulut.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bellekte çalışan sahte bulut; gerçek Supabase'deki gibi JSON'a çevirip saklar.
class SahteDepo implements BulutDepo {
  final Map<String, Map<String, dynamic>> satirlar = {};
  bool cevrimdisi = false;
  int yukleme = 0;

  void _ag() {
    if (cevrimdisi) throw const SocketException('ağ yok');
  }

  @override
  Future<List<ValuationResult>> hepsi() async {
    _ag();
    return [for (final j in satirlar.values) ValuationResult.fromJson(jsonDecode(jsonEncode(j)) as Map<String, dynamic>)];
  }

  @override
  Future<void> kaydet(ValuationResult r) async {
    _ag();
    yukleme++;
    satirlar[r.id] = r.toJson();
  }

  @override
  Future<void> sil(String id) async {
    _ag();
    satirlar.remove(id);
  }
}

void main() {
  final market = MarketData.fromJson(
    jsonDecode(File('assets/market.json').readAsStringSync()) as Map<String, dynamic>,
  );
  var n = 0;
  ValuationResult rapor(int gun) {
    final i = ValuationInput.defaults(PropertyType.arsa, il: 'Konya', ilce: 'Selçuklu')..alan = 400.0 + n++;
    final r = valuate(i, market)!;
    return ValuationResult.fromJson({...r.toJson(), 'id': 'r$n', 'createdAt': DateTime(2026, 12, gun).millisecondsSinceEpoch});
  }

  test('İlk girişte cihazdaki raporlar buluta yüklenir', () async {
    final depo = SahteDepo();
    final a = rapor(1), b = rapor(2);
    final sonuc = await senkronize(yerel: [a, b], silinenler: {}, depo: depo);
    expect(depo.satirlar.keys, unorderedEquals([a.id, b.id]));
    expect(sonuc.map((r) => r.id), [b.id, a.id]); // en yeni başta
  });

  test('Başka telefondaki raporlar indirilir, aynı rapor iki kez yüklenmez', () async {
    final depo = SahteDepo();
    final eskiTelefon = rapor(3), ortak = rapor(4), yeniTelefon = rapor(5);
    await depo.kaydet(eskiTelefon);
    await depo.kaydet(ortak);
    depo.yukleme = 0;

    final sonuc = await senkronize(yerel: [ortak, yeniTelefon], silinenler: {}, depo: depo);
    expect(sonuc.map((r) => r.id), [yeniTelefon.id, ortak.id, eskiTelefon.id]);
    expect(depo.yukleme, 1); // yalnızca yeni telefondaki
    expect(sonuc.first.deger, yeniTelefon.deger); // JSON gidiş-dönüşünde değer bozulmaz
  });

  test('Çevrimdışıyken silinen rapor buluttan da silinir, geri gelmez', () async {
    final depo = SahteDepo();
    final a = rapor(6), b = rapor(7);
    await depo.kaydet(a);
    await depo.kaydet(b);

    final sonuc = await senkronize(yerel: [b], silinenler: {a.id}, depo: depo);
    expect(sonuc.map((r) => r.id), [b.id]);
    expect(depo.satirlar.containsKey(a.id), isFalse);
  });

  test('Ağ yoksa hata fırlatır, yerel liste bozulmaz (çağıran tekrar dener)', () async {
    final depo = SahteDepo()..cevrimdisi = true;
    final yerel = [rapor(8)];
    await expectLater(senkronize(yerel: yerel, silinenler: {}, depo: depo), throwsA(isA<SocketException>()));
    expect(yerel, hasLength(1));
  });

  test('Hesap ayarı yoksa bulut özellikleri kapalı', () {
    expect(Hesap.acik, isFalse);
    expect(Hesap.girisYapildi, isFalse);
    expect(Hesap.depo, isNull);
  });
}
