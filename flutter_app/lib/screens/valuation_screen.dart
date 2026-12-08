import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../engine/valuation.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/ui.dart';
import 'map_area_screen.dart';
import 'parsel_sorgu_screen.dart';

const _parselIpucu = {
  PropertyType.daire: 'Binanın bulunduğu ada/parseli Parsel Sorgu’da görebilirsiniz. Daire alanı olarak tapudaki brüt m²’yi girin.',
  PropertyType.mustakil: 'Parsel Sorgu’dan ya da haritada çizerek bulduğunuz alan “Bahçe / arsa payı” kutusuna yazılır.',
  PropertyType.arsa: 'Parsel Sorgu’dan ya da haritada köşelere dokunarak bulduğunuz alan yüzölçümüne yazılır.',
  PropertyType.tarla: 'Parsel Sorgu’dan ya da haritada köşelere dokunarak bulduğunuz alan yüzölçümüne yazılır.',
};

const _egim = [('duz', 'Düz'), ('hafif', 'Hafif eğimli'), ('dik', 'Dik')];

class ValuationScreen extends StatefulWidget {
  final PropertyType initialType;
  final ValueChanged<ValuationResult> onResult;
  const ValuationScreen({super.key, required this.initialType, required this.onResult});

  @override
  State<ValuationScreen> createState() => _ValuationScreenState();
}

class _ValuationScreenState extends State<ValuationScreen> {
  late ValuationInput f = ValuationInput.defaults(widget.initialType);
  int _formKey = 0; // tip değişince sayı alanlarını sıfırlamak için

  void _set(VoidCallback fn) => setState(fn);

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
                options: [for (final t in PropertyType.values) (t, propertyLabels[t]!, typeColors[t]!)],
                value: f.type,
                onChanged: (t) => _set(() {
                  // Tip değişse de konum ve tapu bilgisi (aynı taşınmaz) korunur
                  final prev = f;
                  f = ValuationInput.defaults(t, il: prev.il, ilce: prev.ilce)
                    ..mahalle = prev.mahalle
                    ..ada = prev.ada
                    ..parsel = prev.parsel;
                  _formKey++;
                }),
              ),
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
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _araciDugme(Icons.travel_explore, 'Parsel Sorgu', _parselSorgu)),
                if (f.type != PropertyType.daire) ...[
                  const SizedBox(width: 10),
                  Expanded(child: _araciDugme(Icons.draw_outlined, 'Haritada ölç', _haritadaOlc)),
                ],
              ]),
              const SizedBox(height: 6),
              Text(_parselIpucu[f.type]!, style: smallText),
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

  /// Parsel Sorgu / harita sonucunun yazılacağı alan: müstakilde bahçe, arsa ve tarlada yüzölçümü
  String? get _alanHedefi => switch (f.type) {
        PropertyType.daire => null,
        PropertyType.mustakil => 'Bahçe / arsa payı',
        _ => 'Yüzölçümü',
      };

  void _alanUygula(double? m2) {
    if (m2 == null || m2 <= 0 || !mounted) return;
    _set(() {
      if (f.type == PropertyType.mustakil) {
        f.bahceAlani = m2;
      } else {
        f.alan = m2;
      }
      _formKey++; // sayı kutularını yeni değerle yeniden kur
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('${_alanHedefi!}: ${sayi(m2)} m² forma yazıldı'),
      duration: const Duration(milliseconds: 1800),
    ));
  }

  Future<void> _parselSorgu() async => _alanUygula(await parselSorguAc(context, hedef: _alanHedefi));

  Future<void> _haritadaOlc() async {
    final m2 = await Navigator.of(context).push<double>(
      MaterialPageRoute(builder: (_) => MapAreaScreen(il: f.il, hedef: _alanHedefi!)),
    );
    _alanUygula(m2);
  }

  Widget _araciDugme(IconData icon, String text, VoidCallback onPressed) => OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(text),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      );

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
