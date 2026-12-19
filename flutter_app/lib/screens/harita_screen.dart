import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/harita.dart';
import '../services/tkgm_dosya.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/tkgm_rehberi.dart';
import '../widgets/ui.dart';

/// Harita ekranının sonucu: çizilen (ya da TKGM dosyasından alınan) sınır ve varsa TKGM parsel bilgisi.
class HaritaSonucu {
  final List<(double, double)> sinir;
  final ParselBilgisi? tkgm;
  const HaritaSonucu(this.sinir, [this.tkgm]);
}

/// Parseli haritada işaretleme: kullanıcı köşelere dokunarak sınırı çizer, alan ve konum hesaplanır.
/// TKGM'ye bağlanmaz; TKGM dosyasından gelen sınır varsa başlangıçta gösterilir.
/// Sonuç: [HaritaSonucu] ya da vazgeçilirse null.
class HaritaEkrani extends StatefulWidget {
  final List<(double, double)>? sinir;

  /// Sınır yoksa haritanın açılışta aranacağı yer, ör. "Gölbaşı, Ankara"
  final String? baslangicYeri;

  const HaritaEkrani({super.key, this.sinir, this.baslangicYeri});

  @override
  State<HaritaEkrani> createState() => _HaritaEkraniState();
}

const _turkiyeMerkezi = LatLng(39.0, 35.2);
const _cizgi = Color(0xFFF2A33A);

class _HaritaEkraniState extends State<HaritaEkrani> {
  final _harita = MapController();
  final _arama = TextEditingController();
  late final List<LatLng> _koseler = [for (final (e, b) in widget.sinir ?? const <(double, double)>[]) LatLng(e, b)];
  HaritaKatmani _katman = varsayilanKatman;
  bool _araniyor = false;
  bool _konumAliniyor = false;
  LatLng? _konum;
  ParselBilgisi? _tkgm; // TKGM dosyasından alınan parsel (sınır ondan geldiyse)

  @override
  void initState() {
    super.initState();
    final yer = widget.baslangicYeri;
    if (_koseler.isEmpty && yer != null && yer.trim().isNotEmpty) {
      // Harita çizildikten sonra ilçeye git (tek arama; kullanıcı beklemez)
      WidgetsBinding.instance.addPostFrameCallback((_) => _ara(yer, sessiz: true));
    }
  }

  @override
  void dispose() {
    _arama.dispose();
    _harita.dispose();
    super.dispose();
  }

  double get _alan => _koseler.length < 3 ? 0 : jeodezikAlan([for (final k in _koseler) (k.latitude, k.longitude)]);

  void _mesaj(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _ara(String metin, {bool sessiz = false}) async {
    if (metin.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _araniyor = true);
    try {
      final sonuc = await yerAra(metin);
      if (!mounted) return;
      if (sonuc.isEmpty) {
        if (!sessiz) _mesaj('"$metin" bulunamadı. Mahalle ya da köy adını ilçe ile birlikte yazın.');
      } else if (sonuc.length == 1 || sessiz) {
        _git(sonuc.first);
      } else {
        final secilen = await showModalBottomSheet<YerSonucu>(
          context: context,
          showDragHandle: true,
          builder: (c) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final s in sonuc)
                  ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(s.ad, maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () => Navigator.pop(c, s),
                  ),
              ],
            ),
          ),
        );
        if (secilen != null) _git(secilen);
      }
    } on HaritaHatasi catch (e) {
      if (!sessiz && mounted) _mesaj(e.mesaj);
    } finally {
      if (mounted) setState(() => _araniyor = false);
    }
  }

  void _git(YerSonucu s) {
    final k = s.kutu;
    if (k != null && (k[1] - k[0]).abs() > 0.0005) {
      _harita.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(LatLng(k[0], k[2]), LatLng(k[1], k[3])),
          padding: const EdgeInsets.all(24),
          maxZoom: 17,
        ),
      );
    } else {
      _harita.move(LatLng(s.enlem, s.boylam), 17);
    }
  }

  Future<void> _konumumaGit() async {
    setState(() => _konumAliniyor = true);
    try {
      final (e, b) = await konumAl();
      if (!mounted) return;
      setState(() => _konum = LatLng(e, b));
      _harita.move(LatLng(e, b), 18);
    } on HaritaHatasi catch (e) {
      if (mounted) _mesaj(e.mesaj);
    } finally {
      if (mounted) setState(() => _konumAliniyor = false);
    }
  }

  /// TKGM rehberini açar; seçilen dosyadaki sınırı haritaya aynen çizer.
  Future<void> _tkgmdenAl() async {
    final p = await tkgmRehberiniAc(context);
    if (p == null || !mounted) return;
    final sinir = p.enBuyukSinir;
    if (sinir == null) {
      _mesaj("Dosyada parsel sınırı yok. TKGM'de \"İndir\" → GeoJSON ile yeniden indirin.");
      return;
    }
    setState(() {
      _koseler
        ..clear()
        ..addAll([for (final (e, b) in sinir) LatLng(e, b)]);
      _tkgm = p;
    });
    _harita.fitCamera(CameraFit.coordinates(coordinates: _koseler, padding: const EdgeInsets.all(48), maxZoom: 18));
  }

  @override
  Widget build(BuildContext context) {
    final alan = _alan;
    final bas = _koseler.isNotEmpty;
    return Scaffold(
      // Klavye arama kutusunun altındaki haritayı kapatır, düzeni sıkıştırmaz
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Parseli haritada işaretle', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          if (uyduVar)
            IconButton(
              tooltip: _katman == HaritaKatmani.uydu ? 'Harita görünümü' : 'Uydu görünümü',
              icon: Icon(_katman == HaritaKatmani.uydu ? Icons.map_outlined : Icons.satellite_alt_outlined),
              onPressed: () =>
                  setState(() => _katman = _katman == HaritaKatmani.uydu ? HaritaKatmani.harita : HaritaKatmani.uydu),
            ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, kutu) => Column(
          children: [
            // Yer arama
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: TextField(
                controller: _arama,
                textInputAction: TextInputAction.search,
                onSubmitted: _ara,
                decoration: InputDecoration(
                  hintText: 'Mahalle, köy, ilçe ara…',
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.field,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _araniyor
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : IconButton(
                          tooltip: 'Ara',
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: () => _ara(_arama.text),
                        ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _harita,
                    options: MapOptions(
                      initialCenter: _turkiyeMerkezi,
                      initialZoom: 5.5,
                      initialCameraFit: _koseler.length >= 2
                          ? CameraFit.coordinates(coordinates: _koseler, padding: const EdgeInsets.all(48), maxZoom: 18)
                          : null,
                      minZoom: 4,
                      maxZoom: 20,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                      onTap: (_, p) => setState(() => _koseler.add(p)),
                    ),
                    children: [
                      haritaKarolari(_katman),
                      if (_koseler.length >= 3)
                        PolygonLayer(
                          polygons: [
                            Polygon(
                              points: _koseler,
                              color: _cizgi.withValues(alpha: 0.25),
                              borderColor: _cizgi,
                              borderStrokeWidth: 3,
                            ),
                          ],
                        )
                      else if (_koseler.length == 2)
                        PolylineLayer(
                          polylines: [Polyline(points: _koseler, color: _cizgi, strokeWidth: 3)],
                        ),
                      MarkerLayer(
                        markers: [
                          for (final (i, k) in _koseler.indexed)
                            Marker(
                              point: k,
                              width: 22,
                              height: 22,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: i == _koseler.length - 1 ? _cizgi : Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: _cizgi, width: 3),
                                ),
                              ),
                            ),
                          if (_konum != null)
                            Marker(
                              point: _konum!,
                              width: 20,
                              height: 20,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 3),
                                ),
                              ),
                            ),
                        ],
                      ),
                      SimpleAttributionLayer(
                        alignment: Alignment.bottomLeft,
                        builder: (_) => GestureDetector(
                          onTap: () => launchUrl(_katman.kaynakAdresi),
                          child: Text(
                            _katman == HaritaKatmani.harita
                                ? _katman.kaynak
                                : '${_katman.kaynak} · Arama: © OpenStreetMap',
                            style: const TextStyle(fontSize: 11, decoration: TextDecoration.underline),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Sağdaki düğmeler
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Column(
                      children: [
                        _YuvarlakDugme(
                          ipucu: 'Konumuma git',
                          ikon: Icons.my_location,
                          bekliyor: _konumAliniyor,
                          onTap: _konumumaGit,
                        ),
                        const SizedBox(height: 8),
                        _YuvarlakDugme(
                          ipucu: 'Son köşeyi geri al',
                          ikon: Icons.undo,
                          onTap: bas ? () => setState(_koseler.removeLast) : null,
                        ),
                        const SizedBox(height: 8),
                        _YuvarlakDugme(
                          ipucu: 'Çizimi temizle',
                          ikon: Icons.delete_outline,
                          onTap: bas
                              ? () => setState(() {
                                  _koseler.clear();
                                  _tkgm = null;
                                })
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Alt panel: yönerge / alan + onay. Alçak ekranda (yatay, büyük yazı) kaydırılır, harita kaybolmaz.
            Material(
              color: AppColors.card,
              elevation: 8,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: kutu.maxHeight * 0.45),
                child: SingleChildScrollView(
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_koseler.length < 3)
                            Text(
                              _koseler.isEmpty
                                  ? 'Parselinizi bulun (arama, konum ya da yakınlaştırma), sonra köşelerine sırayla dokunun.'
                                  : 'Köşelere dokunmaya devam edin (en az 3 köşe). ${_koseler.length} köşe işaretlendi.',
                              style: const TextStyle(fontSize: 14, color: AppColors.text),
                            )
                          else ...[
                            Text(
                              'Alan: ${sayi(alan)} m²  ·  ${donum(alan)} dönüm',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.text),
                            ),
                            if (_tkgm case final t?)
                              Text(
                                [
                                  'TKGM parseli',
                                  if (t.ada != null || t.parsel != null)
                                    'Ada ${t.ada ?? '—'} / Parsel ${t.parsel ?? '—'}',
                                  if (t.alan != null && !t.alanHesaplandi) 'Tapu alanı ${sayi(t.alan!)} m²',
                                ].join(' · '),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              )
                            else
                              Text(
                                '${_koseler.length} köşe · Yaklaşık ölçümdür; tapudaki yüzölçümü esastır.',
                                style: smallText,
                              ),
                          ],
                          const SizedBox(height: 10),
                          AppButton(
                            'Bu sınırı kullan',
                            onPressed: _koseler.length >= 3
                                ? () => Navigator.of(context)
                                      .pop(HaritaSonucu([for (final k in _koseler) (k.latitude, k.longitude)], _tkgm))
                                : null,
                          ),
                          const SizedBox(height: 8),
                          AppButton("TKGM'den parseli aynen al", kind: ButtonKind.outline, onPressed: _tkgmdenAl),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _YuvarlakDugme extends StatelessWidget {
  final String ipucu;
  final IconData ikon;
  final VoidCallback? onTap;
  final bool bekliyor;
  const _YuvarlakDugme({required this.ipucu, required this.ikon, required this.onTap, this.bekliyor = false});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: ipucu,
    child: Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: bekliyor ? null : onTap,
        child: SizedBox.square(
          dimension: 46,
          child: Center(
            child: bekliyor
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(ikon, color: onTap == null ? AppColors.muted.withValues(alpha: 0.5) : AppColors.text),
          ),
        ),
      ),
    ),
  );
}

/// Raporda ve formda parsel sınırını gösteren küçük, dokunulmaz harita.
class ParselOnizleme extends StatelessWidget {
  final List<(double, double)> sinir;
  final double yukseklik;

  /// Ek işaretler (enlem, boylam, renk); varsa harita hepsini gösterecek şekilde uzaklaşır
  final List<(double, double, Color)> isaretler;
  const ParselOnizleme({super.key, required this.sinir, this.yukseklik = 170, this.isaretler = const []});

  @override
  Widget build(BuildContext context) {
    final noktalar = [for (final (e, b) in sinir) LatLng(e, b)];
    final hepsi = [...noktalar, for (final (e, b, _) in isaretler) LatLng(e, b)];
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: yukseklik,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: noktalar.first,
            initialZoom: 16,
            initialCameraFit: CameraFit.coordinates(coordinates: hepsi, padding: const EdgeInsets.all(28), maxZoom: 18),
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
          ),
          children: [
            haritaKarolari(varsayilanKatman),
            PolygonLayer(
              polygons: [
                Polygon(
                  points: noktalar,
                  color: _cizgi.withValues(alpha: 0.25),
                  borderColor: _cizgi,
                  borderStrokeWidth: 3,
                ),
              ],
            ),
            if (isaretler.isNotEmpty)
              MarkerLayer(
                markers: [
                  for (final (e, b, renk) in isaretler)
                    Marker(
                      point: LatLng(e, b),
                      width: 16,
                      height: 16,
                      child: Container(
                        decoration: BoxDecoration(
                          color: renk,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                      ),
                    ),
                ],
              ),
            SimpleAttributionLayer(builder: (_) => Text(varsayilanKatman.kaynak, style: const TextStyle(fontSize: 10))),
          ],
        ),
      ),
    );
  }
}
