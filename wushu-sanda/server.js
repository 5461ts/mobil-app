'use strict';
// Wushu Sanda puanlama sunucusu. Bağımlılık yok; yerel ağda internetsiz çalışır.
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const crypto = require('node:crypto');
const mac = require('./lib/mac');
const { TEKNIKLER, OLAYLAR, VARSAYILAN } = require('./lib/kurallar');

const TIP = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css' };
const GENEL = path.join(__dirname, 'public');

function sunucuOlustur({ veriKlasoru, anaPin, yanPin }) {
  fs.mkdirSync(veriKlasoru, { recursive: true });
  const durumDosyasi = path.join(veriKlasoru, 'mac.json');
  const gecmisDosyasi = path.join(veriKlasoru, 'gecmis.json');
  const oku = (dosya, yoksa) => {
    try { return JSON.parse(fs.readFileSync(dosya, 'utf8')); }
    catch (e) {
      if (e.code !== 'ENOENT') { console.error(`${dosya} okunamadı, yedeğe alınıyor:`, e.message); fs.renameSync(dosya, `${dosya}.bozuk-${Date.now()}`); }
      return yoksa;
    }
  };
  const yaz = (dosya, veri) => {
    fs.writeFileSync(dosya + '.tmp', JSON.stringify(veri));
    fs.renameSync(dosya + '.tmp', dosya);
  };

  const kayitli = oku(durumDosyasi, null);
  let aktif = kayitli?.surum === 2 ? kayitli : mac.yeniMac();
  const gecmis = oku(gecmisDosyasi, []);
  const istemciler = new Set();
  let zamanlayici = null;

  const bagliHakemler = () => [...new Set([...istemciler].filter((i) => i.rol === 'yan').map((i) => i.no))].sort();

  function gonder(i) {
    const simdi = Date.now();
    const veri = mac.gorunum(aktif, i.rol, simdi);
    if (i.rol === 'ana') veri.bagli = bagliHakemler();
    i.res.write(`data: ${JSON.stringify(veri)}\n\n`);
  }
  const yayinla = () => istemciler.forEach(gonder);

  function zamanla() {
    clearTimeout(zamanlayici);
    if (!aktif.saat.calisiyor) return;
    zamanlayici = setTimeout(() => {
      mac.zamanKontrol(aktif, Date.now());
      degisti();
    }, mac.kalanMs(aktif, Date.now()) + 5);
  }
  function degisti() {
    yaz(durumDosyasi, aktif);
    zamanla();
    yayinla();
  }

  const esit = (a, b) => {
    const x = Buffer.from(String(a ?? ''));
    const y = Buffer.from(String(b));
    return x.length === y.length && crypto.timingSafeEqual(x, y);
  };
  // Aynı adresten çok sayıda hatalı PIN denemesini sınırla
  const hatali = new Map();
  function pinKontrol(req, rol, pin) {
    const ip = req.socket.remoteAddress;
    const k = hatali.get(ip);
    if (k && k.sayi >= 10 && Date.now() - k.son < 60000) return false;
    const tamam = rol === 'ana' ? esit(pin, anaPin) : rol === 'yan' ? esit(pin, yanPin) || esit(pin, anaPin) : false;
    if (tamam) hatali.delete(ip);
    else hatali.set(ip, { sayi: (k?.sayi || 0) + 1, son: Date.now() });
    return tamam;
  }

  const json = (res, kod, veri) => {
    res.writeHead(kod, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
    res.end(JSON.stringify(veri));
  };

  function govde(req) {
    return new Promise((coz, red) => {
      let s = '';
      req.on('data', (p) => {
        s += p;
        if (s.length > 10000) { red(new mac.Hata('İstek çok büyük')); req.destroy(); }
      });
      req.on('end', () => { try { coz(JSON.parse(s || '{}')); } catch { red(new mac.Hata('Geçersiz istek')); } });
      req.on('error', red);
    });
  }

  function komut(g) {
    const simdi = Date.now();
    if (g.rol === 'yan') {
      mac.zamanKontrol(aktif, simdi);
      mac.bas(aktif, { hakem: g.no, renk: g.renk, teknik: g.teknik }, simdi);
    } else if (g.islem === 'yeniMac') {
      if (!['hazir', 'bitti'].includes(aktif.faz) && !g.onay) throw new mac.Hata('Devam eden maç var');
      const yeni = mac.yeniMac(g.veri);
      if (!yeni.kirmizi.ad || !yeni.mavi.ad) throw new mac.Hata('Sporcu adları gerekli');
      aktif = yeni;
    } else {
      const onceki = aktif.faz;
      mac.islem(aktif, g.islem, g.veri, simdi);
      if (aktif.faz === 'bitti' && onceki !== 'bitti') {
        gecmis.push(structuredClone(aktif));
        yaz(gecmisDosyasi, gecmis);
      }
    }
    degisti();
  }

  const sunucu = http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://x');
    try {
      if (url.pathname === '/olaylar') {
        const rol = url.searchParams.get('rol') || 'skor';
        const no = Number(url.searchParams.get('no')) || 0;
        if (rol !== 'skor' && !pinKontrol(req, rol, url.searchParams.get('pin'))) return json(res, 401, { hata: 'PIN hatalı' });
        res.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-store', Connection: 'keep-alive' });
        const i = { res, rol, no };
        istemciler.add(i);
        req.on('close', () => { istemciler.delete(i); if (rol === 'yan') yayinla(); });
        if (rol === 'yan') yayinla(); else gonder(i);
        return;
      }
      if (url.pathname === '/komut' && req.method === 'POST') {
        const g = await govde(req);
        if (!pinKontrol(req, g.rol, g.pin)) return json(res, 401, { hata: 'PIN hatalı' });
        komut(g);
        return json(res, 200, { tamam: true });
      }
      if (req.method !== 'GET') return json(res, 405, { hata: 'Desteklenmiyor' });
      if (url.pathname === '/sabitler') return json(res, 200, { teknikler: TEKNIKLER, olaylar: OLAYLAR, varsayilan: VARSAYILAN });
      if (url.pathname === '/gecmis') {
        if (!pinKontrol(req, 'ana', url.searchParams.get('pin'))) return json(res, 401, { hata: 'PIN hatalı' });
        return json(res, 200, gecmis.filter((m) => m.surum === 2));
      }
      const ad = url.pathname === '/' ? 'index.html' : url.pathname.slice(1);
      const dosya = path.join(GENEL, path.basename(ad));
      if (ad !== path.basename(ad) || !TIP[path.extname(ad)] || !fs.existsSync(dosya)) return json(res, 404, { hata: 'Bulunamadı' });
      res.writeHead(200, { 'Content-Type': TIP[path.extname(ad)] + '; charset=utf-8', 'Cache-Control': 'no-store' });
      res.end(fs.readFileSync(dosya));
    } catch (e) {
      if (e instanceof mac.Hata) return json(res, 400, { hata: e.message });
      console.error(e);
      json(res, 500, { hata: 'Sunucu hatası' });
    }
  });

  const nabiz = setInterval(() => istemciler.forEach((i) => i.res.write(': nabız\n\n')), 15000);
  nabiz.unref();
  sunucu.on('close', () => { clearTimeout(zamanlayici); clearInterval(nabiz); });
  zamanla();
  return sunucu;
}

module.exports = { sunucuOlustur };

if (require.main === module) {
  const port = Number(process.env.PORT) || 8080;
  const rastgele = () => String(crypto.randomInt(1000, 10000));
  const anaPin = process.env.ANA_PIN || rastgele();
  let yanPin = process.env.YAN_PIN || rastgele();
  while (!process.env.YAN_PIN && yanPin === anaPin) yanPin = rastgele();

  sunucuOlustur({ veriKlasoru: path.join(__dirname, 'veri'), anaPin, yanPin }).listen(port, '0.0.0.0', () => {
    const adresler = Object.values(os.networkInterfaces()).flat()
      .filter((a) => a && a.family === 'IPv4' && !a.internal).map((a) => a.address);
    console.log('\nWushu Sanda puanlama sistemi çalışıyor.\n');
    for (const a of adresler.length ? adresler : ['localhost']) console.log(`  Adres:          http://${a}:${port}`);
    console.log(`\n  Ana hakem PIN:  ${anaPin}\n  Yan hakem PIN:  ${yanPin}\n`);
  });
}
