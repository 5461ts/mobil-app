import AsyncStorage from '@react-native-async-storage/async-storage';
import { MARKET_DATA_URL } from '../config';
import { getMarket, isValidMarket, MarketData, setMarket } from '../data/locations';

const CACHE_KEY = 'degerim:market:v1';

function newer(a: MarketData, b: MarketData): boolean {
  return a.olusturulma > b.olusturulma;
}

/**
 * 1) Önbellekteki veri paket içindekinden yeniyse onu kullanır.
 * 2) MARKET_DATA_URL tanımlıysa güncel veriyi indirir, doğrular ve önbelleğe alır.
 * Hata durumunda sessizce paket içi veriyle devam eder.
 */
export async function refreshMarketData(): Promise<'guncellendi' | 'ayni' | 'hata'> {
  try {
    const cached = await AsyncStorage.getItem(CACHE_KEY);
    if (cached) {
      const m = JSON.parse(cached);
      if (isValidMarket(m) && newer(m, getMarket())) setMarket(m);
    }
  } catch {
    // bozuk önbellek yok sayılır
  }

  if (!MARKET_DATA_URL) return 'ayni';
  try {
    const ctrl = new AbortController();
    const t = setTimeout(() => ctrl.abort(), 10000);
    const res = await fetch(MARKET_DATA_URL, { signal: ctrl.signal });
    clearTimeout(t);
    if (!res.ok) return 'hata';
    const m = await res.json();
    if (!isValidMarket(m)) return 'hata';
    if (!newer(m, getMarket())) return 'ayni';
    setMarket(m);
    await AsyncStorage.setItem(CACHE_KEY, JSON.stringify(m));
    return 'guncellendi';
  } catch {
    return 'hata';
  }
}
