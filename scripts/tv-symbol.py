"""Zeichnet Symbol und Startbildschirm-Bild für Apple TV aus den Formen von Resources/symbol-dunkel.svg. Aufruf: uv run --with playwright scripts/tv-symbol.py"""
import json
from pathlib import Path
from playwright.sync_api import sync_playwright

ziel = Path(__file__).resolve().parent.parent / "tv/App/Assets.xcassets"
marken = ziel / "Symbol.brandassets"
info = {"author": "xcode", "version": 1}
verlauf = '<defs><linearGradient id="grund" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2F3778"/><stop offset="1" stop-color="#151A3E"/></linearGradient><linearGradient id="himmel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#DCEBFF"/><stop offset="1" stop-color="#FFF4E0"/></linearGradient><clipPath id="schirm"><rect x="206" y="254" width="612" height="420" rx="34"/></clipPath></defs>'
geraet = '<path fill="#FFF" d="M446 690 H578 L596 786 H428 Z"/><rect x="352" y="776" width="320" height="36" rx="18" fill="#FFF"/><rect x="174" y="222" width="676" height="484" rx="64" fill="#FFF"/><rect x="206" y="254" width="612" height="420" rx="34" fill="url(#himmel)"/><circle cx="560" cy="404" r="82" fill="#FFB400"/>'
huegel = '<path fill="#ED79B5" d="M206 452 C276 372 372 356 452 420 S600 520 818 372 V674 H206 Z"/><path fill="#FA2921" d="M206 548 C306 470 420 470 520 520 S720 552 818 470 V674 H206 Z"/><path fill="#1E83F7" d="M206 566 C300 540 400 566 500 600 S716 620 818 562 V674 H206 Z"/><path fill="#18C249" d="M206 674 V610 C330 606 420 640 540 674 Z"/>'
vorn = f'<g clip-path="url(#schirm)">{huegel}</g>'


def mittig(b, h, inhalt, anteil=0.8):
    s = h * anteil / 590
    return f'<g transform="translate({b / 2 - 512 * s} {h / 2 - 517 * s}) scale({s})">{inhalt}</g>'


def svg(b, h, inhalt):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {b} {h}" width="{b}" height="{h}">{verlauf}{inhalt}</svg>'


def breit(b, h):
    s, y = b / 612, h * 0.46 / 302
    land = f'<g transform="translate({-206 * s} {h - 674 * y}) scale({s} {y})">{huegel}</g>'
    m = h * 0.56 / 590
    return svg(b, h, f'<rect width="{b}" height="{h}" fill="url(#grund)"/>{land}<g transform="translate({b / 2 - 512 * m} {h * 0.4 - 517 * m}) scale({m})">{geraet}{vorn}</g>')


def schreiben(p, d):
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(d, indent=2) + "\n")


with sync_playwright() as pw:
    br = pw.chromium.launch()

    def malen(pfad, bild, b, h, mal=1):
        s = br.new_page(viewport={"width": b, "height": h}, device_scale_factor=mal)
        s.set_content(f'<body style="margin:0">{bild}</body>')
        pfad.parent.mkdir(parents=True, exist_ok=True)
        s.screenshot(path=str(pfad), omit_background=True)
        s.close()

    def stapel(name, b, h, stufen):
        o = marken / f"{name}.imagestack"
        ebenen = {"Vorn": mittig(b, h, vorn), "Mitte": mittig(b, h, geraet), "Hinten": f'<rect width="{b}" height="{h}" fill="url(#grund)"/>'}
        for e, inhalt in ebenen.items():
            s = o / f"{e}.imagestacklayer"
            for m in stufen:
                malen(s / f"Content.imageset/bild@{m}x.png", svg(b, h, inhalt), b, h, m)
            schreiben(s / "Contents.json", {"info": info})
            schreiben(s / "Content.imageset/Contents.json", {"images": [{"filename": f"bild@{m}x.png", "idiom": "tv", "scale": f"{m}x"} for m in stufen], "info": info})
        schreiben(o / "Contents.json", {"info": info, "layers": [{"filename": f"{e}.imagestacklayer"} for e in ebenen]})

    stapel("Symbol", 400, 240, [1, 2])
    stapel("Store", 1280, 768, [1])
    for name, b in (("Breit", 2320), ("Regal", 1920)):
        for m in (1, 2):
            malen(marken / f"{name}.imageset/bild@{m}x.png", breit(b, 720), b, 720, m)
        schreiben(marken / f"{name}.imageset/Contents.json", {"images": [{"filename": f"bild@{m}x.png", "idiom": "tv", "scale": f"{m}x"} for m in (1, 2)], "info": info})
    schreiben(marken / "Contents.json", {"assets": [
        {"filename": "Store.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768"},
        {"filename": "Symbol.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240"},
        {"filename": "Breit.imageset", "idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720"},
        {"filename": "Regal.imageset", "idiom": "tv", "role": "top-shelf-image", "size": "1920x720"},
    ], "info": info})
    malen(ziel / "Marke.imageset/bild.png", svg(400, 400, mittig(400, 400, geraet + vorn)), 400, 400)
    schreiben(ziel / "Marke.imageset/Contents.json", {"images": [{"filename": "bild.png", "idiom": "universal"}], "info": info})
    schreiben(ziel / "Contents.json", {"info": info})
    br.close()
