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
const BATCH = 4; // EVDS tek istekte ~1000 gözlem sınırı

// ---------- CSV ----------
function parseCsv(text) {
  const lines = text.replace(/^﻿/, '').split(/\r?\n/).filter((l) => l.trim() && !l.startsWith('#'));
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
  const header = split(lines[0]);
  return lines.slice(1).map((l, i) => {
    const cells = split(l);
    const row = Object.fromEntries(header.map((h, k) => [h, cells[k] ?? '']));
    row._line = i + 2;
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
  let lastErr;
  for (const base of BASE_URLS) {
    const url = `${base}/series=${codes.join('-')}&startDate=${ddmmyyyy(start)}&endDate=${ddmmyyyy(end)}&type=json`;
    try {
      const res = await fetch(url, { headers: { key: API_KEY, Accept: 'application/json' } });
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
      lastErr = e;
    }
  }
  throw lastErr;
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
    const codes = ['TP.KFE.TR', ...Object.keys(nuts).map((c) => `TP.KFE.${c}`)];
    const end = new Date();
    const start = new Date(end.getFullYear() - YEARS_BACK, 0, 1);
    for (let i = 0; i < codes.length; i += BATCH) {
      const part = codes.slice(i, i + BATCH);
      const data = await fetchSeries(part, start, end);
      Object.assign(monthlyByRegion, data);
      process.stdout.write(`  EVDS: ${Math.min(i + BATCH, codes.length)}/${codes.length} seri\n`);
    }
    const regions = {};
    for (const code of Object.keys(nuts)) {
      const s = summarize(monthlyByRegion[`TP.KFE.${code}`] ?? {});
      if (s) regions[code] = { ad: nuts[code].ad, ...s };
      else warnings.push(`KFE verisi gelmedi: TP.KFE.${code}`);
    }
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
    const monthly = region ? monthlyByRegion[`TP.KFE.${region}`] : undefined;
    if (kfe && monthly && Object.keys(monthly).length && veriTarihi) {
      const then = valueAt(monthly, veriTarihi);
      const now = kfe.bolgeler[region]?.lastValue;
      if (then && now && veriTarihi < kfe.bolgeler[region].lastPeriod) carpan = now / then;
    }
    const kfeTrend = kfe?.bolgeler[region]?.annualChange;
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
      trendKaynagi: kfeTrend != null ? 'kfe' : 'csv',
      veriTarihi: veriTarihi ?? null,
      endeksCarpani: Math.round(carpan * 10000) / 10000,
      kaynak: r.kaynak || 'belirtilmemiş',
    });
  }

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
  console.log(kfe ? `✓ KFE son dönem: ${kfe.sonDonem}, Türkiye yıllık: %${kfe.turkiye?.annualChange?.toFixed(1) ?? '—'}` : '• KFE: yok (CSV trendleri kullanıldı)');
  for (const w of warnings) console.warn(`! ${w}`);
}

main().catch((e) => {
  console.error(`✗ ${e.message}`);
  process.exit(1);
});
