# Gizlilik Politikası ve KVKK Aydınlatma Metni

Son güncelleme: 13 Aralık 2026

Bu metin, Değerim mobil uygulamasını ("Uygulama") kullanırken kişisel verilerinizin nasıl işlendiğini 6698 sayılı Kişisel Verilerin Korunması Kanunu ("KVKK") kapsamında açıklar.

## 1. Veri sorumlusu

- Veri sorumlusu: {{YAYINCI}}
- İletişim: {{EPOSTA}}

## 2. Hesap ve cihazda tutulan veriler

- Uygulamayı kullanmak için ücretsiz bir hesap açmanız ve giriş yapmanız gerekir. Raporlarınız böylece hesabınızda saklanır ve telefonunuz değişse de kaybolmaz.
- Değerleme sırasında girdiğiniz bilgiler (il, ilçe, mahalle, ada/parsel, alan, haritada işaretlediğiniz parsel sınırı ve diğer özellikler) siz raporu kaydedene kadar yalnızca cihazınızda tutulur.
- Uygulamayı sildiğinizde cihazdaki kopyalar silinir; hesabınızdaki raporlar hesabınızı silene kadar kalır.

## 3. Hesap açtığınızda işlenen veriler

- **Kimlik ve iletişim:** adınız soyadınız ve e-posta adresiniz; isterseniz telefon numaranız.
- **Profil:** kendinizi nasıl tanımladığınız (bireysel, emlak danışmanı, yatırımcı, çiftçi/üretici, diğer) ve isterseniz yaşadığınız il. Bu bilgileri Profil sekmesinden istediğiniz zaman değiştirebilirsiniz.
- **Hesap güvenliği:** şifreniz (yalnızca geri döndürülemez biçimde şifrelenmiş olarak saklanır, kimse göremez), oturum bilgileri ve giriş zamanları.
- **Üyelik ve kullanım:** Premium aboneliğinizin olup olmadığı, planı (aylık/yıllık) ve bitiş tarihi; ücretsiz üyelikteki aylık hakkın takibi için o ay kaç analiz yaptığınız (yalnızca sayı; analizin içeriği değil).
- **Uygulama verisi:** buluta yedeklediğiniz raporlar (il, ilçe, mahalle, ada/parsel, alan, işaretlediyseniz parsel sınırının koordinatları, gayrimenkul özellikleri, hesaplanan değer ve rapor tarihi).
- T.C. kimlik numaranız, adresiniz, GPS konumunuz, rehberiniz veya fotoğraflarınız istenmez ve toplanmaz (konumun haritada kullanımı için 5. bölüme bakın). Telefon numaranız yalnızca profilinizde görünür; size arama, SMS veya reklam gönderilmez.

## 4. TKGM parsel dosyası

"TKGM parsel dosyasından doldur" özelliğinde seçtiğiniz GeoJSON/KML dosyası yalnızca cihazınızda okunur; dosya hiçbir sunucuya yüklenmez. Dosyadan yalnızca forma aktarılan bilgiler (il, ilçe, mahalle, ada, parsel, alan, nitelik) kullanılır.

## 5. Harita

- **Konumuma git:** Yalnızca bu düğmeye bastığınızda ve izin verirseniz telefonunuzun konumu alınır; harita o noktaya getirilir. Konumunuz kaydedilmez ve hiçbir sunucuya gönderilmez.
- **Harita görüntüleri:** Harita ve uydu görüntüleri OpenStreetMap Vakfı (harita) ve Esri (uydu) sunucularından indirilir. Bu sırada yalnızca görüntülenen harita parçası istenir; her web isteğinde olduğu gibi IP adresiniz bu sunucuların teknik kayıtlarında kısa süre tutulabilir.
- **Yer arama:** Arama kutusuna yazdığınız metin, "Ara" dediğinizde OpenStreetMap Nominatim hizmetine gönderilir. Başka bilgi gönderilmez.
- **İl / ilçe / mahalleyi doldurma:** Haritada "Bu sınırı kullan" dediğinizde, çizdiğiniz parselin orta noktasının koordinatı il, ilçe ve mahalleyi bulmak için bir kez OpenStreetMap Nominatim hizmetine gönderilir. Bu, telefonunuzun konumu değil, haritada işaretlediğiniz yerdir; başka bilgi gönderilmez. TKGM dosyasından il ve ilçe geldiyse bu sorgu yapılmaz.
- **Çevre analizi:** Analiz raporunda, işaretlediğiniz parselin orta noktasının koordinatı, yakındaki yolları, okulları, hastaneleri vb. bulmak için OpenStreetMap verisi sunan Overpass API sunucularından birine gönderilir (overpass-api.de, maps.mail.ru veya overpass.kumi.systems). Başka bilgi gönderilmez; sonuç yalnızca cihazınızda saklanır.
- Haritada çizdiğiniz parsel sınırı cihazınızda hesaplanır ve yalnızca raporunuzla birlikte saklanır.
- **TKGM:** Uygulama TKGM'ye bağlanmaz. "TKGM'den parseli aynen al" rehberindeki bağlantı TKGM'nin kendi sayfasını tarayıcınızda açar; sorguyu orada siz yaparsınız ve indirdiğiniz dosya yalnızca telefonunuzda okunur.

## 6. İşleme amaçları ve hukuki sebepler

- Hesabınızı oluşturmak, giriş yapmanızı ve şifrenizi sıfırlamanızı sağlamak,
- Profilinizi size göstermek (adınızla selamlama, profil sayfası),
- Raporlarınızı yedeklemek ve farklı cihazlarda size göstermek,
- Premium üyeliğinizi tanımak ve ücretsiz üyelikteki aylık analiz hakkını uygulamak,
- Hizmetin güvenliğini sağlamak, kötüye kullanımı önlemek ve uygulama hatalarını gidermek.

Bu veriler, hesap oluştururken sizin tarafınızdan elektronik ortamda iletilerek toplanır ve KVKK m.5/2-c (bir sözleşmenin kurulması veya ifası) ile m.5/2-f (veri sorumlusunun meşru menfaati: hizmet güvenliği) hukuki sebeplerine dayanılarak işlenir.

## 7. Aktarım ve hizmet sağlayıcılar

- Hesap ve rapor verileri, altyapı hizmeti alınan Supabase Inc. şirketinin Avrupa Birliği'ndeki (Frankfurt, Almanya) sunucularında saklanır. Bu aktarım KVKK m.9 kapsamında, yalnızca hizmetin sunulması amacıyla yapılır.
- Hesap doğrulama ve şifre yenileme e-postaları, e-posta gönderim hizmeti alınan Sendinblue SAS (Brevo, Fransa) aracılığıyla gönderilir. Bu amaçla yalnızca e-posta adresiniz ve tek kullanımlık kod iletilir.
- **Ödemeler:** Premium abonelik ödemesi doğrudan App Store (Apple) veya Google Play (Google) üzerinden yapılır. Kart ve ödeme bilgileriniz uygulamaya ya da bize hiçbir zaman ulaşmaz.
- Aboneliğin hesabınıza bağlanması ve doğrulanması için abonelik altyapısı hizmeti alınan RevenueCat Inc. (ABD) kullanılır. RevenueCat'e yalnızca hesabınızın rastgele kimlik numarası ve mağazanın satın alma kaydı (ürün, tarih, yenilenme durumu) iletilir; adınız, e-posta adresiniz veya raporlarınız gönderilmez.
- Güncel piyasa verisi (m² fiyatları) GitHub Inc. sunucularından indirilir. Bu sırada kişisel veriniz gönderilmez; ancak GitHub, her web isteğinde olduğu gibi IP adresinizi teknik kayıtlarında kısa süre tutabilir.
- Verileriniz satılmaz, reklam veya pazarlama amacıyla kullanılmaz. Uygulamada reklam, analitik veya izleme (tracking) aracı bulunmaz.
- **Hata kayıtları:** Uygulamada beklenmeyen bir hata oluşursa, hatayı düzeltebilmemiz için hata mesajı, teknik hata izi, cihaz platformu (Android/iOS) ve uygulama sürüm numarası yukarıdaki Supabase sunucularına **anonim olarak** gönderilir. Bu kayıtlara adınız, e-posta adresiniz, hesap kimliğiniz veya raporlarınız eklenmez; 90 gün sonra silinir (KVKK m.5/2-f: hizmetin güvenliği ve sürekliliği).
- Kanunen zorunlu hâllerde yetkili kamu kurum ve kuruluşlarıyla paylaşılabilir.

## 8. Saklama süresi

- Hesap verileriniz ve raporlarınız, hesabınızı silene kadar saklanır.
- Hesabınızı sildiğinizde hesabınız ve buluttaki tüm raporlarınız derhâl silinir; teknik yedeklerden de en geç 30 gün içinde kalıcı olarak silinir.

## 9. Hesabınızı silme

- **Uygulamada:** alttaki Profil sekmesi → "Hesabımı sil".
- **E-posta ile:** Uygulamaya erişemiyorsanız, hesabınızda kayıtlı e-posta adresinden {{EPOSTA}} adresine "Hesap silme talebi" konulu bir e-posta gönderin. Talebiniz en geç 30 gün içinde sonuçlandırılır.

## 10. Haklarınız (KVKK m.11)

Veri sorumlusuna başvurarak:

- Kişisel verilerinizin işlenip işlenmediğini öğrenme, işlenmişse buna ilişkin bilgi talep etme,
- İşlenme amacını ve bunların amacına uygun kullanılıp kullanılmadığını öğrenme,
- Yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme,
- Eksik veya yanlış işlenmişse düzeltilmesini isteme,
- KVKK m.7 çerçevesinde silinmesini veya yok edilmesini isteme,
- Düzeltme ve silme işlemlerinin, verilerin aktarıldığı üçüncü kişilere bildirilmesini isteme,
- Münhasıran otomatik sistemlerle analiz edilmesi sonucu aleyhinize bir sonucun ortaya çıkmasına itiraz etme,
- Kanuna aykırı işleme nedeniyle zarara uğramanız hâlinde zararın giderilmesini talep etme

haklarına sahipsiniz. Başvurularınızı {{EPOSTA}} adresine iletebilirsiniz; en geç 30 gün içinde ücretsiz olarak yanıtlanır.

## 11. Çocuklar

Uygulama 18 yaşından küçüklere yönelik değildir; bilerek çocuklara ait kişisel veri toplanmaz.

## 12. Güvenlik

Veriler aktarım sırasında şifrelenir (HTTPS/TLS). Veritabanında her kullanıcı yalnızca kendi raporlarına erişebilir (satır düzeyi güvenlik).

## 13. Değişiklikler

Bu metin güncellenebilir. Güncel sürüm her zaman uygulamanın "Hakkında" bölümünde ve web sayfasında yer alır; önemli değişiklikler uygulama içinde duyurulur.
