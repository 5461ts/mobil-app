"""Değerim uygulama simgesini, açılış ekranı görsellerini ve mağaza görsellerini üretir.

Kullanım (depo kökünden):  python scripts/ikon-uret.py            (hepsi)
                            python scripts/ikon-uret.py acilis     (yalnızca bir bölüm)
Gerekli: pip install pillow

Logo: koyu zümrüt zeminde altın "D"; harfin içindeki beyaz ibre değerin yükseldiğini gösterir.
Belirli bir varlığa (ev, arsa, araç) bağlı değildir; yeni analiz türleri eklense de uyar.

Üretilenler:
  flutter_app/android/app/src/main/res/mipmap-*/ic_launcher*.png   (klasik + uyarlanabilir simge)
  flutter_app/android/app/src/main/res/drawable-*/acilis_*.png      (açılış ekranı)
  flutter_app/ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png  (iOS, saydamlıksız)
  flutter_app/ios/Runner/Assets.xcassets/LaunchImage.imageset/*.png (iOS açılış ekranı)
  flutter_app/assets/ikon.png, flutter_app/assets/acilis.png (+ 2.0x, 3.0x)
  flutter_app/web/favicon.png, flutter_app/web/icons/*.png
  yayin/gorseller/play-ikon-512.png, ikon-1024.png, play-tanitim-1024x500.png
"""
import json
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

KOK = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FL = os.path.join(KOK, "flutter_app")

S = 4  # kenar yumuşatma için büyük çizip küçültme katsayısı

# Açılış ekranı zemini. Değiştirirseniz şunlarda da değiştirin: lib/widgets/logo.dart (acilisZemini),
# ios/Runner/Base.lproj/LaunchScreen.storyboard (backgroundColor). Android renk dosyasını bu betik yazar.
ACILIS_ZEMIN = (7, 52, 46)
ZEMIN_DURAKLARI = [(0, (14, 92, 78)), (0.55, (6, 52, 46)), (1, (3, 26, 24))]
ALTIN = [(0, (255, 236, 170)), (0.45, (247, 190, 82)), (1, (214, 132, 40))]
ALTIN_KOYU = (214, 132, 40)
BEYAZ = (255, 255, 255)
KREM = (255, 236, 190)

YOGUNLUK = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def hex_renk(c):
    return "#%02X%02X%02X" % c


def karis(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def gradyan(W, H, duraklar, aci=60):
    """Çok duraklı doğrusal gradyan (aci derece; 0 = soldan sağa, 90 = yukarıdan aşağı)."""
    n = 96
    k = Image.new("RGB", (n, n))
    px = k.load()
    ux, uy = math.cos(math.radians(aci)), math.sin(math.radians(aci))
    lo, hi = min(0, ux) + min(0, uy), max(0, ux) + max(0, uy)
    for y in range(n):
        for x in range(n):
            t = ((x / (n - 1)) * ux + (y / (n - 1)) * uy - lo) / (hi - lo)
            for (t0, c0), (t1, c1) in zip(duraklar, duraklar[1:]):
                if t <= t1:
                    px[x, y] = karis(c0, c1, (t - t0) / max(1e-9, t1 - t0))
                    break
            else:
                px[x, y] = duraklar[-1][1]
    return k.resize((W, H), Image.BICUBIC).convert("RGBA")


def bulanik_daire(W, H, cx, cy, r, renk, guc):
    k = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(k).ellipse([cx - r, cy - r, cx + r, cy + r], fill=renk + (guc,))
    return k.filter(ImageFilter.GaussianBlur(r * 0.55))


def zemin(B, H=None):
    """Simge zemini: çapraz zümrüt gradyanı, sol üstte yumuşak ışık, sağ altta gölge.
    Hız için küçük çizilip büyütülür (yumuşak geçişte fark edilmez)."""
    H = H or B
    k = 512 / max(B, H)
    w, h = max(1, round(B * k)), max(1, round(H * k))
    z = gradyan(w, h, ZEMIN_DURAKLARI)
    s = min(w, h)
    z.alpha_composite(bulanik_daire(w, h, s * 0.22, s * 0.12, s * 0.5, (40, 200, 160), 95))
    z.alpha_composite(bulanik_daire(w, h, w - s * 0.15, h - s * 0.05, s * 0.35, (0, 0, 0), 80))
    return z.resize((B, H), Image.BICUBIC)


def isaret(B, olcek=1.0, mono=False):
    """Altın "D" + içinde ibre, B×B saydam katman. Tasarım 0..1 birimlik tuvalde; olcek merkez etrafında küçültür.
    mono=True: tek renk (beyaz) — Android tema simgesi için."""
    def P(x, y):
        return ((0.5 + (x - 0.5) * olcek) * B, (0.5 + (y - 0.5) * olcek) * B)

    def L(v):
        return v * olcek * B

    # D maskesi: solda yuvarlak köşeli gövde + sağda yarım daire yay
    x0, y0 = P(0.235, 0.22)
    x1, y1 = P(0.475, 0.78)
    r = (y1 - y0) / 2
    kal = L(0.105)
    ri = r - kal
    m = Image.new("L", (B, B), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([x0, y0, x1 + L(0.2), y1], radius=L(0.045), fill=255)
    d.rounded_rectangle([x0 + kal, y0 + kal, x1 + L(0.2), y1 - kal], radius=L(0.015), fill=0)
    d.rectangle([x1 + 1, 0, B, B], fill=0)  # sağ köşeler kesilir; o tarafı yarım daire tamamlar
    sag = Image.new("L", (B, B), 0)
    ds = ImageDraw.Draw(sag)
    ds.ellipse([x1 - r, y0, x1 + r, y1], fill=255)
    ds.ellipse([x1 - ri, y0 + kal, x1 + ri, y1 - kal], fill=0)
    ds.rectangle([0, 0, x1, B], fill=0)
    m = ImageChops.lighter(m, sag)

    katman = Image.new("RGBA", (B, B), (0, 0, 0, 0))
    if mono:
        katman.paste(Image.new("RGBA", (B, B), BEYAZ + (255,)), (0, 0), m)
    else:
        katman.paste(gradyan(B, B, ALTIN), (0, 0), m)
        # Üst kenarda ince parlaklık (metal hissi)
        parla = Image.new("L", (B, B), 0)
        ImageDraw.Draw(parla).ellipse([x0 - L(0.1), y0 - L(0.35), x1 + r, y0 + L(0.2)], fill=90)
        parla = ImageChops.multiply(parla.filter(ImageFilter.GaussianBlur(L(0.03))), m)
        beyaz = Image.new("RGBA", (B, B), BEYAZ + (0,))
        beyaz.putalpha(parla)
        katman.alpha_composite(beyaz)

    # İbre: harfin iç sol alt köşesinden sağ üste
    hx, hy = x0 + kal + L(0.075), y1 - kal - L(0.075)
    aci = math.radians(-42)
    ux, uy = math.cos(aci), math.sin(aci)
    nx, ny = -uy, ux
    tx, ty = hx + ux * L(0.33), hy + uy * L(0.33)
    g, rg, rg2 = L(0.03), L(0.048), L(0.018)
    di = ImageDraw.Draw(katman)
    di.polygon([(hx + nx * g, hy + ny * g), (tx, ty), (hx - nx * g, hy - ny * g)], fill=BEYAZ + (255,))
    di.ellipse([hx - rg, hy - rg, hx + rg, hy + rg], fill=BEYAZ + (255,))
    di.ellipse([hx - rg2, hy - rg2, hx + rg2, hy + rg2], fill=(0, 0, 0, 0) if mono else ALTIN_KOYU + (255,))
    return katman


def golge(k, B, guc=140):
    a = k.split()[3].point(lambda v: v * guc // 255)
    g = Image.new("RGBA", k.size, (0, 12, 10, 0))
    g.putalpha(a)
    g = g.filter(ImageFilter.GaussianBlur(B * 0.025))
    out = Image.new("RGBA", k.size, (0, 0, 0, 0))
    out.alpha_composite(g, (0, round(B * 0.018)))
    return out


def golgeli_isaret(B, olcek=1.0):
    k = isaret(B, olcek)
    out = golge(k, B)
    out.alpha_composite(k)
    return out


def simge_kare(boyut, yuvarlak=False, kenar_payi=0.0):
    """Tam kare (iOS / Play) ya da köşeleri yuvarlatılmış (eski Android, web) simge."""
    B = boyut * S
    z = zemin(B)
    z.alpha_composite(golgeli_isaret(B, 1 - kenar_payi))
    if yuvarlak:
        ImageDraw.Draw(z).rounded_rectangle([B * 0.004, B * 0.004, B * 0.996, B * 0.996], radius=B * 0.222,
                                            outline=(255, 255, 255, 38), width=max(1, round(B * 0.006)))
        maske = Image.new("L", (B, B), 0)
        ImageDraw.Draw(maske).rounded_rectangle([0, 0, B - 1, B - 1], radius=B * 0.225, fill=255)
        z.putalpha(maske)
    return z.resize((boyut, boyut), Image.LANCZOS)


# Uyarlanabilir simge: 108dp tuval, içerik 66dp güvenli dairede. "D"nin köşegeni ~0.79 birim → 0.72 sığar.
ON_PLAN_OLCEK = 0.72
# Açılış ekranı: 288dp tuval; Android 12+ simgeyi 192dp dairede gösterir → 0.78 sığar.
ACILIS_OLCEK = 0.78


def on_plan(boyut, mono=False, olcek=ON_PLAN_OLCEK):
    B = boyut * S
    img = isaret(B, olcek, mono=True) if mono else golgeli_isaret(B, olcek)
    return img.resize((boyut, boyut), Image.LANCZOS)


def kaydet(img, yol, rgb=False):
    os.makedirs(os.path.dirname(yol), exist_ok=True)
    if rgb:
        img = img.convert("RGB")
    img.save(yol, optimize=True)
    print("yazıldı:", os.path.relpath(yol, KOK))


def android():
    res = os.path.join(FL, "android", "app", "src", "main", "res")
    for ad, k in YOGUNLUK.items():
        klasor = os.path.join(res, f"mipmap-{ad}")
        kaydet(simge_kare(round(48 * k), yuvarlak=True), os.path.join(klasor, "ic_launcher.png"))
        kaydet(zemin(round(108 * k)), os.path.join(klasor, "ic_launcher_background.png"), rgb=True)
        kaydet(on_plan(round(108 * k)), os.path.join(klasor, "ic_launcher_foreground.png"))
        kaydet(on_plan(round(108 * k), mono=True), os.path.join(klasor, "ic_launcher_monochrome.png"))
    v26 = os.path.join(res, "mipmap-anydpi-v26")
    os.makedirs(v26, exist_ok=True)
    with open(os.path.join(v26, "ic_launcher.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
            '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
            "</adaptive-icon>\n"
        )
    with open(os.path.join(res, "values", "colors.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
            '    <!-- Açılış ekranı zemini (bkz. drawable/launch_background.xml, values-v31/styles.xml).\n'
            '         scripts/ikon-uret.py yazar; elle değiştirmeyin. -->\n'
            f'    <color name="acilis_zemin">{hex_renk(ACILIS_ZEMIN)}</color>\n</resources>\n'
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
        kaydet(simge_kare(n, yuvarlak=True), os.path.join(w, "icons", f"Icon-{n}.png"))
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
    img = zemin(W, H)
    # Sağda büyük, soluk "D"
    n = round(H * 1.25)
    buyuk = isaret(n, 1.0, mono=True)
    buyuk.putalpha(buyuk.split()[3].point(lambda v: v * 26 // 255))
    img.alpha_composite(buyuk, (round(W * 0.80 - n / 2), round(H * 0.5 - n / 2)))
    img.alpha_composite(simge_kare(300, yuvarlak=True), (130, 150))
    d = ImageDraw.Draw(img)
    d.text((130, 500), "Değerim", font=yazi_tipi(150), fill=KREM)
    d.text((136, 700), "Arsa ve tarlanızın değerini saniyeler içinde öğrenin",
           font=yazi_tipi(52, kalin=False), fill=(214, 236, 228))
    d.text((136, 780), "81 il · 973 ilçe · değer aralığı · satış senaryoları",
           font=yazi_tipi(40, kalin=False), fill=(170, 214, 200))
    kaydet(img.resize((1024, 500), Image.LANCZOS), os.path.join(g, "play-tanitim-1024x500.png"), rgb=True)


def acilis_gorseli(boyut):
    """Açılış ekranı görseli: 288 birimlik kare, saydam. Ortada logo, altında ad ve slogan.
    Logo, Android 12+ sistem açılış simgesiyle (acilis_simge) aynı yer ve boyuttadır; geçişte kayma olmaz.
    Aynı görsel iOS açılışında, Android 11 ve öncesinde ve Flutter açılış ekranında kullanılır."""
    B = boyut * S
    img = golgeli_isaret(B, ACILIS_OLCEK)
    d = ImageDraw.Draw(img)
    d.text((B / 2, B / 2 + B * 100 / 288), "Değerim", font=yazi_tipi(round(B * 30 / 288)), fill=KREM, anchor="mm")
    d.text((B / 2, B / 2 + B * 128 / 288), "Değerini bil, doğru karar ver",
           font=yazi_tipi(round(B * 12.5 / 288), kalin=False), fill=(190, 225, 214), anchor="mm")
    return img.resize((boyut, boyut), Image.LANCZOS)


def acilis():
    res = os.path.join(FL, "android", "app", "src", "main", "res")
    for ad, k in YOGUNLUK.items():
        klasor = os.path.join(res, f"drawable-{ad}")
        # Android 11 ve öncesi: ortada logo + yazı
        kaydet(acilis_gorseli(round(288 * k)), os.path.join(klasor, "acilis_logo.png"))
        # Android 12+: sistem açılış ekranı yalnızca simge gösterir (288dp tuval, 192dp daire içinde)
        kaydet(on_plan(round(288 * k), olcek=ACILIS_OLCEK), os.path.join(klasor, "acilis_simge.png"))

    klasor = os.path.join(FL, "ios", "Runner", "Assets.xcassets", "LaunchImage.imageset")
    for ek, k in (("", 1), ("@2x", 2), ("@3x", 3)):
        kaydet(acilis_gorseli(288 * k), os.path.join(klasor, f"LaunchImage{ek}.png"))

    # Flutter açılış ekranı (lib/widgets/logo.dart) — çözünürlüğe göre 1x/2x/3x
    a = os.path.join(FL, "assets")
    kaydet(acilis_gorseli(288), os.path.join(a, "acilis.png"))
    kaydet(acilis_gorseli(576), os.path.join(a, "2.0x", "acilis.png"))
    kaydet(acilis_gorseli(864), os.path.join(a, "3.0x", "acilis.png"))


if __name__ == "__main__":
    hedef = sys.argv[1:] or ["android", "ios", "web", "uygulama", "magaza", "acilis"]
    for h in hedef:
        globals()[h]()
