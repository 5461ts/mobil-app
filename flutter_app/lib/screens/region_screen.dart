import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../config.dart';
import '../data/market.dart';
import '../engine/valuation.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/charts.dart';
import '../widgets/ui.dart';

final _metricLabel = {if (konutAktif) 'konut': 'Konut', 'arsa': 'Arsa', 'tarla': 'Tarla'};
final _metricColor = {
  'konut': typeColors[PropertyType.daire]!,
  'arsa': typeColors[PropertyType.arsa]!,
  'tarla': typeColors[PropertyType.tarla]!,
};

class RegionScreen extends StatefulWidget {
  final String il;
  final ValueChanged<String> onChangeIl;
  const RegionScreen({super.key, required this.il, required this.onChangeIl});

  @override
  State<RegionScreen> createState() => _RegionScreenState();
}

class _RegionScreenState extends State<RegionScreen> {
  String metric = _metricLabel.keys.first;
  String? ilce;

  @override
  void didUpdateWidget(RegionScreen old) {
    super.didUpdateWidget(old);
    if (old.il != widget.il) ilce = null;
  }

  @override
  Widget build(BuildContext context) {
    final m = AppScope.of(context).data;
    final province = m.province(widget.il) ?? m.provinces.first;
    District? selected;
    for (final d in province.districts) {
      if (d.name == ilce) selected = d;
    }

    final sorted = [
      for (final d in province.districts) (d.name, d.metric(metric), '%${sayi(d.trend, 1)}'),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final ranking = [for (final p in m.provinces) (p.name, p.average(metric), null)]
      ..sort((a, b) => b.$2.compareTo(a.$2));

    final trend = province.average('trend');
    final bolge = province.districts.first.bolge;
    final kfe = m.regionKfe(bolge);
    final hist = m.priceHistory(province.average(metric), bolge, trend);
    final label = _metricLabel[metric]!;
    final color = _metricColor[metric]!;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const PageHeader('Bölge Analizi', 'İl ve ilçe bazında m² fiyatları, değişim oranları ve kira getirileri.'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectField(
              title: 'İl seçin',
              value: province.name,
              options: [for (final p in m.provinces) p.name],
              onChanged: widget.onChangeIl,
            ),
            const SizedBox(height: 12),
            ChoiceChips(
              options: [for (final e in _metricLabel.entries) (e.key, e.value)],
              value: metric,
              onChanged: (v) => setState(() => metric = v),
            ),
            const SizedBox(height: 14),
            StatRow([
              Stat(label: '$label ort.', value: '${sayi(province.average(metric))} ₺/m²'),
              Stat(
                label: 'Yıllık değişim',
                value: '%${sayi(kfe?.annualChange ?? trend, 1)}',
                sub: kfe != null ? 'TCMB KFE · $bolge · ${kfe.lastPeriod}' : 'tahmini, ilçe ortalaması',
                subColor: AppColors.success,
              ),
            ]),
          ]),
        ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle('${province.name} · $label fiyat endeksi'),
            ColumnChart(data: [for (final h in hist.data) (kisaYil(h.yil), h.deger)], format: kisaBin, color: color),
            const SizedBox(height: 8),
            Text(
              hist.kaynak == 'kfe'
                  ? '₺/m². Geçmiş yıllar TCMB Konut Fiyat Endeksi ($bolge) ile hesaplandı; her yılın son ayı.'
                  : '₺/m², bölge trendinden türetilmiş yaklaşık endeks (TCMB verisi henüz yüklenmedi).',
              style: smallText,
            ),
          ]),
        ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle('İlçelere göre ${label.toLowerCase()} m² fiyatı'),
            BarList(data: sorted, format: (n) => '${sayi(n)} ₺', color: color, highlight: ilce),
            const SizedBox(height: 4),
            SelectField(
              title: 'İlçe detayı',
              value: ilce,
              options: [for (final d in province.districts) d.name],
              onChanged: (v) => setState(() => ilce = v),
              placeholder: 'İlçe detayını görmek için seçin',
            ),
            if (selected != null) ...[
              const SizedBox(height: 12),
              StatRow([
                if (konutAktif) Stat(compact: true, label: 'Konut', value: '${sayi(selected.konut)} ₺', sub: '₺/m²'),
                Stat(compact: true, label: 'Arsa', value: '${sayi(selected.arsa)} ₺', sub: '₺/m²'),
                Stat(compact: true, label: 'Tarla', value: '${sayi(selected.tarla)} ₺', sub: '₺/m²'),
              ]),
              const SizedBox(height: 10),
              StatRow([
                Stat(
                  compact: true,
                  label: '12 ay değişim',
                  value: '%${sayi(selected.trend, 1)}',
                  sub: switch (selected.trendKaynagi) {
                    'kfe' => 'TCMB KFE',
                    'kfe-turkiye' => 'TCMB KFE (Türkiye)',
                    _ => 'tahmini',
                  },
                  subColor: AppColors.success,
                ),
                if (konutAktif) ...[
                  Stat(compact: true, label: 'Kira getirisi', value: '%${sayi(selected.kiraGetirisi, 1)}'),
                  Stat(compact: true, label: 'Amortisman', value: '${sayi(100 / selected.kiraGetirisi, 1)} yıl'),
                ],
              ]),
              if (konutAktif) ...[
                const SizedBox(height: 8),
                Text(
                  '100 m² ortalama daire ≈ ${sayi(selected.konut * 100)} ₺ · aylık kira ≈ '
                  '${sayi(selected.konut * 100 * selected.kiraGetirisi / 100 / 12)} ₺',
                  style: smallText,
                ),
              ],
              const SizedBox(height: 6),
              Text(
                'Fiyat kaynağı: ${selected.kaynak == 'ornek-tahmin' ? 'örnek tahmin (doğrulanmamış)' : selected.kaynak}'
                '${selected.emsal.isNotEmpty ? ' (${selected.emsal.entries.where((e) => e.value > 0).map((e) => '${e.key} ${e.value}').join(', ')})' : ''}'
                '${selected.veriTarihi != null ? ' · ${selected.veriTarihi}' : ''}',
                style: smallText,
              ),
            ],
          ]),
        ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle('İllere göre ortalama ($label)'),
            BarList(
              data: ranking.take(8).toList(),
              format: (n) => '${sayi(n)} ₺',
              highlight: province.name,
              color: AppColors.navy,
            ),
          ]),
        ),
      ],
    );
  }
}
