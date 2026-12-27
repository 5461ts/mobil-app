'use strict';
// IWUF "Wushu Sanda Competition Rules & Judging Methods (2024)". Parantezdekiler madde numarasıdır.

// Kural kitabındaki sabit değerler
const SABIT = {
  turSayisi: 3,          // 2.2: üç turdan ikisini alan kazanır
  turCikisSiniri: 2,     // 24.2.3: bir turda 2 kez platform dışı → tur kaybı
  turSayimSiniri: 2,     // 24.2.2: bir turda 2 sayım → tur kaybı
  macSayimSiniri: 3,     // 24.1.3: maçta 3 sayım → maç kaybı
  macIhtarSiniri: 3,     // 22.3.3: 3 kişisel faul → diskalifiye
  ustunlukFarki: 12      // 24.1.4: tüm yan hakemlerde 12 puan fark → maçı kazanır
};

// Organizasyona göre değişen ayarlar (ana hakem ekranından)
const VARSAYILAN = {
  mod: 'kart',           // 'kart': kural kitabındaki yöntem | 'elektronik': ortak toplam (kitapta algoritması yok)
  sistem: 'eleme',       // 'eleme' veya 'lig' (24.3.5 - 24.3.6)
  kartGoster: 'canli',   // skor ekranında hakem puanları: 'canli' veya 'turSonu' (16.6.2)
  hakemSayisi: 5,        // 3 veya 5 (14.2)
  turSn: 120,            // 2.2: küçük ve gençlerde 90 sn olabilir
  dinlenmeSn: 60,
  pencereMs: 1500        // yalnız elektronik mod
};

// Yan hakemler yalnız yumruk ve tekme puanlar (16.6.1)
const TEKNIKLER = [
  { kod: 'bir', ad: 'Yumruk (baş, gövde) · Uyluğa tekme', puan: 1 },   // 21.2.1, 21.2.2
  { kod: 'iki', ad: 'Tekme (baş, gövde)', puan: 2 }                    // 21.1.3
];

// Platform hakeminin kararları (16.5.3, 16.7). Düğme, olayı yapan sporcunun köşesindedir.
const OLAYLAR = {
  dusus:      { ad: 'Yere düştü (rakip ayakta)', kisa: 'Düşme', puan: 2, kime: 'rakip' },       // 21.1.2
  cikis:      { ad: 'Platformdan düştü', kisa: 'Dışarı', puan: 2, kime: 'rakip' },              // 21.1.1
  sayim:      { ad: 'Zorunlu 8 sayımı (faul dışı)', kisa: 'Sayım', puan: 2, kime: 'rakip' },    // 21.1.5
  ihtar:      { ad: 'İhtar: kişisel faul', kisa: 'İhtar', puan: 2, kime: 'rakip' },             // 21.1.6
  ikaz:       { ad: 'İkaz: teknik faul', kisa: 'İkaz', puan: 1, kime: 'rakip' },                // 21.2.7
  pasif:      { ad: '5 sn içinde hücum etmedi', kisa: 'Pasiflik', puan: 1, kime: 'rakip' },     // 21.2.5
  kalkmadi:   { ad: 'Kendini attı, 3 sn kalkmadı', kisa: '3 sn', puan: 1, kime: 'rakip' },      // 21.2.6
  sonraDusen: { ad: 'Birlikte düşüşte sonra düştü', kisa: 'Sonra düştü', puan: 1, kime: 'kendi' },           // 21.2.3
  supurme2:   { ad: 'Süpürmeyle düşürdü, hemen kalktı', kisa: 'Süpürme', puan: 2, kime: 'kendi' },           // 21.1.4
  supurme1:   { ad: 'Süpürmeyle düşürdü, kalkamadı', kisa: 'Süpürme', puan: 1, kime: 'kendi' }               // 21.2.4
};

const SINIRLAR = { turSn: [10, 600], dinlenmeSn: [0, 600], pencereMs: [300, 5000] };

function ayarDogrula(girdi = {}) {
  const a = { ...VARSAYILAN };
  for (const [k, [alt, ust]] of Object.entries(SINIRLAR)) {
    const v = Number(girdi[k]);
    if (girdi[k] !== undefined && girdi[k] !== '' && Number.isFinite(v)) a[k] = Math.min(ust, Math.max(alt, Math.round(v)));
  }
  if (girdi.mod === 'elektronik') a.mod = 'elektronik';
  if (girdi.sistem === 'lig') a.sistem = 'lig';
  if (girdi.kartGoster === 'turSonu') a.kartGoster = 'turSonu';
  if (Number(girdi.hakemSayisi) === 3) a.hakemSayisi = 3;
  return a;
}

module.exports = { SABIT, VARSAYILAN, TEKNIKLER, OLAYLAR, ayarDogrula };
