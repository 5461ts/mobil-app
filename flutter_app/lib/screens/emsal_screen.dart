import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/bulut.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/ui.dart';
import 'about_screen.dart';
import 'giris_screen.dart';

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim',
  'Kasım', 'Aralık'];

/// "Gerçek satış bildir" ekranını açar. [il], [ilce], [tip] raporlardan gelirse önceden doldurulur.
/// Bildirim hesaba bağlı tutulduğu için önce giriş istenir.
Future<void> emsalBildirAc(BuildContext context, {String? il, String? ilce, String? tip}) async {
  if (!await girisIste(context) || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EmsalScreen(il: il, ilce: ilce, tip: tip)));
}

/// Kullanıcıların bildiği gerçek arsa / tarla satışlarını (veya ilanları) toplayan form.
/// Kayıtlar yönetici onayından sonra o ilçenin fiyatına katılır; kimin bildirdiği hiçbir yerde gösterilmez.
class EmsalScreen extends StatefulWidget {
  final String? il;
  final String? ilce;
  final String? tip;
  const EmsalScreen({super.key, this.il, this.ilce, this.tip});

  @override
  State<EmsalScreen> createState() => _EmsalScreenState();
}

class _EmsalScreenState extends State<EmsalScreen> {
  late String _il = widget.il ?? '';
  late String _ilce = widget.ilce ?? '';
  String _mahalle = '';
  late String _tip = widget.tip == 'tarla' ? 'tarla' : 'arsa';
  String _tur = 'satis';
  double? _alan; // arsa: m², tarla: dönüm
  double? _fiyat;
  late String _ay = _aySecenekleri.first.$1;
  String _aciklama = '';
  bool _gonderiliyor = false;
  int _formKey = 0;
  Future<List<EmsalBildirimi>?> _gecmis = Hesap.emsalBildirimlerim();

  /// Son 24 ay (en yeni önce): (YYYY-AA, "Kasım 2026")
  static final List<(String, String)> _aySecenekleri = () {
    final now = DateTime.now();
    return [
      for (var i = 0; i < 24; i++)
        () {
          final d = DateTime(now.year, now.month - i);
          return ('${d.year}-${d.month.toString().padLeft(2, '0')}', '${_aylar[d.month - 1]} ${d.year}');
        }(),
    ];
  }();

  double? get _alanM2 => _alan == null ? null : (_tip == 'tarla' ? _alan! * 1000 : _alan);

  bool get _tamam => _il.isNotEmpty && _ilce.isNotEmpty && (_alanM2 ?? 0) > 0 && (_fiyat ?? 0) > 0;

  Future<void> _gonder() async {
    FocusScope.of(context).unfocus();
    setState(() => _gonderiliyor = true);
    final hata = await Hesap.emsalBildir(EmsalBildirimi(
      il: _il,
      ilce: _ilce,
      mahalle: _mahalle.trim().isEmpty ? null : _mahalle.trim(),
      tip: _tip,
      tur: _tur,
      alan: _alanM2!,
      fiyat: _fiyat!,
      tarih: _ay,
      aciklama: _aciklama.trim().isEmpty ? null : _aciklama.trim(),
    ));
    if (!mounted) return;
    setState(() => _gonderiliyor = false);
    if (hata != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hata), backgroundColor: AppColors.danger));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Teşekkürler! Bildiriminiz incelendikten sonra fiyatlara katılacak.'),
        backgroundColor: AppColors.success));
    setState(() {
      _alan = null;
      _fiyat = null;
      _mahalle = '';
      _aciklama = '';
      _formKey++;
      _gecmis = Hesap.emsalBildirimlerim();
    });
  }

  @override
  Widget build(BuildContext context) {
    final m = AppScope.of(context).data;
    final province = _il.isEmpty ? null : m.province(_il);
    final m2 = (_alanM2 ?? 0) > 0 && (_fiyat ?? 0) > 0 ? _fiyat! / _alanM2! : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Gerçek Satış Bildir', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: ListView(
        key: ValueKey(_formKey),
        padding: sayfaBoslugu(context),
        children: [
          const AppCard(
            child: Text(
              'Bildiğiniz gerçek bir arsa veya tarla satışını ya da gördüğünüz bir ilanı paylaşın. '
              'Kayıtlar incelendikten sonra o ilçenin fiyatına katılır ve herkes için raporlar daha doğru olur. '
              'Kimin bildirdiği hiçbir yerde gösterilmez.',
              style: TextStyle(fontSize: 14, color: AppColors.text, height: 1.4),
            ),
          ),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const FieldLabel('Tür'),
              ChoiceChips(
                options: const [('arsa', 'Arsa'), ('tarla', 'Tarla')],
                value: _tip,
                onChanged: (v) => setState(() {
                  _tip = v;
                  _alan = null;
                  _formKey++;
                }),
              ),
              const FieldLabel('Bu fiyat'),
              ChoiceChips(
                options: const [('satis', 'Gerçekleşen satış'), ('ilan', 'İlan fiyatı')],
                value: _tur,
                onChanged: (v) => setState(() => _tur = v),
              ),
              const FieldLabel('İl'),
              SelectField(
                title: 'İl seçin',
                value: _il,
                placeholder: 'İl seçin',
                options: [for (final p in m.provinces) p.name],
                onChanged: (v) => setState(() {
                  _il = v;
                  _ilce = '';
                }),
              ),
              const FieldLabel('İlçe'),
              SelectField(
                title: 'İlçe seçin',
                value: _ilce,
                placeholder: _il.isEmpty ? 'Önce il seçin' : 'İlçe seçin',
                enabled: _il.isNotEmpty,
                options: [for (final d in province?.districts ?? const []) d.name],
                onChanged: (v) => setState(() => _ilce = v),
              ),
              const FieldLabel('Mahalle / köy (isteğe bağlı)'),
              AppTextField(label: 'Mahalle', initial: _mahalle, hint: 'Örn. Cumhuriyet Mah.', onChanged: (v) => _mahalle = v),
              FieldLabel(_tip == 'tarla' ? 'Alan (dönüm)' : 'Alan (m²)'),
              NumberField(
                label: 'Alan',
                suffix: _tip == 'tarla' ? 'dönüm' : 'm²',
                hint: _tip == 'tarla' ? 'Örn. 5' : 'Örn. 500',
                onChanged: (v) => setState(() => _alan = v),
              ),
              const FieldLabel('Toplam fiyat'),
              NumberField(
                label: 'Toplam fiyat',
                initial: _fiyat,
                suffix: '₺',
                hint: 'Örn. 2500000',
                onChanged: (v) => setState(() => _fiyat = v),
              ),
              if (m2 != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('m² fiyatı: ${tl(m2)}', style: smallText),
                ),
              const FieldLabel('Ne zaman?'),
              SelectField(
                title: 'Ay seçin',
                value: _aySecenekleri.firstWhere((a) => a.$1 == _ay).$2,
                options: [for (final a in _aySecenekleri) a.$2],
                onChanged: (v) => setState(() => _ay = _aySecenekleri.firstWhere((a) => a.$2 == v).$1),
              ),
              const FieldLabel('Not (isteğe bağlı)'),
              AppTextField(
                label: 'Not',
                initial: _aciklama,
                hint: 'Örn. imarlı, yola cepheli. İsim veya telefon yazmayın.',
                onChanged: (v) => _aciklama = v,
              ),
            ]),
          ),
          AppButton(_gonderiliyor ? 'Gönderiliyor…' : 'Bildirimi Gönder',
              onPressed: _tamam && !_gonderiliyor ? _gonder : null),
          const SizedBox(height: 8),
          const Text('İlan fiyatlarından otomatik olarak %8 pazarlık payı düşülür.',
              style: smallText, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          const GizlilikNotu('Bildirim hesabınızla birlikte saklanır; kimin bildirdiği hiçbir yerde gösterilmez.'),
          const SizedBox(height: 20),
          FutureBuilder(
            future: _gecmis,
            builder: (context, snap) {
              final liste = snap.data;
              if (liste == null || liste.isEmpty) return const SizedBox.shrink();
              return AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SectionTitle('Bildirimlerim'),
                  for (final e in liste) _BildirimSatiri(e),
                ]),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BildirimSatiri extends StatelessWidget {
  final EmsalBildirimi e;
  const _BildirimSatiri(this.e);

  @override
  Widget build(BuildContext context) {
    final (etiket, renk, zemin) = switch (e.durum) {
      'onaylandi' => ('Onaylandı', AppColors.success, AppColors.successSoft),
      'reddedildi' => ('Kullanılmadı', AppColors.danger, AppColors.dangerSoft),
      _ => ('İnceleniyor', AppColors.muted, AppColors.track),
    };
    final alan = e.tip == 'tarla' ? '${donum(e.alan)} dönüm' : '${sayi(e.alan)} m²';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${e.ilce}, ${e.il} · ${e.tip == 'tarla' ? 'Tarla' : 'Arsa'}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text)),
            Text('$alan · ${tl(e.fiyat)} · ${e.tarih}', style: smallText),
          ]),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: zemin, borderRadius: BorderRadius.circular(99)),
          child: Text(etiket, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: renk)),
        ),
      ]),
    );
  }
}
