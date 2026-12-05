"""14 Distinct Stylized Visual Directions for Chapter 1-8 District Campaign Posters.

Replaces the single uniform anime-lightbox look with 14 unique style treatments:
  0. 深夜熱湯     - Shinjuku Calligraphic Backlit Izakaya Menu Lightbox (pure brush/acrylic)
  1. SIDE ROADS   - 2-Color Risograph / Misregistered Halftone Manga Zine
  2. TIDE POP     - Y2K Liquid Chrome & Glossy Pop-Soda Commercial
  3. 夜航渡輪     - Minimalist Swiss LED Transit Wayfinding Schematic
  4. 夜班印房     - Shinjuku Multi-Tenant Glowing Acrylic Directory (5F/4F/3F/2F)
  5. TONEJET      - 80s Outrun Synthwave Laser Grid & Sliced Sunset
  6. 金露果飲     - Showa Retro-Modern Flat Vector / Gouache Illustration
  7. 玉座劇場     - Wong Kar-wai Monochrome Noir + Selective Crimson-Gold Film
  8. NORTH WAVE   - Authentic Washi-Paper Ukiyo-e Woodblock + Cyber Oscilloscope
  9. HAZELINE     - NERV / Evangelion Industrial Tactical Doppler Terminal
 10. OCTANT       - Prussian Blue Architectural Cyanotype Wireframe Blueprint
 11. 版刻夜場     - Avant-Garde VHS Tracking Glitch & Vertical Pixel-Sort
 12. 竹橋夜市     - Sumi-e Ink-Wash & Glowing Paper-Lantern Bokeh Festival
 13. HORIZON      - Makoto Shinkai Twilight Sky & Pastel Anime Cinema Poster

Outputs:
  - commercial_adverts.png       (1536x1024 RGBA, slots 0..3)
  - market_campaigns.png         (1536x2496 RGBA, slots 4..9)
  - media_district_campaigns.png (1848x1500 RGB,  slots 10..13)
"""

from __future__ import annotations

import math
import random
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

PROJECT = Path(r"E:\GameProjects\FiveMinuteMore")
ART_DIR = PROJECT / "art" / "chapter18_air_chase"
RUNTIME_DIR = PROJECT / ".runtime" / "sign_assets_v3"
FONTS_DIR = RUNTIME_DIR / "fonts"
PHOTOS_DIR = RUNTIME_DIR / "cc0_photos"
BACKUP_DIR = RUNTIME_DIR / "legacy_campaign_backups"
SCRATCH_DIR = Path(r"C:\Users\Administrator\.gemini\antigravity\brain\69d813d4-6c99-4555-88cb-0b6d359e2cfe\scratch")

FONT_FILES = {
    "dela_jp": "DelaGothicOne-Regular.ttf",
    "rampart_jp": "RampartOne-Regular.ttf",
    "rocknroll_jp": "RocknRollOne-Regular.ttf",
    "reggae_jp": "ReggaeOne-Regular.ttf",
    "potta_jp": "PottaOne-Regular.ttf",
    "yujiboku_jp": "YujiBoku-Regular.ttf",
    "dotgothic_jp": "DotGothic16-Regular.ttf",
    "zcool_qingke": "ZCOOLQingKeHuangYou-Regular.ttf",
    "zcool_kuaile": "ZCOOLKuaiLe-Regular.ttf",
    "blackhan_kr": "BlackHanSans-Regular.ttf",
    "chakra_th": "ChakraPetch-Bold.ttf",
    "russo_ru": "RussoOne-Regular.ttf",
    "tektur": "Tektur[wdth,wght].ttf",
    "orbitron": "Orbitron[wght].ttf",
    "monoton": "Monoton-Regular.ttf",
    "bebas": "BebasNeue-Regular.ttf",
    "unbounded": "Unbounded[wght].ttf",
    "syne": "Syne[wght].ttf",
    "bungee": "Bungee-Regular.ttf",
    "bungee_shade": "BungeeShade-Regular.ttf",
    "fugaz": "FugazOne-Regular.ttf",
    "rubik_mono": "RubikMonoOne-Regular.ttf",
    "anton": "Anton-Regular.ttf",
    "zen_tokyo": "ZenTokyoZoo-Regular.ttf",
}

VAR_BOLD_FONTS = {"unbounded", "syne", "orbitron", "tektur"}
_FONT_CACHE: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}


def ensure_backups() -> None:
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    for fn in ("commercial_adverts.png", "market_campaigns.png", "media_district_campaigns.png"):
        dst = BACKUP_DIR / fn
        if not dst.exists():
            shutil.copy2(ART_DIR / fn, dst)


def get_font(key: str, size: int) -> ImageFont.FreeTypeFont:
    cache_key = (key, size)
    if cache_key not in _FONT_CACHE:
        path = FONTS_DIR / FONT_FILES[key]
        f = ImageFont.truetype(str(path), size)
        if key in VAR_BOLD_FONTS:
            try:
                f.set_variation_by_axes([850] if key != "tektur" else [100, 800])
            except Exception:
                pass
        _FONT_CACHE[cache_key] = f
    return _FONT_CACHE[cache_key]


def draw_text(
    img: Image.Image,
    xy: tuple[float, float],
    text: str,
    size: int,
    font_key: str,
    fill: tuple[int, int, int, int],
    anchor: str = "mm",
    stroke_width: int = 0,
    stroke_fill: tuple[int, int, int, int] = (0, 0, 0, 255),
    shadow: tuple[int, int, tuple[int, int, int, int]] | None = None,
) -> None:
    d = ImageDraw.Draw(img)
    font = get_font(font_key, size)
    if shadow is not None:
        sx, sy, sc = shadow
        d.text((xy[0] + sx, xy[1] + sy), text, font=font, fill=sc, anchor=anchor)
    d.text(xy, text, font=font, fill=fill, anchor=anchor, stroke_width=stroke_width, stroke_fill=stroke_fill if stroke_width > 0 else None)


def draw_vertical_text(
    img: Image.Image,
    cx: float,
    y0: float,
    step: float,
    text: str,
    size: int,
    font_key: str,
    fill: tuple[int, int, int, int],
    stroke_width: int = 0,
    stroke_fill: tuple[int, int, int, int] = (0, 0, 0, 255),
) -> None:
    d = ImageDraw.Draw(img)
    font = get_font(font_key, size)
    for i, ch in enumerate(text):
        d.text((cx, y0 + i * step), ch, font=font, fill=fill, anchor="mm",
               stroke_width=stroke_width, stroke_fill=stroke_fill if stroke_width > 0 else None)


def _load_cc0_photo(slot: str, w: int, h: int, centering: tuple[float, float] = (0.5, 0.5)) -> Image.Image:
    matches = sorted(PHOTOS_DIR.glob(f"{slot}.*"))
    if not matches:
        return Image.new("RGB", (w, h), (30, 36, 48))
    with Image.open(matches[0]) as im:
        return ImageOps.fit(im.convert("RGB"), (w, h), method=Image.Resampling.LANCZOS, centering=centering)


def _load_backup_crop(atlas_name: str, crop_box: tuple[int, int, int, int], w: int, h: int, centering: tuple[float, float] = (0.5, 0.5)) -> Image.Image:
    with Image.open(BACKUP_DIR / atlas_name) as im:
        return ImageOps.fit(im.convert("RGB").crop(crop_box), (w, h), method=Image.Resampling.LANCZOS, centering=centering)


# ---------------------------------------------------------------------------
# 8 Distinct Stylization Engines
# ---------------------------------------------------------------------------

def _backlit_acrylic_menu(w: int, h: int, center_rgb: tuple[int, int, int], edge_rgb: tuple[int, int, int], tube_bands: int = 3, grime: float = 0.08) -> Image.Image:
    """Milky Shinjuku acrylic light-box with realistic fluorescent tubes & subtle dust."""
    xs = np.linspace(-1.0, 1.0, w)[None, :]
    ys = np.linspace(-1.0, 1.0, h)[:, None]
    rad = np.clip((xs * xs * 0.45 + ys * ys * 0.72), 0.0, 1.0)
    tubes = 0.5 + 0.5 * np.cos(ys * math.pi * float(tube_bands))
    t = np.clip(rad * 0.65 - tubes * 0.14, 0.0, 1.0)
    rgb = np.array(center_rgb, dtype=np.float32)[None, None, :] * (1.0 - t[:, :, None]) + np.array(edge_rgb, dtype=np.float32)[None, None, :] * t[:, :, None]
    rng = np.random.default_rng(42)
    noise = rng.normal(0.0, grime * 255.0, (h, w, 1))
    rgb = np.clip(rgb + noise, 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _risograph_halftone(im: Image.Image, paper_rgb: tuple[int, int, int], ink1_rgb: tuple[int, int, int], ink2_rgb: tuple[int, int, int], dot_step: int = 8) -> Image.Image:
    """Genuine 2-color misregistered CMYK risograph angled halftone screenprint + paper grain."""
    w, h = im.size
    arr = np.asarray(ImageEnhance.Contrast(im.convert("RGB")).enhance(1.55), dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    lo, hi = np.percentile(lum, [6, 94])
    lum = np.clip((lum - lo) / max(0.2, hi - lo), 0.0, 1.0)

    # Misregistered grid dots for shadow ink1 and highlight/mid ink2
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # 15 deg rotated halftone grid for ink1
    c15, s15 = math.cos(0.26), math.sin(0.26)
    u1 = ((xx * c15 - yy * s15) % dot_step) / dot_step - 0.5
    v1 = ((xx * s15 + yy * c15) % dot_step) / dot_step - 0.5
    d1 = np.sqrt(u1 * u1 + v1 * v1)
    r1 = np.clip((1.0 - lum) * 0.62, 0.0, 0.55)
    mask1 = (d1 < r1).astype(np.float32)

    # 45 deg shifted halftone grid for ink2 (misregistered by 3px!)
    xx2, yy2 = xx - 3.0, yy + 2.0
    c45, s45 = math.cos(0.78), math.sin(0.78)
    u2 = ((xx2 * c45 - yy2 * s45) % dot_step) / dot_step - 0.5
    v2 = ((xx2 * s45 + yy2 * c45) % dot_step) / dot_step - 0.5
    d2 = np.sqrt(u2 * u2 + v2 * v2)
    # Midtone warm/cyan dot concentration
    mid = np.clip(1.0 - np.abs(lum - 0.48) * 1.9, 0.0, 1.0)
    mask2 = (d2 < mid * 0.54).astype(np.float32)

    paper = np.array(paper_rgb, dtype=np.float32) / 255.0
    i1 = np.array(ink1_rgb, dtype=np.float32) / 255.0
    i2 = np.array(ink2_rgb, dtype=np.float32) / 255.0
    rng = np.random.default_rng(17)
    grain = rng.normal(0.0, 0.025, (h, w, 1)).astype(np.float32)

    out = paper[None, None, :] + grain
    out = out * (1.0 - mask2[:, :, None] * 0.78) + i2[None, None, :] * (mask2[:, :, None] * 0.78)
    out = out * (1.0 - mask1[:, :, None] * 0.88) + i1[None, None, :] * (mask1[:, :, None] * 0.88)
    rgba = np.dstack([(np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def _chrome_gradient_text(img: Image.Image, xy: tuple[float, float], text: str, size: int, font_key: str,
                          top_col: tuple[int, int, int], mid_col: tuple[int, int, int], bot_col: tuple[int, int, int],
                          stroke_col: tuple[int, int, int, int] = (12, 18, 48, 255), shadow_off: tuple[int, int] = (5, 5),
                          shadow_col: tuple[int, int, int, int] = (255, 42, 148, 235), anchor: str = "mm") -> None:
    """Y2K liquid metallic chrome beveled gradient text."""
    w, h = img.size
    font = get_font(font_key, size)
    # Shadow + outer dark chrome stroke
    draw_text(img, (xy[0] + shadow_off[0], xy[1] + shadow_off[1]), text, size, font_key, shadow_col, anchor=anchor)
    draw_text(img, xy, text, size, font_key, stroke_col, anchor=anchor, stroke_width=5, stroke_fill=stroke_col)
    # Render white alpha glyph mask
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).text(xy, text, font=font, fill=255, anchor=anchor)
    bbox = mask.getbbox()
    if not bbox:
        return
    y0, y1 = bbox[1], max(bbox[1] + 1, bbox[3])
    grad = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    ys = np.linspace(0.0, 1.0, y1 - y0)
    for idx_y, t in enumerate(ys):
        if t < 0.45:
            u = t / 0.45
            col = [int(top_col[c] * (1 - u) + mid_col[c] * u) for c in range(3)]
        elif t < 0.54:
            col = [255, 255, 255]  # Crisp horizon specular chrome reflection line!
        else:
            u = (t - 0.54) / 0.46
            col = [int(bot_col[c] * (1 - u) + top_col[c] * u) for c in range(3)]
        arr[y0 + idx_y, :, :3] = col
        arr[y0 + idx_y, :, 3] = 255
    grad = Image.fromarray(arr, "RGBA")
    grad.putalpha(mask)
    img.alpha_composite(grad)


def _noir_film_grade(im: Image.Image, accent_rgb: tuple[int, int, int]) -> Image.Image:
    """Wong Kar-wai stark silver-black high-contrast monochrome + selective neon highlight color-pop + 35mm grain."""
    w, h = im.size
    arr = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    lo, hi = np.percentile(lum, [10, 94])
    lum = np.clip((lum - lo) / max(0.2, hi - lo), 0.0, 1.0)
    # Crush shadows & boost silver highlights (S-curve)
    silver = (lum ** 1.25)[:, :, None] * np.array([0.92, 0.94, 0.98], dtype=np.float32)[None, None, :]
    # Extract vivid highlights for selective accent bloom
    acc_mask = np.clip((lum - 0.52) / 0.38, 0.0, 1.0)[:, :, None]
    acc = np.array(accent_rgb, dtype=np.float32) / 255.0
    out = silver * (1.0 - acc_mask * 0.65) + acc[None, None, :] * (acc_mask * 0.85)
    rng = np.random.default_rng(707)
    out = np.clip(out + rng.normal(0.0, 0.032, (h, w, 1)), 0.0, 1.0)
    return Image.fromarray(np.dstack([(out * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _washi_woodblock_grade(im: Image.Image) -> Image.Image:
    """Authentic fibrous warm washi-paper woodblock print retaining fine original Ukiyo-e carving lines."""
    w, h = im.size
    warm = ImageEnhance.Contrast(im.convert("RGB")).enhance(1.22)
    arr = np.asarray(warm, dtype=np.float32) / 255.0
    rng = np.random.default_rng(808)
    # Horizontal & vertical natural mulberry washi paper fibers
    fib_x = rng.normal(0.0, 0.018, (h, 1, 1))
    fib_y = rng.normal(0.0, 0.015, (1, w, 1))
    paper_tint = np.array([1.02, 0.98, 0.90], dtype=np.float32)[None, None, :]
    out = np.clip(arr * paper_tint + fib_x + fib_y, 0.0, 1.0)
    return Image.fromarray(np.dstack([(out * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _cyanotype_blueprint(im: Image.Image) -> Image.Image:
    """High-pass Sobel technical white wireframe extraction over Prussian drafting blue + engineering grid."""
    w, h = im.size
    lum = np.asarray(im.convert("L"), dtype=np.float32) / 255.0
    pad = np.pad(lum, 1, mode="edge")
    gx = -pad[:-2, :-2] + pad[:-2, 2:] - 2 * pad[1:-1, :-2] + 2 * pad[1:-1, 2:] - pad[2:, :-2] + pad[2:, 2:]
    gy = -pad[:-2, :-2] - 2 * pad[:-2, 1:-1] - pad[:-2, 2:] + pad[2:, :-2] + 2 * pad[2:, 1:-1] + pad[2:, 2:]
    edge = np.clip((np.sqrt(gx * gx + gy * gy) - 0.06) / 0.22, 0.0, 1.0)
    bg = np.array([10, 44, 94], dtype=np.float32)[None, None, :] / 255.0
    ink_fill = np.array([22, 82, 148], dtype=np.float32)[None, None, :] / 255.0 * (1.0 - lum[:, :, None])
    wire = np.array([218, 248, 255], dtype=np.float32)[None, None, :] / 255.0 * edge[:, :, None]
    out = np.clip(bg + ink_fill * 0.45 + wire * 0.92, 0.0, 1.0)
    img = Image.fromarray(np.dstack([(out * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")
    d = ImageDraw.Draw(img)
    for x in range(0, w, 32):
        d.line([(x, 0), (x, h)], fill=(120, 210, 255, 36 if x % 128 else 72), width=1)
    for y in range(0, h, 32):
        d.line([(0, y), (w, y)], fill=(120, 210, 255, 36 if y % 128 else 72), width=1)
    return img


def _glitch_pixelsort(im: Image.Image, seed: int = 11) -> Image.Image:
    """VHS tracking horizontal shear + RGB channel split + vertical pixel-sort melt columns."""
    w, h = im.size
    arr = np.asarray(ImageEnhance.Contrast(im.convert("RGB")).enhance(1.55), dtype=np.uint8).copy()
    rng = random.Random(seed)
    # Vertical pixel-sort columns on bright streaks
    for _ in range(18):
        x0 = rng.randint(12, w - 28)
        bw = rng.randint(4, 14)
        y0 = rng.randint(0, h // 2)
        y1 = rng.randint(h // 2, h)
        blk = arr[y0:y1, x0:x0 + bw]
        order = np.argsort(blk.mean(axis=2), axis=0)
        for ci in range(bw):
            blk[:, ci] = blk[order[:, ci], ci]
        arr[y0:y1, x0:x0 + bw] = blk
    # RGB shift + horizontal VHS shear bands
    r_ch = np.roll(arr[:, :, 0], 7, axis=1)
    b_ch = np.roll(arr[:, :, 2], -7, axis=1)
    arr[:, :, 0] = r_ch
    arr[:, :, 2] = b_ch
    out = Image.fromarray(np.dstack([arr, np.full((h, w), 255, dtype=np.uint8)]), "RGBA")
    for _ in range(9):
        y0 = rng.randint(8, h - 24)
        bh = rng.randint(4, 14)
        dx = rng.choice([-1, 1]) * rng.randint(8, 22)
        strip = out.crop((0, y0, w, min(h, y0 + bh)))
        out.paste(strip, (dx, y0))
    return out


def _anime_cel_shinkai(im: Image.Image, palette_4: list[tuple[int, int, int]]) -> Image.Image:
    """Dedicated Makoto Shinkai twilight pastel anime cel render (used strictly for HORIZON slot 13)."""
    w, h = im.size
    flat = im.convert("RGB").resize((max(64, int(w * 0.65)), max(64, int(h * 0.65))), Image.Resampling.BILINEAR)
    flat = flat.filter(ImageFilter.MedianFilter(size=5)).filter(ImageFilter.SMOOTH_MORE).resize((w, h), Image.Resampling.LANCZOS)
    lum = np.asarray(flat.convert("L"), dtype=np.float32) / 255.0
    lo, hi = np.percentile(lum, [8, 95])
    lum = np.clip((lum - lo) / max(0.18, hi - lo), 0.0, 1.0)
    t_val = 0.75 * np.clip(np.floor(lum * 4.5 + 0.35) / 4.5, 0.0, 1.0) + 0.25 * lum
    stops = np.array(palette_4, dtype=np.float32) / 255.0
    pos = t_val * 3.0
    i0 = np.clip(np.floor(pos).astype(np.int32), 0, 2)
    f = (pos - i0)[:, :, None]
    mapped = stops[i0] * (1 - f) + stops[i0 + 1] * f
    return Image.fromarray(np.dstack([(np.clip(mapped, 0, 1) * 255).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _feather_left(w: int, h: int, p0: float = 0.04, p1: float = 0.36) -> Image.Image:
    xs = np.linspace(0.0, 1.0, w)[None, :]
    t = np.clip((xs - p0) / max(1e-4, p1 - p0), 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t)
    return Image.fromarray(np.repeat((t * 255.0).astype(np.uint8), h, axis=0), "L")


def _draw_sparkles(img: Image.Image, specs: list[tuple[int, int, int]], color: tuple[int, int, int, int]) -> None:
    d = ImageDraw.Draw(img)
    for cx, cy, r in specs:
        rw = max(2, int(r * 0.20))
        d.polygon([(cx, cy - r), (cx + rw, cy - rw), (cx + r, cy), (cx + rw, cy + rw), (cx, cy + r), (cx - rw, cy + rw), (cx - r, cy), (cx - rw, cy - rw)], fill=color)


def _hazard_tape(img: Image.Image, rect: tuple[int, int, int, int], c1: tuple[int, int, int, int], c2: tuple[int, int, int, int], sw: int = 16) -> None:
    x0, y0, x1, y1 = rect
    strip = Image.new("RGBA", (x1 - x0, y1 - y0), c2)
    sd = ImageDraw.Draw(strip)
    h = y1 - y0
    for xx in range(-h * 2, (x1 - x0) + h * 2, sw * 2):
        sd.polygon([(xx, h), (xx + sw, h), (xx + sw + h, 0), (xx + h, 0)], fill=c1)
    img.alpha_composite(strip, (x0, y0))


# ---------------------------------------------------------------------------
# 14 Distinct Stylized Poster Builders
# ---------------------------------------------------------------------------

def build_slot_00_izakaya_menu() -> Image.Image:
    """0: Shinjuku Calligraphic Backlit Izakaya Menu Lightbox (Pure Typographic & Ink Acrylic, NO Photo)."""
    w, h = 768, 512
    img = _backlit_acrylic_menu(w, h, (254, 248, 232), (226, 214, 192), tube_bands=3, grime=0.05)
    d = ImageDraw.Draw(img)
    # Traditional Shinjuku red-lacquer outer box frame & stepped inner rule
    d.rectangle((0, 0, w - 1, h - 1), outline=(28, 22, 24, 255), width=10)
    d.rectangle((14, 14, w - 15, h - 15), outline=(198, 28, 38, 240), width=4)
    for cx, cy in [(26, 26), (w - 42, 26), (26, h - 42), (w - 42, h - 42)]:
        d.rectangle((cx, cy, cx + 16, cy + 16), fill=(198, 28, 38, 240))

    # Left vertical calligraphy column + giant seal
    d.line([(248, 28), (248, h - 68)], fill=(42, 34, 32, 160), width=3)
    draw_vertical_text(img, 128, 86, 86, "深夜熱湯", 76, "yujiboku_jp", (24, 20, 22, 255))
    d.rounded_rectangle((36, 36, 88, 88), radius=6, fill=(198, 28, 38, 250))
    draw_text(img, (62, 62), "極", 36, "yujiboku_jp", (255, 248, 228, 255))
    draw_vertical_text(img, 48, 130, 32, "深夜営業", 22, "rocknroll_jp", (198, 28, 38, 255))

    # Right multi-color Shinjuku menu price columns (豚骨拉麺 680円 / 生ビール 180円 / ハイボール 150円)
    d.rectangle((272, 32, w - 34, 88), fill=(198, 28, 38, 250))
    draw_text(img, ((272 + w - 34) * 0.5, 60), "名代 豚骨拉麺・酒場 18F", 28, "dela_jp", (255, 248, 224, 255))

    rows = [
        (108, "豚骨拉麺", "680円", (24, 20, 22), (198, 28, 38)),
        (194, "生ビール", "180円", (20, 96, 178), (20, 96, 178)),
        (280, "ハイボール", "150円", (24, 20, 22), (198, 28, 38)),
    ]
    for ry, item_txt, price_txt, col_l, col_p in rows:
        draw_text(img, (282, ry + 34), item_txt, 42, "dela_jp", (*col_l, 255), anchor="lm")
        draw_text(img, (w - 42, ry + 34), price_txt, 48, "dela_jp", (*col_p, 255), anchor="rm")
        d.line([(276, ry + 76), (w - 38, ry + 76)], fill=(60, 52, 48, 120), width=2)

    d.rectangle((28, h - 62, w - 28, h - 24), fill=(24, 22, 24, 255))
    draw_text(img, (w * 0.5, h - 43), "AFTER SHIFT KITCHEN  //  OPEN 22:00 - 05:00  //  年中無休", 18, "dotgothic_jp", (248, 236, 210, 255))
    return img


def build_slot_01_risograph_zine() -> Image.Image:
    """1: 2-Color Misregistered Risograph Halftone Manga Zine (Cream Newsprint + Cyan/Magenta Dots)."""
    w, h = 768, 512
    img = Image.new("RGBA", (w, h), (246, 240, 224, 255))
    moto = _load_cc0_photo("cyberpunk_industrial", 430, h - 32, centering=(0.45, 0.35))
    riso = _risograph_halftone(moto, (246, 240, 224), (18, 34, 108), (242, 34, 118), dot_step=7)
    img.alpha_composite(riso, (w - 446, 16))

    d = ImageDraw.Draw(img)
    # Misregistered risograph yellow splash polygon behind type
    d.polygon([(20, 22), (374, 22), (344, 490), (20, 490)], fill=(252, 232, 42, 230))
    d.rectangle((24, 26, 378, 494), outline=(18, 34, 108, 255), width=4)
    d.rectangle((w - 446, 16, w - 16, h - 16), outline=(242, 34, 118, 255), width=4)

    # Misregistered cyan/magenta offset headline
    draw_text(img, (44, 88), "まんが", 58, "potta_jp", (0, 188, 236, 220), anchor="lm")
    draw_text(img, (38, 84), "まんが", 58, "potta_jp", (242, 34, 118, 255), anchor="lm")
    draw_text(img, (38, 174), "SIDE", 74, "anton", (18, 34, 108, 255), anchor="lm", shadow=(5, 5, (0, 188, 236, 230)))
    draw_text(img, (38, 256), "ROADS", 58, "bungee_shade", (242, 34, 118, 255), anchor="lm")
    draw_text(img, (38, 336), "空港書局 · 同人誌 3F-5F", 20, "dela_jp", (18, 34, 108, 255), anchor="lm")

    d.rectangle((36, 386, 326, 434), fill=(18, 34, 108, 255))
    draw_text(img, (181, 410), "RISO PRINT ARCHIVE // SEC-18", 16, "chakra_th", (252, 232, 42, 255))
    d.rectangle((0, 0, w - 1, h - 1), outline=(18, 34, 108, 255), width=8)
    return img


def build_slot_02_y2k_chrome() -> Image.Image:
    """2: Y2K Liquid Chrome & Glossy Pop-Soda Commercial (Metallic Bevel + High-Gloss Cans)."""
    w, h = 768, 512
    # Deep electric cobalt -> glowing cyan glossy background + high-gloss beverage cans
    xs = np.linspace(0, 1, w)[None, :]
    ys = np.linspace(0, 1, h)[:, None]
    t = np.clip(xs * 0.6 + ys * 0.5, 0, 1)
    bg_rgb = (np.array([10, 28, 104]) * (1 - t[:, :, None]) + np.array([14, 184, 242]) * t[:, :, None]).astype(np.uint8)
    img = Image.fromarray(np.dstack([bg_rgb, np.full((h, w), 255, dtype=np.uint8)]), "RGBA")

    cans = _load_backup_crop("commercial_adverts.png", (0, 512, 768, 820), 480, h, centering=(0.55, 0.50))
    gloss = ImageEnhance.Contrast(ImageEnhance.Color(cans).enhance(1.68)).enhance(1.38)
    gloss_rgba = gloss.convert("RGBA")
    gloss_rgba.putalpha(_feather_left(480, h, 0.04, 0.36))
    img.alpha_composite(gloss_rgba, (w - 480, 0))

    # Y2K liquid silver-cyan vector swoosh ribbons
    sw = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sw)
    sd.ellipse((-120, 290, 580, 620), outline=(176, 250, 255, 220), width=10)
    sd.ellipse((-80, 320, 540, 590), outline=(255, 82, 188, 190), width=5)
    img.alpha_composite(sw)

    # Metallic liquid chrome headline
    _chrome_gradient_text(img, (44, 128), "TIDE", 88, "fugaz", (245, 252, 255), (92, 226, 255), (16, 48, 146), anchor="lm")
    _chrome_gradient_text(img, (152, 222), "POP!", 88, "fugaz", (255, 250, 255), (255, 138, 224), (168, 18, 98), anchor="lm")
    draw_text(img, (44, 324), "潮汽電飲", 44, "potta_jp", (255, 255, 255, 255), anchor="lm", stroke_width=4, stroke_fill=(12, 26, 92, 255))

    d = ImageDraw.Draw(img)
    # Iridescent holographic foil price sticker
    d.ellipse((46, 376, 154, 484), fill=(210, 252, 255, 245), outline=(255, 255, 255, 255), width=4)
    draw_text(img, (100, 418), "150円", 28, "dela_jp", (16, 28, 98, 255))
    draw_text(img, (100, 452), "Y2K SODA", 12, "chakra_th", (222, 24, 118, 255))
    d.rounded_rectangle((176, 408, 410, 452), radius=20, fill=(14, 24, 88, 230), outline=(120, 246, 255, 235), width=2)
    draw_text(img, (293, 430), "HYPER-FIZZ // ZERO", 16, "chakra_th", (180, 255, 255, 255))
    d.rectangle((0, 0, w - 1, h - 1), outline=(16, 44, 128, 255), width=6)
    return img


def build_slot_03_swiss_led_transit() -> Image.Image:
    """3: Minimalist Swiss LED Transit Wayfinding Schematic (Pure Architectural Vector Sign, NO Photo)."""
    w, h = 768, 512
    img = Image.new("RGBA", (w, h), (10, 18, 34, 255))
    d = ImageDraw.Draw(img)
    # Fine LED grid background rules
    for y in range(0, h, 32):
        d.line([(0, y), (w, y)], fill=(24, 42, 74, 255), width=1)
    for x in range(0, w, 64):
        d.line([(x, 0), (x, h)], fill=(24, 42, 74, 255), width=1)

    # Top Swiss color bar + big route badge
    d.rectangle((0, 0, 138, 128), fill=(255, 112, 24, 255))
    draw_text(img, (69, 64), "08", 68, "bungee", (10, 18, 34, 255))
    draw_text(img, (166, 48), "SKY FERRY LINE", 34, "unbounded", (255, 255, 255, 255), anchor="lm")
    draw_text(img, (166, 98), "夜航渡輪 // SHORE TRANSIT", 28, "dela_jp", (56, 232, 255, 255), anchor="lm")
    d.line([(0, 128), (w, 128)], fill=(56, 232, 255, 240), width=4)

    # Clean isometric geometric route schematic diagram
    d.line([(56, 246), (220, 246), (310, 310), (530, 310), (620, 246), (712, 246)], fill=(56, 232, 255, 245), width=8)
    for sx, sy, lbl, act in [(68, 246, "PIER 08", True), (220, 246, "HARBOR W", False), (380, 310, "DOCK 12", False), (530, 310, "BAY-9", False), (700, 246, "SKYHUB", False)]:
        col = (255, 112, 24, 255) if act else (244, 250, 255, 255)
        d.ellipse((sx - 14, sy - 14, sx + 14, sy + 14), fill=col, outline=(10, 18, 34, 255), width=4)
        draw_text(img, (sx, sy - 34 if sy < 270 else sy + 34), lbl, 16, "chakra_th", (220, 238, 255, 240))

    # Bottom tabular departure schedule
    d.rectangle((28, 376, w - 28, h - 26), fill=(16, 28, 52, 255), outline=(56, 232, 255, 180), width=2)
    draw_text(img, (52, 412), "DEP 00:02   |   GATE B-08   |   ON TIME", 22, "dotgothic_jp", (56, 232, 255, 255), anchor="lm")
    draw_text(img, (52, 456), "NEXT VESSEL: NIVALIS EXPRESS  >>>", 18, "chakra_th", (255, 168, 72, 255), anchor="lm")
    draw_text(img, (w - 48, 434), ">>>", 42, "bungee", (255, 112, 24, 255), anchor="rm")
    d.rectangle((0, 0, w - 1, h - 1), outline=(56, 232, 255, 220), width=6)
    return img


def build_slot_04_tenant_directory() -> Image.Image:
    """4 (768x432): Shinjuku Multi-Tenant Glowing Acrylic Directory (5F/4F/3F/2F Architectural Mullion Box)."""
    w, h = 768, 432
    img = Image.new("RGBA", (w, h), (22, 26, 32, 255))
    panes = [
        (16, "5F", "サイバーバー 蒼", "SKY LOUNGE // 20-05H", (166, 246, 255), (96, 214, 238), (14, 26, 48)),
        (116, "4F", "夜班印房", "DUSK PRESS // 24H", (255, 186, 224), (242, 108, 178), (28, 14, 34)),
        (216, "3F", "まんが喫茶 24H", "NET & COMIC ROOM", (255, 246, 152), (242, 214, 58), (26, 24, 14)),
        (316, "2F", "電脳デザイン室", "HOLO GRAPHICS // 12F", (248, 244, 232), (218, 212, 198), (24, 24, 28)),
    ]
    for y0, fl, jp, en, c_mid, c_edge, fg in panes:
        pane = _backlit_acrylic_menu(w - 32, 86, c_mid, c_edge, tube_bands=1, grime=0.04)
        img.alpha_composite(pane, (16, y0))
        d = ImageDraw.Draw(img)
        d.rectangle((16, y0, w - 17, y0 + 85), outline=(38, 42, 48, 255), width=3)
        d.rectangle((22, y0 + 6, 118, y0 + 79), fill=(*fg, 245))
        draw_text(img, (70, y0 + 42), fl, 40, "bebas", (255, 255, 255, 255))
        draw_text(img, (138, y0 + 42), jp, 38, "rocknroll_jp", (*fg, 255), anchor="lm")
        draw_text(img, (w - 32, y0 + 42), en, 17, "chakra_th", (*fg, 225), anchor="rm")
    return img


def build_slot_05_outrun_synthwave() -> Image.Image:
    """5 (768x432): 80s Outrun Synthwave Laser Grid & Horizontally-Sliced Neon Sunset (TONEJET)."""
    w, h = 768, 432
    # Deep synthwave starfield horizon (top 58%)
    ys = np.linspace(0, 1, h)[:, None]
    horizon_y = 248
    sky = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(horizon_y):
        t = y / float(horizon_y)
        sky[y, :, :3] = [int(14 * (1 - t) + 128 * t), int(8 * (1 - t) + 22 * t), int(38 * (1 - t) + 92 * t)]
    sky[:, :, 3] = 255
    sky[horizon_y:, :, :3] = [10, 8, 28]
    img = Image.fromarray(sky, "RGBA")
    d = ImageDraw.Draw(img)

    # Stars in upper sky
    rng = random.Random(505)
    for _ in range(48):
        d.point((rng.randint(10, w - 10), rng.randint(8, 170)), fill=(255, 240, 255, rng.randint(140, 240)))

    # Sliced neon Outrun sun behind vinyl turntable silhouette
    sun_x, sun_y, sun_r = 560, 182, 118
    for sy in range(sun_y - sun_r, horizon_y):
        dy = sy - sun_y
        if abs(dy) > sun_r:
            continue
        # Horizontal scanline cuts widening near bottom
        if sy > sun_y - 10 and (sy % 14) < (sy - (sun_y - 10)) // 18 + 3:
            continue
        hw = int(math.sqrt(max(0, sun_r * sun_r - dy * dy)))
        u = (sy - (sun_y - sun_r)) / float(sun_r * 2)
        col = (255, int(234 * (1 - u) + 34 * u), int(58 * (1 - u) + 132 * u), 255)
        d.line([(sun_x - hw, sy), (sun_x + hw, sy)], fill=col)

    # 3D perspective cyan laser floor grid
    d.line([(0, horizon_y), (w, horizon_y)], fill=(255, 58, 178, 255), width=4)
    for gx in range(-600, w + 620, 64):
        d.line([(w * 0.56 + (gx - w * 0.56) * 0.14, horizon_y), (gx, h)], fill=(42, 236, 255, 210), width=2)
    for k in range(1, 9):
        gy = horizon_y + int(((k / 8.0) ** 1.8) * (h - horizon_y))
        d.line([(0, gy), (w, gy)], fill=(42, 236, 255, 190), width=2)

    # Styled Outrun wireframe vinyl disc + tonearm silhouette on right
    d.ellipse((460, 146, 660, 346), fill=(18, 12, 40, 210), outline=(42, 236, 255, 255), width=4)
    for gr in (34, 58, 82):
        d.ellipse((560 - gr, 246 - gr, 560 + gr, 246 + gr), outline=(255, 58, 178, 185), width=2)
    d.ellipse((546, 232, 574, 260), fill=(255, 224, 68, 255))

    _chrome_gradient_text(img, (34, 108), "TONEJET", 62, "bungee", (255, 248, 255), (68, 244, 255), (255, 48, 168), anchor="lm")
    draw_text(img, (36, 188), "노래방", 36, "blackhan_kr", (255, 228, 72, 255), anchor="lm", stroke_width=2, stroke_fill=(14, 8, 32, 255))
    draw_text(img, (158, 188), "夜播唱片", 32, "zcool_qingke", (68, 244, 255, 255), anchor="lm", stroke_width=2, stroke_fill=(14, 8, 32, 255))

    for bi, bh in enumerate([16, 36, 24, 48, 30, 42, 20, 34]):
        d.rectangle((36 + bi * 20, 324 - bh, 50 + bi * 20, 324), fill=(255, 58, 178, 245) if bi % 2 == 0 else (42, 236, 255, 245))
    draw_text(img, (36, 376), "SYNTHWAVE FM 98.4  //  23:00-05:00", 18, "chakra_th", (255, 244, 255, 240), anchor="lm")
    d.rectangle((0, 0, w - 1, h - 1), outline=(255, 58, 178, 235), width=6)
    return img


def build_slot_06_showa_gouache() -> Image.Image:
    """6 (448x768): Rich Showa-Pop Citrus Soda Poster (sunburst rays + cel citrus cocktail photo + massive extruded 金露果飲)."""
    w, h = 448, 768
    # Rich tangerine-to-deep-amber sunburst radial background
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    t = np.clip(yy / float(h - 1), 0.0, 1.0)
    c0 = np.array([255, 168, 38], dtype=np.float32)[None, None, :]
    c1 = np.array([224, 72, 24], dtype=np.float32)[None, None, :]
    rgb = np.clip(c0 * (1.0 - t[:, :, None]) + c1 * t[:, :, None], 0, 255).astype(np.uint8)
    img = Image.fromarray(np.dstack([rgb, np.full((h, w), 255, dtype=np.uint8)]), "RGBA")
    d = ImageDraw.Draw(img)
    cx_r, cy_r = w // 2, 290
    for a in range(0, 360, 20):
        a0, a1 = math.radians(a), math.radians(a + 9)
        d.polygon([(cx_r, cy_r), (cx_r + int(600 * math.cos(a0)), cy_r + int(600 * math.sin(a0))),
                   (cx_r + int(600 * math.cos(a1)), cy_r + int(600 * math.sin(a1)))], fill=(255, 224, 96, 68))

    # Top full-bleed crimson header strip
    d.rectangle((0, 0, w, 108), fill=(196, 32, 24, 255))
    d.line([(0, 108), (w, 108)], fill=(28, 16, 12, 255), width=6)
    draw_text(img, (w * 0.5, 42), "純正果汁 100%", 40, "dela_jp", (255, 244, 206, 255), stroke_width=2, stroke_fill=(32, 12, 10, 255))
    draw_text(img, (w * 0.5, 84), "GOLD ORCHARD · 12F", 18, "chakra_th", (255, 218, 92, 255))

    # Stylized cel-comic glowing drink photo framed in crisp cream vintage mat + sparkling bubbles
    drink_src = _load_cc0_photo("cocktails_neon_photo", 360, 320, centering=(0.5, 0.45))
    drink_cel = ImageEnhance.Contrast(ImageEnhance.Color(drink_src).enhance(1.65)).enhance(1.45).convert("RGBA")
    d.rectangle((36, 134, w - 36, 466), fill=(252, 242, 214, 255), outline=(28, 16, 12, 255), width=6)
    img.alpha_composite(drink_cel.crop((0, 0, w - 88, 304)), (44, 142))
    d = ImageDraw.Draw(img)
    # Crisp citrus slice stamp + fizz bubbles
    for bx, by, br in [(78, 178, 14), (368, 212, 18), (98, 418, 12)]:
        d.ellipse((bx - br, by - br, bx + br, by + br), fill=(255, 232, 118, 210), outline=(255, 252, 240, 255), width=3)
    # Crimson starburst badge "生搾り" overlapping top-right corner of photo frame
    pts = []
    scx, scy = w - 82, 164
    for k in range(24):
        ang = k * math.pi / 12.0
        rad = 62 if (k % 2 == 0) else 44
        pts.append((scx + rad * math.cos(ang), scy + rad * math.sin(ang)))
    d.polygon(pts, fill=(255, 224, 42, 255), outline=(28, 14, 10, 255), width=4)
    draw_text(img, (scx, scy), "生搾り", 26, "potta_jp", (196, 28, 22, 255))

    # MASSIVE bold extruded 金露果飲 slamming across lower canvas
    draw_text(img, (w * 0.5 + 6, 548 + 6), "金露果飲", 96, "potta_jp", (28, 14, 10, 255), stroke_width=6, stroke_fill=(28, 14, 10, 255))
    draw_text(img, (w * 0.5, 548), "金露果飲", 96, "potta_jp", (255, 246, 214, 255), stroke_width=5, stroke_fill=(152, 24, 18, 255))

    d.rectangle((0, 616, w, 666), fill=(24, 16, 14, 255))
    draw_text(img, (w * 0.5, 641), "昭和純喫茶 · 生搾りソーダ · 24H", 22, "rocknroll_jp", (255, 224, 112, 255))

    d.rectangle((22, 682, w - 22, h - 18), fill=(18, 134, 122, 255), outline=(28, 16, 12, 255), width=5)
    draw_text(img, (118, 716), "¥320", 46, "bungee", (255, 244, 208, 255))
    draw_text(img, (304, 716), "夜市東口 12F", 26, "dela_jp", (255, 228, 86, 255))
    d.rectangle((0, 0, w - 1, h - 1), outline=(28, 16, 12, 255), width=8)
    return img


def build_slot_07_noir_editorial() -> Image.Image:
    """7 (448x768): Wong Kar-wai Monochrome Noir + Selective Crimson-Gold Film Poster (玉座劇場)."""
    w, h = 448, 768
    img = Image.new("RGBA", (w, h), (10, 10, 12, 255))
    port = _load_cc0_photo("audio_neon_portrait", w - 40, 500, centering=(0.5, 0.25))
    noir = _noir_film_grade(port, (224, 34, 68))
    img.alpha_composite(noir, (20, 118))

    d = ImageDraw.Draw(img)
    # Thin luxury editorial gold hairline border + subtle Japanese obi strip
    d.rectangle((20, 118, w - 20, 618), outline=(218, 178, 92, 210), width=2)
    draw_text(img, (w * 0.5, 50), "MIDNIGHT STAGE", 24, "syne", (245, 240, 232, 255))
    draw_text(img, (w * 0.5, 88), "A C T   I V   / /   1 4 F   C A B A R E T", 14, "chakra_th", (218, 178, 92, 230))

    # Vertical crimson editorial obi bar right-margin carrying traditional calligraphy
    d.rectangle((w - 106, 146, w - 34, 536), fill=(198, 24, 48, 232))
    draw_vertical_text(img, w - 70, 198, 76, "玉座劇場", 56, "yujiboku_jp", (255, 246, 228, 255))

    d.line([(28, 646), (w - 28, 646)], fill=(218, 178, 92, 200), width=2)
    draw_text(img, (w * 0.5, 688), "今夜開演  ·  22:00", 28, "yujiboku_jp", (245, 240, 232, 255))
    draw_text(img, (w * 0.5, 730), "35MM NOIR REVUE  //  SECTOR 18", 13, "chakra_th", (218, 178, 92, 220))
    d.rectangle((0, 0, w - 1, h - 1), outline=(24, 22, 24, 255), width=6)
    return img


def build_slot_08_ukiyoe_oscilloscope() -> Image.Image:
    """8 (896x504): Full-Bleed High-Contrast Neo-Ukiyo-e Broadcast Poster + Bold Wave Typography + Crimson Sun."""
    w, h = 896, 504
    wave_raw = _load_backup_crop("market_campaigns.png", (336, 1744, 868, 2070), w, h - 104, centering=(0.55, 0.50))
    # Punch up Prussian blue contrast & warm woodblock ivory highlights
    arr = np.asarray(ImageEnhance.Contrast(ImageEnhance.Color(wave_raw).enhance(1.55)).enhance(1.38), dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    # Dark navy left vignette behind headline so giant typography pops razor sharp
    xs = np.linspace(0.0, 1.0, w)[None, :]
    vign = np.clip(1.0 - xs * 1.45, 0.0, 0.85)[:, :, None]
    out_rgb = arr * (1.0 - vign * 0.82) + np.array([10.0 / 255.0, 24.0 / 255.0, 56.0 / 255.0], dtype=np.float32)[None, None, :] * (vign * 0.82)
    wave_bg = Image.fromarray(np.dstack([(np.clip(out_rgb, 0.0, 1.0) * 255.0).astype(np.uint8), np.full((h - 104, w), 255, dtype=np.uint8)]), "RGBA")

    img = Image.new("RGBA", (w, h), (10, 22, 48, 255))
    img.alpha_composite(wave_bg, (0, 0))
    d = ImageDraw.Draw(img)
    # Bold vermilion Rising Sun circle in upper right sky behind breaking wave
    d.ellipse((w - 208, 26, w - 42, 192), fill=(214, 42, 36, 232), outline=(255, 244, 214, 240), width=4)
    draw_vertical_text(img, w - 125, 68, 42, "北灣", 34, "yujiboku_jp", (255, 244, 214, 255))

    # ENORMOUS NORTH + WAVE dominating upper-left edge-to-edge
    draw_text(img, (40, 96), "NORTH", 104, "anton", (255, 248, 228, 255), anchor="lm", stroke_width=4, stroke_fill=(10, 22, 52, 255), shadow=(7, 7, (10, 22, 52, 240)))
    draw_text(img, (40, 206), "WAVE", 106, "bungee", (255, 72, 54, 255), anchor="lm", stroke_width=5, stroke_fill=(255, 246, 224, 255), shadow=(7, 7, (10, 22, 52, 240)))
    draw_text(img, (42, 306), "北灣通訊  //  港灣FM", 40, "yujiboku_jp", (118, 244, 255, 255), anchor="lm", stroke_width=3, stroke_fill=(10, 22, 48, 255))

    # Glowing red ON AIR pill at mid-left
    d.rounded_rectangle((42, 342, 238, 384), radius=6, fill=(214, 38, 38, 255), outline=(255, 224, 168, 255), width=2)
    draw_text(img, (140, 363), "● AIR TRAFFIC FM", 18, "chakra_th", (255, 248, 236, 255))

    # Full-width dark glass oscilloscope strip at bottom
    d.rectangle((0, h - 108, w, h), fill=(8, 18, 40, 255))
    d.line([(0, h - 108), (w, h - 108)], fill=(0, 238, 255, 255), width=5)
    pts2 = [(28 + xi * 8, h - 54 + int(22 * math.cos(xi * 0.65))) for xi in range(60)]
    pts1 = [(28 + xi * 8, h - 54 + int(34 * math.sin(xi * 0.48) * math.sin(xi * 0.08))) for xi in range(60)]
    d.line(pts2, fill=(255, 198, 68, 175), width=3)
    d.line(pts1, fill=(0, 242, 255, 255), width=5)

    draw_text(img, (w - 30, h - 54), "94.2 MHz", 62, "anton", (0, 242, 255, 255), anchor="rm", stroke_width=3, stroke_fill=(8, 18, 40, 255))
    d.rectangle((0, 0, w - 1, h - 1), outline=(0, 224, 255, 240), width=6)
    return img


def build_slot_09_nerv_radar() -> Image.Image:
    """9 (548x960): Evangelion / NERV Industrial Tactical Doppler Weather Terminal (HAZELINE)."""
    w, h = 548, 960
    img = Image.new("RGBA", (w, h), (10, 12, 14, 255))
    d = ImageDraw.Draw(img)
    # Fine phosphor CRT horizontal scanlines
    for y in range(0, h, 4):
        d.line([(0, y), (w, y)], fill=(18, 28, 24, 255), width=1)

    _hazard_tape(img, (0, 0, w, 28), (255, 198, 20, 255), (14, 14, 14, 255), 18)
    _hazard_tape(img, (0, h - 28, w, h), (255, 198, 20, 255), (14, 14, 14, 255), 18)

    d = ImageDraw.Draw(img)
    d.rectangle((18, 44, w - 18, 186), fill=(18, 20, 22, 255), outline=(255, 142, 24, 240), width=3)
    draw_text(img, (w * 0.5, 92), "HAZELINE // MET-09", 36, "anton", (255, 142, 24, 255))
    draw_text(img, (w * 0.5, 148), "豪雨特別警報", 44, "dela_jp", (255, 52, 42, 255))

    # Circular Green/Amber Tactical Doppler Storm Radar (pure crisp HUD telemetry!)
    cx, cy = w // 2, 434
    d.ellipse((cx - 210, cy - 210, cx + 210, cy + 210), fill=(8, 24, 18, 255), outline=(44, 242, 138, 220), width=3)
    for r in (60, 110, 160):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(44, 242, 138, 120), width=2)
    d.line([(cx - 210, cy), (cx + 210, cy)], fill=(44, 242, 138, 110), width=1)
    d.line([(cx, cy - 210), (cx, cy + 210)], fill=(44, 242, 138, 110), width=1)
    # Rotating phosphor sweep wedge
    sweep = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(sweep).pieslice((cx - 208, cy - 208, cx + 208, cy + 208), 305, 355, fill=(44, 242, 138, 86))
    img.alpha_composite(sweep)
    d = ImageDraw.Draw(img)
    d.line([(cx, cy), (cx + int(208 * math.cos(math.radians(355))), cy + int(208 * math.sin(math.radians(355))))], fill=(120, 255, 180, 245), width=3)
    # Storm cell crimson blips
    for bx, by, br in [(cx - 58, cy - 42, 22), (cx + 42, cy - 86, 16), (cx + 76, cy + 32, 18)]:
        d.ellipse((bx - br, by - br, bx + br, by + br), fill=(255, 52, 42, 190), outline=(255, 198, 20, 240), width=2)

    # Bottom industrial telemetry table
    rows = [("PRECIPITATION", "94 %", (255, 52, 42)), ("ACIDITY PH", "4.1 PH", (255, 198, 20)), ("WIND GUST", "28 KT", (44, 242, 138)), ("EVAC DECK", "12F SHELTER", (255, 198, 20))]
    for i, (k_txt, v_txt, col) in enumerate(rows):
        ry = 674 + i * 54
        d.rectangle((22, ry, w - 22, ry + 44), fill=(18, 22, 24, 255), outline=(64, 82, 76, 255), width=2)
        draw_text(img, (38, ry + 22), k_txt, 18, "dotgothic_jp", (176, 204, 192, 255), anchor="lm")
        draw_text(img, (w - 38, ry + 22), v_txt, 22, "bungee", (*col, 255), anchor="rm")
    draw_text(img, (w * 0.5, 908), "急雨注意 // 屋内連絡通路", 22, "dotgothic_jp", (255, 198, 20, 255))
    return img


def build_slot_10_cyanotype_blueprint() -> Image.Image:
    """10 (864x486): Prussian Blue Architectural Cyanotype Wireframe Blueprint (OCTANT)."""
    w, h = 864, 486
    ferry = _load_backup_crop("media_district_campaigns.png", (366, 148, 874, 382), w - 48, h - 48, centering=(0.5, 0.5))
    bp = _cyanotype_blueprint(ferry)
    img = Image.new("RGBA", (w, h), (10, 44, 94, 255))
    img.alpha_composite(bp, (24, 24))
    d = ImageDraw.Draw(img)
    d.rectangle((24, 24, w - 24, h - 24), outline=(218, 248, 255, 220), width=3)

    # Architectural title block bottom-left + compass crosshair
    d.rectangle((24, 24, 366, 248), fill=(10, 44, 94, 238), outline=(218, 248, 255, 220), width=3)
    draw_text(img, (44, 72), "OCTANT", 44, "unbounded", (255, 255, 255, 255), anchor="lm")
    draw_text(img, (44, 134), "灰港軌道航線 · 12", 28, "dela_jp", (118, 236, 255, 255), anchor="lm")
    draw_text(img, (44, 188), "PIER 12  //  SCALE 1:250", 16, "chakra_th", (218, 248, 255, 230), anchor="lm")
    draw_text(img, (44, 220), "灰港東線  //  REV. 2088", 16, "dotgothic_jp", (118, 236, 255, 230), anchor="lm")

    # Dimension tick callouts top-right
    cx, cy = w - 84, 84
    d.ellipse((cx - 32, cy - 32, cx + 32, cy + 32), outline=(218, 248, 255, 220), width=2)
    d.line([(cx - 44, cy), (cx + 44, cy)], fill=(218, 248, 255, 220), width=2)
    d.line([(cx, cy - 44), (cx, cy + 44)], fill=(218, 248, 255, 220), width=2)
    d.rectangle((w - 284, h - 64, w - 24, h - 24), fill=(10, 44, 94, 242), outline=(218, 248, 255, 220), width=2)
    draw_text(img, (w - 40, h - 44), "BLUEPRINT SPEC // SEC-12", 15, "chakra_th", (218, 248, 255, 240), anchor="rm")
    return img


def build_slot_11_glitch_pixelsort() -> Image.Image:
    """11 (864x486): Crisp High-Contrast 3-Color Silkscreen Cyberpunk Night Exhibition Poster (版刻夜場)."""
    w, h = 864, 486
    city = _load_cc0_photo("megacity_neon_night", 560, h, centering=(0.5, 0.45))
    # Razor-sharp high-contrast 3-color neon silkscreen (midnight indigo -> cyan -> hot magenta) without muddy blur
    gray = ImageOps.autocontrast(city.convert("L"), cutoff=3)
    g = np.asarray(gray, dtype=np.float32) / 255.0
    rgb = np.zeros((h, 560, 3), dtype=np.uint8)
    s_dark = np.array([12, 14, 38], dtype=np.float32)
    s_mid = np.array([0, 232, 255], dtype=np.float32)
    s_hi = np.array([255, 42, 168], dtype=np.float32)
    t1 = np.clip(g * 2.0, 0.0, 1.0)[:, :, None]
    t2 = np.clip((g - 0.5) * 2.0, 0.0, 1.0)[:, :, None]
    mapped = np.where(g[:, :, None] < 0.5, s_dark[None, None, :] * (1 - t1) + s_mid[None, None, :] * t1,
                      s_mid[None, None, :] * (1 - t2) + s_hi[None, None, :] * t2)
    # Subtle crisp phosphor scanlines every 4px
    mapped[::4, :, :] *= 0.82
    silk = Image.fromarray(np.dstack([np.clip(mapped, 0, 255).astype(np.uint8), np.full((h, 560), 255, dtype=np.uint8)]), "RGBA")

    img = Image.new("RGBA", (w, h), (10, 10, 24, 255))
    img.alpha_composite(silk, (w - 560, 0))
    d = ImageDraw.Draw(img)
    # Sharp diagonal split polygon on left
    d.polygon([(0, 0), (416, 0), (356, h), (0, h)], fill=(12, 12, 28, 255))
    d.line([(416, 0), (356, h)], fill=(0, 246, 255, 255), width=7)
    d.line([(424, 0), (364, h)], fill=(255, 42, 168, 255), width=4)

    draw_text(img, (26, 76), "版刻夜場", 78, "yujiboku_jp", (255, 255, 255, 255), anchor="lm", shadow=(5, 5, (0, 236, 255, 235)))
    # Giant acid-yellow stencil date
    draw_text(img, (26, 198), "10.23", 122, "anton", (248, 255, 42, 255), anchor="lm", shadow=(6, 6, (255, 42, 168, 255)))
    # Slanted hot-pink tape badge
    d.polygon([(22, 284), (354, 274), (344, 330), (14, 340)], fill=(255, 42, 168, 255))
    draw_text(img, (184, 306), "NIGHT PRESS // PRINT", 28, "bungee", (255, 252, 255, 255))
    draw_text(img, (28, 384), "雨線版畫展  //  LIMITED EDITION", 22, "dotgothic_jp", (118, 248, 255, 255), anchor="lm")
    d.rectangle((26, 418, 258, 460), fill=(0, 246, 255, 255))
    draw_text(img, (142, 439), "B2 GALLERY · FREE", 20, "chakra_th", (10, 12, 28, 255))
    d.rectangle((0, 0, w - 1, h - 1), outline=(255, 42, 168, 245), width=6)
    return img


def build_slot_12_sumie_lantern_bokeh() -> Image.Image:
    """12 (528x900): Sumi-e Ink-Wash & Glowing Paper-Lantern Bokeh Night Festival (竹橋夜市)."""
    w, h = 528, 900
    market = _load_backup_crop("media_district_campaigns.png", (244, 678, 748, 1280), w, 680, centering=(0.5, 0.5))
    # Soft sumi-e dark amber & warm ink wash
    ink = ImageEnhance.Contrast(market.convert("L")).enhance(1.35)
    arr = np.asarray(ink, dtype=np.float32) / 255.0
    rgb = np.zeros((680, w, 3), dtype=np.uint8)
    rgb[:, :, 0] = np.clip(arr * 228 + 24, 0, 255).astype(np.uint8)
    rgb[:, :, 1] = np.clip(arr * 144 + 14, 0, 255).astype(np.uint8)
    rgb[:, :, 2] = np.clip(arr * 84 + 16, 0, 255).astype(np.uint8)
    img = Image.new("RGBA", (w, h), (22, 10, 12, 255))
    img.alpha_composite(Image.fromarray(np.dstack([rgb, np.full((680, w), 255, dtype=np.uint8)]), "RGBA"), (0, 0))

    # Glowing soft-focus crimson & amber paper-lantern bokeh orbs floating in night air
    bokeh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bokeh)
    for bx, by, br, col in [(92, 118, 42, (255, 68, 42, 115)), (418, 152, 54, (255, 178, 48, 105)),
                            (184, 340, 32, (255, 92, 58, 95)), (356, 448, 48, (255, 202, 74, 95))]:
        bd.ellipse((bx - br, by - br, bx + br, by + br), fill=col)
    img.alpha_composite(bokeh.filter(ImageFilter.GaussianBlur(14)))

    # Bottom charcoal silk gradient + flowing gold brush calligraphy
    grad = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grad)
    gd.rectangle((0, 560, w, h), fill=(18, 8, 10, 236))
    img.alpha_composite(grad)
    d = ImageDraw.Draw(img)

    d.rectangle((26, 26, 98, 98), fill=(198, 28, 36, 245), outline=(255, 212, 118, 235), width=3)
    draw_text(img, (62, 62), "夜", 46, "yujiboku_jp", (255, 248, 224, 255))

    draw_text(img, (w * 0.5, 650), "竹橋夜市", 84, "yujiboku_jp", (255, 218, 108, 255), stroke_width=3, stroke_fill=(20, 8, 10, 255))
    draw_text(img, (w * 0.5, 742), "BAMBOO MARKET // 毎晩開催", 24, "dotgothic_jp", (255, 242, 220, 245))
    d.line([(72, 782), (w - 72, 782)], fill=(255, 168, 68, 200), width=2)
    draw_text(img, (w * 0.5, 822), "20:00 — 05:00  /  EAST LANTERN DOCK", 18, "chakra_th", (255, 196, 86, 240))
    d.rectangle((0, 0, w - 1, h - 1), outline=(36, 16, 18, 255), width=8)
    return img


def build_slot_13_shinkai_anime_cinema() -> Image.Image:
    """13 (528x900): Crisp Makoto Shinkai Twilight Skyline Anime Cinema Poster (HORIZON)."""
    w, h = 528, 900
    # Luminous twilight indigo -> azure -> sakura sky gradient
    ys = np.linspace(0, 1, h)[:, None]
    stops = np.array([[28, 48, 152], [74, 188, 248], [255, 148, 208], [26, 22, 58]], dtype=np.float32)
    pos = ys * 3.0
    i0 = np.clip(np.floor(pos).astype(np.int32), 0, 2)
    f = (pos - i0)[:, :, None]
    sky_rgb = (stops[i0] * (1 - f) + stops[i0 + 1] * f).astype(np.uint8)
    img = Image.fromarray(np.dstack([np.repeat(sky_rgb, w, axis=1), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")

    sky_city = _load_cc0_photo("megacity_neon_night", w - 48, 490, centering=(0.5, 0.5))
    # Crisp Shinkai color-graded skyline (no median blob blur) keeping window lights & building edges sharp
    arr = np.asarray(ImageEnhance.Contrast(ImageEnhance.Color(sky_city).enhance(1.45)).enhance(1.30), dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    shinkai_tint = np.array([0.82, 0.72, 1.18], dtype=np.float32)[None, None, :]
    win_glow = np.clip((lum - 0.55) * 2.2, 0.0, 1.0)[:, :, None] * np.array([1.0, 0.88, 0.96], dtype=np.float32)[None, None, :]
    graded = np.clip(arr * shinkai_tint + win_glow * 0.45, 0.0, 1.0)
    cel = Image.fromarray(np.dstack([(graded * 255.0).astype(np.uint8), np.full((490, w - 48), 255, dtype=np.uint8)]), "RGBA")
    img.alpha_composite(cel, (24, 198))
    d = ImageDraw.Draw(img)
    d.rectangle((24, 198, w - 24, 688), outline=(255, 255, 255, 245), width=4)

    _draw_sparkles(img, [(64, 62, 18), (456, 236, 22), (82, 626, 18)], (255, 252, 255, 245))
    draw_text(img, (w * 0.5, 76), "HORIZON", 78, "zen_tokyo", (255, 255, 255, 255), stroke_width=4, stroke_fill=(28, 24, 72, 255))
    draw_text(img, (w * 0.5, 148), "殘光全息電影館", 40, "dela_jp", (255, 234, 252, 255), stroke_width=3, stroke_fill=(28, 24, 72, 255))

    draw_text(img, (w * 0.5, 742), "雨後放映 · ALL NIGHT", 34, "dela_jp", (255, 255, 255, 255), stroke_width=2, stroke_fill=(28, 24, 72, 255))
    d.rounded_rectangle((32, 796, w - 32, h - 32), radius=10, fill=(255, 246, 255, 245), outline=(28, 24, 72, 255), width=3)
    draw_text(img, (w * 0.5, 834), "ROOM 07  /  23:30  THEATER", 22, "bungee", (32, 28, 78, 255))
    d.rectangle((0, 0, w - 1, h - 1), outline=(255, 255, 255, 220), width=6)
    return img


def main() -> None:
    ensure_backups()
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

    # 1. commercial_adverts.png (1536x1024 RGBA)
    ca = Image.new("RGBA", (1536, 1024), (0, 0, 0, 255))
    ca_tiles = [
        ("0", 0, 0, build_slot_00_izakaya_menu()),
        ("1", 768, 0, build_slot_01_risograph_zine()),
        ("2", 0, 512, build_slot_02_y2k_chrome()),
        ("3", 768, 512, build_slot_03_swiss_led_transit()),
    ]
    for idx_s, x, y, tile in ca_tiles:
        ca.paste(tile, (x, y))
        print(f"PACKED diverse slot {idx_s} -> commercial_adverts ({x},{y},{tile.size[0]}x{tile.size[1]})")
    ca.save(ART_DIR / "commercial_adverts.png")

    # 2. market_campaigns.png (1536x2496 RGBA) matching MARKET_REGIONS
    mc = Image.new("RGBA", (1536, 2496), (14, 16, 22, 255))
    mc_tiles = [
        ("4", 0, 168, build_slot_04_tenant_directory()),
        ("5", 768, 168, build_slot_05_outrun_synthwave()),
        ("6", 160, 768, build_slot_06_showa_gouache()),
        ("7", 928, 768, build_slot_07_noir_editorial()),
        ("8", 0, 1720, build_slot_08_ukiyoe_oscilloscope()),
        ("9", 958, 1536, build_slot_09_nerv_radar()),
    ]
    for idx_s, x, y, tile in mc_tiles:
        mc.paste(tile, (x, y))
        print(f"PACKED diverse slot {idx_s} -> market_campaigns ({x},{y},{tile.size[0]}x{tile.size[1]})")
    mc.save(ART_DIR / "market_campaigns.png")

    # 3. media_district_campaigns.png (1848x1500 RGB) matching ARCHIVE_REGIONS
    ac = Image.new("RGBA", (1848, 1500), (14, 16, 22, 255))
    ac_tiles = [
        ("10", 32, 24, build_slot_10_cyanotype_blueprint()),
        ("11", 952, 24, build_slot_11_glitch_pixelsort()),
        ("12", 232, 566, build_slot_12_sumie_lantern_bokeh()),
        ("13", 1088, 566, build_slot_13_shinkai_anime_cinema()),
    ]
    for idx_s, x, y, tile in ac_tiles:
        ac.paste(tile, (x, y))
        print(f"PACKED diverse slot {idx_s} -> media_district_campaigns ({x},{y},{tile.size[0]}x{tile.size[1]})")
    ac.convert("RGB").save(ART_DIR / "media_district_campaigns.png")

    # 4. Generate numbered comparison preview sheets (0-9 & 10-13)
    all_tiles = ca_tiles + mc_tiles
    sheet = Image.new("RGB", (2150, 900), (16, 18, 24))
    sd = ImageDraw.Draw(sheet)
    cell_w, cell_h = 400, 390
    for idx, (_lbl, _x, _y, tile) in enumerate(all_tiles):
        col = idx % 5
        row = idx // 5
        cx = 28 + col * (cell_w + 22)
        cy = 44 + row * (cell_h + 44)
        sd.text((cx, cy - 26), str(idx), font=get_font("chakra_th", 20), fill=(220, 228, 240))
        tw, th = tile.size
        sc = min(cell_w / tw, cell_h / th)
        rw, rh = int(tw * sc), int(th * sc)
        fit = tile.convert("RGB").resize((rw, rh), Image.Resampling.LANCZOS)
        sheet.paste(fit, (cx + (cell_w - rw) // 2, cy + (cell_h - rh) // 2))
    sheet.save(SCRATCH_DIR / "v7_campaigns_0_to_9_sheet.png")

    sheet2 = Image.new("RGB", (1160, 880), (16, 18, 24))
    sd2 = ImageDraw.Draw(sheet2)
    for idx, (_lbl, _x, _y, tile) in enumerate(ac_tiles):
        col = idx % 2
        row = idx // 2
        cx = 28 + col * 556
        cy = 44 + row * 416
        sd2.text((cx, cy - 26), str(10 + idx), font=get_font("chakra_th", 20), fill=(220, 228, 240))
        tw, th = tile.size
        sc = min(520 / tw, 370 / th)
        rw, rh = int(tw * sc), int(th * sc)
        fit = tile.convert("RGB").resize((rw, rh), Image.Resampling.LANCZOS)
        sheet2.paste(fit, (cx + (520 - rw) // 2, cy + (370 - rh) // 2))
    sheet2.save(SCRATCH_DIR / "v7_archive_10_to_13_sheet.png")
    print("DONE generating 14 distinct stylized campaign posters.")


if __name__ == "__main__":
    main()
