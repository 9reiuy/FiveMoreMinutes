#!/usr/bin/env python3
"""
V3 Generator for FiveMinuteMore Chapter 1-8 Video-Authentic Billboards & Holograms.

Generates:
  - art/chapter18_air_chase/nivalis_billboards_atlas.png  (4096x4096 RGBA: B01-B12)
      * B01-B05: CC0 color-graded cyberpunk photography skyscraper screens
      * B06-B09: Weathered Kabukicho backlit acrylic shop lightboxes (internal tube glow + dirt/scratches)
      * B10-B11: Vertical projecting sleeve lightboxes (カラオケ館, 磯丸水産 style)
      * B12:     Seamless overpass LED dot-matrix ticker
  - art/chapter18_air_chase/nivalis_holo_brands_atlas.png (2048x2048 RGBA: H01-H04 + Holo Ring)
Plus lossless Godot .import configs (UTF-8 without BOM) and scratch previews.
"""

from __future__ import annotations

import math
import random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

PROJECT_ROOT = Path(__file__).resolve().parent.parent
ART_DIR = PROJECT_ROOT / "art" / "chapter18_air_chase"
V3_RUNTIME = PROJECT_ROOT / ".runtime" / "sign_assets_v3"
FONTS_DIR = V3_RUNTIME / "fonts"
PHOTOS_DIR = V3_RUNTIME / "cc0_photos"
GRUNGE_DIR = V3_RUNTIME / "grunge"
SCRATCH_DIR = Path(r"C:\Users\Administrator\.gemini\antigravity\brain\69d813d4-6c99-4555-88cb-0b6d359e2cfe\scratch")


def _font_path(name: str) -> str:
    p = FONTS_DIR / name
    if p.exists():
        return str(p)
    win = Path(r"C:\Windows\Fonts") / name
    if win.exists():
        return str(win)
    return str(Path(r"C:\Windows\Fonts\msjhbd.ttc"))


FONTS = {
    "dela_jp": _font_path("DelaGothicOne-Regular.ttf"),
    "rampart_jp": _font_path("RampartOne-Regular.ttf"),
    "rocknroll_jp": _font_path("RocknRollOne-Regular.ttf"),
    "reggae_jp": _font_path("ReggaeOne-Regular.ttf"),
    "potta_jp": _font_path("PottaOne-Regular.ttf"),
    "yujiboku_jp": _font_path("YujiBoku-Regular.ttf"),
    "dotgothic_jp": _font_path("DotGothic16-Regular.ttf"),
    "zcool_qingke": _font_path("ZCOOLQingKeHuangYou-Regular.ttf"),
    "zcool_kuaile": _font_path("ZCOOLKuaiLe-Regular.ttf"),
    "mashan_zh": _font_path("MaShanZheng-Regular.ttf"),
    "blackhan_kr": _font_path("BlackHanSans-Regular.ttf"),
    "dokdo_kr": _font_path("EastSeaDokdo-Regular.ttf"),
    "chakra_th": _font_path("ChakraPetch-Bold.ttf"),
    "russo_ru": _font_path("RussoOne-Regular.ttf"),
    "tektur": _font_path("Tektur[wdth,wght].ttf"),
    "orbitron": _font_path("Orbitron[wght].ttf"),
    "monoton": _font_path("Monoton-Regular.ttf"),
    "bebas": _font_path("BebasNeue-Regular.ttf"),
    "yellowtail": _font_path("Yellowtail-Regular.ttf"),
    "kaushan": _font_path("KaushanScript-Regular.ttf"),
    "unbounded": _font_path("Unbounded[wght].ttf"),
    "syne": _font_path("Syne[wght].ttf"),
    "bungee": _font_path("Bungee-Regular.ttf"),
    "bungee_shade": _font_path("BungeeShade-Regular.ttf"),
    "fugaz": _font_path("FugazOne-Regular.ttf"),
    "rubik_mono": _font_path("RubikMonoOne-Regular.ttf"),
    "anton": _font_path("Anton-Regular.ttf"),
    "zen_tokyo": _font_path("ZenTokyoZoo-Regular.ttf"),
    "msjhbd": _font_path("msjhbd.ttc"),
}


def _glyph_sig(font: ImageFont.FreeTypeFont, ch: str) -> bytes:
    m = font.getmask(ch)
    return bytes(m) if m else b""


def _font_covers(fpath: str, text: str, size: int) -> bool:
    font = ImageFont.truetype(fpath, max(18, size))
    notdef = _glyph_sig(font, "\uffff")
    tofu = _glyph_sig(font, "\u25a1")
    for ch in text:
        if ch.isspace():
            continue
        sig = _glyph_sig(font, ch)
        if not sig or sig == notdef or sig == tofu:
            return False
    return True


def font_for(style: str, size: int, text: str = "") -> ImageFont.FreeTypeFont:
    cands = [FONTS.get(style, FONTS["msjhbd"]), FONTS["dela_jp"], FONTS["msjhbd"], r"C:\Windows\Fonts\simhei.ttf"]
    for p in cands:
        if p and Path(p).exists() and (not text or _font_covers(p, text, size)):
            f = ImageFont.truetype(p, size)
            if "[" in p:
                for axes in ([850], [100, 850], [800], [100, 800]):
                    try:
                        f.set_variation_by_axes(axes)
                        break
                    except Exception:
                        pass
            return f
    return ImageFont.truetype(FONTS["msjhbd"], size)


def draw_text(
    img: Image.Image,
    xy: tuple[float, float],
    text: str,
    size: int,
    style: str,
    fill: tuple[int, int, int, int],
    anchor: str = "mm",
    stroke_width: int = 0,
    stroke_fill: tuple[int, int, int, int] = (0, 0, 0, 255),
) -> None:
    d = ImageDraw.Draw(img)
    f = font_for(style, size, text)
    d.text(xy, text, font=f, fill=fill, anchor=anchor, stroke_width=stroke_width, stroke_fill=stroke_fill)


def draw_vertical_text(
    img: Image.Image,
    cx: float,
    y0: float,
    step_y: float,
    chars: str,
    size: int,
    style: str,
    fill: tuple[int, int, int, int],
    stroke_width: int = 0,
    stroke_fill: tuple[int, int, int, int] = (0, 0, 0, 255),
) -> None:
    d = ImageDraw.Draw(img)
    f = font_for(style, size, chars)
    for i, ch in enumerate(chars):
        d.text((cx, y0 + i * step_y), ch, font=f, fill=fill, anchor="mm", stroke_width=stroke_width, stroke_fill=stroke_fill)


def _load_cc0_photo(slot_prefix: str, w: int, h: int, centering: tuple[float, float] = (0.5, 0.38)) -> Image.Image:
    matches = sorted(PHOTOS_DIR.glob(f"{slot_prefix}.*"))
    if not matches:
        return Image.new("RGB", (w, h), (28, 34, 46))
    with Image.open(matches[0]) as im:
        return ImageOps.fit(im.convert("RGB"), (w, h), method=Image.Resampling.LANCZOS, centering=centering)


def _grad_bg(w: int, h: int, c0: tuple[int, int, int], c1: tuple[int, int, int], nx: float = 0.65, ny: float = 0.75) -> Image.Image:
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / max(1.0, w - 1)
    v = yy / max(1.0, h - 1)
    t = np.clip((u * nx + v * ny) / max(0.01, abs(nx) + abs(ny)), 0.0, 1.0)
    a = np.array(c0, dtype=np.float32)[None, None, :]
    b = np.array(c1, dtype=np.float32)[None, None, :]
    rgb = np.clip(a * (1.0 - t[:, :, None]) + b * t[:, :, None], 0, 255).astype(np.uint8)
    return Image.fromarray(rgb, "RGB").convert("RGBA")


def _extract_dark_bg_subject(rgb_img: Image.Image, low: float = 0.05, high: float = 0.20) -> Image.Image:
    arr = np.asarray(rgb_img.convert("RGB"), dtype=np.float32) / 255.0
    lum = np.max(arr, axis=2)
    alpha = np.clip((lum - low) / max(0.01, high - low), 0.0, 1.0)
    # Feather bottom & side boundaries slightly
    hh, ww = alpha.shape
    yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32)
    edge_x = np.minimum(xx / max(1.0, ww * 0.06), (ww - 1 - xx) / max(1.0, ww * 0.06))
    edge_b = (hh - 1 - yy) / max(1.0, hh * 0.08)
    alpha = alpha * np.clip(np.minimum(edge_x, edge_b), 0.0, 1.0)
    rgba = np.dstack([
        (arr[:, :, 0] * 255).astype(np.uint8),
        (arr[:, :, 1] * 255).astype(np.uint8),
        (arr[:, :, 2] * 255).astype(np.uint8),
        np.clip(alpha * 255.0, 0, 255).astype(np.uint8),
    ])
    out = Image.fromarray(rgba, "RGBA")
    r, g, b, a = out.split()
    a = a.filter(ImageFilter.GaussianBlur(1.2))
    return Image.merge("RGBA", (r, g, b, a))


def _add_halftone_overlay(img: Image.Image, box: tuple[int, int, int, int], step: int = 16, color: tuple[int, int, int] = (255, 255, 255), max_alpha: int = 95) -> None:
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    x0, y0, x1, y1 = box
    bw = max(1, x1 - x0)
    for row, y in enumerate(range(y0, y1, step)):
        off = (step // 2) if (row % 2 == 1) else 0
        for x in range(x0 + off, x1, step):
            frac = 1.0 - (x - x0) / float(bw)
            rad = max(1, int(step * 0.34 * max(0.15, frac)))
            al = int(max_alpha * np.clip(frac, 0.12, 1.0))
            od.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(*color, al))
    img.alpha_composite(overlay)


def _draw_barcode_and_regmarks(img: Image.Image, bx: int, by: int, bw: int = 116, bh: int = 28, color: tuple[int, int, int, int] = (240, 245, 255, 210)) -> None:
    d = ImageDraw.Draw(img)
    cx = bx
    bars = [3, 2, 1, 4, 2, 1, 2, 3, 1, 2, 4, 1, 2, 1, 3, 2, 1, 2, 3]
    for i, w_b in enumerate(bars):
        if cx + w_b >= bx + bw:
            break
        if i % 2 == 0:
            d.rectangle((cx, by, cx + w_b, by + bh), fill=color)
        cx += w_b + 2
    # Crisp registration crosshair left of barcode
    rx, ry = bx - 20, by + bh // 2
    d.line([(rx - 8, ry), (rx + 8, ry)], fill=color, width=2)
    d.line([(rx, ry - 8), (rx, ry + 8)], fill=color, width=2)


def _feather_mask_left(w: int, h: int, start_frac: float = 0.0, end_frac: float = 0.45) -> Image.Image:
    xx = np.linspace(0.0, 1.0, w)[None, :]
    m = np.clip((xx - start_frac) / max(0.01, end_frac - start_frac), 0.0, 1.0)
    m = (m * 255.0).astype(np.uint8)
    arr = np.broadcast_to(m, (h, w))
    return Image.fromarray(arr, "L")


def _feather_mask_top(w: int, h: int, start_frac: float = 0.0, end_frac: float = 0.25) -> Image.Image:
    yy = np.linspace(0.0, 1.0, h)[:, None]
    m = np.clip((yy - start_frac) / max(0.01, end_frac - start_frac), 0.0, 1.0)
    m = (m * 255.0).astype(np.uint8)
    arr = np.broadcast_to(m, (h, w))
    return Image.fromarray(arr, "L")


def _apply_cyberpunk_grade(
    rgb_img: Image.Image,
    shadow_tint: tuple[int, int, int],
    high_tint: tuple[int, int, int],
    contrast: float = 1.28,
    sat: float = 1.25,
    vignette: float = 0.35,
) -> Image.Image:
    im = ImageEnhance.Contrast(rgb_img).enhance(contrast)
    im = ImageEnhance.Color(im).enhance(sat)
    arr = np.asarray(im, dtype=np.float32) / 255.0
    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    sh = np.array(shadow_tint, dtype=np.float32) / 255.0
    hi = np.array(high_tint, dtype=np.float32) / 255.0
    grade = sh[None, None, :] * (1.0 - lum[:, :, None]) + hi[None, None, :] * lum[:, :, None]
    out = arr * 0.62 + grade * 0.38
    if vignette > 0.01:
        hh, ww = arr.shape[:2]
        yy, xx = np.mgrid[0:hh, 0:ww]
        nx = (xx / max(1.0, ww - 1)) * 2.0 - 1.0
        ny = (yy / max(1.0, hh - 1)) * 2.0 - 1.0
        r2 = np.clip(nx * nx + ny * ny, 0.0, 2.0)
        vig = np.clip(1.0 - r2 * vignette * 0.45, 0.25, 1.0)
        out *= vig[:, :, None]
    out = np.clip(out * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGB").convert("RGBA")


# ---------------------------------------------------------------------------
# Pure PIL + NumPy Artistic Stylization Engines (10 Distinct Styles)
# ---------------------------------------------------------------------------

def _sobel_edges(im: Image.Image, blur_r: float = 0.8, low: float = 0.08, high: float = 0.28) -> np.ndarray:
    gray = im.convert("L")
    if blur_r > 0.05:
        gray = gray.filter(ImageFilter.GaussianBlur(blur_r))
    lum = np.asarray(gray, dtype=np.float32) / 255.0
    pad = np.pad(lum, 1, mode="edge")
    gx = -pad[:-2, :-2] + pad[:-2, 2:] - 2 * pad[1:-1, :-2] + 2 * pad[1:-1, 2:] - pad[2:, :-2] + pad[2:, 2:]
    gy = -pad[:-2, :-2] - 2 * pad[:-2, 1:-1] - pad[:-2, 2:] + pad[2:, :-2] + 2 * pad[2:, 1:-1] + pad[2:, 2:]
    mag = np.sqrt(gx * gx + gy * gy)
    return np.clip((mag - low) / max(0.01, high - low), 0.0, 1.0)


def _posterize_painterly(im: Image.Image, colors: int = 10, median_size: int = 5) -> Image.Image:
    ms = median_size if median_size % 2 == 1 else median_size + 1
    smooth = im.convert("RGB").filter(ImageFilter.MedianFilter(size=ms))
    return smooth.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")


def _cel_anime_stylize(
    rgb_img: Image.Image,
    shadow_rgb: tuple[int, int, int],
    mid_rgb: tuple[int, int, int],
    hi_rgb: tuple[int, int, int],
    ink_rgb: tuple[int, int, int] = (22, 10, 44),
) -> Image.Image:
    """90s cel-shaded anime cyberpunk: flat quantized cel planes + vibrant palette map + crisp Sobel ink contours."""
    cel = _posterize_painterly(ImageEnhance.Color(rgb_img).enhance(1.35), colors=8, median_size=5)
    arr = np.asarray(cel, dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    sh = np.array(shadow_rgb, dtype=np.float32) / 255.0
    md = np.array(mid_rgb, dtype=np.float32) / 255.0
    hi = np.array(hi_rgb, dtype=np.float32) / 255.0
    mapped = np.where(
        lum[:, :, None] < 0.5,
        sh[None, None, :] * (1.0 - lum[:, :, None] * 2.0) + md[None, None, :] * (lum[:, :, None] * 2.0),
        md[None, None, :] * (2.0 - lum[:, :, None] * 2.0) + hi[None, None, :] * (lum[:, :, None] * 2.0 - 1.0),
    )
    blended = np.clip(arr * 0.45 + mapped * 0.55, 0.0, 1.0)
    # Crisp bright anime rim highlights
    rim = np.clip((lum - 0.78) / 0.18, 0.0, 1.0)[:, :, None]
    blended = blended * (1.0 - rim * 0.35) + hi[None, None, :] * (rim * 0.55)
    # Bold anime ink outlines
    edges = _sobel_edges(cel, blur_r=0.4, low=0.10, high=0.30)
    edge_img = Image.fromarray((edges * 255.0).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(3))
    ink_m = (np.asarray(edge_img, dtype=np.float32) / 255.0)[:, :, None]
    ink = np.array(ink_rgb, dtype=np.float32) / 255.0
    out = blended * (1.0 - ink_m * 0.88) + ink[None, None, :] * (ink_m * 0.88)
    rgba = np.dstack([(np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8), np.full(lum.shape, 255, dtype=np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def _xray_schematic_stylize(
    rgb_img: Image.Image,
    bg_rgb: tuple[int, int, int] = (8, 16, 40),
    wire_rgb: tuple[int, int, int] = (96, 246, 255),
    accent_rgb: tuple[int, int, int] = (255, 214, 96),
) -> Image.Image:
    """Technical CAD / neon X-ray wireframe extraction + internal translucent silhouette glow."""
    w, h = rgb_img.size
    lum = np.asarray(ImageEnhance.Contrast(rgb_img.convert("L")).enhance(1.35), dtype=np.float32) / 255.0
    edges_fine = _sobel_edges(rgb_img, blur_r=0.6, low=0.06, high=0.22)
    edges_bold = np.asarray(
        Image.fromarray((edges_fine * 255.0).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(3)),
        dtype=np.float32,
    ) / 255.0
    bg = np.array(bg_rgb, dtype=np.float32)[None, None, :] / 255.0
    wire = np.array(wire_rgb, dtype=np.float32)[None, None, :] / 255.0
    acc = np.array(accent_rgb, dtype=np.float32)[None, None, :] / 255.0
    # Internal X-ray silhouette glow
    xray_body = np.clip((lum - 0.18) * 0.42, 0.0, 0.45)[:, :, None]
    hot_edges = np.clip((edges_bold - 0.55) / 0.45, 0.0, 1.0)[:, :, None]
    out = bg + wire * xray_body + wire * edges_bold[:, :, None] * 0.92 + acc * hot_edges * 0.45
    rgba = np.dstack([(np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)])
    img = Image.fromarray(rgba, "RGBA")
    d = ImageDraw.Draw(img)
    for x in range(0, w, 32):
        d.line([(x, 0), (x, h)], fill=(*wire_rgb, 28 if x % 128 else 56), width=1)
    for y in range(0, h, 32):
        d.line([(0, y), (w, y)], fill=(*wire_rgb, 28 if y % 128 else 56), width=1)
    return img


def _comic_ink_halftone(
    rgba_cutout: Image.Image,
    ink_rgb: tuple[int, int, int] = (12, 14, 34),
    dot_rgb: tuple[int, int, int] = (255, 58, 168),
    dot_step: int = 7,
) -> Image.Image:
    """Spider-Verse comic ink & Ben-Day halftone pop while strictly preserving cutout alpha."""
    w, h = rgba_cutout.size
    alpha_band = rgba_cutout.split()[3]
    rgb_in = rgba_cutout.convert("RGB")
    cel = _posterize_painterly(ImageEnhance.Contrast(ImageEnhance.Color(rgb_in).enhance(1.55)).enhance(1.30), colors=8, median_size=5)
    arr = np.asarray(cel, dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)

    # Solid comic black/navy ink shadows below 0.24 luminance
    ink = np.array(ink_rgb, dtype=np.float32)[None, None, :] / 255.0
    sh_mask = (lum < 0.24).astype(np.float32)[:, :, None]
    out = arr * (1.0 - sh_mask * 0.90) + ink * (sh_mask * 0.90)

    # 25-degree angled Ben-Day halftone dots in mid-shadows (0.20..0.58)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ca, sa = math.cos(0.436), math.sin(0.436)
    u = ((xx * ca - yy * sa) % dot_step) / dot_step - 0.5
    v = ((xx * sa + yy * ca) % dot_step) / dot_step - 0.5
    dist = np.sqrt(u * u + v * v)
    mid_band = np.clip(1.0 - np.abs(lum - 0.39) / 0.22, 0.0, 1.0)
    dots = (dist < mid_band * 0.42).astype(np.float32)[:, :, None]
    dcol = np.array(dot_rgb, dtype=np.float32)[None, None, :] / 255.0
    out = out * (1.0 - dots * 0.68) + dcol * (dots * 0.68)

    # Crisp dilated comic ink contour outlines
    edges = _sobel_edges(cel, blur_r=0.4, low=0.10, high=0.28)
    ink_line = np.asarray(
        Image.fromarray((edges * 255.0).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(3)),
        dtype=np.float32,
    ) / 255.0
    ink_m = ink_line[:, :, None]
    out = out * (1.0 - ink_m * 0.95) + ink * (ink_m * 0.95)

    res = Image.fromarray((np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8), "RGB").convert("RGBA")
    res.putalpha(alpha_band)
    return res


def _manga_speed_poster(
    rgb_img: Image.Image,
    dark_rgb: tuple[int, int, int] = (18, 22, 42),
    mid_rgb: tuple[int, int, int] = (242, 92, 24),
    hi_rgb: tuple[int, int, int] = (255, 224, 128),
    accent_rgb: tuple[int, int, int] = (76, 244, 255),
) -> Image.Image:
    """Akira/Redline high-contrast 4-tone motorsport posterization + bold woodcut ink contours + speed streaks."""
    w, h = rgb_img.size
    cel = _posterize_painterly(ImageEnhance.Contrast(rgb_img).enhance(1.45), colors=6, median_size=5)
    arr = np.asarray(cel, dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    lo, hi_p = np.percentile(lum, [10, 92])
    lum = np.clip((lum - lo) / max(0.25, hi_p - lo), 0.0, 1.0)

    dk = np.array(dark_rgb, dtype=np.float32)[None, None, :] / 255.0
    md = np.array(mid_rgb, dtype=np.float32)[None, None, :] / 255.0
    hi = np.array(hi_rgb, dtype=np.float32)[None, None, :] / 255.0
    ac = np.array(accent_rgb, dtype=np.float32)[None, None, :] / 255.0

    # 4 discrete manga tone bands
    band = np.where(lum < 0.25, 0.0, np.where(lum < 0.55, 0.38, np.where(lum < 0.80, 0.72, 1.0)))[:, :, None]
    palette = np.where(band < 0.2, dk, np.where(band < 0.5, dk * 0.45 + md * 0.55, np.where(band < 0.85, md * 0.55 + ac * 0.45, hi)))
    out = arr * 0.38 + palette * 0.62

    edges = _sobel_edges(cel, blur_r=0.4, low=0.10, high=0.28)
    ink_line = np.asarray(
        Image.fromarray((edges * 255.0).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(3)),
        dtype=np.float32,
    ) / 255.0
    out = out * (1.0 - ink_line[:, :, None] * 0.92) + dk * (ink_line[:, :, None] * 0.92)

    img = Image.fromarray((np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8), "RGB").convert("RGBA")
    # Diagonal kinetic anime speed streaks sweeping lower-left -> upper-right
    streaks = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(streaks)
    rng = random.Random(520)
    for idx in range(28):
        y0 = rng.randint(60, h - 40)
        x0 = rng.randint(-80, w - 120)
        ln = rng.randint(120, 340)
        col = (255, 248, 224, rng.randint(55, 135)) if idx % 3 else (*accent_rgb, rng.randint(75, 150))
        sd.line([(x0, y0), (x0 + ln, y0 - int(ln * 0.28))], fill=col, width=rng.choice([2, 3, 4]))
    img.alpha_composite(streaks)
    return img


def _risograph_3color(
    rgb_img: Image.Image,
    paper_rgb: tuple[int, int, int] = (244, 240, 228),
    ink1_rgb: tuple[int, int, int] = (14, 52, 48),
    ink2_rgb: tuple[int, int, int] = (64, 218, 168),
    ink3_rgb: tuple[int, int, int] = (255, 86, 104),
    dot_step: int = 7,
) -> Image.Image:
    """Misregistered 3-plate angled halftone Risograph screenprint + tactile cotton paper grain."""
    w, h = rgb_img.size
    arr = np.asarray(ImageEnhance.Contrast(rgb_img.convert("RGB")).enhance(1.52), dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    lo, hi = np.percentile(lum, [6, 94])
    lum = np.clip((lum - lo) / max(0.20, hi - lo), 0.0, 1.0)

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # Plate 1 (15 deg): deep teal shadow dots
    c15, s15 = math.cos(0.26), math.sin(0.26)
    u1 = ((xx * c15 - yy * s15) % dot_step) / dot_step - 0.5
    v1 = ((xx * s15 + yy * c15) % dot_step) / dot_step - 0.5
    m1 = (np.sqrt(u1 * u1 + v1 * v1) < np.clip((1.0 - lum) * 0.62, 0.0, 0.54)).astype(np.float32)

    # Plate 2 (45 deg, shifted +3px, -2px): mint midtone dots
    xx2, yy2 = xx - 3.0, yy + 2.0
    c45, s45 = math.cos(0.78), math.sin(0.78)
    u2 = ((xx2 * c45 - yy2 * s45) % dot_step) / dot_step - 0.5
    v2 = ((xx2 * s45 + yy2 * c45) % dot_step) / dot_step - 0.5
    mid = np.clip(1.0 - np.abs(lum - 0.52) * 2.0, 0.0, 1.0)
    m2 = (np.sqrt(u2 * u2 + v2 * v2) < mid * 0.56).astype(np.float32)

    # Plate 3 (shifted -2px, +2px): selective coral skin/rim warmth
    warmth = np.clip((arr[:, :, 0] - arr[:, :, 2]) * 1.4, 0.0, 1.0)
    xx3, yy3 = xx + 2.0, yy - 2.0
    u3 = ((xx3 * c15 + yy3 * s15) % (dot_step + 1)) / (dot_step + 1) - 0.5
    v3 = ((-xx3 * s15 + yy3 * c15) % (dot_step + 1)) / (dot_step + 1) - 0.5
    m3 = (np.sqrt(u3 * u3 + v3 * v3) < warmth * 0.52).astype(np.float32)

    paper = np.array(paper_rgb, dtype=np.float32)[None, None, :] / 255.0
    i1 = np.array(ink1_rgb, dtype=np.float32)[None, None, :] / 255.0
    i2 = np.array(ink2_rgb, dtype=np.float32)[None, None, :] / 255.0
    i3 = np.array(ink3_rgb, dtype=np.float32)[None, None, :] / 255.0
    grain = np.random.default_rng(303).normal(0.0, 0.025, (h, w, 1)).astype(np.float32)

    out = paper + grain
    out = out * (1.0 - m2[:, :, None] * 0.78) + i2 * (m2[:, :, None] * 0.78)
    out = out * (1.0 - m3[:, :, None] * 0.65) + i3 * (m3[:, :, None] * 0.65)
    out = out * (1.0 - m1[:, :, None] * 0.88) + i1 * (m1[:, :, None] * 0.88)
    rgba = np.dstack([(np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def _popart_silkscreen(
    rgb_img: Image.Image,
    dark_rgb: tuple[int, int, int] = (14, 10, 22),
    mid_rgb: tuple[int, int, int] = (232, 24, 92),
    hi_rgb: tuple[int, int, int] = (255, 224, 240),
) -> Image.Image:
    """Acid-Graphics / Warhol 4-step Shibuya silkscreen posterization with registration fringe."""
    w, h = rgb_img.size
    arr = np.asarray(ImageEnhance.Contrast(rgb_img.convert("RGB")).enhance(1.55), dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    # Crisp 4-level silkscreen quantization
    step = np.where(lum < 0.16, 0.0, np.where(lum < 0.36, 0.42, np.where(lum < 0.68, 0.78, 1.0)))

    dk = np.array(dark_rgb, dtype=np.float32)[None, None, :] / 255.0
    md = np.array(mid_rgb, dtype=np.float32)[None, None, :] / 255.0
    hi = np.array(hi_rgb, dtype=np.float32)[None, None, :] / 255.0
    cy = np.array((72, 244, 255), dtype=np.float32)[None, None, :] / 255.0

    # Misregistered cyan edge fringe shifted by 4px
    edge = np.clip(step - np.roll(step, 4, axis=1), 0.0, 1.0)[:, :, None]
    s3 = step[:, :, None]
    out = np.where(s3 < 0.2, dk, np.where(s3 < 0.6, md * 0.85 + dk * 0.15, np.where(s3 < 0.9, md * 0.45 + hi * 0.55, hi)))
    out = np.clip(out * (1.0 - edge * 0.75) + cy * (edge * 0.92), 0.0, 1.0)
    return Image.fromarray(np.dstack([(out * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _vhs_crt_glitch_art(rgb_img: Image.Image, seed: int = 404) -> Image.Image:
    """Posterized cyber-duotone + RGB horizontal chromatic split + vertical pixel-sort + VHS shear + CRT scanlines."""
    w, h = rgb_img.size
    cel = _posterize_painterly(ImageEnhance.Contrast(rgb_img).enhance(1.38), colors=12, median_size=3)
    arr = np.asarray(cel, dtype=np.uint8).copy()
    rng = random.Random(seed)
    # 14 vertical pixel-sort melt columns
    for _ in range(14):
        x0 = rng.randint(12, w - 28)
        bw = rng.randint(4, 14)
        y0 = rng.randint(0, h // 2)
        y1 = rng.randint(h // 2, h)
        blk = arr[y0:y1, x0:x0 + bw]
        order = np.argsort(blk.mean(axis=2), axis=0)
        for ci in range(bw):
            blk[:, ci] = blk[order[:, ci], ci]
        arr[y0:y1, x0:x0 + bw] = blk
    # Chromatic RGB channel shift (+/-8px)
    arr[:, :, 0] = np.roll(arr[:, :, 0], 8, axis=1)
    arr[:, :, 2] = np.roll(arr[:, :, 2], -8, axis=1)
    # Subtle CRT phosphor scanlines every 4 rows
    scan = np.ones((h, 1, 1), dtype=np.float32)
    scan[::4, :, :] = 0.82
    arr = np.clip(arr.astype(np.float32) * scan, 0, 255).astype(np.uint8)
    out = Image.fromarray(np.dstack([arr, np.full((h, w), 255, dtype=np.uint8)]), "RGBA")
    # 8 horizontal VHS tracking shear bands
    for _ in range(8):
        y0 = rng.randint(12, h - 28)
        bh = rng.randint(4, 14)
        shift = rng.choice([-22, -14, 14, 24])
        strip = out.crop((0, y0, w, y0 + bh))
        shifted = Image.new("RGBA", (w, bh))
        shifted.paste(strip, (shift, 0))
        out.paste(shifted, (0, y0))
    return out


def _artdeco_noir_litho(
    rgb_img: Image.Image,
    gold_rgb: tuple[int, int, int] = (255, 206, 98),
    rose_rgb: tuple[int, int, int] = (255, 96, 168),
) -> Image.Image:
    """High-contrast 35mm noir silver monochrome + selective Art-Deco warm gold/rose highlight bloom + film grain."""
    w, h = rgb_img.size
    arr = np.asarray(rgb_img.convert("RGB"), dtype=np.float32) / 255.0
    lum = np.clip(0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2], 0.0, 1.0)
    lo, hi = np.percentile(lum, [10, 94])
    lum = np.clip((lum - lo) / max(0.2, hi - lo), 0.0, 1.0)
    silver = (lum ** 1.25)[:, :, None] * np.array([0.88, 0.86, 0.90], dtype=np.float32)[None, None, :]
    gold_m = np.clip((lum - 0.56) / 0.36, 0.0, 1.0)[:, :, None]
    warm_src = np.clip((arr[:, :, 0] - arr[:, :, 2]) * 1.6, 0.0, 1.0)[:, :, None]
    gold = np.array(gold_rgb, dtype=np.float32)[None, None, :] / 255.0
    rose = np.array(rose_rgb, dtype=np.float32)[None, None, :] / 255.0
    bloom_col = rose * (1.0 - warm_src) + gold * warm_src
    out = silver * (1.0 - gold_m * 0.62) + bloom_col * (gold_m * 0.82)
    out = np.clip(out + np.random.default_rng(707).normal(0.0, 0.028, (h, w, 1)), 0.0, 1.0)
    return Image.fromarray(np.dstack([(out * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _woodblock_culinary_print(rgb_img: Image.Image) -> Image.Image:
    """Modern Japanese Ukiyo-e / Sumi-e culinary print: 12-color warm quantization + carved black lines + washi fibers."""
    w, h = rgb_img.size
    warm = ImageEnhance.Color(ImageEnhance.Contrast(rgb_img).enhance(1.26)).enhance(1.32)
    flat = _posterize_painterly(warm, colors=12, median_size=5)
    arr = np.asarray(flat, dtype=np.float32) / 255.0
    edges = _sobel_edges(flat, blur_r=0.4, low=0.10, high=0.30)
    ink_line = np.asarray(
        Image.fromarray((edges * 255.0).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(3)),
        dtype=np.float32,
    ) / 255.0
    sumi = np.array([28, 18, 14], dtype=np.float32)[None, None, :] / 255.0
    out = arr * (1.0 - ink_line[:, :, None] * 0.82) + sumi * (ink_line[:, :, None] * 0.82)
    # Subtle fibrous warm washi paper grain
    rng = np.random.default_rng(805)
    fib_x = rng.normal(0.0, 0.016, (h, 1, 1))
    fib_y = rng.normal(0.0, 0.014, (1, w, 1))
    paper = np.array([1.03, 0.98, 0.88], dtype=np.float32)[None, None, :]
    out = np.clip(out * paper + fib_x + fib_y, 0.0, 1.0)
    return Image.fromarray(np.dstack([(out * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _retro_pop_gouache(rgb_img: Image.Image) -> Image.Image:
    """1960s American diner retro-pop gouache: clean 8-color flat poster paint + selective major silhouette ink."""
    pop = ImageEnhance.Color(ImageEnhance.Contrast(rgb_img).enhance(1.32)).enhance(1.46)
    flat = _posterize_painterly(pop, colors=8, median_size=7)
    arr = np.asarray(flat, dtype=np.float32) / 255.0
    # Smooth blur before Sobel so sesame/grain texture doesn't speckle into ink noise
    edges = _sobel_edges(flat, blur_r=1.3, low=0.18, high=0.44)
    ink = np.array([28, 12, 10], dtype=np.float32)[None, None, :] / 255.0
    out = arr * (1.0 - edges[:, :, None] * 0.65) + ink * (edges[:, :, None] * 0.65)
    return Image.fromarray(np.dstack([(np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8), np.full(arr.shape[:2], 255, dtype=np.uint8)]), "RGBA")


def _chrome_gradient_text(
    img: Image.Image,
    xy: tuple[float, float],
    text: str,
    size: int,
    style: str,
    top_col: tuple[int, int, int],
    mid_col: tuple[int, int, int],
    bot_col: tuple[int, int, int],
    stroke_col: tuple[int, int, int, int] = (14, 18, 46, 255),
    shadow_off: tuple[int, int] = (4, 4),
    shadow_col: tuple[int, int, int, int] = (255, 42, 148, 220),
    anchor: str = "mm",
) -> None:
    """Y2K / chrome beveled gradient typography with specular horizon reflection line."""
    w, h = img.size
    font = font_for(style, size, text)
    draw_text(img, (xy[0] + shadow_off[0], xy[1] + shadow_off[1]), text, size, style, shadow_col, anchor=anchor)
    draw_text(img, xy, text, size, style, stroke_col, anchor=anchor, stroke_width=5, stroke_fill=stroke_col)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).text(xy, text, font=font, fill=255, anchor=anchor)
    bbox = mask.getbbox()
    if not bbox:
        return
    y0, y1 = bbox[1], max(bbox[1] + 1, bbox[3])
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    ys = np.linspace(0.0, 1.0, y1 - y0)
    for idx_y, t in enumerate(ys):
        if t < 0.45:
            u = t / 0.45
            col = [int(top_col[c] * (1 - u) + mid_col[c] * u) for c in range(3)]
        elif t < 0.54:
            col = [255, 255, 255]
        else:
            u = (t - 0.54) / 0.46
            col = [int(bot_col[c] * (1 - u) + top_col[c] * u) for c in range(3)]
        arr[y0 + idx_y, :, :3] = col
        arr[y0 + idx_y, :, 3] = 255
    grad = Image.fromarray(arr, "RGBA")
    grad.putalpha(mask)
    img.alpha_composite(grad)


def _draw_starburst(
    d: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r_outer: float,
    r_inner: float,
    points: int,
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] = (18, 12, 10, 255),
    width: int = 4,
) -> None:
    pts: list[tuple[float, float]] = []
    for i in range(points * 2):
        ang = (i * math.pi / points) - math.pi * 0.5
        rad = r_outer if (i % 2 == 0) else r_inner
        pts.append((cx + rad * math.cos(ang), cy + rad * math.sin(ang)))
    d.polygon(pts, fill=fill, outline=outline, width=width)


def _procedural_grunge_luma(kind: str, w: int, h: int, seed: int = 18) -> np.ndarray:
    """100% procedural NumPy fBm acrylic dirt, vertical rain-stain streaks & micro-scratches (zero external bitmaps)."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    for grid, weight in ((8, 0.45), (20, 0.30), (52, 0.25)):
        gh = max(2, int(grid * h / max(1, w)) + 2)
        noise = rng.uniform(0.35, 1.0, (gh, grid)).astype(np.float32)
        up = Image.fromarray((noise * 255.0).astype(np.uint8), "L").resize((w, h), Image.Resampling.BILINEAR)
        acc += (np.asarray(up, dtype=np.float32) / 255.0) * weight

    if kind == "scratch":
        layer = Image.new("L", (w, h), 235)
        ld = ImageDraw.Draw(layer)
        for _ in range(110):
            x0 = int(rng.integers(0, w))
            y0 = int(rng.integers(0, h))
            dx = int(rng.integers(-65, 65))
            dy = int(rng.integers(-28, 28))
            ld.line([(x0, y0), (x0 + dx, y0 + dy)], fill=int(rng.integers(145, 210)), width=1)
        scratch_arr = np.asarray(layer, dtype=np.float32) / 255.0
        return np.clip(acc * 0.35 + scratch_arr * 0.65, 0.35, 1.0)

    # Vertical rain drip streaks mixed into multi-octave acrylic soot
    col_streaks = rng.uniform(0.62, 1.0, (1, max(8, w // 6))).astype(np.float32)
    drip_up = Image.fromarray((col_streaks * 255.0).astype(np.uint8), "L").resize((w, h), Image.Resampling.BILINEAR)
    drip = np.asarray(drip_up, dtype=np.float32) / 255.0
    return np.clip(acc * 0.72 + drip * 0.28, 0.30, 1.0)


def _make_backlit_acrylic(
    w: int,
    h: int,
    base_rgb: tuple[int, int, int],
    tube_count: int = 3,
    vertical_tubes: bool = False,
    grime_strength: float = 0.28,
) -> Image.Image:
    """Builds realistic Kabukicho translucent backlit panel with internal fluorescent bulb glow + procedural grime."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / max(1.0, w - 1)
    v = yy / max(1.0, h - 1)

    # Internal fluorescent bulb glow stripes
    coord = u if vertical_tubes else v
    bulb = np.zeros_like(coord)
    for t in range(tube_count):
        pos = (t + 0.5) / float(tube_count)
        bulb += np.exp(-((coord - pos) * (tube_count * 1.9)) ** 2)
    bulb = np.clip(0.74 + 0.28 * np.clip(bulb, 0.0, 1.15), 0.72, 1.05)

    # Edge seal soot / rain stain vignette
    edge_x = np.minimum(u, 1.0 - u)
    edge_y = np.minimum(v, 1.0 - v)
    edge_vig = np.clip(np.minimum(edge_x * 9.0, edge_y * 7.5), 0.42, 1.0)
    seed_val = (base_rgb[0] * 13 + base_rgb[1] * 7 + w + h) & 0xFFFF
    dirty = _procedural_grunge_luma("dirty", w, h, seed=seed_val)
    scratch = _procedural_grunge_luma("scratch", w, h, seed=seed_val + 99)
    weather = 1.0 - grime_strength * ((1.0 - dirty) * 0.65 + (1.0 - scratch) * 0.35)

    base = np.array(base_rgb, dtype=np.float32)[None, None, :]
    rgb = base * bulb[:, :, None] * edge_vig[:, :, None] * weather[:, :, None]
    rgb = np.clip(rgb, 0, 240).astype(np.uint8)
    out = Image.fromarray(rgb, "RGB").convert("RGBA")
    # Dark inner metal frame lip
    d = ImageDraw.Draw(out)
    d.rectangle((0, 0, w - 1, h - 1), outline=(22, 24, 28, 255), width=8)
    d.rectangle((8, 8, w - 9, h - 9), outline=(48, 46, 44, 255), width=2)
    return out


def paste_with_extrude(atlas: Image.Image, tile: Image.Image, x: int, y: int, pad: int = 8) -> None:
    w, h = tile.size
    atlas.paste(tile, (x, y))
    if pad <= 0:
        return
    atlas.paste(tile.crop((0, 0, w, 1)).resize((w, pad), Image.Resampling.NEAREST), (x, y - pad))
    atlas.paste(tile.crop((0, h - 1, w, h)).resize((w, pad), Image.Resampling.NEAREST), (x, y + h))
    atlas.paste(tile.crop((0, 0, 1, h)).resize((pad, h), Image.Resampling.NEAREST), (x - pad, y))
    atlas.paste(tile.crop((w - 1, 0, w, h)).resize((pad, h), Image.Resampling.NEAREST), (x + w, y))


# ---------------------------------------------------------------------------
# Category B: B01-B05 CC0 Photographic Cyberpunk Skyscraper Screens
# ---------------------------------------------------------------------------

def build_b01_quantum_vr() -> Image.Image:
    """B01: 90s Cel-Shaded Anime Cyberpunk — QUASAR VR cel portrait, anime speed-rays & HUD visor reticle."""
    w, h = 1024, 512
    img = _grad_bg(w, h, (108, 28, 136), (36, 18, 86), 0.85, 0.55)
    # Sharp diagonal anime speed rays behind portrait
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.polygon([(210, 0), (540, 0), (340, h), (30, h)], fill=(246, 118, 214, 88))
    gd.polygon([(520, 0), (770, 0), (590, h), (380, h)], fill=(84, 232, 255, 72))
    gd.polygon([(830, 0), (960, 0), (790, h), (680, h)], fill=(255, 198, 92, 42))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(8)))
    _add_halftone_overlay(img, (20, 20, 440, 490), step=18, color=(255, 198, 246), max_alpha=68)

    wm = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_text(wm, (640, 390), "QSR-09", 172, "anton", (255, 206, 248, 38))
    img.alpha_composite(wm)

    # 90s Cel-shaded anime cyberpunk portrait integrated seamlessly on right
    photo = _load_cc0_photo("vr_woman_portrait", 660, h, centering=(0.5, 0.30))
    cel = _cel_anime_stylize(photo, (48, 16, 86), (178, 72, 188), (255, 210, 248), ink_rgb=(20, 8, 42))
    cel.putalpha(_feather_mask_left(660, h, 0.04, 0.42))
    img.alpha_composite(cel, (364, 0))

    # Glowing VR optic visor laser stripe + eye-tracking reticle crosshairs
    visor = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    vd = ImageDraw.Draw(visor)
    vd.polygon([(565, 152), (835, 138), (838, 166), (568, 180)], fill=(92, 248, 255, 195))
    img.alpha_composite(visor.filter(ImageFilter.GaussianBlur(6)))
    d = ImageDraw.Draw(img)
    d.polygon([(572, 156), (826, 143), (828, 160), (574, 173)], fill=(235, 252, 255, 242))
    # Technical HUD reticle brackets on visor
    d.ellipse((650, 128, 710, 188), outline=(120, 250, 255, 220), width=2)
    d.line([(632, 158), (648, 158)], fill=(255, 220, 110, 220), width=2)
    d.line([(712, 158), (728, 158)], fill=(255, 220, 110, 220), width=2)

    d.rounded_rectangle((44, 42, 344, 78), radius=16, fill=(252, 246, 255, 242))
    draw_text(img, (194, 60), "NEW GEN // 2088", 18, "syne", (94, 24, 118, 255))
    _chrome_gradient_text(
        img, (42, 158), "QUASAR", 82, "unbounded",
        (255, 252, 255), (144, 238, 255), (255, 152, 236),
        stroke_col=(44, 12, 68, 255), shadow_col=(18, 10, 40, 235), anchor="lm",
    )
    draw_text(img, (46, 238), "VR ヘッドセット // 神経潜行", 30, "dela_jp", (255, 206, 244, 255), anchor="lm")
    d.line([(46, 276), (485, 276)], fill=(140, 244, 255, 220), width=3)

    for bx, lbl in [(46, "8K NEURAL"), (198, "240HZ SYNC"), (350, "ZERO LAG")]:
        d.rectangle((bx, 298, bx + 136, 336), outline=(255, 212, 248, 210), width=2)
        draw_text(img, (bx + 68, 317), lbl, 19, "chakra_th", (245, 248, 255, 250))

    d.rounded_rectangle((46, 388, 304, 444), radius=8, fill=(84, 238, 255, 245))
    draw_text(img, (175, 416), "SEE BEYOND LIMITS", 26, "bebas", (16, 20, 36, 255))
    _draw_barcode_and_regmarks(img, 360, 404, bw=120, bh=30, color=(255, 224, 250, 210))
    d.rectangle((0, 0, w - 1, h - 1), outline=(26, 24, 38, 255), width=8)
    return img


def build_b02_seekfree() -> Image.Image:
    """B02: Spider-Verse Comic Ink & Ben-Day Halftone Pop — fighter cutout in front of radiating comic bursts."""
    w, h = 576, 1024
    img = _grad_bg(w, h, (56, 206, 250), (14, 52, 104), 0.35, 0.90)
    # Radial comic action speed-lines behind SEEKFREE headline
    rays = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    cx_r, cy_r = w * 0.5, 420
    for deg in range(0, 360, 12):
        rad = math.radians(deg)
        rad2 = math.radians(deg + 4.5)
        rd.polygon([
            (cx_r + 90 * math.cos(rad), cy_r + 90 * math.sin(rad)),
            (cx_r + 650 * math.cos(rad), cy_r + 650 * math.sin(rad)),
            (cx_r + 650 * math.cos(rad2), cy_r + 650 * math.sin(rad2)),
        ], fill=(220, 252, 255, 55))
    img.alpha_composite(rays)
    _add_halftone_overlay(img, (16, 16, w - 16, 420), step=14, color=(220, 252, 255), max_alpha=72)

    d = ImageDraw.Draw(img)
    d.rectangle((36, 42, 248, 78), fill=(228, 36, 78, 255), outline=(12, 16, 32, 255), width=3)
    draw_text(img, (142, 60), "CYBER ARMOR", 24, "bebas", (255, 250, 252, 255))
    # Comic offset shadow + bold SEEKFREE headline behind cutout
    draw_text(img, (w * 0.5 + 6, 204), "SEEKFREE", 162, "bebas", (10, 20, 44, 240))
    draw_text(img, (w * 0.5, 198), "SEEKFREE", 162, "bebas", (250, 254, 255, 250), stroke_width=5, stroke_fill=(12, 48, 92, 255))
    draw_text(img, (w * 0.5, 294), "SECTOR 18 // TACTICAL MK-IV", 22, "chakra_th", (12, 26, 52, 240))

    # Alpha-extracted fighter stylized through Spider-Verse Comic Ink & Ben-Day Halftone!
    photo = _load_cc0_photo("cyber_armor_fighter", w + 60, 860, centering=(0.48, 0.16))
    graded = _apply_cyberpunk_grade(photo, (18, 38, 82), (255, 152, 214), contrast=1.34, sat=1.38, vignette=0.0)
    cutout_raw = _extract_dark_bg_subject(graded, low=0.05, high=0.19)
    cutout = _comic_ink_halftone(cutout_raw, ink_rgb=(12, 16, 38), dot_rgb=(255, 54, 164), dot_step=7)
    rim = cutout.split()[3].filter(ImageFilter.GaussianBlur(8))
    rim_img = Image.new("RGBA", cutout.size, (84, 246, 255, 0))
    rim_img.putalpha(rim)
    img.alpha_composite(rim_img, (-34, 178))
    img.alpha_composite(cutout, (-30, 184))

    hud = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hud)
    hd.polygon([(0, h - 224), (w, h - 268), (w, h), (0, h)], fill=(12, 18, 30, 236))
    img.alpha_composite(hud)
    d = ImageDraw.Draw(img)
    d.line([(0, h - 224), (w, h - 268)], fill=(84, 246, 255, 245), width=4)
    draw_vertical_text(img, w - 42, 410, 42, "戦術外骨格", 34, "dela_jp", (255, 255, 255, 245), stroke_width=3, stroke_fill=(12, 18, 42, 255))
    for hx in range(24, w - 32, 34):
        d.polygon([(hx, h - 208), (hx + 18, h - 210), (hx + 8, h - 192), (hx - 10, h - 190)], fill=(255, 212, 48, 245))
    draw_text(img, (32, h - 156), "零界装甲  ·  TACTICAL GEN-4", 28, "zcool_qingke", (112, 246, 255, 255), anchor="lm")
    draw_text(img, (32, h - 98), "AUTHORITY SPEC  //  ACTIVE DEFENSE", 21, "chakra_th", (236, 242, 250, 240), anchor="lm")
    _draw_barcode_and_regmarks(img, w - 156, h - 78, bw=120, bh=28, color=(130, 244, 255, 220))
    d.rectangle((0, 0, w - 1, h - 1), outline=(14, 20, 34, 255), width=8)
    return img


def build_b03_groobfy_southpaw() -> Image.Image:
    """B03: 3-Color Misregistered Risograph Indie Zine — SONORA SOUTH PAW on tactile cotton paper."""
    w, h = 512, 1024
    img = _grad_bg(w, h, (172, 242, 206), (244, 240, 228), 0.15, 0.85)
    # 3-plate misregistered Risograph screenprint (teal shadow + mint midtone + coral highlight)
    photo = _load_cc0_photo("sunglasses_man_cc0", w, 720, centering=(0.45, 0.25))
    riso = _risograph_3color(
        photo, paper_rgb=(244, 240, 228),
        ink1_rgb=(14, 52, 48), ink2_rgb=(64, 218, 168), ink3_rgb=(255, 86, 104), dot_step=7,
    )
    riso.putalpha(_feather_mask_top(w, 720, 0.02, 0.24))
    img.alpha_composite(riso, (0, 304))

    d = ImageDraw.Draw(img)
    # Paper texture specks on upper header
    rng_p = random.Random(33)
    for _ in range(180):
        px, py = rng_p.randint(8, w - 8), rng_p.randint(8, 320)
        d.point((px, py), fill=(18, 52, 46, rng_p.randint(24, 64)))

    # Original SONORA equalizer disc mark
    d.ellipse((116, 32, 162, 78), fill=(14, 52, 48, 255))
    for bx, bh in [(126, 14), (134, 24), (142, 18), (150, 12)]:
        d.rectangle((bx, 55 - bh // 2, bx + 4, 55 + bh // 2), fill=(134, 242, 194, 255))
    draw_text(img, (296, 55), "SONORA", 36, "syne", (14, 52, 48, 255))

    # Risograph misregistered overprint offset (coral + mint ghost + deep teal ink)
    draw_text(img, (261, 147), "SOUTH", 92, "bungee", (255, 86, 104, 185))
    draw_text(img, (251, 140), "SOUTH", 92, "bungee", (14, 52, 48, 255))
    draw_text(img, (261, 239), "PAW", 92, "bungee", (64, 206, 162, 205))
    draw_text(img, (251, 232), "PAW", 92, "bungee", (14, 52, 48, 255))
    draw_text(img, (256, 308), "서울사운드 // WORLD TOUR", 26, "blackhan_kr", (18, 58, 46, 255))
    draw_vertical_text(img, w - 34, 420, 38, "限定配信", 30, "dela_jp", (244, 240, 228, 245), stroke_width=2, stroke_fill=(14, 52, 48, 255))

    bar = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bar)
    bd.rounded_rectangle((28, h - 134, w - 28, h - 34), radius=14, fill=(14, 38, 36, 228), outline=(122, 244, 196, 200), width=2)
    img.alpha_composite(bar)
    d = ImageDraw.Draw(img)
    d.line([(54, h - 68), (w - 54, h - 68)], fill=(68, 104, 94, 255), width=5)
    d.line([(54, h - 68), (316, h - 68)], fill=(122, 248, 196, 255), width=5)
    d.ellipse((308, h - 77, 326, h - 59), fill=(255, 96, 114, 255))
    draw_text(img, (54, h - 102), "RISO EDITION · VOL.04", 16, "syne", (142, 248, 202, 255), anchor="lm")
    draw_text(img, (w - 54, h - 102), "02:14", 22, "chakra_th", (244, 240, 228, 235), anchor="rm")
    d.rectangle((0, 0, w - 1, h - 1), outline=(18, 36, 34, 255), width=8)
    return img


def build_b04_pulse_audio() -> Image.Image:
    """B04: Avant-Garde VHS Glitch / Pixel-Sort CRT Cover — chromatic split, tracking shear & scanlines."""
    w, h = 768, 768
    photo = _load_cc0_photo("audio_neon_portrait", w, h, centering=(0.5, 0.30))
    graded = _apply_cyberpunk_grade(photo, (18, 30, 74), (132, 242, 255), contrast=1.32, sat=1.38, vignette=0.22)
    img = _vhs_crt_glitch_art(graded.convert("RGB"), seed=404)

    # Chromatic shifted pink/magenta glitch inset box
    slice_raw = graded.convert("RGB").crop((410, 44, 724, 460))
    slice_mag = _apply_cyberpunk_grade(slice_raw, (98, 18, 92), (255, 134, 228), contrast=1.35, sat=1.45, vignette=0.0).convert("RGB")
    slice_glitch = _vhs_crt_glitch_art(slice_mag, seed=808)
    img.paste(slice_glitch, (424, 34))

    d = ImageDraw.Draw(img)
    d.rectangle((26, 26, w - 26, h - 26), outline=(112, 244, 255, 220), width=3)
    d.rectangle((422, 32, 738, 452), outline=(255, 76, 186, 220), width=2)
    d.line([(26, 488), (w - 26, 488)], fill=(255, 255, 255, 195), width=2)

    fade = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fade)
    fd.rectangle((28, 490, w - 28, h - 28), fill=(10, 14, 28, 228))
    img.alpha_composite(fade)
    d = ImageDraw.Draw(img)

    d.ellipse((46, 46, 174, 174), fill=(255, 58, 98, 245), outline=(255, 248, 250, 255), width=3)
    draw_text(img, (110, 102), "HI-RES", 32, "bungee", (255, 255, 255, 255))
    draw_text(img, (110, 136), "96KHZ", 20, "syne", (255, 224, 140, 255))

    # Chromatic glitch ghost + crisp beveled PULSE headline separated from AUDIO pill
    draw_text(img, (57, 562), "PULSE", 104, "bungee", (255, 58, 176, 210), anchor="lm")
    draw_text(img, (47, 562), "PULSE", 104, "bungee", (64, 244, 255, 210), anchor="lm")
    draw_text(img, (52, 562), "PULSE", 104, "bungee", (248, 252, 255, 255), anchor="lm", stroke_width=4, stroke_fill=(14, 20, 42, 255))
    d.rounded_rectangle((468, 520, 718, 600), radius=10, fill=(20, 36, 68, 240), outline=(102, 244, 255, 240), width=3)
    draw_text(img, (593, 546), "AUDIO", 36, "syne", (102, 244, 255, 255))
    draw_text(img, (593, 580), "FM 94.8 STEREO", 20, "chakra_th", (255, 132, 210, 255))
    draw_text(img, (52, 678), "КИБЕР-ЗВУК // ネオン波動", 28, "russo_ru", (128, 246, 255, 255), anchor="lm")

    heights = [26, 54, 38, 72, 46, 62, 34]
    for bi, bh_bar in enumerate(heights):
        bx = 568 + bi * 22
        d.rectangle((bx, 712 - bh_bar, bx + 13, 712), fill=(92, 242, 255, 240) if bi % 2 == 0 else (255, 96, 186, 240))
    d.rectangle((0, 0, w - 1, h - 1), outline=(22, 26, 36, 255), width=8)
    return img


def build_b05_gourmet_ramen() -> Image.Image:
    """B05: Modern Japanese Woodblock / Sumi-e Culinary Print — carved ramen illustration + stylized steam."""
    w, h = 1024, 512
    photo = _load_cc0_photo("tonkotsu_ramen_cc0", 780, h, centering=(0.56, 0.52))
    wood = _woodblock_culinary_print(photo)
    img = Image.new("RGBA", (w, h), (22, 16, 14, 255))
    img.alpha_composite(wood, (244, 0))

    # Subtle curved stylized woodblock steam wisps rising over right ramen bowl
    steam = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(steam)
    for sx0 in (635, 725, 815):
        pts_s = [(sx0 + int(16 * math.sin(k * 0.65)), 245 - k * 24) for k in range(10)]
        sd.line(pts_s, fill=(255, 242, 206, 125), width=6)
    img.alpha_composite(steam.filter(ImageFilter.GaussianBlur(2.0)))

    rib = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rib)
    rd.polygon([(0, 0), (510, 0), (380, h), (0, h)], fill=(20, 15, 18, 242))
    rd.polygon([(510, 0), (534, 0), (404, h), (380, h)], fill=(214, 48, 30, 250))
    rd.polygon([(534, 0), (542, 0), (412, h), (404, h)], fill=(255, 198, 72, 250))
    img.alpha_composite(rib)
    d = ImageDraw.Draw(img)

    # Traditional vermilion hanko seal
    d.rounded_rectangle((38, 36, 122, 120), radius=10, fill=(210, 42, 30, 255), outline=(255, 224, 172, 180), width=2)
    draw_text(img, (80, 78), "極", 56, "yujiboku_jp", (255, 244, 226, 255))
    draw_text(img, (142, 62), "濃厚豚骨スープ", 28, "dela_jp", (255, 196, 98, 255), anchor="lm")
    draw_text(img, (142, 98), "GOURMET RAMEN 24H", 24, "bebas", (236, 238, 242, 240), anchor="lm")

    draw_text(img, (38, 194), "極上豚骨", 74, "yujiboku_jp", (255, 248, 232, 255), anchor="lm", stroke_width=3, stroke_fill=(38, 14, 10, 255))
    draw_text(img, (38, 274), "深夜炙り麺", 62, "dela_jp", (255, 194, 72, 255), anchor="lm")
    d.line([(38, 330), (390, 330)], fill=(255, 212, 118, 165), width=2)

    draw_text(img, (38, 410), "¥890", 98, "bebas", (255, 220, 68, 255), anchor="lm", stroke_width=3, stroke_fill=(32, 12, 8, 255))
    d.rounded_rectangle((220, 378, 294, 414), radius=6, fill=(216, 44, 32, 255))
    draw_text(img, (257, 396), "税込", 22, "dela_jp", (255, 255, 255, 255))
    draw_text(img, (222, 438), "DOCK 9 // OPEN", 24, "chakra_th", (255, 178, 112, 255), anchor="lm")
    d.rectangle((0, 0, w - 1, h - 1), outline=(24, 20, 22, 255), width=8)
    return img


# ---------------------------------------------------------------------------
# Category B Alternate Slides (B01_alt - B05_alt) for PPT Entrance/Exit Cycling
# ---------------------------------------------------------------------------

def build_b01_alt_sonic_core() -> Image.Image:
    """B01 Alt: Technical CAD / Neon X-Ray Schematic Blueprint — glowing wireframe headphones & acoustic rings."""
    w, h = 1024, 512
    img = _grad_bg(w, h, (8, 16, 40), (20, 42, 84), 0.7, 0.4)
    acc = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ad = ImageDraw.Draw(acc)
    ad.polygon([(595, 0), (w, 0), (w, h), (415, h)], fill=(198, 26, 78, 195))
    ad.polygon([(575, 0), (595, 0), (415, h), (395, h)], fill=(72, 242, 255, 245))
    img.alpha_composite(acc)
    _add_halftone_overlay(img, (24, 24, 480, 488), step=16, color=(82, 240, 255), max_alpha=56)

    wm_s = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_text(wm_s, (540, 290), "ACOUSTIC", 180, "anton", (72, 242, 255, 30))
    img.alpha_composite(wm_s)

    # X-Ray Wireframe Stylized Headphones rotated +14 deg
    hp = _load_cc0_photo("headphones_white_cc0", 520, 400, centering=(0.5, 0.5))
    xray = _xray_schematic_stylize(hp, bg_rgb=(14, 24, 56), wire_rgb=(96, 248, 255), accent_rgb=(255, 214, 92))
    hp_rot = xray.rotate(14, resample=Image.Resampling.BICUBIC, expand=False)
    hp_mask = Image.new("L", hp_rot.size, 0)
    md = ImageDraw.Draw(hp_mask)
    md.ellipse((42, 20, hp_rot.size[0] - 42, hp_rot.size[1] - 20), fill=235)
    hp_mask = hp_mask.filter(ImageFilter.GaussianBlur(18))
    hp_rot.putalpha(hp_mask)
    img.alpha_composite(hp_rot, (470, 56))

    d = ImageDraw.Draw(img)
    # Polar decibel telemetry rings & CAD callout leader lines around X-ray headphones
    cx_h, cy_h = 720, 256
    for rad, col in [(208, (255, 214, 120, 125)), (170, (96, 246, 255, 155)), (132, (255, 255, 255, 110))]:
        d.ellipse((cx_h - rad, cy_h - rad, cx_h + rad, cy_h + rad), outline=col, width=2)
    d.line([(610, 118), (546, 74), (492, 74)], fill=(255, 218, 92, 225), width=2)
    draw_text(img, (488, 56), "Ø50MM DRIVER", 18, "chakra_th", (255, 224, 108, 240), anchor="rm")
    d.line([(818, 368), (878, 418), (944, 418)], fill=(96, 246, 255, 225), width=2)
    draw_text(img, (944, 400), "-48DB ANC", 18, "chakra_th", (130, 248, 255, 240), anchor="rm")

    d.rounded_rectangle((40, 36, 336, 74), radius=6, fill=(72, 242, 255, 255))
    draw_text(img, (188, 55), "CAD SPEC // STUDIO", 17, "syne", (10, 18, 42, 255))
    _chrome_gradient_text(
        img, (40, 126), "SONIC", 58, "unbounded",
        (255, 255, 255), (144, 240, 255), (84, 184, 255),
        stroke_col=(12, 22, 48, 255), shadow_col=(10, 18, 42, 220), anchor="lm",
    )
    draw_text(img, (310, 126), "CORE", 60, "zen_tokyo", (72, 242, 255, 255), anchor="lm")
    draw_text(img, (42, 198), "HIFI-X9 // 旗艦空間音響", 28, "dela_jp", (255, 220, 92, 255), anchor="lm")

    pts_w = [(44 + xi * 5, 268 + int(22 * math.sin(xi * 0.42) * math.sin(xi * 0.09))) for xi in range(74)]
    d.line(pts_w, fill=(92, 246, 255, 230), width=3)
    for bx, lbl in [(42, "50MM DRIVER"), (174, "ANC -48DB"), (298, "96KHZ")]:
        d.rectangle((bx, 314, bx + 116, 346), outline=(140, 244, 255, 200), width=2)
        draw_text(img, (bx + 58, 330), lbl, 16, "chakra_th", (236, 248, 255, 245))

    d.rounded_rectangle((40, 384, 244, 462), radius=8, fill=(14, 22, 44, 235), outline=(255, 220, 92, 235), width=3)
    draw_text(img, (142, 424), "¥49,800", 48, "bungee", (255, 255, 255, 255))
    _draw_barcode_and_regmarks(img, 290, 408, bw=126, bh=30, color=(130, 244, 255, 220))
    draw_vertical_text(img, w - 46, 108, 62, "超重低音", 44, "dela_jp", (255, 248, 250, 240))
    d.rectangle((0, 0, w - 1, h - 1), outline=(22, 28, 44, 255), width=8)
    return img


def build_b02_alt_apex_storm() -> Image.Image:
    """B02 Alt: Akira / Redline Speed-Line Manga Motorsport Poster — stylized bike + exhaust motion arcs."""
    w, h = 576, 1024
    img = _grad_bg(w, h, (242, 88, 22), (14, 136, 204), 0.25, 0.88)
    photo = _load_cc0_photo("cyberpunk_industrial", w - 58, 740, centering=(0.48, 0.35))
    manga = _manga_speed_poster(
        photo, dark_rgb=(16, 20, 38), mid_rgb=(242, 88, 22), hi_rgb=(255, 226, 128), accent_rgb=(76, 244, 255),
    )
    manga.putalpha(_feather_mask_top(w - 58, 740, 0.0, 0.16))
    img.alpha_composite(manga, (0, 210))
    _add_halftone_overlay(img, (0, 0, w - 60, 250), step=14, color=(255, 232, 180), max_alpha=72)

    d = ImageDraw.Draw(img)
    # Glowing cyan wheel/exhaust motion arcs
    d.arc((-80, 560, 460, 960), start=195, end=330, fill=(84, 246, 255, 210), width=4)
    d.arc((-60, 585, 430, 935), start=205, end=322, fill=(255, 224, 92, 195), width=3)

    d.rectangle((w - 64, 0, w, h - 220), fill=(18, 22, 32, 245))
    draw_vertical_text(img, w - 32, 96, 62, "暴風都市・極速狂飆", 36, "dela_jp", (255, 202, 72, 250))

    _chrome_gradient_text(
        img, (28, 92), "APEX", 118, "fugaz",
        (255, 252, 240), (255, 202, 72), (255, 86, 24),
        stroke_col=(20, 14, 22, 255), shadow_off=(6, 6), shadow_col=(14, 18, 36, 225), anchor="lm",
    )
    draw_text(img, (32, 206), "STORM", 82, "bungee_shade", (96, 246, 255, 255), anchor="lm")
    d.rounded_rectangle((24, 266, 366, 298), radius=4, fill=(16, 20, 32, 238))
    draw_text(img, (195, 282), "GP-88 // SEC-18 CIRCUIT", 14, "syne", (255, 214, 72, 255))

    hud = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hud)
    hd.polygon([(0, h - 216), (w, h - 246), (w, h), (0, h)], fill=(12, 16, 26, 242))
    img.alpha_composite(hud)
    d = ImageDraw.Draw(img)
    for ci in range(18):
        if ci % 2 == 0:
            d.rectangle((24 + ci * 28, h - 204, 48 + ci * 28, h - 190), fill=(255, 202, 72, 235))
    draw_text(img, (w * 0.5, h - 144), "暴風都市 // CHAPTER 18", 34, "dela_jp", (255, 198, 72, 255))
    draw_text(img, (w * 0.5, h - 94), "EXTREME STREET CIRCUIT  ·  IMAX", 16, "syne", (232, 242, 252, 240))
    _draw_barcode_and_regmarks(img, 228, h - 56, bw=120, bh=24, color=(255, 188, 72, 220))
    d.rectangle((0, 0, w - 1, h - 1), outline=(22, 24, 32, 255), width=8)
    return img


def build_b03_alt_neon_heart() -> Image.Image:
    """B03 Alt: Acid-Graphics / Pop-Art Warhol Silkscreen — vibrant silkscreen contrast & cyan starbursts."""
    w, h = 512, 1024
    img = _grad_bg(w, h, (250, 224, 36), (255, 162, 24), 0.25, 0.90)
    d = ImageDraw.Draw(img)
    d.polygon([(0, 175), (w, 95), (w, 330), (0, 410)], fill=(228, 28, 106, 255))
    _add_halftone_overlay(img, (0, 95, w, 410), step=14, color=(18, 18, 24), max_alpha=46)

    wm = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_text(wm, (165, 232), "94.8", 118, "rubik_mono", (255, 255, 255, 48))
    img.alpha_composite(wm)

    d = ImageDraw.Draw(img)
    d.polygon([(18, 306), (w - 64, 270), (w - 64, 838), (18, 874)], fill=(16, 14, 22, 255))
    photo = _load_cc0_photo("sunglasses_cyber_guy", w - 110, 520, centering=(0.58, 0.45))
    silk = _popart_silkscreen(photo, dark_rgb=(16, 10, 24), mid_rgb=(238, 26, 98), hi_rgb=(255, 228, 244))
    img.paste(silk, (30, 320))

    # Crisp Pop-Art 4-point starburst sparkles around neon heart frame
    d = ImageDraw.Draw(img)
    _draw_starburst(d, 74, 372, 22, 7, 4, fill=(84, 246, 255, 245), outline=(16, 14, 22, 255), width=2)
    _draw_starburst(d, w - 108, 790, 24, 8, 4, fill=(250, 224, 42, 245), outline=(16, 14, 22, 255), width=2)

    for cx, cy, sx, sy in [(34, 324, 1, 1), (w - 86, 324, -1, 1), (34, 836, 1, -1), (w - 86, 836, -1, -1)]:
        d.line([(cx, cy), (cx + sx * 22, cy)], fill=(255, 255, 255, 230), width=3)
        d.line([(cx, cy), (cx, cy + sy * 22)], fill=(255, 255, 255, 230), width=3)

    d.rectangle((w - 58, 270, w - 12, 838), fill=(18, 18, 24, 245))
    draw_vertical_text(img, w - 35, 322, 56, "심야방송네온", 30, "blackhan_kr", (250, 224, 42, 255))

    draw_text(img, (28, 76), "HEART", 90, "bungee_shade", (18, 18, 22, 255), anchor="lm")
    draw_text(img, (28, 168), "BEAT", 78, "syne", (255, 255, 255, 255), anchor="lm", stroke_width=4, stroke_fill=(18, 18, 22, 255))
    d.ellipse((w - 134, 178, w - 24, 288), fill=(255, 42, 98, 248), outline=(255, 255, 255, 255), width=3)
    draw_text(img, (w - 79, 222), "LIVE", 28, "bungee", (255, 255, 255, 255))
    draw_text(img, (w - 79, 254), "ON AIR", 18, "syne", (255, 232, 92, 255))

    draw_text(img, (28, h - 104), "네온하트 // FM 94.8", 34, "blackhan_kr", (18, 18, 22, 255), anchor="lm")
    d.rounded_rectangle((28, h - 68, 284, h - 32), radius=6, fill=(18, 18, 22, 255))
    draw_text(img, (156, h - 50), "TUE-SUN 22:00-04:00", 19, "chakra_th", (250, 224, 36, 255))
    _draw_barcode_and_regmarks(img, 368, h - 66, bw=112, bh=28, color=(18, 18, 22, 235))
    d.rectangle((0, 0, w - 1, h - 1), outline=(22, 22, 26, 255), width=8)
    return img


def build_b04_alt_amber_lounge() -> Image.Image:
    """B04 Alt: 1920s Art-Deco Gold-Foil & Noir Lithograph — monochrome cocktails + radiating gold sunburst rays."""
    w, h = 768, 768
    photo = _load_cc0_photo("cocktails_neon_photo", w, h, centering=(0.5, 0.45))
    img = _artdeco_noir_litho(photo, gold_rgb=(255, 206, 98), rose_rgb=(255, 96, 168))

    # Stepped Art-Deco top/bottom scrim + geometric corner gold sunburst fans
    scrim = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scrim)
    sd.rectangle((0, 0, w, 178), fill=(14, 10, 18, 222))
    sd.rectangle((0, h - 178, w, h), fill=(14, 10, 18, 226))
    # Geometric Art-Deco sunburst rays radiating from top-center & bottom-center
    for ang_deg in range(-65, 66, 13):
        a = math.radians(ang_deg)
        sd.line([(w * 0.5, 24), (w * 0.5 + 165 * math.sin(a), 24 + 135 * math.cos(a))], fill=(255, 204, 96, 82), width=2)
        sd.line([(w * 0.5, h - 24), (w * 0.5 + 165 * math.sin(a), h - 24 - 135 * math.cos(a))], fill=(255, 204, 96, 82), width=2)
    img.alpha_composite(scrim)

    d = ImageDraw.Draw(img)
    d.rectangle((24, 24, w - 24, h - 24), outline=(255, 202, 92, 245), width=4)
    d.rectangle((38, 38, w - 38, h - 38), outline=(255, 118, 178, 195), width=2)
    # Art-Deco corner chamfer stepped diamonds
    for cx, cy in [(38, 38), (w - 38, 38), (38, h - 38), (w - 38, h - 38)]:
        d.polygon([(cx, cy - 10), (cx + 10, cy), (cx, cy + 10), (cx - 10, cy)], fill=(255, 206, 96, 240))
    _chrome_gradient_text(
        img, (w * 0.5, 94), "AMBER LOUNGE", 74, "bebas",
        (255, 244, 196), (255, 196, 78), (218, 128, 36),
        stroke_col=(20, 12, 16, 255), shadow_off=(3, 3), shadow_col=(0, 0, 0, 210), anchor="mm",
    )
    draw_text(img, (w * 0.5, 148), "COCKTAILS  ·  VINYL  ·  MIDNIGHT", 24, "chakra_th", (130, 242, 255, 240))
    draw_text(img, (w * 0.5, h - 114), "琥珀倶楽部", 64, "yujiboku_jp", (255, 240, 210, 255))
    draw_text(img, (w * 0.5, h - 54), "SKY BAR 24F // OPEN TILL DAWN", 24, "bebas", (255, 152, 92, 245))
    return img


def build_b05_alt_wagyu_burger() -> Image.Image:
    """B05 Alt: 1960s American Diner Retro-Pop Gouache & Sunburst (tight crop preserved, zero branded paper)."""
    w, h = 1024, 512
    matches = sorted(PHOTOS_DIR.glob("classic_burger_cc0.*"))
    if matches:
        with Image.open(matches[0]) as im:
            cw, ch = im.size
            crop_im = im.convert("RGB").crop((int(cw * 0.12), int(ch * 0.12), int(cw * 0.62), int(ch * 0.62)))
            photo = ImageOps.fit(crop_im, (720, h), method=Image.Resampling.LANCZOS, centering=(0.50, 0.45))
    else:
        photo = Image.new("RGB", (720, h), (36, 18, 14))
    # Retro-Pop Gouache painterly posterization + comic ink outlines!
    gouache = _retro_pop_gouache(photo)
    # Feather lower & right tray edge smoothly into dark slate so zero paper wrapper text appears
    ys_b = np.clip((np.linspace(0.0, 1.0, h)[:, None] - 0.66) / 0.24, 0.0, 1.0)
    xs_r = np.clip((np.linspace(0.0, 1.0, 720)[None, :] - 0.78) / 0.22, 0.0, 1.0)
    edge_a = np.maximum(ys_b, ys_b * 0.4 + xs_r * 0.85)
    slate = np.zeros((h, 720, 4), dtype=np.uint8)
    slate[:, :, :3] = (22, 12, 12)
    slate[:, :, 3] = (np.clip(edge_a, 0.0, 1.0) * 248.0).astype(np.uint8)
    gouache.alpha_composite(Image.fromarray(slate, "RGBA"))

    # Radial vintage yellow/crimson diner sunburst behind the burger
    img = Image.new("RGBA", (w, h), (22, 12, 12, 255))
    img.alpha_composite(gouache, (304, 0))
    burst_overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bd = ImageDraw.Draw(burst_overlay)
    for bi in range(0, 360, 24):
        a0, a1 = math.radians(bi), math.radians(bi + 10)
        bd.polygon([
            (720, 256),
            (720 + 620 * math.cos(a0), 256 + 620 * math.sin(a0)),
            (720 + 620 * math.cos(a1), 256 + 620 * math.sin(a1)),
        ], fill=(255, 214, 62, 34))
    img.alpha_composite(burst_overlay)

    rib = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rib)
    rd.polygon([(0, 0), (490, 0), (355, h), (0, h)], fill=(198, 34, 24, 244))
    rd.polygon([(490, 0), (512, 0), (377, h), (355, h)], fill=(255, 212, 48, 250))
    img.alpha_composite(rib)
    _add_halftone_overlay(img, (16, 16, 440, 260), step=16, color=(255, 224, 120), max_alpha=68)

    d = ImageDraw.Draw(img)
    d.rounded_rectangle((36, 36, 268, 76), radius=8, fill=(18, 14, 16, 245))
    draw_text(img, (152, 56), "DOUBLE WAGYU // 24H", 24, "bebas", (255, 218, 68, 255))
    draw_text(img, (36, 144), "爆汁！", 76, "dela_jp", (255, 232, 74, 255), anchor="lm", stroke_width=4, stroke_fill=(24, 12, 10, 255))
    draw_text(img, (36, 228), "炙りバーガー", 62, "dela_jp", (255, 255, 255, 255), anchor="lm", stroke_width=4, stroke_fill=(24, 12, 10, 255))
    # 16-point retro-pop starburst price badge!
    _draw_starburst(d, 134, 392, 106, 82, 16, fill=(255, 214, 44, 255), outline=(22, 14, 12, 255), width=5)
    draw_text(img, (134, 372), "¥680", 62, "bebas", (196, 24, 18, 255))
    draw_text(img, (134, 428), "LIMITED SET", 20, "chakra_th", (22, 14, 12, 255))
    d.rectangle((0, 0, w - 1, h - 1), outline=(24, 16, 14, 255), width=8)
    return img


# ---------------------------------------------------------------------------
# Category B: B06-B09 Kabukicho Weathered Backlit Acrylic Lightboxes
# ---------------------------------------------------------------------------

def build_b06_waraya_izakaya() -> Image.Image:
    """Original Kabukicho izakaya lightbox 元祖 汐屋 (matches approved milky acrylic + brush calligraphy aesthetic)."""
    w, h = 1024, 480
    img = _make_backlit_acrylic(w, h, (228, 224, 214), tube_count=3, grime_strength=0.34)
    d = ImageDraw.Draw(img)
    d.rectangle((10, h - 88, w - 11, h - 11), fill=(24, 26, 28, 255))
    draw_text(img, (w * 0.5, h - 49), "ニバリス飲料  //  浮港サイバーエール", 30, "rocknroll_jp", (222, 224, 226, 255))
    draw_vertical_text(img, 108, 120, 74, "深夜酒場", 48, "reggae_jp", (34, 32, 30, 255))
    d.rounded_rectangle((178, 86, 304, 288), radius=8, outline=(196, 138, 72, 255), width=5)
    draw_text(img, (241, 188), "汐", 104, "yujiboku_jp", (196, 138, 72, 255))
    draw_vertical_text(img, 360, 122, 92, "元祖", 64, "yujiboku_jp", (28, 26, 24, 255))
    draw_text(img, (690, 198), "汐屋", 210, "yujiboku_jp", (20, 18, 18, 255))
    return img


def build_b07_cleaning_shop() -> Image.Image:
    """Generic word クリーニング dusty pink-white acrylic + thick outlined pop katakana (zero trademark)."""
    w, h = 1024, 384
    img = _make_backlit_acrylic(w, h, (232, 198, 212), tube_count=2, grime_strength=0.30)
    draw_text(
        img, (w * 0.5, h * 0.48), "クリーニング", 156, "potta_jp",
        fill=(242, 238, 242, 255), stroke_width=14, stroke_fill=(136, 44, 72, 255)
    )
    return img


def build_b08_torikizoku_golden() -> Image.Image:
    """Original yakitori lightbox 鳥天狗 TORITENGU (matches approved warm golden yellow backlit aesthetic)."""
    w, h = 1024, 440
    img = _make_backlit_acrylic(w, h, (230, 196, 78), tube_count=2, grime_strength=0.38)
    d = ImageDraw.Draw(img)
    d.rectangle((10, 290, w - 11, 376), fill=(232, 228, 220, 255))
    draw_text(img, (w * 0.5, 162), "鳥天狗", 172, "yujiboku_jp", (134, 46, 24, 255))
    draw_text(img, (w * 0.5, 333), "TORITENGU  //  炭火焼鳥", 44, "dokdo_kr", (84, 52, 28, 255))
    return img


def build_b09_daiki_suisan() -> Image.Image:
    """Original seafood market lightbox 海王水産 (matches approved vermilion backlit aesthetic)."""
    w, h = 1024, 420
    img = _make_backlit_acrylic(w, h, (216, 62, 26), tube_count=2, grime_strength=0.28)
    d = ImageDraw.Draw(img)
    d.rectangle((892, 8, 908, h - 9), fill=(42, 34, 32, 255))
    draw_text(img, (448, h * 0.48), "海王水産", 180, "dela_jp", (242, 240, 236, 255))
    draw_text(img, (960, h * 0.48), "市場", 42, "dela_jp", (242, 240, 236, 255))
    return img


# ---------------------------------------------------------------------------
# Category B: B10-B11 Vertical Projecting Sleeve Lightboxes & B12 Overpass Ticker
# ---------------------------------------------------------------------------

def build_b10_karaoke_sleeve() -> Image.Image:
    """Original cyan sleeve lightbox カラオケ城 (matches approved neon cyan sleeve aesthetic)."""
    w, h = 320, 1024
    img = _make_backlit_acrylic(w, h, (56, 176, 230), tube_count=2, vertical_tubes=True, grime_strength=0.24)
    draw_vertical_text(
        img, w * 0.5, 150, 185, "カラオケ城", 148, "potta_jp",
        fill=(218, 42, 34, 255), stroke_width=14, stroke_fill=(240, 242, 246, 255)
    )
    return img


def build_b11_isomaru_sleeve() -> Image.Image:
    """Original aged cream sleeve lightbox 潮丸水産 24時間 (matches approved red stamp + brush calligraphy aesthetic)."""
    w, h = 320, 1024
    img = _make_backlit_acrylic(w, h, (228, 224, 214), tube_count=2, vertical_tubes=True, grime_strength=0.35)
    d = ImageDraw.Draw(img)
    d.ellipse((62, 48, 258, 228), outline=(196, 48, 34, 255), width=12)
    draw_text(img, (160, 138), "海", 122, "yujiboku_jp", (196, 48, 34, 255))
    draw_vertical_text(img, 160, 326, 136, "潮丸水産", 126, "yujiboku_jp", (20, 18, 18, 255))
    draw_text(img, (160, 846), "24", 104, "bebas", (206, 58, 36, 255))
    draw_text(img, (160, 944), "時間", 74, "yujiboku_jp", (206, 58, 36, 255))
    return img


def build_b12_overpass_ticker() -> Image.Image:
    """Segmented Shibuya overpass LED commercial + transit ribbon."""
    w, h = 1024, 192
    img = Image.new("RGBA", (w, h), (8, 12, 18, 255))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, w, 10), fill=(48, 232, 210, 220))
    d.rectangle((0, h - 10, w, h), fill=(255, 92, 168, 220))
    # Left yellow/black diagonal hazard chevron block
    for hx in range(-12, 86, 28):
        d.polygon([(hx, 20), (hx + 16, 20), (hx + 36, h // 2), (hx + 16, h - 20), (hx, h - 20), (hx + 20, h // 2)], fill=(255, 214, 48, 245))
    d.rounded_rectangle((112, 24, 346, 68), radius=6, fill=(64, 238, 214, 255))
    draw_text(img, (229, 46), "SEC-18 軌道交通", 24, "dela_jp", (8, 14, 22, 255))
    draw_text(img, (370, 46), "アクアを発表する  //  КИБЕР", 32, "dotgothic_jp", (112, 248, 228, 255), anchor="lm")
    d.rounded_rectangle((112, 104, 198, 152), radius=6, fill=(238, 44, 92, 255))
    draw_text(img, (155, 128), "LIVE", 30, "bebas", (255, 255, 255, 255))
    draw_text(img, (220, 128), "CITYRAIL EXPRESS  ·  24H", 34, "bebas", (236, 246, 255, 255), anchor="lm")
    draw_text(img, (760, 128), "도심순환 24H", 30, "blackhan_kr", (255, 204, 72, 255))
    return img


# ---------------------------------------------------------------------------
# Category C: Bespoke High-Tech Orbital HUD Ring Strips for 3D Holograms (H01-H04)
# ---------------------------------------------------------------------------

def build_holo_ring_strip(
    tag_main: str,
    tag_sub: str,
    c_a: tuple[int, int, int],
    c_b: tuple[int, int, int],
    font_key: str,
) -> Image.Image:
    """High-tech cylindrical holographic HUD collar surrounding each 3D sculpted hologram."""
    w, h = 1024, 160
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Double telemetry rail lines + fine degree tick marks
    d.rectangle((0, 16, w, 22), fill=(*c_a, 215))
    d.rectangle((0, h - 22, w, h - 16), fill=(*c_b, 210))
    for tx in range(0, w, 24):
        th = 12 if (tx % 96 == 0) else 6
        d.line([(tx, 24), (tx, 24 + th)], fill=(*c_a, 185), width=2)
        d.line([(tx, h - 24 - th), (tx, h - 24)], fill=(*c_b, 185), width=2)
    # Diamond telemetry separator glyphs + crisp dual-language callouts
    for dx in (24, 512):
        d.polygon([(dx, 80), (dx + 14, 66), (dx + 28, 80), (dx + 14, 94)], fill=(*c_b, 235))
    draw_text(img, (268, 76), tag_main, 22, font_key, (*c_a, 245))
    draw_text(img, (776, 76), tag_sub, 20, "syne", (*c_b, 245))
    return img


def write_import_file(png_path: Path, uid: str, mipmaps: bool, fix_alpha_border: bool) -> None:
    content = (
        '[remap]\n\n'
        'importer="texture"\n'
        'type="CompressedTexture2D"\n'
        f'uid="{uid}"\n'
        'path="res://.godot/imported/' + png_path.name + '-0001.ctex"\n'
        'metadata={\n'
        '"vram_texture": true\n'
        '}\n\n'
        '[deps]\n\n'
        f'source_file="res://art/chapter18_air_chase/{png_path.name}"\n'
        f'dest_files=["res://.godot/imported/{png_path.name}-0001.ctex"]\n\n'
        '[params]\n\n'
        'compress/mode=0\n'
        'compress/high_quality=false\n'
        'compress/lossy_quality=0.7\n'
        'compress/hdr_compression=1\n'
        'compress/normal_map=0\n'
        'compress/channel_pack=0\n'
        f'mipmaps/generate={"true" if mipmaps else "false"}\n'
        'mipmaps/limit=-1\n'
        'roughness/mode=0\n'
        'roughness/src_normal=""\n'
        f'process/fix_alpha_border={"true" if fix_alpha_border else "false"}\n'
        'process/premult_alpha=false\n'
        'process/normal_map_invert_y=false\n'
        'process/hdr_as_srgb=false\n'
        'process/hdr_clamp_exposure=false\n'
        'process/size_limit=0\n'
        'detect_3d/compress_to=1\n'
    )
    (png_path.parent / f"{png_path.name}.import").write_text(content, encoding="utf-8")


def main() -> None:
    ART_DIR.mkdir(parents=True, exist_ok=True)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

    # 1. 4096x4096 Billboards & Lightboxes Atlas (B01-B12)
    bb_atlas = Image.new("RGBA", (4096, 4096), (0, 0, 0, 0))
    placements = [
        ("B01", 32, 32, build_b01_quantum_vr()),          # 1024x512
        ("B05", 1088, 32, build_b05_gourmet_ramen()),     # 1024x512
        ("B07", 2144, 32, build_b07_cleaning_shop()),     # 1024x384
        ("B06", 32, 576, build_b06_waraya_izakaya()),     # 1024x480
        ("B08", 1088, 576, build_b08_torikizoku_golden()),# 1024x440
        ("B09", 2144, 576, build_b09_daiki_suisan()),     # 1024x420
        ("B02", 32, 1088, build_b02_seekfree()),          # 576x1024
        ("B03", 640, 1088, build_b03_groobfy_southpaw()), # 512x1024
        ("B04", 1184, 1088, build_b04_pulse_audio()),     # 768x768
        ("B10", 1984, 1088, build_b10_karaoke_sleeve()),  # 320x1024
        ("B11", 2336, 1088, build_b11_isomaru_sleeve()),  # 320x1024
        ("B12", 32, 2144, build_b12_overpass_ticker()),   # 1024x192
        ("B01_alt", 32, 2400, build_b01_alt_sonic_core()),    # 1024x512
        ("B05_alt", 1088, 2400, build_b05_alt_wagyu_burger()),# 1024x512
        ("B02_alt", 32, 2960, build_b02_alt_apex_storm()),    # 576x1024
        ("B03_alt", 640, 2960, build_b03_alt_neon_heart()),   # 512x1024
        ("B04_alt", 1184, 2960, build_b04_alt_amber_lounge()),# 768x768
    ]
    for bid, x, y, tile in placements:
        paste_with_extrude(bb_atlas, tile, x, y, pad=8)
        print(f"PACKED {bid}: ({x}, {y}, {tile.size[0]}, {tile.size[1]})")

    bb_path = ART_DIR / "nivalis_billboards_atlas.png"
    bb_atlas.save(bb_path)
    write_import_file(bb_path, "uid://c18nivbill0002", mipmaps=True, fix_alpha_border=True)

    # 2. 2048x2048 Holograms Orbital HUD Ring Atlas (4 custom data bands for H01-H04 Giant CC0 Sculptures)
    holo_atlas = Image.new("RGBA", (2048, 2048), (0, 0, 0, 0))
    ring_specs = [
        ("H01_RING", 32, 64, build_holo_ring_strip("龍門巨鯉 // CYBER KOI", "ARASAKA PLAZA · 3D HOLO", (255, 178, 56), (255, 68, 152), "yujiboku_jp")),
        ("H02_RING", 32, 288, build_holo_ring_strip("浮港天鯨 // SKY WHALE", "HYDRO AERIAL · 3D HOLO", (68, 240, 255), (192, 86, 255), "dela_jp")),
        ("H03_RING", 32, 512, build_holo_ring_strip("圣殿神像 // CYBER ORACLE", "SHRINE SECTOR · 3D HOLO", (255, 196, 64), (255, 64, 128), "zcool_qingke")),
        ("H04_RING", 32, 736, build_holo_ring_strip("霓虹神像 // CYBER VENUS", "SECTOR-18 ART · 3D HOLO", (72, 238, 255), (255, 58, 176), "dela_jp")),
    ]
    for hid, x, y, tile in ring_specs:
        holo_atlas.paste(tile, (x, y))
        print(f"PACKED {hid}: ({x}, {y}, {tile.size[0]}, {tile.size[1]})")

    holo_path = ART_DIR / "nivalis_holo_brands_atlas.png"
    holo_atlas.save(holo_path)
    write_import_file(holo_path, "uid://c18nivholo0003", mipmaps=False, fix_alpha_border=False)

    # Save legible cropped scratch previews for immediate inspection (V5 clean copyright & new fonts!)
    bb_atlas.crop((0, 0, 3200, 4040)).resize((1440, 1818), Image.Resampling.LANCZOS).save(SCRATCH_DIR / "v5_preview_billboards_atlas.png")

    # Save 5x2 labeled contact sheet of all 10 stylized billboard slides (B01-B05 + B01_alt-B05_alt)
    sheet_tiles = [
        ("B01 CEL ANIME", next(t for bid, _, _, t in placements if bid == "B01")),
        ("B02 COMIC HALFTONE", next(t for bid, _, _, t in placements if bid == "B02")),
        ("B03 3-COLOR RISO", next(t for bid, _, _, t in placements if bid == "B03")),
        ("B04 VHS PIXEL-SORT", next(t for bid, _, _, t in placements if bid == "B04")),
        ("B05 WOODBLOCK PRINT", next(t for bid, _, _, t in placements if bid == "B05")),
        ("B01_alt X-RAY CAD", next(t for bid, _, _, t in placements if bid == "B01_alt")),
        ("B02_alt MANGA SPEED", next(t for bid, _, _, t in placements if bid == "B02_alt")),
        ("B03_alt POP SILKSCREEN", next(t for bid, _, _, t in placements if bid == "B03_alt")),
        ("B04_alt ART-DECO NOIR", next(t for bid, _, _, t in placements if bid == "B04_alt")),
        ("B05_alt RETRO GOUACHE", next(t for bid, _, _, t in placements if bid == "B05_alt")),
    ]
    cw, ch, pad_x, pad_y = 420, 420, 24, 52
    sheet = Image.new("RGBA", (5 * cw + 6 * pad_x, 2 * ch + 3 * pad_y), (16, 20, 28, 255))
    for idx_s, (label_s, tile_s) in enumerate(sheet_tiles):
        col_i = idx_s % 5
        row_i = idx_s // 5
        bx = pad_x + col_i * (cw + pad_x)
        by = pad_y + row_i * (ch + pad_y)
        thumb = ImageOps.contain(tile_s, (cw, ch - 28), method=Image.Resampling.LANCZOS)
        ox = bx + (cw - thumb.width) // 2
        oy = by + 28 + ((ch - 28) - thumb.height) // 2
        sheet.paste(thumb, (ox, oy))
        draw_text(sheet, (bx + cw // 2, by + 12), label_s, 18, "syne", (190, 236, 255, 255))
    sheet.save(SCRATCH_DIR / "v8_nivalis_stylized_10_sheet.png")

    holo_bg = Image.new("RGBA", (1100, 960), (8, 12, 22, 255))
    holo_crop = holo_atlas.crop((0, 0, 1100, 960))
    holo_bg.alpha_composite(holo_crop)
    holo_bg.save(SCRATCH_DIR / "v5_preview_holo_atlas.png")
    print("DONE generating V8 stylized billboards & V5 atlases.")


if __name__ == "__main__":
    main()
