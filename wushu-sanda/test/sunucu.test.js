'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { sunucuOlustur } = require('../server');

test('sunucu: PIN, maç kurma, sayfalar ve dizin dışı erişim', async (t) => {
  const klasor = fs.mkdtempSync(path.join(os.tmpdir(), 'sanda-'));
  const s = sunucuOlustur({ veriKlasoru: klasor, anaPin: '1111', yanPin: '2222' });
  await new Promise((r) => s.listen(0, '127.0.0.1', r));
  t.after(() => { s.closeAllConnections(); s.close(); fs.rmSync(klasor, { recursive: true, force: true }); });
  const adres = `http://127.0.0.1:${s.address().port}`;
  const gonder = (g) => fetch(`${adres}/komut`, { method: 'POST', body: JSON.stringify(g) });
  const veri = { kirmizi: { ad: 'A' }, siyah: { ad: 'B' } };

  assert.equal((await gonder({ rol: 'ana', pin: '2222', islem: 'yeniMac', veri })).status, 401);
  assert.equal((await gonder({ rol: 'ana', pin: '1111', islem: 'yeniMac', veri })).status, 200);
  assert.equal((await gonder({ rol: 'yan', pin: '2222', no: 1, renk: 'kirmizi', teknik: 'yumruk' })).status, 400);
  for (const p of ['/', '/skor.html', '/ana-hakem.js', '/stil.css', '/sabitler']) assert.equal((await fetch(adres + p)).status, 200, p);
  for (const p of ['/server.js', '/veri/mac.json', '/..%2fserver.js']) assert.equal((await fetch(adres + p)).status, 404, p);
  assert.equal((await fetch(`${adres}/gecmis?pin=2222`)).status, 401);
  assert.ok(fs.existsSync(path.join(klasor, 'mac.json')));
});
