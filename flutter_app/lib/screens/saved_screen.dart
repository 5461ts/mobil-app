import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../engine/valuation.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/ui.dart';

class SavedScreen extends StatelessWidget {
  final ValueChanged<ValuationResult> onOpen;
  final VoidCallback onNew;
  const SavedScreen({super.key, required this.onOpen, required this.onNew});

  @override
  Widget build(BuildContext context) {
    final items = AppScope.of(context).saved;
    final toplam = items.fold<double>(0, (s, r) => s + r.deger);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PageHeader(
          'Portföyüm',
          items.isEmpty
              ? 'Kaydettiğiniz analizler burada listelenir.'
              : '${items.length} kayıtlı analiz · toplam ${tlKisa(toplam)}',
        ),
        if (items.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const Icon(Icons.folder_open, size: 44, color: AppColors.muted),
              const SizedBox(height: 8),
              const Text('Henüz kayıtlı analiz yok.', style: TextStyle(fontSize: 15, color: AppColors.muted)),
              const SizedBox(height: 12),
              AppButton('İlk analizini yap', onPressed: onNew),
            ]),
          ),
        for (final r in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onOpen(r),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: IntrinsicHeight(
                    child: Row(children: [
                      Container(
                        width: 6,
                        decoration: BoxDecoration(
                          color: typeColors[r.input.type],
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${propertyLabels[r.input.type]} · ${r.input.ilce}, ${r.input.il}',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(
                            '${sayi(r.input.alan)} m² · ${sayi(r.birimFiyat)} ₺/m² · ${tarih(r.createdAt)}',
                            style: smallText,
                          ),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Center(
                        child: Text(tlKisa(r.deger),
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
