/**
 * Piyasa verisi katmanı.
 *
 * Veri `src/data/market.json` dosyasından gelir; bu dosya `scripts/update-market-data.mjs`
 * tarafından `data/fiyatlar.csv` + TCMB EVDS Konut Fiyat Endeksi'nden üretilir.
 * Uygulama açılışta `MARKET_DATA_URL` tanımlıysa daha güncel bir sürümü indirip
 * `setMarket` ile değiştirebilir (bkz. src/lib/remoteData.ts).
 */
import bundled from './market.json';

export interface YearValue {
  yil: number;
  deger: number;
}

export interface KfeSeries {
  ad?: string;
  lastPeriod: string;
  lastValue: number;
  annualChange: number | null;
  yearly: YearValue[];
}

export interface MarketData {
  surum: number;
  olusturulma: string;
  kfe: {
    kaynak: string;
    sonDonem: string;
    turkiye: KfeSeries | null;
    bolgeler: Record<string, KfeSeries>;
  } | null;
  fiyatlar: {
    il: string;
    ilce: string;
    bolge: string | null;
    konut: number;
    arsa: number;
    tarla: number;
    kiraGetirisi: number;
    trend: number;
    trendKaynagi: 'kfe' | 'csv';
    veriTarihi: string | null;
    endeksCarpani: number;
    kaynak: string;
    tahmini?: boolean;
    emsal?: Record<string, number>;
  }[];
}

export interface District {
  name: string;
  /** Konut ortalama satış fiyatı, TL / m² (brüt) */
  konut: number;
  /** İmarlı arsa ortalama fiyatı, TL / m² */
  arsa: number;
  /** Tarla ortalama fiyatı, TL / m² */
  tarla: number;
  /** Son 12 ay nominal değişim, % */
  trend: number;
  /** Brüt yıllık kira getirisi, % */
  kiraGetirisi: number;
  /** İBBS Düzey 2 bölge kodu (TR10 …) */
  bolge?: string | null;
  /** Trend TCMB KFE'den mi, CSV tahmininden mi */
  trendKaynagi?: 'kfe' | 'csv';
  /** Fiyatın kaynağı (CSV'deki `kaynak` sütunu) */
  kaynak?: string;
  veriTarihi?: string | null;
  /** Fiyat örnek tahminden mi geliyor (CSV'de kaynak = ornek-tahmin) */
  tahmini?: boolean;
  /** Gerçek emsal kaydı sayısı, tip başına: { konut: 4, arsa: 1 } */
  emsal?: Record<string, number>;
}

export interface Province {
  name: string;
  districts: District[];
}

type Metric = 'konut' | 'arsa' | 'tarla' | 'trend';

let market: MarketData = bundled as MarketData;
let provinces: Province[] = build(market);
const listeners = new Set<() => void>();

function build(m: MarketData): Province[] {
  const byIl = new Map<string, District[]>();
  for (const f of m.fiyatlar) {
    const list = byIl.get(f.il) ?? [];
    list.push({
      name: f.ilce,
      konut: f.konut,
      arsa: f.arsa,
      tarla: f.tarla,
      trend: f.trend,
      kiraGetirisi: f.kiraGetirisi,
      bolge: f.bolge,
      trendKaynagi: f.trendKaynagi,
      kaynak: f.kaynak,
      veriTarihi: f.veriTarihi,
      tahmini: f.tahmini ?? false,
      emsal: f.emsal ?? {},
    });
    byIl.set(f.il, list);
  }
  return [...byIl.entries()].map(([name, districts]) => ({ name, districts }));
}

export function isValidMarket(x: unknown): x is MarketData {
  const m = x as MarketData;
  return !!m && typeof m === 'object' && Array.isArray(m.fiyatlar) && m.fiyatlar.length > 0 &&
    m.fiyatlar.every((f) => typeof f.il === 'string' && typeof f.ilce === 'string' && f.konut > 0);
}

export function getMarket(): MarketData {
  return market;
}

export function setMarket(m: MarketData) {
  market = m;
  provinces = build(m);
  listeners.forEach((l) => l());
}

export function subscribeMarket(l: () => void): () => void {
  listeners.add(l);
  return () => listeners.delete(l);
}

export function getProvinces(): Province[] {
  return provinces;
}

export function findDistrict(il: string, ilce: string): District | undefined {
  return provinces.find((p) => p.name === il)?.districts.find((x) => x.name === ilce);
}

export function provinceAverage(p: Province, key: Metric): number {
  const sum = p.districts.reduce((s, x) => s + x[key], 0);
  return sum / p.districts.length;
}

/** Ülke geneli ortalaması, tüm ilçelerin basit ortalaması. */
export function nationalAverage(key: Metric): number {
  const all = provinces.flatMap((p) => p.districts);
  return all.reduce((s, x) => s + x[key], 0) / all.length;
}

export function allDistricts(): (District & { il: string })[] {
  return provinces.flatMap((p) => p.districts.map((x) => ({ ...x, il: p.name })));
}

/** Bölgenin KFE serisi (varsa). */
export function regionKfe(bolge?: string | null): KfeSeries | null {
  if (!bolge || !market.kfe) return null;
  return market.kfe.bolgeler[bolge] ?? null;
}

/**
 * Bugünkü değeri `current` olan bir fiyatın son yıllardaki karşılığı.
 * KFE varsa gerçek bölge endeksi, yoksa yıllık trendden türetilmiş tahmin kullanılır.
 */
export function priceHistory(
  current: number,
  bolge: string | null | undefined,
  trend: number,
  years = 6,
): { data: YearValue[]; kaynak: 'kfe' | 'tahmin' } {
  const kfe = regionKfe(bolge);
  if (kfe && kfe.yearly.length >= 2) {
    const last = kfe.yearly[kfe.yearly.length - 1].deger;
    return {
      data: kfe.yearly.slice(-years).map((y) => ({ yil: y.yil, deger: (current * y.deger) / last })),
      kaynak: 'kfe',
    };
  }
  const now = new Date().getFullYear();
  const back = [1, 1.45, 1.9, 1.3, 0.9, 0.8];
  const data: YearValue[] = [{ yil: now, deger: current }];
  let v = current;
  for (let k = 0; k < years - 1; k++) {
    v = v / (1 + (trend * back[k]) / 100);
    data.unshift({ yil: now - k - 1, deger: v });
  }
  return { data, kaynak: 'tahmin' };
}

/** Kullanıcıya gösterilecek veri kaynağı özeti. */
export function dataSourceSummary(): { kfe: string | null; fiyat: string; tarih: string } {
  const emsalli = market.fiyatlar.filter((f) => Object.keys(f.emsal ?? {}).length).length;
  const tahmini = market.fiyatlar.filter((f) => f.tahmini && !Object.keys(f.emsal ?? {}).length).length;
  const ornek = emsalli === 0 && tahmini === market.fiyatlar.length;
  return {
    kfe: market.kfe ? `TCMB Konut Fiyat Endeksi · ${market.kfe.sonDonem}` : null,
    fiyat: ornek ? 'Örnek tahmini fiyatlar (doğrulanmamış)' : `${emsalli} ilçede gerçek emsal kaydı, ${tahmini} ilçe hâlâ tahmini`,
    tarih: market.olusturulma.slice(0, 10),
  };
}
