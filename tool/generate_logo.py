"""Hasilkan aset logo KalaArtha (PNG transparan) dengan PIL.

Desain sama persis dengan widget `KalaArthaLogo`
(lib/widgets/logo.dart): lingkaran jam/koin terbuka + huruf K putih
di atas ubin gradasi trust blue #2563EB -> teal #0D9488, titik amber
sebagai koin (artha). Jalankan: python3 tool/generate_logo.py
"""
import math
from PIL import Image, ImageDraw

BLUE = (37, 99, 235)      # #2563EB trust blue
TEAL = (13, 148, 136)     # #0D9488
AMBER = (251, 191, 36)    # #FBBF24 koin
WHITE = (255, 255, 255)


def render(size: int) -> Image.Image:
    ss = 4  # supersampling agar tepi halus
    s = size * ss
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))

    # Gradasi diagonal biru -> teal.
    grad = Image.new("RGB", (s, s))
    px = grad.load()
    for y in range(s):
        for x in range(0, s, 4):
            t = (x + y) / (2 * s)
            c = tuple(round(BLUE[i] + (TEAL[i] - BLUE[i]) * t) for i in range(3))
            for dx in range(4):
                if x + dx < s:
                    px[x + dx, y] = c
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, s - 1, s - 1], radius=int(0.24 * s), fill=255)
    img.paste(grad, (0, 0), mask)

    d = ImageDraw.Draw(img)
    u = s  # satuan: koordinat relatif 0..1 dikali u
    stroke = int(0.088 * u)
    cx = cy = 0.5 * u
    r = 0.305 * u
    # Lingkaran jam/koin, celah di kanan atas tempat titik koin.
    d.arc([cx - r, cy - r, cx + r, cy + r], start=-48, end=250,
          fill=WHITE, width=stroke)
    # Huruf K: batang tegak + dua lengan (jarum jam).
    def line(p1, p2):
        d.line([p1[0] * u, p1[1] * u, p2[0] * u, p2[1] * u],
               fill=WHITE, width=stroke)
        for p in (p1, p2):  # ujung membulat
            rr = stroke / 2
            d.ellipse([p[0] * u - rr, p[1] * u - rr,
                       p[0] * u + rr, p[1] * u + rr], fill=WHITE)
    line((0.415, 0.335), (0.415, 0.665))
    line((0.435, 0.495), (0.615, 0.345))
    line((0.450, 0.515), (0.630, 0.670))
    # Titik koin amber pada celah lingkaran.
    ang = math.radians(-48)
    dx, dy = cx + r * math.cos(ang), cy + r * math.sin(ang)
    dr = 0.058 * u
    d.ellipse([dx - dr, dy - dr, dx + dr, dy + dr], fill=AMBER)
    return img.resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    render(1024).save("assets/logo.png")
    render(512).save("assets/logo_mark.png")
    print("assets/logo.png + assets/logo_mark.png dibuat")
