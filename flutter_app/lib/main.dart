import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'config.dart';
import 'data/market.dart';
import 'engine/valuation.dart';
import 'screens/home_screen.dart';
import 'screens/region_screen.dart';
import 'screens/result_screen.dart';
import 'screens/saved_screen.dart';
import 'screens/valuation_screen.dart';
import 'services/remote_data.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final market = MarketStore(await MarketData.loadBundled());
  final state = AppState(market);
  runApp(DegerimApp(state: state));
  await state.loadSaved();
  state.hesabiBaslat();
  refreshMarketData(market);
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
          home: const Shell(),
        ),
      );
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
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() {
            if (i == 1 && tab != 1) valKey++;
            tab = i;
          }),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Ana Sayfa'),
            NavigationDestination(
                icon: Icon(Icons.calculate_outlined), selectedIcon: Icon(Icons.calculate), label: 'Değerle'),
            NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Bölgeler'),
            NavigationDestination(
                icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder), label: 'Portföy'),
          ],
        ),
      ),
    );
  }
}
