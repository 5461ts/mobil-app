import 'package:material_ui/material_ui.dart';

import 'data/market.dart';
import 'engine/valuation.dart';
import 'services/storage.dart';

/// Uygulama durumu: piyasa verisi + kayıtlı analizler.
class AppState extends ChangeNotifier {
  final MarketStore market;
  List<ValuationResult> saved = [];

  AppState(this.market) {
    market.addListener(notifyListeners);
  }

  MarketData get data => market.data;

  Future<void> loadSaved() async {
    saved = await SavedStore.load();
    notifyListeners();
  }

  bool isSaved(ValuationResult r) => saved.any((s) => s.id == r.id);

  void save(ValuationResult r) {
    if (isSaved(r)) return;
    saved = [r, ...saved];
    SavedStore.save(saved);
    notifyListeners();
  }

  void remove(ValuationResult r) {
    saved = saved.where((s) => s.id != r.id).toList();
    SavedStore.save(saved);
    notifyListeners();
  }

  @override
  void dispose() {
    market.removeListener(notifyListeners);
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
