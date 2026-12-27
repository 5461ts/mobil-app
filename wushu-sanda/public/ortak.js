'use strict';
const $ = (s) => document.querySelector(s);
const RENK_AD = { kirmizi: 'Kırmızı', siyah: 'Siyah', berabere: 'Berabere' };
const FAZ_AD = { hazir: 'Hazır', tur: 'Mücadele', karar: 'Tur kararı bekleniyor', dinlenme: 'Dinlenme', bitti: 'Maç bitti' };

function el(etiket, ozellik = {}, ...cocuk) {
  const e = Object.assign(document.createElement(etiket), ozellik);
  e.append(...cocuk.filter((c) => c !== null && c !== undefined));
  return e;
}

function uyar(mesaj) {
  let u = $('.uyari');
  if (!u) document.body.append(u = el('div', { className: 'uyari' }));
  u.textContent = mesaj;
  u.hidden = false;
  clearTimeout(uyar.t);
  uyar.t = setTimeout(() => { u.hidden = true; }, 2500);
}

// Canlı bağlantı; saat sunucudan gelen kalan süreye göre yerelde akıtılır
function baglan(parametre, durumGeldi) {
  const bant = el('div', { className: 'kopuk', textContent: 'Bağlantı yok, yeniden deneniyor…', hidden: true });
  document.body.append(bant);
  const baglanti = { durum: null, acik: false, alindi: 0 };
  const es = new EventSource('olaylar?' + new URLSearchParams(parametre));
  es.onmessage = (e) => {
    baglanti.durum = JSON.parse(e.data);
    baglanti.alindi = performance.now();
    baglanti.acik = true;
    bant.hidden = true;
    durumGeldi(baglanti.durum);
  };
  es.onerror = () => { baglanti.acik = false; bant.hidden = false; };
  baglanti.kalan = () => {
    const d = baglanti.durum;
    if (!d) return 0;
    return d.calisiyor ? Math.max(0, d.kalanMs - (performance.now() - baglanti.alindi)) : d.kalanMs;
  };
  return baglanti;
}

function sureYaz(ms) {
  const sn = Math.ceil(ms / 1000);
  return `${Math.floor(sn / 60)}:${String(sn % 60).padStart(2, '0')}`;
}

async function komut(govde) {
  try {
    const c = await fetch('komut', {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(govde),
      signal: AbortSignal.timeout(4000)
    });
    const v = await c.json();
    if (!c.ok) { uyar(v.hata); return false; }
    return true;
  } catch {
    uyar('Sunucuya ulaşılamadı');
    return false;
  }
}

// PIN doğru mu? Yanlış PIN ile canlı bağlantı açılmasın.
async function pinSina(rol, pin) {
  const c = new AbortController();
  try {
    const y = await fetch('olaylar?' + new URLSearchParams({ rol, pin }), { signal: c.signal });
    return y.ok;
  } catch { return false; } finally { c.abort(); }
}
