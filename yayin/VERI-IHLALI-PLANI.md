# Veri ihlali müdahale planı — Değerim

> İç belge. `docs/` klasörü GitHub Pages'te herkese açık yayımlandığı için bu plan `yayin/` altında tutulur.
> Hukuki değerlendirme içermez; KVKK yükümlülüklerinin ayrıntısı için bir hukukçuya danışın.

| | |
|---|---|
| Veri sorumlusu | Değerim |
| Sorumlu kişi | [AD SOYAD] |
| E-posta | ridvanihtiyar054@gmail.com |
| Telefon | [TELEFON] |
| Yedek kişi | [AD SOYAD / TELEFON] |

## Hangi veriler nerede?

| Veri | Yer |
|---|---|
| E-posta, şifre (özetlenmiş), ad soyad, telefon, kullanıcı türü, il | Supabase Auth (`auth.users`, Frankfurt) |
| Kayıtlı raporlar | Supabase `public.raporlar` |
| Satış bildirimleri | Supabase `public.emsal_bildirimleri` |
| Analiz sayacı, abonelik durumu | Supabase `analiz_kullanimi`, `abonelikler`, `abonelik_dogrulanan` |
| Anonim hata kayıtları | Supabase `hata_kayitlari` |
| Satın alma kayıtları | App Store, Google Play, RevenueCat |
| Doğrulama e-postaları | Brevo (Sendinblue) |

## 0–4 saat: fark et, durdur, kaydet

1. Olayı fark ettiğiniz saati aşağıdaki "Olay kayıtları" tablosuna yazın. Bundan sonraki her adımı saatiyle not edin.
2. Kanıtları kaybetmeden inceleyin:
   - Supabase → **Logs** (Auth, API/Edge, Postgres). Ücretsiz planda kayıtlar kısa süre tutulur: hemen ekran görüntüsü alın ya da dışa aktarın.
   - Yönetici paneli → **Uygulama hataları**.
   - GitHub → Settings → **Security log**, Actions geçmişi.
3. Sızıntıyı durdurun (gerekenleri):
   - Supabase → Settings → **API**: anahtarları yenileyin; ardından GitHub değişkeni `SUPABASE_KEY`'i güncelleyip uygulamayı yeniden derleyin.
   - Supabase → **Authentication → Users**: şüpheli hesapları engelleyin/silin; gerekirse tüm kullanıcılara şifre yenileme zorunluluğu.
   - Brevo SMTP anahtarını ve Supabase veritabanı şifresini değiştirin.
   - Google, Apple, GitHub, Supabase, RevenueCat, Cloudflare hesaplarının şifrelerini değiştirin; iki adımlı doğrulamayı kontrol edin.
   - Yönetici panelinden şüpheli yöneticileri kaldırın (`public.yoneticiler`).

## 4–24 saat: etkiyi belirle

- Hangi tablolar / hesaplar etkilendi? Hangi tarih aralığında?
- Kaç kişi etkilendi? (Supabase SQL: ilgili tablolarda etkilenen `user_id` sayısı.)
- Hangi veri türleri: e-posta, ad, telefon, rapor içeriği, konum (il/ilçe/ada-parsel)?
- Veriler şifreli miydi? (Bağlantılar TLS; şifreler Supabase'de özetlenmiş halde.)
- Olay sürüyor mu, tamamen durdu mu?

## 24–72 saat: bildir

- **KVKK Kurulu:** ihlalin öğrenilmesinden itibaren en geç **72 saat** içinde, kvkk.gov.tr üzerindeki
  **"Veri İhlali Bildirim Formu"** ile. Bilgilerin tamamı henüz yoksa eldekiyle bildirin, kalanını sonra ekleyin.
- **Etkilenen kullanıcılar:** e-posta ile; ne olduğu, hangi verilerin etkilendiği, ne yapmaları gerektiği (örn. şifre değiştirme),
  iletişim adresi.
- Hizmet sağlayıcıyı (Supabase, Brevo, RevenueCat) olay onlardan kaynaklandıysa ya da onları etkiliyorsa bilgilendirin.

## Sonrası

- Kök nedeni bulun ve düzeltin; düzeltmeyi GitHub'a gönderin.
- Gizlilik politikasını (`flutter_app/assets/yasal/gizlilik.md`) ve bu planı gerekirse güncelleyin.
- Olay kayıtlarını en az 2 yıl saklayın.

## Olay kayıtları

| Tarih / saat | Ne oldu | Kim, ne yaptı |
|---|---|---|
| | | |
