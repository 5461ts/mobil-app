import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../engine/valuation.dart';
import '../services/abonelik.dart';
import '../services/bulut.dart';
import '../services/rapor_pdf.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/charts.dart';
import '../widgets/rapor_kartlari.dart';
import '../widgets/ui.dart';
import 'emsal_screen.dart';
import 'premium_screen.dart';

class ResultScreen extends StatelessWidget {
  final ValuationResult result;
  final ValueChanged<PropertyType> onNew;
  const ResultScreen({super.key, required this.result, required this.onNew});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final r = result;
    final i = r.input;
    final saved = app.isSaved(r);
    final fark = r.birimFiyat / r.bolgeBirimFiyat;
    final konum = [i.mahalle, i.ilce, i.il].where((s) => s != null && s.isNotEmpty).join(', ');
    final tColor = typeColors[i.type]!;

    return Scaffold(
      appBar: AppBar(title: const Text('Analiz Raporu', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: ListView(
        padding: sayfaBoslugu(context),
        children: [
          // Başlık kartı
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              gradient: AppGradients.navyHero,
              borderRadius: BorderRadius.circular(26),
              boxShadow: AppShadows.navyHero,
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned(
                  right: -34,
                  top: -34,
                  child: Container(
                    width: 144,
                    height: 144,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tColor.withValues(alpha: 0.16),
                    ),
                  ),
                ),
                Positioned(
                  left: -24,
                  bottom: -44,
                  child: Container(
                    width: 108,
                    height: 108,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary.withValues(alpha: 0.18),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Dar ekranda / büyük yazıda tarih etiketin altına iner
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              color: tColor,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(propertyLabels[i.type]!,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                          ),
                          Text(tarih(r.createdAt), style: const TextStyle(color: Color(0xFF9FB3C8), fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        konum,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      if ((i.ada ?? '').isNotEmpty && (i.parsel ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('Ada ${i.ada} / Parsel ${i.parsel}',
                              style: const TextStyle(color: Color(0xFF9FB3C8), fontSize: 13)),
                        ),
                      const SizedBox(height: 18),
                      const Text(
                        'Tahmini piyasa değeri',
                        style: TextStyle(color: Color(0xFFA8BDD2), fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          tl(r.deger),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                        ),
                        child: Text(
                          '${tlKisa(r.altSinir)} – ${tlKisa(r.ustSinir)}  ·  Güven %${r.guven}',
                          style: const TextStyle(color: Color(0xFFD5F7EC), fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          _VeriNotu(r),

          _Senaryolar(satisSenaryolari(r)),

          AppCard(
            child: Column(children: [
              StatRow([
                Stat(label: 'Birim fiyat', value: '${sayi(r.birimFiyat)} ₺/m²', sub: 'Bölge: ${sayi(r.bolgeBirimFiyat)} ₺/m²'),
                Stat(
                  label: 'Bölgeye göre',
                  value: yuzde(fark),
                  sub: fark >= 1 ? 'ortalamanın üstünde' : 'ortalamanın altında',
                  subColor: fark >= 1 ? AppColors.success : AppColors.danger,
                ),
              ]),
              const SizedBox(height: 10),
              StatRow([
                Stat(
                    label: 'Alan',
                    value: '${sayi(i.alan)} m²',
                    sub: i.type == PropertyType.tarla
                        ? '${donum(i.alan)} dönüm'
                        : (i.netAlan ?? 0) > 0
                            ? 'brüt · net ${sayi(i.netAlan!)} m²'
                            : null),
                Stat(
                  label: 'Yıllık bölge artışı',
                  value: '%${sayi(r.district.trend, 1)}',
                  sub: switch (r.district.trendKaynagi) {
                    'kfe' => 'TCMB KFE, 12 ay',
                    'kfe-turkiye' => 'TCMB KFE (Türkiye), 12 ay',
                    _ => 'son 12 ay (tahmini)',
                  },
                  subColor: AppColors.success,
                ),
              ]),
              RangeBar(
                  low: r.altSinir, mid: r.deger, high: r.ustSinir, avg: r.bolgeBirimFiyat * i.alan, format: tlKisa),
            ]),
          ),

          CevreAnaliziKarti(girdi: i),

          BolgeKarsilastirmaKarti(sonuc: r, piyasa: app.data),

          if (i.isKonut && r.aylikKira != null)
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SectionTitle('Kira ve amortisman'),
                StatRow([
                  Stat(label: 'Tahmini aylık kira', value: tl(r.aylikKira!)),
                  Stat(
                    label: 'Amortisman',
                    value: '${sayi(r.amortisman!, 1)} yıl',
                    sub: 'Brüt getiri %${sayi(r.district.kiraGetirisi, 1)}',
                  ),
                ]),
              ]),
            ),

          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionTitle('Değeri etkileyen faktörler'),
              for (final f in r.factors.where((f) => (f.multiplier - 1).abs() > 0.004)) _FactorRow(f),
              if (i.type == PropertyType.mustakil && (i.bahceAlani ?? 0) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Değere ayrıca ${sayi(i.bahceAlani!)} m² bahçe / arsa payı eklendi.', style: smallText),
                ),
            ]),
          ),

          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionTitle('Birim fiyat geçmişi ve tahmin'),
              ColumnChart(
                data: [
                  for (final g in r.gecmis) (kisaYil(g.yil), g.deger),
                  for (final p in r.projeksiyon) (kisaYil(p.yil), r.birimFiyat * p.deger / r.deger),
                ],
                format: kisaBin,
                forecastFrom: r.gecmis.length,
                color: tColor,
              ),
              const SizedBox(height: 8),
              Text(
                '${r.gecmisKaynagi == 'kfe' ? 'Geçmiş yıllar TCMB Konut Fiyat Endeksi (${r.district.bolge}) ile hesaplandı. ' : 'Geçmiş yıllar bölge trendinden türetilmiş tahmindir. '}'
                'Kesikli sütunlar senaryo tahminidir (₺/m²).',
                style: smallText,
              ),
              const SizedBox(height: 12),
              StatRow([
                for (final p in r.projeksiyon) Stat(compact: true, label: '${p.yil}', value: tlKisa(p.deger)),
              ]),
            ]),
          ),

          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionTitle('Yatırım değerlendirmesi'),
              ScoreMeter(value: r.yatirimSkoru, label: 'Yatırım skoru'),
              const SizedBox(height: 10),
              Text(
                'Skor; bölgenin son 12 aylık fiyat artışı, ${i.isKonut ? 'kira getirisi' : 'arazi likiditesi'} ve '
                'tahmini değerin bölge ortalamasına göre konumuyla hesaplanır.',
                style: smallText,
              ),
            ]),
          ),

          if (!saved)
            AppButton('Analizi Kaydet', onPressed: () {
              app.save(r);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Portföye kaydedildi'), duration: Duration(milliseconds: 1500)));
            })
          else
            AppButton('Kayıttan Sil', kind: ButtonKind.danger, onPressed: () {
              app.remove(r);
              Navigator.of(context).pop();
            }),
          const SizedBox(height: 10),
          ValueListenableBuilder(
            valueListenable: Abonelik.bilgi,
            builder: (context, _, _) {
              final kilit = Abonelik.yararlanir ? '' : '  🔒';
              return Column(children: [
                Builder(
                  // iPad'de paylaş penceresi bu düğmeye bağlanır
                  builder: (btn) => AppButton('PDF Olarak Paylaş$kilit', onPressed: () async {
                    if (!await _premiumMu(context, 'PDF rapor')) return;
                    try {
                      if (btn.mounted) await raporuPaylas(btn, r);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('PDF oluşturulamadı. Tekrar deneyin.'), backgroundColor: AppColors.danger));
                      }
                    }
                  }),
                ),
                const SizedBox(height: 10),
                AppButton('Özeti Kopyala$kilit', kind: ButtonKind.outline, onPressed: () async {
                  if (!await _premiumMu(context, 'Rapor özetini kopyalama')) return;
                  await Clipboard.setData(ClipboardData(text: _summary(r, konum)));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rapor özeti panoya kopyalandı'), duration: Duration(milliseconds: 1500)));
                  }
                }),
              ]);
            },
          ),
          const SizedBox(height: 10),
          AppButton('Yeni Analiz', kind: ButtonKind.outline, onPressed: () => onNew(i.type)),
          if (i.type == PropertyType.arsa || i.type == PropertyType.tarla) ...[
            const SizedBox(height: 12),
            RayicKarti(il: i.il, ilce: i.ilce),
          ],
          if (Hesap.acik && (i.type == PropertyType.arsa || i.type == PropertyType.tarla)) ...[
            const SizedBox(height: 12),
            _EmsalDavet(onTap: () => emsalBildirAc(context, il: i.il, ilce: i.ilce, tip: i.type.name)),
          ],
          const SizedBox(height: 16),
          Text(
            'Fiyat kaynağı: ${r.district.kaynak != 'ornek-tahmin' ? r.district.kaynak : 'örnek tahmini veri'}'
            '${r.district.veriTarihi != null ? ' (${r.district.veriTarihi})' : ''}. '
            'Bu rapor bilgilendirme amaçlıdır. Kesin değer için yerinde inceleme yapan lisanslı bir değerleme uzmanına başvurun.',
            textAlign: TextAlign.center,
            style: smallText,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  /// Premium özelliğe dokununca: Premium ise true, değilse Premium ekranını açar.
  Future<bool> _premiumMu(BuildContext context, String ozellik) async {
    if (Abonelik.yararlanir) return true;
    return premiumAc(context, neden: '$ozellik Premium üyelere özeldir.');
  }

  String _summary(ValuationResult r, String konum) {
    final i = r.input;
    return [
      '${propertyLabels[i.type]} değer analizi — $konum',
      'Alan: ${sayi(i.alan)} m²${i.type == PropertyType.tarla ? ' (${donum(i.alan)} dönüm)' : ''}',
      'Tahmini değer: ${tl(r.deger)}',
      'Aralık: ${tl(r.altSinir)} – ${tl(r.ustSinir)}',
      'Birim fiyat: ${tl(r.birimFiyat)}/m²',
      'Güven: %${r.guven}',
      '',
      for (final sc in satisSenaryolari(r)) '${sc.baslik} (${sc.sure}): ${tl(sc.fiyat)}',
    ].join('\n');
  }
}

class _FactorRow extends StatelessWidget {
  final Factor f;
  const _FactorRow(this.f);

  @override
  Widget build(BuildContext context) {
    final up = f.multiplier >= 1;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border, width: 0.5))),
      child: Row(children: [
        Expanded(child: Text(f.label, style: const TextStyle(fontSize: 14))),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: up ? AppColors.successSoft : AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(yuzde(f.multiplier),
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: up ? AppColors.success : AppColors.danger)),
        ),
      ]),
    );
  }
}

const _senaryoRenk = {
  SenaryoTip.hizli: AppColors.accent,
  SenaryoTip.piyasa: AppColors.primary,
  SenaryoTip.bekle: Color(0xFF2563EB),
};
const _senaryoIkon = {
  SenaryoTip.hizli: Icons.bolt,
  SenaryoTip.piyasa: Icons.handshake_outlined,
  SenaryoTip.bekle: Icons.hourglass_bottom,
};

class _Senaryolar extends StatelessWidget {
  final List<SatisSenaryosu> list;
  const _Senaryolar(this.list);

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('Ne kadara satarsınız?'),
          for (final sc in list) _SenaryoSatir(sc),
          const Text('Süreler ve fiyatlar bölge verisine dayalı tahmindir.', style: smallText),
        ]),
      );
}

class _SenaryoSatir extends StatelessWidget {
  final SatisSenaryosu sc;
  const _SenaryoSatir(this.sc);

  @override
  Widget build(BuildContext context) {
    final renk = _senaryoRenk[sc.tip]!;
    final fark = sc.tip == SenaryoTip.piyasa ? 'tahmini değer' : yuzde(sc.oran);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: renk.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: renk, width: 4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(_senaryoIkon[sc.tip], size: 18, color: renk),
          const SizedBox(width: 6),
          Expanded(
            child: Text(sc.baslik, style: TextStyle(fontWeight: FontWeight.w700, color: renk, fontSize: 14)),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
              child: Text(sc.sure,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(tl(sc.fiyat),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.text)),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(fark, style: const TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(sc.aciklama, style: smallText),
      ]),
    );
  }
}

/// Fiyatın gerçek emsale mi tahmine mi dayandığını açıkça söyler.
class _VeriNotu extends StatelessWidget {
  final ValuationResult r;
  const _VeriNotu(this.r);

  @override
  Widget build(BuildContext context) {
    final n = emsalSayisi(r.district, r.input.type);
    final tahmini = fiyatTahmini(r.district, r.input.type);
    if (!tahmini && n == 0) return const SizedBox.shrink();
    final (renk, ikon, metin) = tahmini
        ? (
            AppColors.danger,
            Icons.info_outline,
            '${r.input.ilce} için henüz gerçek satış verisi yok. m² fiyatı bölge ortalamalarından '
                'tahmin edildi; gerçek değer bu raporun aralığının dışında olabilir.',
          )
        : n < 3
            ? (
                const Color(0xFFB7791F),
                Icons.info_outline,
                '${r.input.ilce} için $n gerçek emsal kaydı var; fiyat bu kayıtlar ile tahmin karıştırılarak hesaplandı.',
              )
            : (
                AppColors.success,
                Icons.verified_outlined,
                '${r.input.ilce} m² fiyatı $n gerçek emsal kaydından hesaplandı.',
              );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: renk.withValues(alpha: 0.08),
        border: Border.all(color: renk.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ikon, color: renk, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(metin, style: TextStyle(color: renk, fontSize: 13, height: 1.35))),
      ]),
    );
  }
}

/// Rapor altındaki "gerçek satış biliyor musunuz?" daveti.
class _EmsalDavet extends StatelessWidget {
  final VoidCallback onTap;
  const _EmsalDavet({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: const Padding(
            padding: EdgeInsets.all(14),
            child: Row(children: [
              Icon(Icons.campaign_outlined, color: AppColors.primary),
              SizedBox(width: 12),
              Expanded(
                child: Text('Bu bölgede gerçek bir satış biliyor musunuz? Bildirin, fiyatlar daha doğru olsun.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text)),
              ),
              Icon(Icons.chevron_right, color: AppColors.primary),
            ]),
          ),
        ),
      );
}

/// e-Devlet'te ilçe belediyesinin "Arsa Metrekare Birim Değeri Sorgulama" hizmetini arar.
/// Rayiç değer cadde/sokak bazında belirlendiği için uygulama tek bir rakam göstermez; kullanıcı resmî sayfada sorgular.
Uri rayicSorguAdresi(String il, String ilce) {
  final yer = (ilce.isEmpty || ilce == 'Merkez') ? il : ilce;
  return Uri.https('www.turkiye.gov.tr', '/arama', {'aranan': '$yer arsa'});
}

/// Rapor altındaki "resmî taban değer" kartı.
class RayicKarti extends StatelessWidget {
  final String il;
  final String ilce;
  const RayicKarti({super.key, required this.il, required this.ilce});

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => launchUrl(rayicSorguAdresi(il, ilce), mode: LaunchMode.externalApplication),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Icon(Icons.account_balance_outlined, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Resmî taban değer (belediye rayici)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text)),
                  const SizedBox(height: 4),
                  Text(
                    '${ilce.isEmpty || ilce == 'Merkez' ? il : ilce} belediyesinin emlak vergisi için belirlediği arsa m² değerini '
                    "e-Devlet'te sorgulayın. Cadde/sokak bazında belirlenir (2026–2029) ve genelde piyasa fiyatının epey altındadır.",
                    style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.35),
                  ),
                ]),
              ),
              const Icon(Icons.open_in_new, size: 18, color: AppColors.primary),
            ]),
          ),
        ),
      );
}
