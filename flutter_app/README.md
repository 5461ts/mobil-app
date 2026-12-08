# Değerim — Flutter sürümü

Expo (React Native) uygulamasının Flutter ile yeniden yazılmış hali. Aynı ekranlar,
aynı değerleme formülleri ve aynı veri (`assets/market.json`) kullanılır.

## Çalıştırma

```bash
cd flutter_app
flutter pub get
flutter run -d chrome      # web'de aç
flutter run                # bağlı Android / iOS cihazda aç
flutter test               # değerleme motoru testleri
flutter build web --release
```

## Yapı

```
lib/main.dart                 Uygulama, alt sekmeler, gezinme
lib/app_state.dart            Piyasa verisi + kayıtlı analizler (ChangeNotifier)
lib/data/market.dart          market.json modeli, KFE geçmişi, kaynak özeti
lib/engine/valuation.dart     Değerleme motoru (Expo sürümüyle aynı formüller)
lib/screens/                  Ana sayfa, Değerle, Rapor, Bölgeler, Portföy
lib/widgets/                  Form bileşenleri ve grafikler
lib/services/                 Cihazda kayıt (shared_preferences), uzaktan veri
test/valuation_test.dart      Expo sürümüyle aynı sonuçları doğrulayan testler
```

## Veri

`assets/market.json` depo kökündeki `npm run veri:guncelle` (veya `veri:offline`) ile
Expo uygulamasının verisiyle birlikte üretilir. Ayrıntılar için kök README'deki
*Gerçek veri* bölümüne bakın. Uzaktan güncelleme adresi: `lib/config.dart`.

> Not: Bu proje Flutter 3.50 ile oluşturuldu; Material bileşenleri `material_ui`
> paketinden gelir. FlutterFlow editörüne içe aktarılamaz.
