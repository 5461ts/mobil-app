import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import 'data/market.dart';
import 'engine/valuation.dart';
import 'services/abonelik.dart';
import 'services/bulut.dart';
import 'services/storage.dart';

/// Uygulama durumu: piyasa verisi + kayıtlı analizler (+ giriş yapıldıysa buluttaki kopyaları).
class AppState extends ChangeNotifier {
  final MarketStore market;
  List<ValuationResult> saved = [];

  /// Çevrimdışıyken silinip buluttan henüz silinemeyenler
  Set<String> _silinenler = {};
  bool senkronizeEdiliyor = false;
  String? senkronHatasi;
  StreamSubscription<Object?>? _authSub;

  AppState(this.market) {
    market.addListener(notifyListeners);
  }

  MarketData get data => market.data;

  Future<void> loadSaved() async {
    saved = await SavedStore.load();
    _silinenler = await SilinenlerDeposu.oku();
    notifyListeners();
  }

  /// Hesap sistemini başlatır; giriş/çıkışları dinler.
  Future<void> hesabiBaslat() async {
    if (!Hesap.acik) {
      unawaited(Abonelik.kullaniciDegisti(null));
      return;
    }
    try {
      await Hesap.baslat();
    } catch (_) {
      return; // sunucuya ulaşılamazsa uygulama cihazda çalışmaya devam eder
    }
    _authSub = Hesap.degisiklikler.listen((s) async {
      switch (s.event) {
        case AuthChangeEvent.initialSession:
        case AuthChangeEvent.signedIn:
          // Premium üyelik hesaba bağlıdır; başka telefonda aynı hesapla girince de açık olur
          unawaited(Abonelik.kullaniciDegisti(Hesap.kullaniciId));
          if (Hesap.girisYapildi) await senkronizeEt();
        case AuthChangeEvent.signedOut:
          unawaited(Abonelik.kullaniciDegisti(null));
          // Raporlar hesapta durur; cihazda başka hesaba karışmasın diye temizlenir
          saved = [];
          _silinenler = {};
          await SavedStore.save(saved);
          await SilinenlerDeposu.yaz(_silinenler);
        default:
          break;
      }
      notifyListeners();
    });
  }

  Future<void> senkronizeEt() async {
    final depo = Hesap.depo;
    if (depo == null || senkronizeEdiliyor) return;
    senkronizeEdiliyor = true;
    senkronHatasi = null;
    notifyListeners();
    try {
      saved = await senkronize(yerel: saved, silinenler: _silinenler, depo: depo);
      _silinenler = {};
      await SavedStore.save(saved);
      await SilinenlerDeposu.yaz(_silinenler);
    } catch (_) {
      senkronHatasi = 'Raporlar şu an buluta eşitlenemedi; internet gelince tekrar denenecek.';
    }
    senkronizeEdiliyor = false;
    notifyListeners();
  }

  bool isSaved(ValuationResult r) => saved.any((s) => s.id == r.id);

  void save(ValuationResult r) {
    if (isSaved(r)) return;
    saved = [r, ...saved];
    SavedStore.save(saved);
    notifyListeners();
    // Başarısız olursa bir sonraki senkronizasyonda yüklenir
    Hesap.depo?.kaydet(r).catchError((_) {});
  }

  void remove(ValuationResult r) {
    saved = saved.where((s) => s.id != r.id).toList();
    SavedStore.save(saved);
    notifyListeners();
    final depo = Hesap.depo;
    if (depo != null) {
      depo.sil(r.id).catchError((_) {
        _silinenler.add(r.id);
        SilinenlerDeposu.yaz(_silinenler);
      });
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    market.removeListener(notifyListeners);
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
