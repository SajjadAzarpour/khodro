#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Render a static preview of the Home screen layout.

This is a *design verification* tool, not part of the app. The Flutter test
runner cannot start in this environment (`flutter_tester` fails with
"WebSocketException: Invalid WebSocket upgrade request") and no emulator is
available, so this reproduces the on-screen layout from the same inputs -- the
real cars.json, the real bundled images, the real Vazirmatn font -- using the
same geometry as lib/widgets/car_grid.dart.

It exists to answer one question: does the rendered result match the reference
design? Colours, radii and spacing are copied from lib/theme/app_theme.dart.

Requires: pillow, arabic-reshaper, python-bidi.
"""

import json
import sys
from pathlib import Path

try:
    import arabic_reshaper
    from bidi.algorithm import get_display
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    sys.exit("Requires pillow, arabic-reshaper, python-bidi")

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "assets" / "data" / "cars.json"
IMAGES = ROOT / "assets" / "images" / "cars"
FONTS = ROOT / "assets" / "fonts"
OUT = ROOT / "build" / "preview"

# --- Design tokens (mirrors AppColors in lib/theme/app_theme.dart) -----------
BACKGROUND = (11, 11, 13)
CHIP = (28, 28, 32)
ACCENT = (110, 27, 36)
ACCENT_BORDER = (179, 58, 69)
CARD = (23, 23, 26)
TEXT = (255, 255, 255)
TEXT_MUTED = (154, 154, 162)
TEXT_FAINT = (108, 108, 117)

# Phone canvas. 1 logical px = SCALE device px for a crisp render.
W = 420
H = 900
SCALE = 2

PAD = 14.0
SPACING = 11.0

CHIPS = ["جدیدترین‌ها", "برقی", "شاسی‌بلند", "سدان", "کراس‌اوور"]

# Same repeating height rhythm as CarMasonryGrid._aspectFor.
ASPECTS = [0.78, 0.86, 0.74, 0.90, 0.80, 0.84]


def fa(text: str) -> str:
    """Return text as-is.

    Pillow handles Arabic/Persian shaping and bidi ordering natively when
    ``direction="rtl"`` is passed to ``draw.text``. Pre-processing the string
    through arabic_reshaper + python-bidi *as well* double-reverses it and
    produces mirror writing, so we deliberately do not reshape here.
    """
    return text


def font(weight: str, size: int) -> ImageFont.FreeTypeFont:
    path = FONTS / f"Vazirmatn-{weight}.ttf"
    if not path.is_file():
        path = FONTS / "Vazirmatn-Regular.ttf"
    return ImageFont.truetype(str(path), size)


def rounded_rect(draw, box, radius, fill=None, outline=None, width=1):
    # Pillow requires integer geometry; the layout math is in floats.
    draw.rounded_rectangle(
        [int(round(v)) for v in box],
        radius=int(round(radius)),
        fill=fill,
        outline=outline,
        width=int(round(width)),
    )


def text_rtl(draw, xy, text, fnt, fill, anchor="ra"):
    """Draw right-aligned Persian text at xy (x = right edge)."""
    draw.text(xy, text, font=fnt, fill=fill, anchor=anchor, direction="rtl")


def text_len(draw, text, fnt):
    """Width of shaped Persian text, measured the same way it is drawn."""
    return draw.textlength(text, font=fnt, direction="rtl")


def wrap(draw, text, fnt, max_w):
    """Greedy word wrap, returning logical (unshaped) lines."""
    words = text.split()
    lines, cur = [], ""
    for w in words:
        trial = f"{cur} {w}".strip()
        if text_len(draw, trial, fnt) <= max_w or not cur:
            cur = trial
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def render(cars, out_path, title="همه خودروها", subtitle="197 مدل خودرو",
           selected_chip=0, query=None):
    S = SCALE
    img = Image.new("RGB", (W * S, H * S), BACKGROUND)
    d = ImageDraw.Draw(img)

    def sc(v):
        return v * S

    y = sc(26)

    # --- Header ------------------------------------------------------------
    # Title, right-aligned (RTL leading edge).
    text_rtl(d, (sc(W - 18), y), title, font("ExtraBold", sc(27)), TEXT)
    y += sc(36)

    text_rtl(d, (sc(W - 18), y), subtitle, font("Medium", sc(12)), TEXT_MUTED)

    # Header action: filter/tune button at the top-left, mirroring _HeaderButton.
    bt = sc(8)
    bw, bhh = sc(42), sc(36)
    rounded_rect(d, [bt, bt, bt + bw, bt + bhh], sc(11), fill=CHIP)
    # Three short horizontal sliders, drawn as lines.
    for off in (-1, 0, 1):
        ly = bt + bhh / 2 + off * sc(4.5)
        lw = sc(9) if off == 0 else sc(7)
        d.line(
            [int(bt + bw / 2 - lw / 2), int(ly), int(bt + bw / 2 + lw / 2), int(ly)],
            fill=TEXT_MUTED,
            width=max(1, int(sc(1.5))),
        )

    y += sc(26)

    # --- Chip row ----------------------------------------------------------
    chip_h = sc(40)
    chip_r = sc(13)
    chip_font = font("SemiBold", sc(13))
    # Search button pinned at the leading (right) edge.
    btn_w = sc(42)
    btn_x = W - PAD - btn_w
    rounded_rect(d, [sc(btn_x), y, sc(btn_x + btn_w), y + chip_h], chip_r, fill=CHIP)
    # Magnifier glyph drawn manually: circle + handle.
    cx, cy, rr = sc(btn_x + btn_w / 2 - 1), y + chip_h / 2 - sc(1), sc(6.5)
    d.ellipse(
        [int(cx - rr), int(cy - rr), int(cx + rr), int(cy + rr)],
        outline=TEXT_MUTED,
        width=max(1, int(sc(1.4))),
    )
    d.line(
        [int(cx + rr * 0.7), int(cy + rr * 0.7), int(cx + rr * 1.7), int(cy + rr * 1.7)],
        fill=TEXT_MUTED,
        width=max(1, int(sc(1.6))),
    )

    cur_right = btn_x - SPACING
    for i, label in enumerate(CHIPS):
        tw = text_len(d, label, chip_font)
        cw = tw + sc(34)
        left = cur_right - cw
        sel = (i == selected_chip) and query is None
        rounded_rect(
            d,
            [sc(left), y, sc(cur_right), y + chip_h],
            chip_r,
            fill=ACCENT if sel else CHIP,
            outline=ACCENT_BORDER if sel else None,
            width=max(1, sc(1.2)),
        )
        text_rtl(
            d,
            (sc(cur_right - 17), y + chip_h / 2),
            label,
            font("Bold" if sel else "SemiBold", sc(13)),
            TEXT if sel else TEXT_MUTED,
            anchor="rm",
        )
        cur_right = left - SPACING
        if cur_right < sc(PAD):
            break

    y += chip_h + sc(14)

    # --- Masonry grid ------------------------------------------------------
    # All placement math below is in device pixels to match `y`, which has
    # already been scaled. Mixing scaled and unscaled values here would push
    # each card's text out of alignment with its own image.
    col_w = sc((W - PAD * 2 - SPACING) / 2)
    gap = sc(SPACING)
    name_font = font("Bold", sc(14))
    meta_font = font("Medium", sc(10.5))

    heights = [0.0, 0.0]
    # Precompute placement so both columns can be drawn top-down.
    placed = [[], []]
    for i, car in enumerate(cars):
        aspect = ASPECTS[i % len(ASPECTS)]
        card_h = col_w / aspect
        target = 0 if heights[0] <= heights[1] else 1
        top = heights[target]
        heights[target] += card_h + gap
        placed[target].append((y + top, card_h, car, aspect))

    for col in range(2):
        # Columns are laid out left/right; column 0 sits at the right in RTL.
        col_x = sc(W - PAD - col_w / S) if col == 0 else sc(PAD)
        for (cy, ch, car, aspect) in placed[col]:
            box = [col_x, cy, col_x + col_w, cy + ch]
            if box[3] > H * S:
                continue
            card_w, card_h = int(col_w), int(ch)
            card = Image.new("RGB", (card_w, card_h), CARD)
            cd = ImageDraw.Draw(card, "RGBA")
            name_lines = wrap(cd, car["name"], name_font, card_w - sc(48))[:2]
            caption_h = int(sc(51 + 17 * max(0, len(name_lines) - 1)))
            stage_h = max(1, card_h - caption_h)

            # Subtle showroom gradient behind the contained square artwork.
            top_color, bottom_color = (52, 55, 64), (25, 26, 32)
            for row in range(stage_h):
                t = row / max(1, stage_h - 1)
                color = tuple(round(a + (b - a) * t) for a, b in zip(top_color, bottom_color))
                cd.line([(0, row), (card_w, row)], fill=color + (255,))

            src = IMAGES / f"{car['id']}.jpg"
            if src.is_file():
                with Image.open(src) as im:
                    im = im.convert("RGB")
                    # Preserve the full vehicle: center the whole square photo
                    # inside the wider showroom stage instead of cover-cropping.
                    im.thumbnail((card_w, stage_h), Image.LANCZOS)
                    card.paste(im, ((card_w - im.width) // 2, (stage_h - im.height) // 2))

            cd = ImageDraw.Draw(card, "RGBA")
            cd.rectangle([0, stage_h, card_w, card_h], fill=CARD + (255,))
            cd.line(
                [(0, stage_h), (card_w, stage_h)],
                fill=(56, 56, 64, 255),
                width=max(1, int(sc(1))),
            )

            # Caption is a separate editorial footer, not text over the car.
            ty = stage_h + sc(8)
            for line in name_lines:
                text_rtl(cd, (card_w - sc(11), ty), line, name_font, TEXT + (255,))
                ty += sc(16.8)
            meta = f"{car.get('brandRaw', car['brand'])} · {car['bodyRaw']}"
            max_meta_w = card_w - sc(46)
            while meta and text_len(cd, meta, meta_font) > max_meta_w:
                meta = meta[:-1]
            if meta != f"{car.get('brandRaw', car['brand'])} · {car['bodyRaw']}":
                meta = meta.rstrip() + "…"
            text_rtl(
                cd,
                (card_w - sc(11), card_h - sc(10)),
                meta,
                meta_font,
                ACCENT_BORDER + (255,),
                anchor="rs",
            )

            # Directional affordance at the logical leading edge (left in RTL).
            cx, cy, cr = sc(23), card_h - sc(24), sc(14)
            cd.rounded_rectangle(
                [int(cx - cr), int(cy - cr), int(cx + cr), int(cy + cr)],
                radius=int(sc(10)),
                fill=CHIP + (255,),
            )
            cd.line(
                [(int(cx - sc(3)), int(cy)), (int(cx + sc(2)), int(cy - sc(5)))],
                fill=ACCENT_BORDER + (255,),
                width=max(1, int(sc(1.6))),
            )
            cd.line(
                [(int(cx - sc(3)), int(cy)), (int(cx + sc(2)), int(cy + sc(5)))],
                fill=ACCENT_BORDER + (255,),
                width=max(1, int(sc(1.6))),
            )

            # Fuel badge for non-petrol.
            if car["fuel"] != "petrol":
                lbl = "برقی" if car["fuel"] == "electric" else "هیبرید"
                col_b = (52, 199, 89) if car["fuel"] == "electric" else (48, 176, 199)
                bf = font("Bold", sc(9.5))
                bw = text_len(cd, lbl, bf) + sc(14)
                bx0, by0 = card_w - sc(10) - bw, sc(10)
                bh = sc(20)
                cd.rounded_rectangle(
                    [int(bx0), int(by0), int(bx0 + bw), int(by0 + bh)], radius=int(sc(9)),
                    fill=(0, 0, 0, 150), outline=col_b + (150,), width=max(1, int(sc(1))),
                )
                text_rtl(cd, (bx0 + bw - sc(7), by0 + bh / 2), lbl, bf, col_b, anchor="rm")

            mask = Image.new("L", card.size, 0)
            ImageDraw.Draw(mask).rounded_rectangle(
                [0, 0, card.size[0] - 1, card.size[1] - 1],
                radius=int(sc(20)),
                fill=255,
            )
            img.paste(card, (int(col_x), int(cy)), mask)
            rounded_rect(d, box, sc(20), outline=(56, 56, 64), width=max(1, int(sc(1))))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path, "JPEG", quality=92)
    print(f"wrote {out_path.relative_to(ROOT)}  ({img.size[0]}x{img.size[1]})")


def main() -> int:
    cars = json.loads(DATA.read_text(encoding="utf-8"))
    by_name = sorted(cars, key=lambda c: c["name"])
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUT
    if not output_dir.is_absolute():
        output_dir = ROOT / output_dir
    output_dir = output_dir.resolve()

    output_dir.mkdir(parents=True, exist_ok=True)
    render(by_name, output_dir / "home.jpg")

    electric = [c for c in by_name if c["fuel"] == "electric"]
    render(electric, output_dir / "home_electric.jpg", title="برقی",
           subtitle=f"{len(electric)} خودرو از {len(cars)} مدل", selected_chip=1)

    suv = [c for c in by_name if c["body"] == "suv"]
    render(suv, output_dir / "home_suv.jpg", title="شاسی‌بلند",
           subtitle=f"{len(suv)} خودرو از {len(cars)} مدل", selected_chip=2)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
