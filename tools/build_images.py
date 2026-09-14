#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Build assets/images/cars/*.jpg from Cars/<slug>/<slug>.png.

The catalog ships 1254x1254 RGBA PNGs (~207 MB total) of cars *cut out* on a
transparent background — they are product shots, not scenery photos.

Two consequences drive this script:

1. Shipping the PNGs is wasteful. The UI never renders a card wider than ~400
   logical px, so a 640px JPEG is visually identical at a fraction of the size.

2. Simply flattening RGBA to RGB destroys the cutout: a white car on a
   transparent background becomes a white car on black. The transparency must
   be composited onto an opaque backdrop instead.

The backdrop is a diagonal gradient in the same warm-grey family as the app's
surface colours, plus a soft radial highlight behind the car. That gives the
cutouts a studio-lit look and makes light-coloured cars read clearly against
the dark screen — the same treatment the reference design uses.
"""

import os
import sys
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFilter
except ImportError:
    sys.exit("Pillow is required: pip install pillow")

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "Cars"
OUT_DIR = ROOT / "assets" / "images" / "cars"

MAX_EDGE = 720
QUALITY = 84

# Backdrop gradient, top-left -> bottom-right. Kept mid-tone so both white and
# dark cars stay legible once the card's bottom scrim is applied.
TOP_LEFT = (58, 60, 68)
BOTTOM_RIGHT = (20, 21, 26)

# Soft light pool centred behind the car.
GLOW = (108, 110, 122)


def build_backdrop(size: tuple[int, int]) -> Image.Image:
    """Diagonal gradient with a blurred radial highlight."""
    w, h = size

    # Linear gradient: build a small column and stretch it diagonally.
    grad = Image.new("RGB", (2, 256))
    for y in range(256):
        t = y / 255.0
        grad.putpixel((0, y), tuple(
            round(TOP_LEFT[i] + (BOTTOM_RIGHT[i] - TOP_LEFT[i]) * t) for i in range(3)
        ))
        grad.putpixel((1, y), tuple(
            round(TOP_LEFT[i] + (BOTTOM_RIGHT[i] - TOP_LEFT[i]) * t) for i in range(3)
        ))
    base = grad.resize((w, h), Image.BILINEAR)

    # Radial highlight, drawn at 1/4 scale then upscaled for a cheap blur.
    small = (max(w // 4, 1), max(h // 4, 1))
    glow = Image.new("L", small, 0)
    draw = ImageDraw.Draw(glow)
    radius = int(min(small) * 0.52)
    cx, cy = small[0] // 2, int(small[1] * 0.46)
    draw.ellipse(
        [cx - radius, cy - radius, cx + radius, cy + radius],
        fill=120,
    )
    glow = glow.filter(ImageFilter.GaussianBlur(radius * 0.42))
    glow = glow.resize((w, h), Image.BILINEAR)

    return Image.composite(Image.new("RGB", (w, h), GLOW), base, glow)


def main() -> int:
    if not SRC_DIR.is_dir():
        print(f"missing Cars dir: {SRC_DIR}", file=sys.stderr)
        return 1

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # Remove stale PNGs from an earlier run so the bundle does not ship both.
    for stale in OUT_DIR.glob("*.png"):
        stale.unlink()

    converted = 0
    total_bytes = 0
    missing: list[str] = []

    for folder in sorted(SRC_DIR.iterdir()):
        if not folder.is_dir():
            continue
        src = folder / f"{folder.name}.png"
        if not src.is_file():
            missing.append(folder.name)
            continue

        with Image.open(src) as raw:
            im = raw.convert("RGBA")
            im.thumbnail((MAX_EDGE, MAX_EDGE), Image.LANCZOS)

            backdrop = build_backdrop(im.size)

            # Where the car is transparent, show the backdrop. Pre-multiplying
            # via `paste` with the alpha mask avoids the dark halo that a naive
            # `Image.alpha_composite` on a white background would leave on the
            # soft antialiased edges of the cutout.
            composited = backdrop.copy()
            composited.paste(im, (0, 0), im)

            dest = OUT_DIR / f"{folder.name}.jpg"
            composited.save(
                dest, "JPEG", quality=QUALITY, optimize=True, progressive=True
            )

        total_bytes += dest.stat().st_size
        converted += 1

    print(f"converted {converted} image(s) -> {OUT_DIR.relative_to(ROOT)}")
    print(f"  total {total_bytes / 1e6:.1f} MB "
          f"(avg {total_bytes / max(converted, 1) / 1024:.0f} KB)")
    if missing:
        print(f"  no source png ({len(missing)}): {', '.join(missing)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
