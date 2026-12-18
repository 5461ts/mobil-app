import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// Uygulama içi yasal metinler (assets/yasal/*.md). Aynı dosyalardan web sayfaları da üretilir
/// (scripts/yasal-sayfalari-uret.py), böylece uygulama ve web her zaman aynı metni gösterir.
enum YasalMetin {
  gizlilik('Gizlilik politikası', 'assets/yasal/gizlilik.md'),
  kullanim('Kullanım koşulları', 'assets/yasal/kullanim-kosullari.md'),
  hesapSilme('Hesap ve veri silme', 'assets/yasal/hesap-silme.md'),
  kaynaklar('Veri kaynakları ve yöntem', 'assets/yasal/kaynaklar.md');

  final String baslik;
  final String dosya;
  const YasalMetin(this.baslik, this.dosya);

  Future<String> yukle([AssetBundle? bundle]) async =>
      yerTutuculariDoldur(await (bundle ?? rootBundle).loadString(dosya));
}

/// Metindeki {{EPOSTA}} ve {{YAYINCI}} alanlarını config.dart'taki değerlerle doldurur.
String yerTutuculariDoldur(String metin) =>
    metin.replaceAll('{{EPOSTA}}', destekEposta).replaceAll('{{YAYINCI}}', yayinciAdi);

void yasalMetniAc(BuildContext context, YasalMetin m) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => YasalMetinScreen(m)));

/// Kişisel veri toplayan formların altına konan kısa bilgi notu ve gizlilik politikası (KVKK aydınlatma metni) bağlantısı.
class GizlilikNotu extends StatelessWidget {
  final String metin;
  const GizlilikNotu(this.metin, {super.key});

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(metin, style: smallText, textAlign: TextAlign.center),
        TextButton(
          onPressed: () => yasalMetniAc(context, YasalMetin.gizlilik),
          child: const Text('Gizlilik politikası (KVKK aydınlatma metni)', textAlign: TextAlign.center),
        ),
      ]);
}

void hakkindaAc(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen()));

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hakkında', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: ListView(
        padding: sayfaBoslugu(context),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset('assets/ikon.png', width: 56, height: 56),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Değerim', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.text)),
                    SizedBox(height: 2),
                    Text('Arsa ve tarla değer analizi', style: TextStyle(fontSize: 14, color: AppColors.muted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              const Text(
                'Değerim; bölge m² fiyatları ve girdiğiniz özelliklerle tahmini piyasa değeri hesaplar. '
                'Fiyatlar, mevcut olduğunda TCMB Konut Fiyat Endeksi ve gerçek emsal kayıtlarıyla güncellenir. '
                'Sonuçlar bilgilendirme amaçlıdır; SPK lisanslı değerleme raporu yerine geçmez.',
                style: TextStyle(fontSize: 13, color: AppColors.text, height: 1.4),
              ),
            ]),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              _Satir(Icons.privacy_tip_outlined, YasalMetin.gizlilik.baslik,
                  () => yasalMetniAc(context, YasalMetin.gizlilik)),
              _Satir(Icons.description_outlined, YasalMetin.kullanim.baslik,
                  () => yasalMetniAc(context, YasalMetin.kullanim)),
              _Satir(Icons.delete_outline, YasalMetin.hesapSilme.baslik,
                  () => yasalMetniAc(context, YasalMetin.hesapSilme)),
              _Satir(Icons.insights_outlined, YasalMetin.kaynaklar.baslik,
                  () => yasalMetniAc(context, YasalMetin.kaynaklar)),
              _Satir(
                Icons.code,
                'Açık kaynak lisansları',
                () => showLicensePage(
                  context: context,
                  applicationName: 'Değerim',
                  applicationIcon: Padding(
                    padding: const EdgeInsets.all(12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset('assets/ikon.png', width: 48, height: 48),
                    ),
                  ),
                ),
                son: true,
              ),
            ]),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: _Satir(
              Icons.mail_outline,
              'Destek: $destekEposta',
              () async {
                await Clipboard.setData(const ClipboardData(text: destekEposta));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('E-posta adresi panoya kopyalandı'),
                    duration: Duration(milliseconds: 1500),
                  ));
                }
              },
              son: true,
              ikonSag: Icons.copy,
            ),
          ),
        ],
      ),
    );
  }
}

class _Satir extends StatelessWidget {
  final IconData ikon;
  final String baslik;
  final VoidCallback onTap;
  final bool son;
  final IconData ikonSag;
  const _Satir(this.ikon, this.baslik, this.onTap, {this.son = false, this.ikonSag = Icons.chevron_right});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: son
              ? null
              : const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border, width: 0.5))),
          child: Row(children: [
            Icon(ikon, size: 22, color: AppColors.primary),
            const SizedBox(width: 14),
            Expanded(child: Text(baslik, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            Icon(ikonSag, size: 20, color: AppColors.muted),
          ]),
        ),
      );
}

/// Basit Markdown görüntüleyici: "# başlık", "## alt başlık", "- madde", paragraflar ve **kalın** yazı.
class YasalMetinScreen extends StatelessWidget {
  final YasalMetin metin;
  const YasalMetinScreen(this.metin, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(metin.baslik, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        body: FutureBuilder<String>(
          future: metin.yukle(DefaultAssetBundle.of(context)),
          builder: (context, snap) {
            if (snap.hasError) {
              return const Center(child: Text('Metin yüklenemedi.', style: TextStyle(color: AppColors.muted)));
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return SelectionArea(
              child: ListView(
                padding: sayfaBoslugu(context, yatay: 20, ust: 8, alt: 32),
                children: markdownBloklari(snap.data!),
              ),
            );
          },
        ),
      );
}

List<Widget> markdownBloklari(String md) {
  const govde = TextStyle(fontSize: 14, height: 1.5, color: AppColors.text);
  final out = <Widget>[];
  final paragraf = <String>[];

  void paragrafiBitir() {
    if (paragraf.isEmpty) return;
    out.add(Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text.rich(TextSpan(style: govde, children: kalinYazi(paragraf.join(' ')))),
    ));
    paragraf.clear();
  }

  for (final ham in md.split('\n')) {
    final satir = ham.trimRight();
    if (satir.trim().isEmpty) {
      paragrafiBitir();
    } else if (satir.startsWith('# ')) {
      paragrafiBitir();
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: Text(satir.substring(2),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.25)),
      ));
    } else if (satir.startsWith('## ')) {
      paragrafiBitir();
      out.add(Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Text(satir.substring(3),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text)),
      ));
    } else if (satir.startsWith('- ')) {
      paragrafiBitir();
      out.add(Padding(
        padding: const EdgeInsets.only(bottom: 6, left: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 8, right: 10),
            child: CircleAvatar(radius: 2.5, backgroundColor: AppColors.primary),
          ),
          Expanded(child: Text.rich(TextSpan(style: govde, children: kalinYazi(satir.substring(2))))),
        ]),
      ));
    } else {
      paragraf.add(satir.trim());
    }
  }
  paragrafiBitir();
  return out;
}

/// "a **b** c" → [a, b(kalın), c]
List<TextSpan> kalinYazi(String s) {
  final parcalar = s.split('**');
  return [
    for (var k = 0; k < parcalar.length; k++)
      if (parcalar[k].isNotEmpty)
        TextSpan(text: parcalar[k], style: k.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null),
  ];
}
