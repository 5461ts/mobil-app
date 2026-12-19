# Uydu görüntüsü lisansı (Esri)

## Neden?

Haritadaki uydu görüntüsü Esri World Imagery'den gelir. Esri'nin **anahtarsız** ücretsiz adresi
ticari kullanım için değildir; Değerim'de ücretli Premium olduğu için bu adres artık kullanılmıyor.

Uygulama şimdi Esri'nin **API anahtarıyla** çalışan adresini kullanıyor (ArcGIS Location Platform).
Bu hesap ticari uygulamalara izin veriyor ve aylık bir ücretsiz kullanım payı var. Pay aşılırsa
kullanım kadar ücret çıkar. Güncel pay ve fiyat için bkz. https://location.arcgis.com/pricing/

**Anahtar tanımlanmazsa** uygulama hata vermez: uydu düğmesi gizlenir ve harita sokak
haritası (OpenStreetMap) olarak açılır.

## Kurulum (bir kez, yaklaşık 10 dakika)

1. https://location.arcgis.com adresinden **ücretsiz ArcGIS Location Platform hesabı** açın
   (hesabı ve şifreyi kendiniz oluşturun).
2. Giriş yaptıktan sonra **Developer credentials → New developer credentials → API key** seçin.
3. Yetkilerde (privileges) yalnızca **Basemaps** işaretli olsun. Başka yetki vermeyin.
4. Oluşan anahtarı kopyalayın (`AAPT...` ile başlar).
5. GitHub'da depo → **Settings → Secrets and variables → Actions → Variables → New repository variable**:
   - Name: `ESRI_ANAHTARI`
   - Value: kopyaladığınız anahtar
6. Yeni bir APK / IPA / AAB derlemesi başlatın. Uydu düğmesi geri gelir.

## Bilmeniz gerekenler

- Anahtar uygulamanın içine gömülür; mobil uygulamalarda bu olağandır. Kötüye kullanıma karşı
  ArcGIS panelinden **kullanım uyarısı / limit** tanımlayın.
- Haritada "Powered by Esri" ve veri kaynakları yazısı görünmek zorundadır; uygulama bunu gösteriyor.
- Gizlilik politikası zaten "uydu görüntüleri Esri sunucularından indirilir" diyor; değişiklik gerekmez.
