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
          margin: const EdgeInsets.only(bottom: 22),
          decoration: BoxDecoration(
            gradient: AppGradients.primaryHero,
            borderRadius: BorderRadius.circular(26),
            boxShadow: AppShadows.hero,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                right: -32,
                top: -36,
                child: Container(
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
              Positioned(
                right: 36,
                bottom: -52,
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.accent.withValues(alpha: 0.14),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                            ),
                            child: Text(
                              Hesap.profil == null ? 'DEĞERİM' : 'Merhaba, ${Hesap.profil!.ilkAd}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFE2FBF3),
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Hakkında ve gizlilik',
                          onPressed: () => hakkindaAc(context),
                          icon: const Icon(Icons.info_outline_rounded, color: Colors.white, size: 20),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Text(
                      '${konutAktif ? 'Ev, arsa' : 'Arsa'} ve tarlanızın değerini saniyeler içinde öğrenin',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        height: 1.22,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${m.provinces.length} il, ${m.allDistricts.length} ilçe için bölge fiyatları, trendler ve yatırım analizi.',
                      style: const TextStyle(color: Color(0xFFD5F4EA), fontSize: 13.5, height: 1.4),
                    ),
                  ],
                ),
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
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 0.9),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 132),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(_icons[type], color: c, size: 26),
                    ),
                    Icon(Icons.arrow_forward_rounded, color: AppColors.muted.withValues(alpha: 0.7), size: 18),
                  ],
                ),
                const SizedBox(height: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      propertyLabels[type]!,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(_desc[type]!, style: smallText),
                  ],
                ),
              ],
            ),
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
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.field,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 0.8),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                Flexible(child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted))),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                sayi(value),
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -0.4, color: AppColors.text),
              ),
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
