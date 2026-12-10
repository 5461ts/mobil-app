import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../config.dart';
import '../engine/valuation.dart';
import '../services/bulut.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/charts.dart';
import '../widgets/ui.dart';
import 'about_screen.dart';

const _icons = {
  PropertyType.daire: Icons.apartment,
  PropertyType.mustakil: Icons.cottage,
  PropertyType.arsa: Icons.square_foot,
  PropertyType.tarla: Icons.grass,
};
const _desc = {
  PropertyType.daire: 'Apartman dairesi',
  PropertyType.mustakil: 'Bahçeli ev, villa',
  PropertyType.arsa: 'İmarlı / imarsız',
  PropertyType.tarla: 'Tarım arazisi',
};

const _populerIller = [
  'İstanbul', 'Ankara', 'İzmir', 'Antalya', 'Bursa', 'Muğla',
  'Kocaeli', 'Mersin', 'Adana', 'Konya', 'Gaziantep', 'Kayseri',
];

class HomeScreen extends StatelessWidget {
  final ValueChanged<PropertyType> onStart;
  final ValueChanged<String> onOpenRegion;
  final ValueChanged<ValuationResult> onOpenResult;
  const HomeScreen({super.key, required this.onStart, required this.onOpenRegion, required this.onOpenResult});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final m = app.data;
    // KFE bölge bazlı olduğundan il ortalaması üzerinden sıralanır
    final risers = [
      for (final p in m.provinces) (p.name, p.average('trend'), '${p.districts.length} ilçe'),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final src = m.sourceSummary();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(
                      Hesap.profil == null ? 'DEĞERİM' : 'Merhaba, ${Hesap.profil!.ilkAd}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Color(0xFFC9F2E6), fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: 1)),
                ),
                IconButton(
                  tooltip: 'Hakkında ve gizlilik',
                  onPressed: () => hakkindaAc(context),
                  icon: const Icon(Icons.info_outline, color: Color(0xFFC9F2E6)),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                ),
              ]),
              const SizedBox(height: 4),
              Text('${konutAktif ? 'Ev, arsa' : 'Arsa'} ve tarlanızın değerini saniyeler içinde öğrenin',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, height: 1.25)),
              const SizedBox(height: 8),
              Text(
                '${m.provinces.length} il, ${m.allDistricts.length} ilçe için bölge fiyatları, trendler ve yatırım analizi.',
                style: const TextStyle(color: Color(0xFFDDF5EE), fontSize: 14),
              ),
            ],
          ),
        ),
        const SectionTitle('Ne değerlemek istersiniz?'),
        // İkişerli satırlar; kutu yüksekliği yazı büyüklüğüne göre uzar (sabit oranlı ızgara taşıyordu)
        for (var k = 0; k < aktifTipler.length; k += 2)
          Padding(
            padding: EdgeInsets.only(top: k == 0 ? 0 : 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _TypeTile(type: aktifTipler[k], onTap: () => onStart(aktifTipler[k]))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: k + 1 < aktifTipler.length
                        ? _TypeTile(type: aktifTipler[k + 1], onTap: () => onStart(aktifTipler[k + 1]))
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Türkiye ortalamaları'),
              Row(children: [
                if (konutAktif) _Avg('Konut', m.nationalAverage('konut'), typeColors[PropertyType.daire]!),
                _Avg('Arsa', m.nationalAverage('arsa'), typeColors[PropertyType.arsa]!),
                _Avg('Tarla', m.nationalAverage('tarla'), typeColors[PropertyType.tarla]!),
              ]),
              const SizedBox(height: 6),
              Text('₺/m² · Yıllık ortalama artış %${sayi(m.nationalAverage('trend'), 1)}', style: smallText),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Veri kaynakları'),
              _SourceRow(ok: src.kfe != null, text: src.kfe ?? 'TCMB Konut Fiyat Endeksi henüz yüklenmedi (trendler tahmini)'),
              _SourceRow(ok: !src.ornek, text: 'm² fiyatları: ${src.fiyat}'),
              Text('Veri güncelleme tarihi: ${src.tarih}', style: smallText),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('En çok değer kazanan iller'),
              BarList(data: risers.take(5).toList(), format: (n) => '%${sayi(n, 1)}', color: AppColors.success),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Bölge raporları'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final il in _populerIller.where((il) => m.province(il) != null))
                    ActionChip(
                      label: Text(il),
                      onPressed: () => onOpenRegion(il),
                      backgroundColor: AppColors.primarySoft,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SelectField(
                title: 'Tüm iller (${m.provinces.length})',
                value: '',
                placeholder: 'Tüm iller (${m.provinces.length}) — arayın ve seçin',
                options: [for (final p in m.provinces) p.name],
                onChanged: onOpenRegion,
              ),
            ],
          ),
        ),
        if (app.saved.isNotEmpty)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Son analizler'),
                for (final r in app.saved.take(3))
                  InkWell(
                    onTap: () => onOpenResult(r),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border, width: 0.5))),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${propertyLabels[r.input.type]} · ${r.input.ilce}, ${r.input.il}',
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            Text('${sayi(r.input.alan)} m²', style: smallText),
                          ]),
                        ),
                        const SizedBox(width: 8),
                        // Büyük yazıda tutar kendi payına sığacak kadar küçülür, satırı taşırmaz
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(tlKisa(r.deger),
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary)),
                          ),
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TypeTile extends StatelessWidget {
  final PropertyType type;
  final VoidCallback onTap;
  const _TypeTile({required this.type, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = typeColors[type]!;
    return Material(
      color: AppColors.card,
      elevation: 1,
      shadowColor: const Color(0x220F172A),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 118),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c, width: 4))),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(_icons[type], color: c, size: 30),
              const SizedBox(height: 14),
              Text(propertyLabels[type]!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(_desc[type]!, style: smallText),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avg extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _Avg(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.only(left: 10, top: 4, bottom: 4),
          decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 4))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: smallText),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(sayi(value), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      );
}

class _SourceRow extends StatelessWidget {
  final bool ok;
  final String text;
  const _SourceRow({required this.ok, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 4, right: 8),
            decoration: BoxDecoration(color: ok ? AppColors.success : AppColors.accent, shape: BoxShape.circle),
          ),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}
