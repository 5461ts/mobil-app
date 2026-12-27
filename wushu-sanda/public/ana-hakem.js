'use strict';
let pin = '';
let b = null;

const AYAR_ALANLARI = [
  ['mod', 'Puanlama modu', [['elektronik', 'Elektronik (çoğunluk)'], ['kart', 'Hakem kartı']]],
  ['hakemSayisi', 'Yan hakem sayısı', [['5', '5'], ['3', '3']]],
  ['pencereMs', 'Eşleşme süresi (ms)'], ['turSayisi', 'Tur sayısı'], ['turSn', 'Tur süresi (sn)'], ['dinlenmeSn', 'Dinlenme (sn)'],
  ['ikazPuani', 'İkaz puanı'], ['ihtarPuani', 'İhtar puanı'], ['cikisPuani', 'Platformdan düşme puanı'], ['sayimPuani', 'Sayım puanı'],
  ['turCikisSiniri', 'Turda düşme sınırı'], ['turSayimSiniri', 'Turda sayım sınırı'], ['macSayimSiniri', 'Maçta sayım sınırı'],
  ['macIhtarSiniri', 'Maçta ihtar sınırı'], ['ustunlukFarki', 'Üstünlük farkı'],
  ['ustunlukSonucu', 'Üstünlük sonucu', [['mac', 'Maçı kazanır'], ['tur', 'Turu kazanır']]]
];
const OLAY_AD = { puan: 'Puan', duzeltme: 'Düzeltme', ikaz: 'İkaz', ihtar: 'İhtar', cikis: 'Platformdan düştü', sayim: 'Zorunlu sayım' };

const yap = (islem, veri, ek) => komut({ rol: 'ana', pin, islem, veri, ...ek });

$('#giris').onsubmit = async (e) => {
  e.preventDefault();
  pin = $('#pin').value;
  if (!(await pinSina('ana', pin))) return uyar('PIN hatalı');
  const { varsayilan, teknikler } = await (await fetch('sabitler')).json();
  $('#giris').hidden = true;
  $('#ekran').hidden = false;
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
    siyah: { ad: f.sAd, kulup: f.sKulup, kilo: f.sKilo },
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

// Kart modunda tur skoru tek sayı değil, hakem kartlarıdır
const turSkoru = (t) => (t.kartlar
  ? t.kartlar.map((c) => `${c.kirmizi}-${c.siyah}`).join(' | ')
  : `${t.skor.kirmizi}-${t.skor.siyah}`);

const satir = (...h) => el('tr', {}, ...h.map((x) => el('td', {}, x)));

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

  $('#koseler').replaceChildren(...['kirmizi', 'siyah'].map((renk) => {
    const c = d.durum[renk];
    const dugme = (metin, islem, veri) => el('button', { type: 'button', textContent: metin, disabled: !aktif, onclick: () => yap(islem, veri) });
    const olay = (tip, metin) => dugme(metin, 'olay', { tip, renk });
    return el('section', { className: `kose ${renk}` },
      el('b', { textContent: `${d[renk].ad || RENK_AD[renk]} · ${d.turSayilari[renk]} tur` }),
      el('div', { className: 'puan', textContent: d.skor ? d.skor[renk] : '–' }),
      el('div', { textContent: `İkaz ${c.ikaz} · İhtar ${c.ihtar} · Dışarı ${c.cikis} · Sayım ${c.sayim}` }),
      el('div', { className: 'izgara' },
        olay('ikaz', `İkaz (rakibe +${d.ayar.ikazPuani})`), olay('ihtar', `İhtar (rakibe +${d.ayar.ihtarPuani})`),
        olay('cikis', `Platformdan düştü (+${d.ayar.cikisPuani})`), olay('sayim', `Sayım (+${d.ayar.sayimPuani})`),
        ...(d.skor ? [dugme('Puan +1', 'duzeltme', { renk, puan: 1 }), dugme('Puan −1', 'duzeltme', { renk, puan: -1 })] : [])));
  }));

  $('#turlar').replaceChildren(...d.turlar.map((t) => satir(`${t.tur}. tur`, RENK_AD[t.kazanan], turSkoru(t), t.gerekce)),
    ...(d.sonuc ? [satir(el('b', { textContent: 'MAÇ' }), el('b', { textContent: RENK_AD[d.sonuc.kazanan] }), '', d.sonuc.gerekce)] : []));

  $('#kartPanel').hidden = !d.kartlar;
  if (d.kartlar) {
    $('#kartlar').replaceChildren(...d.kartlar.map((c) => satir(`Hakem ${c.hakem}`, `Kırmızı ${c.kirmizi}`, `Siyah ${c.siyah}`, RENK_AD[c.karar])));
  }

  $('#olaylar').replaceChildren(...d.olaylar.map((o) => satir(
    RENK_AD[o.renk],
    o.tip === 'puan' ? `+${o.puan} ${teknikAd(o.teknik)} (hakem ${o.hakemler.join(', ')})`
      : o.tip === 'duzeltme' ? `Düzeltme ${o.puan > 0 ? '+' : ''}${o.puan}` : OLAY_AD[o.tip],
    el('button', { type: 'button', textContent: 'Geri al', disabled: !aktif, onclick: () => yap('iptal', { id: o.id }) }))));

  $('#basislar').replaceChildren(...d.basislar.map((x) => satir(
    `Hakem ${x.hakem}`, RENK_AD[x.renk], `+${x.puan} ${teknikAd(x.teknik)}`,
    d.ayar.mod === 'kart' ? 'karta yazıldı' : x.olay ? 'sayıldı' : 'eşleşmedi')));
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
  const satirlar = [['Maç no', 'Kategori', 'Kırmızı', 'Kırmızı kulüp', 'Siyah', 'Siyah kulüp', 'Turlar', 'Kazanan', 'Gerekçe', 'Tarih']];
  for (const m of maclar) {
    satirlar.push([m.macNo, m.kategori, m.kirmizi.ad, m.kirmizi.kulup, m.siyah.ad, m.siyah.kulup,
      m.turlar.map((t) => `${turSkoru(t)} ${RENK_AD[t.kazanan]}`).join(' / '),
      RENK_AD[m.sonuc.kazanan], m.sonuc.gerekce, new Date(m.sonuc.zaman).toLocaleString('tr-TR')]);
  }
  const blob = new Blob(['\ufeff' + satirlar.map((s) => s.map(hucre).join(';')).join('\r\n')], { type: 'text/csv;charset=utf-8' });
  const a = el('a', { href: URL.createObjectURL(blob), download: 'sanda-sonuclar.csv' });
  a.click();
  URL.revokeObjectURL(a.href);
};
