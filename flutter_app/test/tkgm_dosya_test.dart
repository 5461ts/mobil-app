import 'package:degerim/services/tkgm_dosya.dart';
import 'package:flutter_test/flutter_test.dart';

// Konya civarında ~104,3 m × ~99,9 m dikdörtgen (enlem 37,5°)
const _kare = '[[32.78,37.5],[32.7811806,37.5],[32.7811806,37.5009],[32.78,37.5009],[32.78,37.5]]';

void main() {
  test('GeoJSON FeatureCollection — TKGM alan adları, Türkçe sayı biçimi', () {
    final p = tkgmDosyasiniOku('''
{"type":"FeatureCollection","features":[{"type":"Feature",
 "geometry":{"type":"Polygon","coordinates":[$_kare]},
 "properties":{"Il":"KONYA","Ilce":"ÇUMRA","Mahalle":"ALİBEYHÖYÜĞÜ","Ada":"101","ParselNo":"7",
   "Alan":"12.345,67","Nitelik":"Tarla","Mevkii":"Kuruçeşme","Pafta":"N29"}}]}''');
    expect(p.il, 'Konya');
    expect(p.ilce, 'Çumra');
    expect(p.mahalle, 'Alibeyhöyüğü');
    expect((p.ada, p.parsel), ('101', '7'));
    expect(p.alan, 12345.67);
    expect(p.alanHesaplandi, isFalse);
    expect(p.tipOnerisi, 'tarla');
    expect(p.araziTipiOnerisi, 'kuru');
    expect(p.enlem, closeTo(37.5004, 0.001));
    expect(p.boylam, closeTo(32.7806, 0.001));
  });

  test('Alan yoksa sınırdan hesaplanır', () {
    final p = tkgmDosyasiniOku('{"type":"Feature","geometry":{"type":"Polygon","coordinates":[$_kare]},'
        '"properties":{"Ada":"5","Parsel":"9","Nitelik":"Arsa"}}');
    expect(p.alanHesaplandi, isTrue);
    expect(p.alan, closeTo(10420, 105)); // 104,3 m × 99,9 m, ±%1
    expect(p.tipOnerisi, 'arsa');
  });

  test('KML — ExtendedData ve description tablosu', () {
    final p = tkgmDosyasiniOku('''<?xml version="1.0" encoding="UTF-8"?>
<kml xmlns="http://www.opengis.net/kml/2.2"><Document><Placemark>
 <name>101/7</name>
 <description><![CDATA[<table><tr><td>İl</td><td>ANKARA</td></tr><tr><td>İlçe</td><td>GÖLBAŞI</td></tr>
   <tr><td>Nitelik</td><td>Zeytinlik</td></tr><tr><td>Alan</td><td>1.250,00</td></tr></table>]]></description>
 <ExtendedData><Data name="Mahalle"><value>İNCEK</value></Data></ExtendedData>
 <Polygon><outerBoundaryIs><LinearRing><coordinates>
  32.78,37.5,0 32.7811806,37.5,0 32.7811806,37.5009,0 32.78,37.5009,0 32.78,37.5,0
 </coordinates></LinearRing></outerBoundaryIs></Polygon>
</Placemark></Document></kml>''');
    expect(p.il, 'Ankara');
    expect(p.ilce, 'Gölbaşı');
    expect(p.mahalle, 'İncek');
    expect((p.ada, p.parsel), ('101', '7'));
    expect(p.alan, 1250);
    expect(p.araziTipiOnerisi, 'zeytinlik');
    expect(p.tipOnerisi, 'tarla');
  });

  test('Sayı biçimleri', () {
    expect(sayiOku('12.345,67'), 12345.67);
    expect(sayiOku('12345.67'), 12345.67);
    expect(sayiOku('1.234'), 1234);
    expect(sayiOku('1,234.5'), 1234.5);
    expect(sayiOku('850 m²'), 850);
  });

  test('Uygun olmayan dosya anlaşılır hata verir', () {
    expect(() => tkgmDosyasiniOku('%PDF-1.4 ...'), throwsA(isA<TkgmDosyaHatasi>()));
    expect(() => tkgmDosyasiniOku('{"type":"FeatureCollection","features":[]}'), throwsA(isA<TkgmDosyaHatasi>()));
  });
}
