import 'package:material_ui/material_ui.dart';

/// Açılış ekranı zemini. scripts/ikon-uret.py içindeki ACILIS_ZEMIN ve
/// ios/Runner/Base.lproj/LaunchScreen.storyboard ile aynı olmalı; yoksa geçişte renk sıçrar.
const acilisZemini = Color(0xFF07342E);

/// Logo, ad ve slogan tek görselde (scripts/ikon-uret.py → assets/acilis.png, 2.0x, 3.0x).
/// Telefonun kendi açılış ekranındaki görselin aynısıdır; geçiş fark edilmez.
const acilisGorseli = AssetImage('assets/acilis.png');

/// Uygulama açılırken, veri hazırlanana dek gösterilen ekran.
class AcilisEkrani extends StatelessWidget {
  const AcilisEkrani({super.key});

  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: acilisZemini,
        child: Center(
          child: Image(image: acilisGorseli, width: 288, height: 288, gaplessPlayback: true),
        ),
      );
}
