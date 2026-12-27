# Wushu Sanda Maç Puanlama Sistemi

Yan (puanlama) hakem, ana hakem ve skor ekranı. Salondaki yerel ağda, internet olmadan çalışır.
Ek paket kurulumu yoktur; yalnızca [Node.js](https://nodejs.org) 18 veya üstü gerekir.

## Kurulum

Kolay yol: Node.js kurduktan sonra **`BASLAT-Windows.bat`** (Mac'te `BASLAT-Mac.command`) dosyasına çift tıklayın.
Pencereyi maç boyunca kapatmayın. Elle başlatmak için:

1. Bilgisayara Node.js kurun ve bu klasörde `npm start` (veya `node server.js`) çalıştırın.
2. Terminalde adres ve iki PIN yazar:

   ```
   Adres:          http://192.168.1.20:8080
   Ana hakem PIN:  4821
   Yan hakem PIN:  7390
   ```

3. Tüm cihazları aynı Wi-Fi ağına bağlayıp adresi tarayıcıda açın.

| Cihaz | Ekran |
|---|---|
| Ana hakem bilgisayarı / tableti | Ana Hakem Ekranı |
| 3 veya 5 telefon / tablet | Yan Hakem Ekranı (her cihazda farklı hakem numarası) |
| Salon TV'si / projeksiyon | Skor Ekranı (PIN istemez) |

Sabit PIN veya port için: `ANA_PIN=1234 YAN_PIN=5678 PORT=9000 node server.js`.
Telefonlarda ekran kilidini (otomatik kapanma) kapatın. Bağlantı yalnızca HTTP olduğundan
sistemi herkese açık Wi-Fi'de veya internete açarak kullanmayın.
Windows güvenlik duvarı sorarsa özel ağda Node.js'e izin verin.

## Maç akışı

1. Ana hakem **Yeni maç kur** bölümünden sporcuları (ad, kulüp, tartı) ve gerekirse kuralları girer.
2. Yan hakem numaralarının yeşil yandığını kontrol eder.
3. **Başlat / Durdur** (klavyede boşluk tuşu). Yan hakemler yalnızca süre akarken
   (ve durduktan sonraki 2 saniyede) basabilir.
4. Düşme, dışarı, sayım, ikaz, ihtar gibi kararları ana hakem girer. Yanlış karar **Geri al**, yanlış yan hakem basışı **Sil** ile kaldırılır
   (tur onaylanmadan önce).
5. Süre bitince veya erken bitiş koşulu oluşunca sistem sonuç **önerir**; ana hakem onaylar ya da değiştirir.
6. Dinlenme kendiliğinden sayılır. İki tur alan maçı kazanır. Nakavt, sakatlık, diskalifiye gibi
   durumlarda **Maçı bitir** kullanılır.
7. Biten maçlar CSV olarak indirilebilir (Excel'de açılır).

## Puan hesabı (IWUF 2024)

Kaynak: [Wushu Sanda Competition Rules & Judging Methods (2024)](https://www.iwuf.org/xhimg/soft/240912/WUSHU-SANDA-COMPETITION-RULES-JUDGING-METHODS-2024.pdf).
Parantez içindekiler madde numarasıdır. Köşeler kırmızı ve mavidir (7.2).

### Yan hakem (16.6.1: yalnız yumruk ve tekme)

| Tuş | Teknik |
|---|---|
| +1 | Baş / gövdeye yumruk (21.2.1), uyluğa tekme (21.2.2) |
| +2 | Baş / gövdeye tekme (21.1.3) |

Teknik net ve etkili değilse, tutuşma (clinch) sırasındaysa puan verilmez (21.3).

### Ana hakem (platform hakemi ve kayıtçı kararları)

| Durum | Puan | Kime |
|---|---|---|
| Yere düştü, rakip ayakta (21.1.2) | 2 | Rakibe |
| Platformdan düştü (21.1.1) | 2 | Rakibe |
| Zorunlu 8 sayımı (21.1.5) | 2 | Rakibe |
| İhtar: kişisel faul (21.1.6) | 2 | Rakibe |
| İkaz: teknik faul (21.2.7) | 1 | Rakibe |
| 5 sn içinde hücum etmedi (21.2.5) | 1 | Rakibe |
| Kendini attı, 3 sn kalkmadı (21.2.6) | 1 | Rakibe |
| Birlikte düşüşte sonra düştü (21.2.3) | 1 | Kendisine |
| Süpürmeyle düşürdü, hemen kalktı (21.1.4) | 2 | Kendisine |
| Süpürmeyle düşürdü, kalkamadı (21.2.4) | 1 | Kendisine |

İkisi birden düşer ya da platformdan çıkarsa puan yoktur (21.3.2). Her karar süreyi durdurur (23).

### Tur ve maç

- Her yan hakemin kartı = kendi yumruk/tekme puanları + ana hakem kararlarından gelen puanlar.
  Turu, kartların çoğunluğunu alan kazanır (24.2.1).
- Kartta eşitlik: daha az ihtar → daha az ikaz → daha hafif sporcu → berabere (24.2.4).
- Bir turda 2 sayım veya 2 kez platformdan düşme turu kaybettirir (24.2.2, 24.2.3).
- Maçta 3 sayım veya 3 ihtar maçı kaybettirir (24.1.3, 22.3.3).
- Bütün yan hakemlerin kartında 12 puan fark maçı bitirir (24.1.4).
- İki tur alan maçı kazanır (24.3.1). Turlar eşit kalırsa ligde berabere; elemede daha az ihtar,
  daha az ikaz, o da eşitse ek tur (24.3.5, 24.3.6).
- Nakavt, sakatlık, teknik üstünlük, çekilme gibi durumlar **Maçı bitir** ile girilir.
- **Kayıt Formu** tablosu ve CSV, kural kitabındaki Ek 10 sütunlarını izler.

### Kitaptan ayrılan noktalar

- Kitaba göre hakem kararları tur sonunda açıklanır (16.6.2). Skor ekranında varsayılan olarak canlı
  gösterilir; **Skor ekranında hakem puanları → Tur bitince** seçilebilir.
- Kitap elektronik puanlama sisteminden söz eder ama nasıl hesapladığını tarif etmez. **Elektronik
  ortak skor** seçeneği (hakemlerin çoğunluğu 1,5 sn içinde aynı puana basarsa yazılır) bu sisteme
  özgüdür, resmî yöntem değildir.

Bu yazılım IWUF onaylı bir puanlama sistemi değildir. Federasyonunuzun ek talimatı varsa onu da kontrol edin.

## Dosyalar

```
server.js            HTTP sunucusu, canlı yayın (SSE), PIN kontrolü
lib/kurallar.js      Varsayılan kurallar ve teknikler
lib/mac.js           Puan, tur ve maç hesabı
public/              Ana hakem, yan hakem ve skor ekranları
test/                Otomatik testler (npm test)
veri/                Çalışırken oluşur: devam eden maç ve biten maçlar
```

Sunucu kapanıp açılırsa devam eden maç kaldığı yerden yüklenir. Süre akarken kapanırsa o sırada
geçen zaman da süreden düşer.
