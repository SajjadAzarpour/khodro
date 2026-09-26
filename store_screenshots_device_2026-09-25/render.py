from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parent
ORIGINALS = ROOT / "originals"
OUT_SIZE = (1080, 1920)
FONT_DIR = Path(__file__).resolve().parents[1] / "assets" / "fonts"
ICON = Path(__file__).resolve().parents[1] / "android" / "app" / "src" / "main" / "res" / "mipmap-xxxhdpi" / "ic_launcher.png"

REGULAR = ImageFont.truetype(str(FONT_DIR / "Vazirmatn-Regular.ttf"), 28)
MEDIUM = ImageFont.truetype(str(FONT_DIR / "Vazirmatn-Medium.ttf"), 28)
BRAND = ImageFont.truetype(str(FONT_DIR / "Vazirmatn-ExtraBold.ttf"), 45)
HEADLINE = ImageFont.truetype(str(FONT_DIR / "Vazirmatn-ExtraBold.ttf"), 62)
SUBTITLE = ImageFont.truetype(str(FONT_DIR / "Vazirmatn-Medium.ttf"), 28)
FOOTER = ImageFont.truetype(str(FONT_DIR / "Vazirmatn-Regular.ttf"), 22)

CARDS = [
    {
        "source": "home.png",
        "output": "01_فهرست_خودروها.png",
        "crop": (0, 105, 1080, 2200),
        "title": "همه‌ی خودروها، یک‌جا",
        "subtitle": "مدل‌های ایرانی و خارجی را راحت‌تر پیدا کن",
        "footer": "جست‌وجو، دسته‌بندی و انتخاب سریع‌تر",
    },
    {
        "source": "live-prices.png",
        "output": "02_قیمت_روز_بازار.png",
        "crop": (0, 105, 1080, 2200),
        "title": "قیمت روز بازار خودرو",
        "subtitle": "تازه‌ترین برآورد از آگهی‌های چند منبع",
        "footer": "قیمت‌ها برآوردی و بر پایه‌ی آگهی‌های عمومی‌اند",
    },
    {
        "source": "car-detail.png",
        "output": "03_انتخاب_آگاهانه.png",
        "crop": (0, 395, 1080, 2185),
        "title": "قبل از خرید، با دید باز انتخاب کن",
        "subtitle": "جمع‌بندی، مزایا و نکات مهم هر خودرو",
        "footer": "همه‌ی نکته‌های مهم، کنار هم",
    },
    {
        "source": "score-specs-video.png",
        "output": "04_کارنامه_و_مشخصات.png",
        "crop": (0, 105, 1080, 2200),
        "title": "برای هر خودرو، یک کارنامه",
        "subtitle": "امتیازها، مشخصات و ویدیوها در یک نگاه",
        "footer": "جزئیات بیشتر برای مقایسه‌ی بهتر",
    },
    {
        "source": "video-gallery.png",
        "output": "05_گالری_و_ویدیو.png",
        "crop": (0, 105, 1080, 2200),
        "title": "خودرو را از نزدیک‌تر ببین",
        "subtitle": "گالری تصاویر و بررسی‌های ویدیویی",
        "footer": "تصاویر و ویدیوهای هر مدل، یک‌جا",
    },
]


def rtl(draw, text, xy, font, fill, anchor="ra"):
    draw.text(xy, text, font=font, fill=fill, anchor=anchor, direction="rtl", language="fa")


def make_background():
    width, height = OUT_SIZE
    image = Image.new("RGB", OUT_SIZE)
    draw = ImageDraw.Draw(image)
    top = (12, 14, 19)
    bottom = (16, 15, 17)
    for y in range(height):
        t = y / max(1, height - 1)
        color = tuple(round(top[i] * (1 - t) + bottom[i] * t) for i in range(3))
        draw.line((0, y, width, y), fill=color)

    glow = Image.new("RGBA", OUT_SIZE, (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    glow_draw.ellipse((620, -220, 1310, 470), fill=(138, 91, 40, 38))
    glow_draw.ellipse((-260, 1380, 490, 2130), fill=(139, 39, 54, 24))
    glow = glow.filter(ImageFilter.GaussianBlur(115))
    image = Image.alpha_composite(image.convert("RGBA"), glow)

    lines = Image.new("RGBA", OUT_SIZE, (0, 0, 0, 0))
    line_draw = ImageDraw.Draw(lines)
    for offset in range(0, 260, 34):
        line_draw.arc((750 + offset, -100 + offset, 1280 + offset, 420 + offset), 200, 340, fill=(194, 147, 88, 22), width=2)
        line_draw.arc((-300 - offset, 1500 - offset, 230 + offset, 2020 - offset), 20, 155, fill=(194, 147, 88, 15), width=2)
    return Image.alpha_composite(image, lines)


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return mask


def render(card, index):
    canvas = make_background()
    draw = ImageDraw.Draw(canvas)
    icon = Image.open(ICON).convert("RGBA").resize((100, 100), Image.Resampling.LANCZOS)
    icon_mask = rounded_mask(icon.size, 21)
    icon.putalpha(Image.composite(icon.getchannel("A"), Image.new("L", icon.size, 0), icon_mask))
    canvas.alpha_composite(icon, (900, 48))
    draw = ImageDraw.Draw(canvas)
    draw.rounded_rectangle((897, 45, 1003, 151), radius=25, outline=(195, 151, 93, 180), width=2)
    rtl(draw, "خودرُخ", (875, 60), BRAND, (247, 244, 239, 255))
    rtl(draw, "راهنمای خودروهای ایران", (875, 118), FOOTER, (173, 174, 181, 255))

    rtl(draw, card["title"], (1000, 184), HEADLINE, (248, 246, 242, 255))
    rtl(draw, card["subtitle"], (1000, 268), SUBTITLE, (198, 198, 205, 255))
    draw.rounded_rectangle((906, 318, 1000, 324), radius=3, fill=(210, 158, 89, 255))
    draw.ellipse((894, 315, 906, 327), fill=(237, 196, 127, 255))

    source = Image.open(ORIGINALS / card["source"]).convert("RGB")
    left, top, right, bottom = card["crop"]
    left = max(0, min(left, source.width - 1))
    top = max(0, min(top, source.height - 1))
    right = max(left + 1, min(right, source.width))
    bottom = max(top + 1, min(bottom, source.height))
    screenshot = source.crop((left, top, right, bottom))

    max_width, max_height = 820, 1460
    scale = min(max_width / screenshot.width, max_height / screenshot.height)
    size = (round(screenshot.width * scale), round(screenshot.height * scale))
    screenshot = screenshot.resize(size, Image.Resampling.LANCZOS)
    x = (OUT_SIZE[0] - size[0]) // 2
    y = 346
    frame_padding = 14
    frame_box = (x - frame_padding, y - frame_padding, x + size[0] + frame_padding, y + size[1] + frame_padding)

    shadow = Image.new("RGBA", OUT_SIZE, (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow)
    shadow_draw.rounded_rectangle(frame_box, radius=34, fill=(0, 0, 0, 185))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(26)))
    draw = ImageDraw.Draw(canvas)
    draw.rounded_rectangle(frame_box, radius=32, fill=(18, 20, 25, 255), outline=(102, 79, 51, 220), width=2)
    mask = rounded_mask(size, 22)
    canvas.paste(screenshot, (x, y), mask)
    draw = ImageDraw.Draw(canvas)

    footer_y = min(1878, y + size[1] + 39)
    draw.line((80, footer_y - 14, 1000, footer_y - 14), fill=(81, 65, 49, 170), width=1)
    rtl(draw, card["footer"], (1000, footer_y), FOOTER, (178, 177, 183, 255))
    return canvas.convert("RGB")


def main():
    outputs = []
    for index, card in enumerate(CARDS, 1):
        image = render(card, index)
        path = ROOT / card["output"]
        image.save(path, format="PNG", optimize=True)
        outputs.append(path)

    thumb_w, thumb_h = 324, 576
    sheet = Image.new("RGB", (1080, 2 * 620 + 80), (14, 16, 20))
    sheet_draw = ImageDraw.Draw(sheet)
    for i, path in enumerate(outputs):
        row, col = divmod(i, 3)
        thumb = Image.open(path).convert("RGB").resize((thumb_w, thumb_h), Image.Resampling.LANCZOS)
        x = 28 + col * 350
        y = 28 + row * 620
        sheet.paste(thumb, (x, y))
        sheet_draw.rounded_rectangle((x - 2, y - 2, x + thumb_w + 2, y + thumb_h + 2), radius=14, outline=(116, 88, 55), width=2)
    sheet.save(ROOT / "پیش‌نمایش_همه.png", format="PNG", optimize=True)
    print("\n".join(str(path) for path in outputs))
    print(ROOT / "پیش‌نمایش_همه.png")


if __name__ == "__main__":
    main()
