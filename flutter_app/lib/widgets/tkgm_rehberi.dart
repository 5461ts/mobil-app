import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/harita.dart';
import '../services/tkgm_dosya.dart';
import '../theme.dart';
import 'ui.dart';

/// TKGM Parsel Sorgu'daki parseli aynen almak için adım adım rehber.
/// Uygulama TKGM'ye bağlanmaz: sorguyu kullanıcı TKGM'nin kendi sayfasında yapar, indirdiği dosyayı burada seçer.
/// Dosya seçilip okunursa parsel bilgisi döner; vazgeçilirse null.
Future<ParselBilgisi?> tkgmRehberiniAc(BuildContext context) => showModalBottomSheet<ParselBilgisi>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const TkgmRehberi(),
);

/// Testlerde dosya seçici yerine kullanılacak içerik (null → gerçek dosya seçici).
Future<String?> Function()? tkgmDosyaSeciciTest;

class TkgmRehberi extends StatefulWidget {
  const TkgmRehberi({super.key});

  @override
  State<TkgmRehberi> createState() => _TkgmRehberiState();
}

class _TkgmRehberiState extends State<TkgmRehberi> {
  String? _hata;
  bool _okunuyor = false;

  Future<void> _tkgmAc() async {
    final ok = await launchUrl(tkgmParselSorguAdresi, mode: LaunchMode.externalApplication);
    if (!ok && mounted) setState(() => _hata = 'Tarayıcı açılamadı. Tarayıcıda parselsorgu.tkgm.gov.tr adresini açın.');
  }

  Future<String?> _dosyaIcerigi() async {
    if (tkgmDosyaSeciciTest case final f?) return f();
    final dosya = await FilePicker.pickFile(dialogTitle: 'TKGM parsel dosyası (GeoJSON / KML)');
    if (dosya == null) return null;
    return utf8.decode(await dosya.readAsBytes(), allowMalformed: true);
  }

  Future<void> _dosyaSec() async {
    setState(() {
      _hata = null;
      _okunuyor = true;
    });
    try {
      final icerik = await _dosyaIcerigi();
      if (icerik == null || !mounted) return;
      final p = tkgmDosyasiniOku(icerik);
      if (mounted) Navigator.of(context).pop(p);
    } on TkgmDosyaHatasi catch (e) {
      if (mounted) setState(() => _hata = e.mesaj);
    } catch (_) {
      if (mounted) {
        setState(() => _hata = 'Dosya okunamadı. TKGM\'de "İndir" → GeoJSON (ya da KML) ile indirdiğiniz dosyayı seçin.');
      }
    } finally {
      if (mounted) setState(() => _okunuyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Parseli TKGM'deki gibi aynen alın",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text),
            ),
            const SizedBox(height: 4),
            const Text(
              'Sınır, ada/parsel, nitelik ve tapudaki yüzölçümü TKGM kaydındaki gibi gelir.',
              style: smallText,
            ),
            const SizedBox(height: 16),
            const _Adim(1, "TKGM Parsel Sorgu'yu açın."),
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 12),
              child: AppButton("TKGM Parsel Sorgu'yu aç", kind: ButtonKind.outline, onPressed: _tkgmAc),
            ),
            const _Adim(2, 'Haritada parselinize dokunun ya da il, ilçe, mahalle, ada ve parsel numarasıyla arayın.'),
            const _Adim(
              3,
              'Açılan parsel bilgisinde "İndir"e dokunun ve GeoJSON\'u seçin (KML de olur). '
              'Dosya telefonunuzun İndirilenler klasörüne kaydedilir.',
            ),
            const _Adim(4, "Değerim'e geri dönün ve indirdiğiniz dosyayı seçin."),
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 8),
              child: _okunuyor
                  ? const Center(
                      child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()),
                    )
                  : AppButton('İndirdiğim dosyayı seç', onPressed: _dosyaSec),
            ),
            if (_hata != null)
              Padding(
                padding: const EdgeInsets.only(left: 40, bottom: 8),
                child: Text(_hata!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
              ),
            const SizedBox(height: 8),
            const Text(
              "Değerim TKGM'ye bağlanmaz; sorguyu TKGM'nin kendi sayfasında siz yaparsınız. "
              'Seçtiğiniz dosya yalnızca telefonunuzda okunur.',
              style: smallText,
            ),
          ],
        ),
      ),
    );
  }
}

class _Adim extends StatelessWidget {
  final int no;
  final String metin;
  const _Adim(this.no, this.metin);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
          child: Text(
            '$no',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(metin, style: const TextStyle(fontSize: 14, color: AppColors.text, height: 1.35)),
          ),
        ),
      ],
    ),
  );
}
