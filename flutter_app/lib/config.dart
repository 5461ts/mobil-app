import 'engine/valuation.dart';

/// Güncel piyasa verisinin (assets/market.json ile aynı biçimde) yayımlandığı adres.
/// Boş bırakılırsa uygulama yalnızca paket içindeki veriyi kullanır.
///
/// Örnek: `https://raw.githubusercontent.com/KULLANICI/REPO/main/flutter_app/assets/market.json`
/// main dalını izler.
/// data/emsaller.csv güncellenince GitHub bu dosyayı yeniler ve kurulu uygulamalar
/// bir sonraki açılışta yeni fiyatları yeniden kurulum gerekmeden indirir.
const marketDataUrl = 'https://raw.githubusercontent.com/5461ts/mobil-app/main/flutter_app/assets/market.json';

/// Supabase projesi (hesap ve bulutta rapor saklama). Boşsa bu özellikler gizlenir.
/// Koda yazılmaz; derlemede verilir:
///   flutter build apk --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_KEY=sb_publishable_...
/// GitHub derlemeleri bunları depo ayarlarındaki Variables'tan (SUPABASE_URL, SUPABASE_KEY) alır.
/// Bu anahtar "publishable" (herkese açık) anahtardır; güvenliği veritabanındaki satır kuralları sağlar
/// (supabase/schema.sql). "secret"/"service_role" anahtarı ASLA uygulamaya konmaz.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_KEY');

/// Premium üyelik (aylık / yıllık abonelik). Ödemeyi App Store ve Google Play alır;
/// RevenueCat iki mağazadaki aboneliği aynı hesapla izler. Anahtarlar RevenueCat'in
/// herkese açık "public SDK key"leridir (appl_… / goog_…); derlemede verilir:
///   --dart-define=REVENUECAT_IOS=appl_... --dart-define=REVENUECAT_ANDROID=goog_...
/// Verilmezse abonelik kapalıdır ve uygulamanın bütün özellikleri ücretsiz açık kalır.
const revenueCatIos = String.fromEnvironment('REVENUECAT_IOS');
const revenueCatAndroid = String.fromEnvironment('REVENUECAT_ANDROID');

/// RevenueCat'te tanımlanan yetki (entitlement) adı.
const premiumYetki = 'premium';

/// Ücretsiz üyenin bir takvim ayında yapabileceği analiz sayısı.
/// Sunucudaki sınır da aynıdır (supabase/abonelik.sql, analiz_hakki_kullan).
const ucretsizAylikAnaliz = 3;

/// Uygulamada gösterilen gayrimenkul tipleri.
/// Daire ve Müstakil / Villa şimdilik gizli. Geri açmak için:
///   const aktifTipler = PropertyType.values;
/// Formüller, form alanları ve testler olduğu gibi duruyor; yalnızca ekranda gösterilmiyorlar.
const aktifTipler = [PropertyType.arsa, PropertyType.tarla];

/// Konut (daire / müstakil) tiplerinden biri açık mı?
final konutAktif = aktifTipler.any((t) => t == PropertyType.daire || t == PropertyType.mustakil);

// ---------------------------------------------------------------------------
// YAYIN BİLGİLERİ — mağazaya göndermeden önce doldurun.
// Gizlilik politikası, kullanım koşulları ve hesap silme sayfası (uygulama içi ve web)
// bu değerleri kullanır. Web sayfalarını yenilemek için: python scripts/yasal-sayfalari-uret.py
// ---------------------------------------------------------------------------

/// Kullanıcıların ve mağaza incelemecilerinin ulaşacağı destek e-postası (herkese açık görünür).
const destekEposta = 'ridvanihtiyar054@gmail.com';

/// KVKK "veri sorumlusu": uygulamayı yayımlayan gerçek kişinin adı soyadı ya da şirket unvanı.
const yayinciAdi = 'Rıdvan Hüseyin İhtiyar';

/// Gizlilik politikası ve kullanım koşullarının yayımlandığı web adresi (mağaza formlarına da bu yazılır).
/// GitHub Pages açılınca: https://KULLANICI.github.io/REPO/gizlilik.html
const gizlilikUrl = 'https://5461ts.github.io/mobil-app/gizlilik.html';

/// Uygulama hataları (çökme kayıtları) Supabase'deki `hata_kayitlari` tablosuna anonim olarak yazılır
/// (supabase/hatalar.sql). Kapatmak için false yapın.
const hataKaydiAcik = true;
