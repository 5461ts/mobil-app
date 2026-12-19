import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/market.dart';
import '../engine/valuation.dart';
import '../services/bulut.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/ui.dart';
import 'about_screen.dart';
import 'account_screen.dart';
import 'giris_screen.dart';

class SavedScreen extends StatelessWidget {
  final ValueChanged<ValuationResult> onOpen;
  final VoidCallback onNew;
  const SavedScreen({super.key, required this.onOpen, required this.onNew});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final items = app.saved;
    final toplam = items.fold<double>(0, (s, r) => s + r.deger);
    final guncel = {for (final r in items) r.id: guncelDeger(r, app.data)};
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PageHeader(
          'Portföyüm',
          items.isEmpty
              ? 'Kaydettiğiniz analizler burada listelenir.'
              : '${items.length} kayıtlı analiz · toplam ${tlKisa(toplam)}',
        ),
        if (Hesap.acik) _HesapKarti(app),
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
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border, width: 0.9),
              boxShadow: AppShadows.card,
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onOpen(r),
                child: Padding(
                  padding: const EdgeInsets.all(15),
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
                          if (guncel[r.id] case final g? when (g / r.deger - 1).abs() >= 0.005)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                'Bugün: ${tlKisa(g)} (${yuzde(g / r.deger)} güncel piyasa verisiyle)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: g >= r.deger ? AppColors.success : AppColors.danger,
                                ),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      // Büyük yazıda tutar kendi payına sığacak kadar küçülür, satırı taşırmaz
                      Flexible(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(tlKisa(r.deger),
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary)),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: () => hakkindaAc(context),
            icon: const Icon(Icons.info_outline, size: 18),
            label: const Text('Hakkında, gizlilik ve kullanım koşulları'),
          ),
        ),
      ],
    );
  }
}

/// Kaydedilen raporun bugünkü piyasa verisiyle yeniden hesaplanmış değeri.
double? guncelDeger(ValuationResult r, MarketData m) => valuate(r.input, m)?.deger;

class _HesapKarti extends StatelessWidget {
  final AppState app;
  const _HesapKarti(this.app);

  @override
  Widget build(BuildContext context) {
    final giris = Hesap.girisYapildi;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: giris ? AppColors.card : null,
        gradient: giris ? null : AppGradients.navyHero,
        borderRadius: BorderRadius.circular(18),
        border: giris ? Border.all(color: AppColors.border, width: 0.9) : null,
        boxShadow: giris ? AppShadows.card : AppShadows.navyHero,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => giris
              ? Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen()))
              : girisIste(context),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(children: [
              Icon(giris ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
                  color: giris ? AppColors.success : Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  giris
                      ? (app.senkronizeEdiliyor
                          ? 'Eşitleniyor…'
                          : app.senkronHatasi ?? 'Raporlarınız ${Hesap.eposta} hesabında yedekli')
                      : 'Raporlarınızı kaybetmeyin: giriş yapın, telefon değişse de hesabınızda dursun.',
                  style: TextStyle(fontSize: 13, color: giris ? AppColors.text : Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
              Icon(Icons.chevron_right, color: giris ? AppColors.muted : Colors.white),
            ]),
          ),
        ),
      ),
    );
  }
}
