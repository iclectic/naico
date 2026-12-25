#!/usr/bin/env python3
"""Draws Kinfold's placeholder app icon: a photo card with a folded corner, in
the app's green and cream, and writes every size Android, iOS and the web
need. Needs Pillow (python3 -m pip install pillow); the app itself does
not depend on it.

    python3 tool/make_icons.py

The design is a placeholder until the owner chooses the final branding.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent / "apps" / "kinfold"
GREEN = (46, 107, 94)      # theme seed, 0xFF2E6B5E
CREAM = (245, 250, 247)
MINT = (158, 232, 211)
SCALE = 4                  # draw large, then shrink for smooth edges


def draw(size: int, *, rounded: bool, safe: float = 1.0) -> Image.Image:
    """The icon at [size] pixels. [safe] shrinks the card so it sits inside
    the circle a maskable or adaptive icon may be cut to."""
    s = size * SCALE
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if rounded:
        d.rounded_rectangle((0, 0, s - 1, s - 1), radius=int(s * 0.22), fill=GREEN)
    else:
        d.rectangle((0, 0, s, s), fill=GREEN)
    w = s * 0.52 * safe
    h = s * 0.60 * safe
    x0, y0 = (s - w) / 2, (s - h) / 2
    x1, y1 = x0 + w, y0 + h
    fold = w * 0.36
    r = s * 0.04 * safe
    # The card, with its top right corner folded down.
    card = [(x0 + r, y0), (x1 - fold, y0), (x1, y0 + fold), (x1, y1 - r),
            (x1 - r, y1), (x0 + r, y1), (x0, y1 - r), (x0, y0 + r)]
    d.polygon(card, fill=CREAM)
    for cx, cy in [(x0 + r, y1 - r), (x1 - r, y1 - r), (x0 + r, y0 + r)]:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=CREAM)
    # The folded flap.
    d.polygon([(x1 - fold, y0), (x1 - fold, y0 + fold), (x1, y0 + fold)], fill=MINT)
    # A photo on the card: the sun over a hill.
    sr = w * 0.10
    sx, sy = x0 + w * 0.30, y0 + h * 0.40
    d.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=MINT)
    base = y1 - h * 0.14
    d.polygon([(x0 + w * 0.12, base), (x0 + w * 0.45, y0 + h * 0.52),
               (x0 + w * 0.66, y0 + h * 0.70), (x0 + w * 0.76, y0 + h * 0.62),
               (x1 - w * 0.12, base)], fill=GREEN)
    return img.resize((size, size), Image.LANCZOS)


def save(img: Image.Image, path: Path, *, opaque: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if opaque:
        bg = Image.new("RGB", img.size, GREEN)
        bg.paste(img, mask=img.split()[3])
        img = bg
    img.save(path, optimize=True)


def main() -> None:
    # Web.
    web = ROOT / "web"
    save(draw(192, rounded=True), web / "icons" / "Icon-192.png")
    save(draw(512, rounded=True), web / "icons" / "Icon-512.png")
    save(draw(192, rounded=False, safe=0.8), web / "icons" / "Icon-maskable-192.png", opaque=True)
    save(draw(512, rounded=False, safe=0.8), web / "icons" / "Icon-maskable-512.png", opaque=True)
    save(draw(32, rounded=True), web / "favicon.png")
    # Android launcher icons.
    for folder, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        save(draw(px, rounded=True),
             ROOT / "android" / "app" / "src" / "main" / "res" / f"mipmap-{folder}" / "ic_launcher.png")
    # iOS: full squares, no transparency (iOS rounds the corners itself).
    ios = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    for f in sorted(ios.glob("Icon-App-*.png")):
        base, mult = f.stem.removeprefix("Icon-App-").split("@")
        px = round(float(base.split("x")[0]) * int(mult.removesuffix("x")))
        save(draw(px, rounded=False), f, opaque=True)


if __name__ == "__main__":
    main()
