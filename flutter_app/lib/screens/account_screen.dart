import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/bulut.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/ui.dart';
import 'about_screen.dart';
import 'emsal_screen.dart';
import 'premium_screen.dart';

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim',
  'Kasım', 'Aralık'];

/// Profil: kullanıcının bilgileri, rapor özeti, yedekleme durumu ve hesap ayarları.
/// [sekme] true ise alt menüdeki sekme olarak (üst çubuk ve geri tuşu olmadan) çizilir.
class AccountScreen extends StatefulWidget {
  final bool sekme;
  const AccountScreen({super.key, this.sekme = false});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _bekle = false;

  Future<void> _calistir(Future<void> Function() f) async {
    setState(() => _bekle = true);
    await f();
    if (mounted) setState(() => _bekle = false);
  }

  void _bildir(String m, {bool hata = false}) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(m),
        backgroundColor: hata ? AppColors.danger : AppColors.navy,
      ));

  Future<void> _cikis() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çıkış yapılsın mı?'),
        content: const Text('Raporlarınız hesabınızda kalır; tekrar giriş yaptığınızda geri gelir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çıkış yap')),
        ],
      ),
    );
    if (onay != true || !mounted) return;
    // Üstte açılmış sayfaysa önce kapanır; giriş ekranı kendiliğinden gelir
    if (!widget.sekme) Navigator.of(context).popUntil((r) => r.isFirst);
    await Hesap.cikisYap();
  }

  Future<void> _hesabiSil() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabınız silinsin mi?'),
        content: const Text('Hesabınız, profil bilgileriniz ve buluttaki tüm raporlarınız kalıcı olarak silinir. '
            'Bu işlem geri alınamaz.\n\n'
            'Premium aboneliğiniz varsa hesabı silmek aboneliği iptal etmez; '
            'App Store ya da Google Play ayarlarından ayrıca iptal edin.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kalıcı olarak sil', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;
    if (!widget.sekme) Navigator.of(context).popUntil((r) => r.isFirst);
    await _calistir(() async {
      final h = await Hesap.hesabiSil();
      if (h != null && mounted) _bildir(h, hata: true);
    });
  }

  Future<void> _sifreDegistir() async {
    final yeni = await showDialog<String>(context: context, builder: (_) => const _SifreDialog());
    if (yeni == null) return;
    await _calistir(() async {
      final h = await Hesap.sifreDegistir(yeni);
      if (mounted) _bildir(h ?? 'Şifreniz değiştirildi.', hata: h != null);
    });
  }

  Future<void> _duzenle(Profil p) async {
    final kaydedildi =
        await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProfilDuzenleEkrani(profil: p)));
    if (kaydedildi == true && mounted) {
      setState(() {});
      _bildir('Profiliniz güncellendi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = Hesap.profil ?? Profil(adSoyad: '', eposta: Hesap.eposta ?? '');
    final toplam = app.saved.fold<double>(0, (s, r) => s + r.deger);
    final hata = app.senkronHatasi;
    final govde = ListView(
      padding: widget.sekme ? const EdgeInsets.all(16) : sayfaBoslugu(context),
      children: [
        if (widget.sekme) const PageHeader('Profilim', 'Hesap bilgileriniz ve ayarlarınız.'),
        _Kimlik(p),
        const UyelikKarti(),
        AppCard(
          child: StatRow([
            Stat(label: 'Kayıtlı rapor', value: '${app.saved.length}'),
            Stat(label: 'Portföy toplamı', value: app.saved.isEmpty ? '—' : tlKisa(toplam)),
          ]),
        ),
        AppCard(
          child: Row(children: [
            Icon(hata != null ? Icons.cloud_off_outlined : Icons.cloud_done_outlined,
                color: hata != null ? AppColors.accent : AppColors.success),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                app.senkronizeEdiliyor
                    ? 'Raporlar eşitleniyor…'
                    : hata ?? 'Raporlarınız hesabınızda yedekli. Başka telefondan girince de görünür.',
                style: const TextStyle(fontSize: 13, color: AppColors.text),
              ),
            ),
            TextButton(
              onPressed: _bekle || app.senkronizeEdiliyor ? null : () => _calistir(app.senkronizeEt),
              child: const Text('Eşitle'),
            ),
          ]),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            _Satir(Icons.edit_outlined, 'Profili düzenle', _bekle ? null : () => _duzenle(p)),
            _Satir(Icons.campaign_outlined, 'Gerçek satış bildir', () => emsalBildirAc(context)),
            _Satir(Icons.lock_outline, 'Şifreyi değiştir', _bekle ? null : _sifreDegistir),
            _Satir(Icons.info_outline, 'Hakkında, gizlilik ve koşullar', () => hakkindaAc(context)),
            _Satir(Icons.logout, 'Çıkış yap', _bekle ? null : _cikis, son: true),
          ]),
        ),
        const SizedBox(height: 16),
        AppButton('Hesabımı sil', kind: ButtonKind.danger, onPressed: _bekle ? null : _hesabiSil),
        const SizedBox(height: 6),
        const Text('Hesabınız ve buluttaki raporlarınız kalıcı olarak silinir.',
            style: smallText, textAlign: TextAlign.center),
      ],
    );
    if (widget.sekme) return govde;
    return Scaffold(
      appBar: AppBar(title: const Text('Profilim', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: govde,
    );
  }
}

/// Baş harfli yuvarlak, ad, e-posta, kullanıcı türü ve üyelik tarihi.
class _Kimlik extends StatelessWidget {
  final Profil p;
  const _Kimlik(this.p);

  @override
  Widget build(BuildContext context) {
    final u = p.uyelik;
    final alt = [
      p.turAdi,
      if (p.il.isNotEmpty) p.il,
      if (u != null) '${_aylar[u.month - 1]} ${u.year} üyesi',
    ].join(' · ');
    return AppCard(
      child: Row(children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            gradient: AppGradients.primaryHero,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0x300A7B64), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: FittedBox(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Text(p.basHarfler,
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.gorunenAd, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text)),
            const SizedBox(height: 2),
            Text(p.eposta, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            if (p.telefon.isNotEmpty) Text(p.telefon, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 4),
            Text(alt, style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }
}

class _Satir extends StatelessWidget {
  final IconData ikon;
  final String metin;
  final VoidCallback? onTap;
  final bool son;
  const _Satir(this.ikon, this.metin, this.onTap, {this.son = false});

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: son
                ? null
                : const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border, width: 0.5))),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(ikon, size: 20, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(metin, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text))),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ]),
          ),
        ),
      );
}

class _SifreDialog extends StatefulWidget {
  const _SifreDialog();

  @override
  State<_SifreDialog> createState() => _SifreDialogState();
}

class _SifreDialogState extends State<_SifreDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _hata;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _tamam() {
    if (_a.text.length < 6) {
      setState(() => _hata = 'Şifre en az 6 karakter olmalı.');
    } else if (_a.text != _b.text) {
      setState(() => _hata = 'Şifreler birbirini tutmuyor.');
    } else {
      Navigator.pop(context, _a.text);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Şifreyi değiştir'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _a,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(hintText: 'Yeni şifre'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _b,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Yeni şifre (tekrar)'),
              onSubmitted: (_) => _tamam(),
            ),
            if (_hata != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_hata!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          TextButton(onPressed: _tamam, child: const Text('Değiştir')),
        ],
      );
}

/// Ad soyad, telefon, kullanıcı türü ve il düzenleme.
class ProfilDuzenleEkrani extends StatefulWidget {
  final Profil profil;
  const ProfilDuzenleEkrani({super.key, required this.profil});

  @override
  State<ProfilDuzenleEkrani> createState() => _ProfilDuzenleEkraniState();
}

class _ProfilDuzenleEkraniState extends State<ProfilDuzenleEkrani> {
  late final _ad = TextEditingController(text: widget.profil.adSoyad);
  late final _telefon = TextEditingController(text: widget.profil.telefon);
  late String _tur = widget.profil.tur;
  late String _il = widget.profil.il;
  bool _bekle = false;
  String? _hata;

  @override
  void dispose() {
    _ad.dispose();
    _telefon.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    final sorun = Profil.denetle(adSoyad: _ad.text, telefon: _telefon.text);
    if (sorun != null) {
      setState(() => _hata = sorun);
      return;
    }
    setState(() {
      _bekle = true;
      _hata = null;
    });
    final h = await Hesap.profiliGuncelle(
        widget.profil.kopya(adSoyad: _ad.text.trim(), telefon: _telefon.text.trim(), tur: _tur, il: _il));
    if (!mounted) return;
    if (h == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _bekle = false;
        _hata = h;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final iller = [for (final p in AppScope.of(context).data.provinces) p.name]..sort(trKarsilastir);
    return Scaffold(
      appBar: AppBar(title: const Text('Profili düzenle', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: ListView(
        padding: sayfaBoslugu(context),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const FieldLabel('Ad soyad'),
              TextField(
                controller: _ad,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                decoration: const InputDecoration(hintText: 'Adınız ve soyadınız'),
              ),
              const FieldLabel('E-posta'),
              Text(widget.profil.eposta, style: const TextStyle(fontSize: 15, color: AppColors.muted)),
              const FieldLabel('Telefon (isteğe bağlı)'),
              TextField(
                controller: _telefon,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(hintText: '0 5xx xxx xx xx'),
              ),
              const FieldLabel('Kendinizi nasıl tanımlarsınız?'),
              ChoiceChips(options: Profil.turler, value: _tur, onChanged: (v) => setState(() => _tur = v)),
              const FieldLabel('Yaşadığınız il (isteğe bağlı)'),
              SelectField(
                title: 'İl seçin',
                value: _il.isEmpty ? null : _il,
                options: iller,
                onChanged: (v) => setState(() => _il = v),
              ),
              const SizedBox(height: 12),
              const GizlilikNotu('Bu bilgiler yalnızca hesabınızda saklanır ve paylaşılmaz.'),
            ]),
          ),
          if (_hata != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_hata!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.danger)),
            ),
          AppButton(_bekle ? 'Kaydediliyor…' : 'Kaydet', onPressed: _bekle ? null : _kaydet),
        ],
      ),
    );
  }
}

/// Türkçe alfabe sırasıyla karşılaştırma (Ç, Ğ, İ, Ö, Ş, Ü doğru yere düşer).
int trKarsilastir(String a, String b) {
  const sira = 'abcçdefgğhıijklmnoöprsştuüvyz';
  int k(String c) {
    final i = sira.indexOf(c);
    return i < 0 ? c.codeUnitAt(0) + 100 : i;
  }

  final x = trLower(a), y = trLower(b);
  for (var i = 0; i < x.length && i < y.length; i++) {
    final d = k(x[i]) - k(y[i]);
    if (d != 0) return d;
  }
  return x.length - y.length;
}
