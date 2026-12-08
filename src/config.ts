import type { PropertyType } from './engine/valuation';

/**
 * Güncel piyasa verisinin (src/data/market.json ile aynı biçimde) yayımlandığı adres.
 * Boş bırakılırsa uygulama yalnızca paket içindeki veriyi kullanır.
 *
 * Örnek (GitHub Actions ile her ay güncellenen dosya):
 *   https://raw.githubusercontent.com/<kullanici>/<repo>/main/src/data/market.json
 */
export const MARKET_DATA_URL = '';

/**
 * Uygulamada gösterilen gayrimenkul tipleri.
 * Daire ve Müstakil / Villa şimdilik gizli. Geri açmak için:
 *   export const AKTIF_TIPLER: PropertyType[] = ['daire', 'mustakil', 'arsa', 'tarla'];
 * Formüller, form alanları ve testler olduğu gibi duruyor; yalnızca ekranda gösterilmiyorlar.
 */
export const AKTIF_TIPLER: PropertyType[] = ['arsa', 'tarla'];

/** Konut (daire / müstakil) tiplerinden biri açık mı? */
export const KONUT_AKTIF = AKTIF_TIPLER.some((t) => t === 'daire' || t === 'mustakil');
