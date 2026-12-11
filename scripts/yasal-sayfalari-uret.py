"""Gizlilik politikası, kullanım koşulları ve hesap silme web sayfalarını üretir.

Kaynak: flutter_app/assets/yasal/*.md (uygulama içinde gösterilen metinlerin aynısı)
Değerler: flutter_app/lib/config.dart → destekEposta, yayinciAdi
Çıktı:   docs/*.html  (GitHub Pages ya da herhangi bir statik barındırma)

Kullanım (depo kökünden):  python scripts/yasal-sayfalari-uret.py
GitHub'da .github/workflows/yasal-sayfalar.yml bunu otomatik çalıştırıp yayımlar.
"""
import html
import os
import re
import shutil

KOK = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
YASAL = os.path.join(KOK, "flutter_app", "assets", "yasal")
CONFIG = os.path.join(KOK, "flutter_app", "lib", "config.dart")
CIKTI = os.path.join(KOK, "docs")

SAYFALAR = [
    ("gizlilik.md", "gizlilik.html", "Gizlilik Politikası"),
    ("kullanim-kosullari.md", "kullanim-kosullari.html", "Kullanım Koşulları"),
    ("hesap-silme.md", "hesap-silme.html", "Hesap Silme"),
    ("kaynaklar.md", "kaynaklar.html", "Veri Kaynakları"),
]


def config_degeri(ad):
    with open(CONFIG, encoding="utf-8") as f:
        m = re.search(rf"const {ad}\s*=\s*'([^']*)';", f.read())
    if not m:
        raise SystemExit(f"config.dart içinde {ad} bulunamadı")
    return m.group(1)


def satir_ici(s, eposta):
    s = html.escape(s)
    s = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", s)
    if "@" in eposta:
        e = html.escape(eposta)
        s = s.replace(e, f'<a href="mailto:{e}">{e}</a>')
    return s


def md_html(md, eposta):
    out, paragraf, liste = [], [], []

    def bitir():
        if paragraf:
            out.append(f"<p>{satir_ici(' '.join(paragraf), eposta)}</p>")
            paragraf.clear()
        if liste:
            out.append("<ul>" + "".join(f"<li>{satir_ici(x, eposta)}</li>" for x in liste) + "</ul>")
            liste.clear()

    for ham in md.splitlines():
        s = ham.rstrip()
        if not s.strip():
            bitir()
        elif s.startswith("# "):
            bitir()
            out.append(f"<h1>{satir_ici(s[2:], eposta)}</h1>")
        elif s.startswith("## "):
            bitir()
            out.append(f"<h2>{satir_ici(s[3:], eposta)}</h2>")
        elif s.startswith("- "):
            if paragraf:
                out.append(f"<p>{satir_ici(' '.join(paragraf), eposta)}</p>")
                paragraf.clear()
            liste.append(s[2:])
        else:
            if liste:
                bitir()
            paragraf.append(s.strip())
    bitir()
    return "\n".join(out)


CSS = """
:root{--yesil:#0E7C66;--koyu:#095C4C;--metin:#0F1B2D;--soluk:#64748B;--zemin:#F3F6F9;--kenar:#E2E8F0}
*{box-sizing:border-box}
body{margin:0;font:16px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif;
  color:var(--metin);background:var(--zemin)}
header{background:var(--yesil);color:#fff}
header .ic{max-width:760px;margin:0 auto;padding:14px 20px;display:flex;align-items:center;gap:12px}
header img{width:36px;height:36px;border-radius:9px}
header a{color:#fff;text-decoration:none;font-weight:800;font-size:18px}
nav{max-width:760px;margin:0 auto;padding:10px 20px 0;display:flex;flex-wrap:wrap;gap:6px 16px}
nav a{color:var(--koyu);font-size:14px;font-weight:600;text-decoration:none}
nav a[aria-current]{text-decoration:underline}
main{max-width:760px;margin:16px auto 40px;padding:28px 24px;background:#fff;border-radius:18px;
  box-shadow:0 4px 12px rgba(15,23,42,.06)}
h1{font-size:26px;line-height:1.25;margin:0 0 12px}
h2{font-size:18px;margin:28px 0 8px}
ul{padding-left:22px}
li{margin:4px 0}
a{color:var(--yesil)}
footer{max-width:760px;margin:0 auto 32px;padding:0 20px;color:var(--soluk);font-size:13px}
.buyuk{font-size:18px;color:var(--soluk)}
"""


def sayfa(baslik, govde, aktif, yayinci):
    nav = "".join(
        f'<a href="{h}"{" aria-current=page" if h == aktif else ""}>{html.escape(t)}</a>'
        for _, h, t in SAYFALAR
    )
    return f"""<!doctype html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(baslik)} · Değerim</title>
<link rel="icon" href="ikon.png">
<style>{CSS}</style>
</head>
<body>
<header><div class="ic"><img src="ikon.png" alt=""><a href="index.html">Değerim</a></div></header>
<nav>{nav}</nav>
<main>
{govde}
</main>
<footer>© {html.escape(yayinci)} · Değerim — arsa ve tarla değer analizi</footer>
</body>
</html>
"""


def main():
    eposta = config_degeri("destekEposta")
    yayinci = config_degeri("yayinciAdi")
    os.makedirs(CIKTI, exist_ok=True)
    shutil.copyfile(os.path.join(KOK, "flutter_app", "assets", "ikon.png"), os.path.join(CIKTI, "ikon.png"))
    # GitHub Pages'in Jekyll işlemesini kapat (dosyalar olduğu gibi yayımlansın)
    open(os.path.join(CIKTI, ".nojekyll"), "w").close()

    for kaynak, hedef, baslik in SAYFALAR:
        with open(os.path.join(YASAL, kaynak), encoding="utf-8") as f:
            md = f.read().replace("{{EPOSTA}}", eposta).replace("{{YAYINCI}}", yayinci)
        if "{{" in md:
            raise SystemExit(f"{kaynak}: doldurulmamış yer tutucu var")
        with open(os.path.join(CIKTI, hedef), "w", encoding="utf-8") as f:
            f.write(sayfa(baslik, md_html(md, eposta), hedef, yayinci))
        print("yazıldı: docs/" + hedef)

    giris = f"""<h1>Değerim</h1>
<p class="buyuk">Arsa ve tarlanızın tahmini piyasa değerini saniyeler içinde öğrenin.</p>
<p>Değerim; 81 il ve 973 ilçe için bölge m² fiyatlarından tahmini değer, değer aralığı, satış senaryoları
ve yatırım skoru hesaplar. Fiyatlar, mevcut olduğunda TCMB Konut Fiyat Endeksi ve gerçek emsal kayıtlarıyla
güncellenir. Ücretsiz bir hesapla giriş yapılır; raporlarınız hesabınızda saklanır ve cihazlarınız arasında eşitlenir.</p>
<h2>Yasal bilgiler</h2>
<ul>{"".join(f'<li><a href="{h}">{html.escape(t)}</a></li>' for _, h, t in SAYFALAR)}</ul>
<h2>Destek</h2>
<p>{satir_ici(eposta, eposta)}</p>
<p style="color:var(--soluk);font-size:14px">Sonuçlar bilgilendirme amaçlıdır; SPK lisanslı değerleme raporu yerine geçmez.</p>"""
    with open(os.path.join(CIKTI, "index.html"), "w", encoding="utf-8") as f:
        f.write(sayfa("Arsa ve tarla değer analizi", giris, "index.html", yayinci))
    print("yazıldı: docs/index.html")

    # Yönetici paneli: Supabase adresi ve publishable anahtar GitHub Variables'tan (ortam değişkeni) gelir.
    url = os.environ.get("SUPABASE_URL", "").strip()
    anahtar = os.environ.get("SUPABASE_KEY", "").strip()
    if url and anahtar:
        if not anahtar.startswith("sb_publishable_"):
            raise SystemExit("SUPABASE_KEY 'sb_publishable_' ile başlamalı; gizli (secret/service_role) anahtar asla sayfaya konmaz")
        with open(os.path.join(KOK, "yonetim", "index.html"), encoding="utf-8") as f:
            panel = f.read().replace("__SUPABASE_URL__", url).replace("__SUPABASE_KEY__", anahtar)
        os.makedirs(os.path.join(CIKTI, "yonetim"), exist_ok=True)
        with open(os.path.join(CIKTI, "yonetim", "index.html"), "w", encoding="utf-8") as f:
            f.write(panel)
        print("yazıldı: docs/yonetim/index.html")
    else:
        print("Yönetici paneli atlandı: SUPABASE_URL / SUPABASE_KEY tanımlı değil")
    if "@" not in eposta:
        print("UYARI: flutter_app/lib/config.dart → destekEposta henüz doldurulmamış:", eposta)


if __name__ == "__main__":
    main()
