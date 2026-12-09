"""Değerim uygulama simgesini ve mağaza görsellerini üretir.

Kullanım (depo kökünden):  python scripts/ikon-uret.py
Gerekli: pip install pillow

Üretilenler:
  flutter_app/android/app/src/main/res/mipmap-*/ic_launcher*.png   (klasik + uyarlanabilir simge)
  flutter_app/ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png  (iOS, saydamlıksız)
  flutter_app/web/favicon.png, flutter_app/web/icons/*.png
  yayin/gorseller/play-ikon-512.png, yayin/gorseller/play-tanitim-1024x500.png
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

KOK = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FL = os.path.join(KOK, "flutter_app")

YESIL_UST = (18, 149, 123)
YESIL_ALT = (9, 92, 76)
YESIL = (14, 124, 102)
BEYAZ = (255, 255, 255)
TURUNCU = (242, 163, 58)

S = 4  # kenar yumuşatma için büyük çizip küçültme katsayısı


def gradyan(w, h, ust=YESIL_UST, alt=YESIL_ALT):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        c = tuple(round(ust[i] + (alt[i] - ust[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = c
    return img


def ev_ciz(d, cx, cy, olcek, govde=BEYAZ, cubuk=YESIL, vurgu=TURUNCU, delik=False):
    """(cx, cy) merkezli ev + yükselen çubuklar. olcek=1 → 1024'lük simgedeki boyut."""
    def p(x, y):
        return (cx + (x - 512) * olcek, cy + (y - 512) * olcek)

    cati = [p(512, 200), p(830, 482), p(742, 482), p(742, 812), p(282, 812), p(282, 482), p(194, 482)]
    d.polygon(cati, fill=govde)

    taban = 752
    gen, ara = 76, 38
    boylar = [110, 185, 265]
    bas = 512 - (3 * gen + 2 * ara) / 2
    for k, b in enumerate(boylar):
        x0 = bas + k * (gen + ara)
        renk = vurgu if k == 2 else cubuk
        if delik:
            renk = (0, 0, 0, 0)
        d.rounded_rectangle([p(x0, taban - b), p(x0 + gen, taban)], radius=14 * olcek, fill=renk)


def simge_kare(boyut, yuvarlak=False, kenar_payi=0.0):
    """Tam kare (iOS / Play) ya da köşeleri yuvarlatılmış (eski Android) simge."""
    B = boyut * S
    zemin = gradyan(B, B).convert("RGBA")
    d = ImageDraw.Draw(zemin)
    ev_ciz(d, B / 2, B / 2 + B * 0.01, B / 1024 * (1 - kenar_payi))
    if yuvarlak:
        maske = Image.new("L", (B, B), 0)
        ImageDraw.Draw(maske).rounded_rectangle([0, 0, B - 1, B - 1], radius=B * 0.22, fill=255)
        zemin.putalpha(maske)
    return zemin.resize((boyut, boyut), Image.LANCZOS)


def on_plan(boyut, mono=False):
    """Uyarlanabilir simge ön planı: 108dp tuval, içerik 66dp güvenli alanda."""
    B = boyut * S
    img = Image.new("RGBA", (B, B), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    olcek = B / 1024 * 0.62
    if mono:
        ev_ciz(d, B / 2, B / 2, olcek, govde=BEYAZ, delik=True)
    else:
        ev_ciz(d, B / 2, B / 2, olcek)
    return img.resize((boyut, boyut), Image.LANCZOS)


def kaydet(img, yol, rgb=False):
    os.makedirs(os.path.dirname(yol), exist_ok=True)
    if rgb:
        img = img.convert("RGB")
    img.save(yol, optimize=True)
    print("yazıldı:", os.path.relpath(yol, KOK))


def android():
    res = os.path.join(FL, "android", "app", "src", "main", "res")
    yogunluk = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for ad, k in yogunluk.items():
        klasor = os.path.join(res, f"mipmap-{ad}")
        kaydet(simge_kare(round(48 * k), yuvarlak=True, kenar_payi=0.08), os.path.join(klasor, "ic_launcher.png"))
        kaydet(on_plan(round(108 * k)), os.path.join(klasor, "ic_launcher_foreground.png"))
        kaydet(on_plan(round(108 * k), mono=True), os.path.join(klasor, "ic_launcher_monochrome.png"))
    v26 = os.path.join(res, "mipmap-anydpi-v26")
    os.makedirs(v26, exist_ok=True)
    with open(os.path.join(v26, "ic_launcher.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background"/>\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
            '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
            "</adaptive-icon>\n"
        )
    values = os.path.join(res, "values")
    with open(os.path.join(values, "colors.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
            '    <color name="ic_launcher_background">#0E7C66</color>\n</resources>\n'
        )


def ios():
    klasor = os.path.join(FL, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    with open(os.path.join(klasor, "Contents.json"), encoding="utf-8") as f:
        icerik = json.load(f)
    yapildi = set()
    for im in icerik["images"]:
        ad = im.get("filename")
        if not ad or ad in yapildi:
            continue
        boyut = round(float(im["size"].split("x")[0]) * int(im["scale"].rstrip("x")))
        # App Store saydam simgeyi reddeder → RGB
        kaydet(simge_kare(boyut), os.path.join(klasor, ad), rgb=True)
        yapildi.add(ad)


def web():
    w = os.path.join(FL, "web")
    kaydet(simge_kare(32, yuvarlak=True), os.path.join(w, "favicon.png"))
    for n in (192, 512):
        kaydet(simge_kare(n, yuvarlak=True, kenar_payi=0.05), os.path.join(w, "icons", f"Icon-{n}.png"))
        kaydet(simge_kare(n, kenar_payi=0.18), os.path.join(w, "icons", f"Icon-maskable-{n}.png"))


def uygulama():
    # "Hakkında" ekranında gösterilen simge (köşeleri uygulama içinde yuvarlatılır)
    kaydet(simge_kare(192), os.path.join(FL, "assets", "ikon.png"), rgb=True)


def yazi_tipi(boyut, kalin=True):
    adaylar = (
        ["C:/Windows/Fonts/segoeuib.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
         "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]
        if kalin
        else ["C:/Windows/Fonts/segoeui.ttf", "/System/Library/Fonts/Supplemental/Arial.ttf",
              "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"]
    )
    for a in adaylar:
        if os.path.exists(a):
            return ImageFont.truetype(a, boyut)
    return ImageFont.load_default()


def magaza():
    g = os.path.join(KOK, "yayin", "gorseller")
    # Google Play yüksek çözünürlüklü simge: 512x512, Play köşeleri kendisi yuvarlar
    kaydet(simge_kare(512), os.path.join(g, "play-ikon-512.png"))
    # App Store / genel 1024 simge
    kaydet(simge_kare(1024), os.path.join(g, "ikon-1024.png"), rgb=True)

    # Google Play tanıtım görseli: 1024x500, saydamlıksız
    W, H = 1024 * 2, 500 * 2
    img = gradyan(W, H, (16, 140, 115), (8, 78, 64))
    d = ImageDraw.Draw(img)
    # Sağda büyük, soluk ev
    katman = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ev_ciz(ImageDraw.Draw(katman), W * 0.80, H * 0.56, 1.15, govde=(255, 255, 255, 40),
           cubuk=(255, 255, 255, 0), vurgu=(255, 255, 255, 0))
    img = Image.alpha_composite(img.convert("RGBA"), katman)
    d = ImageDraw.Draw(img)
    simge = simge_kare(300, yuvarlak=True)
    img.alpha_composite(simge.resize((300, 300), Image.LANCZOS), (130, 170))
    d.text((130, 520), "Değerim", font=yazi_tipi(150), fill=BEYAZ)
    d.text((136, 710), "Arsa ve tarlanızın değerini saniyeler içinde öğrenin",
           font=yazi_tipi(52, kalin=False), fill=(221, 245, 238))
    d.text((136, 790), "81 il · 973 ilçe · değer aralığı · satış senaryoları",
           font=yazi_tipi(40, kalin=False), fill=(201, 242, 230))
    kaydet(img.resize((1024, 500), Image.LANCZOS), os.path.join(g, "play-tanitim-1024x500.png"), rgb=True)


if __name__ == "__main__":
    hedef = sys.argv[1:] or ["android", "ios", "web", "uygulama", "magaza"]
    for h in hedef:
        globals()[h]()
