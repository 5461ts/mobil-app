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

## Mağaza yayını

Rehber: [../yayin/YAYIN-REHBERI.md](../yayin/YAYIN-REHBERI.md). Kısaca:
- Yayın bilgileri (destek e-postası, yayıncı adı): `lib/config.dart` sonu.
- Yasal metinler: `assets/yasal/*.md` — uygulama içinde (Ana sayfa → (i)) ve web'de aynı metin gösterilir.
- Android imzası: `android/key.properties` varsa yükleme anahtarı, yoksa debug anahtarı (`android/app/build.gradle.kts`).
- iOS imzası: GitHub derlemesi `ios/Flutter/Signing.xcconfig` dosyasını oluşturur; `Release.xcconfig` bunu varsa içeri alır.
- Simgeler: depo kökünden `python scripts/ikon-uret.py`.

## Veri

`assets/market.json` depo kökündeki `npm run veri:guncelle` (veya `veri:offline`) ile
Expo uygulamasının verisiyle birlikte üretilir. Ayrıntılar için kök README'deki
*Gerçek veri* bölümüne bakın. Uzaktan güncelleme adresi: `lib/config.dart`.

> Not: Bu proje Flutter 3.50 ile oluşturuldu; Material bileşenleri `material_ui`
> paketinden gelir. FlutterFlow editörüne içe aktarılamaz.
