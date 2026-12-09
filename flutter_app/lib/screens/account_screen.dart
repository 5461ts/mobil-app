import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/bulut.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'about_screen.dart';

/// Giriş / kayıt ve hesap yönetimi. Raporlar giriş yapılınca buluta yedeklenir.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _eposta = TextEditingController();
  final _sifre = TextEditingController();
  final _kod = TextEditingController();
  bool _kayit = false;
  bool _kodGonderildi = false; // şifre sıfırlama: kod e-postaya gitti
  bool _bekle = false;
  String? _mesaj;
  bool _mesajHata = false;

  @override
  void dispose() {
    _eposta.dispose();
    _sifre.dispose();
    _kod.dispose();
    super.dispose();
  }

  Future<void> _calistir(Future<void> Function() f) async {
    setState(() {
      _bekle = true;
      _mesaj = null;
    });
    await f();
    if (mounted) setState(() => _bekle = false);
  }

  void _bildir(String? m, {bool hata = true}) => setState(() {
        _mesaj = m;
        _mesajHata = hata;
      });

  Future<void> _gonder() => _calistir(() async {
        final e = _eposta.text.trim(), s = _sifre.text;
        if (!e.contains('@') || s.length < 6) {
          _bildir('E-posta adresinizi ve en az 6 karakterli bir şifre girin.');
          return;
        }
        if (_kayit) {
          final r = await Hesap.kayitOl(e, s);
          if (r.hata != null) {
            _bildir(r.hata);
          } else if (r.dogrulamaGerekli) {
            _bildir('Hesabınız oluşturuldu. $e adresine gelen bağlantıya tıklayıp ardından giriş yapın.', hata: false);
            setState(() => _kayit = false);
          }
        } else {
          _bildir(await Hesap.girisYap(e, s));
        }
      });

  Future<void> _sifremiUnuttum() => _calistir(() async {
        final e = _eposta.text.trim();
        if (!e.contains('@')) {
          _bildir('Önce e-posta adresinizi yazın.');
          return;
        }
        final h = await Hesap.sifreSifirla(e);
        if (h == null) setState(() => _kodGonderildi = true);
        _bildir(h ?? '$e adresine 6 haneli bir kod gönderdik. Kodu ve yeni şifrenizi aşağıya yazın.', hata: h != null);
      });

  Future<void> _sifreyiDegistir() => _calistir(() async {
        if (_kod.text.trim().length < 6 || _sifre.text.length < 6) {
          _bildir('E-postadaki kodu ve en az 6 karakterli yeni şifrenizi girin.');
          return;
        }
        final h = await Hesap.yeniSifre(_eposta.text, _kod.text, _sifre.text);
        if (h == null) setState(() => _kodGonderildi = false);
        _bildir(h ?? 'Şifreniz değiştirildi, giriş yaptınız.', hata: h != null);
      });

  Future<void> _hesabiSil() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabınız silinsin mi?'),
        content: const Text('Hesabınız ve buluttaki tüm raporlarınız kalıcı olarak silinir. Bu işlem geri alınamaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kalıcı olarak sil', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (onay != true) return;
    await _calistir(() async {
      final h = await Hesap.hesabiSil();
      _bildir(h ?? 'Hesabınız silindi.', hata: h != null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final giris = Hesap.girisYapildi;
    return Scaffold(
      appBar: AppBar(title: const Text('Hesabım', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (giris) ...[
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.cloud_done_outlined, color: AppColors.success),
                  const SizedBox(width: 8),
                  Expanded(child: Text(Hesap.eposta ?? '', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                ]),
                const SizedBox(height: 8),
                Text(
                  app.senkronizeEdiliyor
                      ? 'Raporlar eşitleniyor…'
                      : app.senkronHatasi ?? '${app.saved.length} rapor hesabınızda yedekli. Başka bir telefondan giriş yaptığınızda da görünür.',
                  style: smallText,
                ),
              ]),
            ),
            AppButton('Şimdi eşitle', kind: ButtonKind.outline, onPressed: _bekle ? null : () => _calistir(app.senkronizeEt)),
            const SizedBox(height: 10),
            AppButton('Çıkış yap', kind: ButtonKind.outline, onPressed: _bekle ? null : () => _calistir(Hesap.cikisYap)),
            const SizedBox(height: 28),
            AppButton('Hesabımı sil', kind: ButtonKind.danger, onPressed: _bekle ? null : _hesabiSil),
            const SizedBox(height: 6),
            const Text('Hesabınız ve buluttaki raporlarınız kalıcı olarak silinir.', style: smallText, textAlign: TextAlign.center),
          ] else ...[
            PageHeader(
              _kayit ? 'Hesap oluştur' : 'Giriş yap',
              'Raporlarınız hesabınıza yedeklenir; telefon değişse de kaybolmaz.',
            ),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const FieldLabel('E-posta'),
                TextField(
                  controller: _eposta,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  decoration: const InputDecoration(hintText: 'ornek@eposta.com'),
                ),
                if (_kodGonderildi) ...[
                  const FieldLabel('E-postadaki kod'),
                  TextField(
                    controller: _kod,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    decoration: const InputDecoration(hintText: '6 haneli kod'),
                  ),
                ],
                FieldLabel(_kodGonderildi ? 'Yeni şifre' : 'Şifre'),
                TextField(
                  controller: _sifre,
                  obscureText: true,
                  autofillHints: [_kayit || _kodGonderildi ? AutofillHints.newPassword : AutofillHints.password],
                  decoration: const InputDecoration(hintText: 'En az 6 karakter'),
                  onSubmitted: (_) => _kodGonderildi ? _sifreyiDegistir() : _gonder(),
                ),
                if (_kayit && !_kodGonderildi)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Hesap oluşturarak Kullanım Koşulları\'nı kabul etmiş ve Gizlilik Politikası\'nı '
                      '(KVKK aydınlatma metni) okumuş olursunuz. Metinler bu sayfanın altındadır.',
                      style: smallText,
                    ),
                  ),
                const SizedBox(height: 16),
                if (_kodGonderildi)
                  AppButton(_bekle ? 'Bekleyin…' : 'Şifreyi değiştir', onPressed: _bekle ? null : _sifreyiDegistir)
                else
                  AppButton(_bekle ? 'Bekleyin…' : (_kayit ? 'Hesap oluştur' : 'Giriş yap'), onPressed: _bekle ? null : _gonder),
                if (!_kayit && !_kodGonderildi)
                  Center(child: TextButton(onPressed: _bekle ? null : _sifremiUnuttum, child: const Text('Şifremi unuttum'))),
              ]),
            ),
            Center(
              child: TextButton(
                onPressed: () => setState(() {
                  _kayit = !_kayit;
                  _kodGonderildi = false;
                  _mesaj = null;
                }),
                child: Text(_kayit ? 'Zaten hesabım var — giriş yap' : 'Hesabım yok — yeni hesap oluştur'),
              ),
            ),
          ],
          if (_mesaj != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_mesaj!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _mesajHata ? AppColors.danger : AppColors.success, fontSize: 13)),
            ),
          const SizedBox(height: 16),
          const Text(
            'E-posta adresiniz yalnızca giriş için kullanılır. Raporlarınızı yalnızca siz görebilirsiniz.',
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
        ],
      ),
    );
  }
}
