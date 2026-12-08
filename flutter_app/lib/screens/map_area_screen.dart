import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../data/il_merkezleri.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/ui.dart';

/// Haritada köşelere dokunarak çizilen çokgenin alanı (m²).
/// Küresel yaklaşım (Leaflet/Google geodesicArea ile aynı formül); parsel ölçeğinde hata < %0,5.
double cokgenAlani(List<LatLng> p) {
  if (p.length < 3) return 0;
  const r = 6378137.0;
  double rad(double d) => d * math.pi / 180;
  var t = 0.0;
  for (var i = 0; i < p.length; i++) {
    final a = p[i], b = p[(i + 1) % p.length];
    t += rad(b.longitude - a.longitude) * (2 + math.sin(rad(a.latitude)) + math.sin(rad(b.latitude)));
  }
  return (t * r * r / 2).abs();
}

/// Kullanıcı arazinin köşelerine dokunur, alan hesaplanır ve forma döner.
class MapAreaScreen extends StatefulWidget {
  final String il;
  final String hedef; // "Yüzölçümü" ya da "Bahçe / arsa payı"
  const MapAreaScreen({super.key, required this.il, required this.hedef});

  @override
  State<MapAreaScreen> createState() => _MapAreaScreenState();
}

class _MapAreaScreenState extends State<MapAreaScreen> {
  final noktalar = <LatLng>[];

  @override
  Widget build(BuildContext context) {
    final alan = cokgenAlani(noktalar);
    final hazir = noktalar.length >= 3;

    return Scaffold(
      appBar: AppBar(title: const Text('Haritada alan ölç', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: Stack(children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: ilMerkezi(widget.il),
            initialZoom: 13,
            onTap: (_, p) => setState(() => noktalar.add(p)),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.degerim.degerim',
            ),
            if (noktalar.length >= 2)
              PolygonLayer(polygons: [
                Polygon(
                  points: noktalar,
                  color: AppColors.primary.withValues(alpha: 0.25),
                  borderColor: AppColors.primary,
                  borderStrokeWidth: 3,
                ),
              ]),
            MarkerLayer(markers: [
              for (final (i, n) in noktalar.indexed)
                Marker(
                  point: n,
                  width: 22,
                  height: 22,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary, width: 3),
                    ),
                    child: Text('${i + 1}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
                  ),
                ),
            ]),
            SimpleAttributionLayer.singleLink(text: '© OpenStreetMap katkıcıları'),
          ],
        ),
        // Üst bilgi kartı
        Positioned(
          left: 12,
          right: 12,
          top: 12,
          child: Material(
            elevation: 3,
            borderRadius: BorderRadius.circular(14),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: hazir
                  ? Semantics(
                      liveRegion: true,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${sayi(alan)} m²',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.text)),
                        Text('${donum(alan)} dönüm · ${noktalar.length} köşe', style: smallText),
                      ]),
                    )
                  : Text(
                      noktalar.isEmpty
                          ? 'Arazinin köşelerine sırayla dokunun. Yakınlaştırmak için iki parmakla büyütün.'
                          : '${noktalar.length} köşe seçildi — en az 3 köşe gerekli.',
                      style: const TextStyle(fontSize: 14, color: AppColors.text),
                    ),
            ),
          ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(children: [
            IconButton(
              tooltip: 'Son köşeyi geri al',
              onPressed: noktalar.isEmpty ? null : () => setState(noktalar.removeLast),
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: 'Temizle',
              onPressed: noktalar.isEmpty ? null : () => setState(noktalar.clear),
              icon: const Icon(Icons.delete_outline),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppButton(
                hazir ? '${widget.hedef}: ${sayi(alan)} m² kullan' : 'En az 3 köşe seçin',
                onPressed: hazir ? () => Navigator.of(context).pop(alan.roundToDouble()) : null,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
