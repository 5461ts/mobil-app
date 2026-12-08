String _groups(String digits) =>
    digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

/// Binlik ayraçlı sayı: 1.234.567 / 12,5
String sayi(num n, [int basamak = 0]) {
  final neg = n < 0;
  final parts = n.abs().toStringAsFixed(basamak).split('.');
  final s = _groups(parts[0]) + (parts.length > 1 ? ',${parts[1]}' : '');
  return neg ? '-$s' : s;
}

/// 1.234.567 ₺
String tl(num n) => '${sayi(n.round())} ₺';

/// 12,4 Mn ₺ / 850 B ₺
String tlKisa(num n) {
  final a = n.abs();
  if (a >= 1e9) return '${sayi(n / 1e9, 2)} Mr ₺';
  if (a >= 1e6) return '${sayi(n / 1e6, a >= 1e8 ? 0 : 1)} Mn ₺';
  if (a >= 1e3) return '${(n / 1e3).round()} B ₺';
  return tl(n);
}

/// Çarpanı yüzde farka çevirir: 1.08 → +%8
String yuzde(double mult) {
  final p = (mult - 1) * 100;
  final sign = p > 0 ? '+' : (p < 0 ? '−' : '');
  // 8.000000000000007 gibi kayan nokta artıklarını temizle
  final abs = (p.abs() * 10).round() / 10;
  final basamak = abs < 10 && abs % 1 != 0 ? 1 : 0;
  return '$sign%${sayi(abs, basamak)}';
}

String tarih(DateTime d) {
  String p(int x) => x.toString().padLeft(2, '0');
  return '${p(d.day)}.${p(d.month)}.${d.year} ${p(d.hour)}:${p(d.minute)}';
}

/// m² → dönüm
String donum(num m2) => sayi(m2 / 1000, m2 % 1000 == 0 ? 0 : 1);

/// "12" → 2012 tarzı kısa yıl etiketi: '21
String kisaYil(int yil) => "'${yil.toString().substring(2)}";
