# Wushu Sanda Maç Puanlama Sistemi

Yan (puanlama) hakem, ana hakem ve skor ekranı. Salondaki yerel ağda, internet olmadan çalışır.
Ek paket kurulumu yoktur; yalnızca [Node.js](https://nodejs.org) 18 veya üstü gerekir.

## Kurulum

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
4. İkaz, ihtar, platformdan düşme ve sayımı ana hakem girer. Yanlış giriş **Geri al** ile silinir
   (tur onaylanmadan önce).
5. Süre bitince veya erken bitiş koşulu oluşunca sistem sonuç **önerir**; ana hakem onaylar ya da değiştirir.
6. Dinlenme kendiliğinden sayılır. İki tur alan maçı kazanır. Nakavt, sakatlık, diskalifiye gibi
   durumlarda **Maçı bitir** kullanılır.
7. Biten maçlar CSV olarak indirilebilir (Excel'de açılır).

## Puan hesabı

| Durum | Puan | Kim girer |
|---|---|---|
| Baş / gövdeye yumruk | 1 | Yan hakem |
| Uyluğa tekme | 1 | Yan hakem |
| Baş / gövdeye tekme | 2 | Yan hakem |
| Rakibi düşürüp ayakta kalma | 2 | Yan hakem |
| Rakip platformdan düştü | 2 | Ana hakem |
| Rakibe zorunlu sayım | 2 | Ana hakem |
| Rakibe ikaz (admonition) | 1 | Ana hakem |
| Rakibe ihtar (warning) | 2 | Ana hakem |

**Elektronik mod (varsayılan):** aynı köşeye aynı puan değerini, 1,5 saniye içinde hakemlerin
çoğunluğu (5'te 3, 3'te 2) basarsa puan yazılır.

**Hakem kartı modu:** her hakemin basışları kendi kartında toplanır, ana hakem olayları tüm kartlara
eklenir. Turu kartların çoğunluğunu alan kazanır. Kartlar tur onaylanınca skor ekranında açıklanır.

**Tur / maç sonucu:**
- Süre sonunda puanı (veya kart çoğunluğu) yüksek olan turu alır.
- Eşitlikte sırasıyla: daha az ihtar, daha az ikaz, daha hafif sporcu; hepsi eşitse berabere.
- Bir turda 2 kez platformdan düşen veya 2 sayım alan turu kaybeder.
- Maçta 3 sayım ya da 3 ihtar alan maçı kaybeder.
- Turda 12 puan fark üstünlük sayılır (yalnız elektronik mod).
- Son turdan sonra eşitlik sürerse ek tur açılır; ana hakem isterse maçı elle bitirir.

## Kurallar — turnuvadan önce kontrol edin

Varsayılanlar IWUF Sanda kurallarının arama özetlerine ve genel uygulamaya dayanır. Resmî 2024
metni bu sistem yazılırken açılıp **satır satır doğrulanamadı**. Özellikle turda düşme / sayım
sınırı, ihtar sınırı, eşitlik bozma sırası ve 12 puan üstünlüğün turu mu maçı mı bitirdiği
uygulayacağınız reglamandan kontrol edilmelidir. Tüm sayılar **Kural ayarları** bölümünden
değiştirilebilir; kalıcı değişiklik için `lib/kurallar.js`.

- [IWUF Wushu Sanda Competition Rules & Judging Methods (2024)](https://www.iwuf.org/xhimg/soft/240912/WUSHU-SANDA-COMPETITION-RULES-JUDGING-METHODS-2024.pdf)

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
