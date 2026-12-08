import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme.dart';
import '../widgets/ui.dart';

/// TKGM'nin resmi Parsel Sorgu uygulaması. Açık bir API'si olmadığından sayfa olduğu gibi gösterilir;
/// kullanıcı sorguladığı yüzölçümünü alttaki kutuya yazıp forma aktarır.
final parselSorguUrl = Uri.parse('https://parselsorgu.tkgm.gov.tr/');

/// Uygulama içinde açar; web sürümünde (WebView yok) yeni sekmede açar.
/// [hedef] verilirse (ör. "Yüzölçümü") girilen m² değeri döner.
Future<double?> parselSorguAc(BuildContext context, {String? hedef}) async {
  if (kIsWeb) {
    await launchUrl(parselSorguUrl, mode: LaunchMode.externalApplication);
    return null;
  }
  return Navigator.of(context).push<double>(
    MaterialPageRoute(builder: (_) => ParselSorguScreen(hedef: hedef)),
  );
}

class ParselSorguScreen extends StatefulWidget {
  final String? hedef;
  const ParselSorguScreen({super.key, this.hedef});

  @override
  State<ParselSorguScreen> createState() => _ParselSorguScreenState();
}

class _ParselSorguScreenState extends State<ParselSorguScreen> {
  late final WebViewController web;
  int yuzde = 0;
  double? alan;

  @override
  void initState() {
    super.initState();
    web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted) // harita uygulaması JS gerektirir
      ..setNavigationDelegate(NavigationDelegate(onProgress: (p) => setState(() => yuzde = p)))
      ..loadRequest(parselSorguUrl);
  }

  @override
  Widget build(BuildContext context) {
    final hedef = widget.hedef;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Parsel Sorgu (TKGM)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(tooltip: 'Yenile', onPressed: web.reload, icon: const Icon(Icons.refresh)),
        ],
        bottom: yuzde < 100
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(value: yuzde / 100, minHeight: 3),
              )
            : null,
      ),
      body: WebViewWidget(controller: web),
      bottomNavigationBar: hedef == null
          ? null
          : SafeArea(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('İl, ilçe, mahalle, ada ve parseli seçip sorgulayın; çıkan yüzölçümünü yazın.',
                      style: smallText),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: NumberField(
                        label: hedef,
                        initial: null,
                        suffix: 'm²',
                        hint: '$hedef (m²)',
                        onChanged: (n) => setState(() => alan = n),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 130,
                      child: AppButton('Forma aktar',
                          onPressed: (alan ?? 0) > 0 ? () => Navigator.of(context).pop(alan) : null),
                    ),
                  ]),
                ]),
              ),
            ),
      backgroundColor: AppColors.bg,
    );
  }
}
