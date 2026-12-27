'use strict';
let pin = '';
let b = null;

const AYAR_ALANLARI = [
  ['mod', 'Puanlama', [['kart', 'Hakem kartı (resmî kural)'], ['elektronik', 'Elektronik ortak skor']]],
  ['sistem', 'Turnuva sistemi', [['eleme', 'Eleme'], ['lig', 'Lig']]],
  ['hakemSayisi', 'Yan hakem sayısı', [['5', '5'], ['3', '3']]],
  ['kartGoster', 'Skor ekranında hakem puanları', [['canli', 'Canlı'], ['turSonu', 'Tur bitince']]],
  ['turSn', 'Tur süresi (sn)'], ['dinlenmeSn', 'Dinlenme (sn)'], ['pencereMs', 'Elektronik eşleşme (ms)']
];
let OLAYLAR = {};
const yap = (islem, veri, ek) => komut({ rol: 'ana', pin, islem, veri, ...ek });

$('#giris').onsubmit = async (e) => {
  e.preventDefault();
  pin = $('#pin').value;
  if (!(await pinSina('ana', pin))) return uyar('PIN hatalı');
  const { varsayilan, teknikler, olaylar } = await (await fetch('sabitler')).json();
  $('#giris').hidden = true;
  $('#ekran').hidden = false;
  OLAYLAR = olaylar;
  ayarFormu(varsayilan);
  b = baglan({ rol: 'ana', pin }, (d) => ciz(d, teknikler));
  setInterval(() => { $('#sure').textContent = sureYaz(b.kalan()); }, 100);
};

function ayarFormu(v) {
  $('#ayarlar').replaceChildren(...AYAR_ALANLARI.map(([ad, etiket, secenek]) => {
    const alan = secenek
      ? el('select', { name: ad }, ...secenek.map(([deger, metin]) => el('option', { value: deger, textContent: metin })))
      : el('input', { name: ad, type: 'number', min: 0 });
    alan.value = String(v[ad]);
    return el('label', {}, etiket, alan);
  }));
}

$('#macForm').onsubmit = async (e) => {
  e.preventDefault();
  const f = Object.fromEntries(new FormData(e.target));
  const d = b.durum;
  let onay = false;
  if (d && !['hazir', 'bitti'].includes(d.faz)) {
    if (!confirm('Devam eden maç silinecek. Emin misiniz?')) return;
    onay = true;
  }
  const veri = {
    macNo: f.macNo, kategori: f.kategori,
    kirmizi: { ad: f.kAd, kulup: f.kKulup, kilo: f.kKilo },
    mavi: { ad: f.mAd, kulup: f.mKulup, kilo: f.mKilo },
    ayar: Object.fromEntries(AYAR_ALANLARI.map(([ad]) => [ad, f[ad]]))
  };
  if (await yap('yeniMac', veri, { onay })) $('#kurulum').open = false;
};

$('#baslat').onclick = () => yap('baslat');
$('#durdur').onclick = () => yap('durdur');
$('#turuBitir').onclick = () => { if (confirm('Tur süresi dolmadan bitirilsin mi?')) yap('turuBitir'); };
$('#onayla').onclick = () => yap('turOnayla');
for (const btn of document.querySelectorAll('[data-tur]')) {
  btn.onclick = () => {
    if (confirm(`Tur sonucu: ${RENK_AD[btn.dataset.tur]}. Onaylıyor musunuz?`)) yap('turOnayla', { kazanan: btn.dataset.tur });
  };
}
for (const btn of document.querySelectorAll('[data-mac]')) {
  btn.onclick = () => {
    const neden = $('#neden').value;
    if (confirm(`Maç bitecek. Kazanan ${RENK_AD[btn.dataset.mac]} (${neden}). Onaylıyor musunuz?`)) {
      yap('macBitir', { kazanan: btn.dataset.mac, gerekce: neden });
    }
  };
}

document.addEventListener('keydown', (e) => {
  if (e.code !== 'Space' || !b?.durum || /INPUT|SELECT|SUMMARY/.test(e.target.tagName)) return;
  e.preventDefault();
  if (b.durum.faz !== 'hazir' && b.durum.faz !== 'tur') return; // dinlenme yanlışlıkla atlanmasın
  if (!e.repeat) yap(b.durum.calisiyor && b.durum.faz === 'tur' ? 'durdur' : 'baslat');
});

const satir = (...h) => el('tr', {}, ...h.map((x) => el('td', {}, x)));

// Kural kitabı Ek 10 "Kayıt Formu" düzeni
const FORM_BASLIK = (n) => ['Tur', 'Köşe', 'İhtar', 'İkaz', 'Dışarı', 'Sayım',
  ...Array.from({ length: n }, (_, i) => `Hakem ${i + 1}`), 'Tur galibi'];
const formSatirlari = (turlar, n) => turlar.flatMap((t) => ['kirmizi', 'mavi'].map((r) => [
  t.tur, RENK_AD[r], t.ceza[r].ihtar, t.ceza[r].ikaz, t.ceza[r].cikis, t.ceza[r].sayim,
  ...Array.from({ length: n }, (_, i) => (t.kartlar ? t.kartlar[i].mavi !== undefined && t.kartlar[i][r] : '')),
  `${RENK_AD[t.kazanan]} (${t.gerekce})`
]));

function kayitFormu(d) {
  const n = d.ayar.hakemSayisi;
  const tablo = [el('tr', {}, ...FORM_BASLIK(n).map((x) => el('th', { textContent: x }))),
    ...formSatirlari(d.turlar, n).map((s) => el('tr', {}, ...s.map((x) => el('td', { textContent: x }))))];
  if (d.sonuc) tablo.push(el('tr', {}, el('td', { colSpan: n + 7, textContent: `MAÇ SONUCU: ${RENK_AD[d.sonuc.kazanan]} · ${d.sonuc.gerekce}` })));
  $('#turlar').replaceChildren(...tablo);
}

function ciz(d, teknikler) {
  const aktif = d.faz === 'tur' || d.faz === 'karar';
  const teknikAd = (kod) => teknikler.find((t) => t.kod === kod)?.ad || '';

  $('#baslik').textContent = `${d.macNo ? `Maç ${d.macNo} · ` : ''}${d.kategori} · ${d.tur}. tur · ${FAZ_AD[d.faz]}`;
  $('#hakemler').replaceChildren('Yan hakemler: ', ...Array.from({ length: d.ayar.hakemSayisi }, (_, i) =>
    el('span', { className: 'nokta' + (d.bagli.includes(i + 1) ? ' acik' : ''), textContent: i + 1 })));
  if (!d.kirmizi.ad) $('#kurulum').open = true;

  $('#baslat').disabled = !['hazir', 'tur', 'dinlenme'].includes(d.faz) || (d.faz === 'tur' && d.calisiyor);
  $('#durdur').disabled = !(d.faz === 'tur' && d.calisiyor);
  $('#turuBitir').disabled = d.faz !== 'tur';

  $('#oneriPanel').hidden = !d.oneri;
  if (d.oneri) {
    $('#oneriMetin').textContent = `Öneri: ${RENK_AD[d.oneri.kazanan]} ${d.oneri.kapsam === 'mac' ? 'MAÇI' : 'turu'} kazanır. Gerekçe: ${d.oneri.gerekce}.`;
  }

  $('#koseler').replaceChildren(...['kirmizi', 'mavi'].map((renk) => {
    const c = d.durum[renk];
    const dugme = (metin, islem, veri) => el('button', { type: 'button', textContent: metin, disabled: !aktif, onclick: () => yap(islem, veri) });
    const dugmeler = Object.entries(OLAYLAR).map(([tip, o]) =>
      dugme(`${o.ad} → ${o.kime === 'rakip' ? 'rakibe' : 'kendisine'} +${o.puan}`, 'olay', { tip, renk }));
    return el('section', { className: `kose ${renk}` },
      el('b', { textContent: `${d[renk].ad || RENK_AD[renk]} · ${d.turSayilari[renk]} tur` }),
      el('div', { className: 'puan', textContent: d.skor ? d.skor[renk] : d.hakemPuanlari.map((h) => h[renk]).join(' · ') }),
      el('div', { textContent: `İkaz ${c.ikaz} · İhtar ${c.ihtar} · Dışarı ${c.cikis} · Sayım ${c.sayim}` }),
      el('div', { className: 'izgara olaylar' }, ...dugmeler),
      d.skor ? el('div', { className: 'izgara' }, dugme('Düzeltme +1', 'duzeltme', { renk, puan: 1 }), dugme('Düzeltme −1', 'duzeltme', { renk, puan: -1 })) : null);
  }));

  kayitFormu(d);

  $('#kartPanel').hidden = !d.kartlar;
  if (d.kartlar) {
    $('#kartlar').replaceChildren(...d.kartlar.map((c) => satir(`Hakem ${c.hakem}`, `Kırmızı ${c.kirmizi}`, `Mavi ${c.mavi}`, RENK_AD[c.karar])));
  }

  $('#olaylar').replaceChildren(...d.olaylar.map((o) => satir(
    RENK_AD[o.renk],
    o.tip === 'puan' ? `+${o.puan} ${teknikAd(o.teknik)} (hakem ${o.hakemler.join(', ')})`
      : o.tip === 'duzeltme' ? `Düzeltme ${o.puan > 0 ? '+' : ''}${o.puan}` : OLAYLAR[o.tip].ad,
    el('button', { type: 'button', textContent: 'Geri al', disabled: !aktif, onclick: () => yap('iptal', { id: o.id }) }))));

  $('#basislar').replaceChildren(...d.basislar.map((x) => satir(
    `Hakem ${x.hakem}`, RENK_AD[x.renk], `+${x.puan} ${teknikAd(x.teknik)}`,
    d.ayar.mod === 'kart'
      ? el('button', { type: 'button', textContent: 'Sil', disabled: !aktif, onclick: () => yap('basisIptal', { id: x.id }) })
      : x.olay ? 'sayıldı' : 'eşleşmedi')));
}

// CSV: hücre formül olarak yorumlanmasın
const hucre = (v) => {
  let s = String(v ?? '');
  if (/^[=+\-@\t\r]/.test(s)) s = "'" + s;
  return `"${s.replaceAll('"', '""')}"`;
};

$('#indir').onclick = async () => {
  const c = await fetch('gecmis?' + new URLSearchParams({ pin }));
  if (!c.ok) return uyar('Liste alınamadı');
  const maclar = await c.json();
  if (!maclar.length) return uyar('Henüz biten maç yok');
  const satirlar = [];
  for (const m of maclar) {
    satirlar.push(['Maç no', m.macNo, 'Kategori', m.kategori],
      ['Kırmızı', m.kirmizi.ad, m.kirmizi.kulup, m.kirmizi.kilo], ['Mavi', m.mavi.ad, m.mavi.kulup, m.mavi.kilo],
      FORM_BASLIK(m.ayar.hakemSayisi), ...formSatirlari(m.turlar, m.ayar.hakemSayisi),
      ['Maç sonucu', RENK_AD[m.sonuc.kazanan], m.sonuc.gerekce, new Date(m.sonuc.zaman).toLocaleString('tr-TR')], []);
  }
  const blob = new Blob(['\ufeff' + satirlar.map((s) => s.map(hucre).join(';')).join('\r\n')], { type: 'text/csv;charset=utf-8' });
  const a = el('a', { href: URL.createObjectURL(blob), download: 'sanda-sonuclar.csv' });
  a.click();
  URL.revokeObjectURL(a.href);
};
