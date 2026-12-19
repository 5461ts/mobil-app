# Değerim — Mağazada yayınlama rehberi

Yayınlanacak uygulama **`flutter_app/`** klasöründeki Flutter sürümüdür (GitHub derlemeleri bunu kullanır).
Kökteki Expo sürümü yayın için gerekmez.

Kod tarafında hazır olanlar:

| | Durum |
|---|---|
| Uygulama simgesi (Android, uyarlanabilir simge, iOS, web) | ✅ `scripts/ikon-uret.py` |
| Google Play imzası (yükleme anahtarı) ve AAB derlemesi | ✅ `.github/workflows/build-aab.yml` |
| App Store imzası ve TestFlight'a yükleme (Mac gerekmez) | ✅ `.github/workflows/ios-appstore.yml` |
| Uygulama içi Hakkında, Gizlilik politikası (KVKK), Kullanım koşulları, Lisanslar | ✅ Ana sayfa → (i) |
| Hesap silme (uygulama içi) + web sayfası | ✅ |
| Gizlilik / hesap silme web sayfaları (GitHub Pages) | ✅ `.github/workflows/yasal-sayfalar.yml` |
| iOS: şifreleme beyanı, izin açıklamaları, yalnızca iPhone | ✅ |
| Mağaza görselleri: Play simgesi 512, tanıtım görseli 1024×500 | ✅ `yayin/gorseller/` |
| Mağaza metinleri, veri güvenliği / gizlilik form cevapları | ✅ `yayin/MAGAZA-METINLERI.md` |

Sizin yapmanız gerekenler aşağıda. Sırayla gidin.

---

## 0. Ortak hazırlık (≈20 dk)

### 0.1 Yayın bilgilerini doldurun
`flutter_app/lib/config.dart` dosyasının sonundaki üç değer:
```dart
const destekEposta = '[E-POSTA]';   // ← herkese açık destek e-postanız
const yayinciAdi = 'Değerim';        // ← KVKK veri sorumlusu: adınız soyadınız ya da şirket unvanı (önerilir)
const gizlilikUrl = '';              // ← 0.4'teki gizlilik sayfası adresi
```
`[E-POSTA]` değiştirilmeden yayınlamayın: hem uygulamada hem web sayfalarında görünür.

### 0.2 Piyasa verisi adresi
`config.dart` → `marketDataUrl` `main` dalındaki `market.json`'u okur (ayarlı). Depo **gizliyse** bu adres uygulamadan okunamaz (uygulama paketteki veriyle çalışır);
uzaktan fiyat güncellemesi istiyorsanız depoyu herkese açık yapın ya da `market.json`'u herkese açık bir yere koyun.

### 0.3 Fiyat verisi (önemli)
Şu an **973 ilçenin tamamı `ornek-tahmin`**, `data/emsaller.csv` boş ve TCMB endeksi yüklenmemiş. Uygulama bunu
kullanıcıya açıkça söylüyor, mağaza kuralı açısından engel değil; ama kullanıcı güveni için yayından önce:
- [evds3.tcmb.gov.tr](https://evds3.tcmb.gov.tr)'den ücretsiz API anahtarı alın → GitHub → Settings → Secrets → `EVDS_API_KEY`
  → Actions → "Piyasa verisini güncelle" → Run workflow.
- Bildiğiniz gerçek satış/ilanları `data/emsaller.csv`'ye ekleyin (bkz. kök README).

### 0.4 Gizlilik sayfalarını yayınlayın
1. Değişiklikleri GitHub'a gönderin ve `main` dalına alın.
2. GitHub → depo → **Settings → Pages → Build and deployment → Source: GitHub Actions**.
3. **Actions → "Yasal sayfaları yayımla (GitHub Pages)" → Run workflow**.
4. Adresler: `https://5461ts.github.io/mobil-app/gizlilik.html` ve `.../hesap-silme.html`. Tarayıcıda açılıyor mu bakın.

GitHub Pages ücretsiz planda yalnızca **herkese açık** depolarda çalışır. Depo gizli kalacaksa
`python scripts/yasal-sayfalari-uret.py` ile üretilen `docs/` klasörünü Netlify Drop veya Cloudflare Pages'e sürükleyip bırakın.

### 0.5 Hesap özelliği
Supabase kurulumu kök README'de. Kurarsanız giriş isteğe bağlı olur (yedekleme ve Premium için) ve mağaza incelemesi için bir **deneme hesabı**
önerilir (MAGAZA-METINLERI.md → İnceleme notu). Kurmazsanız giriş ve Profil sekmesi görünmez, veri formları daha basit olur
(bkz. MAGAZA-METINLERI.md → Veri güvenliği A seçeneği). Kurarsanız Supabase projesinin bölgesi **Frankfurt** olmalı
(gizlilik politikası bunu yazıyor); farklıysa `flutter_app/assets/yasal/gizlilik.md`'yi düzeltin.

### 0.6 Ekran görüntüleri
1. GitHub'daki son APK'yı (Releases) telefonunuza kurun.
2. 4–6 ekran görüntüsü alın: Ana sayfa, Değerle formu, Analiz raporu (üst kısım), "Ne kadara satarsınız?",
   Bölgeler, Portföy.
3. Görüntüleri bir klasöre koyun, isterseniz her satıra bir başlık yazdığınız `basliklar.txt` ekleyin:
   ```
   Arsanızın değerini saniyeler içinde öğrenin
   İmar, emsal, yol cephesi: her özellik hesaba katılır
   ```
4. `python scripts/magaza-ekran-goruntusu.py KLASÖR` → `KLASÖR/magaza/` içinde Play (1080×1920) ve
   App Store (6.9" 1320×2868, 6.5" 1284×2778) ölçülerinde hazır görseller.

---

## 1. Google Play

Maliyet: bir kerelik **25 $** geliştirici hesabı.

### 1.1 Geliştirici hesabı
[play.google.com/console](https://play.google.com/console) → hesap açın, kimlik doğrulamasını tamamlayın.
> **Yeni kişisel hesaplarda kural:** üretime (herkese açık) çıkmadan önce **en az 12 test kullanıcısıyla 14 gün
> kesintisiz kapalı test** yapmanız gerekir. Tanıdıklarınızın Gmail adreslerini şimdiden toplayın.
> Şirket (kuruluş) hesaplarında bu kural yok ama D-U-N-S numarası istenir.

### 1.2 Yükleme anahtarı (bir kez)
```powershell
powershell -ExecutionPolicy Bypass -File scripts\android-anahtar-olustur.ps1
```
Script anahtarı `%USERPROFILE%\degerim-anahtar\` klasörüne kaydeder ve ne yapacağınızı yazar.
GitHub → **Settings → Secrets and variables → Actions → Secrets → New repository secret**:
- `ANDROID_KEYSTORE_BASE64` = `degerim-upload.jks.base64.txt` dosyasının içeriği
- `ANDROID_KEYSTORE_PASSWORD` = şifreniz
- `ANDROID_KEY_ALIAS` = `upload`

`.jks` dosyasını ve şifresini **yedekleyin** (USB / parola yöneticisi). Depoya eklemeyin.

### 1.3 Paketi derleyin
GitHub → **Actions → "Google Play paketi (AAB)" → Run workflow**. Bitince sayfanın altındaki **degerim-aab**
dosyasını indirin (zip içinden `degerim.aab` çıkar).

### 1.4 Uygulamayı oluşturun
Play Console → **Uygulama oluştur**: ad `Değerim: Arsa ve Tarla Değeri`, varsayılan dil Türkçe, Uygulama, Ücretsiz.

### 1.5 Uygulama içeriği ve mağaza girişi
Sol menü **Politika → Uygulama içeriği**: tüm formların cevapları `yayin/MAGAZA-METINLERI.md` içinde
(gizlilik politikası URL'si, reklam yok, hedef kitle 18+, içerik derecelendirmesi, **veri güvenliği**,
hesap silme URL'si).

**Büyüme → Mağaza girişi → Ana mağaza girişi:**
- Kısa / tam açıklama: MAGAZA-METINLERI.md
- Uygulama simgesi: `yayin/gorseller/play-ikon-512.png`
- Öne çıkan görsel: `yayin/gorseller/play-tanitim-1024x500.png`
- Telefon ekran görüntüleri (en az 2): `KLASÖR/magaza/play-*.png`
- İletişim e-postası, gizlilik politikası URL'si

### 1.6 Test ve yayın
1. **Test → Dahili test → Yeni sürüm oluştur** → "Play Uygulama İmzalama"yı kabul edin → `degerim.aab`'yi yükleyin
   → kaydet → incelemeye gönder. Kendi telefonunuzda Play Store'dan kurup deneyin.
   (Daha önce GitHub'daki APK'yı kurduysanız önce onu kaldırın; imzalar farklıdır.)
2. **Test → Kapalı test**: 12+ test kullanıcısının e-postalarını ekleyin, katılım bağlantısını gönderin, 14 gün bekleyin.
3. **Üretim** → erişim başvurusu → sürümü yayınlayın. İnceleme genelde 1–7 gün sürer.

### 1.7 Güncellemeler
`flutter_app/pubspec.yaml` → `version: 1.0.0+1` değerini artırın (ör. `1.0.1+1`), Actions'tan AAB'yi yeniden
derleyin. `versionCode` her derlemede otomatik artar.
İsterseniz otomatik yükleme: Play Console → Kurulum → API erişimi → hizmet hesabı → JSON anahtarını
`PLAY_SERVICE_ACCOUNT_JSON` secret'ı olarak ekleyin; iş akışı paketi Dahili test kanalına taslak olarak yükler.

---

## 2. App Store (iPhone)

Maliyet: **99 $ / yıl** Apple Developer Program. Mac gerekmez; derleme GitHub'ın Mac sunucusunda yapılır.

### 2.1 Geliştirici hesabı
[developer.apple.com/programs](https://developer.apple.com/programs/) → Enroll (iki adımlı doğrulamalı Apple ID).
Onay 1–2 gün sürebilir. **Team ID**'nizi not edin (Membership sayfası, 10 karakter).

### 2.2 Uygulama kimliği
[Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list) →
**Identifiers → +** → App IDs → App → Explicit Bundle ID: **`com.degerim.degerim`**, açıklama "Değerim". Ek yetenek gerekmez.

### 2.3 Dağıtım sertifikası (Windows'ta, Git Bash ile)
```bash
mkdir -p ~/degerim-anahtar && cd ~/degerim-anahtar
openssl genrsa -out dagitim.key 2048
openssl req -new -key dagitim.key -out dagitim.csr -subj "/CN=Degerim Dagitim/C=TR"
```
Developer sitesi → **Certificates → +** → **Apple Distribution** → `dagitim.csr`'yi yükleyin → `distribution.cer`'i
indirip aynı klasöre koyun:
```bash
openssl x509 -inform DER -in distribution.cer -out distribution.pem
openssl pkcs12 -export -legacy -inkey dagitim.key -in distribution.pem -out dagitim.p12
```
Son komut bir şifre ister (bu `IOS_DIST_CERT_PASSWORD` olacak). `-legacy` gereklidir; olmazsa Mac anahtar zinciri dosyayı açamaz.

### 2.4 Dağıtım profili
**Profiles → +** → Distribution → **App Store Connect** → App ID `com.degerim.degerim` → 2.3'teki sertifika
→ ad: `Degerim App Store` → `.mobileprovision` dosyasını indirin.

### 2.5 App Store Connect API anahtarı
[App Store Connect](https://appstoreconnect.apple.com) → **Users and Access → Integrations → App Store Connect API
→ Team Keys → +** → Access: **App Manager** → `AuthKey_XXXXXX.p8`'i indirin (yalnızca bir kez indirilebilir).
Key ID ve sayfanın üstündeki **Issuer ID**'yi not edin.

### 2.6 GitHub ayarları
Base64 için PowerShell (her biri panoya kopyalar, sonra GitHub'a yapıştırın):
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\degerim-anahtar\dagitim.p12")) | Set-Clipboard
```
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Downloads\Degerim_App_Store.mobileprovision")) | Set-Clipboard
```
**Secrets:** `IOS_DIST_CERT_P12_BASE64`, `IOS_DIST_CERT_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`,
`APPSTORE_API_KEY_ID`, `APPSTORE_API_ISSUER_ID`, `APPSTORE_API_PRIVATE_KEY` (.p8 dosyasının tüm metni, BEGIN/END satırları dahil).
**Variables:** `APPLE_TEAM_ID`.

### 2.7 Uygulama kaydı
App Store Connect → **Apps → + → New App**: iOS, ad `Değerim: Arsa ve Tarla Değeri` (alınmışsa MAGAZA-METINLERI.md'deki
alternatif), birincil dil Türkçe, Bundle ID `com.degerim.degerim`, SKU `degerim-001`.

### 2.8 Derleyip yükleyin
GitHub → **Actions → "App Store (TestFlight) yüklemesi" → Run workflow**. 10–30 dk sonra derleme App Store Connect →
**TestFlight**'ta görünür. iPhone'unuza TestFlight uygulamasını kurup kendinizi dahili test kullanıcısı olarak ekleyin ve deneyin.

### 2.9 Mağaza sayfası ve inceleme
- **App Information:** kategori, yaş derecelendirmesi (4+), gizlilik politikası URL'si.
- **App Privacy:** cevaplar MAGAZA-METINLERI.md'de.
- **Pricing and Availability:** Ücretsiz (uygulama içi abonelikli); ülkeler: Türkiye (veya tümü).
- **Abonelikler:** `ABONELIK-KURULUMU.md` 4. adım; aboneliği ilk sürümle birlikte incelemeye gönderin.
- **iOS App sürüm sayfası:** 6.9" ekran görüntüleri (`apple-6.9-*.png`), tanıtım metni, açıklama, anahtar kelimeler,
  destek URL'si, TestFlight'taki derlemeyi seçin, inceleme notunu yapıştırın → **Add for Review → Submit**.
İnceleme genelde 1–3 gün sürer.

### 2.10 Güncellemeler
`pubspec.yaml`'daki sürümü artırın (ör. `1.0.1+1`) ve iş akışını yeniden çalıştırın; derleme numarası otomatik artar.

---

## 3. Son kontrol listesi

- [ ] `config.dart`: `destekEposta`, `yayinciAdi`, `gizlilikUrl`, `marketDataUrl` (main dalı)
- [ ] Supabase tabloları kuruldu: GitHub Secret `SUPABASE_DB_URL` (Session pooler adresi) eklendi ve Actions → "Supabase veritabanını kur / güncelle" çalıştı (SQL Editor'e gerek yok; `supabase/hatalar.sql` dahil hepsini uygular)
- [ ] GitHub Variables: `REVENUECAT_ANDROID` ve `REVENUECAT_IOS` (yoksa mağaza derlemesinde Premium kapalı olur; iş akışı uyarı verir)
- [ ] Gizlilik ve hesap silme sayfaları tarayıcıda açılıyor
- [ ] (Önerilen) EVDS anahtarı + gerçek emsaller eklendi, "Piyasa verisini güncelle" çalıştı
- [ ] Uygulamayı telefonda baştan sona denediniz: değerleme, rapor, kaydet, Hakkında → Gizlilik politikası
- [ ] Hesap açıksa: kayıt, giriş, şifre sıfırlama, **Hesabımı sil** denendi
- [ ] Premium abonelik: mağaza ürünleri, RevenueCat ve GitHub değişkenleri (`ABONELIK-KURULUMU.md`); test satın alma denendi
- [ ] Ekran görüntüleri hazır (`scripts/magaza-ekran-goruntusu.py`)
- [ ] Android anahtarı ve iOS sertifikası yedeklendi

## Hukuki notlar (avukata danışmanız önerilir)
- Gizlilik metni KVKK'ya göre hazırlandı ama hukuki görüş değildir. Gerçek kişi/şirket adını "veri sorumlusu" olarak
  yazmanız beklenir; yurt dışına aktarım (Supabase, AB) için KVKK m.9 kapsamındaki yükümlülükleri kontrol edin.
- Uygulama ücretli ya da reklamlı olursa TKGM verilerinin ticari kullanımı için TKGM'den yazılı izin gerekebilir
  (kök README → TKGM bölümü).
- "Değerim" adının marka olarak başkasına ait olmadığını [TÜRKPATENT](https://www.turkpatent.gov.tr)'ten kontrol edin.
