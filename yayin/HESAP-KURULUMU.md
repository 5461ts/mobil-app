# Hesap sistemini açma (Supabase) — adım adım

Bu adımları **bir kez** yaparsınız (~15 dakika, ücretsiz). Bitince yeni derlenen uygulamada açılışta
giriş / kayıt ekranı çıkar, alttaki menüde **Profil** sekmesi görünür.

## 1. Supabase hesabı ve proje

1. Tarayıcıda **supabase.com** adresine gidin → sağ üstte **Start your project** → GitHub hesabınızla veya
   e-postanızla kayıt olun.
2. **New project** düğmesine basın:
   - **Name:** `degerim`
   - **Database Password:** güçlü bir şifre yazın ve bir yere not edin (uygulamaya girmez, sizde kalsın).
   - **Region:** **Central EU (Frankfurt)** — gizlilik metnimiz bunu yazıyor.
   - Ücretsiz planda aynı anda en fazla 2 proje açık olabilir; gerekirse kullanılmayan birini
     **Project Settings → General → Pause project** ile durdurun (veriler silinmez).
   - **Create new project** → 1-2 dakika hazırlanmasını bekleyin.

## 2. Veritabanı tablosu

1. Soldaki menüden **SQL Editor** → **New query**.
2. Bilgisayarınızda `mobil-app-git/supabase/schema.sql` dosyasını Not Defteri ile açın, **tamamını** kopyalayıp
   buraya yapıştırın → sağ alttaki **Run**. "Success" yazmalı.
3. Aynı şekilde sırayla `supabase/abonelik.sql` (Premium için analiz sayacı) ve `supabase/yonetim.sql` (yönetici paneli).

## 3. E-posta gönderimi (Brevo) ve şablonlar (6 haneli kod)

Supabase ücretsiz planda kendi e-posta şablonlarını değiştirmeye izin vermiyor; varsayılan şablon kod
değil bağlantı gönderir. Bu yüzden ücretsiz bir e-posta hizmeti (Brevo, günde 300 e-posta) bağlanır:

1. **brevo.com** → ücretsiz hesap açın. Kayıt e-postanız otomatik olarak onaylı gönderen olur.
2. Brevo → **SMTP & API** → **Generate SMTP key** → ad: `degerim` → anahtarı kopyalayın (bir kez gösterilir).
3. Supabase → **Authentication → Emails → SMTP Settings** → **Enable custom SMTP** açın:
   - Sender email: Brevo'da onaylı adresiniz · Sender name: `Değerim`
   - Host: `smtp-relay.brevo.com` · Port: `587`
   - Username: Brevo SMTP sayfasındaki **Login** (`...@smtp-brevo.com`)
   - Password: 2. adımdaki SMTP anahtarı → **Save changes**

Sonra **Authentication → Emails → Templates**:

**Confirm signup** şablonu:
- Subject: `Değerim doğrulama kodunuz`
- Body (Source) — içeriği silip bunu yapıştırın:
```html
<h2>Değerim'e hoş geldiniz</h2>
<p>Hesabınızı açmak için uygulamaya bu kodu yazın:</p>
<p style="font-size:28px;font-weight:bold;letter-spacing:4px">{{ .Token }}</p>
<p>Bu kaydı siz yapmadıysanız bu e-postayı yok sayabilirsiniz.</p>
```

**Reset Password** şablonu:
- Subject: `Değerim şifre yenileme kodunuz`
- Body:
```html
<h2>Şifre yenileme</h2>
<p>Yeni şifrenizi belirlemek için uygulamaya bu kodu yazın:</p>
<p style="font-size:28px;font-weight:bold;letter-spacing:4px">{{ .Token }}</p>
<p>Bu isteği siz yapmadıysanız bu e-postayı yok sayın; şifreniz değişmez.</p>
```
Her şablondan sonra **Save**.

> Özel SMTP açılınca Supabase saatte 30 e-postaya izin verir; gerekirse **Authentication → Rate Limits**
> bölümünden artırılabilir. Kendi alan adınız olunca gönderen adresini oradan bir adresle değiştirmek
> e-postaların spam'e düşmesini azaltır.

## 4. Anahtarları alın

**Project Settings** (sol altta dişli) → **API Keys**:
- **Project URL** — `https://xxxx.supabase.co` gibi.
- **Publishable key** — `sb_publishable_...` ile başlar.

⚠️ **secret** veya **service_role** anahtarını hiçbir yere yazmayın; yalnızca *publishable* olanı kullanın.

## 5. GitHub'a ekleyin

1. **github.com/5461ts/mobil-app** → üstte **Settings** → solda **Secrets and variables → Actions**.
2. **Variables** sekmesi → **New repository variable**:
   - Name: `SUPABASE_URL` · Value: Project URL
   - Name: `SUPABASE_KEY` · Value: publishable key
3. Üstte **Actions** → solda **Android APK oluştur** (ve **iOS IPA oluştur**) → **Run workflow** → **Run workflow**.
   Birkaç dakika sonra Releases'ta yeni APK / IPA çıkar.

## 6. Deneyin

Yeni sürümü kurun → **Kayıt ol** → bilgileri yazın → e-postanıza gelen kodu girin → uygulama açılır.
Profil sekmesinde bilgileriniz görünür. Mağazaya göndermeden önce inceleme ekibi için ayrı bir
**deneme hesabı** açmayı unutmayın (MAGAZA-METINLERI.md → İnceleme notu).

## 7. Yönetici paneli (üyeleri bilgisayardan görmek)

Adres: **https://5461ts.github.io/mobil-app/yonetim/** — bilgisayarda ve telefonda açılır. Üye sayıları,
günlük yeni üye grafiği, tür/il dağılımı, aranabilir üye listesi, üyenin kaydettiği raporlar ve Excel'e
(CSV) aktarma vardır. Yalnızca görüntüler; üye silmek gerekirse Supabase → Authentication → Users.

1. Supabase → **SQL Editor** → `mobil-app-git/supabase/yonetim.sql` dosyasının tamamını yapıştırıp **Run**
   (bir kez; tekrar çalıştırmak zararsız).
2. Uygulamadan kendi hesabınızı açın (kayıt + e-posta kodu). E-postanız `yonetici_davetleri` tablosundaysa
   doğrulama kodunu girdiğiniz anda otomatik yönetici olursunuz:
   `insert into public.yonetici_davetleri (eposta) values ('sizin@adresiniz.com') on conflict do nothing;`
3. Ya da hesap açıldıktan sonra SQL Editor'de doğrudan yönetici yapın:
   ```sql
   insert into public.yoneticiler (user_id)
   select id from auth.users where email = 'sizin@adresiniz.com'
   on conflict do nothing;
   ```
4. Paneli açın ve uygulamadaki e-posta/şifrenizle girin.

Panel yalnızca publishable anahtarı kullanır; liste, veritabanındaki fonksiyonların içinde "giriş yapan
kişi yönetici mi?" denetimiyle korunur. Yönetici olmayan biri giriş yapsa da hiçbir üye bilgisini göremez.
Yöneticiyi kaldırmak: `delete from public.yoneticiler where user_id = (select id from auth.users where email = '...');`

