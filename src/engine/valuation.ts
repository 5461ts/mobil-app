import { District, findDistrict } from '../data/locations';

export type PropertyType = 'daire' | 'mustakil' | 'arsa' | 'tarla';

export const PROPERTY_LABELS: Record<PropertyType, string> = {
  daire: 'Daire',
  mustakil: 'Müstakil / Villa',
  arsa: 'Arsa',
  tarla: 'Tarla',
};

export interface ValuationInput {
  type: PropertyType;
  il: string;
  ilce: string;
  mahalle?: string;
  ada?: string;
  parsel?: string;
  alan: number; // m²

  // Konut
  odaSayisi?: string; // '1+1' ...
  binaYasi?: number;
  kat?: 'bodrum' | 'zemin' | 'ara' | 'enUst' | 'dubleks';
  isitma?: 'kombi' | 'merkezi' | 'yerden' | 'soba' | 'klima';
  siteIcinde?: boolean;
  otopark?: boolean;
  asansor?: boolean;
  havuz?: boolean;
  manzara?: 'yok' | 'sehir' | 'doga' | 'deniz';
  bahceAlani?: number; // müstakil için m²

  // Arsa
  imar?: 'konut' | 'ticari' | 'konutTicari' | 'turizm' | 'sanayi' | 'imarsiz';
  emsal?: number;
  koseParsel?: boolean;

  // Tarla
  araziTipi?: 'kuru' | 'sulu' | 'bahce' | 'zeytinlik' | 'cayir';
  suKaynagi?: 'yok' | 'kanal' | 'kuyu';
  toprak?: 'iyi' | 'orta' | 'zayif';
  merkezeUzaklik?: number; // km
  elektrik?: boolean;

  // Ortak arazi
  yolCephesi?: boolean;
  altyapi?: boolean;
  egim?: 'duz' | 'hafif' | 'dik';
  hisseli?: boolean;
}

export interface Factor {
  label: string;
  /** Çarpan, ör. 1.08 → +%8 */
  multiplier: number;
}

export interface ValuationResult {
  id: string;
  createdAt: number;
  input: ValuationInput;
  district: District;
  /** Bölgedeki ortalama birim fiyat (TL/m²) */
  bolgeBirimFiyat: number;
  /** Tahmini birim fiyat (TL/m²) */
  birimFiyat: number;
  deger: number;
  altSinir: number;
  ustSinir: number;
  /** 0-100 */
  guven: number;
  factors: Factor[];
  /** Aylık tahmini kira (konut tipleri) */
  aylikKira?: number;
  /** Yıl cinsinden amortisman (konut tipleri) */
  amortisman?: number;
  /** Geçmiş 5 yıl + bugün (6 değer), tahmini birim fiyat endeksi */
  gecmis: { yil: number; deger: number }[];
  /** Önümüzdeki 3 yıl için senaryo */
  projeksiyon: { yil: number; deger: number }[];
  /** 0-100 yatırım skoru */
  yatirimSkoru: number;
}

const pct = (x: number) => 1 + x / 100;

/** Büyük alanlarda birim fiyat düşer (ölçek etkisi). */
function sizeFactor(alan: number, referans: number, elastisite: number): number {
  if (!alan || alan <= 0) return 1;
  const f = Math.pow(referans / alan, elastisite);
  return Math.min(1.25, Math.max(0.6, f));
}

function konutFactors(i: ValuationInput): Factor[] {
  const f: Factor[] = [];
  if (i.type === 'mustakil') f.push({ label: 'Müstakil yapı', multiplier: pct(12) });

  const yas = i.binaYasi ?? 10;
  if (yas <= 2) f.push({ label: 'Yeni bina (0-2 yaş)', multiplier: pct(12) });
  else if (yas <= 5) f.push({ label: 'Bina yaşı 3-5', multiplier: pct(7) });
  else if (yas <= 10) f.push({ label: 'Bina yaşı 6-10', multiplier: pct(1) });
  else if (yas <= 20) f.push({ label: 'Bina yaşı 11-20', multiplier: pct(-7) });
  else if (yas <= 30) f.push({ label: 'Bina yaşı 21-30', multiplier: pct(-15) });
  else f.push({ label: 'Bina yaşı 30+', multiplier: pct(-24) });

  if (i.type === 'daire') {
    const katMap: Record<NonNullable<ValuationInput['kat']>, Factor | null> = {
      bodrum: { label: 'Bodrum kat', multiplier: pct(-18) },
      zemin: { label: 'Zemin / bahçe katı', multiplier: pct(-6) },
      ara: null,
      enUst: { label: 'En üst kat', multiplier: pct(-3) },
      dubleks: { label: 'Dubleks', multiplier: pct(6) },
    };
    const k = katMap[i.kat ?? 'ara'];
    if (k) f.push(k);
    if (i.asansor === false && i.kat !== 'zemin' && i.kat !== 'bodrum')
      f.push({ label: 'Asansör yok', multiplier: pct(-5) });
    else if (i.asansor) f.push({ label: 'Asansör', multiplier: pct(1) });
  }

  const isitmaMap: Record<NonNullable<ValuationInput['isitma']>, Factor | null> = {
    kombi: null,
    merkezi: { label: 'Merkezi ısıtma', multiplier: pct(1) },
    yerden: { label: 'Yerden ısıtma', multiplier: pct(3) },
    klima: { label: 'Klima ile ısıtma', multiplier: pct(-3) },
    soba: { label: 'Sobalı', multiplier: pct(-12) },
  };
  const isi = isitmaMap[i.isitma ?? 'kombi'];
  if (isi) f.push(isi);

  if (i.siteIcinde) f.push({ label: 'Site içinde', multiplier: pct(8) });
  if (i.havuz) f.push({ label: 'Havuz', multiplier: pct(4) });
  if (i.otopark) f.push({ label: 'Otopark', multiplier: pct(3) });

  const manzaraMap: Record<NonNullable<ValuationInput['manzara']>, Factor | null> = {
    yok: null,
    sehir: { label: 'Şehir manzarası', multiplier: pct(3) },
    doga: { label: 'Doğa manzarası', multiplier: pct(4) },
    deniz: { label: 'Deniz manzarası', multiplier: pct(16) },
  };
  const m = manzaraMap[i.manzara ?? 'yok'];
  if (m) f.push(m);

  const oda = i.odaSayisi ?? '';
  if (oda === '1+0' || oda === '1+1') f.push({ label: 'Küçük daire talebi', multiplier: pct(4) });
  if (oda === '5+1' || oda === '6+') f.push({ label: 'Geniş tip (dar alıcı kitlesi)', multiplier: pct(-3) });

  f.push({ label: 'Alan ölçek etkisi', multiplier: sizeFactor(i.alan, 110, 0.1) });
  return f;
}

function arsaFactors(i: ValuationInput): Factor[] {
  const f: Factor[] = [];
  const imarMap: Record<NonNullable<ValuationInput['imar']>, Factor> = {
    konut: { label: 'Konut imarlı', multiplier: 1 },
    ticari: { label: 'Ticari imarlı', multiplier: pct(35) },
    konutTicari: { label: 'Konut + ticari imar', multiplier: pct(22) },
    turizm: { label: 'Turizm imarlı', multiplier: pct(18) },
    sanayi: { label: 'Sanayi imarlı', multiplier: pct(-18) },
    imarsiz: { label: 'İmarsız', multiplier: pct(-62) },
  };
  f.push(imarMap[i.imar ?? 'konut']);

  if (i.imar !== 'imarsiz') {
    const emsal = i.emsal ?? 1.5;
    const ef = Math.pow(Math.max(0.1, emsal) / 1.5, 0.55);
    f.push({ label: `Emsal (KAKS) ${emsal.toFixed(2)}`, multiplier: Math.min(1.8, Math.max(0.45, ef)) });
  }
  if (i.koseParsel) f.push({ label: 'Köşe parsel', multiplier: pct(7) });
  f.push(...ortakAraziFactors(i, 6, 8));
  f.push({ label: 'Alan ölçek etkisi', multiplier: sizeFactor(i.alan, 500, 0.12) });
  return f;
}

function tarlaFactors(i: ValuationInput): Factor[] {
  const f: Factor[] = [];
  const tipMap: Record<NonNullable<ValuationInput['araziTipi']>, Factor> = {
    kuru: { label: 'Kuru tarım arazisi', multiplier: 1 },
    sulu: { label: 'Sulu tarım arazisi', multiplier: pct(30) },
    bahce: { label: 'Bağ / bahçe', multiplier: pct(40) },
    zeytinlik: { label: 'Zeytinlik', multiplier: pct(45) },
    cayir: { label: 'Çayır', multiplier: pct(-30) },
  };
  f.push(tipMap[i.araziTipi ?? 'kuru']);

  if (i.suKaynagi === 'kuyu') f.push({ label: 'Ruhsatlı kuyu', multiplier: pct(15) });
  if (i.suKaynagi === 'kanal') f.push({ label: 'Sulama kanalı', multiplier: pct(10) });
  if (i.toprak === 'iyi') f.push({ label: 'Verimli toprak', multiplier: pct(10) });
  if (i.toprak === 'zayif') f.push({ label: 'Zayıf toprak', multiplier: pct(-15) });
  if (i.elektrik) f.push({ label: 'Elektrik mevcut', multiplier: pct(8) });

  const km = i.merkezeUzaklik ?? 20;
  let u: Factor;
  if (km <= 5) u = { label: 'Merkeze çok yakın (≤5 km)', multiplier: pct(40) };
  else if (km <= 15) u = { label: 'Merkeze yakın (5-15 km)', multiplier: pct(15) };
  else if (km <= 30) u = { label: 'Merkeze orta mesafe (15-30 km)', multiplier: 1 };
  else if (km <= 60) u = { label: 'Merkeze uzak (30-60 km)', multiplier: pct(-20) };
  else u = { label: 'Merkeze çok uzak (60+ km)', multiplier: pct(-35) };
  f.push(u);

  f.push(...ortakAraziFactors(i, 10, 0));
  f.push({ label: 'Alan ölçek etkisi', multiplier: sizeFactor(i.alan, 5000, 0.08) });
  return f;
}

function ortakAraziFactors(i: ValuationInput, yolPct: number, altyapiPct: number): Factor[] {
  const f: Factor[] = [];
  if (i.yolCephesi) f.push({ label: 'Yola cephe', multiplier: pct(yolPct) });
  else f.push({ label: 'Yola cephesi yok', multiplier: pct(-yolPct) });
  if (altyapiPct && i.altyapi) f.push({ label: 'Altyapı (su, elektrik, kanalizasyon)', multiplier: pct(altyapiPct) });
  if (i.egim === 'hafif') f.push({ label: 'Hafif eğimli', multiplier: pct(-5) });
  if (i.egim === 'dik') f.push({ label: 'Dik eğimli', multiplier: pct(-18) });
  if (i.hisseli) f.push({ label: 'Hisseli tapu', multiplier: pct(-28) });
  return f;
}

function confidence(i: ValuationInput, factors: Factor[]): number {
  // Girdi ne kadar tamsa ve sonuç bölge ortalamasından ne kadar az saparsa güven o kadar yüksek.
  let g = 82;
  if (i.type === 'tarla') g -= 8;
  if (i.type === 'arsa') g -= 4;
  if (i.hisseli) g -= 8;
  if (i.imar === 'imarsiz') g -= 6;
  const total = factors.reduce((p, x) => p * x.multiplier, 1);
  g -= Math.min(20, Math.abs(Math.log(total)) * 18);
  if (i.ada && i.parsel) g += 4;
  return Math.round(Math.max(45, Math.min(92, g)));
}

export function valuate(input: ValuationInput): ValuationResult | null {
  const district = findDistrict(input.il, input.ilce);
  if (!district || !input.alan || input.alan <= 0) return null;

  const isKonut = input.type === 'daire' || input.type === 'mustakil';
  const base = isKonut ? district.konut : input.type === 'arsa' ? district.arsa : district.tarla;

  const factors =
    input.type === 'arsa' ? arsaFactors(input) : input.type === 'tarla' ? tarlaFactors(input) : konutFactors(input);
  const carpan = factors.reduce((p, x) => p * x.multiplier, 1);
  const birimFiyat = base * carpan;

  let deger = birimFiyat * input.alan;
  // Müstakil evde bahçe/arsa payı
  if (input.type === 'mustakil' && input.bahceAlani && input.bahceAlani > 0) {
    deger += input.bahceAlani * district.arsa * 0.55;
  }

  const guven = confidence(input, factors);
  const sapma = (100 - guven) / 100 * 0.6 + 0.04; // ±%
  const altSinir = deger * (1 - sapma);
  const ustSinir = deger * (1 + sapma);

  let aylikKira: number | undefined;
  let amortisman: number | undefined;
  if (isKonut) {
    aylikKira = (deger * (district.kiraGetirisi / 100)) / 12;
    amortisman = deger / (aylikKira * 12);
  }

  // Geçmiş: trend kademeli azalan şekilde geriye doğru uygulanır (basit endeks modeli)
  const now = new Date().getFullYear();
  const gecmis: { yil: number; deger: number }[] = [];
  let v = birimFiyat;
  const yearlyBack = [district.trend, district.trend * 1.45, district.trend * 1.9, district.trend * 1.3, district.trend * 0.9];
  gecmis.unshift({ yil: now, deger: v });
  for (let k = 0; k < yearlyBack.length; k++) {
    v = v / pct(yearlyBack[k]);
    gecmis.unshift({ yil: now - k - 1, deger: v });
  }

  const projeksiyon: { yil: number; deger: number }[] = [];
  let p = deger;
  const ileri = [district.trend * 0.85, district.trend * 0.72, district.trend * 0.62];
  for (let k = 0; k < ileri.length; k++) {
    p = p * pct(ileri[k]);
    projeksiyon.push({ yil: now + k + 1, deger: p });
  }

  // Yatırım skoru: değer artışı + kira getirisi + bölgeye göre fiyat avantajı
  const trendPuan = Math.min(45, (district.trend / 40) * 45);
  const getiriPuan = isKonut ? Math.min(25, (district.kiraGetirisi / 6.5) * 25) : 15;
  const fiyatAvantaji = Math.max(0, Math.min(30, 15 + (1 - carpan) * 40));
  const yatirimSkoru = Math.round(Math.max(0, Math.min(100, trendPuan + getiriPuan + fiyatAvantaji)));

  return {
    id: `${Date.now()}-${Math.round(Math.random() * 1e6)}`,
    createdAt: Date.now(),
    input,
    district,
    bolgeBirimFiyat: base,
    birimFiyat,
    deger,
    altSinir,
    ustSinir,
    guven,
    factors,
    aylikKira,
    amortisman,
    gecmis,
    projeksiyon,
    yatirimSkoru,
  };
}
