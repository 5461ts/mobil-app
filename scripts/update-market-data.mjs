#!/usr/bin/env node
/**
 * Piyasa verisi güncelleme script'i.
 *
 *   EVDS_API_KEY=xxxx node scripts/update-market-data.mjs
 *   node scripts/update-market-data.mjs --offline      # EVDS'ye bağlanmadan, sadece CSV'den
 *
 * Girdi:
 *   data/fiyatlar.csv   İlçe bazında m² fiyatları (ilan analizi, belediye rayiç, ekspertiz raporları vb.)
 *   data/nuts2.json     İl → İBBS Düzey 2 bölge eşlemesi
 *   data/emsaller.csv   Gerçek satış / ilan kayıtları (varsa ilçenin tahmini fiyatı yerine kullanılır)
 *   EMSAL_CSV_URL       (isteğe bağlı) aynı sütunlarda, web’de yayımlanmış bir CSV adresi (ör. Google E-Tablo)
 *
 * Kaynak:
 *   TCMB EVDS — Konut Fiyat Endeksi (KFE), seriler TP.KFE.TR (Türkiye) ve TP.KFE.TR10 … TP.KFE.TRC3 (26 bölge)
 *   API anahtarı EVDS'ye üye olunarak ücretsiz alınır; istekte `key` HTTP başlığında gönderilir.
 *
 * Çıktı:
 *   src/data/market.json          Expo uygulamasının verisi
 *   flutter_app/assets/market.json Flutter uygulamasının verisi (aynı içerik)
 *
 * Yöntem:
 *   - Her bölgenin yıllık değişimi = son ay KFE / 12 ay önceki KFE − 1
 *   - CSV'deki fiyat `veri_tarihi` ayına aittir; KFE'nin o aydan son aya artışı kadar güncellenir
 *     (bölge konut endeksi arsa ve tarla için de yaklaşık güncelleme olarak kullanılır).
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const CSV_PATH = path.join(ROOT, 'data/fiyatlar.csv');
const NUTS_PATH = path.join(ROOT, 'data/nuts2.json');
// Expo (src/) ve Flutter (flutter_app/assets/) uygulamaları aynı veriyi kullanır
const OUT_PATHS = [path.join(ROOT, 'src/data/market.json'), path.join(ROOT, 'flutter_app/assets/market.json')];

const args = new Set(process.argv.slice(2));
const OFFLINE = args.has('--offline');
const API_KEY = process.env.EVDS_API_KEY?.trim();
// EVDS 2025'te evds3 adresine taşındı. Gerekirse EVDS_BASE_URL ile değiştirilebilir.
const BASE_URLS = process.env.EVDS_BASE_URL
  ? [process.env.EVDS_BASE_URL.replace(/\/$/, '')]
  : ['https://evds3.tcmb.gov.tr/igmevdsms-dis', 'https://evds2.tcmb.gov.tr/service/evds'];
const YEARS_BACK = 6;
// TCMB bazı bölgeleri ayrı değil, NUTS-1 grubu olarak yayımlar (EVDS bie_kfe veri grubu, Aralık 2026)
const KFE_GRUP = {
  TR71: 'TR7', TR72: 'TR7',
  TR81: 'TR8', TR82: 'TR8', TR83: 'TR8',
  TR90: 'TR9',
  TRA1: 'TRA', TRA2: 'TRA',
  TRB1: 'TRB', TRB2: 'TRB',
  TRC1: 'TRC', TRC2: 'TRC', TRC3: 'TRC',
};
const kfeKodu = (bolge) => `TP.KFE.${KFE_GRUP[bolge] ?? bolge}`;
const BATCH = 4; // EVDS tek istekte ~1000 gözlem sınırı; büyük gruplarda yanıt gecikebiliyor

// ---------- CSV ----------
function parseCsv(text) {
  const lines = text
    .replace(/^﻿/, '')
    .split(/\r?\n/)
    .map((l, i) => Object.assign(new String(l), { no: i + 1 }))
    .filter((l) => l.trim() && !l.startsWith('#'));
  const split = (line) => {
    const out = [];
    let cur = '';
    let q = false;
    for (let i = 0; i < line.length; i++) {
      const c = line[i];
      if (c === '"') {
        if (q && line[i + 1] === '"') {
          cur += '"';
          i++;
        } else q = !q;
      } else if ((c === ',' || c === ';') && !q) {
        out.push(cur.trim());
        cur = '';
      } else cur += c;
    }
    out.push(cur.trim());
    return out;
  };
  const header = split(String(lines[0]));
  return lines.slice(1).map((l) => {
    const cells = split(String(l));
    const row = Object.fromEntries(header.map((h, k) => [h, cells[k] ?? '']));
    row._line = l.no;
    return row;
  });
}

const num = (s) => {
  if (s == null || s === '') return undefined;
  const n = Number(String(s).replace(',', '.'));
  return Number.isFinite(n) ? n : undefined;
};

// ---------- EVDS ----------
const ddmmyyyy = (d) =>
  `${String(d.getDate()).padStart(2, '0')}-${String(d.getMonth() + 1).padStart(2, '0')}-${d.getFullYear()}`;

/** "2024-3", "2024-03", "03-2024", "2024-03-01" → "2024-03" */
function normPeriod(s) {
  if (!s) return undefined;
  let m = String(s).match(/^(\d{4})-(\d{1,2})/);
  if (m) return `${m[1]}-${m[2].padStart(2, '0')}`;
  m = String(s).match(/^(\d{1,2})[-.](\d{4})$/);
  if (m) return `${m[2]}-${m[1].padStart(2, '0')}`;
  m = String(s).match(/^\d{1,2}[-.](\d{1,2})[-.](\d{4})$/);
  if (m) return `${m[2]}-${m[1].padStart(2, '0')}`;
  return undefined;
}

async function fetchSeries(codes, start, end) {
  const hatalar = [];
  for (const base of BASE_URLS) {
    const url = `${base}/series=${codes.join('-')}&startDate=${ddmmyyyy(start)}&endDate=${ddmmyyyy(end)}&type=json`;
    try {
      const res = await fetch(url, { headers: { key: API_KEY, Accept: 'application/json' }, signal: AbortSignal.timeout(30000) });
      const body = await res.text();
      if (!res.ok) throw new Error(`HTTP ${res.status} ${base}: ${body.slice(0, 160)}`);
      let json;
      try {
        json = JSON.parse(body);
      } catch {
        throw new Error(`JSON değil (${base}): ${body.slice(0, 120)}`);
      }
      const items = json.items ?? json.data?.items ?? json.data ?? [];
      if (!Array.isArray(items)) throw new Error(`Beklenmeyen yanıt biçimi (${base})`);
      const out = Object.fromEntries(codes.map((c) => [c, {}]));
      for (const it of items) {
        const p = normPeriod(it.Tarih ?? it.TARIH ?? it.tarih ?? it.date);
        if (!p) continue;
        for (const c of codes) {
          const v = num(it[c.replaceAll('.', '_')] ?? it[c]);
          if (v != null) out[c][p] = v;
        }
      }
      return out;
    } catch (e) {
      hatalar.push(e.message);
    }
  }
  throw new Error(hatalar.join(' | '));
}

const bekle = (ms) => new Promise((r) => setTimeout(r, ms));

/** Tanı: EVDS'nin KFE veri grubundaki seri kodlarını yazdırır (eksik bölgelerin doğru kodunu bulmak için). */
async function seriListesiniYaz() {
  for (const base of BASE_URLS) {
    for (const grup of ['bie_kfe', 'bie_kfe2', 'bie_kfeyeni']) {
      try {
        const res = await fetch(`${base}/serieList/type=json&code=${grup}`, {
          headers: { key: API_KEY, Accept: 'application/json' }, signal: AbortSignal.timeout(30000),
        });
        const body = await res.text();
        if (!res.ok || body.trim().startsWith('<')) { console.log(`  seri listesi ${grup} @ ${base}: HTTP ${res.status}`); continue; }
        const liste = JSON.parse(body);
        const arr = Array.isArray(liste) ? liste : liste.items ?? liste.data ?? [];
        console.log(`  seri listesi ${grup} @ ${base}: ${arr.length} seri`);
        for (const x of arr) console.log(`    ${x.SERIE_CODE ?? x.serieCode ?? x.code} | ${x.SERIE_NAME ?? x.serieName ?? ''} | ${x.END_DATE ?? x.endDate ?? ''}`);
        if (arr.length) return;
      } catch (e) {
        console.log(`  seri listesi ${grup} @ ${base}: ${e.message}`);
      }
    }
  }
}

/** Bir grup seriyi çeker; grup hata verirse serileri tek tek dener, olmayanı uyarıyla atlar. */
async function fetchSeriesSafe(codes, start, end, warnings) {
  // EVDS kısa sürede çok istek gelince "400 An error occurred" dönebiliyor: artan aralıklarla yeniden dene
  const beklemeler = codes.length > 1 ? [5000, 15000] : [5000];
  for (let deneme = 0; deneme <= beklemeler.length; deneme++) {
    try {
      return await fetchSeries(codes, start, end);
    } catch (e) {
      if (deneme < beklemeler.length) { await bekle(beklemeler[deneme]); continue; }
      if (codes.length === 1) {
        warnings.push(`EVDS ${codes[0]} alınamadı: ${e.message.slice(0, 200)}`);
        return { [codes[0]]: {} };
      }
    }
  }
  const out = {};
  for (const c of codes) {
    await bekle(3000);
    Object.assign(out, await fetchSeriesSafe([c], start, end, warnings));
  }
  return out;
}

function summarize(monthly) {
  const periods = Object.keys(monthly).sort();
  if (!periods.length) return null;
  const last = periods[periods.length - 1];
  const [ly, lm] = last.split('-').map(Number);
  const prev = `${ly - 1}-${String(lm).padStart(2, '0')}`;
  const annualChange = monthly[prev] ? (monthly[last] / monthly[prev] - 1) * 100 : null;
  const yearly = [];
  for (let y = ly - YEARS_BACK + 1; y <= ly; y++) {
    const inYear = periods.filter((p) => p.startsWith(`${y}-`));
    if (inYear.length) yearly.push({ yil: y, deger: monthly[inYear[inYear.length - 1]] });
  }
  return { lastPeriod: last, lastValue: monthly[last], annualChange, yearly };
}

/** p ayındaki (yoksa p'den önceki en yakın aydaki) endeks değeri */
function valueAt(monthly, p) {
  const periods = Object.keys(monthly).sort();
  let v;
  for (const q of periods) {
    if (q <= p) v = monthly[q];
    else break;
  }
  return v ?? monthly[periods[0]];
}

// ---------- Emsaller (gerçek satış / ilan kayıtları) ----------
// data/emsaller.csv: il,ilce,mahalle,tip,alan_m2,fiyat_tl,tur,tarih,kaynak,not
//   tip : arsa | tarla | daire   (müstakil fiyatı arsa payı içerdiği için m² ortalamasına katılmaz)
//   tur : satis (gerçekleşen satış, tapu bedeli değil gerçek bedel) | ilan (ilan fiyatı)
// EMSAL_CSV_URL tanımlıysa (ör. "Web'de yayınla → CSV" yapılmış bir Google E-Tablo) oradaki
// kayıtlar da eklenir.
const EMSAL_PATH = path.join(ROOT, 'data/emsaller.csv');
const ILAN_PAZARLIK = 0.92; // ilan fiyatları genelde satıştan ~%8 yüksektir
const TAM_GUVEN_EMSAL = 3; // bu kadar kayıt olunca örnek tahmin tamamen bırakılır

const anahtar = (s) => String(s ?? '').trim().toLocaleLowerCase('tr').replace(/\s+/g, ' ');
const TIP = { arsa: 'arsa', tarla: 'tarla', daire: 'konut', konut: 'konut' };
const TUR = { satis: 1, 'satış': 1, ilan: ILAN_PAZARLIK };

function median(xs) {
  const s = [...xs].sort((a, b) => a - b);
  const m = s.length >> 1;
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
}

const aylarArasi = (a, b) => {
  const [ay, am] = a.split('-').map(Number);
  const [by, bm] = b.split('-').map(Number);
  return (by - ay) * 12 + (bm - am);
};

async function readEmsaller(warnings) {
  const rows = [];
  if (fs.existsSync(EMSAL_PATH)) {
    for (const r of parseCsv(fs.readFileSync(EMSAL_PATH, 'utf8'))) rows.push({ ...r, _kaynakDosya: 'data/emsaller.csv' });
  }
  const url = process.env.EMSAL_CSV_URL?.trim();
  if (url && !OFFLINE) {
    try {
      const res = await fetch(url, { signal: AbortSignal.timeout(20000) });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      for (const r of parseCsv(await res.text())) rows.push({ ...r, _kaynakDosya: 'EMSAL_CSV_URL' });
    } catch (e) {
      warnings.push(`EMSAL_CSV_URL okunamadı (${e.message}); sadece data/emsaller.csv kullanıldı`);
    }
  }
  // Uygulamadan bildirilip yönetici panelinde onaylanan kayıtlar (Supabase, herkese açık publishable anahtar)
  const sbUrl = process.env.SUPABASE_URL?.trim().replace(/\/$/, '');
  const sbKey = process.env.SUPABASE_KEY?.trim();
  if (sbUrl && sbKey && !OFFLINE) {
    try {
      const res = await fetch(`${sbUrl}/rest/v1/rpc/onayli_emsaller`, {
        method: 'POST',
        headers: { apikey: sbKey, 'Content-Type': 'application/json' },
        body: '{}',
        signal: AbortSignal.timeout(20000),
      });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const liste = await res.json();
      liste.forEach((r, i) => rows.push({ ...r, fiyat_tl: String(Math.round(Number(r.fiyat_tl))), kaynak: 'uygulama bildirimi', _kaynakDosya: 'uygulama bildirimleri', _line: i + 1 }));
      console.log(`  Uygulama bildirimleri: ${liste.length} onaylı kayıt`);
    } catch (e) {
      warnings.push(`Onaylı uygulama bildirimleri okunamadı (${e.message})`);
    }
  }
  return rows;
}

/** Emsal kayıtlarından ilçe+tip başına güncel medyan m² fiyatı hesaplar ve tahmini fiyatların yerine koyar. */
async function applyEmsaller(prices, { kfe, monthlyByRegion, warnings }) {
  const rows = await readEmsaller(warnings);
  if (!rows.length) return { kayit: 0, ilce: 0 };
  const byKey = new Map(prices.map((p) => [`${anahtar(p.il)}|${anahtar(p.ilce)}`, p]));
  const buAy = new Date().toISOString().slice(0, 7);
  const gruplar = new Map(); // "il|ilce|tip" → m² fiyatları
  let gecerli = 0;

  for (const r of rows) {
    const yer = `${r._kaynakDosya} satır ${r._line}`;
    const p = byKey.get(`${anahtar(r.il)}|${anahtar(r.ilce)}`);
    const tip = TIP[anahtar(r.tip)];
    const tur = TUR[anahtar(r.tur) || 'satis'];
    const alan = num(r.alan_m2);
    const fiyat = num(String(r.fiyat_tl ?? '').replace(/[.\s₺]/g, ''));
    const tarih = normPeriod(r.tarih) ?? buAy;
    if (!p) { warnings.push(`${yer}: "${r.il} / ${r.ilce}" bulunamadı — atlandı`); continue; }
    if (!tip) { warnings.push(`${yer}: tip "${r.tip}" geçersiz (arsa, tarla, daire) — atlandı`); continue; }
    if (!tur) { warnings.push(`${yer}: tur "${r.tur}" geçersiz (satis, ilan) — atlandı`); continue; }
    if (!alan || alan <= 0 || !fiyat || fiyat <= 0) { warnings.push(`${yer}: alan_m2 ve fiyat_tl pozitif sayı olmalı — atlandı`); continue; }

    // Kaydın tarihinden bugüne güncelle: KFE varsa bölge endeksiyle, yoksa ilçenin yıllık değişimiyle
    let guncel = 1;
    const monthly = p.bolge ? monthlyByRegion[`TP.KFE.${p.bolge}`] : undefined;
    const son = kfe?.bolgeler[p.bolge];
    if (monthly && son && tarih < son.lastPeriod) {
      const o = valueAt(monthly, tarih);
      if (o) guncel = son.lastValue / o;
    } else if (tarih < buAy) {
      guncel = (1 + p.trend / 100) ** (aylarArasi(tarih, buAy) / 12);
    }
    const k = `${p.il}|${p.ilce}|${tip}`;
    if (!gruplar.has(k)) gruplar.set(k, []);
    gruplar.get(k).push((fiyat / alan) * tur * guncel);
    gecerli++;
  }

  const ilceler = new Set();
  for (const [k, m2] of gruplar) {
    const [il, ilce, tip] = k.split('|');
    const p = byKey.get(`${anahtar(il)}|${anahtar(ilce)}`);
    // Aykırı kayıtları (medyanın 1/3'ünden az veya 3 katından fazla) at
    const med0 = median(m2);
    const temiz = m2.filter((x) => x >= med0 / 3 && x <= med0 * 3);
    if (temiz.length < m2.length) warnings.push(`${il} / ${ilce} ${tip}: ${m2.length - temiz.length} aykırı kayıt dışarıda bırakıldı`);
    const med = median(temiz);
    const n = temiz.length;
    const w = Math.min(1, n / TAM_GUVEN_EMSAL);
    const eski = p[tip];
    p[tip] = Math.round((eski * (1 - w) + med * w) / 10) * 10;
    p.emsal = { ...(p.emsal ?? {}), [tip]: n };
    if (tip === 'konut') {
      // Arsa/tarla için emsal yoksa, konut düzeltmesi oranında onları da güncelle
      const oran = p.konut / eski;
      if (!p.emsal.arsa) p.arsa = Math.round((p.arsa * oran) / 10) * 10;
      if (!p.emsal.tarla) p.tarla = Math.round((p.tarla * oran) / 10) * 10;
    }
    ilceler.add(`${il}|${ilce}`);
  }
  for (const k of ilceler) {
    const [il, ilce] = k.split('|');
    const p = byKey.get(`${anahtar(il)}|${anahtar(ilce)}`);
    const toplam = Object.values(p.emsal).reduce((a, b) => a + b, 0);
    p.kaynak = `emsal (${toplam} kayıt)${p.kaynak && p.kaynak !== 'ornek-tahmin' ? ` + ${p.kaynak}` : ''}`;
  }
  return { kayit: gecerli, ilce: ilceler.size };
}
// ---------- Ana akış ----------
async function main() {
  const nuts = JSON.parse(fs.readFileSync(NUTS_PATH, 'utf8')).regions;
  const ilToRegion = {};
  for (const [code, r] of Object.entries(nuts)) for (const il of r.iller) ilToRegion[il] = code;

  const rows = parseCsv(fs.readFileSync(CSV_PATH, 'utf8'));
  const warnings = [];

  let kfe = null;
  let monthlyByRegion = {};
  if (!OFFLINE && API_KEY) {
    const codes = ['TP.KFE.TR', ...new Set(Object.keys(nuts).map(kfeKodu))];
    const end = new Date();
    const start = new Date(end.getFullYear() - YEARS_BACK, 0, 1);
    for (let i = 0; i < codes.length; i += BATCH) {
      const part = codes.slice(i, i + BATCH);
      const data = await fetchSeriesSafe(part, start, end, warnings);
      await bekle(3000);
      Object.assign(monthlyByRegion, data);
      process.stdout.write(`  EVDS: ${Math.min(i + BATCH, codes.length)}/${codes.length} seri\n`);
    }
    // Grup serisini o gruptaki her bölgeye kopyala (fiyat ve emsal hesabı bölge koduyla çalışır)
    for (const code of Object.keys(nuts)) monthlyByRegion[`TP.KFE.${code}`] = monthlyByRegion[kfeKodu(code)];
    const regions = {};
    for (const code of Object.keys(nuts)) {
      const s = summarize(monthlyByRegion[`TP.KFE.${code}`] ?? {});
      if (s) regions[code] = { ad: KFE_GRUP[code] ? `${nuts[code].ad} (TCMB ${KFE_GRUP[code]} grubu)` : nuts[code].ad, ...s };
      else warnings.push(`KFE verisi gelmedi: TP.KFE.${code}`);
    }
    if (Object.keys(regions).length < Object.keys(nuts).length) await seriListesiniYaz();
    const national = summarize(monthlyByRegion['TP.KFE.TR'] ?? {});
    if (!national && !Object.keys(regions).length) throw new Error('EVDS hiç veri döndürmedi; seri kodlarını ve anahtarı kontrol edin.');
    kfe = {
      kaynak: 'TCMB EVDS — Konut Fiyat Endeksi (TP.KFE)',
      sonDonem: national?.lastPeriod ?? Object.values(regions)[0]?.lastPeriod,
      turkiye: national,
      bolgeler: regions,
    };
  } else if (!OFFLINE) {
    console.warn('! EVDS_API_KEY tanımlı değil: KFE çekilmeden, sadece CSV ile devam ediliyor.');
  }

  const prices = [];
  for (const r of rows) {
    const il = r.il;
    const ilce = r.ilce;
    const region = ilToRegion[il];
    const konut = num(r.konut_m2);
    if (!il || !ilce || !konut) {
      warnings.push(`Satır ${r._line}: il, ilçe ve konut_m2 zorunlu — atlandı`);
      continue;
    }
    if (!region) warnings.push(`Satır ${r._line}: "${il}" bölge eşlemesinde yok`);

    const veriTarihi = normPeriod(r.veri_tarihi);
    let carpan = 1;
    // Bölge endeksi yoksa Türkiye geneli KFE kullanılır
    const bolgeVar = !!(region && kfe?.bolgeler[region]);
    const ozet = bolgeVar ? kfe.bolgeler[region] : kfe?.turkiye;
    const monthly = bolgeVar ? monthlyByRegion[`TP.KFE.${region}`] : monthlyByRegion['TP.KFE.TR'];
    if (ozet && monthly && Object.keys(monthly).length && veriTarihi) {
      const then = valueAt(monthly, veriTarihi);
      if (then && ozet.lastValue && veriTarihi < ozet.lastPeriod) carpan = ozet.lastValue / then;
    }
    const kfeTrend = ozet?.annualChange;
    const round = (n) => (n == null ? undefined : Math.round((n * carpan) / 10) * 10);

    prices.push({
      il,
      ilce,
      bolge: region ?? null,
      konut: round(konut),
      arsa: round(num(r.arsa_m2) ?? konut * 0.42),
      tarla: round(num(r.tarla_m2) ?? Math.max(250, konut * 0.035)),
      kiraGetirisi: num(r.kira_getirisi) ?? 4.6,
      trend: Math.round((kfeTrend ?? num(r.yillik_degisim) ?? 0) * 10) / 10,
      trendKaynagi: kfeTrend != null ? (bolgeVar ? 'kfe' : 'kfe-turkiye') : 'csv',
      veriTarihi: veriTarihi ?? null,
      endeksCarpani: Math.round(carpan * 10000) / 10000,
      kaynak: r.kaynak || 'belirtilmemiş',
      ...(r.kaynak === 'ornek-tahmin' ? { tahmini: true } : {}),
    });
  }

  const emsal = await applyEmsaller(prices, { kfe, monthlyByRegion, warnings });

  const out = {
    surum: 1,
    olusturulma: new Date().toISOString(),
    kfe,
    fiyatlar: prices,
  };
  const json = JSON.stringify(out, null, 1) + '\n';
  for (const p of OUT_PATHS) {
    if (fs.existsSync(path.dirname(p))) fs.writeFileSync(p, json);
  }

  console.log(`✓ ${prices.length} ilçe yazıldı → ${OUT_PATHS.map((p) => path.relative(ROOT, p)).join(', ')}`);
  console.log(`✓ Emsal: ${emsal.kayit} geçerli kayıt, ${emsal.ilce} ilçede gerçek fiyat kullanıldı`);
  console.log(kfe ?`✓ KFE son dönem: ${kfe.sonDonem}, Türkiye yıllık: %${kfe.turkiye?.annualChange?.toFixed(1) ?? '—'}` : '• KFE: yok (CSV trendleri kullanıldı)');
  for (const w of warnings) console.log(`! ${w}`);
}

main().catch((e) => {
  console.error(`✗ ${e.message}`);
  process.exit(1);
});
