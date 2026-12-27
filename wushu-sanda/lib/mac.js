'use strict';
// Maç durumu ve puan hesabı. Ağ/dosya işlemi yok; zaman dışarıdan verilir (test edilebilir).
const { TEKNIKLER, ayarDogrula } = require('./kurallar');

const RENKLER = ['kirmizi', 'siyah'];
const AD = { kirmizi: 'Kırmızı', siyah: 'Siyah', berabere: 'Berabere' };
const rakip = (r) => (r === 'kirmizi' ? 'siyah' : 'kirmizi');
const EK_SURE_MS = 2000; // süre durduktan sonra son hareket için basış kabul süresi

class Hata extends Error {}
const sart = (kosul, mesaj) => { if (!kosul) throw new Hata(mesaj); };
const renkSart = (r) => sart(RENKLER.includes(r), 'Geçersiz köşe');

function sporcu(g = {}) {
  const metin = (v) => String(v ?? '').trim().slice(0, 60);
  const kilo = Number(g.kilo);
  return { ad: metin(g.ad), kulup: metin(g.kulup), kilo: kilo > 0 && kilo < 300 ? kilo : null };
}

function yeniMac(girdi = {}) {
  const ayar = ayarDogrula(girdi.ayar);
  return {
    macNo: String(girdi.macNo ?? '').slice(0, 20),
    kategori: String(girdi.kategori ?? '').slice(0, 60),
    ayar,
    kirmizi: sporcu(girdi.kirmizi),
    siyah: sporcu(girdi.siyah),
    faz: 'hazir', // hazir | tur | karar | dinlenme | bitti
    tur: 1,
    saat: { calisiyor: false, kalanMs: ayar.turSn * 1000, baslangic: 0, durusAni: 0 },
    olaylar: [],
    basislar: [],
    turlar: [],
    sonuc: null,
    sayac: 0
  };
}

function kalanMs(m, simdi) {
  const s = m.saat;
  return s.calisiyor ? Math.max(0, s.kalanMs - (simdi - s.baslangic)) : s.kalanMs;
}

function durdur(m, simdi) {
  if (!m.saat.calisiyor) return;
  m.saat.kalanMs = kalanMs(m, simdi);
  m.saat.calisiyor = false;
  m.saat.durusAni = simdi;
}

function baslat(m, simdi) {
  sart(m.saat.kalanMs > 0, 'Süre doldu');
  m.saat.calisiyor = true;
  m.saat.baslangic = simdi;
}

// Süre dolduysa fazı ilerletir. Değişiklik olduysa true.
function zamanKontrol(m, simdi) {
  if (!m.saat.calisiyor || kalanMs(m, simdi) > 0) return false;
  durdur(m, simdi);
  if (m.faz === 'tur') m.faz = 'karar';
  else if (m.faz === 'dinlenme') turHazirla(m);
  return true;
}

function turHazirla(m) {
  m.faz = 'hazir';
  m.saat = { calisiyor: false, kalanMs: m.ayar.turSn * 1000, baslangic: 0, durusAni: 0 };
}

const gecerli = (liste, tur) => liste.filter((x) => !x.iptal && (tur === undefined || x.tur === tur));
const say = (m, tip, renk, tur) => gecerli(m.olaylar, tur).filter((o) => o.tip === tip && o.renk === renk).length;

// Hakem olaylarından (ikaz, ihtar, çıkış, sayım, düzeltme) ve elektronik puanlardan toplam
function puanlar(m, tur) {
  const t = { kirmizi: 0, siyah: 0 };
  const a = m.ayar;
  for (const o of gecerli(m.olaylar, tur)) {
    if (o.tip === 'puan' || o.tip === 'duzeltme') t[o.renk] += o.puan;
    else t[rakip(o.renk)] += a[o.tip + 'Puani'];
  }
  return t;
}

// Kart modunda bir yan hakemin kartı: kendi basışları + ana hakemin verdiği olaylar
function hakemKarti(m, hakem, tur) {
  const t = puanlar({ ...m, olaylar: m.olaylar.filter((o) => o.tip !== 'puan') }, tur);
  for (const b of gecerli(m.basislar, tur)) if (b.hakem === hakem) t[b.renk] += b.puan;
  return t;
}

// Eşitlikte: az ihtar → az ikaz → hafif sporcu → berabere
function esitlikBoz(m, tur) {
  for (const [tip, metin] of [['ihtar', 'daha az ihtar'], ['ikaz', 'daha az ikaz']]) {
    const k = say(m, tip, 'kirmizi', tur);
    const s = say(m, tip, 'siyah', tur);
    if (k !== s) return { kazanan: k < s ? 'kirmizi' : 'siyah', gerekce: metin };
  }
  const { kilo: k } = m.kirmizi;
  const { kilo: s } = m.siyah;
  if (k && s && k !== s) return { kazanan: k < s ? 'kirmizi' : 'siyah', gerekce: 'daha hafif sporcu' };
  return { kazanan: 'berabere', gerekce: 'eşitlik' };
}

function kartlar(m, tur) {
  return Array.from({ length: m.ayar.hakemSayisi }, (_, i) => {
    const skor = hakemKarti(m, i + 1, tur);
    const karar = skor.kirmizi === skor.siyah
      ? esitlikBoz(m, tur).kazanan
      : skor.kirmizi > skor.siyah ? 'kirmizi' : 'siyah';
    return { hakem: i + 1, ...skor, karar };
  });
}

// Skor ekranı için her yan hakemin kendi puanı.
// Elektronik modda yalnız kendi basışları; kart modunda kartı (ana hakem olayları dahil).
function hakemPuanlari(m, tur) {
  return Array.from({ length: m.ayar.hakemSayisi }, (_, i) => {
    const hakem = i + 1;
    if (m.ayar.mod === 'kart') return { hakem, ...hakemKarti(m, hakem, tur) };
    const t = { hakem, kirmizi: 0, siyah: 0 };
    for (const b of gecerli(m.basislar, tur)) if (b.hakem === hakem) t[b.renk] += b.puan;
    return t;
  });
}

// Süre sonunda puana göre tur kararı
function puanKarari(m) {
  if (m.ayar.mod === 'kart') {
    const liste = kartlar(m, m.tur);
    const k = liste.filter((c) => c.karar === 'kirmizi').length;
    const s = liste.filter((c) => c.karar === 'siyah').length;
    const kazanan = k === s ? 'berabere' : k > s ? 'kirmizi' : 'siyah';
    return { kazanan, gerekce: `hakem kartları ${k}-${s}`, kapsam: 'tur' };
  }
  const p = puanlar(m, m.tur);
  if (p.kirmizi !== p.siyah) {
    return { kazanan: p.kirmizi > p.siyah ? 'kirmizi' : 'siyah', gerekce: `puan ${p.kirmizi}-${p.siyah}`, kapsam: 'tur' };
  }
  return { ...esitlikBoz(m, m.tur), kapsam: 'tur' };
}

// Süre dolmadan turu/maçı bitiren durum varsa döner. Ana hakem onaylar.
function erkenBitis(m) {
  const a = m.ayar;
  for (const r of RENKLER) {
    const k = rakip(r);
    if (a.macSayimSiniri && say(m, 'sayim', r) >= a.macSayimSiniri) {
      return { kazanan: k, kapsam: 'mac', gerekce: `${AD[r]} ${a.macSayimSiniri} kez sayım aldı` };
    }
    if (a.macIhtarSiniri && say(m, 'ihtar', r) >= a.macIhtarSiniri) {
      return { kazanan: k, kapsam: 'mac', gerekce: `${AD[r]} ${a.macIhtarSiniri} ihtarla diskalifiye` };
    }
  }
  for (const r of RENKLER) {
    const k = rakip(r);
    if (a.turSayimSiniri && say(m, 'sayim', r, m.tur) >= a.turSayimSiniri) {
      return { kazanan: k, kapsam: 'tur', gerekce: `${AD[r]} bu turda ${a.turSayimSiniri} kez sayım aldı` };
    }
    if (a.turCikisSiniri && say(m, 'cikis', r, m.tur) >= a.turCikisSiniri) {
      return { kazanan: k, kapsam: 'tur', gerekce: `${AD[r]} ${a.turCikisSiniri} kez platformdan düştü` };
    }
  }
  if (a.mod === 'elektronik' && a.ustunlukFarki) {
    const p = puanlar(m, m.tur);
    const fark = p.kirmizi - p.siyah;
    if (Math.abs(fark) >= a.ustunlukFarki) {
      return { kazanan: fark > 0 ? 'kirmizi' : 'siyah', kapsam: a.ustunlukSonucu, gerekce: `${Math.abs(fark)} puan üstünlük` };
    }
  }
  return null;
}

function oneri(m) {
  if (m.faz !== 'tur' && m.faz !== 'karar') return null;
  return erkenBitis(m) || (m.faz === 'karar' ? puanKarari(m) : null);
}

const turSayilari = (m) => ({
  kirmizi: m.turlar.filter((t) => t.kazanan === 'kirmizi').length,
  siyah: m.turlar.filter((t) => t.kazanan === 'siyah').length
});

function macBitir(m, kazanan, gerekce, simdi) {
  durdur(m, simdi);
  m.faz = 'bitti';
  m.sonuc = { kazanan, gerekce, zaman: simdi };
}

function olayEkle(m, olay) {
  const o = { id: ++m.sayac, tur: m.tur, ...olay };
  m.olaylar.push(o);
  return o;
}

// Yan hakem basışı
function bas(m, { hakem, renk, teknik }, simdi) {
  renkSart(renk);
  sart(Number.isInteger(hakem) && hakem >= 1 && hakem <= m.ayar.hakemSayisi, 'Geçersiz hakem numarası');
  const t = TEKNIKLER.find((x) => x.kod === teknik);
  sart(t, 'Geçersiz teknik');
  const acik = (m.faz === 'tur' || m.faz === 'karar') &&
    (m.saat.calisiyor || (m.saat.durusAni && simdi - m.saat.durusAni <= EK_SURE_MS));
  sart(acik, 'Süre durdu, basış alınmadı');

  const b = { id: ++m.sayac, tur: m.tur, hakem, renk, teknik, puan: t.puan, zaman: simdi, olay: null };
  m.basislar.push(b);
  if (m.ayar.mod !== 'elektronik') return;

  // Aynı köşe ve aynı puan değeri eşleşir
  const uyan = (x) => x.renk === renk && x.puan === t.puan && x.tur === m.tur && simdi - x.zaman <= m.ayar.pencereMs;

  // Az önce onaylanan puana geç kalan hakem ikinci bir puan başlatmasın
  const onayli = m.olaylar.find((o) => o.tip === 'puan' && uyan(o) && !o.hakemler.includes(hakem));
  if (onayli) {
    onayli.hakemler.push(hakem);
    b.olay = onayli.id;
    return;
  }
  const bekleyen = new Map();
  for (const x of m.basislar) if (!x.iptal && x.olay === null && uyan(x) && !bekleyen.has(x.hakem)) bekleyen.set(x.hakem, x);
  if (bekleyen.size < Math.floor(m.ayar.hakemSayisi / 2) + 1) return;

  const grup = [...bekleyen.values()];
  const o = olayEkle(m, {
    tip: 'puan', renk, puan: t.puan, teknik, hakemler: grup.map((x) => x.hakem),
    zaman: Math.min(...grup.map((x) => x.zaman))
  });
  grup.forEach((x) => { x.olay = o.id; });
}

// Ana hakem işlemleri
const ISLEMLER = {
  baslat(m, _, simdi) {
    sart(m.faz === 'hazir' || m.faz === 'tur' || m.faz === 'dinlenme', 'Şu an başlatılamaz');
    if (m.faz === 'dinlenme') turHazirla(m);
    sart(m.kirmizi.ad && m.siyah.ad, 'Önce sporcu adlarını girip maçı kurun');
    m.faz = 'tur';
    baslat(m, simdi);
  },
  durdur(m, _, simdi) {
    sart(m.faz === 'tur', 'Devam eden tur yok');
    durdur(m, simdi);
  },
  turuBitir(m, _, simdi) {
    sart(m.faz === 'tur', 'Devam eden tur yok');
    durdur(m, simdi);
    m.faz = 'karar';
  },
  // ikaz / ihtar / cikis / sayim: renk = kuralı ihlal eden sporcu
  olay(m, { tip, renk }, simdi) {
    renkSart(renk);
    sart(['ikaz', 'ihtar', 'cikis', 'sayim'].includes(tip), 'Geçersiz olay');
    sart(m.faz === 'tur' || m.faz === 'karar', 'Olay yalnızca tur sırasında girilir');
    if (tip === 'cikis' || tip === 'sayim') durdur(m, simdi);
    olayEkle(m, { tip, renk, zaman: simdi });
    if (erkenBitis(m)) durdur(m, simdi);
  },
  duzeltme(m, { renk, puan }, simdi) {
    renkSart(renk);
    sart(puan === 1 || puan === -1, 'Düzeltme +1 veya -1 olabilir');
    sart(m.ayar.mod === 'elektronik', 'Puan düzeltme yalnız elektronik modda');
    sart(m.faz === 'tur' || m.faz === 'karar', 'Düzeltme yalnızca tur sırasında yapılır');
    olayEkle(m, { tip: 'duzeltme', renk, puan, zaman: simdi });
  },
  iptal(m, { id }) {
    sart(m.faz === 'tur' || m.faz === 'karar', 'Onaylanmış tur değiştirilemez');
    const o = m.olaylar.find((x) => x.id === id && x.tur === m.tur && !x.iptal);
    sart(o, 'Olay bulunamadı');
    o.iptal = true;
  },
  // Tur sonucunu onayla. kazanan verilirse ana hakem öneriyi değiştirmiş olur.
  turOnayla(m, { kazanan, gerekce }, simdi) {
    sart(m.faz === 'karar' || (m.faz === 'tur' && erkenBitis(m)), 'Onaylanacak tur yok');
    const o = oneri(m);
    const secilen = kazanan || o.kazanan;
    sart([...RENKLER, 'berabere'].includes(secilen), 'Geçersiz kazanan');
    const neden = secilen === o.kazanan ? o.gerekce : String(gerekce || 'ana hakem kararı').slice(0, 100);
    const macBiter = o.kapsam === 'mac' && secilen === o.kazanan;
    durdur(m, simdi);
    m.turlar.push({
      tur: m.tur, kazanan: secilen, gerekce: neden, skor: puanlar(m, m.tur),
      kartlar: m.ayar.mod === 'kart' ? kartlar(m, m.tur) : null
    });
    if (macBiter) return macBitir(m, secilen, neden, simdi);

    const t = turSayilari(m);
    const gerekli = Math.floor(m.ayar.turSayisi / 2) + 1;
    for (const r of RENKLER) if (t[r] >= gerekli) return macBitir(m, r, `tur ${t.kirmizi}-${t.siyah}`, simdi);
    if (m.tur >= m.ayar.turSayisi && t.kirmizi !== t.siyah) {
      return macBitir(m, t.kirmizi > t.siyah ? 'kirmizi' : 'siyah', `tur ${t.kirmizi}-${t.siyah}`, simdi);
    }
    // Eşitlik son turdan sonra sürüyorsa ek tur oynanır (veya ana hakem maçı bitirir)
    m.tur += 1;
    m.faz = 'dinlenme';
    m.saat = { calisiyor: false, kalanMs: m.ayar.dinlenmeSn * 1000, baslangic: 0, durusAni: 0 };
    if (m.saat.kalanMs > 0) baslat(m, simdi);
    else turHazirla(m);
  },
  // Nakavt, sakatlık, diskalifiye, çekilme vb.
  macBitir(m, { kazanan, gerekce }, simdi) {
    sart(m.faz !== 'bitti', 'Maç zaten bitti');
    sart([...RENKLER, 'berabere'].includes(kazanan), 'Geçersiz kazanan');
    macBitir(m, kazanan, String(gerekce || 'ana hakem kararı').slice(0, 100), simdi);
  }
};

function islem(m, ad, veri, simdi) {
  zamanKontrol(m, simdi);
  sart(Object.hasOwn(ISLEMLER, ad), 'Bilinmeyen işlem');
  ISLEMLER[ad](m, veri || {}, simdi);
}

// Ekrana göre gönderilecek görünüm
function gorunum(m, rol, simdi) {
  const temel = {
    macNo: m.macNo, kategori: m.kategori, ayar: m.ayar, kirmizi: m.kirmizi, siyah: m.siyah,
    faz: m.faz, tur: m.tur, calisiyor: m.saat.calisiyor, kalanMs: kalanMs(m, simdi),
    sonuc: m.sonuc, turSayilari: turSayilari(m)
  };
  if (rol === 'yan') return temel; // yan hakem skoru görmez

  const kart = m.ayar.mod === 'kart';
  const aktif = m.faz === 'tur' || m.faz === 'karar';
  const gosterilen = aktif ? m.tur : m.turlar.at(-1)?.tur ?? m.tur;
  const durum = {};
  for (const r of RENKLER) {
    durum[r] = {
      ikaz: say(m, 'ikaz', r, gosterilen), ihtar: say(m, 'ihtar', r), cikis: say(m, 'cikis', r, gosterilen),
      sayim: say(m, 'sayim', r, gosterilen)
    };
  }
  Object.assign(temel, {
    skor: kart ? null : puanlar(m, gosterilen),
    durum,
    hakemPuanlari: hakemPuanlari(m, gosterilen),
    turlar: m.turlar
  });
  if (rol !== 'ana') return temel;
  return Object.assign(temel, {
    oneri: oneri(m),
    olaylar: gecerli(m.olaylar, m.tur).slice(-40).reverse(),
    basislar: gecerli(m.basislar, m.tur).slice(-30).reverse(),
    kartlar: kart ? kartlar(m, gosterilen) : null
  });
}

module.exports = { yeniMac, bas, islem, zamanKontrol, gorunum, puanlar, kartlar, oneri, kalanMs, Hata, AD };
