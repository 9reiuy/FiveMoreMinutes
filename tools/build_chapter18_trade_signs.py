#!/usr/bin/env python3
"""Bake the 1-8 storefront lettering, with an emission mask in the alpha channel."""

from pathlib import Path
import random

from PIL import Image, ImageDraw, ImageFont, ImageOps


ROOT = Path(__file__).resolve().parents[1]
FONTS = ROOT / "assets/fonts/signage"
SERIF = ROOT / "assets/fonts/noto_serif_sc/NotoSerifSC-Variable.ttf"
ATLAS = ROOT / "art/chapter18_air_chase/trade_signs.png"
CELL = (320, 112)
FACE = (296, 88)
GUTTER = (CELL[0] - FACE[0]) // 2

# Row order follows the store trades in chase_trade_signs.gd.
TITLES = (
    ("橋下食堂", "炭火湯鋪", "熱湯小館", "屋台そば", "BOL CHAUD"),
    ("夜班修理", "換電工房", "船用電機", "BOBINA", "鈴木電修"),
    ("山海乾貨", "南街糧油", "河岸乾物", "DESPENSA", "夜市雜貨"),
    ("窗邊茶房", "夜航茶社", "KISSA", "TÉ DEL MUELLE", "松煙咖啡"),
    ("港站寄取", "聯絡所", "夜班托運", "CONSIGNE", "點貨站"),
    ("閉店", "休業中", "夜間出貨", "FERMÉ", "暫停接單"),
    ("夜食小路", "岸邊市集", "青果通り", "MERCADO SUR", "南岸商棧"),
    ("港町青果", "山野時蔬", "果物市場", "LA HUERTA", "河岸鮮果"),
    ("潮口魚市", "港湾鮮魚", "朝市魚屋", "PESCADO", "海港水產"),
)
PALETTES = (
    ("77312a", "ffe1b3", "e79e57", 237),  # hot food, painted red glass
    ("1c3038", "c3e6df", "538f97", 166),  # electrical repair, etched enamel
    ("c2a170", "392b23", "8b4e38", 55),    # provisions, printed opal lightbox
    ("263a34", "e8c4a4", "c9a46c", 136),  # tea, gold leaf and frosted lettering
    ("253a4c", "deebdc", "e39a54", 164),  # dispatch, reflective stencil
    ("454748", "aaa095", "795e4c", 8),    # closed, unlit shutter plaque
    ("3e3532", "e6ce9f", "7fb0a9", 128),  # market entrance plaque
    ("64533b", "f1ddab", "b8915c", 106),  # produce, painted plywood
    ("2d4e55", "d1e7e3", "8ab5bb", 191),  # fish, marine enamel
)
TYPE = (
    "DelaGothicOne-Regular.ttf", "DotGothic16-Regular.ttf", "PottaOne-Regular.ttf",
    "YujiBoku-Regular.ttf", "DelaGothicOne-Regular.ttf", "DotGothic16-Regular.ttf",
    "PottaOne-Regular.ttf", "DelaGothicOne-Regular.ttf", "YujiBoku-Regular.ttf",
)
ASCII_TYPE = (
    "Bungee-Regular.ttf", "ChakraPetch-Bold.ttf", "Bungee-Regular.ttf",
    "ChakraPetch-Bold.ttf", "ChakraPetch-Bold.ttf", "ChakraPetch-Bold.ttf",
    "Bungee-Regular.ttf", "Bungee-Regular.ttf", "ChakraPetch-Bold.ttf",
)


def fit_text(title, path, max_width, max_height):
    for size in range(59, 17, -1):
        font = ImageFont.truetype(path, size)
        if not title.isascii() and not path.name.startswith("Noto"):
            missing = bytes(font.getmask("\U0010fffd"))
            if any(bytes(font.getmask(char)) == missing for char in title if not char.isspace()):
                font = ImageFont.truetype(SERIF, size)
                font.set_variation_by_axes([700.0])
        l, t, r, b = font.getbbox(title)
        if r - l <= max_width and b - t <= max_height:
            return font, (l, t, r, b)
    raise ValueError(f"Cannot fit {title!r} in {max_width}x{max_height}")


def paint_face(trade, variant, title):
    paper, ink, accent, light = PALETTES[trade]
    image = Image.new("RGB", FACE, "#" + paper)
    emission = Image.new("L", FACE, 100 if trade == 2 else 8)
    draw = ImageDraw.Draw(image)
    glow = ImageDraw.Draw(emission)
    ink = "#" + ink
    accent = "#" + accent
    center, width = (171, 212) if trade in (0, 1, 3, 4, 8) else (148, 251)
    if trade == 0:
        draw.rounded_rectangle((5, 5, 290, 82), 10, outline=accent, width=3)
        draw.arc((22, 34, 58, 67), 5, 175, fill=ink, width=5)
        draw.line((21, 49, 59, 49), fill=ink, width=4)
        for x in (30, 43):
            draw.arc((x, 24, x + 8, 47), 90, 270, fill=ink, width=3)
        glow.rectangle((20, 24, 60, 67), fill=156)
    elif trade == 1:
        draw.rectangle((0, 0, 65, 87), fill="#36474c")
        draw.polygon(((44, 16), (26, 46), (38, 46), (31, 72), (55, 36), (43, 36)), fill=ink)
        draw.line((70, 70, 285, 70), fill=accent, width=3)
        glow.rectangle((24, 16, 56, 72), fill=128)
    elif trade == 2:
        for y in (10, 75):
            draw.line((9, y, 286, y), fill=accent, width=5)
        for x in (16, 280):
            draw.polygon(((x - 6, 44), (x, 38), (x + 6, 44), (x, 50)), fill=accent)
    elif trade == 3:
        draw.ellipse((11, 17, 67, 73), outline=accent, width=3)
        draw.arc((25, 29, 51, 55), 0, 175, fill=ink, width=4)
        draw.arc((46, 36, 56, 48), -90, 100, fill=ink, width=3)
        draw.line((22, 56, 55, 56), fill=accent, width=3)
        draw.line((77, 68, 281, 68), fill=accent, width=2)
        glow.ellipse((13, 18, 66, 72), fill=90)
    elif trade == 4:
        draw.rectangle((7, 9, 58, 78), fill=accent)
        for y in (26, 44, 62):
            draw.line(((20, y - 7), (34, y), (48, y - 7)), fill="#263844", width=5)
        draw.rectangle((66, 9, 288, 78), outline="#64757b", width=2)
    elif trade == 5:
        for x in (8, 264):
            draw.polygon(((x, 18), (x + 23, 10), (x + 23, 70), (x, 78)), fill=accent)
    elif trade == 6:
        draw.rectangle((3, 4, 292, 83), outline=accent, width=4)
        draw.line((26, 71, 267, 71), fill=accent, width=2)
    elif trade == 7:
        draw.line((7, 11, 288, 11), fill=accent, width=3)
        draw.line((10, 71, 286, 71), fill=accent, width=6)
    else:
        draw.ellipse((12, 32, 46, 54), outline=ink, width=4)
        draw.polygon(((44, 42), (59, 31), (59, 55)), outline=ink, width=3)
        draw.ellipse((18, 40, 23, 45), fill=ink)
        draw.line((11, 67, 285, 67), fill=accent, width=3)

    font_path = FONTS / (ASCII_TYPE[trade] if title.replace("É", "E").isascii() else TYPE[trade])
    font, (l, t, r, b) = fit_text(title, font_path, width, 49)
    at = (center - (r - l) // 2 - l, 42 - (b - t) // 2 - t)
    draw.text(at, title, font=font, fill=ink)
    glow.text(at, title, font=font, fill=light)

    # Fasteners and rain marks stay on the casing, away from the strokes of the letters.
    rng = random.Random(37 * trade + variant)
    for x in (8, 287):
        for y in (10, 77):
            draw.ellipse((x - 2, y - 2, x + 2, y + 2), fill="#262527")
    for _ in range(27):
        x = rng.randint(10, 285)
        y = rng.choice((rng.randint(1, 13), rng.randint(75, 86)))
        existing = image.getpixel((x, y))
        rain_mark = tuple(int(channel * rng.uniform(.70, .90)) for channel in existing)
        draw.line((x, y, x, min(y + rng.randint(2, 5), 87)), fill=rain_mark)
    image.putalpha(emission)
    return ImageOps.expand(image, border=GUTTER, fill=image.getpixel((0, 0)))


def main():
    atlas = Image.new("RGBA", (2048, 1024), (20, 20, 20, 8))
    for trade, titles in enumerate(TITLES):
        for variant, title in enumerate(titles):
            face = paint_face(trade, variant, title)
            atlas.paste(face, (variant * CELL[0], trade * CELL[1]))
    atlas.save(ATLAS, optimize=True)


if __name__ == "__main__":
    main()
