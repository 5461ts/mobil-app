import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/services.dart' show DeviceOrientation, SystemChrome, rootBundle;
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'config.dart';
import 'data/market.dart';
import 'engine/valuation.dart';
import 'screens/account_screen.dart';
import 'screens/giris_screen.dart';
import 'screens/home_screen.dart';
import 'screens/region_screen.dart';
import 'screens/result_screen.dart';
import 'screens/saved_screen.dart';
import 'screens/valuation_screen.dart';
import 'services/bulut.dart';
import 'services/hata_kaydi.dart';
import 'services/remote_data.dart';
import 'theme.dart';
import 'widgets/logo.dart';

void main() {
  // Telefonun kendi açılış ekranı, logo görseli belleğe alınana dek ekranda kalır (birkaç ms);
  // sonra Flutter aynı görseli çizer, geçiş fark edilmez. Veri arka planda hazırlanır.
  WidgetsFlutterBinding.ensureInitialized().deferFirstFrame();
  // Beklenmeyen hatalar anonim olarak kaydedilir (services/hata_kaydi.dart, supabase/hatalar.sql)
  HataKaydi.kur();
  // Yayın derlemesinde bir bölüm çizilemezse gri kutu yerine anlaşılır bir mesaj gösterilir
  if (kReleaseMode) ErrorWidget.builder = (_) => const _CizimHatasi();
  // Telefonda dikey kullanılır (yatayda formlar sığmaz). Büyük ekranlı tablet/katlanabilirlerde
  // Android 16+ bunu yok sayabilir; o durumda düzen ortada telefon genişliğinde kalır (DegerimApp).
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const Baslangic());
}

class _CizimHatasi extends StatelessWidget {
  const _CizimHatasi();

  @override
  Widget build(BuildContext context) => const Material(
        color: Colors.transparent,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(
            child: Text(
              'Bu bölüm gösterilemedi. Lütfen geri dönüp tekrar deneyin.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B)),
            ),
          ),
        ),
      );
}

/// Logonun açılışta en az bu kadar görünmesi (telefonun kendi açılış ekranı süresine ek olarak).
const _enAzAcilis = Duration(milliseconds: 600);

class Baslangic extends StatefulWidget {
  const Baslangic({super.key});

  @override
  State<Baslangic> createState() => _BaslangicState();
}

class _BaslangicState extends State<Baslangic> {
  AppState? _state;
  bool _gorselIstendi = false;
  bool _ilkKareSerbest = false;

  @override
  void initState() {
    super.initState();
    _hazirla();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_gorselIstendi) return;
    _gorselIstendi = true;
    final yapilandirma = ImageConfiguration(bundle: rootBundle, devicePixelRatio: View.of(context).devicePixelRatio);
    final akis = acilisGorseli.resolve(yapilandirma);
    late final ImageStreamListener dinleyici;
    void serbest() {
      if (_ilkKareSerbest) return;
      _ilkKareSerbest = true;
      akis.removeListener(dinleyici);
      WidgetsBinding.instance.allowFirstFrame();
    }

    dinleyici = ImageStreamListener((_, _) => serbest(), onError: (_, _) => serbest());
    akis.addListener(dinleyici);
    Future<void>.delayed(const Duration(seconds: 1), serbest); // görsel gecikirse açılışı bekletme
  }

  Future<void> _hazirla() async {
    final sure = Stopwatch()..start();
    final market = MarketStore(await baslangicVerisi());
    final state = AppState(market);
    await state.loadSaved();
    // Hesap açıksa kayıtlı oturum açılıştan önce yüklenir; giriş ekranı bir an görünüp kaybolmasın
    await state.hesabiBaslat().timeout(const Duration(seconds: 4), onTimeout: () {});
    final kalan = _enAzAcilis - sure.elapsed;
    if (kalan > Duration.zero) await Future<void>.delayed(kalan);
    if (!mounted) return;
    setState(() => _state = state);
    // Ağ gerektirenler ana ekran açıldıktan sonra başlar
    refreshMarketData(market);
  }

  @override
  Widget build(BuildContext context) {
    final s = _state;
    return MediaQuery.fromView(
      view: View.of(context),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: s == null ? const AcilisEkrani() : DegerimApp(state: s),
      ),
    );
  }
}

class DegerimApp extends StatelessWidget {
  final AppState state;
  const DegerimApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) => AppScope(
        state: state,
        child: MaterialApp(
          title: 'Değerim',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          // Web'de geniş ekranda telefon genişliğinde ortalanır
          builder: (context, child) => ColoredBox(
            color: const Color(0xFFE2E8F0),
            child: Center(
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: child),
            ),
          ),
          home: const HesapKapisi(),
        ),
      );
}

/// Hesap sistemi açıksa (Supabase tanımlı) giriş zorunludur: giriş yapılmamışsa giriş ekranı,
/// yapılmışsa uygulama gösterilir. Çıkış yapılınca kendiliğinden giriş ekranına döner.
class HesapKapisi extends StatelessWidget {
  const HesapKapisi({super.key});

  @override
  Widget build(BuildContext context) {
    AppScope.of(context); // giriş/çıkışta yeniden çizilsin
    final giris = !Hesap.acik || Hesap.girisYapildi;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: giris ? const Shell(key: ValueKey('uygulama')) : const GirisEkrani(key: ValueKey('giris')),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  PropertyType valType = aktifTipler.first;
  int valKey = 0;
  String regionIl = 'İstanbul';

  void _startValuation(PropertyType t) => setState(() {
        valType = t;
        valKey++;
        tab = 1;
      });

  Future<void> _openResult(ValuationResult r) async {
    final next = await Navigator.of(context).push<PropertyType>(
      MaterialPageRoute(
        builder: (ctx) => ResultScreen(result: r, onNew: (t) => Navigator.of(ctx).pop(t)),
      ),
    );
    if (next != null) _startValuation(next);
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (tab) {
      0 => HomeScreen(
          onStart: _startValuation,
          onOpenRegion: (il) => setState(() {
            regionIl = il;
            tab = 2;
          }),
          onOpenResult: _openResult,
        ),
      1 => ValuationScreen(key: ValueKey(valKey), initialType: valType, onResult: _openResult),
      2 => RegionScreen(il: regionIl, onChangeIl: (il) => setState(() => regionIl = il)),
      4 when Hesap.acik => const AccountScreen(sekme: true),
      _ => SavedScreen(onOpen: _openResult, onNew: () => _startValuation(aktifTipler.first)),
    };

    return PopScope(
      // Android geri tuşu: önce ana sayfaya dön, sonra uygulamadan çık
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => tab = 0);
      },
      child: Scaffold(
        body: SafeArea(bottom: false, child: body),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppColors.card,
            border: Border(top: BorderSide(color: AppColors.border, width: 0.8)),
            boxShadow: [BoxShadow(color: Color(0x0A0B1726), blurRadius: 16, offset: Offset(0, -4))],
          ),
          child: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() {
              if (i == 1 && tab != 1) valKey++;
              tab = i;
            }),
            destinations: [
              const NavigationDestination(
                  icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Ana Sayfa'),
              const NavigationDestination(
                  icon: Icon(Icons.calculate_outlined), selectedIcon: Icon(Icons.calculate_rounded), label: 'Değerle'),
              const NavigationDestination(
                  icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map_rounded), label: 'Bölgeler'),
              const NavigationDestination(
                  icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder_rounded), label: 'Portföy'),
              if (Hesap.acik)
                const NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profil'),
            ],
          ),
        ),
      ),
    );
  }
}
