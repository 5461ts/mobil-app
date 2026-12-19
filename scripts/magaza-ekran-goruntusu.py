"""Telefondan aldığınız ekran görüntülerini mağazaların istediği ölçülere getirir.

Google Play en-boy oranı 2:1'den uzun görüntüleri kabul etmez (çoğu telefon 20:9'dur); App Store ise
belirli piksel ölçüleri ister. Bu script her görüntüyü marka renginde bir zemine, üstte bir başlıkla yerleştirir.

Kullanım (depo kökünden):
  python scripts/magaza-ekran-goruntusu.py KLASÖR
KLASÖR içindeki .png/.jpg dosyaları ada göre sıralanır. İsteğe bağlı KLASÖR/basliklar.txt dosyasının her satırı
sıradaki görüntünün başlığı olur. Çıktı: KLASÖR/magaza/{play,apple-6.9,apple-6.5}-N.png
Gerekli: pip install pillow
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

OLCULER = {
    "play": (1080, 1920),        # Google Play telefon (16:9)
    "apple-6.9": (1320, 2868),   # iPhone 6.9" (App Store'un istediği ana boyut)
    "apple-6.5": (1284, 2778),   # iPhone 6.5"
}
UST, ALT = (18, 149, 123), (9, 92, 76)


def yazi_tipi(boyut):
    for a in ["C:/Windows/Fonts/segoeuib.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
              "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]:
        if os.path.exists(a):
            return ImageFont.truetype(a, boyut)
    return ImageFont.load_default()


def zemin(w, h):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / (h - 1)
        d.line([(0, y), (w, y)], fill=tuple(round(UST[i] + (ALT[i] - UST[i]) * t) for i in range(3)))
    return img


def satirlara_bol(d, metin, font, genislik):
    satirlar, simdiki = [], ""
    for kelime in metin.split():
        aday = (simdiki + " " + kelime).strip()
        if d.textlength(aday, font=font) <= genislik:
            simdiki = aday
        else:
            if simdiki:
                satirlar.append(simdiki)
            simdiki = kelime
    if simdiki:
        satirlar.append(simdiki)
    return satirlar


def cerceve(goruntu, baslik, w, h):
    img = zemin(w, h)
    d = ImageDraw.Draw(img)
    pay = round(w * 0.07)
    y = round(h * 0.045)
    if baslik:
        font = yazi_tipi(round(w * 0.062))
        for satir in satirlara_bol(d, baslik, font, w - 2 * pay)[:2]:
            tw = d.textlength(satir, font=font)
            d.text(((w - tw) / 2, y), satir, font=font, fill=(255, 255, 255))
            y += round(font.size * 1.25)
        y += round(h * 0.025)
    alan_w, alan_h = w - 2 * pay, h - y - round(h * 0.04)
    oran = min(alan_w / goruntu.width, alan_h / goruntu.height)
    gw, gh = round(goruntu.width * oran), round(goruntu.height * oran)
    kucuk = goruntu.convert("RGB").resize((gw, gh), Image.LANCZOS)
    r = round(gw * 0.06)
    maske = Image.new("L", (gw, gh), 0)
    ImageDraw.Draw(maske).rounded_rectangle([0, 0, gw - 1, gh - 1], radius=r, fill=255)
    x = (w - gw) // 2
    golge = Image.new("L", (gw, gh), 0)
    ImageDraw.Draw(golge).rounded_rectangle([0, 0, gw - 1, gh - 1], radius=r, fill=90)
    img.paste((0, 0, 0), (x + 10, y + 16), golge)
    img.paste(kucuk, (x, y), maske)
    return img


def main():
    # Windows konsolu (cp1254) ok ve Türkçe karakterleri basabilsin
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]):
        raise SystemExit(__doc__)
    klasor = sys.argv[1]
    dosyalar = sorted(f for f in os.listdir(klasor) if f.lower().endswith((".png", ".jpg", ".jpeg")))
    if not dosyalar:
        raise SystemExit("Klasörde .png/.jpg yok: " + klasor)
    basliklar = []
    yol = os.path.join(klasor, "basliklar.txt")
    if os.path.exists(yol):
        with open(yol, encoding="utf-8") as f:
            basliklar = [s.strip() for s in f.read().splitlines()]
    cikti = os.path.join(klasor, "magaza")
    os.makedirs(cikti, exist_ok=True)
    for n, ad in enumerate(dosyalar, 1):
        g = Image.open(os.path.join(klasor, ad))
        baslik = basliklar[n - 1] if n <= len(basliklar) else ""
        for tur, (w, h) in OLCULER.items():
            hedef = os.path.join(cikti, f"{tur}-{n}.png")
            cerceve(g, baslik, w, h).save(hedef, optimize=True)
        print(f"{ad} → magaza/*-{n}.png" + (f"  ({baslik})" if baslik else ""))
    print("Bitti:", cikti)


if __name__ == "__main__":
    main()
