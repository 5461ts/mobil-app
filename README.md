# Değerim — Gayrimenkul Değer Analizi (Mobil Uygulama)

Daire, müstakil ev/villa, arsa ve tarla için **tahmini piyasa değeri**, bölge fiyat
analizi ve yatırım değerlendirmesi sunan React Native (Expo) mobil uygulaması.
iOS ve Android'de çalışır (web önizlemesi de mevcut).

## Özellikler

- **Değer analizi** — 4 gayrimenkul tipi için ayrı form:
  - *Daire / Müstakil:* brüt m², oda sayısı, bina yaşı, kat, ısıtma, manzara, site, asansör, otopark, havuz, bahçe payı
  - *Arsa:* imar durumu (konut, ticari, turizm, sanayi, imarsız), emsal (KAKS), köşe parsel, yol cephesi, altyapı, eğim, hisseli tapu, ada/parsel
  - *Tarla:* arazi niteliği (kuru/sulu/bağ-bahçe/zeytinlik/çayır), su kaynağı, toprak kalitesi, merkeze uzaklık, elektrik, yol, eğim; dönüm hesabı
- **Analiz raporu** — tahmini değer, alt/üst değer aralığı, güven skoru, m² birim fiyatı,
  bölge ortalamasıyla kıyas, değeri etkileyen faktörlerin tek tek etkisi (+/− %),
  6 yıllık fiyat geçmişi + 3 yıllık projeksiyon, kira ve amortisman (konut), yatırım skoru, paylaşma
- **Bölge analizi** — il/ilçe bazında konut, arsa, tarla m² fiyatları, yıllık değişim,
  kira getirisi, fiyat endeksi grafiği ve iller arası sıralama
- **Portföy** — analizleri cihazda kaydetme (AsyncStorage), toplam portföy değeri
- 15 il / 82 ilçe örnek veri seti

## Çalıştırma

```bash
npm install
npx expo start          # QR kodu telefondaki Expo Go uygulamasıyla okutun
npx expo start --web    # tarayıcıda önizleme
```

Mağaza derlemesi için: `npx eas-cli@latest build -p android` / `-p ios`.

## Proje yapısı

```
App.tsx                      Sekme navigasyonu, kayıt yönetimi
src/data/locations.ts        İl / ilçe fiyat veri seti
src/engine/valuation.ts      Değerleme motoru (hedonik çarpan modeli)
src/screens/                 Ana Sayfa, Değerle, Rapor, Bölgeler, Portföy
src/components/              Form bileşenleri ve grafikler
src/lib/                     Biçimlendirme ve yerel depolama
```

## Değerleme modeli

`Değer = Bölge m² fiyatı × Π(faktör çarpanları) × Alan`

Her özellik (bina yaşı, imar, emsal, su kaynağı vb.) bir çarpan üretir; büyük
alanlarda birim fiyatın düşmesi için ölçek etkisi uygulanır. Güven skoru girdi
tamlığına ve sonucun bölge ortalamasından sapmasına göre hesaplanır; değer aralığı
bu skora göre genişler.

## Gerçek veri entegrasyonu (yapılacaklar)

`src/data/locations.ts` içindeki rakamlar **gösterim amaçlı yaklaşık değerlerdir**.
Canlı ürün için önerilen kaynaklar:

- İlan sitelerinden toplanan güncel satış/kira ilanları (kendi backend'iniz üzerinden)
- TCMB Konut Fiyat Endeksi (EVDS API) ile il bazlı trend
- TKGM Parsel Sorgu ile ada/parsel → konum ve yüzölçümü
- Belediye imar durumu ve emlak vergisi rayiç değerleri
- Harita için `react-native-maps` ile parsel/ilçe ısı haritası

> Uygulamanın ürettiği değerler bilgilendirme amaçlıdır; SPK lisanslı değerleme
> raporu yerine geçmez.
