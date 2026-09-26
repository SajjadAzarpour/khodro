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

The default backdrop is a small set of generated editorial plates under
assets/visuals/car_backdrops/. Each model gets a deterministic plate so the
masonry grid has the contextual variety shown in the concept boards without
changing the source car cutouts or inventing model-specific details. If those
plates are unavailable, the original procedural studio gradient is used.
"""

import argparse
import os
import sys
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageOps
except ImportError:
    sys.exit("Pillow is required: pip install pillow")

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "Cars"
OUT_DIR = ROOT / "assets" / "images" / "cars"
BACKDROP_DIR = ROOT / "assets" / "visuals" / "car_backdrops"
BACKDROP_NAMES = (
    "studio-charcoal.png",
    "mountain-dusk.png",
    "urban-concrete.png",
    "night-garage.png",
)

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


def load_backdrops() -> list[Image.Image]:
    """Load optional contextual plates once, keeping the build deterministic."""
    plates: list[Image.Image] = []
    for name in BACKDROP_NAMES:
        path = BACKDROP_DIR / name
        if not path.is_file():
            continue
        with Image.open(path) as raw:
            plates.append(raw.convert("RGB").copy())
    return plates


def backdrop_index(slug: str, count: int) -> int:
    """Choose a stable plate without relying on Python's randomized hash()."""
    score = sum((index + 1) * ord(char) for index, char in enumerate(slug))
    return score % count


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--only",
        nargs="+",
        metavar="MODEL_ID",
        help="convert only these Cars/<MODEL_ID>/<MODEL_ID>.png sources",
    )
    args = parser.parse_args()
    selected_ids = set(args.only or ())

    if not SRC_DIR.is_dir():
        print(f"missing Cars dir: {SRC_DIR}", file=sys.stderr)
        return 1

    if selected_ids:
        available_ids = {
            folder.name for folder in SRC_DIR.iterdir() if folder.is_dir()
        }
        unknown_ids = sorted(selected_ids - available_ids)
        if unknown_ids:
            print(
                f"unknown model ID(s): {', '.join(unknown_ids)}",
                file=sys.stderr,
            )
            return 1

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    backdrops = load_backdrops()

    # A full rebuild cleans stale output PNGs. Targeted conversions must leave
    # every unrelated image untouched.
    if not selected_ids:
        for stale in OUT_DIR.glob("*.png"):
            stale.unlink()

    converted = 0
    total_bytes = 0
    missing: list[str] = []
    found_ids: set[str] = set()

    for folder in sorted(SRC_DIR.iterdir()):
        if not folder.is_dir():
            continue
        if selected_ids and folder.name not in selected_ids:
            continue
        found_ids.add(folder.name)
        src = folder / f"{folder.name}.png"
        if not src.is_file():
            missing.append(folder.name)
            continue

        with Image.open(src) as raw:
            im = raw.convert("RGBA")
            im.thumbnail((MAX_EDGE, MAX_EDGE), Image.LANCZOS)

            if backdrops:
                plate = backdrops[backdrop_index(folder.name, len(backdrops))]
                backdrop = ImageOps.fit(plate, im.size, method=Image.LANCZOS)
            else:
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

    missing.extend(sorted(selected_ids - found_ids))

    print(f"converted {converted} image(s) -> {OUT_DIR.relative_to(ROOT)}")
    print(f"  total {total_bytes / 1e6:.1f} MB "
          f"(avg {total_bytes / max(converted, 1) / 1024:.0f} KB)")
    if missing:
        print(f"  no source png ({len(missing)}): {', '.join(missing)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
