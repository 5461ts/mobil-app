#!/usr/bin/env node
/**
 * data/fiyatlar.csv'yi Türkiye'nin 81 il ve 973 ilçesini kapsayacak şekilde tamamlar.
 *
 *   node scripts/ornek-fiyat-uret.mjs && node scripts/update-market-data.mjs --offline
 *
 * - data/il-ilce.json resmi il/ilçe listesidir.
 * - CSV'de zaten bulunan satırlara (gerçek veya elle girilmiş) DOKUNULMAZ.
 * - Eksik ilçeler için il merkezi referans fiyatı × ilçe çarpanı ile ÖRNEK TAHMİN üretilir
 *   (kaynak = "ornek-tahmin"). Gerçek veri geldikçe ilgili satırları CSV'de güncelleyin;
 *   script tekrar çalıştırıldığında sizin satırlarınız korunur.
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const CSV_PATH = path.join(ROOT, 'data/fiyatlar.csv');
const LIST = JSON.parse(fs.readFileSync(path.join(ROOT, 'data/il-ilce.json'), 'utf8')).iller;
const VERI_TARIHI = '2026-11';

// İl merkezi konut m² referansı (₺, örnek tahmin). CSV'de il merkezi zaten varsa o kullanılır.
const IL_MERKEZ = {
  Adana: 15500, Adıyaman: 11000, Afyonkarahisar: 15000, Ağrı: 9500, Aksaray: 13000, Amasya: 13500,
  Ankara: 26000, Antalya: 46000, Ardahan: 9500, Artvin: 14000, Aydın: 24000, Balıkesir: 22000,
  Bartın: 15000, Batman: 11500, Bayburt: 10500, Bilecik: 15000, Bingöl: 10500, Bitlis: 9500,
  Bolu: 22000, Burdur: 15000, Bursa: 24000, Çanakkale: 28000, Çankırı: 12000, Çorum: 13000,
  Denizli: 21000, Diyarbakır: 14000, Düzce: 20000, Edirne: 22000, Elazığ: 13500, Erzincan: 14000,
  Erzurum: 15000, Eskişehir: 24000, Gaziantep: 17000, Giresun: 16000, Gümüşhane: 11000, Hakkari: 9500,
  Hatay: 15000, Iğdır: 10500, Isparta: 16000, İstanbul: 45000, İzmir: 32000, Kahramanmaraş: 13000,
  Karabük: 13000, Karaman: 13000, Kars: 11000, Kastamonu: 13000, Kayseri: 19000, Kilis: 10000,
  Kırıkkale: 13000, Kırklareli: 20000, Kırşehir: 12000, Kocaeli: 28000, Konya: 20500, Kütahya: 14000,
  Malatya: 14000, Manisa: 18000, Mardin: 12500, Mersin: 22000, Muğla: 34000, Muş: 9500,
  Nevşehir: 14000, Niğde: 11500, Ordu: 18000, Osmaniye: 12000, Rize: 19000, Sakarya: 22500,
  Samsun: 19000, Siirt: 10000, Sinop: 17000, Sivas: 14000, Şanlıurfa: 12000, Şırnak: 10000,
  Tekirdağ: 22000, Tokat: 12000, Trabzon: 25500, Tunceli: 11000, Uşak: 15000, Van: 13000,
  Yalova: 30000, Yozgat: 11000, Zonguldak: 15000,
};

// Büyükşehirlerde merkez sayılan ilçeler (diğer illerde "Merkez" ilçesi)
const MERKEZ_ILCELER = {
  Aydın: ['Efeler'], Balıkesir: ['Karesi', 'Altıeylül'], Denizli: ['Pamukkale', 'Merkezefendi'],
  Diyarbakır: ['Kayapınar', 'Yenişehir'], Erzurum: ['Yakutiye', 'Palandöken'], Hatay: ['Antakya'],
  Kahramanmaraş: ['Dulkadiroğlu', 'Onikişubat'], Kayseri: ['Melikgazi'], Malatya: ['Battalgazi', 'Yeşilyurt'],
  Manisa: ['Yunusemre', 'Şehzadeler'], Mardin: ['Artuklu'], Mersin: ['Yenişehir'], Ordu: ['Altınordu'],
  Şanlıurfa: ['Haliliye'], Van: ['İpekyolu'],
};

// Tam değer (₺/m²) verilen ilçeler — büyük şehirlerin ilçe farkları çarpanla ifade edilemeyecek kadar büyük
const KONUT = {
  İstanbul: {
    Adalar: 90000, Arnavutköy: 30000, Avcılar: 35000, Bağcılar: 31000, Bahçelievler: 42000, Bakırköy: 95000,
    Bayrampaşa: 40000, Beykoz: 75000, Beyoğlu: 60000, Büyükçekmece: 40000, Çekmeköy: 45000, Esenler: 28000,
    Eyüpsultan: 50000, Fatih: 55000, Gaziosmanpaşa: 32000, Güngören: 36000, Kağıthane: 50000, Kartal: 55000,
    Küçükçekmece: 40000, Maltepe: 58000, Sancaktepe: 40000, Sultanbeyli: 28000, Sultangazi: 30000,
    Şişli: 85000, Tuzla: 45000, Ümraniye: 50000, Zeytinburnu: 50000,
  },
  Ankara: {
    Akyurt: 18000, Altındağ: 20000, Ayaş: 12000, Bala: 11000, Beypazarı: 14000, Çamlıdere: 10000,
    Çubuk: 17000, Elmadağ: 15000, Evren: 9000, Güdül: 10000, Haymana: 10000, Kahramankazan: 18000,
    Kalecik: 10000, Kızılcahamam: 13000, Nallıhan: 11000, Pursaklar: 22000, Sincan: 22000, Şereflikoçhisar: 10000,
  },
  İzmir: {
    Aliağa: 25000, Balçova: 45000, Bayındır: 15000, Bayraklı: 42000, Bergama: 18000, Beydağ: 11000,
    Çiğli: 35000, Dikili: 30000, Foça: 50000, Gaziemir: 35000, Güzelbahçe: 65000, Karabağlar: 30000,
    Karaburun: 55000, Kemalpaşa: 20000, Kınık: 12000, Kiraz: 11000, Menderes: 30000, Narlıdere: 45000,
    Ödemiş: 16000, Seferihisar: 45000, Selçuk: 30000, Tire: 15000,
  },
  Antalya: {
    Aksu: 32000, Döşemealtı: 35000, Kemer: 55000, Kumluca: 25000, Finike: 26000, Demre: 24000,
    Gazipaşa: 30000, Gündoğmuş: 14000, Akseki: 13000, İbradı: 12000, Elmalı: 15000, Korkuteli: 15000,
  },
  Muğla: {
    Dalaman: 35000, Köyceğiz: 38000, Ortaca: 40000, Ula: 35000, Yatağan: 18000, Kavaklıdere: 15000,
    Seydikemer: 22000,
  },
  Bursa: {
    Gemlik: 26000, Gürsu: 20000, Kestel: 20000, Orhangazi: 20000, Mustafakemalpaşa: 14000, Yenişehir: 15000,
    İznik: 18000, Orhaneli: 10000, Keles: 9000, Büyükorhan: 9000, Harmancık: 9000,
  },
  Kocaeli: { Darıca: 27000, Çayırova: 25000, Dilovası: 20000, Derince: 24000, Gölcük: 22000, Karamürsel: 20000, Körfez: 23000 },
  Tekirdağ: { Kapaklı: 18000, Ergene: 16000, Hayrabolu: 12000, Marmaraereğlisi: 25000, Muratlı: 13000 },
};

// İl merkezine göre çarpan (turistik, kıyı veya büyük ilçeler). Listede olmayan ilçeler: 0,6
const CARPAN = {
  Adana: { Kozan: 0.75 },
  Aydın: { Kuşadası: 1.6, Didim: 1.2, Söke: 0.75, Nazilli: 0.75 },
  Balıkesir: { Ayvalık: 1.5, Edremit: 1.25, Burhaniye: 1.1, Erdek: 1.0, Marmara: 0.9, Bandırma: 1.0, Gömeç: 1.0, Gönen: 0.7 },
  Bartın: { Amasra: 1.3 },
  Çanakkale: { Bozcaada: 2.2, Gökçeada: 1.0, Ayvacık: 1.1, Eceabat: 0.9, Gelibolu: 0.85, Biga: 0.75, Lapseki: 0.8 },
  Denizli: { Çivril: 0.65, Sarayköy: 0.7 },
  Diyarbakır: { Bağlar: 0.85, Sur: 0.75, Ergani: 0.7 },
  Düzce: { Akçakoca: 1.0 },
  Edirne: { Keşan: 0.85, Enez: 0.9 },
  Erzurum: { Aziziye: 0.8 },
  Gaziantep: { Oğuzeli: 0.65 },
  Giresun: { Bulancak: 0.85 },
  Hatay: { İskenderun: 1.05, Defne: 0.95, Arsuz: 0.9, Dörtyol: 0.8, Payas: 0.75, Samandağ: 0.75, Reyhanlı: 0.7 },
  Kahramanmaraş: { Elbistan: 0.75, Türkoğlu: 0.65 },
  Karabük: { Safranbolu: 1.0 },
  Kayseri: { Talas: 1.1, Kocasinan: 0.95, İncesu: 0.65 },
  Kırklareli: { Lüleburgaz: 1.0, Babaeski: 0.75, Vize: 0.7, Demirköy: 0.75 },
  Kocaeli: {},
  Manisa: { Akhisar: 0.8, Turgutlu: 0.8, Salihli: 0.8, Soma: 0.7 },
  Mardin: { Kızıltepe: 0.8, Midyat: 0.8 },
  Mersin: { Mezitli: 1.05, Toroslar: 0.7, Akdeniz: 0.7, Erdemli: 0.9, Silifke: 0.85, Tarsus: 0.7, Anamur: 0.8, Bozyazı: 0.8 },
  Nevşehir: { Ürgüp: 1.2, Avanos: 0.9 },
  Ordu: { Ünye: 0.95, Fatsa: 0.95, Perşembe: 0.85 },
  Osmaniye: { Kadirli: 0.75 },
  Rize: { Ardeşen: 0.8, Çayeli: 0.85, Pazar: 0.85 },
  Sakarya: { Arifiye: 0.9, Erenler: 0.95, Hendek: 0.8, Akyazı: 0.75, Geyve: 0.7, Kocaali: 0.8 },
  Samsun: { Canik: 0.9, Tekkeköy: 0.8, Çarşamba: 0.75, Terme: 0.7 },
  Sinop: { Gerze: 0.8 },
  Şanlıurfa: { Karaköprü: 1.1, Eyyübiye: 0.85, Siverek: 0.65, Viranşehir: 0.65 },
  Trabzon: { Arsin: 0.85, Of: 0.7 },
  Van: { Edremit: 0.95, Tuşba: 0.95, Erciş: 0.7 },
  Yalova: { Çınarcık: 1.0, Armutlu: 1.0, Termal: 0.9, Altınova: 0.75, Çiftlikköy: 0.9 },
  Zonguldak: { Ereğli: 1.0, Çaycuma: 0.7 },
};

// Verimli/kıyı tarım bölgeleri: tarla fiyatı daha yüksek
const VERIMLI = new Set(['Adana', 'Antalya', 'Aydın', 'Balıkesir', 'Bursa', 'Çanakkale', 'Denizli', 'Hatay', 'İzmir',
  'Manisa', 'Mersin', 'Muğla', 'Sakarya', 'Samsun', 'Tekirdağ', 'Yalova', 'Ordu', 'Giresun', 'Rize', 'Trabzon', 'Düzce']);
const DOGU = new Set(['Ağrı', 'Ardahan', 'Batman', 'Bayburt', 'Bingöl', 'Bitlis', 'Diyarbakır', 'Erzurum', 'Hakkari',
  'Iğdır', 'Kars', 'Mardin', 'Muş', 'Siirt', 'Şanlıurfa', 'Şırnak', 'Tunceli', 'Van', 'Adıyaman', 'Kilis', 'Erzincan']);

// Tekrarlanabilir küçük oynama (aynı ilçe her çalıştırmada aynı değeri alır)
function jitter(s, amp) {
  let h = 2166136261;
  for (const ch of s) h = Math.imul(h ^ ch.codePointAt(0), 16777619) >>> 0;
  return ((h % 1000) / 1000 - 0.5) * 2 * amp;
}
const yuvarla = (n, adim) => Math.round(n / adim) * adim;
const trSort = (a, b) => a.localeCompare(b, 'tr');

// ---- Mevcut CSV ----
const text = fs.readFileSync(CSV_PATH, 'utf8').replace(/^﻿/, '');
const [header, ...lines] = text.split(/\r?\n/).filter((l) => l.trim());
const cols = header.split(',');
const existing = new Map();
for (const l of lines) {
  const cells = l.split(',');
  const row = Object.fromEntries(cols.map((c, i) => [c, cells[i] ?? '']));
  existing.set(`${row.il}|${row.ilce}`, row);
}

const rows = [];
let eklenen = 0;
const iller = Object.values(LIST).sort((a, b) => trSort(a.ad, b.ad));
for (const { ad: il, ilceler } of iller) {
  const merkezler = new Set(MERKEZ_ILCELER[il] ?? ['Merkez']);
  const base = IL_MERKEZ[il];
  if (!base) throw new Error(`${il} için IL_MERKEZ yok`);
  const ilTrend = 31 + jitter(il, 3) + (DOGU.has(il) ? -2 : 0);
  const ilKira = DOGU.has(il) ? 6.4 : base >= 25000 ? 4.8 : 5.6;

  for (const ilce of [...ilceler].sort(trSort)) {
    const key = `${il}|${ilce}`;
    if (existing.has(key)) {
      rows.push(existing.get(key));
      continue;
    }
    const merkez = merkezler.has(ilce);
    const carpan = merkez ? 1 : (CARPAN[il]?.[ilce] ?? 0.6);
    const konut = yuvarla(KONUT[il]?.[ilce] ?? base * carpan * (1 + jitter(key, 0.04)), 500);
    const kirsal = !merkez && konut / base < 0.8;
    const arsa = yuvarla(konut * (kirsal ? 0.3 : 0.42), 50);
    const tarlaOran = (kirsal ? 0.016 : 0.03) * (VERIMLI.has(il) ? 1.4 : 1) * (DOGU.has(il) ? 0.8 : 1);
    const tarla = yuvarla(Math.max(60, konut * tarlaOran), 5);
    rows.push({
      il,
      ilce,
      konut_m2: konut,
      arsa_m2: arsa,
      tarla_m2: tarla,
      kira_getirisi: (ilKira + (kirsal ? 0.3 : 0) + jitter(key + 'k', 0.3)).toFixed(1),
      yillik_degisim: Math.round(ilTrend + jitter(key + 't', 2)),
      veri_tarihi: VERI_TARIHI,
      kaynak: 'ornek-tahmin',
    });
    eklenen++;
  }
}

// Listede olmayan eski satırlar (ör. elle eklenmiş yeni ilçe) korunur
const yeniKeys = new Set(rows.map((r) => `${r.il}|${r.ilce}`));
for (const [k, r] of existing) if (!yeniKeys.has(k)) rows.push(r);

const out = [cols.join(','), ...rows.map((r) => cols.map((c) => r[c]).join(','))].join('\n') + '\n';
fs.writeFileSync(CSV_PATH, out);
console.log(`✓ ${rows.length} ilçe (${new Set(rows.map((r) => r.il)).size} il), ${eklenen} yeni satır eklendi → data/fiyatlar.csv`);
