/** Binlik ayraçlı TL biçimi: 1.234.567 ₺ */
export function tl(n: number): string {
  const s = Math.round(n)
    .toString()
    .replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  return `${s} ₺`;
}

/** Kısa TL biçimi: 12,4 Mn ₺ / 850 B ₺ */
export function tlKisa(n: number): string {
  const abs = Math.abs(n);
  if (abs >= 1e9) return `${(n / 1e9).toFixed(2).replace('.', ',')} Mr ₺`;
  if (abs >= 1e6) return `${(n / 1e6).toFixed(abs >= 1e8 ? 0 : 1).replace('.', ',')} Mn ₺`;
  if (abs >= 1e3) return `${Math.round(n / 1e3)} B ₺`;
  return tl(n);
}

export function sayi(n: number, basamak = 0): string {
  const [a, b] = n.toFixed(basamak).split('.');
  const s = a.replace(/\B(?=(\d{3})+(?!\d))/g, '.');
  return b ? `${s},${b}` : s;
}

export function yuzde(mult: number): string {
  const p = (mult - 1) * 100;
  const sign = p > 0 ? '+' : p < 0 ? '−' : '';
  // 8.000000000000007 gibi kayan nokta artıklarını temizle
  const abs = Math.round(Math.abs(p) * 10) / 10;
  return `${sign}%${sayi(abs, abs < 10 && abs % 1 !== 0 ? 1 : 0)}`;
}

export function tarih(ts: number): string {
  const d = new Date(ts);
  const p = (x: number) => x.toString().padStart(2, '0');
  return `${p(d.getDate())}.${p(d.getMonth() + 1)}.${d.getFullYear()} ${p(d.getHours())}:${p(d.getMinutes())}`;
}

/** m² → dönüm (1 dönüm = 1000 m²) */
export function donum(m2: number): string {
  return sayi(m2 / 1000, m2 % 1000 === 0 ? 0 : 1);
}
