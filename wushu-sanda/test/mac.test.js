'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const mac = require('../lib/mac');

const kur = (ayar = {}) => mac.yeniMac({ kirmizi: { ad: 'A', kilo: 65 }, siyah: { ad: 'B', kilo: 64 }, ayar });
const basla = (ayar) => { const m = kur(ayar); mac.islem(m, 'baslat', {}, 0); return m; };
const bas = (m, hakem, renk, teknik, t) => mac.bas(m, { hakem, renk, teknik }, t);
const olay = (m, tip, renk, t = 1000) => mac.islem(m, 'olay', { tip, renk }, t);

test('5 hakemde 2 basış puan olmaz, 3. basış puan olur', () => {
  const m = basla();
  bas(m, 1, 'kirmizi', 'puan', 1000);
  bas(m, 2, 'kirmizi', 'puan', 1200);
  assert.equal(mac.puanlar(m).kirmizi, 0);
  bas(m, 3, 'kirmizi', 'puan', 1400);
  assert.equal(mac.puanlar(m).kirmizi, 1);
});

test('geç kalan 4. ve 5. hakem ikinci puan üretmez', () => {
  const m = basla();
  for (let h = 1; h <= 5; h++) bas(m, h, 'siyah', 'puan', 1000 + h * 100);
  assert.equal(mac.puanlar(m).siyah, 1);
});

test('aynı hakemin tekrar basması çoğunluk sayılmaz; süre dışı basış eşleşmez', () => {
  const m = basla();
  for (let i = 0; i < 3; i++) bas(m, 1, 'kirmizi', 'puan', 1000 + i);
  bas(m, 2, 'kirmizi', 'puan', 1100);
  bas(m, 3, 'kirmizi', 'puan', 5000);
  assert.equal(mac.puanlar(m).kirmizi, 0);
});

test('art arda iki ayrı vuruş iki puan sayılır', () => {
  const m = basla({ hakemSayisi: 3 });
  for (const t of [1000, 1500]) { bas(m, 1, 'kirmizi', 'puan', t); bas(m, 2, 'kirmizi', 'puan', t + 50); }
  assert.equal(mac.puanlar(m).kirmizi, 2);
});

test('cezalar rakibe yazılır ve geri alınabilir', () => {
  const m = basla();
  olay(m, 'ikaz', 'kirmizi');
  olay(m, 'ihtar', 'kirmizi');
  olay(m, 'cikis', 'siyah');
  assert.deepEqual(mac.puanlar(m), { kirmizi: 2, siyah: 3 });
  mac.islem(m, 'iptal', { id: m.olaylar[1].id }, 1100);
  assert.deepEqual(mac.puanlar(m), { kirmizi: 2, siyah: 1 });
});

test('süre dolunca karar aşaması ve puana göre öneri', () => {
  const m = basla();
  olay(m, 'ikaz', 'siyah');
  mac.zamanKontrol(m, 120000);
  assert.equal(m.faz, 'karar');
  assert.equal(mac.oneri(m).kazanan, 'kirmizi');
  assert.throws(() => bas(m, 1, 'kirmizi', 'puan', 130000), mac.Hata);
});

test('eşitlikte hafif sporcu turu alır; iki tur alan maçı kazanır', () => {
  const m = basla();
  let t = 0;
  for (let i = 0; i < 2; i++) {
    if (i) mac.islem(m, 'baslat', {}, t);
    mac.islem(m, 'turuBitir', {}, t += 1000);
    assert.equal(mac.oneri(m).kazanan, 'siyah');
    mac.islem(m, 'turOnayla', {}, t += 1000);
  }
  assert.equal(m.faz, 'bitti');
  assert.equal(m.sonuc.kazanan, 'siyah');
});

test('dinlenme bitince sıradaki tur hazır olur', () => {
  const m = basla();
  mac.islem(m, 'turuBitir', {}, 1000);
  mac.islem(m, 'turOnayla', {}, 2000);
  assert.equal(m.faz, 'dinlenme');
  mac.zamanKontrol(m, 62000);
  assert.equal(m.faz, 'hazir');
  assert.equal(m.tur, 2);
  assert.equal(mac.kalanMs(m, 62000), 120000);
});

test('turda iki platform düşmesi turu, üç sayım maçı bitirir', () => {
  const m = basla();
  olay(m, 'cikis', 'kirmizi');
  olay(m, 'cikis', 'kirmizi');
  assert.equal(m.saat.calisiyor, false);
  assert.deepEqual([mac.oneri(m).kazanan, mac.oneri(m).kapsam], ['siyah', 'tur']);

  const n = basla({ turSayimSiniri: 0 });
  for (let i = 0; i < 3; i++) olay(n, 'sayim', 'siyah');
  mac.islem(n, 'turOnayla', {}, 2000);
  assert.equal(n.faz, 'bitti');
  assert.equal(n.sonuc.kazanan, 'kirmizi');
});

test('12 puan üstünlük önerisi', () => {
  const m = basla();
  for (let i = 0; i < 12; i++) mac.islem(m, 'duzeltme', { renk: 'kirmizi', puan: 1 }, 1000);
  assert.equal(mac.oneri(m).kapsam, 'mac');
});

test('kart modu: tur, hakem çoğunluğuyla belirlenir; skor gizlenir', () => {
  const m = basla({ mod: 'kart', hakemSayisi: 3 });
  bas(m, 1, 'kirmizi', 'puan', 1000);
  bas(m, 2, 'kirmizi', 'puan', 3000);
  bas(m, 3, 'siyah', 'puan', 5000);
  assert.equal(mac.gorunum(m, 'skor', 6000).skor, null);
  mac.zamanKontrol(m, 120000);
  assert.equal(mac.oneri(m).kazanan, 'kirmizi');
  assert.equal(mac.oneri(m).gerekce, 'hakem kartları 2-1');
});

test('yan hakem ve skor görünümü hakem basışlarını içermez', () => {
  const m = basla();
  bas(m, 1, 'kirmizi', 'puan', 1000);
  assert.equal(mac.gorunum(m, 'yan', 1000).skor, undefined);
  assert.equal(mac.gorunum(m, 'skor', 1000).basislar, undefined);
});

test('skor görünümünde 5 hakemin kendi puanı ayrı ayrı yer alır', () => {
  const m = basla();
  bas(m, 1, 'kirmizi', 'puan', 1000);
  bas(m, 1, 'kirmizi', 'puan', 4000);
  bas(m, 5, 'siyah', 'puan', 7000);
  const h = mac.gorunum(m, 'skor', 8000).hakemPuanlari;
  assert.equal(h.length, 5);
  assert.deepEqual(h[0], { hakem: 1, kirmizi: 2, siyah: 0 });
  assert.deepEqual(h[4], { hakem: 5, kirmizi: 0, siyah: 1 });
  assert.equal(mac.gorunum(m, 'yan', 8000).hakemPuanlari, undefined);
});

test('yan hakem 2 puan veremez', () => {
  const m = basla();
  assert.throws(() => bas(m, 1, 'kirmizi', 'tekme', 1000), mac.Hata);
});
