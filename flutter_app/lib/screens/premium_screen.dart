import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../services/abonelik.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/ui.dart';
import 'about_screen.dart';
import 'giris_screen.dart';

/// Premium ekranını açar. Ekran kapandığında Premium özellikler açıksa true döner.
Future<bool> premiumAc(BuildContext context, {String? neden}) async {
  // Abonelik hesaba bağlanır (RevenueCat kullanıcı kimliği = hesap kimliği); önce giriş istenir.
  if (!await girisIste(context) || !context.mounted) return Abonelik.yararlanir;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PremiumScreen(neden: neden)));
  return Abonelik.yararlanir;
}

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
String get _magaza => _ios ? 'App Store' : 'Google Play';

/// Mağazanın abonelik yönetim sayfası (iptal ve plan değişikliği orada yapılır).
Future<void> aboneligiYonet() => launchUrl(
  Uri.parse(
    _ios ? 'https://apps.apple.com/account/subscriptions' : 'https://play.google.com/store/account/subscriptions',
  ),
  mode: LaunchMode.externalApplication,
);

class PremiumScreen extends StatefulWidget {
  /// Ekranın neden açıldığı, ör. "Bu ayki 3 ücretsiz analiz hakkınızı kullandınız."
  final String? neden;
  const PremiumScreen({super.key, this.neden});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  late Future<List<AbonelikPaketi>> _paketler = Abonelik.paketler();
  int _secili = 0;
  bool _bekle = false;

  void _bildir(String m, {bool hata = false}) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(m), backgroundColor: hata ? AppColors.danger : AppColors.navy));

  Future<void> _satinAl(AbonelikPaketi p) async {
    setState(() => _bekle = true);
    final (sonuc, hata) = await Abonelik.satinAl(p);
    if (!mounted) return;
    setState(() => _bekle = false);
    switch (sonuc) {
      case SatinAlma.basarili:
        _bildir('Premium\'a hoş geldiniz! Bütün özellikler açıldı.');
        Navigator.of(context).pop();
      case SatinAlma.hata:
        _bildir(hata!, hata: true);
      case SatinAlma.iptal:
        break;
    }
  }

  Future<void> _geriYukle() async {
    setState(() => _bekle = true);
    final m = await Abonelik.geriYukle();
    if (!mounted) return;
    setState(() => _bekle = false);
    _bildir(m, hata: !Abonelik.premium);
    if (Abonelik.premium) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Değerim Premium', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: ValueListenableBuilder<PremiumBilgi?>(
        valueListenable: Abonelik.bilgi,
        builder: (context, bilgi, _) => ListView(
          padding: sayfaBoslugu(context),
          children: [
            _Ust(neden: bilgi == null ? widget.neden : null),
            const _Avantajlar(),
            if (bilgi != null) _Etkin(bilgi) else _planlar(),
          ],
        ),
      ),
    );
  }

  Widget _planlar() => FutureBuilder<List<AbonelikPaketi>>(
    future: _paketler,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      final liste = snap.data ?? const <AbonelikPaketi>[];
      if (snap.hasError || liste.isEmpty) {
        return AppCard(
          child: Column(
            children: [
              Text(
                snap.hasError
                    ? 'Mağazaya bağlanılamadı. İnternetinizi kontrol edip tekrar deneyin.'
                    : 'Abonelikler şu an satışta değil. Daha sonra tekrar deneyin.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: AppColors.text),
              ),
              const SizedBox(height: 12),
              AppButton(
                'Tekrar dene',
                kind: ButtonKind.outline,
                onPressed: () => setState(() => _paketler = Abonelik.paketler()),
              ),
            ],
          ),
        );
      }
      final secili = liste[_secili.clamp(0, liste.length - 1)];
      final aylik = liste.where((p) => !p.yillik).firstOrNull;
      final deneme = secili.denemeGun;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (n, p) in liste.indexed)
            _PlanKarti(
              paket: p,
              secili: n == _secili,
              tasarruf: p.yillik && aylik != null && aylik.tutar > 0 ? 1 - p.tutar / (aylik.tutar * 12) : null,
              onTap: _bekle ? null : () => setState(() => _secili = n),
            ),
          const SizedBox(height: 6),
          AppButton(
            _bekle
                ? 'Bekleyin…'
                : deneme != null
                ? '$deneme gün ücretsiz dene'
                : 'Abone ol',
            onPressed: _bekle ? null : () => _satinAl(secili),
          ),
          const SizedBox(height: 8),
          Text(
            deneme != null
                ? '$deneme gün ücretsiz, sonra ${secili.fiyat}/${secili.donem}. Deneme bitmeden iptal ederseniz ücret alınmaz.'
                : '${secili.fiyat}/${secili.donem}. İstediğiniz zaman iptal edebilirsiniz.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AppColors.text),
          ),
          TextButton(onPressed: _bekle ? null : _geriYukle, child: const Text('Satın alımları geri yükle')),
          Text(
            'Ödeme, satın almayı onayladığınızda $_magaza hesabınızdan alınır. Abonelik, dönem bitmeden en az '
            '24 saat önce iptal edilmezse aynı ücretle otomatik olarak yenilenir. Aboneliğinizi $_magaza '
            'hesap ayarlarınızdan yönetebilir ve iptal edebilirsiniz.',
            textAlign: TextAlign.center,
            style: smallText,
          ),
          const _YasalBaglantilar(),
        ],
      );
    },
  );
}

class _Ust extends StatelessWidget {
  final String? neden;
  const _Ust({this.neden});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      gradient: AppGradients.navyHero,
      borderRadius: BorderRadius.circular(24),
      boxShadow: AppShadows.navyHero,
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        Positioned(
          right: -28,
          top: -28,
          child: Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.accent.withValues(alpha: 0.14)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.workspace_premium_rounded, color: AppColors.accent, size: 30),
              ),
              const SizedBox(height: 14),
              const Text(
                'Değerim Premium',
                style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.5),
              ),
              const SizedBox(height: 5),
              const Text(
                'Sınırsız analiz yapın, raporlarınızı PDF olarak paylaşın.',
                style: TextStyle(color: Color(0xFFC9F2E6), fontSize: 14, height: 1.4),
              ),
              if (neden != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    neden!,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _Avantajlar extends StatelessWidget {
  const _Avantajlar();

  @override
  Widget build(BuildContext context) => const AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Premium ile'),
        _Avantaj(
          Icons.all_inclusive,
          'Sınırsız değer analizi',
          'Ücretsiz üyelikte ayda $ucretsizAylikAnaliz analiz yapılabilir.',
        ),
        _Avantaj(
          Icons.picture_as_pdf_outlined,
          'PDF rapor',
          'Raporu PDF olarak WhatsApp, e-posta ya da Dosyalar\'a gönderin.',
        ),
        _Avantaj(
          Icons.content_copy_outlined,
          'Rapor özetini kopyalama',
          'Değer ve senaryoları tek dokunuşla paylaşın.',
        ),
      ],
    ),
  );
}

class _Avantaj extends StatelessWidget {
  final IconData ikon;
  final String baslik;
  final String aciklama;
  const _Avantaj(this.ikon, this.baslik, this.aciklama);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(10)),
          child: Icon(ikon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                baslik,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
              ),
              Text(aciklama, style: smallText),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PlanKarti extends StatelessWidget {
  final AbonelikPaketi paket;
  final bool secili;
  final double? tasarruf;
  final VoidCallback? onTap;
  const _PlanKarti({required this.paket, required this.secili, this.tasarruf, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = paket;
    final alt = [
      if (p.aylikKarsilik != null) 'Aylık ${p.aylikKarsilik}\'ye gelir',
      if (p.denemeGun != null) '${p.denemeGun} gün ücretsiz deneme',
    ].join(' · ');
    return Semantics(
      selected: secili,
      button: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: secili ? AppColors.primarySoft : AppColors.card,
          elevation: secili ? 2 : 0,
          shadowColor: AppColors.primary.withValues(alpha: 0.18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: secili ? AppColors.primary : AppColors.border, width: secili ? 2 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 16, 14),
              child: Row(
                children: [
                  Icon(
                    secili ? Icons.radio_button_checked : Icons.radio_button_off,
                    color: secili ? AppColors.primary : AppColors.muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              p.ad,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
                            ),
                            if (tasarruf != null && tasarruf! >= 0.05)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.accent,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '%${(tasarruf! * 100).round()} tasarruf',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (alt.isNotEmpty) Text(alt, style: smallText),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Büyük yazı boyutunda fiyat taşmasın: alanın en fazla %40'ını alır, gerekirse alt satıra iner
                  Flexible(
                    flex: 2,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: p.fiyat,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          TextSpan(
                            text: '/${p.donem}',
                            style: const TextStyle(fontSize: 12, color: AppColors.muted),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.end,
                      style: const TextStyle(color: AppColors.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Premium üyeye gösterilen durum kartı.
class _Etkin extends StatelessWidget {
  final PremiumBilgi bilgi;
  const _Etkin(this.bilgi);

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Icon(Icons.verified, color: AppColors.success),
            SizedBox(width: 8),
            Text(
              'Premium üyesiniz',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(premiumDurumMetni(bilgi), style: const TextStyle(fontSize: 13, color: AppColors.text)),
        const SizedBox(height: 12),
        const AppButton('Aboneliği yönet', kind: ButtonKind.outline, onPressed: aboneligiYonet),
        const SizedBox(height: 6),
        Text(
          'Plan değiştirme ve iptal $_magaza hesap ayarlarınızdan yapılır.',
          style: smallText,
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

/// "Yıllık plan · 11 Aralık 2027'de yenilenir" gibi kısa durum metni.
String premiumDurumMetni(PremiumBilgi b) {
  final plan = b.urun.contains('yil') || b.urun.contains('annual') || b.urun.contains('year')
      ? 'Yıllık plan'
      : 'Aylık plan';
  if (b.bitis == null) return plan;
  return '$plan · ${tarih(b.bitis!)} ${b.yenilenecek ? 'tarihinde yenilenir' : 'tarihinde sona erer (yenilenmeyecek)'}';
}

class _YasalBaglantilar extends StatelessWidget {
  const _YasalBaglantilar();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      TextButton(onPressed: () => yasalMetniAc(context, YasalMetin.kullanim), child: const Text('Kullanım koşulları')),
      TextButton(onPressed: () => yasalMetniAc(context, YasalMetin.gizlilik), child: const Text('Gizlilik politikası')),
    ],
  );
}

/// Profil ekranındaki üyelik kartı: Premium durumu ya da bu ayki ücretsiz hak.
class UyelikKarti extends StatefulWidget {
  const UyelikKarti({super.key});

  @override
  State<UyelikKarti> createState() => _UyelikKartiState();
}

class _UyelikKartiState extends State<UyelikKarti> {
  late Future<int?> _kalan = AnalizHakki.kalan();

  @override
  Widget build(BuildContext context) {
    if (!Abonelik.acik) return const SizedBox.shrink();
    return ValueListenableBuilder<PremiumBilgi?>(
      valueListenable: Abonelik.bilgi,
      builder: (context, bilgi, _) => AppCard(
        child: Row(
          children: [
            Icon(
              bilgi != null ? Icons.workspace_premium : Icons.person_outline,
              color: bilgi != null ? AppColors.accent : AppColors.muted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bilgi != null ? 'Premium üyelik' : 'Ücretsiz üyelik',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text),
                  ),
                  if (bilgi != null)
                    Text(premiumDurumMetni(bilgi), style: smallText)
                  else
                    FutureBuilder<int?>(
                      future: _kalan,
                      builder: (_, s) => Text(
                        s.data == null
                            ? 'Ayda $ucretsizAylikAnaliz analiz'
                            : 'Bu ay ${s.data} / $ucretsizAylikAnaliz analiz hakkınız kaldı',
                        style: smallText,
                      ),
                    ),
                ],
              ),
            ),
            // Küçük ekran / büyük yazıda düğme sığmazsa satıra taşmasın, alt satıra kaysın.
            Flexible(
              child: TextButton(
                onPressed: bilgi != null
                    ? aboneligiYonet
                    : () async {
                        await premiumAc(context);
                        if (mounted) setState(() => _kalan = AnalizHakki.kalan());
                      },
                child: Text(bilgi != null ? 'Yönet' : 'Premium\'a geç', textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
