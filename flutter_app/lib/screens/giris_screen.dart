import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/bulut.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'about_screen.dart';

enum _Mod { giris, kayit, dogrula, sifirla }

/// Giriş gerektiren bir işlemden (rapor yedekleme, satış bildirme, Premium) önce çağrılır.
/// Giriş yapılmamışsa giriş sayfasını açar; giriş yapılınca sayfa kendiliğinden kapanır.
/// Hesap sistemi kapalıysa ya da giriş yapılmışsa hemen true döner.
Future<bool> girisIste(BuildContext context) async {
  if (!Hesap.acik || Hesap.girisYapildi) return true;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GirisEkrani(sayfa: true)));
  return Hesap.girisYapildi;
}

/// Giriş, kayıt ve şifre sıfırlama. Değer hesaplamak için giriş gerekmez; hesap yalnızca raporları
/// yedeklemek, satış bildirmek ve Premium için istenir.
/// - Profil sekmesinde (giriş yapılmamışken) sekme içeriği olarak gösterilir.
/// - [sayfa] true ise ([girisIste]) geri tuşlu ayrı sayfa olarak açılır ve giriş yapılınca kapanır.
class GirisEkrani extends StatefulWidget {
  final bool sayfa;
  const GirisEkrani({super.key, this.sayfa = false});

  @override
  State<GirisEkrani> createState() => _GirisEkraniState();
}

class _GirisEkraniState extends State<GirisEkrani> {
  final _ad = TextEditingController();
  final _eposta = TextEditingController();
  final _telefon = TextEditingController();
  final _sifre = TextEditingController();
  final _sifre2 = TextEditingController();
  final _kod = TextEditingController();
  _Mod _mod = _Mod.giris;
  String _tur = 'bireysel';
  bool _kosulOnay = false;
  bool _aydinlatmaOnay = false;
  bool _sifreGizli = true;
  bool _kodGonderildi = false;
  bool _bekle = false;
  String? _mesaj;
  bool _mesajHata = false;

  @override
  void dispose() {
    for (final c in [_ad, _eposta, _telefon, _sifre, _sifre2, _kod]) {
      c.dispose();
    }
    super.dispose();
  }

  void _modDegistir(_Mod m) => setState(() {
        _mod = m;
        _kodGonderildi = false;
        _mesaj = null;
        _sifre.clear();
        _sifre2.clear();
      });

  Future<void> _calistir(Future<void> Function() f) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _bekle = true;
      _mesaj = null;
    });
    await f();
    if (mounted) setState(() => _bekle = false);
  }

  void _bildir(String? m, {bool hata = true}) {
    if (mounted) {
      setState(() {
        _mesaj = m;
        _mesajHata = hata;
      });
    }
  }

  bool _epostaGecerli(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e);

  Future<void> _girisYap() => _calistir(() async {
        final e = _eposta.text.trim();
        if (!_epostaGecerli(e) || _sifre.text.isEmpty) {
          _bildir('E-posta adresinizi ve şifrenizi yazın.');
          return;
        }
        _bildir(await Hesap.girisYap(e, _sifre.text));
      });

  Future<void> _kayitOl() => _calistir(() async {
        final e = _eposta.text.trim();
        final sorun = Profil.denetle(adSoyad: _ad.text, telefon: _telefon.text) ??
            (!_epostaGecerli(e) ? 'Geçerli bir e-posta adresi yazın.' : null) ??
            (_sifre.text.length < 6 ? 'Şifre en az 6 karakter olmalı.' : null) ??
            (_sifre.text != _sifre2.text ? 'Şifreler birbirini tutmuyor.' : null) ??
            (!_kosulOnay ? 'Devam etmek için kullanım koşullarını kabul edin.' : null) ??
            (!_aydinlatmaOnay ? 'Devam etmek için gizlilik politikasını (KVKK aydınlatma metni) okuduğunuzu onaylayın.' : null);
        if (sorun != null) {
          _bildir(sorun);
          return;
        }
        final profil = Profil(adSoyad: _ad.text.trim(), eposta: e, telefon: _telefon.text.trim(), tur: _tur);
        final r = await Hesap.kayitOl(e, _sifre.text, profil: profil);
        if (r.hata != null) {
          _bildir(r.hata);
        } else if (r.dogrulamaGerekli) {
          _kod.clear();
          _modDegistir(_Mod.dogrula);
        }
      });

  Future<void> _dogrula() => _calistir(() async {
        if (_kod.text.trim().length < 6) {
          _bildir('E-postanıza gelen 6 haneli kodu yazın.');
          return;
        }
        _bildir(await Hesap.kayitDogrula(_eposta.text, _kod.text));
      });

  Future<void> _koduYenidenGonder() => _calistir(() async {
        final h = await Hesap.koduYenidenGonder(_eposta.text);
        _bildir(h ?? 'Yeni kod gönderildi. Gelen kutunuzu (ve gereksiz klasörünü) kontrol edin.', hata: h != null);
      });

  Future<void> _kodGonder() => _calistir(() async {
        final e = _eposta.text.trim();
        if (!_epostaGecerli(e)) {
          _bildir('Hesabınızın e-posta adresini yazın.');
          return;
        }
        final h = await Hesap.sifreSifirla(e);
        if (h == null) setState(() => _kodGonderildi = true);
        _bildir(h ?? '$e adresine 6 haneli bir kod gönderdik. Kodu ve yeni şifrenizi yazın.', hata: h != null);
      });

  Future<void> _yeniSifre() => _calistir(() async {
        if (_kod.text.trim().length < 6 || _sifre.text.length < 6) {
          _bildir('E-postadaki kodu ve en az 6 karakterli yeni şifrenizi yazın.');
          return;
        }
        _bildir(await Hesap.yeniSifre(_eposta.text, _kod.text, _sifre.text));
      });

  @override
  Widget build(BuildContext context) {
    AppScope.of(context); // giriş/çıkışta yeniden çizilsin
    if (widget.sayfa && Hesap.girisYapildi) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
      });
    }
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(children: [
        ListView(
        padding: EdgeInsets.zero,
        children: [
          _Ust(baslik: switch (_mod) {
            _Mod.giris => 'Hoş geldiniz',
            _Mod.kayit => 'Hesap oluşturun',
            _Mod.dogrula => 'E-postanızı doğrulayın',
            _Mod.sifirla => 'Şifrenizi yenileyin',
          }),
          Padding(
            padding: sayfaBoslugu(context, ust: 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Transform.translate(
                offset: const Offset(0, -24),
                child: AppCard(child: _form()),
              ),
              if (_mesaj != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_mesaj!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _mesajHata ? AppColors.danger : AppColors.success, fontSize: 13)),
                ),
              ..._altBaglantilar(),
            ]),
          ),
        ],
      ),
        if (widget.sayfa)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: BackButton(color: Colors.white, onPressed: () => Navigator.of(context).maybePop()),
            ),
          ),
      ]),
    );
  }

  Widget _form() {
    final sifreAlani = TextField(
      controller: _sifre,
      obscureText: _sifreGizli,
      autofillHints: [_mod == _Mod.giris ? AutofillHints.password : AutofillHints.newPassword],
      textInputAction: _mod == _Mod.kayit ? TextInputAction.next : TextInputAction.done,
      decoration: InputDecoration(
        hintText: _mod == _Mod.giris ? 'Şifreniz' : 'En az 6 karakter',
        suffixIcon: IconButton(
          tooltip: _sifreGizli ? 'Şifreyi göster' : 'Şifreyi gizle',
          icon: Icon(_sifreGizli ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _sifreGizli = !_sifreGizli),
        ),
      ),
      onSubmitted: (_) => switch (_mod) {
        _Mod.giris => _girisYap(),
        _Mod.sifirla => _yeniSifre(),
        _Mod.kayit || _Mod.dogrula => null,
      },
    );
    final epostaAlani = TextField(
      controller: _eposta,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      textInputAction: TextInputAction.next,
      decoration: const InputDecoration(hintText: 'ornek@eposta.com'),
    );

    return AutofillGroup(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_mod == _Mod.giris || _mod == _Mod.kayit) ...[
          _Sekmeler(kayit: _mod == _Mod.kayit, onDegis: (k) => _modDegistir(k ? _Mod.kayit : _Mod.giris)),
          const SizedBox(height: 4),
        ],
        switch (_mod) {
          _Mod.giris => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const FieldLabel('E-posta'),
              epostaAlani,
              const FieldLabel('Şifre'),
              sifreAlani,
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _bekle ? null : () => _modDegistir(_Mod.sifirla),
                  child: const Text('Şifremi unuttum'),
                ),
              ),
              AppButton(_bekle ? 'Bekleyin…' : 'Giriş yap', onPressed: _bekle ? null : _girisYap),
            ]),
          _Mod.kayit => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const FieldLabel('Ad soyad'),
              TextField(
                controller: _ad,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: 'Adınız ve soyadınız'),
              ),
              const FieldLabel('E-posta'),
              epostaAlani,
              const FieldLabel('Telefon (isteğe bağlı)'),
              TextField(
                controller: _telefon,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: '0 5xx xxx xx xx'),
              ),
              const FieldLabel('Kendinizi nasıl tanımlarsınız?'),
              ChoiceChips(
                options: Profil.turler,
                value: _tur,
                onChanged: (v) => setState(() => _tur = v),
              ),
              const FieldLabel('Şifre'),
              sifreAlani,
              const FieldLabel('Şifre (tekrar)'),
              TextField(
                controller: _sifre2,
                obscureText: _sifreGizli,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(hintText: 'Şifrenizi tekrar yazın'),
                onSubmitted: (_) => _kayitOl(),
              ),
              const SizedBox(height: 12),
              _Onay(
                deger: _kosulOnay,
                onDegis: (v) => setState(() => _kosulOnay = v),
                metin: 'Kullanım koşullarını okudum ve kabul ediyorum. ',
                baglanti: 'Kullanım koşulları',
                yasal: YasalMetin.kullanim,
              ),
              _Onay(
                deger: _aydinlatmaOnay,
                onDegis: (v) => setState(() => _aydinlatmaOnay = v),
                metin: 'Kişisel verilerimin işlenmesine ilişkin aydınlatma metnini okudum. ',
                baglanti: 'Gizlilik politikası (KVKK)',
                yasal: YasalMetin.gizlilik,
              ),
              const SizedBox(height: 12),
              AppButton(_bekle ? 'Bekleyin…' : 'Hesap oluştur', onPressed: _bekle ? null : _kayitOl),
            ]),
          _Mod.dogrula => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                '${_eposta.text.trim()} adresine 6 haneli bir kod gönderdik. Kodu aşağıya yazın; '
                'hesabınız açılır ve giriş yapılır.',
                style: const TextStyle(fontSize: 14, color: AppColors.text, height: 1.4),
              ),
              const FieldLabel('E-postadaki kod'),
              TextField(
                controller: _kod,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                decoration: const InputDecoration(hintText: '6 haneli kod'),
                onSubmitted: (_) => _dogrula(),
              ),
              const SizedBox(height: 16),
              AppButton(_bekle ? 'Bekleyin…' : 'Doğrula ve başla', onPressed: _bekle ? null : _dogrula),
              Wrap(alignment: WrapAlignment.center, children: [
                TextButton(onPressed: _bekle ? null : _koduYenidenGonder, child: const Text('Kodu yeniden gönder')),
                TextButton(
                  onPressed: _bekle ? null : () => _modDegistir(_Mod.kayit),
                  child: const Text('E-postayı düzelt'),
                ),
              ]),
            ]),
          _Mod.sifirla => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text(
                'Hesabınızın e-posta adresini yazın. Size 6 haneli bir kod göndereceğiz.',
                style: TextStyle(fontSize: 14, color: AppColors.text, height: 1.4),
              ),
              const FieldLabel('E-posta'),
              epostaAlani,
              if (_kodGonderildi) ...[
                const FieldLabel('E-postadaki kod'),
                TextField(
                  controller: _kod,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  decoration: const InputDecoration(hintText: '6 haneli kod'),
                ),
                const FieldLabel('Yeni şifre'),
                sifreAlani,
              ],
              const SizedBox(height: 16),
              if (_kodGonderildi)
                AppButton(_bekle ? 'Bekleyin…' : 'Şifreyi değiştir ve giriş yap',
                    onPressed: _bekle ? null : _yeniSifre)
              else
                AppButton(_bekle ? 'Bekleyin…' : 'Kod gönder', onPressed: _bekle ? null : _kodGonder),
              TextButton(
                onPressed: _bekle ? null : () => _modDegistir(_Mod.giris),
                child: const Text('Girişe dön'),
              ),
            ]),
        },
      ]),
    );
  }

  List<Widget> _altBaglantilar() => [
        const Text(
          'Değer hesaplamak için hesap gerekmez. Hesapla raporlarınız yedeklenir, telefonunuz değişse de '
          'kaybolmaz; gerçek satış bildirebilir ve Premium\'a geçebilirsiniz. Bilgilerinizi yalnızca siz görebilirsiniz.',
          style: smallText,
          textAlign: TextAlign.center,
        ),
        Wrap(alignment: WrapAlignment.center, children: [
          TextButton(
            onPressed: () => yasalMetniAc(context, YasalMetin.gizlilik),
            child: const Text('Gizlilik politikası'),
          ),
          TextButton(
            onPressed: () => yasalMetniAc(context, YasalMetin.kullanim),
            child: const Text('Kullanım koşulları'),
          ),
        ]),
        SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
      ];
}

/// Koyu yeşil üst bant: logo ve başlık.
class _Ust extends StatelessWidget {
  final String baslik;
  const _Ust({required this.baslik});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: AppGradients.authHeader,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
        ),
        padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 28, 24, 54),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.5),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset('assets/ikon.png', width: 72, height: 72),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Değerim',
            style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.6),
          ),
          const SizedBox(height: 5),
          Text(
            baslik,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFD2F5EA), fontSize: 15, fontWeight: FontWeight.w500),
          ),
        ]),
      );
}

/// "Giriş yap | Kayıt ol" seçici.
class _Sekmeler extends StatelessWidget {
  final bool kayit;
  final ValueChanged<bool> onDegis;
  const _Sekmeler({required this.kayit, required this.onDegis});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: AppColors.track, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          for (final (k, ad) in [(false, 'Giriş yap'), (true, 'Kayıt ol')])
            Expanded(
              child: Semantics(
                button: true,
                selected: k == kayit,
                child: Container(
                  decoration: k == kayit
                      ? BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: const [BoxShadow(color: Color(0x120B1726), blurRadius: 8, offset: Offset(0, 2))],
                        )
                      : null,
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () => onDegis(k),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Text(ad,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: k == kayit ? AppColors.primaryDark : AppColors.muted,
                            )),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Kayıt formundaki onay satırı (kullanım koşulları ve KVKK aydınlatma metni ayrı ayrı onaylanır).
class _Onay extends StatelessWidget {
  final bool deger;
  final ValueChanged<bool> onDegis;
  final String metin;
  final String baglanti;
  final YasalMetin yasal;
  const _Onay({
    required this.deger,
    required this.onDegis,
    required this.metin,
    required this.baglanti,
    required this.yasal,
  });

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Checkbox(value: deger, onChanged: (v) => onDegis(v ?? false), visualDensity: VisualDensity.compact),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(children: [
              Text(metin, style: const TextStyle(fontSize: 13, color: AppColors.text, height: 1.35)),
              InkWell(
                onTap: () => yasalMetniAc(context, yasal),
                child: Text(baglanti,
                    style: const TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ]);
}
