#!/usr/bin/env python3
"""Generate ikon aplikasi KalaArtha (Android + Windows) dari assets/logo.png.

Jalankan dari root repo:  python3 tool/generate_app_icons.py
Hasil:
- android/app/src/main/res/mipmap-*/ic_launcher.png      (ikon legacy)
- android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png
- android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml (adaptive)
- android/app/src/main/res/drawable/ic_launcher_background.xml
- installer/kalaartha.ico                                 (Windows)
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
LOGO = ROOT / "assets" / "logo.png"

LEGACY = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ICO_SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]


def main() -> None:
    logo = Image.open(LOGO).convert("RGBA")
    res = ROOT / "android" / "app" / "src" / "main" / "res"

    for density, size in LEGACY.items():
        out = res / f"mipmap-{density}" / "ic_launcher.png"
        out.parent.mkdir(parents=True, exist_ok=True)
        logo.resize((size, size), Image.LANCZOS).save(out)
        print("tulis", out.relative_to(ROOT))

    # Adaptive icon: foreground = logo diperkecil ke zona aman (80% dari
    # kanvas 432px) di atas latar transparan; latar memakai warna biru logo
    # agar sudut transparan logo menyatu.
    canvas = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    inner = logo.resize((346, 346), Image.LANCZOS)
    canvas.paste(inner, ((432 - 346) // 2, (432 - 346) // 2), inner)
    fg = res / "mipmap-xxxhdpi" / "ic_launcher_foreground.png"
    canvas.save(fg)
    print("tulis", fg.relative_to(ROOT))

    # Latar adaptive: gradasi biru->toska yang sama dengan logo.
    (res / "drawable").mkdir(parents=True, exist_ok=True)
    bg_xml = res / "drawable" / "ic_launcher_background.xml"
    bg_xml.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<shape xmlns:android="http://schemas.android.com/apk/res/android"'
        ' android:shape="rectangle">\n'
        '    <gradient android:angle="315" android:startColor="#2367E3"'
        ' android:centerColor="#1E71CF" android:endColor="#0F9090"/>\n'
        "</shape>\n",
        encoding="utf-8",
    )
    print("tulis", bg_xml.relative_to(ROOT))

    anydpi = res / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@drawable/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        "</adaptive-icon>\n",
        encoding="utf-8",
    )
    print("tulis", (anydpi / "ic_launcher.xml").relative_to(ROOT))

    ico = ROOT / "installer" / "kalaartha.ico"
    logo.save(ico, format="ICO", sizes=ICO_SIZES)
    print("tulis", ico.relative_to(ROOT))


if __name__ == "__main__":
    main()
