import 'package:material_ui/material_ui.dart';

import '../data/market.dart';
import '../engine/karsilastirma.dart';
import '../engine/valuation.dart';
import '../screens/harita_screen.dart' show ParselOnizleme;
import '../services/cevre.dart';
import '../services/harita.dart' show HaritaHatasi;
import '../services/tkgm_dosya.dart' show jeodezikAlan;
import '../theme.dart';
import '../util/format.dart';
import 'charts.dart';
import 'ui.dart';

String _m2(double v) => '${sayi(v)} ₺/m²';

String _farkYazisi(double yuzde) {
  final abs = yuzde.abs();
  if (abs < 1) return 'aynı seviyede';
  return '%${sayi(abs, abs < 10 ? 1 : 0)} ${yuzde > 0 ? 'pahalı' : 'ucuz'}';
}

/// Parselin m² fiyatını ilçe, il ve Türkiye ortalamasıyla karşılaştırır.
class BolgeKarsilastirmaKarti extends StatelessWidget {
  final ValuationResult sonuc;
  final MarketData piyasa;
  const BolgeKarsilastirmaKarti({super.key, required this.sonuc, required this.piyasa});

  @override
  Widget build(BuildContext context) {
    final k = bolgeKarsilastir(sonuc, piyasa);
    if (k == null) return const SizedBox.shrink();
    final tip = propertyLabels[sonuc.input.type]!.toLowerCase();
    final f = BolgeKarsilastirmasi.fark;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Bölge karşılaştırması'),
          BarList(
            highlight: 'Bu parsel',
            format: _m2,
            data: [
              ('Bu parsel', k.parsel, null),
              ('${k.ilce} ortalaması', k.ilceFiyati, null),
              ('${k.il} ortalaması', k.ilOrtalamasi, null),
              ('Türkiye ortalaması', k.turkiyeOrtalamasi, null),
            ],
          ),
          Text('₺/m², $tip', style: smallText),
          const SizedBox(height: 12),
          _Madde(
            Icons.compare_arrows,
            'Bu parsel ilçe ortalamasından ${_farkYazisi(f(k.parsel, k.ilceFiyati))}, '
            'il ortalamasından ${_farkYazisi(f(k.parsel, k.ilOrtalamasi))}.',
          ),
          _Madde(
            Icons.leaderboard_outlined,
            '${k.il} ilindeki ${k.ilceSayisi} ilçe içinde ${k.ilce}, $tip fiyatında ${k.sira}. sırada'
            '${k.sira == 1
                ? ' (en pahalı)'
                : k.sira == k.ilceSayisi
                ? ' (en uygun)'
                : ''}.',
          ),
          _Madde(Icons.public, 'Türkiye geneli: ilçelerin yüzde ${k.turkiyeYuzdeligi} kadarı bu ilçeden daha ucuz.'),
          const SizedBox(height: 8),
          StatRow([
            Stat(compact: true, label: '${k.ilce} artış', value: '%${sayi(k.ilceArtis, 1)}', sub: 'yıllık'),
            Stat(compact: true, label: '${k.il} artış', value: '%${sayi(k.ilArtis, 1)}', sub: 'ilçe ort.'),
            Stat(compact: true, label: 'Türkiye', value: '%${sayi(k.turkiyeArtis, 1)}', sub: 'ilçe ort.'),
          ]),
          if (k.enPahali.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('${k.il}: en pahalı ilçeler', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 6),
            BarList(
              highlight: k.ilce,
              color: AppColors.navy,
              format: _m2,
              data: [for (final d in k.enPahali) (d.ad, d.fiyat, null)],
            ),
            Text('${k.il}: en uygun ilçeler', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 6),
            BarList(
              highlight: k.ilce,
              color: AppColors.primary,
              format: _m2,
              data: [for (final d in k.enUcuz) (d.ad, d.fiyat, null)],
            ),
          ],
          if (k.tahmini)
            const Text(
              'Bu bölgede gerçek satış kaydı yok; karşılaştırma örnek tahmini fiyatlara dayanır.',
              style: TextStyle(fontSize: 12, color: AppColors.danger),
            ),
        ],
      ),
    );
  }
}

class _Madde extends StatelessWidget {
  final IconData ikon;
  final String metin;
  const _Madde(this.ikon, this.metin);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(ikon, size: 18, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(metin, style: const TextStyle(fontSize: 14, color: AppColors.text, height: 1.35)),
        ),
      ],
    ),
  );
}

extension CevreTuruGorunum on CevreTuru {
  IconData get ikon => switch (this) {
    CevreTuru.anaYol => Icons.add_road,
    CevreTuru.otoyol => Icons.directions_car_outlined,
    CevreTuru.sehir => Icons.location_city,
    CevreTuru.yerlesim => Icons.holiday_village_outlined,
    CevreTuru.okul => Icons.school_outlined,
    CevreTuru.saglik => Icons.local_hospital_outlined,
    CevreTuru.market => Icons.shopping_cart_outlined,
    CevreTuru.eczane => Icons.medication_outlined,
    CevreTuru.toplu => Icons.directions_bus_outlined,
  };

  Color get renk => switch (this) {
    CevreTuru.anaYol => const Color(0xFF64748B),
    CevreTuru.otoyol => const Color(0xFF334155),
    CevreTuru.sehir => const Color(0xFF7C3AED),
    CevreTuru.yerlesim => const Color(0xFF8B5CF6),
    CevreTuru.okul => const Color(0xFF2563EB),
    CevreTuru.saglik => const Color(0xFFDC2626),
    CevreTuru.market => const Color(0xFF16A34A),
    CevreTuru.eczane => const Color(0xFFDB2777),
    CevreTuru.toplu => const Color(0xFF0891B2),
  };
}

String mesafeYazisi(double m) => m < 1000 ? '${(m / 10).round() * 10} m' : '${sayi(m / 1000, m < 10000 ? 1 : 0)} km';

/// Parselin çevresindeki yerleri (OpenStreetMap) ve konum puanını gösterir.
class CevreAnaliziKarti extends StatefulWidget {
  final ValuationInput girdi;
  const CevreAnaliziKarti({super.key, required this.girdi});

  @override
  State<CevreAnaliziKarti> createState() => _CevreAnaliziKartiState();
}

class _CevreAnaliziKartiState extends State<CevreAnaliziKarti> {
  Future<CevreAnalizi>? _is;

  @override
  void initState() {
    super.initState();
    _baslat();
  }

  void _baslat() {
    final s = widget.girdi.sinir;
    if (s == null || s.length < 3) return;
    final (e, b) = sinirMerkezi(s);
    _is = cevreAnalizi(e, b);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.girdi.sinir;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Konum ve çevre analizi'),
          if (s == null || s.length < 3)
            const Text(
              'Değerle ekranında "Parseli haritada işaretle" ile parseli işaretlerseniz yakındaki ana yol, okul, '
              'hastane, market, toplu taşıma ve yerleşim merkezlerine uzaklık ile konum puanı burada gösterilir.',
              style: smallText,
            )
          else
            FutureBuilder<CevreAnalizi>(
              future: _is,
              builder: (context, snap) {
                final analiz = snap.connectionState == ConnectionState.done ? snap.data : null;
                final harita = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ParselOnizleme(
                      sinir: s,
                      yukseklik: 210,
                      isaretler: [
                        if (analiz != null)
                          for (final t in CevreTuru.values)
                            if (analiz.enYakinlar[t] case final y? when y.mesafe <= t.yakin)
                              (y.enlem, y.boylam, t.renk),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Haritada işaretlenen sınır: ${sayi(jeodezikAlan(s))} m² · ${donum(jeodezikAlan(s))} dönüm',
                      style: smallText,
                    ),
                    const SizedBox(height: 12),
                  ],
                );
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [harita, _durum(snap)]);
              },
            ),
        ],
      ),
    );
  }

  Widget _durum(AsyncSnapshot<CevreAnalizi> snap) {
    if (snap.connectionState != ConnectionState.done) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
            SizedBox(width: 12),
            Expanded(
              child: Text('Parselin çevresi inceleniyor… (yoğun saatlerde 30 saniyeyi bulabilir)', style: smallText),
            ),
          ],
        ),
      );
    }
    if (snap.hasError || !snap.hasData) {
      final e = snap.error;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            e is HaritaHatasi ? e.mesaj : 'Çevre bilgisi alınamadı.',
            style: const TextStyle(color: AppColors.danger, fontSize: 13),
          ),
          const SizedBox(height: 8),
          AppButton('Tekrar dene', kind: ButtonKind.outline, onPressed: () => setState(_baslat)),
        ],
      );
    }
    return _CevreSonucu(analiz: snap.data!, girdi: widget.girdi);
  }
}

class _CevreSonucu extends StatelessWidget {
  final CevreAnalizi analiz;
  final ValuationInput girdi;
  const _CevreSonucu({required this.analiz, required this.girdi});

  @override
  Widget build(BuildContext context) {
    final puan = analiz.puan(girdi.type);
    final yorum = puan >= 70
        ? 'Konumu güçlü: ulaşım ve hizmetlere yakınlık, değerin bölge ortalamasının üstünde kalmasını destekler.'
        : puan >= 45
        ? 'Konumu ortalama: çevre olanakları bölgedeki benzer parsellerle benzer.'
        : 'Konumu zayıf: hizmetlere ve ana yollara uzaklık, değeri bölge ortalamasının altına çekebilir.';
    final turler = [...CevreTuru.values]..sort((a, b) => b.agirlik(girdi.type).compareTo(a.agirlik(girdi.type)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ScoreMeter(value: puan, label: 'Konum puanı'),
        const SizedBox(height: 8),
        Text(yorum, style: const TextStyle(fontSize: 14, color: AppColors.text, height: 1.35)),
        const SizedBox(height: 12),
        for (final t in turler) _CevreSatiri(tur: t, enYakin: analiz.enYakinlar[t]),
        const SizedBox(height: 4),
        const Text(
          'Kaynak: © OpenStreetMap katkıcıları. Mesafeler parselin ortasından kuş uçuşudur; haritada eksik kayıt olabilir. '
          'Konum puanı bilgi amaçlıdır, tahmini değere eklenmez.',
          style: smallText,
        ),
      ],
    );
  }
}

class _CevreSatiri extends StatelessWidget {
  final CevreTuru tur;
  final EnYakin? enYakin;
  const _CevreSatiri({required this.tur, required this.enYakin});

  @override
  Widget build(BuildContext context) {
    final m = enYakin?.mesafe;
    final derece = tur.derece(m);
    final renk = m == null || m > tur.yakin
        ? AppColors.muted
        : (m <= tur.cokYakin ? AppColors.success : AppColors.accent);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: tur.renk.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(tur.ikon, size: 18, color: tur.renk),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tur.ad,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text),
                ),
                if (enYakin?.ad case final ad?)
                  Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: smallText),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  m == null ? '${mesafeYazisi(tur.yaricap)}+' : mesafeYazisi(m),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
                ),
                Text(
                  derece,
                  style: TextStyle(fontSize: 12, color: renk, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
