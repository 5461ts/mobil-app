# Premium abonelik kurulumu (aylık / yıllık)

Uygulamada **Premium** hazır: ücretsiz üye ayda 3 analiz yapar; Premium üye sınırsız analiz yapar,
raporu PDF olarak paylaşır ve özeti kopyalar. Fiyat: **199 TL/ay** veya **1.499 TL/yıl**, ikisinde de
**7 gün ücretsiz deneme**.

Ödemeyi App Store ve Google Play alır (kart bilgisi uygulamaya hiç gelmez). **RevenueCat** iki mağazadaki
aboneliği aynı hesaba bağlar; böylece iPhone'da alan kişi Android'de aynı hesapla girince de Premium olur.
RevenueCat aylık 2.500 $ gelire kadar ücretsizdir.

> RevenueCat anahtarları GitHub'a girilmeden derlenen uygulamada abonelik **kapalıdır** ve her şey ücretsiz açıktır.
> Yani mağaza hesapları hazır olana kadar telefonunuzdaki deneme sürümleri eskisi gibi çalışır.

**Ön koşul:** Google Play geliştirici hesabı (25 $) ve Apple Developer hesabı (99 $/yıl); Play Console'da
ödeme profili ve App Store Connect'te **Paid Apps Agreement** (Business → Agreements, banka ve vergi bilgisi).
Bunları siz doldurursunuz.

---

## 1. Sunucu (bir kez, yapıldı)

`supabase/abonelik.sql` Supabase projesinde çalıştırıldı (analiz sayacı ve yönetici panelindeki Premium sütunu).
`supabase/abonelik-dogrulama.sql` de çalıştırıldı (18 Aralık 2026): Premium bilgisini RevenueCat'ten doğrulanmış olarak alan tablo.
`revenuecat-webhook` Edge Function'ı Supabase'e yüklendi; gizli değer girilene kadar her isteği reddeder (aşağıda 5.8).
Yeni bir projeye kurarken sıra: `schema.sql` → `abonelik.sql` → `abonelik-dogrulama.sql` → `yonetim.sql` → `emsal.sql` → `hatalar.sql`.

## 2. Ürün kimlikleri (iki mağazada da aynı)

| Ürün | Kimlik | Süre | Fiyat | Deneme |
|---|---|---|---|---|
| Aylık | `degerim_premium_aylik` | 1 ay | 199 TL | 7 gün ücretsiz |
| Yıllık | `degerim_premium_yillik` | 1 yıl | 1.499 TL | 7 gün ücretsiz |

## 3. Google Play Console

1. Uygulamanın **ilk sürümünü** (abonelikli derleme) en az *Dahili test* kanalına yükleyin; Play, uygulamaya
   abonelik eklenmeden önce faturalama içeren bir derleme ister.
2. **Para kazanma → Ürünler → Abonelikler → Abonelik oluştur**:
   - Ürün kimliği `degerim_premium_aylik`, ad "Değerim Premium Aylık".
   - **Temel plan ekle** → kimlik `aylik`, otomatik yenilenen, faturalandırma dönemi 1 ay, fiyat 199 TL → Etkinleştir.
   - Temel planda **Teklif ekle** → kimlik `deneme7`, uygunluk "Yeni müşteri", aşama: *Ücretsiz deneme 7 gün* → Etkinleştir.
3. Aynısını `degerim_premium_yillik` için yapın (temel plan `yillik`, 1 yıl, 1.499 TL, aynı deneme teklifi).
4. **Ayarlar → Lisans testi**: kendi Gmail adresinizi ekleyin (test satın almaları ücretsiz olur).

## 4. App Store Connect

1. Uygulamanız → **Monetization → Subscriptions** → Subscription Group oluşturun: "Değerim Premium".
2. Grup içinde iki abonelik: Reference Name "Premium Aylık", Product ID `degerim_premium_aylik`, süre 1 Month,
   fiyat Türkiye 199 TL; ikincisi `degerim_premium_yillik`, 1 Year, 1.499 TL.
3. Her birinde **Introductory Offers → Free, 1 Week**.
4. Her birinde Türkçe görünen ad/açıklama ve inceleme için bir ekran görüntüsü (Premium ekranı) ekleyin.
5. **Users and Access → Sandbox Testers**: test için ayrı bir Apple kimliği ekleyin.
6. İlk sürümü incelemeye gönderirken abonelikleri de aynı sürüme ekleyin (sürüm sayfasında "In-App Purchases and Subscriptions").

## 5. RevenueCat

> **Durum (11 Aralık 2026):** RevenueCat projesi "Değerim" açıldı. Yapılanlar: Play Store uygulaması
> (`com.degerim.degerim`), `premium` yetkisi, iki Play ürünü (`degerim_premium_aylik:aylik`,
> `degerim_premium_yillik:yillik`, ikisi de `premium`'a bağlı) ve **default** teklif (Annual + Monthly paketleri).
> **Kalanlar:** Play hizmet hesabı JSON'u (Play Console açılınca), App Store uygulaması (Apple hesabı ve P8
> anahtarı gerekir), iOS ürünlerini aynı paketlere eklemek ve 6. adım.
>
> **Dikkat:** GitHub değişkenlerini (6. adım) mağaza ürünleri gerçekten satışa açılmadan girmeyin. Girilirse
> uygulama ücretsiz üyeyi ayda 3 analizle sınırlar ama satın alınacak ürün bulamaz.

1. https://app.revenuecat.com → hesap açın (siz) → **Create project** "Değerim".
2. **Apps → + New → Play Store**: paket adı `com.degerim.degerim`. Google Play bağlantısı için
   RevenueCat'in ekrandaki adımlarıyla bir hizmet hesabı JSON anahtarı yüklenir (bunu siz yaparsınız).
3. **Apps → + New → App Store**: Bundle ID `com.degerim.degerim`; **In-App Purchase Key** (App Store Connect → Users and Access →
   Integrations → In-App Purchase) yüklenir.
4. **Product catalog → Entitlements → + New**: kimlik **`premium`** (tam olarak bu).
5. **Products**: dört ürünü içe aktarın (iki mağaza × aylık/yıllık) ve hepsini `premium` yetkisine bağlayın.
6. **Offerings → default** (Current): **Monthly** paketine iki mağazanın aylık ürününü, **Annual** paketine yıllık ürünlerini koyun.
7. **API keys** sayfasındaki herkese açık SDK anahtarlarını alın: Android için `goog_…`, iOS için `appl_…`.
   (Bunlar uygulamaya gömülmek için yapılmış herkese açık anahtarlardır; **secret** anahtarı kullanmayın.)
8. **Webhook (analiz sınırının kurcalanamaması için):**
   - Uzun, rastgele bir metin üretin (örn. bir şifre yöneticisiyle 40 karakter). Bu metin bir şifredir; kimseyle paylaşmayın.
   - Supabase → projeniz → **Edge Functions → Secrets → Add new secret**: ad `REVENUECAT_WEBHOOK_SECRET`, değer bu metin.
   - RevenueCat → **Integrations → Webhooks → + New**: URL
     `https://udamzatqrtvetgpcghls.supabase.co/functions/v1/revenuecat-webhook`, **Authorization header** = aynı metin,
     ortam: Production ve Sandbox. Kaydedip **Send test event** ile deneyin (200 dönmeli).
   - İlk gerçek abonelik olayı geldiği andan itibaren analiz sınırı yalnızca RevenueCat'in doğruladığı Premium durumuna göre
     uygulanır; o zamana kadar uygulamanın bildirdiği bilgi kullanılır.

## 6. GitHub

**Settings → Secrets and variables → Actions → Variables → New repository variable:**

| Ad | Değer |
|---|---|
| `REVENUECAT_ANDROID` | `goog_…` |
| `REVENUECAT_IOS` | `appl_…` |

Sonraki derlemelerde abonelik kendiliğinden açılır.

## 7. Deneme

- Android: lisans testine eklediğiniz Gmail ile girili telefonda Premium → *7 gün ücretsiz dene*. Test aboneliğinde
  süreler kısalır (1 ay ≈ 5 dk), ücret alınmaz.
- iPhone: TestFlight sürümünde sandbox hesabıyla aynı adımlar.
- Yönetici panelinde üyenin satırında **Premium** rozeti ve "Bu ay analiz" sayısı görünmeli.
- **Satın alımları geri yükle** ve **Aboneliği yönet** düğmelerini de deneyin (Apple incelemesi bunlara bakar).

## Nasıl çalışıyor (kısaca)

- Analiz sayacı sunucuda tutulur (`analiz_hakki_kullan`); uygulamayı silip kurmak hakkı sıfırlamaz. İnternet yoksa telefon kendi sayacını kullanır.
- Premium'un açık olup olmadığına RevenueCat karar verir. Yönetici panelindeki Premium bilgisi uygulamanın bildirdiği durumdur; gelir ve iptal raporları için RevenueCat panelini kullanın.
- Fiyat değişikliği mağaza panellerinden yapılır; uygulamayı güncellemek gerekmez (fiyatlar mağazadan okunur).
- Ücretsiz hak sayısı `flutter_app/lib/config.dart` (`ucretsizAylikAnaliz`) ve `supabase/abonelik.sql` içinde (3); ikisi birlikte değiştirilmelidir.
