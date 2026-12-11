import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../config.dart';
import '../data/market.dart';
import '../engine/valuation.dart';
import '../services/abonelik.dart';
import '../services/harita.dart';
import '../services/tkgm_dosya.dart';
import 'harita_screen.dart';
import 'premium_screen.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/tkgm_rehberi.dart';
import '../widgets/ui.dart';

const _egim = [('duz', 'Düz'), ('hafif', 'Hafif eğimli'), ('dik', 'Dik')];

class ValuationScreen extends StatefulWidget {
  final PropertyType initialType;
  final ValueChanged<ValuationResult> onResult;
  const ValuationScreen({super.key, required this.initialType, required this.onResult});

  @override
  State<ValuationScreen> createState() => _ValuationScreenState();
}

class _ValuationScreenState extends State<ValuationScreen> {
  late ValuationInput f =
      ValuationInput.defaults(aktifTipler.contains(widget.initialType) ? widget.initialType : aktifTipler.first);
  int _formKey = 0; // tip değişince sayı alanlarını sıfırlamak için

  ParselBilgisi? _tkgm; // son içe aktarılan TKGM dosyası
  String? _tkgmUyari;

  /// Bu ay kalan ücretsiz analiz (Premium ya da abonelik kapalıysa null: sınırsız).
  late Future<int?> _kalan = AnalizHakki.kalan();
  bool _hesaplaniyor = false;

  void _set(VoidCallback fn) => setState(fn);

  Future<void> _hesapla(MarketData m) async {
    final r = valuate(f, m);
    if (r == null) return;
    setState(() => _hesaplaniyor = true);
    var izin = await AnalizHakki.kullan();
    if (!izin && mounted) {
      // Hak bitti: Premium ekranı açılır; abone olursa analiz kaldığı yerden sürer
      izin = await premiumAc(context,
              neden: 'Bu ayki $ucretsizAylikAnaliz ücretsiz analiz hakkınızı kullandınız. '
                  'Premium ile sınırsız analiz yapabilirsiniz.') &&
          await AnalizHakki.kullan();
    }
    if (!mounted) return;
    setState(() {
      _hesaplaniyor = false;
      _kalan = AnalizHakki.kalan();
    });
    if (izin) widget.onResult(r);
  }

  /// TKGM rehberini açar; kullanıcının TKGM Parsel Sorgu'dan indirdiği dosyayla formu doldurur.
  Future<void> _tkgmDosyasiYukle(MarketData m) async {
    final p = await tkgmRehberiniAc(context);
    if (p == null || !mounted) return;
    _tkgmUygula(p, m);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Parsel bilgileri TKGM dosyasından alındı'), duration: Duration(seconds: 2)),
    );
  }

  /// TKGM dosyasındaki bilgileri forma yazar. [sinir] verilirse dosyadaki yerine o kullanılır (haritada düzenlenmiş).
  void _tkgmUygula(ParselBilgisi p, MarketData m, {List<(double, double)>? sinir}) {
    final uyarilar = <String>[];
    final il = _eslestir(p.il, [for (final x in m.provinces) x.name]);
    final ilce = il == null ? null : _eslestir(p.ilce, [for (final d in m.province(il)!.districts) d.name]);
    if (p.il != null && il == null) uyarilar.add('"${p.il}" ili listede bulunamadı');
    if (p.ilce != null && il != null && ilce == null) uyarilar.add('"${p.ilce}" ilçesi bulunamadı, elle seçin');

    final onerilen = switch (p.tipOnerisi) { 'arsa' => PropertyType.arsa, 'tarla' => PropertyType.tarla, _ => null };
    setState(() {
      if (onerilen != null && onerilen != f.type && aktifTipler.contains(onerilen)) {
        f = ValuationInput.defaults(onerilen, il: f.il, ilce: f.ilce);
      }
      if (il != null) {
        f.il = il;
        f.ilce = ilce ?? '';
      }
      if (p.mahalle != null) f.mahalle = p.mahalle;
      if (p.ada != null) f.ada = p.ada;
      if (p.parsel != null) f.parsel = p.parsel;
      if (p.alan != null && p.alan! > 0) f.alan = p.alan!;
      f.sinir = sinir ?? p.enBuyukSinir ?? f.sinir;
      final arazi = p.araziTipiOnerisi;
      if (f.type == PropertyType.tarla && arazi != null) f.araziTipi = arazi;
      if (f.type == PropertyType.arsa) {
        uyarilar.add('İmar durumu tapuda yazmaz: belediyenin e-İmar sayfasından bakıp aşağıda seçin');
      }
      _tkgm = p;
      _tkgmUyari = uyarilar.isEmpty ? null : uyarilar.join('\n');
      _formKey++;
    });
  }

  /// Parseli haritada işaretletir; alan ve il/ilçe/mahalle haritadan doldurulur.
  Future<void> _haritadaIsaretle(MarketData m) async {
    final messenger = ScaffoldMessenger.of(context);
    final yer = [f.mahalle, f.ilce, f.il].where((s) => s != null && s.trim().isNotEmpty).join(', ');
    final sonuc = await Navigator.of(context).push<HaritaSonucu>(
      MaterialPageRoute(builder: (_) => HaritaEkrani(sinir: f.sinir, baslangicYeri: yer.isEmpty ? null : yer)),
    );
    if (sonuc == null || !mounted) return;
    final sinir = sonuc.sinir;
    final alan = jeodezikAlan(sinir).roundToDouble();

    if (sonuc.tkgm case final t? when !identical(t, _tkgm)) {
      _tkgmUygula(t, m, sinir: sinir);
    } else {
      // Tapu alanı dosyadan geldiyse o esastır; yoksa çizimden hesaplanan alan yazılır
      final tapuAlani = _tkgm?.alan != null && !_tkgm!.alanHesaplandi;
      setState(() {
        f.sinir = sinir;
        if (!tapuAlani && alan > 0) f.alan = alan;
        _formKey++;
      });
    }
    final tapuAlani = _tkgm?.alan != null && !_tkgm!.alanHesaplandi;
    final alanMesaji = tapuAlani
        ? 'Alan: tapudaki yüzölçümü (${sayi(f.alan)} m²)'
        : 'Alan haritadan: ${sayi(alan)} m² (tapudaki yüzölçümünü biliyorsanız düzeltin)';

    // İl / ilçe / mahalle: TKGM dosyası verdiyse o, yoksa haritadaki konumdan
    String? konumMesaji;
    final tkgmAdresi = _tkgm != null && f.il.isNotEmpty && f.ilce.isNotEmpty && identical(sonuc.tkgm, _tkgm);
    if (!tkgmAdresi) {
      final merkezE = sinir.fold<double>(0, (t, k) => t + k.$1) / sinir.length;
      final merkezB = sinir.fold<double>(0, (t, k) => t + k.$2) / sinir.length;
      final adres = await adresBul(merkezE, merkezB);
      if (!mounted) return;
      konumMesaji = _adresUygula(adres, m);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text([?konumMesaji, alanMesaji].join('\n')), duration: const Duration(seconds: 5)),
      );
  }

  /// Haritadan bulunan adresi forma yazar; kullanıcıya gösterilecek kısa mesajı döner.
  String? _adresUygula(AdresBilgisi? a, MarketData m) {
    if (a == null) return 'Konumdan il/ilçe bulunamadı, aşağıdan seçin';
    final il = _eslestir(a.il, [for (final x in m.provinces) x.name]);
    if (il == null) return 'Konumdan il/ilçe bulunamadı, aşağıdan seçin';
    final ilceler = [for (final d in m.province(il)!.districts) d.name];
    String? ilce;
    for (final aday in a.ilceAdaylari) {
      ilce = _eslestir(aday, ilceler);
      if (ilce != null) break;
    }
    final yerDegisti = f.il != il || (ilce != null && f.ilce != ilce);
    setState(() {
      f.il = il;
      if (ilce != null) {
        f.ilce = ilce;
      } else if (yerDegisti) {
        f.ilce = '';
      }
      if (a.mahalle != null && (yerDegisti || (f.mahalle ?? '').trim().isEmpty)) f.mahalle = a.mahalle;
      _formKey++;
    });
    final yer = [if (a.mahalle != null) a.mahalle, ?ilce, il].join(', ');
    return ilce == null ? 'Konum: $il (ilçeyi aşağıdan seçin)' : 'Konum: $yer';
  }

  /// "ÇUMRA" ile "Çumra"yı, "Merkez" ekli adları vb. eşleştirir.
  static String? _eslestir(String? ad, List<String> secenekler) {
    if (ad == null) return null;
    String k(String s) => s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase().replaceAll(RegExp(r'\s+|merkez'), '');
    final hedef = k(ad);
    for (final s in secenekler) {
      if (k(s) == hedef) return s;
    }
    return null;
  }

  Widget _tkgmKarti(MarketData m) {
    final p = _tkgm;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.navy.withValues(alpha: 0.04), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (f.sinir case final s? when s.length >= 3) ...[
          ParselOnizleme(sinir: s),
          const SizedBox(height: 6),
          Text('Haritadaki sınır: ${sayi(jeodezikAlan(s))} m² · ${donum(jeodezikAlan(s))} dönüm', style: smallText),
          const SizedBox(height: 8),
        ],
        AppButton(f.sinir == null ? 'Parseli haritada işaretle' : 'Haritada düzenle',
            kind: ButtonKind.outline, onPressed: () => _haritadaIsaretle(m)),
        const SizedBox(height: 8),
        AppButton("TKGM'den parseli aynen al", kind: ButtonKind.outline, onPressed: () => _tkgmDosyasiYukle(m)),
        const SizedBox(height: 8),
        if (p == null)
          const Text(
            'Haritada köşelere dokunarak çizin: alan, il, ilçe ve mahalle otomatik dolar. '
            "Ya da TKGM'deki parseli aynen alın: sınır, ada/parsel ve tapudaki yüzölçümü gelir.",
            style: smallText,
          )
        else
          Text(
            [
              'TKGM dosyasından: ${[p.mahalle, p.ilce, p.il].whereType<String>().join(', ')}',
              if (p.ada != null || p.parsel != null) 'Ada ${p.ada ?? '—'} / Parsel ${p.parsel ?? '—'}',
              if (p.nitelik != null) 'Nitelik: ${p.nitelik}${p.mevkii != null ? ' · Mevkii: ${p.mevkii}' : ''}',
              if (p.alan != null) '${p.alanHesaplandi ? 'Sınırdan hesaplanan alan' : 'Tapu alanı'}: ${sayi(p.alan!)} m²',
              if (p.enlem != null) 'Konum: ${p.enlem!.toStringAsFixed(5)}, ${p.boylam!.toStringAsFixed(5)}',
            ].join('\n'),
            style: smallText,
          ),
        if (_tkgmUyari != null) ...[
          const SizedBox(height: 6),
          Text(_tkgmUyari!, style: const TextStyle(color: AppColors.danger, fontSize: 12)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = AppScope.of(context).data;
    final province = m.province(f.il);
    final canSubmit = f.il.isNotEmpty && f.ilce.isNotEmpty && f.alan > 0;

    return ListView(
      key: ValueKey(_formKey),
      padding: const EdgeInsets.all(16),
      children: [
        const PageHeader('Değer Analizi',
            'Gayrimenkulün bilgilerini girin, bölge verisiyle tahmini piyasa değerini hesaplayalım.'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('Gayrimenkul tipi'),
              ColorChips<PropertyType>(
                options: [for (final t in aktifTipler) (t, propertyLabels[t]!, typeColors[t]!)],
                value: f.type,
                onChanged: (t) => _set(() {
                  // Tip değişse de konum ve tapu bilgisi (aynı taşınmaz) korunur
                  final prev = f;
                  f = ValuationInput.defaults(t, il: prev.il, ilce: prev.ilce)
                    ..mahalle = prev.mahalle
                    ..ada = prev.ada
                    ..parsel = prev.parsel
                    ..sinir = prev.sinir;
                  _formKey++;
                }),
              ),
              const SizedBox(height: 12),
              _tkgmKarti(m),
              const FieldLabel('İl'),
              SelectField(
                title: 'İl seçin',
                value: f.il,
                placeholder: 'İl seçin',
                options: [for (final p in m.provinces) p.name],
                onChanged: (v) => _set(() {
                  f.il = v;
                  f.ilce = '';
                }),
              ),
              const FieldLabel('İlçe'),
              SelectField(
                title: 'İlçe seçin',
                value: f.ilce,
                placeholder: f.il.isEmpty ? 'Önce il seçin' : 'İlçe seçin',
                enabled: f.il.isNotEmpty,
                options: [for (final d in province?.districts ?? const []) d.name],
                onChanged: (v) => _set(() => f.ilce = v),
              ),
              const FieldLabel('Mahalle (isteğe bağlı)'),
              AppTextField(label: 'Mahalle', initial: f.mahalle, hint: 'Örn. Cumhuriyet Mah.', onChanged: (v) => f.mahalle = v),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const FieldLabel('Ada'),
                    AppTextField(label: 'Ada', initial: f.ada, hint: 'Örn. 123', onChanged: (v) => f.ada = v),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const FieldLabel('Parsel'),
                    AppTextField(label: 'Parsel', initial: f.parsel, hint: 'Örn. 45', onChanged: (v) => f.parsel = v),
                  ]),
                ),
              ]),
              FieldLabel(
                '${f.isKonut ? 'Brüt alan' : 'Yüzölçümü'}'
                '${f.type == PropertyType.tarla && f.alan > 0 ? '  (${donum(f.alan)} dönüm)' : ''}',
              ),
              NumberField(label: 'Alan (m²)', initial: f.alan, suffix: 'm²', hint: f.isKonut ? 'Örn. 110' : 'Örn. 500', onChanged: (n) => _set(() => f.alan = n ?? 0)),
              if (f.isKonut) ...[
                const FieldLabel('Net alan (isteğe bağlı)'),
                NumberField(label: 'Net alan', initial: f.netAlan, suffix: 'm²', hint: 'Örn. 95', onChanged: (n) => _set(() => f.netAlan = n)),
              ],
            ],
          ),
        ),
        if (f.isKonut) _konut(),
        if (f.type == PropertyType.arsa) _arsa(),
        if (f.type == PropertyType.tarla) _tarla(),
        _HakNotu(_kalan, onPremium: () async {
          await premiumAc(context);
          if (mounted) setState(() => _kalan = AnalizHakki.kalan());
        }),
        AppButton(
          _hesaplaniyor
              ? 'Hesaplanıyor…'
              : canSubmit
                  ? 'Değeri Hesapla'
                  : 'İl, ilçe ve alan girin',
          onPressed: canSubmit && !_hesaplaniyor ? () => _hesapla(m) : null,
        ),
        const SizedBox(height: 12),
        const Text(
          'Sonuçlar bölgesel örnek veriye dayalı tahmindir; resmi ekspertiz (SPK lisanslı değerleme) yerine geçmez.',
          textAlign: TextAlign.center,
          style: smallText,
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _cardTitle(String t) =>
      Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text));

  Widget _konut() => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardTitle('Yapı özellikleri'),
            const FieldLabel('Oda sayısı'),
            ChoiceChips(
              options: [for (final o in ['1+0', '1+1', '2+1', '3+1', '4+1', '5+1', '6+']) (o, o)],
              value: f.odaSayisi,
              onChanged: (v) => _set(() => f.odaSayisi = v),
            ),
            const FieldLabel('Banyo sayısı'),
            ChoiceChips(
              options: const [('1', '1'), ('2', '2'), ('3', '3'), ('4', '4+')],
              value: '${f.banyoSayisi.clamp(1, 4)}',
              onChanged: (v) => _set(() => f.banyoSayisi = int.parse(v)),
            ),
            const FieldLabel('Bina yaşı'),
            NumberField(label: 'Bina yaşı', initial: f.binaYasi, suffix: 'yıl', hint: 'Örn. 8', onChanged: (n) => _set(() => f.binaYasi = n ?? 0)),
            if (f.type == PropertyType.daire) ...[
              const FieldLabel('Bulunduğu kat'),
              ChoiceChips(
                options: const [
                  ('bodrum', 'Bodrum'),
                  ('zemin', 'Zemin/Bahçe'),
                  ('ara', 'Ara kat'),
                  ('enUst', 'En üst'),
                  ('dubleks', 'Dubleks'),
                ],
                value: f.kat,
                onChanged: (v) => _set(() => f.kat = v),
              ),
              const FieldLabel('Binanın kat sayısı (isteğe bağlı)'),
              NumberField(
                  label: 'Binanın kat sayısı',
                  initial: f.binaKatSayisi?.toDouble(),
                  hint: 'Örn. 6',
                  onChanged: (n) => _set(() => f.binaKatSayisi = n?.round())),
            ] else ...[
              const FieldLabel('Bahçe / arsa payı'),
              NumberField(label: 'Bahçe alanı', initial: f.bahceAlani, suffix: 'm²', hint: 'Örn. 300', onChanged: (n) => _set(() => f.bahceAlani = n)),
            ],
            const FieldLabel('Isıtma'),
            ChoiceChips(
              options: const [
                ('kombi', 'Kombi'),
                ('merkezi', 'Merkezi'),
                ('yerden', 'Yerden'),
                ('klima', 'Klima'),
                ('soba', 'Soba'),
              ],
              value: f.isitma,
              onChanged: (v) => _set(() => f.isitma = v),
            ),
            const FieldLabel('Cephe'),
            ChoiceChips(
              options: const [('belirsiz', 'Bilmiyorum'), ('guney', 'Güney'), ('dogu', 'Doğu'), ('bati', 'Batı'), ('kuzey', 'Kuzey')],
              value: f.cephe,
              onChanged: (v) => _set(() => f.cephe = v),
            ),
            const FieldLabel('Manzara'),
            ChoiceChips(
              options: const [('yok', 'Yok'), ('sehir', 'Şehir'), ('doga', 'Doğa'), ('deniz', 'Deniz')],
              value: f.manzara,
              onChanged: (v) => _set(() => f.manzara = v),
            ),
            const SizedBox(height: 8),
            if (f.type == PropertyType.daire) ...[
              ToggleRow(label: 'Site içinde', value: f.siteIcinde, onChanged: (v) => _set(() => f.siteIcinde = v)),
              ToggleRow(label: 'Asansör', value: f.asansor, onChanged: (v) => _set(() => f.asansor = v)),
            ],
            ToggleRow(label: 'Otopark / garaj', value: f.otopark, onChanged: (v) => _set(() => f.otopark = v)),
            ToggleRow(label: 'Havuz', value: f.havuz, onChanged: (v) => _set(() => f.havuz = v)),
            const FieldLabel('Tapu durumu'),
            if (f.type == PropertyType.daire)
              ChoiceChips(
                options: const [
                  ('katMulkiyeti', 'Kat mülkiyeti'),
                  ('katIrtifaki', 'Kat irtifakı'),
                  ('hisseli', 'Hisseli'),
                  ('kooperatif', 'Kooperatif'),
                ],
                value: f.tapuDurumu,
                onChanged: (v) => _set(() => f.tapuDurumu = v),
              )
            else
              ToggleRow(label: 'Hisseli tapu', value: f.hisseli, onChanged: (v) => _set(() => f.hisseli = v)),
            const FieldLabel('Kullanım durumu'),
            ChoiceChips(
              options: const [('bos', 'Boş'), ('mulkSahibi', 'Mülk sahibi oturuyor'), ('kiracili', 'Kiracılı')],
              value: f.kullanim,
              onChanged: (v) => _set(() => f.kullanim = v),
            ),
          ],
        ),
      );

  Widget _arsa() => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardTitle('İmar ve parsel'),
            const FieldLabel('İmar durumu'),
            const Text('Belediyenizin e-İmar sayfasında ada/parsel ile sorgulayabilirsiniz.', style: smallText),
            const SizedBox(height: 6),
            ChoiceChips(
              options: const [
                ('konut', 'Konut'),
                ('ticari', 'Ticari'),
                ('konutTicari', 'Konut + Ticari'),
                ('turizm', 'Turizm'),
                ('sanayi', 'Sanayi'),
                ('imarsiz', 'İmarsız'),
              ],
              value: f.imar,
              onChanged: (v) => _set(() => f.imar = v),
            ),
            if (f.imar != 'imarsiz') ...[
              const FieldLabel('Emsal (KAKS)'),
              NumberField(label: 'Emsal', initial: f.emsal, hint: 'Örn. 1.50', onChanged: (n) => _set(() => f.emsal = n ?? 1.5)),
            ],
            const FieldLabel('Eğim'),
            ChoiceChips(options: _egim, value: f.egim, onChanged: (v) => _set(() => f.egim = v)),
            const SizedBox(height: 8),
            ToggleRow(label: 'Yola cephesi var', value: f.yolCephesi, onChanged: (v) => _set(() => f.yolCephesi = v)),
            ToggleRow(label: 'Köşe parsel', value: f.koseParsel, onChanged: (v) => _set(() => f.koseParsel = v)),
            ToggleRow(
                label: 'Altyapı (su, elektrik, kanalizasyon)',
                value: f.altyapi,
                onChanged: (v) => _set(() => f.altyapi = v)),
            ToggleRow(label: 'Hisseli tapu', value: f.hisseli, onChanged: (v) => _set(() => f.hisseli = v)),
          ],
        ),
      );

  Widget _tarla() => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardTitle('Arazi özellikleri'),
            const FieldLabel('Arazi niteliği'),
            ChoiceChips(
              options: const [
                ('kuru', 'Kuru tarla'),
                ('sulu', 'Sulu tarla'),
                ('bahce', 'Bağ / bahçe'),
                ('zeytinlik', 'Zeytinlik'),
                ('cayir', 'Çayır'),
              ],
              value: f.araziTipi,
              onChanged: (v) => _set(() => f.araziTipi = v),
            ),
            const FieldLabel('Ürün / kullanım durumu'),
            ChoiceChips(
              options: const [('bos', 'Boş'), ('ekili', 'Ekili (yıllık ürün)'), ('dikili', 'Dikili (ağaçlı)')],
              value: f.urunDurumu,
              onChanged: (v) => _set(() => f.urunDurumu = v),
            ),
            const FieldLabel('Su kaynağı'),
            ChoiceChips(
              options: const [('yok', 'Yok'), ('kanal', 'Sulama kanalı'), ('kuyu', 'Ruhsatlı kuyu')],
              value: f.suKaynagi,
              onChanged: (v) => _set(() => f.suKaynagi = v),
            ),
            const FieldLabel('Toprak kalitesi'),
            ChoiceChips(
              options: const [('iyi', 'İyi'), ('orta', 'Orta'), ('zayif', 'Zayıf')],
              value: f.toprak,
              onChanged: (v) => _set(() => f.toprak = v),
            ),
            const FieldLabel('Eğim'),
            ChoiceChips(options: _egim, value: f.egim, onChanged: (v) => _set(() => f.egim = v)),
            const FieldLabel('İlçe merkezine uzaklık'),
            NumberField(
                label: 'Merkeze uzaklık', initial: f.merkezeUzaklik, suffix: 'km', hint: 'Örn. 20', onChanged: (n) => _set(() => f.merkezeUzaklik = n ?? 20)),
            const SizedBox(height: 8),
            ToggleRow(label: 'Yola cephesi var', value: f.yolCephesi, onChanged: (v) => _set(() => f.yolCephesi = v)),
            ToggleRow(label: 'Elektrik mevcut', value: f.elektrik, onChanged: (v) => _set(() => f.elektrik = v)),
            ToggleRow(label: 'Hisseli tapu', value: f.hisseli, onChanged: (v) => _set(() => f.hisseli = v)),
          ],
        ),
      );
}

/// Ücretsiz üyeye bu ay kaç analiz hakkı kaldığını gösterir.
class _HakNotu extends StatelessWidget {
  final Future<int?> kalan;
  final VoidCallback onPremium;
  const _HakNotu(this.kalan, {required this.onPremium});

  @override
  Widget build(BuildContext context) => FutureBuilder<int?>(
        future: kalan,
        builder: (context, s) {
          final k = s.data;
          if (k == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Icon(k == 0 ? Icons.lock_outline : Icons.info_outline, size: 18, color: k == 0 ? AppColors.accent : AppColors.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  k == 0 ? 'Bu ayki ücretsiz analiz hakkınız bitti.' : 'Bu ay $k ücretsiz analiz hakkınız kaldı.',
                  style: const TextStyle(fontSize: 13, color: AppColors.text),
                ),
              ),
              TextButton(onPressed: onPremium, child: const Text('Premium')),
            ]),
          );
        },
      );
}
