import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../config.dart';
import '../data/market.dart';
import '../engine/valuation.dart';
import '../services/tkgm_dosya.dart';
import 'harita_screen.dart';
import '../theme.dart';
import '../util/format.dart';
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

  void _set(VoidCallback fn) => setState(fn);

  /// Kullanıcının TKGM Parsel Sorgu'dan indirdiği GeoJSON / KML dosyasını okur ve formu doldurur.
  Future<void> _tkgmDosyasiYukle(MarketData m) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final dosya = await FilePicker.pickFile(dialogTitle: 'TKGM parsel dosyası (GeoJSON / KML)');
      if (dosya == null) return;
      final bytes = await dosya.readAsBytes();
      final p = tkgmDosyasiniOku(utf8.decode(bytes, allowMalformed: true));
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
        // Birden çok parça varsa en büyüğü haritada gösterilir
        if (p.sinirlar.isNotEmpty) {
          f.sinir = p.sinirlar.reduce((a, b) => jeodezikAlan(a) >= jeodezikAlan(b) ? a : b);
        }
        final arazi = p.araziTipiOnerisi;
        if (f.type == PropertyType.tarla && arazi != null) f.araziTipi = arazi;
        if (f.type == PropertyType.arsa) {
          uyarilar.add('İmar durumu tapuda yazmaz: belediyenin e-İmar sayfasından bakıp aşağıda seçin');
        }
        _tkgm = p;
        _tkgmUyari = uyarilar.isEmpty ? null : uyarilar.join('\n');
        _formKey++;
      });
      messenger.showSnackBar(const SnackBar(content: Text('Parsel bilgileri dosyadan alındı'), duration: Duration(seconds: 2)));
    } on TkgmDosyaHatasi catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.mesaj)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Dosya okunamadı. TKGM Parsel Sorgu → İndir → GeoJSON ya da KML seçin.')));
    }
  }

  /// Parseli haritada işaretletir; çizilen sınırdan alan hesaplanır ve forma yazılır.
  Future<void> _haritadaIsaretle() async {
    final messenger = ScaffoldMessenger.of(context);
    final yer = [f.mahalle, f.ilce, f.il].where((s) => s != null && s.trim().isNotEmpty).join(', ');
    final sinir = await Navigator.of(context).push<List<(double, double)>>(
      MaterialPageRoute(builder: (_) => HaritaEkrani(sinir: f.sinir, baslangicYeri: yer.isEmpty ? null : yer)),
    );
    if (sinir == null || !mounted) return;
    final alan = jeodezikAlan(sinir).roundToDouble();
    // Tapu alanı dosyadan geldiyse o esastır; yoksa çizimden hesaplanan alan yazılır
    final tapuAlani = _tkgm?.alan != null && !_tkgm!.alanHesaplandi;
    setState(() {
      f.sinir = sinir;
      if (!tapuAlani && alan > 0) f.alan = alan;
      _formKey++;
    });
    messenger.showSnackBar(SnackBar(
      content: Text(tapuAlani
          ? 'Sınır kaydedildi (çizim: ${sayi(alan)} m²); alan olarak tapudaki yüzölçümü kullanılıyor.'
          : 'Alan haritadan hesaplandı: ${sayi(alan)} m². Tapudaki yüzölçümünü biliyorsanız aşağıda düzeltin.'),
      duration: const Duration(seconds: 4),
    ));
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
            kind: ButtonKind.outline, onPressed: _haritadaIsaretle),
        const SizedBox(height: 8),
        AppButton('TKGM parsel dosyasından doldur', kind: ButtonKind.outline, onPressed: () => _tkgmDosyasiYukle(m)),
        const SizedBox(height: 8),
        if (p == null)
          const Text(
            'TKGM Parsel Sorgu uygulamasında veya sitesinde parselinizi bulun → "İndir" → GeoJSON ya da KML. '
            'İndirdiğiniz dosyayı buradan seçin; il, ilçe, mahalle, ada, parsel ve yüzölçümü otomatik dolar.',
            style: smallText,
          )
        else
          Text(
            [
              'Dosyadan alındı: ${[p.mahalle, p.ilce, p.il].whereType<String>().join(', ')}',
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
        AppButton(
          canSubmit ? 'Değeri Hesapla' : 'İl, ilçe ve alan girin',
          onPressed: canSubmit
              ? () {
                  final r = valuate(f, m);
                  if (r != null) widget.onResult(r);
                }
              : null,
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
