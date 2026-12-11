import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart' show BuildContext, Offset, RenderBox;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../engine/valuation.dart';
import '../util/format.dart';

const _lacivert = PdfColor.fromInt(0xFF0B2545);
const _yesil = PdfColor.fromInt(0xFF0F9D7A);
const _gri = PdfColor.fromInt(0xFF5B6B7C);
const _cizgi = PdfColor.fromInt(0xFFDDE3EA);
const _zemin = PdfColor.fromInt(0xFFF3F6F9);

/// Analiz raporunun PDF hâli (A4). Yazı tipi uygulamayla gelir; Türkçe harfler ve ₺ doğru çıkar.
Future<List<int>> raporPdf(ValuationResult r) async {
  final normal = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  final kalin = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
  final i = r.input;
  final konum = [i.mahalle, i.ilce, i.il].where((s) => s != null && s.isNotEmpty).join(', ');
  final fark = r.birimFiyat / r.bolgeBirimFiyat;

  final doc = pw.Document(
    title: '${propertyLabels[i.type]} değer analizi — $konum',
    author: 'Değerim',
    theme: pw.ThemeData.withFont(base: normal, bold: kalin),
  );

  pw.Widget baslik(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
        child: pw.Text(t, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _lacivert)),
      );

  pw.Widget tablo(List<List<String>> satirlar, {List<String>? basliklar, bool sagHizali = true}) => pw.TableHelper.fromTextArray(
        headers: basliklar,
        headerCount: basliklar == null ? 0 : 1,
        data: satirlar,
        headerAlignments: {0: pw.Alignment.centerLeft},
        border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _cizgi, width: 0.5)),
        headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _gri),
        headerDecoration: const pw.BoxDecoration(color: _zemin),
        cellStyle: const pw.TextStyle(fontSize: 10),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        cellAlignments: {for (var k = 1; k < 4; k++) k: sagHizali ? pw.Alignment.centerRight : pw.Alignment.centerLeft},
        cellAlignment: pw.Alignment.centerLeft,
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
    footer: (ctx) => pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 8),
      child: pw.Text('Değerim · ${ctx.pageNumber}/${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: _gri)),
    ),
    build: (ctx) => [
      pw.Container(
        padding: const pw.EdgeInsets.all(18),
        decoration: const pw.BoxDecoration(color: _lacivert, borderRadius: pw.BorderRadius.all(pw.Radius.circular(10))),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text('DEĞERİM · ${propertyLabels[i.type]!.toUpperCase()} DEĞER ANALİZİ',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white, letterSpacing: 1)),
            pw.Text(tarih(r.createdAt), style: const pw.TextStyle(fontSize: 9, color: PdfColor.fromInt(0xFF9FB3C8))),
          ]),
          pw.SizedBox(height: 10),
          pw.Text(konum, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
          if ((i.ada ?? '').isNotEmpty && (i.parsel ?? '').isNotEmpty)
            pw.Text('Ada ${i.ada} / Parsel ${i.parsel}', style: const pw.TextStyle(fontSize: 10, color: PdfColor.fromInt(0xFF9FB3C8))),
          pw.SizedBox(height: 12),
          pw.Text('Tahmini piyasa değeri', style: const pw.TextStyle(fontSize: 10, color: PdfColor.fromInt(0xFF9FB3C8))),
          pw.Text(tl(r.deger), style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
          pw.Text('Aralık ${tl(r.altSinir)} – ${tl(r.ustSinir)}  ·  Güven %${r.guven}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColor.fromInt(0xFFC9F2E6))),
        ]),
      ),
      baslik('Özet'),
      tablo([
        ['Alan', '${sayi(i.alan)} m²${i.type == PropertyType.tarla ? ' (${donum(i.alan)} dönüm)' : ''}'],
        ['Birim fiyat', '${sayi(r.birimFiyat)} ₺/m²'],
        ['Bölge ortalaması', '${sayi(r.bolgeBirimFiyat)} ₺/m²'],
        ['Bölgeye göre', '${yuzde(fark)} (${fark >= 1 ? 'ortalamanın üstünde' : 'ortalamanın altında'})'],
        ['Yıllık bölge artışı', '%${sayi(r.district.trend, 1)}'],
        ['Yatırım skoru', '${r.yatirimSkoru} / 100'],
        if (i.isKonut && r.aylikKira != null) ...[
          ['Tahmini aylık kira', tl(r.aylikKira!)],
          ['Amortisman', '${sayi(r.amortisman!, 1)} yıl'],
        ],
      ]),
      baslik('Ne kadara satarsınız?'),
      tablo(
        basliklar: ['Senaryo', 'Süre', 'Fiyat'],
        [for (final sc in satisSenaryolari(r)) [sc.baslik, sc.sure, tl(sc.fiyat)]],
      ),
      if (r.factors.any((f) => (f.multiplier - 1).abs() > 0.004)) ...[
        baslik('Değeri etkileyen faktörler'),
        tablo([
          for (final f in r.factors.where((f) => (f.multiplier - 1).abs() > 0.004)) [f.label, yuzde(f.multiplier)],
        ]),
      ],
      baslik('Değer tahmini'),
      tablo(
        basliklar: ['Yıl', 'Tahmini değer'],
        [for (final p in r.projeksiyon) ['${p.yil}', tl(p.deger)]],
      ),
      pw.SizedBox(height: 18),
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: const pw.BoxDecoration(
          color: _zemin,
          border: pw.Border(left: pw.BorderSide(color: _yesil, width: 3)),
        ),
        child: pw.Text(
          'Fiyat kaynağı: ${r.district.kaynak != 'ornek-tahmin' ? r.district.kaynak : 'örnek tahmini veri'}'
          '${r.district.veriTarihi != null ? ' (${r.district.veriTarihi})' : ''}. '
          'Bu rapor bölgesel veriye dayalı bir tahmindir ve bilgilendirme amaçlıdır; resmi ekspertiz '
          '(SPK lisanslı değerleme) yerine geçmez. Kesin değer için yerinde inceleme yapan lisanslı bir '
          'değerleme uzmanına başvurun.',
          style: const pw.TextStyle(fontSize: 8.5, color: _gri, lineSpacing: 2),
        ),
      ),
    ],
  ));
  return doc.save();
}

/// Dosya adı: Türkçe harfler sadeleştirilir, ör. "degerim-kartal-istanbul-2026-12-11.pdf".
String raporDosyaAdi(ValuationResult r) {
  const harf = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'İ': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'Ç': 'c', 'Ğ': 'g', 'Ö': 'o', 'Ş': 's', 'Ü': 'u'};
  final parca = [r.input.ilce, r.input.il]
      .whereType<String>()
      .map((s) => s.split('').map((c) => harf[c] ?? c).join().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-'))
      .where((s) => s.isNotEmpty);
  final t = r.createdAt;
  final gun = '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  return '${['degerim', ...parca, gun].join('-').replaceAll(RegExp('-+'), '-')}.pdf';
}

/// PDF'i oluşturup telefonun paylaş menüsünü açar (WhatsApp, e-posta, Dosyalar'a kaydet…).
Future<void> raporuPaylas(BuildContext context, ValuationResult r) async {
  final kutu = context.findRenderObject() as RenderBox?;
  final veri = await raporPdf(r);
  final ad = raporDosyaAdi(r);
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(Uint8List.fromList(veri), mimeType: 'application/pdf', name: ad)],
    fileNameOverrides: [ad],
    subject: '${propertyLabels[r.input.type]} değer analizi',
    // iPad'de paylaş penceresi bu noktaya bağlanır
    sharePositionOrigin: kutu == null ? null : kutu.localToGlobal(Offset.zero) & kutu.size,
  ));
}
