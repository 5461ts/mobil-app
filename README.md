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
- TCMB Konut Fiyat Endeksi entegrasyonu ve CSV ile güncellenebilir ilçe fiyatları (bkz. *Gerçek veri*)

## Mağazada yayınlama

Google Play ve App Store'a gönderilecek sürüm `flutter_app/` klasöründeki Flutter uygulamasıdır.
Adım adım rehber: **[yayin/YAYIN-REHBERI.md](yayin/YAYIN-REHBERI.md)** · Mağaza metinleri ve form cevapları:
[yayin/MAGAZA-METINLERI.md](yayin/MAGAZA-METINLERI.md) · Görseller: `yayin/gorseller/`.

| İş akışı | Ne üretir |
|---|---|
| `build-aab.yml` — Google Play paketi (AAB) | Yükleme anahtarıyla imzalı `.aab` (Play Console'a yüklenir) |
| `ios-appstore.yml` — App Store (TestFlight) | İmzalı `.ipa`, App Store Connect'e otomatik yüklenir |
| `yasal-sayfalar.yml` | Gizlilik politikası, kullanım koşulları ve hesap silme sayfaları (GitHub Pages) |
| `build-apk.yml` / `build-ipa.yml` | Kendi telefonunuza kurulum için APK / imzasız IPA (değişmedi) |

## Flutter sürümü

Aynı uygulamanın Flutter ile yazılmış hali `flutter_app/` klasöründedir
(`cd flutter_app && flutter run -d chrome`). Ayrıntılar: [flutter_app/README.md](flutter_app/README.md).

## Çalıştırma (Expo)

```bash
npm install
npx expo start          # QR kodu telefondaki Expo Go uygulamasıyla okutun
npx expo start --web    # tarayıcıda önizleme
```

Mağaza derlemesi için: `npx eas-cli@latest build -p android` / `-p ios`.

## Proje yapısı

```
App.tsx                      Sekme navigasyonu, kayıt yönetimi
src/data/locations.ts        Veri katmanı (market.json okuma, uzaktan güncelleme)
src/data/market.json         Üretilmiş piyasa verisi
data/fiyatlar.csv            İlçe m² fiyatları (düzenlenebilir) — 81 il, 973 ilçe
data/il-ilce.json            Resmi il/ilçe listesi (81 il, 973 ilçe)
scripts/ornek-fiyat-uret.mjs Eksik ilçelere örnek fiyat üretir
scripts/update-market-data.mjs  EVDS + CSV → market.json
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

## Gerçek veri

Uygulama verisini `src/data/market.json` dosyasından okur. Bu dosya iki kaynaktan üretilir:

| Kaynak | Ne sağlar | Dosya |
|---|---|---|
| **TCMB EVDS – Konut Fiyat Endeksi** (`TP.KFE.TR`, `TP.KFE.TR10` … `TP.KFE.TRC3`) | 26 istatistiki bölge için aylık resmi endeks → yıllık değişim, 6 yıllık fiyat geçmişi, fiyatların bugüne taşınması | otomatik çekilir |
| **İlçe m² fiyatları** (ilan analizi, belediye rayiç bedeli, ekspertiz raporları, tapu satış verisi) | İlçe bazında konut / arsa / tarla TL/m² ve kira getirisi | `data/fiyatlar.csv` |

İl → bölge eşlemesi (81 il): `data/nuts2.json`.

### 1. EVDS API anahtarı alın
[evds3.tcmb.gov.tr](https://evds3.tcmb.gov.tr) üzerinden ücretsiz üye olun → profil → **API Anahtarı**.
Anahtar uygulamanın içine **konmaz**; sadece veri güncelleme script'i kullanır.

### 2. Veriyi güncelleyin
```bash
EVDS_API_KEY=anahtariniz npm run veri:guncelle   # KFE çek + CSV'yi işle
npm run veri:offline                              # EVDS olmadan sadece CSV'den üret
```
Script:
- 27 KFE serisini çeker (EVDS'nin 1000 gözlem sınırı için 4'erli gruplar halinde),
- her bölgenin son 12 aylık değişimini ve yıl sonu endekslerini hesaplar,
- CSV'deki her fiyatı `veri_tarihi` ayından son KFE ayına kadar bölge endeksi oranında günceller
  (ör. 2025-10 tarihli 128.000 ₺/m², endeks %44 arttıysa → 184.630 ₺/m²),
- `src/data/market.json` dosyasını yazar.

EVDS adresi değişirse: `EVDS_BASE_URL=https://... npm run veri:guncelle`.

### 3. Fiyat tablosunu doldurun (`data/fiyatlar.csv`)
```
il,ilce,konut_m2,arsa_m2,tarla_m2,kira_getirisi,yillik_degisim,veri_tarihi,kaynak
Ankara,Çankaya,41000,20500,1435,5.1,33,2026-11,ilan-analizi
```
- `il`, `ilce`, `konut_m2` zorunlu; `arsa_m2` / `tarla_m2` boşsa konut fiyatından türetilir.
- `veri_tarihi` (YYYY-AA): fiyatın ait olduğu ay; KFE ile bugüne taşınır.
- `yillik_degisim`: sadece KFE yoksa kullanılır.
- `kaynak`: raporda kullanıcıya gösterilir. Mevcut satırlar `ornek-tahmin` olarak işaretlidir
  ve uygulama bunları "doğrulanmamış" diye gösterir; gerçek veriyle değiştirin.
- Tablo Türkiye'nin **81 ili ve 973 ilçesinin tamamını** içerir. İlk 82 ilçe elle tahmin edildi;
  kalanlar `scripts/ornek-fiyat-uret.mjs` ile il merkezi referans fiyatı × ilçe çarpanından
  üretildi (hepsi `ornek-tahmin`). Gerçek veri girdiğiniz satırlar script tekrar çalışınca korunur:
  `node scripts/ornek-fiyat-uret.mjs && node scripts/update-market-data.mjs --offline`
- İl/ilçe listesi: `data/il-ilce.json` (turkey-neighbourhoods paketi, MIT lisansı).

> İlan sitelerinden veri kazımak (scraping) çoğu sitenin kullanım koşullarına aykırıdır.
> Lisanslı veri sağlayıcıları, kendi topladığınız ilanlar veya resmi kaynakları kullanın.

### 3b. Gerçek emsal kayıtları (`data/emsaller.csv`) — en değerli veri
Bildiğiniz gerçek satışları veya gördüğünüz ilanları tek tek girin; uygulama ilçe fiyatını bunlardan hesaplar.
```
il,ilce,mahalle,tip,alan_m2,fiyat_tl,tur,tarih,kaynak,not
Konya,Çumra,Alibeyhöyüğü,tarla,12000,3.400.000,satis,2026-10,emlakçı,
Konya,Selçuklu,Bosna Hersek,arsa,450,4.100.000,ilan,2026-12,ilan,
```
- `tip`: `arsa`, `tarla`, `daire` · `tur`: `satis` (gerçekleşen) veya `ilan` (otomatik %8 pazarlık payı düşülür).
- Eski tarihli kayıtlar KFE (yoksa ilçe trendi) ile bugüne taşınır; medyanın 3 katından fazla / 1/3'ünden az olanlar atlanır.
- Bir ilçe+tip için **3+ kayıt** olunca o fiyat tamamen emsalden gelir; 1–2 kayıtta tahminle karıştırılır.
- Rapor ekranı fiyatın emsale mi tahmine mi dayandığını açıkça yazar; tahmini fiyatlarda güven puanı 12 puan düşer,
  10+ emsalde 6 puan artar.
- GitHub'da dosyayı düzenleyip kaydetmek yeterli: iş akışı `market.json`'u yeniler, yeni APK/IPA'yı derler ve
  kurulu uygulamalar bir sonraki açılışta yeni fiyatları indirir.
- İsterseniz kayıtları bir Google E-Tablo'da tutun: aynı sütunlarla tablo açın → Dosya → Paylaş → **Web'de yayınla**
  → CSV, çıkan adresi GitHub → Settings → Secrets and variables → Actions → **Variables** altına `EMSAL_CSV_URL` olarak ekleyin.
  (Yayınlanan tablo herkese açık olur; kişisel bilgi yazmayın.)
- **Uygulamadan bildirim:** kullanıcılar rapor ekranındaki "Bu bölgede gerçek bir satış biliyor musunuz?" kartından
  veya Profil → *Gerçek satış bildir*'den kayıt gönderir (`supabase/emsal.sql`). Kayıtlar yönetici panelindeki
  **Satış bildirimleri** bölümünde onaylanır; onaylananlar iş akışı tarafından (`SUPABASE_URL` / `SUPABASE_KEY`
  değişkenleriyle) okunup aynı kurallarla fiyatlara katılır. Kimin bildirdiği `market.json`'a hiçbir zaman yazılmaz.
- İş akışı her pazartesi ve her ayın 20'sinde kendiliğinden çalışır.

### 4. Otomatik aylık güncelleme
`.github/workflows/update-market-data.yml` her ayın 20'sinde ve `data/` klasörü her değiştiğinde çalışır (elle de tetiklenebilir).
GitHub → Settings → Secrets → Actions altına `EVDS_API_KEY` ekleyin; değişen `market.json` otomatik commit edilir.

### 5. Uygulamaya mağaza güncellemesi olmadan veri gönderme
`src/config.ts` içindeki `MARKET_DATA_URL` değerini `market.json` dosyasının herkese açık adresine
(ör. GitHub raw linki) ayarlayın. Uygulama açılışta yeni veriyi indirir, doğrular ve önbelleğe alır;
ağ yoksa paket içindeki veriyle çalışır.

### TKGM parsel dosyasından doldurma (Flutter)
Değerle ekranındaki **"TKGM parsel dosyasından doldur"** düğmesi, kullanıcının TKGM Parsel Sorgu
(site veya mobil uygulama) → parsel → **İndir** ile kendi indirdiği **GeoJSON veya KML** dosyasını okur:
il, ilçe, mahalle, ada, parsel, yüzölçümü (yoksa sınırdan hesaplanır), nitelik (→ Arsa/Tarla ve arazi tipi) ve konum.
Kod: `flutter_app/lib/services/tkgm_dosya.dart`.

### Parseli haritada işaretleme (Flutter)
Değerle ekranındaki **"Parseli haritada işaretle"** düğmesi harita ekranını açar (`lib/screens/harita_screen.dart`,
`lib/services/harita.dart`): uydu/harita görünümü, yer arama (OpenStreetMap Nominatim, yalnızca "Ara" deyince),
"Konumuma git" (konum cihazda kalır) ve köşelere dokunarak sınır çizme. Çizilen sınırdan alan (m²/dönüm) hesaplanır
ve forma yazılır (TKGM dosyasından tapu alanı geldiyse o korunur); sınır `ValuationInput.sinir` olarak raporla
saklanır ve raporda küçük haritada gösterilir. Sınır onaylanınca orta noktası Nominatim `reverse` ile bir kez
sorgulanır ve il/ilçe/mahalle forma yazılır (`adresBul`). **"TKGM'den parseli aynen al"** rehberi
(`lib/widgets/tkgm_rehberi.dart`) kullanıcıyı adım adım TKGM Parsel Sorgu → İndir → GeoJSON'a yönlendirir;
seçilen dosyadaki sınır haritada aynen çizilir, ada/parsel/nitelik/tapu alanı forma gelir.

### Analiz raporu: çevre analizi ve bölge karşılaştırması
- **Konum ve çevre analizi** (`lib/services/cevre.dart`, `lib/widgets/rapor_kartlari.dart`): parsel haritada
  işaretlendiyse orta noktası için Overpass API'ye tek sorgu atılır; ana yol, otoyol bağlantısı, ilçe/köy merkezi,
  okul, sağlık, market, eczane ve durağa en yakın mesafe ve tipe göre ağırlıklı **konum puanı** gösterilir (değere
  eklenmez). Sonuç SharedPreferences'ta saklanır. Herkese açık Overpass sunucuları yoğun saatlerde yavaş/kapalı
  olabilir; sırayla üç sunucu denenir. Kullanıcı sayısı artınca kendi Overpass sunucusu ya da ücretli bir sağlayıcı
  gerekir (`overpassSunuculari`).
- **Bölge karşılaştırması** (`lib/engine/karsilastirma.dart`): parselin m² fiyatı ilçe/il/Türkiye ortalamasıyla,
  ilçenin ildeki sırası, en pahalı/uygun ilçeler ve yıllık artışlar. `market.json`'dan hesaplanır; fiyatlar örnek
  tahminken raporda uyarı çıkar.

Karo kaynakları: OpenStreetMap (`tile.openstreetmap.org`, ağır trafik için uygun değildir — kullanıcı sayısı
artınca MapTiler/Stadia gibi ücretli bir sağlayıcıya geçin) ve Esri World Imagery (uydu; ticari/reklamlı yayında
Esri hesabı ve koşulları gerekir). Adresler `lib/services/harita.dart` içindedir.

Uygulama TKGM servislerine **bağlanmaz**. TKGM Parsel Sorgu kullanım koşulları m.3 web servislerine izinsiz
doğrudan/dolaylı erişimi, m.4 sorgu sonuçlarının ticari amaçla kullanılmasını yasaklar. Uygulama ücretli/ticari
yayımlanacaksa TKGM'den yazılı izin (kurumsal web servis protokolü) alınmalıdır; izin gelince ada/parsel'den
otomatik sorgu aynı alanları dolduracak şekilde eklenebilir. İmar durumu tapuda yer almaz; belediyelerin e-İmar
sayfalarından bakılır.

## Hesap ve bulut yedekleme (Supabase)
Supabase ayarlıysa **giriş zorunludur**: uygulama açılınca giriş / kayıt ekranı gelir (`screens/giris_screen.dart`),
giriş yapılınca uygulama ve alttaki **Profil** sekmesi (`screens/account_screen.dart`) açılır. Kayıtta ad soyad,
e-posta, şifre, isteğe bağlı telefon ve kullanıcı türü alınır; profil bilgileri Supabase'de hesabın `user_metadata`
alanında durur (ayrı tablo yok). Profil sekmesinde: profil düzenleme (ad, telefon, tür, il), şifre değiştirme,
yedekleme durumu, çıkış ve hesap silme. Kaydedilen raporlar hesaba yedeklenir; başka telefonda aynı hesapla
girildiğinde görünür. Supabase ayarı yoksa giriş istenmez, Profil sekmesi gizlenir ve uygulama yalnızca cihazda çalışır.

**Kurulum (bir kez, ~10 dk, ücretsiz plan yeterli):**
1. [supabase.com](https://supabase.com) → hesap aç → **New project** (bölge: Frankfurt / Avrupa).
2. **SQL Editor** → `supabase/schema.sql` dosyasının tamamını yapıştır → **Run**.
3. **Authentication → Emails**: **Confirm signup** ve **Reset Password** şablonlarına `{{ .Token }}` ekle
   (uygulama kayıt doğrulamada ve şifre sıfırlamada bağlantı değil 6 haneli kod kullanır). Türkçe hazır
   şablonlar: `yayin/HESAP-KURULUMU.md`.
4. **Project Settings → API Keys**: Project URL ve **publishable** anahtarı al
   (`sb_publishable_…`). **secret / service_role anahtarını asla uygulamaya koymayın.**
5. GitHub → depo → **Settings → Secrets and variables → Actions → Variables** →
   `SUPABASE_URL` ve `SUPABASE_KEY` ekle. Sonra Actions'tan APK / IPA derlemesini yeniden çalıştır.

Yerelde: `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...`

**Güvenlik:** `raporlar` tablosunda satır düzeyi güvenlik (RLS) açıktır; herkes yalnızca kendi raporunu
okur/yazar/siler, giriş yapmamış kullanıcı tabloya erişemez. Uygulama içinden **Hesabımı sil** hesabı ve
tüm raporları kalıcı olarak siler (App Store ve KVKK gereği).

**Senkronizasyon:** Giriş yapıldığında cihazdaki raporlar yüklenir, buluttakiler indirilir; çevrimdışıyken
silinenler internet gelince buluttan da silinir. Çıkış yapılınca cihazdaki kopyalar temizlenir
(raporlar hesapta kalır). Kod: `flutter_app/lib/services/bulut.dart`.

**Fiyat güncellemeleri** sunucu gerektirmez: GitHub'daki `market.json` dosyasından indirilir.
Portföyde her rapor bugünkü verilerle yeniden hesaplanır ve değer değiştiyse "Bugün: … (+%x)" yazar.

### Sonraki adımlar
- TCMB Yeni Kiracı Kira Endeksi ile kira getirisinin güncellenmesi
- Harita (`react-native-maps`) ile ilçe ısı haritası

> Uygulamanın ürettiği değerler bilgilendirme amaçlıdır; SPK lisanslı değerleme
> raporu yerine geçmez.
