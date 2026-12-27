'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const mac = require('../lib/mac');

const kur = (ayar = {}) => mac.yeniMac({ kirmizi: { ad: 'A', kilo: 65 }, mavi: { ad: 'B', kilo: 64 }, ayar });
const basla = (ayar) => { const m = kur(ayar); mac.islem(m, 'baslat', {}, 0); return m; };
const bas = (m, hakem, renk, teknik, t) => mac.bas(m, { hakem, renk, teknik }, t);
const olay = (m, tip, renk, t = 1000) => mac.islem(m, 'olay', { tip, renk }, t);

const elektronik = (ayar = {}) => basla({ mod: 'elektronik', ...ayar });
const turBitir = (m, t) => { mac.islem(m, 'turuBitir', {}, t); mac.islem(m, 'turOnayla', {}, t + 1); };

test('resmî puanlar (madde 21): platform hakemi kararları', () => {
  const beklenen = {
    dusus: [0, 2], cikis: [0, 2], sayim: [0, 2], ihtar: [0, 2], ikaz: [0, 1], pasif: [0, 1], kalkmadi: [0, 1],
    sonraDusen: [1, 0], supurme2: [2, 0], supurme1: [1, 0]
  };
  for (const [tip, [kirmizi, mavi]] of Object.entries(beklenen)) {
    const m = basla();
    olay(m, tip, 'kirmizi');
    assert.deepEqual(mac.puanlar(m), { kirmizi, mavi }, tip);
    assert.equal(m.saat.calisiyor, false, `${tip} süreyi durdurur`);
  }
});

test('kart: yumruk 1, tekme 2; her hakemin kartı ayrı; tur hakem çoğunluğuyla', () => {
  const m = basla();
  bas(m, 1, 'kirmizi', 'iki', 1000);
  bas(m, 2, 'kirmizi', 'bir', 2000);
  bas(m, 3, 'kirmizi', 'bir', 3000);
  bas(m, 4, 'mavi', 'iki', 4000);
  bas(m, 5, 'mavi', 'bir', 5000);
  assert.deepEqual(mac.kartlar(m, 1).map((k) => [k.kirmizi, k.mavi]), [[2, 0], [1, 0], [1, 0], [0, 2], [0, 1]]);
  mac.zamanKontrol(m, 120000);
  assert.equal(mac.oneri(m).gerekce, 'hakem kartları 3-2');
  assert.equal(mac.oneri(m).kazanan, 'kirmizi');
});

test('kart: kayıtçı puanları her karta eklenir; eşit kartta az ihtar, az ikaz, hafif sporcu', () => {
  const m = basla();
  bas(m, 1, 'kirmizi', 'iki', 1000);
  olay(m, 'dusus', 'kirmizi', 1500);
  assert.deepEqual(mac.kartlar(m, 1)[0], { hakem: 1, kirmizi: 2, mavi: 2, karar: 'mavi' }); // mavi daha hafif
  olay(m, 'ikaz', 'mavi', 1600);
  olay(m, 'supurme1', 'mavi', 1700);
  assert.deepEqual(mac.kartlar(m, 1)[0], { hakem: 1, kirmizi: 3, mavi: 3, karar: 'kirmizi' }); // az ikaz
});

test('12 puan üstünlük tüm kartlarda görülürse maçı bitirir', () => {
  const m = basla();
  for (let h = 1; h <= 4; h++) for (let i = 0; i < 6; i++) bas(m, h, 'kirmizi', 'iki', 1000);
  assert.equal(mac.oneri(m), null);
  for (let i = 0; i < 6; i++) bas(m, 5, 'kirmizi', 'iki', 1000);
  assert.deepEqual([mac.oneri(m).kazanan, mac.oneri(m).kapsam], ['kirmizi', 'mac']);
});

test('turda 2 dışarı turu, maçta 3 sayım ve 3 ihtar maçı bitirir', () => {
  const m = basla();
  olay(m, 'cikis', 'kirmizi');
  olay(m, 'cikis', 'kirmizi');
  assert.deepEqual([mac.oneri(m).kazanan, mac.oneri(m).kapsam], ['mavi', 'tur']);
  for (const tip of ['sayim', 'ihtar']) {
    const n = basla();
    for (let i = 0; i < 3; i++) olay(n, tip, 'mavi');
    mac.islem(n, 'turOnayla', {}, 2000);
    assert.equal(n.faz, 'bitti', tip);
    assert.equal(n.sonuc.kazanan, 'kirmizi');
  }
});

// Üç turu berabere sonuçlandırır
function ucBerabere(ayar, once) {
  const m = basla(ayar);
  once?.(m);
  for (let i = 0; i < 3; i++) {
    const t = 100000 * i + 1000;
    if (i) mac.islem(m, 'baslat', {}, t);
    mac.islem(m, 'turuBitir', {}, t + 1);
    mac.islem(m, 'turOnayla', { kazanan: 'berabere' }, t + 2);
  }
  return m;
}

test('üç tur eşitse: lig berabere; elemede az ihtar, yoksa ek tur', () => {
  assert.equal(ucBerabere({ sistem: 'lig' }).sonuc.kazanan, 'berabere');
  assert.equal(ucBerabere({}, (m) => olay(m, 'ihtar', 'kirmizi')).sonuc.kazanan, 'mavi');
  const m = ucBerabere({});
  assert.equal(m.faz, 'dinlenme');
  assert.equal(m.tur, 4);
});

test('iki tur alan maçı kazanır; dinlenme sayılır', () => {
  const m = basla();
  turBitir(m, 1000);
  assert.equal(m.faz, 'dinlenme');
  mac.zamanKontrol(m, 62000);
  assert.equal(m.faz, 'hazir');
  mac.islem(m, 'baslat', {}, 63000);
  turBitir(m, 64000);
  assert.equal(m.sonuc.kazanan, 'mavi'); // eşit puan: hafif sporcu
  assert.equal(m.turlar[0].ceza.mavi.ihtar, 0);
});

test('elektronik: 5 hakemden 3 basış puan olur, geç basış ikinci puan üretmez', () => {
  const m = elektronik();
  bas(m, 1, 'kirmizi', 'iki', 1000);
  bas(m, 2, 'kirmizi', 'iki', 1100);
  assert.equal(mac.puanlar(m).kirmizi, 0);
  for (let h = 3; h <= 5; h++) bas(m, h, 'kirmizi', 'iki', 1000 + h * 100);
  assert.equal(mac.puanlar(m).kirmizi, 2);
});

test('görünümler: yan hakem puan görmez; tur sonu ayarı skor ekranında gizler', () => {
  const m = basla({ kartGoster: 'turSonu' });
  bas(m, 1, 'kirmizi', 'bir', 1000);
  assert.equal(mac.gorunum(m, 'yan', 1000).hakemPuanlari, undefined);
  assert.equal(mac.gorunum(m, 'skor', 1000).hakemPuanlari, null);
  assert.equal(mac.gorunum(m, 'skor', 1000).basislar, undefined);
  mac.zamanKontrol(m, 120000);
  assert.equal(mac.gorunum(m, 'skor', 120000).hakemPuanlari[0].karar, 'kirmizi');
});

test('süre bitince basış alınmaz; hatalı basış silinebilir', () => {
  const m = basla();
  bas(m, 1, 'kirmizi', 'iki', 1000);
  mac.islem(m, 'basisIptal', { id: m.basislar[0].id }, 2000);
  assert.equal(mac.kartlar(m, 1)[0].kirmizi, 0);
  mac.zamanKontrol(m, 120000);
  assert.throws(() => bas(m, 1, 'kirmizi', 'bir', 130000), mac.Hata);
});
