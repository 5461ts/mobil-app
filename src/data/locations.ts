/**
 * Örnek piyasa verisi (2026 sonu tahmini, TL).
 *
 * Bu değerler gösterim amaçlı yaklaşık rakamlardır; gerçek bir ürün için
 * ilan, tapu satış ve belediye rayiç verilerinden beslenen bir API ile
 * değiştirilmelidir (bkz. README > Gerçek veri entegrasyonu).
 */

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
}

export interface Province {
  name: string;
  plate: number;
  districts: District[];
}

function d(
  name: string,
  konut: number,
  trend: number,
  opts: { arsaOran?: number; tarla?: number; getiri?: number } = {},
): District {
  const arsaOran = opts.arsaOran ?? 0.42;
  return {
    name,
    konut,
    arsa: Math.round((konut * arsaOran) / 50) * 50,
    tarla: opts.tarla ?? Math.max(250, Math.round(konut * 0.035)),
    trend,
    kiraGetirisi: opts.getiri ?? 4.6,
  };
}

export const PROVINCES: Province[] = [
  {
    name: 'İstanbul',
    plate: 34,
    districts: [
      d('Beşiktaş', 128000, 31, { arsaOran: 0.7, getiri: 3.6 }),
      d('Sarıyer', 112000, 33, { arsaOran: 0.65, tarla: 9500, getiri: 3.5 }),
      d('Kadıköy', 104000, 30, { arsaOran: 0.68, getiri: 3.8 }),
      d('Üsküdar', 74000, 34, { arsaOran: 0.55, getiri: 4.1 }),
      d('Ataşehir', 68000, 32, { arsaOran: 0.5, getiri: 4.3 }),
      d('Başakşehir', 52000, 36, { arsaOran: 0.45, getiri: 4.7 }),
      d('Pendik', 46000, 37, { arsaOran: 0.42, getiri: 4.9 }),
      d('Beylikdüzü', 41000, 35, { arsaOran: 0.4, getiri: 5.2 }),
      d('Esenyurt', 29500, 38, { arsaOran: 0.38, getiri: 5.8 }),
      d('Çatalca', 34000, 41, { arsaOran: 0.3, tarla: 1650, getiri: 4.2 }),
      d('Silivri', 36000, 40, { arsaOran: 0.32, tarla: 1450, getiri: 4.5 }),
      d('Şile', 45000, 39, { arsaOran: 0.35, tarla: 2100, getiri: 3.9 }),
    ],
  },
  {
    name: 'Ankara',
    plate: 6,
    districts: [
      d('Çankaya', 41000, 33, { arsaOran: 0.5, getiri: 5.1 }),
      d('Yenimahalle', 31000, 35, { getiri: 5.4 }),
      d('Etimesgut', 30500, 36, { getiri: 5.5 }),
      d('Gölbaşı', 33500, 38, { arsaOran: 0.36, tarla: 950, getiri: 4.8 }),
      d('Keçiören', 24500, 34, { getiri: 5.9 }),
      d('Mamak', 21000, 33, { getiri: 6.1 }),
      d('Polatlı', 17500, 31, { arsaOran: 0.3, tarla: 260, getiri: 5.6 }),
    ],
  },
  {
    name: 'İzmir',
    plate: 35,
    districts: [
      d('Çeşme', 112000, 29, { arsaOran: 0.6, tarla: 5200, getiri: 3.2 }),
      d('Urla', 84000, 32, { arsaOran: 0.5, tarla: 3400, getiri: 3.4 }),
      d('Karşıyaka', 52000, 31, { arsaOran: 0.55, getiri: 4.4 }),
      d('Bornova', 41000, 33, { getiri: 4.8 }),
      d('Konak', 39000, 30, { arsaOran: 0.55, getiri: 5.0 }),
      d('Buca', 31000, 34, { getiri: 5.3 }),
      d('Menemen', 23000, 37, { arsaOran: 0.32, tarla: 780, getiri: 5.4 }),
      d('Torbalı', 24000, 38, { arsaOran: 0.32, tarla: 820, getiri: 5.3 }),
    ],
  },
  {
    name: 'Antalya',
    plate: 7,
    districts: [
      d('Konyaaltı', 57000, 30, { arsaOran: 0.52, getiri: 4.6 }),
      d('Muratpaşa', 46000, 29, { arsaOran: 0.5, getiri: 4.9 }),
      d('Alanya', 51000, 27, { arsaOran: 0.45, tarla: 2600, getiri: 4.8 }),
      d('Kaş', 72000, 31, { arsaOran: 0.48, tarla: 3100, getiri: 3.7 }),
      d('Manavgat', 39000, 33, { arsaOran: 0.38, tarla: 1500, getiri: 4.9 }),
      d('Kepez', 28500, 32, { getiri: 5.6 }),
      d('Serik', 27000, 35, { arsaOran: 0.32, tarla: 980, getiri: 5.0 }),
    ],
  },
  {
    name: 'Muğla',
    plate: 48,
    districts: [
      d('Bodrum', 132000, 28, { arsaOran: 0.62, tarla: 6800, getiri: 3.0 }),
      d('Fethiye', 66000, 30, { arsaOran: 0.48, tarla: 2900, getiri: 3.8 }),
      d('Marmaris', 71000, 29, { arsaOran: 0.5, tarla: 3000, getiri: 3.7 }),
      d('Datça', 78000, 33, { arsaOran: 0.45, tarla: 3600, getiri: 3.1 }),
      d('Milas', 36000, 34, { arsaOran: 0.34, tarla: 1200, getiri: 4.4 }),
      d('Menteşe', 34000, 31, { arsaOran: 0.36, tarla: 900, getiri: 4.7 }),
    ],
  },
  {
    name: 'Bursa',
    plate: 16,
    districts: [
      d('Nilüfer', 36000, 32, { getiri: 5.0 }),
      d('Mudanya', 35500, 34, { arsaOran: 0.4, tarla: 1300, getiri: 4.5 }),
      d('Osmangazi', 26000, 31, { getiri: 5.5 }),
      d('Yıldırım', 20500, 30, { getiri: 6.0 }),
      d('İnegöl', 19500, 33, { arsaOran: 0.32, tarla: 520, getiri: 5.7 }),
      d('Karacabey', 17000, 35, { arsaOran: 0.3, tarla: 410, getiri: 5.3 }),
    ],
  },
  {
    name: 'Kocaeli',
    plate: 41,
    districts: [
      d('İzmit', 28500, 33, { getiri: 5.4 }),
      d('Gebze', 30500, 35, { arsaOran: 0.45, getiri: 5.6 }),
      d('Başiskele', 29000, 36, { arsaOran: 0.38, tarla: 1100, getiri: 5.0 }),
      d('Kartepe', 26500, 37, { arsaOran: 0.36, tarla: 950, getiri: 4.9 }),
      d('Kandıra', 18000, 34, { arsaOran: 0.3, tarla: 480, getiri: 4.6 }),
    ],
  },
  {
    name: 'Tekirdağ',
    plate: 59,
    districts: [
      d('Süleymanpaşa', 24500, 34, { arsaOran: 0.38, tarla: 520, getiri: 5.2 }),
      d('Çorlu', 22500, 33, { arsaOran: 0.4, tarla: 610, getiri: 5.8 }),
      d('Çerkezköy', 21000, 36, { arsaOran: 0.4, tarla: 640, getiri: 6.0 }),
      d('Şarköy', 23500, 32, { arsaOran: 0.34, tarla: 380, getiri: 4.1 }),
      d('Malkara', 14000, 30, { arsaOran: 0.28, tarla: 190, getiri: 4.8 }),
    ],
  },
  {
    name: 'Konya',
    plate: 42,
    districts: [
      d('Selçuklu', 22500, 31, { getiri: 5.6 }),
      d('Meram', 20500, 30, { getiri: 5.7 }),
      d('Karatay', 17500, 29, { getiri: 6.0 }),
      d('Ereğli', 13500, 28, { arsaOran: 0.3, tarla: 140, getiri: 5.8 }),
      d('Çumra', 11000, 27, { arsaOran: 0.28, tarla: 120, getiri: 5.5 }),
    ],
  },
  {
    name: 'Eskişehir',
    plate: 26,
    districts: [
      d('Tepebaşı', 24500, 32, { getiri: 5.8 }),
      d('Odunpazarı', 23500, 31, { getiri: 5.9 }),
      d('Sivrihisar', 11500, 26, { arsaOran: 0.28, tarla: 95, getiri: 5.2 }),
    ],
  },
  {
    name: 'Gaziantep',
    plate: 27,
    districts: [
      d('Şehitkamil', 18500, 30, { getiri: 6.2 }),
      d('Şahinbey', 15500, 29, { getiri: 6.5 }),
      d('Nizip', 11000, 27, { arsaOran: 0.3, tarla: 160, getiri: 6.0 }),
    ],
  },
  {
    name: 'Adana',
    plate: 1,
    districts: [
      d('Çukurova', 22500, 30, { getiri: 5.8 }),
      d('Seyhan', 15500, 28, { getiri: 6.3 }),
      d('Sarıçam', 15000, 31, { arsaOran: 0.34, tarla: 420, getiri: 6.0 }),
      d('Yüreğir', 13000, 27, { getiri: 6.5 }),
      d('Ceyhan', 11500, 26, { arsaOran: 0.3, tarla: 260, getiri: 6.1 }),
    ],
  },
  {
    name: 'Samsun',
    plate: 55,
    districts: [
      d('Atakum', 23000, 33, { getiri: 5.4 }),
      d('İlkadım', 19000, 31, { getiri: 5.9 }),
      d('Bafra', 13000, 29, { arsaOran: 0.3, tarla: 210, getiri: 5.6 }),
    ],
  },
  {
    name: 'Trabzon',
    plate: 61,
    districts: [
      d('Ortahisar', 25500, 30, { arsaOran: 0.55, getiri: 5.0 }),
      d('Akçaabat', 22500, 32, { arsaOran: 0.45, tarla: 900, getiri: 4.8 }),
      d('Yomra', 21000, 33, { arsaOran: 0.42, tarla: 850, getiri: 4.7 }),
    ],
  },
  {
    name: 'Sakarya',
    plate: 54,
    districts: [
      d('Serdivan', 27500, 34, { getiri: 5.5 }),
      d('Adapazarı', 22500, 32, { getiri: 5.7 }),
      d('Sapanca', 38000, 37, { arsaOran: 0.42, tarla: 1650, getiri: 4.0 }),
      d('Karasu', 21000, 35, { arsaOran: 0.36, tarla: 520, getiri: 4.4 }),
    ],
  },
];

export function findDistrict(il: string, ilce: string): District | undefined {
  return PROVINCES.find((p) => p.name === il)?.districts.find((x) => x.name === ilce);
}

export function provinceAverage(p: Province, key: 'konut' | 'arsa' | 'tarla' | 'trend'): number {
  const sum = p.districts.reduce((s, x) => s + x[key], 0);
  return sum / p.districts.length;
}

/** Ülke geneli ortalaması, tüm ilçelerin basit ortalaması. */
export function nationalAverage(key: 'konut' | 'arsa' | 'tarla' | 'trend'): number {
  const all = PROVINCES.flatMap((p) => p.districts);
  return all.reduce((s, x) => s + x[key], 0) / all.length;
}

export function allDistricts(): (District & { il: string })[] {
  return PROVINCES.flatMap((p) => p.districts.map((x) => ({ ...x, il: p.name })));
}
