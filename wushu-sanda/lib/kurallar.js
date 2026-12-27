'use strict';
// Varsayılan müsabaka kuralları. Hepsi ana hakem ekranından maç başlamadan değiştirilebilir.
// Uygulanacak reglamana göre kontrol edin (bkz. README, "Kurallar").

const VARSAYILAN = {
  mod: 'elektronik',      // 'elektronik': çoğunluk aynı anda basarsa puan | 'kart': her hakemin kartı ayrı
  hakemSayisi: 5,         // 3 veya 5 yan hakem
  pencereMs: 1500,        // elektronik modda basışların eşleşme süresi
  turSayisi: 3,
  turSn: 120,
  dinlenmeSn: 60,
  ikazPuani: 1,           // ikaz (admonition): rakibe
  ihtarPuani: 2,          // ihtar (warning): rakibe
  cikisPuani: 2,          // platformdan düşme: rakibe
  sayimPuani: 2,          // zorunlu sayım: rakibe
  turCikisSiniri: 2,      // bir turda bu kadar platform dışı → tur kaybı (0: kapalı)
  turSayimSiniri: 2,      // bir turda bu kadar sayım → tur kaybı (0: kapalı)
  macSayimSiniri: 3,      // maçta bu kadar sayım → maç kaybı (0: kapalı)
  macIhtarSiniri: 3,      // maçta bu kadar ihtar → diskalifiye (0: kapalı)
  ustunlukFarki: 12,      // turda bu puan farkı → üstünlük (0: kapalı, yalnız elektronik mod)
  ustunlukSonucu: 'mac'   // 'tur' veya 'mac'
};

// Yan hakem tuşları
const TEKNIKLER = [
  { kod: 'yumruk', ad: 'Yumruk (baş / gövde)', puan: 1 },
  { kod: 'uyluk', ad: 'Uyluğa tekme', puan: 1 },
  { kod: 'tekme', ad: 'Tekme (baş / gövde)', puan: 2 },
  { kod: 'dusurme', ad: 'Düşürme (ayakta kalarak)', puan: 2 }
];

const SINIRLAR = {
  pencereMs: [300, 5000], turSayisi: [1, 5], turSn: [10, 600], dinlenmeSn: [0, 600],
  ikazPuani: [0, 5], ihtarPuani: [0, 5], cikisPuani: [0, 5], sayimPuani: [0, 5],
  turCikisSiniri: [0, 10], turSayimSiniri: [0, 10], macSayimSiniri: [0, 10],
  macIhtarSiniri: [0, 10], ustunlukFarki: [0, 50]
};

function ayarDogrula(girdi = {}) {
  const a = { ...VARSAYILAN };
  for (const [k, [alt, ust]] of Object.entries(SINIRLAR)) {
    const v = Number(girdi[k]);
    if (girdi[k] !== undefined && girdi[k] !== '' && Number.isFinite(v)) {
      a[k] = Math.min(ust, Math.max(alt, Math.round(v)));
    }
  }
  if (girdi.mod === 'kart' || girdi.mod === 'elektronik') a.mod = girdi.mod;
  if (Number(girdi.hakemSayisi) === 3) a.hakemSayisi = 3;
  if (girdi.ustunlukSonucu === 'tur') a.ustunlukSonucu = 'tur';
  return a;
}

module.exports = { VARSAYILAN, TEKNIKLER, ayarDogrula };
