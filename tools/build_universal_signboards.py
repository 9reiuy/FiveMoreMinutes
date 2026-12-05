#!/usr/bin/env python3
"""
Universal Stylized Signboard Atlas & Poster Builder for FiveMinuteMore.

Generates across all 4 city/street systems (pure PIL + NumPy):
  1. Chapter 1-8 Street & Facade Signboard Atlas (24 distinct stylized panels):
     - art/chapter18_air_chase/street_signboards_atlas.png (4096x4096 RGBA)
       V0..V7 (384x1024), H0..H7 (1024x320), S0..S7 (768x256)
  2. Prologue Taxi & Air-Chase 6-Campaign Stylized Art:
     - art/chapter18_air_chase/taxi_campaigns_stylized.png (1536x2048 RGBA, 3x2 cells of 512x1024)
     - art/chapter18_air_chase/taxi_heavy_wide_stylized.png (1536x384 RGBA, un-stretched 4:1 banner)
  3. Rooftop Diner Showa-Cyberpunk Painted Signboards (8 tiles):
     - art/chapter18_air_chase/rooftop_diner_signs_atlas.png (2048x2048 RGBA, D0..D7)
  4. Dream Window-Exterior City High-Res Stylized Albedo + Emission Pairs (BR_BANK 100..107):
     - art/Dream/CityDepthShape/stylized_ads/ad_{100..107}_{albedo,emission}.png
  5. Lossless UTF-8 (no BOM) Godot .import files + 4 scratch visual contact sheets.
"""

from __future__ import annotations

import math
import random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

PROJECT_ROOT = Path(__file__).resolve().parent.parent
ART_CH18 = PROJECT_ROOT / "art" / "chapter18_air_chase"
ART_CITY = PROJECT_ROOT / "art" / "Dream" / "CityDepthShape" / "stylized_ads"
V3_RUNTIME = PROJECT_ROOT / ".runtime" / "sign_assets_v3"
FONTS_DIR = V3_RUNTIME / "fonts"
PHOTOS_DIR = V3_RUNTIME / "cc0_photos"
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
    "yujiboku_jp": _font_path("YujiBoku-Regular.ttf"),
    "potta_jp": _font_path("PottaOne-Regular.ttf"),
    "dotgothic_jp": _font_path("DotGothic16-Regular.ttf"),
    "rocknroll_jp": _font_path("RocknRollOne-Regular.ttf"),
    "reggae_jp": _font_path("ReggaeOne-Regular.ttf"),
    "rampart_jp": _font_path("RampartOne-Regular.ttf"),
    "zcool_qingke": _font_path("ZCOOLQingKeHuangYou-Regular.ttf"),
    "zcool_kuaile": _font_path("ZCOOLKuaiLe-Regular.ttf"),
    "mashan_zh": _font_path("MaShanZheng-Regular.ttf"),
    "liujian": _font_path("LiuJianMaoCao-Regular.ttf"),
    "chakra_th": _font_path("ChakraPetch-Bold.ttf"),
    "orbitron": _font_path("Orbitron[wght].ttf"),
    "unbounded": _font_path("Unbounded[wght].ttf"),
    "syne": _font_path("Syne[wght].ttf"),
    "bungee": _font_path("Bungee-Regular.ttf"),
    "bungee_shade": _font_path("BungeeShade-Regular.ttf"),
    "bebas": _font_path("BebasNeue-Regular.ttf"),
    "kaushan": _font_path("KaushanScript-Regular.ttf"),
    "anton": _font_path("Anton-Regular.ttf"),
    "fugaz": _font_path("FugazOne-Regular.ttf"),
    "rubik_mono": _font_path("RubikMonoOne-Regular.ttf"),
    "russo": _font_path("RussoOne-Regular.ttf"),
    "black_han": _font_path("BlackHanSans-Regular.ttf"),
    "yellowtail": _font_path("Yellowtail-Regular.ttf"),
    "monoton": _font_path("Monoton-Regular.ttf"),
    "zen_tokyo": _font_path("ZenTokyoZoo-Regular.ttf"),
    "msjhbd": _font_path("msjhbd.ttc"),
    "simhei": r"C:\Windows\Fonts\simhei.ttf",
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
    cands = [
        FONTS.get(style, FONTS["dela_jp"]),
        FONTS["dela_jp"],
        FONTS["yujiboku_jp"],
        FONTS["potta_jp"],
        FONTS["msjhbd"],
        FONTS["simhei"],
    ]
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


def _chrome_text(
    img: Image.Image,
    xy: tuple[float, float],
    text: str,
    size: int,
    style: str,
    top_col: tuple[int, int, int],
    mid_col: tuple[int, int, int],
    bot_col: tuple[int, int, int],
    stroke_col: tuple[int, int, int, int] = (14, 18, 42, 255),
    shadow_col: tuple[int, int, int, int] = (255, 42, 148, 220),
    shadow_off: tuple[int, int] = (4, 4),
    anchor: str = "mm",
) -> None:
    w, h = img.size
    font = font_for(style, size, text)
    draw_text(img, (xy[0] + shadow_off[0], xy[1] + shadow_off[1]), text, size, style, shadow_col, anchor=anchor)
    draw_text(img, xy, text, size, style, stroke_col, anchor=anchor, stroke_width=4, stroke_fill=stroke_col)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).text(xy, text, font=font, fill=255, anchor=anchor)
    bbox = mask.getbbox()
    if not bbox:
        return
    y0, y1 = bbox[1], max(bbox[1] + 1, bbox[3])
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for idx_y, t in enumerate(np.linspace(0.0, 1.0, y1 - y0)):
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


def fit_text_size(text: str, style: str, max_w: float, max_h: float, min_sz: int = 18, max_sz: int = 300) -> int:
    """Binary-search largest font size whose ink bbox fits within (max_w, max_h)."""
    lo, hi = min_sz, max_sz
    best = min_sz
    while lo <= hi:
        mid = (lo + hi) // 2
        f = font_for(style, mid, text)
        bx = f.getbbox(text)
        bw = (bx[2] - bx[0]) if bx else 0
        bh = (bx[3] - bx[1]) if bx else 0
        if bw <= max_w and bh <= max_h:
            best = mid
            lo = mid + 1
        else:
            hi = mid - 1
    return best


def draw_extrude_text(
    img: Image.Image,
    xy: tuple[float, float],
    text: str,
    size: int,
    style: str,
    fill: tuple[int, int, int, int],
    extrude_col: tuple[int, int, int, int],
    depth: int = 8,
    dx: int = 1,
    dy: int = 1,
    stroke_width: int = 4,
    stroke_fill: tuple[int, int, int, int] = (12, 12, 16, 255),
    anchor: str = "mm",
) -> None:
    """Draw heavy 3D-extruded street typography with crisp outline and top ink."""
    d = ImageDraw.Draw(img)
    f = font_for(style, size, text)
    for step in range(depth, 0, -1):
        d.text(
            (xy[0] + step * dx, xy[1] + step * dy),
            text,
            font=f,
            fill=extrude_col,
            anchor=anchor,
            stroke_width=stroke_width,
            stroke_fill=extrude_col,
        )
    d.text(xy, text, font=f, fill=fill, anchor=anchor, stroke_width=stroke_width, stroke_fill=stroke_fill)


def draw_rotated_text(
    img: Image.Image,
    center: tuple[float, float],
    text: str,
    size: int,
    style: str,
    fill: tuple[int, int, int, int],
    angle_deg: float,
    stroke_width: int = 0,
    stroke_fill: tuple[int, int, int, int] = (0, 0, 0, 255),
) -> None:
    """Render rotated text cleanly using a generous RGBA scratch canvas."""
    f = font_for(style, size, text)
    bx = f.getbbox(text)
    tw = (bx[2] - bx[0]) if bx else size
    th = (bx[3] - bx[1]) if bx else size
    pad = max(32, stroke_width * 3 + 16)
    cw = tw + pad * 2
    ch = th + pad * 2
    layer = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    ImageDraw.Draw(layer).text(
        (cw * 0.5, ch * 0.5),
        text,
        font=f,
        fill=fill,
        anchor="mm",
        stroke_width=stroke_width,
        stroke_fill=stroke_fill,
    )
    rot = layer.rotate(angle_deg, resample=Image.Resampling.BICUBIC, expand=True)
    img.alpha_composite(rot, (int(center[0] - rot.width * 0.5), int(center[1] - rot.height * 0.5)))


def load_stylized_photo(
    name: str,
    target_size: tuple[int, int],
    mode: str = "duotone",
    c_dark: tuple[int, int, int] = (16, 12, 38),
    c_light: tuple[int, int, int] = (255, 72, 186),
    halftone: bool = True,
) -> Image.Image:
    """Load a CC0 photo and stylize it as bold graphic pop/risograph/cel-comic art."""
    tw, th = target_size
    p = PHOTOS_DIR / name
    if not p.exists():
        return _grad(tw, th, c_dark, c_light, 0.5, 0.5)
    raw = Image.open(p).convert("RGB")
    fitted = ImageOps.fit(raw, (tw, th), method=Image.Resampling.LANCZOS)
    if mode == "cel_comic":
        contrast = ImageEnhance.Contrast(fitted).enhance(1.65)
        color = ImageEnhance.Color(contrast).enhance(1.55)
        q = color.quantize(colors=7, method=Image.Quantize.MEDIANCUT).convert("RGB")
        edges = ImageOps.invert(fitted.convert("L").filter(ImageFilter.FIND_EDGES))
        arr = np.asarray(q, dtype=np.float32)
        lum = np.asarray(edges, dtype=np.float32) / 255.0
        ink = np.clip((lum - 0.35) / 0.40, 0.0, 1.0)[:, :, None]
        out = np.clip(arr * (0.28 + 0.72 * ink), 0, 255).astype(np.uint8)
        res = Image.fromarray(np.dstack([out, np.full((th, tw), 255, dtype=np.uint8)]), "RGBA")
    elif mode == "risograph":
        gray = ImageOps.autocontrast(fitted.convert("L"), cutoff=3)
        g = np.asarray(gray, dtype=np.float32) / 255.0
        g = np.clip((g - 0.12) / 0.76, 0.0, 1.0)
        g = np.floor(g * 4.0) / 3.0
        cd = np.array(c_dark, dtype=np.float32)[None, None, :]
        cl = np.array(c_light, dtype=np.float32)[None, None, :]
        rgb = np.clip(cd * (1.0 - g[:, :, None]) + cl * g[:, :, None], 0, 255).astype(np.uint8)
        res = Image.fromarray(np.dstack([rgb, np.full((th, tw), 255, dtype=np.uint8)]), "RGBA")
    else:  # duotone
        gray = ImageOps.autocontrast(fitted.convert("L"), cutoff=2)
        g = np.asarray(gray, dtype=np.float32) / 255.0
        g = np.power(g, 0.85)
        cd = np.array(c_dark, dtype=np.float32)[None, None, :]
        cl = np.array(c_light, dtype=np.float32)[None, None, :]
        rgb = np.clip(cd * (1.0 - g[:, :, None]) + cl * g[:, :, None], 0, 255).astype(np.uint8)
        res = Image.fromarray(np.dstack([rgb, np.full((th, tw), 255, dtype=np.uint8)]), "RGBA")
    if halftone:
        _add_halftone(res, (0, 0, tw, th), step=max(10, min(tw, th) // 26), color=c_dark, alpha=68)
    return res


def draw_starburst(
    img: Image.Image,
    center: tuple[float, float],
    r_outer: float,
    r_inner: float,
    points: int,
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] = (18, 16, 20, 255),
    width: int = 4,
) -> None:
    """Draw a jagged spiky promotional/neon starburst badge."""
    pts = []
    for k in range(points * 2):
        ang = k * math.pi / points - math.pi * 0.5
        rad = r_outer if (k % 2 == 0) else r_inner
        pts.append((center[0] + rad * math.cos(ang), center[1] + rad * math.sin(ang)))
    ImageDraw.Draw(img).polygon(pts, fill=fill, outline=outline, width=width)


def draw_barcode(
    img: Image.Image,
    box: tuple[int, int, int, int],
    color: tuple[int, int, int, int] = (20, 22, 26, 255),
    seed: int = 1,
) -> None:
    """Draw crisp deterministic industrial/cyber barcode bars inside box."""
    x0, y0, x1, y1 = box
    d = ImageDraw.Draw(img)
    rng = random.Random(seed)
    x = x0
    while x < x1 - 2:
        bw = rng.choice([2, 3, 4, 6, 8])
        gap = rng.choice([2, 3, 5])
        if x + bw <= x1:
            d.rectangle((x, y0, x + bw, y1), fill=color)
        x += bw + gap


def draw_checker(
    img: Image.Image,
    box: tuple[int, int, int, int],
    cell: int = 18,
    c0: tuple[int, int, int, int] = (20, 20, 24, 255),
    c1: tuple[int, int, int, int] = (248, 240, 218, 255),
) -> None:
    """Fill box with high-contrast retro checkerboard tiles."""
    x0, y0, x1, y1 = box
    d = ImageDraw.Draw(img)
    for r, y in enumerate(range(y0, y1, cell)):
        for c, x in enumerate(range(x0, x1, cell)):
            col = c0 if ((r + c) % 2 == 0) else c1
            d.rectangle((x, y, min(x1, x + cell), min(y1, y + cell)), fill=col)


def draw_diagonal_stripes(
    img: Image.Image,
    box: tuple[int, int, int, int],
    stripe_w: int = 24,
    c0: tuple[int, int, int, int] = (246, 204, 24, 255),
    c1: tuple[int, int, int, int] = (20, 22, 26, 255),
) -> None:
    """Fill box cleanly with diagonal hazard stripes."""
    x0, y0, x1, y1 = box
    bw, bh = max(1, x1 - x0), max(1, y1 - y0)
    patch = Image.new("RGBA", (bw, bh), c0)
    pd = ImageDraw.Draw(patch)
    for sx in range(-bh - stripe_w, bw + stripe_w, stripe_w * 2):
        pd.polygon([(sx, 0), (sx + stripe_w, 0), (sx + stripe_w - bh, bh), (sx - bh, bh)], fill=c1)
    img.alpha_composite(patch, (x0, y0))


def _grad(w: int, h: int, c0: tuple[int, int, int], c1: tuple[int, int, int], nx: float = 0.0, ny: float = 1.0) -> Image.Image:
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / max(1.0, w - 1)
    v = yy / max(1.0, h - 1)
    t = np.clip((u * nx + v * ny) / max(0.01, abs(nx) + abs(ny)), 0.0, 1.0)
    a = np.array(c0, dtype=np.float32)[None, None, :]
    b = np.array(c1, dtype=np.float32)[None, None, :]
    rgb = np.clip(a * (1.0 - t[:, :, None]) + b * t[:, :, None], 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _add_acrylic_weather(img: Image.Image, tube_bands: int = 2, vertical: bool = False, grime: float = 0.16, seed: int = 11) -> Image.Image:
    w, h = img.size
    arr = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    coord = (xx / max(1.0, w - 1)) if vertical else (yy / max(1.0, h - 1))
    bulb = np.zeros_like(coord)
    for t in range(tube_bands):
        pos = (t + 0.5) / float(tube_bands)
        bulb += np.exp(-((coord - pos) * (tube_bands * 2.0)) ** 2)
    bulb = np.clip(0.84 + 0.18 * bulb, 0.80, 1.04)
    rng = np.random.default_rng(seed)
    grain = rng.normal(0.0, grime * 0.18, (h, w, 1)).astype(np.float32)
    out = np.clip(arr * bulb[:, :, None] + grain, 0.0, 1.0)
    return Image.fromarray(np.dstack([(out * 255.0).astype(np.uint8), np.full((h, w), 255, dtype=np.uint8)]), "RGBA")


def _add_halftone(img: Image.Image, box: tuple[int, int, int, int], step: int = 12, color: tuple[int, int, int] = (20, 48, 52), alpha: int = 80) -> None:
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    x0, y0, x1, y1 = box
    bw = max(1, x1 - x0)
    for r_i, y in enumerate(range(y0, y1, step)):
        off = (step // 2) if (r_i % 2) else 0
        for x in range(x0 + off, x1, step):
            f = 1.0 - (x - x0) / float(bw)
            rad = max(1, int(step * 0.34 * max(0.2, f)))
            od.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(*color, int(alpha * np.clip(f, 0.2, 1.0))))
    img.alpha_composite(ov)


def _add_scanlines_glitch(img: Image.Image, seed: int = 71) -> Image.Image:
    w, h = img.size
    arr = np.asarray(img.convert("RGB"), dtype=np.uint8).copy()
    rng = random.Random(seed)
    for _ in range(max(4, w // 70)):
        x0 = rng.randint(8, max(9, w - 20))
        bw = rng.randint(4, 12)
        y0 = rng.randint(0, h // 2)
        y1 = rng.randint(h // 2, h)
        blk = arr[y0:y1, x0:x0 + bw]
        order = np.argsort(blk.mean(axis=2), axis=0)
        for ci in range(bw):
            blk[:, ci] = blk[order[:, ci], ci]
        arr[y0:y1, x0:x0 + bw] = blk
    arr[:, :, 0] = np.roll(arr[:, :, 0], 5, axis=1)
    arr[:, :, 2] = np.roll(arr[:, :, 2], -5, axis=1)
    scan = np.ones((h, 1, 1), dtype=np.float32)
    scan[::4, :, :] = 0.84
    arr = np.clip(arr.astype(np.float32) * scan, 0, 255).astype(np.uint8)
    out = Image.fromarray(np.dstack([arr, np.full((h, w), 255, dtype=np.uint8)]), "RGBA")
    for _ in range(5):
        y0 = rng.randint(8, max(9, h - 20))
        bh = rng.randint(4, 10)
        shift = rng.choice([-16, -10, 10, 16])
        strip = out.crop((0, y0, w, y0 + bh))
        sh = Image.new("RGBA", (w, bh))
        sh.paste(strip, (shift, 0))
        out.paste(sh, (0, y0))
    return out


def _neon_glow_box(img: Image.Image, box: tuple[int, int, int, int], color: tuple[int, int, int], width: int = 6, radius: int = 12) -> None:
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.rounded_rectangle(box, radius=radius, outline=(*color, 210), width=width + 4)
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(5)))
    ImageDraw.Draw(img).rounded_rectangle(box, radius=radius, outline=(245, 255, 255, 240), width=max(2, width // 2))


def paste_with_extrude(atlas: Image.Image, tile: Image.Image, x: int, y: int, pad: int = 8) -> None:
    w, h = tile.size
    atlas.paste(tile, (x, y))
    if pad <= 0:
        return
    atlas.paste(tile.crop((0, 0, w, 1)).resize((w, pad), Image.Resampling.NEAREST), (x, y - pad))
    atlas.paste(tile.crop((0, h - 1, w, h)).resize((w, pad), Image.Resampling.NEAREST), (x, y + h))
    atlas.paste(tile.crop((0, 0, 1, h)).resize((pad, h), Image.Resampling.NEAREST), (x - pad, y))
    atlas.paste(tile.crop((w - 1, 0, w, h)).resize((pad, h), Image.Resampling.NEAREST), (x + w, y))


def write_import_file(png_path: Path, uid: str, mipmaps: bool = True, fix_alpha_border: bool = False) -> None:
    rel = png_path.relative_to(PROJECT_ROOT).as_posix()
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
        f'source_file="res://{rel}"\n'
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


# ---------------------------------------------------------------------------
# 1. STREET & FACADE SIGNBOARD ATLAS (24 Distinct Styles: V0..V7, H0..H7, S0..S7)
# ---------------------------------------------------------------------------

def build_vertical_v(idx: int) -> Image.Image:
    w, h = 384, 1024
    if idx == 0:
        # V0: Full-bleed Shinjuku Izakaya plank — giant interlocked calligraphy + side menu column
        img = _add_acrylic_weather(_grad(w, h, (236, 224, 198), (196, 178, 146)), 2, True, 0.24, 10)
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, w, 118), fill=(192, 34, 28, 255))
        draw_text(img, (w * 0.5, 59), "居酒屋 · 深夜酒場", 42, "dela_jp", (255, 244, 214, 255))
        # Side menu strip on right
        d.rectangle((w - 86, 118, w, h - 108), fill=(26, 22, 20, 245))
        draw_vertical_text(img, w - 43, 250, 96, "生ビール焼鳥酒", 42, "yujiboku_jp", (248, 226, 168, 255))
        # Giant calligraphy 潮汐酒場 pushed left edge-to-edge
        chars = "潮汐酒場"
        for i, ch in enumerate(chars):
            sz = fit_text_size(ch, "mashan_zh", 252, 180, max_sz=225)
            draw_extrude_text(img, (148, 224 + i * 182), ch, sz, "mashan_zh", (20, 16, 16, 255), (218, 198, 168, 180), depth=4, dx=3, dy=3, stroke_width=2, stroke_fill=(242, 232, 208, 255))
        # Vermilion hanko seal overlapping top-right of calligraphy
        d.ellipse((238, 148, 356, 266), fill=(198, 36, 28, 255), outline=(252, 244, 224, 255), width=5)
        draw_text(img, (297, 207), "汐", 68, "yujiboku_jp", (255, 246, 228, 255))
        # Bold bottom footer
        d.rectangle((0, h - 108, w, h), fill=(20, 18, 18, 255))
        draw_text(img, (w * 0.5, h - 54), "B1F · TIDE BAR", fit_text_size("B1F · TIDE BAR", "anton", 344, 72), "anton", (246, 208, 128, 255))
        return img
    if idx == 1:
        # V1: Asymmetric Hong Kong dual-column neon sign (giant right stack + glowing cyan tube column left)
        img = _add_acrylic_weather(_grad(w, h, (8, 42, 36), (6, 22, 24)), 2, True, 0.14, 11)
        d = ImageDraw.Draw(img)
        # Left full-height glowing neon tube channel
        d.rectangle((0, 0, 94, h), fill=(10, 26, 32, 255))
        _neon_glow_box(img, (10, 12, 84, h - 13), (72, 248, 255), width=5, radius=10)
        draw_rotated_text(img, (47, 560), "LANTERN  24H", 50, "anton", (166, 255, 244, 255), 90, stroke_width=3, stroke_fill=(8, 34, 42, 255))
        d.rectangle((14, 24, 80, 124), fill=(224, 46, 38, 255))
        draw_text(img, (47, 74), "営業", 28, "dela_jp", (255, 248, 224, 255))
        # Top diagonal crimson header
        d.polygon([(94, 0), (w, 0), (w, 128), (94, 158)], fill=(214, 42, 36, 255))
        draw_rotated_text(img, (240, 74), "24H OPEN", 48, "bungee", (255, 242, 198, 255), -5, stroke_width=3, stroke_fill=(68, 10, 10, 255))
        # Massive double-outlined neon green/gold HK blade characters on right 290px
        for i, ch in enumerate("青燈夜店"):
            sz = fit_text_size(ch, "dela_jp", 252, 185, max_sz=215)
            draw_extrude_text(img, (240, 242 + i * 176), ch, sz, "dela_jp", (166, 255, 212, 255), (14, 96, 68, 255), depth=8, dx=5, dy=6, stroke_width=5, stroke_fill=(8, 32, 26, 255))
        # Gold bottom block
        d.rectangle((94, h - 118, w, h), fill=(255, 206, 62, 255))
        draw_text(img, (238, h - 59), "▲ 2F", fit_text_size("▲ 2F", "bungee", 240, 78), "bungee", (14, 34, 28, 255))
        return img
    if idx == 2:
        # V2: Full-bleed Prussian blue Showa bathhouse noren — giant oversized ゆ + wave layering
        img = _add_acrylic_weather(_grad(w, h, (26, 108, 196), (14, 58, 132)), 2, True, 0.16, 12)
        d = ImageDraw.Draw(img)
        # Giant crimson circle bleeding off top-left
        d.ellipse((-24, -18, 284, 290), fill=(224, 46, 36, 255), outline=(252, 246, 232, 255), width=8)
        draw_text(img, (130, 136), "ゆ", 210, "potta_jp", (255, 248, 236, 255))
        # Right badge strip next to circle
        draw_rotated_text(img, (326, 146), "BATH 05:00", 36, "anton", (255, 224, 118, 255), -90)
        # Massive tightly-stacked PottaOne characters spanning full width
        for i, ch in enumerate("夜湯殿"):
            sz = fit_text_size(ch, "potta_jp", 320, 215, max_sz=245)
            draw_extrude_text(img, (w * 0.5, 362 + i * 194), ch, sz, "potta_jp", (255, 250, 240, 255), (10, 32, 82, 255), depth=9, dx=6, dy=6, stroke_width=7, stroke_fill=(12, 34, 88, 255))
        # Thick Ukiyo-e bottom wave layers
        for wi, wy in enumerate([844, 884, 922]):
            col = (242, 248, 255, 235) if wi % 2 == 0 else (72, 212, 246, 225)
            pts = [(xi * 18, wy + int(16 * math.sin(xi * 0.8 + wi))) for xi in range(23)]
            d.line(pts, fill=col, width=10)
        d.rectangle((0, h - 78, w, h), fill=(12, 30, 74, 255))
        draw_text(img, (w * 0.5, h - 39), "露天・サウナ・朝5時", 32, "dela_jp", (255, 224, 116, 255))
        return img
    if idx == 3:
        # V3 (User comment #1): 珊瑚電音 — Full-bleed duotone portrait + staggered 3D neon extrusion + rotated CORAL 88 + acid-lime bar
        img = load_stylized_photo("audio_neon_portrait.jpg", (w, h), mode="duotone", c_dark=(18, 12, 54), c_light=(255, 48, 176), halftone=True)
        d = ImageDraw.Draw(img)
        # Synthwave lower perspective grid overlay for depth
        for gy in range(740, h - 70, 34):
            d.line([(0, gy), (w, gy)], fill=(72, 246, 255, 130), width=2)
        for gx in range(-60, w + 80, 56):
            d.line([(w // 2 + (gx - w // 2) // 4, 740), (gx, h - 70)], fill=(255, 72, 212, 130), width=2)
        # Left vertical dark neon strip with huge rotated CORAL 88
        d.rectangle((0, 0, 78, h - 94), fill=(12, 10, 34, 225))
        d.line([(78, 0), (78, h - 94)], fill=(72, 248, 255, 255), width=4)
        draw_rotated_text(img, (39, 460), "CORAL 88 // LIVE", 48, "anton", (232, 255, 68, 255), 90, stroke_width=2, stroke_fill=(10, 12, 28, 255))
        # Huge staggered 3D extruded 珊瑚電音 filling right 300px edge-to-edge
        offsets_x = [218, 248, 218, 246]
        for i, ch in enumerate("珊瑚電音"):
            sz = fit_text_size(ch, "dela_jp", 248, 196, max_sz=220)
            cx_i = offsets_x[i]
            cy_i = 148 + i * 196
            draw_extrude_text(img, (cx_i + 4, cy_i + 4), ch, sz, "dela_jp", (72, 248, 255, 255), (255, 42, 158, 255), depth=9, dx=4, dy=4, stroke_width=5, stroke_fill=(14, 10, 36, 255))
            draw_text(img, (cx_i, cy_i), ch, sz, "dela_jp", (255, 248, 255, 255), stroke_width=4, stroke_fill=(24, 10, 48, 255))
        # Acid lime diagonal cut footer + crisp barcode
        d.polygon([(0, h - 108), (w, h - 134), (w, h), (0, h)], fill=(214, 255, 58, 255))
        draw_text(img, (16, h - 54), "CLUB · 3F", fit_text_size("CLUB · 3F", "bungee", 216, 62), "bungee", (18, 14, 34, 255), anchor="lm")
        draw_barcode(img, (242, h - 84, w - 16, h - 20), color=(18, 14, 34, 255), seed=33)
        return img
    if idx == 4:
        # V4: Full-bleed Crimson Kowloon hotel blade — oversized gold top block + 3D extruded calligraphy + giant 24H + starburst
        img = _add_acrylic_weather(_grad(w, h, (186, 28, 24), (118, 16, 16)), 2, True, 0.20, 14)
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, w, 128), fill=(255, 214, 72, 255))
        draw_text(img, (w * 0.5, 64), "空室有 · 宿泊", fit_text_size("空室有 · 宿泊", "dela_jp", 340, 88), "dela_jp", (132, 18, 16, 255))
        for i, ch in enumerate("港内旅社"):
            sz = fit_text_size(ch, "zcool_qingke", 316, 168, max_sz=215)
            draw_extrude_text(img, (w * 0.5, 224 + i * 164), ch, sz, "zcool_qingke", (255, 246, 216, 255), (26, 8, 10, 255), depth=10, dx=6, dy=6, stroke_width=5, stroke_fill=(36, 10, 10, 255))
        # Full-bleed bottom black band + giant 24H + starburst
        d.rectangle((0, h - 156, w, h), fill=(18, 14, 16, 255))
        draw_text(img, (18, h - 78), "24H", 132, "anton", (255, 214, 72, 255), anchor="lm")
        draw_starburst(img, (w - 86, h - 82), 74, 52, 12, fill=(224, 48, 36, 255), outline=(255, 236, 168, 255), width=4)
        draw_text(img, (w - 86, h - 82), "¥3800", 30, "bungee", (255, 248, 224, 255))
        return img
    if idx == 5:
        # V5: Brutalist yellow & black industrial blade — rotated side strip + massive ReggaeOne stack + barcode
        img = _grad(w, h, (248, 198, 24), (224, 162, 14))
        draw_diagonal_stripes(img, (0, 0, w, 66), stripe_w=24, c0=(248, 206, 32, 255), c1=(18, 20, 24, 255))
        draw_diagonal_stripes(img, (0, h - 66, w, h), stripe_w=24, c0=(248, 206, 32, 255), c1=(18, 20, 24, 255))
        d = ImageDraw.Draw(img)
        # Left black column with rotated tech stencil
        d.rectangle((0, 66, 92, h - 66), fill=(18, 20, 24, 255))
        draw_rotated_text(img, (46, 460), "CHRONO // TECH", 44, "chakra_th", (248, 204, 34, 255), 90)
        draw_barcode(img, (12, 82, 80, 168), color=(248, 204, 34, 255), seed=55)
        # Right yellow block filled edge-to-edge with heavy black stencil characters
        for i, ch in enumerate("電脳修表"):
            sz = fit_text_size(ch, "reggae_jp", 252, 180, max_sz=210)
            draw_extrude_text(img, (238, 184 + i * 176), ch, sz, "reggae_jp", (18, 20, 24, 255), (255, 244, 178, 255), depth=5, dx=4, dy=4, stroke_width=2, stroke_fill=(18, 20, 24, 255))
        d.rectangle((92, h - 142, w, h - 66), fill=(214, 46, 28, 255))
        draw_text(img, (238, h - 104), "精密修理 24H", 38, "dela_jp", (255, 246, 224, 255))
        return img
    if idx == 6:
        # V6: Jimbocho Swiss editorial bookshop — halftone watermark + bold 2-column vertical split
        img = _grad(w, h, (246, 240, 222), (228, 218, 194))
        _add_halftone(img, (0, 220, w, h - 120), step=14, color=(20, 88, 108), alpha=80)
        draw_text(img, (w * 0.5, 520), "本", 340, "yujiboku_jp", (18, 86, 118, 42))
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, w, 108), fill=(20, 68, 82, 255))
        draw_text(img, (w * 0.5, 54), "BOOK ARCHIVE", fit_text_size("BOOK ARCHIVE", "bungee", 336, 70), "bungee", (246, 238, 214, 255))
        # Two huge staggered pairs + vertical crimson tag strip
        d.rectangle((w - 84, 108, w, h - 124), fill=(208, 42, 58, 255))
        draw_vertical_text(img, w - 42, 220, 104, "古書漫画深夜", 46, "yujiboku_jp", (255, 246, 234, 255))
        for i, ch in enumerate("夜讀書房"):
            sz = fit_text_size(ch, "yujiboku_jp", 252, 180, max_sz=215)
            ink = (196, 36, 52, 255) if i < 2 else (16, 62, 76, 255)
            draw_extrude_text(img, (150, 218 + i * 176), ch, sz, "yujiboku_jp", ink, (255, 250, 240, 220), depth=4, dx=3, dy=3, stroke_width=2, stroke_fill=(246, 240, 222, 255))
        d.rectangle((0, h - 124, w, h), fill=(18, 22, 26, 255))
        draw_text(img, (w * 0.5, h - 62), "OPEN 18-06 // 2F", fit_text_size("OPEN 18-06 // 2F", "bebas", 340, 82), "bebas", (246, 238, 214, 255))
        return img
    # V7 (User comment #3): 唱片行 — Shibuya Tower-Records Acid-Yellow & Crimson Brutalist Poster
    img = _grad(w, h, (255, 230, 0), (244, 198, 0))
    d = ImageDraw.Draw(img)
    # Cropped black/crimson risograph headphones spilling across top-right
    hp = load_stylized_photo("headphones_white_cc0.jpg", (276, 360), mode="risograph", c_dark=(16, 14, 16), c_light=(232, 42, 34), halftone=True)
    img.alpha_composite(hp, (w - 262, 0))
    d.rectangle((w - 262, 0, w, 360), outline=(16, 14, 16, 255), width=6)
    # Top rotated ticket badge
    d.rectangle((14, 18, 210, 94), fill=(228, 38, 32, 255), outline=(16, 14, 16, 255), width=4)
    draw_text(img, (112, 56), "中古盤", 42, "dela_jp", (255, 248, 232, 255))
    # ENORMOUS black extruded 唱片行 dominating full height left-center
    for i, ch in enumerate("唱片行"):
        sz = fit_text_size(ch, "dela_jp", 228, 224, max_sz=242)
        draw_extrude_text(img, (132, 236 + i * 224), ch, sz, "dela_jp", (255, 248, 224, 255), (16, 14, 16, 255), depth=8, dx=5, dy=6, stroke_width=5, stroke_fill=(16, 14, 16, 255))
    # Vertical katakana side column drawn AFTER extrusion so it stays 100% readable
    d.rectangle((w - 92, 372, w - 12, h - 220), fill=(228, 38, 32, 255), outline=(16, 14, 16, 255), width=4)
    draw_vertical_text(img, w - 52, 434, 68, "レコード店", 38, "dela_jp", (255, 238, 92, 255))
    # Full-bleed bold bottom footer
    d.rectangle((0, h - 208, w, h), fill=(18, 16, 18, 255))
    d.rectangle((0, h - 208, w, h - 194), fill=(228, 38, 32, 255))
    draw_text(img, (w * 0.5, h - 126), "B1F", fit_text_size("B1F", "anton", 320, 128), "anton", (255, 230, 0, 255))
    draw_text(img, (w * 0.5, h - 36), "VINYL · CD · TAPE", 34, "bungee", (255, 246, 232, 255))
    return img


def build_horizontal_h(idx: int) -> Image.Image:
    w, h = 1024, 320
    if idx == 0:
        # H0 (User comment #2): 潮聲唱片 — Full-bleed diagonal cel-comic headphones + HUGE chromatic 潮聲唱片 + slanted TIDE RECORDS tape
        img = _grad(w, h, (16, 12, 28), (28, 14, 48))
        # Left 34% cel-comic headphones photo
        hp = load_stylized_photo("headphones_white_cc0.jpg", (380, h), mode="cel_comic", c_dark=(22, 12, 42), c_light=(255, 68, 178), halftone=True)
        img.alpha_composite(hp, (0, 0))
        d = ImageDraw.Draw(img)
        # Diagonal neon pink & cyan slash dividing photo from typographic panel
        d.polygon([(332, 0), (w, 0), (w, h), (262, h)], fill=(12, 10, 22, 255))
        d.polygon([(318, 0), (344, 0), (274, h), (248, h)], fill=(255, 52, 168, 255))
        d.line([(344, 0), (274, h)], fill=(72, 248, 255, 255), width=5)
        # ENORMOUS chromatic-extruded 潮聲唱片 spanning upper 64%
        sz = fit_text_size("潮聲唱片", "dela_jp", 545, 170, max_sz=172)
        draw_extrude_text(img, (612, 108), "潮聲唱片", sz, "dela_jp", (255, 248, 255, 255), (255, 42, 152, 255), depth=8, dx=4, dy=5, stroke_width=5, stroke_fill=(14, 18, 42, 255))
        _chrome_text(img, (612, 108), "潮聲唱片", sz, "dela_jp", (255, 250, 255), (96, 244, 255), (255, 92, 206), stroke_col=(14, 18, 42, 255), shadow_col=(0, 0, 0, 0))
        # Bold yellow tape bar below overlapping slightly
        d.polygon([(316, 208), (886, 198), (874, 266), (304, 276)], fill=(255, 224, 42, 255))
        draw_text(img, (595, 236), "TIDE RECORDS", fit_text_size("TIDE RECORDS", "fugaz", 520, 52), "fugaz", (16, 12, 28, 255))
        draw_text(img, (595, 294), "HI-RES AUDIO  ·  ANALOG SYNTH  ·  3F", 22, "chakra_th", (96, 244, 255, 255))
        # Vertical barcode on far right
        d.rectangle((918, 24, w - 18, h - 24), fill=(255, 246, 228, 240))
        draw_barcode(img, (928, 36, w - 28, h - 72), color=(16, 14, 22, 255), seed=80)
        draw_text(img, (962, h - 46), "B1-3F", 22, "anton", (214, 42, 36, 255))
        return img
    if idx == 1:
        # H1: Industrial Riveted Steel + Giant Jagged Yellow Bolt + 24H Right Hazard Block + Huge 電機修理
        img = _grad(w, h, (26, 32, 40), (42, 50, 62))
        d = ImageDraw.Draw(img)
        # Right diagonal hazard column
        draw_diagonal_stripes(img, (w - 230, 0, w, h), stripe_w=24, c0=(255, 196, 36, 255), c1=(20, 22, 28, 255))
        d.rectangle((w - 208, 36, w - 24, 212), fill=(18, 20, 26, 245), outline=(255, 196, 36, 255), width=4)
        draw_text(img, (w - 116, 102), "24H", 78, "anton", (255, 208, 48, 255))
        draw_text(img, (w - 116, 174), "500V // 整備", 26, "dela_jp", (255, 242, 212, 255))
        # Oversized yellow lightning bolt behind headline
        d.polygon([(86, 16), (220, 16), (160, 142), (240, 142), (76, 304), (128, 174), (48, 174)], fill=(255, 196, 36, 255))
        sz = fit_text_size("電機修理", "dela_jp", 570, 192, max_sz=188)
        draw_extrude_text(img, (192, 118), "電機修理", sz, "dela_jp", (255, 246, 224, 255), (14, 18, 24, 255), depth=10, dx=5, dy=6, stroke_width=5, stroke_fill=(14, 18, 24, 255), anchor="lm")
        d.rectangle((0, h - 76, w - 230, h), fill=(255, 186, 38, 255))
        h1_sub = "CYBER REPAIR  ·  HIGH VOLTAGE  ·  SEC-18"
        draw_text(img, (396, h - 38), h1_sub, fit_text_size(h1_sub, "anton", 720, 46), "anton", (18, 20, 26, 255))
        return img
    if idx == 2:
        # H2: Grand Showa Dept Store — Oversized crimson 浮 seal + massive YujiBoku title + 5-bay floor guide
        img = _add_acrylic_weather(_grad(w, h, (242, 196, 62), (212, 154, 34)), 2, False, 0.22, 22)
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, w, h), outline=(88, 22, 18, 255), width=10)
        d.rounded_rectangle((22, 22, 228, h - 98), radius=16, fill=(188, 32, 24, 255))
        draw_text(img, (125, 118), "浮", 168, "yujiboku_jp", (255, 244, 214, 255))
        sz = fit_text_size("浮港百貨", "yujiboku_jp", 730, 184, max_sz=180)
        draw_extrude_text(img, (254, 114), "浮港百貨", sz, "yujiboku_jp", (34, 14, 12, 255), (255, 232, 152, 210), depth=5, dx=4, dy=4, stroke_width=2, stroke_fill=(255, 232, 152, 255), anchor="lm")
        d.rectangle((10, h - 82, w - 10, h - 10), fill=(22, 18, 18, 255))
        floors = ["B1 食品", "1F 雑貨", "3F 電器", "6F 食堂", "TAX FREE"]
        for fi, ft in enumerate(floors):
            fx = 18 + fi * 198
            col = (255, 214, 68, 255) if fi == 4 else (246, 236, 206, 255)
            draw_text(img, (fx + 96, h - 46), ft, 30, "dela_jp", col)
            if fi < 4:
                d.line([(fx + 195, h - 72), (fx + 195, h - 20)], fill=(214, 152, 48, 180), width=2)
        return img
    if idx == 3:
        # H3: Full-bleed right cel-comic ramen photo + massive tilted 深夜咖喱 + ¥680 starburst
        img = _grad(w, h, (218, 58, 24), (146, 28, 14))
        food = load_stylized_photo("tonkotsu_ramen_cc0.jpg", (380, h), mode="cel_comic", c_dark=(38, 16, 10), c_light=(255, 214, 112), halftone=True)
        img.alpha_composite(food, (w - 380, 0))
        d = ImageDraw.Draw(img)
        d.polygon([(0, 0), (690, 0), (630, h - 70), (0, h - 70)], fill=(198, 46, 20, 255))
        d.line([(690, 0), (630, h - 70)], fill=(255, 218, 62, 255), width=8)
        sz = fit_text_size("深夜咖喱", "potta_jp", 590, 180, max_sz=164)
        draw_extrude_text(img, (24, 116), "深夜咖喱", sz, "potta_jp", (255, 248, 216, 255), (34, 10, 8, 255), depth=9, dx=5, dy=6, stroke_width=6, stroke_fill=(28, 10, 8, 255), anchor="lm")
        # Starburst price badge overlapping photo edge
        draw_starburst(img, (654, 126), 86, 60, 12, fill=(255, 218, 36, 255), outline=(28, 12, 8, 255), width=5)
        draw_text(img, (654, 126), "¥680", 42, "bungee", (168, 22, 16, 255))
        d.rectangle((0, h - 72, w, h), fill=(24, 14, 12, 255))
        draw_text(img, (w * 0.5, h - 36), "SPICY BOWL · 24H HOT KITCHEN · OPEN 22:00-05:00", fit_text_size("SPICY BOWL · 24H HOT KITCHEN · OPEN 22:00-05:00", "anton", 960, 46), "anton", (255, 222, 118, 255))
        return img
    if idx == 4:
        # H4: Studio telemetry panel — ENORMOUS 94.8 FM on left + full-width phosphor waves + ON AIR pill
        img = _grad(w, h, (8, 24, 28), (14, 48, 44))
        d = ImageDraw.Draw(img)
        for x in range(0, w, 44):
            d.line([(x, 0), (x, h)], fill=(64, 244, 198, 38), width=1)
        for y in range(0, h, 44):
            d.line([(0, y), (w, y)], fill=(64, 244, 198, 38), width=1)
        # Dual glowing waveforms across canvas
        pts1 = [(20 + i * 24, 226 + int(48 * math.sin(i * 0.55) * math.cos(i * 0.12))) for i in range(42)]
        pts2 = [(20 + i * 24, 232 + int(28 * math.cos(i * 0.72))) for i in range(42)]
        d.line(pts2, fill=(255, 196, 62, 160), width=3)
        d.line(pts1, fill=(72, 255, 204, 235), width=5)
        # Huge left frequency readout
        draw_extrude_text(img, (26, 122), "94.8", 184, "anton", (255, 214, 68, 255), (10, 26, 24, 255), depth=6, dx=4, dy=4, stroke_width=4, stroke_fill=(10, 24, 24, 255), anchor="lm")
        draw_text(img, (346, 82), "MHz", 36, "orbitron", (72, 255, 204, 255), anchor="lm")
        draw_text(img, (346, 134), "STEREO", 28, "chakra_th", (255, 242, 214, 255), anchor="lm")
        # Red glowing ON AIR pill
        d.rounded_rectangle((w - 220, 24, w - 26, 86), radius=10, fill=(228, 38, 42, 255), outline=(255, 196, 196, 255), width=3)
        draw_text(img, (w - 123, 55), "● ON AIR", 32, "bungee", (255, 250, 246, 255))
        draw_text(img, (w - 26, 146), "相位通信 // 深夜電波", fit_text_size("相位通信 // 深夜電波", "dotgothic_jp", 510, 82, max_sz=72), "dotgothic_jp", (152, 255, 228, 255), anchor="rm")
        draw_text(img, (w - 26, 274), "CLEAR CHANNEL SEC-18 // 24H", 26, "chakra_th", (255, 222, 128, 245), anchor="rm")
        return img
    if idx == 5:
        # H5: Grand Art-Deco sunburst hotel marquee — gilded 3D title + side columns 24H / 3F
        img = _grad(w, h, (16, 22, 46), (10, 14, 30))
        d = ImageDraw.Draw(img)
        # Art-deco sunburst rays behind center
        cx, cy = w // 2, 138
        for a in range(-75, 80, 15):
            rad = math.radians(a)
            d.line([(cx, cy), (cx + int(520 * math.sin(rad)), cy - int(220 * math.cos(rad)))], fill=(246, 196, 78, 52), width=4)
        d.rectangle((14, 14, w - 15, h - 15), outline=(246, 196, 86, 245), width=5)
        # Left & right Art-Deco columns
        for bx, txt in [(24, "24H"), (w - 134, "3F")]:
            d.rectangle((bx, 24, bx + 110, h - 86), fill=(246, 196, 78, 255))
            draw_text(img, (bx + 55, 128), txt, 56, "anton", (16, 22, 46, 255))
        sz = fit_text_size("夜航旅店", "yujiboku_jp", 700, 174, max_sz=170)
        _chrome_text(img, (w * 0.5, 122), "夜航旅店", sz, "yujiboku_jp", (255, 248, 206), (248, 202, 78), (196, 122, 34), shadow_col=(0, 0, 0, 235))
        d.rectangle((14, h - 78, w - 15, h - 14), fill=(246, 196, 78, 255))
        h5_sub = "NIGHT FERRY INN  ·  夜間宿泊  ·  ROOMS BY HOUR"
        draw_text(img, (w * 0.5, h - 46), h5_sub, fit_text_size(h5_sub, "dela_jp", 920, 42), "dela_jp", (16, 22, 46, 255))
        return img
    if idx == 6:
        # H6: Risograph Acid-Lime & Black Street-Punk — giant 電波工房 + FM watermark + massive KITE/RADIO
        img = _grad(w, h, (204, 248, 48), (156, 232, 36))
        _add_halftone(img, (0, 0, 560, h), step=14, color=(16, 28, 12), alpha=78)
        draw_text(img, (280, 160), "FM", 260, "anton", (18, 32, 12, 22))
        d = ImageDraw.Draw(img)
        d.polygon([(590, 0), (w, 0), (w, h), (510, h)], fill=(18, 20, 24, 255))
        sz = fit_text_size("電波工房", "dela_jp", 510, 178, max_sz=172)
        draw_extrude_text(img, (28, 122), "電波工房", sz, "dela_jp", (16, 18, 20, 255), (255, 255, 255, 255), depth=6, dx=4, dy=4, stroke_width=0, anchor="lm")
        d.rectangle((28, 228, 520, 290), fill=(18, 20, 24, 255))
        draw_text(img, (274, 259), "PIRATE BROADCAST // 24H", 26, "chakra_th", (204, 248, 48, 255))
        draw_text(img, (776, 98), "KITE", fit_text_size("KITE", "bungee", 400, 118), "bungee", (204, 248, 48, 255))
        draw_text(img, (776, 222), "RADIO", fit_text_size("RADIO", "bungee", 400, 102), "bungee", (255, 62, 168, 255))
        return img
    # H7: Full-bleed Retro Kissaten — left checkerboard + right cocktail photo + huge 喫茶駅
    img = _add_acrylic_weather(_grad(w, h, (238, 246, 232), (206, 228, 212)), 2, False, 0.14, 27)
    drink = load_stylized_photo("cocktails_neon_photo.jpg", (286, h), mode="cel_comic", c_dark=(38, 22, 18), c_light=(255, 198, 128), halftone=True)
    img.alpha_composite(drink, (w - 286, 0))
    draw_checker(img, (0, 0, 56, h - 74), cell=28, c0=(36, 72, 54, 255), c1=(246, 238, 214, 255))
    d = ImageDraw.Draw(img)
    d.line([(w - 286, 0), (w - 286, h)], fill=(42, 72, 54, 255), width=8)
    sz = fit_text_size("喫茶駅", "rocknroll_jp", 620, 190, max_sz=182)
    draw_extrude_text(img, (84, 120), "喫茶駅", sz, "rocknroll_jp", (38, 68, 52, 255), (255, 244, 218, 255), depth=6, dx=4, dy=4, stroke_width=3, stroke_fill=(255, 248, 232, 255), anchor="lm")
    d.rectangle((0, h - 76, w - 286, h), fill=(68, 40, 28, 255))
    draw_text(img, (368, h - 38), "COFFEE · TOAST · ROASTERY · 1F", fit_text_size("COFFEE · TOAST · ROASTERY · 1F", "kaushan", 690, 48), "kaushan", (255, 232, 182, 255))
    return img


def build_compact_s(idx: int) -> Image.Image:
    w, h = 768, 256
    if idx == 0:
        # S0: 橋下食堂 — Full-bleed izakaya wood calligraphy + gold side stamp + dark wood bottom strip
        img = _add_acrylic_weather(_grad(w, h, (72, 24, 18), (36, 14, 12)), 2, False, 0.18, 40)
        d = ImageDraw.Draw(img)
        d.rectangle((w - 134, 0, w, h - 58), fill=(224, 52, 34, 255))
        draw_vertical_text(img, w - 67, 36, 40, "屋台料理", 34, "yujiboku_jp", (255, 242, 204, 255))
        sz = fit_text_size("橋下食堂", "mashan_zh", 590, 174, max_sz=168)
        draw_extrude_text(img, (24, 98), "橋下食堂", sz, "mashan_zh", (255, 232, 168, 255), (22, 8, 8, 255), depth=7, dx=4, dy=4, stroke_width=3, stroke_fill=(22, 8, 8, 255), anchor="lm")
        d.rectangle((0, h - 58, w, h), fill=(20, 12, 10, 255))
        draw_text(img, (28, h - 29), "BOL CHAUD  ·  SKEWERS  ·  ¥500~", 28, "chakra_th", (255, 212, 118, 255), anchor="lm")
        return img
    if idx == 1:
        # S1: 夜班修理 — Industrial hazard slash left + massive DelaGothicOne + big 24H orange block
        img = _grad(w, h, (24, 30, 38), (38, 46, 58))
        draw_diagonal_stripes(img, (0, 0, 88, h), stripe_w=20, c0=(255, 196, 36, 255), c1=(18, 20, 26, 255))
        d = ImageDraw.Draw(img)
        d.rectangle((w - 152, 0, w, h), fill=(242, 92, 28, 255))
        draw_text(img, (w - 76, 98), "24H", 74, "anton", (255, 248, 224, 255))
        draw_text(img, (w - 76, 192), "MOTOR", 30, "bungee", (18, 20, 26, 255))
        sz = fit_text_size("夜班修理", "dela_jp", 480, 164, max_sz=152)
        draw_extrude_text(img, (108, 100), "夜班修理", sz, "dela_jp", (255, 212, 72, 255), (12, 14, 18, 255), depth=7, dx=4, dy=4, stroke_width=4, stroke_fill=(12, 14, 18, 255), anchor="lm")
        draw_text(img, (112, 212), "BOBINA TECH // TURBINE REPAIR", 26, "chakra_th", (244, 236, 214, 255), anchor="lm")
        return img
    if idx == 2:
        # S2: 山海乾貨 — HK gold market poster with heavy 3D typography + spiky crimson 特売 starburst
        img = _grad(w, h, (248, 186, 38), (218, 142, 22))
        d = ImageDraw.Draw(img)
        sz = fit_text_size("山海乾貨", "potta_jp", 540, 164, max_sz=154)
        draw_extrude_text(img, (24, 98), "山海乾貨", sz, "potta_jp", (255, 248, 226, 255), (24, 14, 12, 255), depth=8, dx=5, dy=5, stroke_width=5, stroke_fill=(24, 14, 12, 255), anchor="lm")
        draw_starburst(img, (w - 98, 102), 82, 56, 12, fill=(214, 34, 26, 255), outline=(24, 14, 12, 255), width=4)
        draw_text(img, (w - 98, 102), "特売", 42, "dela_jp", (255, 244, 204, 255))
        d.rectangle((0, h - 56, w, h), fill=(24, 16, 14, 255))
        draw_text(img, (w * 0.5, h - 28), "MERCADO  ·  港灣海貨乾果  ·  B1F", 28, "chakra_th", (255, 218, 112, 255))
        return img
    if idx == 3:
        # S3: 松煙珈琲 — Emerald/cream vintage checkerboard top strip + faded KISSA + giant ReggaeOne
        img = _add_acrylic_weather(_grad(w, h, (18, 72, 62), (10, 44, 38)), 2, False, 0.14, 43)
        draw_checker(img, (0, 0, w, 34), cell=32, c0=(246, 238, 214, 255), c1=(20, 62, 54, 255))
        draw_text(img, (340, 148), "KISSA", 174, "bebas", (255, 255, 255, 24))
        d = ImageDraw.Draw(img)
        d.ellipse((w - 196, 44, w - 24, 216), fill=(246, 236, 208, 255), outline=(228, 168, 62, 255), width=5)
        draw_text(img, (w - 110, 108), "HOT", 44, "bungee", (188, 42, 34, 255))
        draw_text(img, (w - 110, 164), "ICE", 44, "bungee", (24, 92, 134, 255))
        sz = fit_text_size("松煙珈琲", "reggae_jp", 520, 152, max_sz=148)
        draw_extrude_text(img, (24, 122), "松煙珈琲", sz, "reggae_jp", (255, 244, 212, 255), (8, 28, 24, 255), depth=6, dx=4, dy=4, stroke_width=4, stroke_fill=(8, 28, 24, 255), anchor="lm")
        draw_text(img, (28, 224), "ROASTERY & NIGHT TEA HOUSE", 24, "kaushan", (134, 244, 198, 255), anchor="lm")
        return img
    if idx == 4:
        # S4: 港站寄取 — Cyberpunk cargo shipping stencil + massive right amber 24H block + barcode
        img = _grad(w, h, (12, 22, 42), (18, 32, 62))
        d = ImageDraw.Draw(img)
        d.rectangle((w - 210, 0, w, h), fill=(255, 188, 42, 255))
        draw_text(img, (w - 105, 86), "24H", 96, "anton", (12, 22, 42, 255))
        draw_barcode(img, (w - 188, 154, w - 22, 226), color=(12, 22, 42, 255), seed=44)
        sz = fit_text_size("港站寄取", "dotgothic_jp", 510, 148, max_sz=138)
        draw_extrude_text(img, (24, 100), "港站寄取", sz, "dotgothic_jp", (118, 246, 255, 255), (8, 12, 24, 255), depth=6, dx=4, dy=4, stroke_width=3, stroke_fill=(8, 12, 24, 255), anchor="lm")
        d.rectangle((0, h - 62, w - 210, h), fill=(22, 54, 96, 255))
        draw_text(img, (24, h - 31), "DISPATCH SEC-18 // LOCKER B1F", 24, "orbitron", (255, 232, 168, 255), anchor="lm")
        return img
    if idx == 5:
        # S5: 屋台そば — Left 34% stylized ramen photo + huge slanted 屋台そば + yellow ribbon
        img = _grad(w, h, (26, 24, 58), (18, 16, 40))
        ramen = load_stylized_photo("ramen_food_photo.jpg", (264, h), mode="cel_comic", c_dark=(24, 16, 38), c_light=(255, 214, 128), halftone=True)
        img.alpha_composite(ramen, (0, 0))
        d = ImageDraw.Draw(img)
        d.polygon([(242, 0), (w, 0), (w, h), (210, h)], fill=(20, 22, 52, 255))
        d.line([(242, 0), (210, h)], fill=(255, 76, 128, 255), width=7)
        sz = fit_text_size("屋台そば", "potta_jp", 480, 150, max_sz=144)
        draw_extrude_text(img, (266, 98), "屋台そば", sz, "potta_jp", (255, 244, 208, 255), (176, 32, 68, 255), depth=7, dx=4, dy=5, stroke_width=4, stroke_fill=(16, 14, 34, 255), anchor="lm")
        d.rectangle((226, h - 64, w - 16, h - 10), fill=(255, 220, 46, 255))
        draw_text(img, (496, h - 37), "深夜拉麺 · 替玉無料 // 22-05", 28, "dela_jp", (24, 16, 36, 255))
        return img
    if idx == 6:
        # S6: 薬局 — Bold Swiss pharmacy lightbox (full-height deep green cross on left + giant 薬局 + crimson 24H strip)
        img = _add_acrylic_weather(_grad(w, h, (236, 252, 244), (198, 236, 218)), 2, False, 0.12, 46)
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, 210, h), fill=(18, 124, 88, 255))
        # Large bold white Swiss cross
        d.rectangle((82, 32, 128, h - 32), fill=(255, 255, 255, 255))
        d.rectangle((32, 105, 178, 151), fill=(255, 255, 255, 255))
        # Vertical right crimson 24H 処方 strip
        d.rectangle((w - 110, 0, w, h), fill=(214, 42, 48, 255))
        draw_text(img, (w - 55, 78), "24H", 54, "anton", (255, 252, 244, 255))
        draw_text(img, (w - 55, 168), "処方", 40, "dela_jp", (255, 236, 142, 255))
        sz = fit_text_size("薬局", "dela_jp", 390, 172, max_sz=164)
        draw_extrude_text(img, (434, 108), "薬局", sz, "dela_jp", (14, 62, 48, 255), (128, 214, 182, 255), depth=5, dx=4, dy=4, stroke_width=0)
        draw_text(img, (434, 224), "NIGHT PHARMACY · TRAUMA MED", 24, "chakra_th", (18, 96, 72, 255))
        return img
    # S7: 光環電玩 — Full-bleed neon arcade marquee with VR woman portrait + chromatic 3D title
    img = _grad(w, h, (34, 14, 68), (16, 14, 42))
    vr = load_stylized_photo("vr_woman_portrait.jpg", (248, h), mode="duotone", c_dark=(24, 10, 52), c_light=(255, 62, 188), halftone=True)
    img.alpha_composite(vr, (w - 248, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(0, 0), (546, 0), (500, h), (0, h)], fill=(24, 12, 54, 255))
    d.line([(546, 0), (500, h)], fill=(82, 248, 255, 255), width=6)
    draw_checker(img, (0, 0, 546, 26), cell=26, c0=(82, 248, 255, 255), c1=(255, 58, 178, 255))
    sz = fit_text_size("光環電玩", "dela_jp", 480, 148, max_sz=142)
    draw_extrude_text(img, (22, 114), "光環電玩", sz, "dela_jp", (255, 244, 255, 255), (255, 52, 172, 255), depth=7, dx=4, dy=4, stroke_width=4, stroke_fill=(18, 10, 42, 255), anchor="lm")
    d.rounded_rectangle((22, 192, 464, 242), radius=8, fill=(82, 248, 255, 255))
    s7_sub = "ARCADE HALL · B1F-4F · OPEN 24H"
    draw_text(img, (243, 217), s7_sub, fit_text_size(s7_sub, "bungee", 415, 34), "bungee", (24, 12, 54, 255))
    return img


# ---------------------------------------------------------------------------
# 2. PROLOGUE TAXI + DREAM WINDOW-EXTERIOR 8 STYLIZED DESIGNS (100..107)
# ---------------------------------------------------------------------------

def _stylize_campaign_artwork(w: int, h: int, cid: int) -> tuple[Image.Image, Image.Image]:
    """
    Returns (albedo_rgba, emission_rgb_as_rgba) at exact requested aspect/resolution for IDs 100..107.
    Covers both Dream Window-Exterior City (100..107) and Prologue Taxi (6 campaigns).
    """
    alb = Image.new("RGBA", (w, h), (16, 22, 32, 255))
    em = Image.new("RGBA", (w, h), (0, 0, 0, 255))

    if cid == 100:
        # 100: 雾港氧务 — Brutalist Stencil & Risograph Oxygen Supply
        alb = _grad(w, h, (236, 228, 206), (206, 198, 174))
        _add_halftone(alb, (0, 0, w, h // 2), step=max(10, w // 42), color=(24, 52, 58), alpha=75)
        d = ImageDraw.Draw(alb)
        pad = max(12, w // 32)
        d.rectangle((pad, pad, w - pad, h - pad), outline=(20, 42, 48, 255), width=max(5, w // 64))
        # Circular O2 gauge graphic near top
        r = min(int(w * 0.28), int(h * 0.11))
        cx, cy = w // 2, pad * 2 + r + 8
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(214, 52, 38, 255), outline=(20, 32, 38, 255), width=max(4, w // 80))
        draw_text(alb, (cx, cy), "O2", int(r * 0.85), "bungee", (246, 240, 220, 255))
        top_text = cy + r + max(24, int(h * 0.04))
        bot_bar_y0 = h - max(64, int(h * 0.085))
        avail_h = max(120, bot_bar_y0 - top_text - max(18, int(h * 0.03)))
        step_y = avail_h / 4.0
        f_sz = int(min(w * 0.50, step_y * 0.86))
        y_first = int(top_text + step_y * 0.45)
        draw_vertical_text(alb, cx, y_first, step_y, "雾港氧务", f_sz, "dela_jp", (18, 42, 46, 255))
        d.rectangle((pad * 2, bot_bar_y0, w - pad * 2, h - pad * 2), fill=(18, 42, 46, 255))
        draw_text(alb, (cx, (bot_bar_y0 + h - pad * 2) // 2), "GASWORKS", max(20, int(w * 0.12)), "chakra_th", (244, 226, 168, 255))
        # Selective emission
        de = ImageDraw.Draw(em)
        de.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(180, 48, 36, 255))
        draw_vertical_text(em, cx, y_first, step_y, "雾港氧务", f_sz, "dela_jp", (190, 235, 225, 255))

    elif cid == 101:
        # 101: 澄界数据 — VHS Pixel-Sort Cyber Data Matrix
        alb = _grad(w, h, (14, 18, 44), (32, 16, 68))
        d = ImageDraw.Draw(alb)
        rng = random.Random(101)
        for _ in range(42):
            rx = rng.randint(16, w - 32)
            ry = rng.randint(24, h - 200)
            rh = rng.randint(60, 280)
            col = (72, 244, 255, 85) if rng.random() > 0.4 else (196, 86, 255, 85)
            d.rectangle((rx, ry, rx + rng.randint(6, 16), ry + rh), fill=col)
        alb = _add_scanlines_glitch(alb, seed=101)
        _neon_glow_box(alb, (14, 14, w - 15, h - 15), (82, 244, 255), width=max(4, w // 90), radius=10)
        f101 = int(min(w * 0.42, h * 0.145))
        draw_vertical_text(alb, w * 0.5, int(h * 0.18), int(h * 0.18), "澄界数据", f101, "dotgothic_jp", (210, 252, 255, 255), stroke_width=4, stroke_fill=(14, 24, 58, 255))
        draw_text(alb, (w * 0.5, h - int(h * 0.068)), "DATA // SEC-08", max(18, int(w * 0.072)), "orbitron", (255, 112, 214, 255))
        _neon_glow_box(em, (14, 14, w - 15, h - 15), (72, 232, 255), width=4, radius=10)
        draw_vertical_text(em, w * 0.5, int(h * 0.18), int(h * 0.18), "澄界数据", f101, "dotgothic_jp", (160, 240, 255, 255))

    elif cid == 108:
        # 108: Portrait Constructivist Heavy Industry (used as portrait fallback in taxi 3x2 sheet)
        alb = _grad(w, h, (20, 22, 28), (42, 20, 18))
        d = ImageDraw.Draw(alb)
        d.polygon([(0, 0), (w, 0), (w, int(h * 0.24)), (0, int(h * 0.30))], fill=(208, 46, 32, 255))
        d.polygon([(0, int(h * 0.30)), (w, int(h * 0.24)), (w, int(h * 0.265)), (0, int(h * 0.325))], fill=(255, 202, 56, 255))
        d.rectangle((14, 14, w - 15, h - 15), outline=(255, 198, 56, 245), width=6)
        r_g = int(w * 0.22)
        cx_g, cy_g = w // 2, int(h * 0.145)
        d.ellipse((cx_g - r_g, cy_g - r_g, cx_g + r_g, cy_g + r_g), outline=(255, 218, 92, 255), width=8)
        draw_text(alb, (cx_g, cy_g), "HV", int(r_g * 0.9), "bungee", (255, 242, 212, 255))
        draw_vertical_text(alb, w * 0.5, int(h * 0.42), int(h * 0.125), "北汐重工", int(w * 0.34), "dela_jp", (255, 236, 188, 255))
        draw_text(alb, (w * 0.5, h - int(h * 0.065)), "BEIXI HEAVY", max(22, int(w * 0.08)), "chakra_th", (255, 188, 62, 255))
        de = ImageDraw.Draw(em)
        de.ellipse((cx_g - r_g, cy_g - r_g, cx_g + r_g, cy_g + r_g), outline=(255, 188, 56, 255), width=6)
        draw_vertical_text(em, w * 0.5, int(h * 0.42), int(h * 0.125), "北汐重工", int(w * 0.34), "dela_jp", (255, 216, 138, 255))

    elif cid == 102:
        # 102: 北汐重工 — Constructivist Heavy-Industry Megacorp Banner (Wide 4:1, tight composition)
        alb = _grad(w, h, (20, 22, 28), (38, 24, 22))
        d = ImageDraw.Draw(alb)
        d.polygon([(0, 0), (int(w * 0.25), 0), (int(w * 0.19), h), (0, h)], fill=(208, 46, 32, 255))
        d.polygon([(int(w * 0.25), 0), (int(w * 0.275), 0), (int(w * 0.215), h), (int(w * 0.19), h)], fill=(255, 202, 56, 255))
        d.rectangle((10, 10, w - 11, h - 11), outline=(255, 198, 56, 245), width=max(5, h // 48))
        # Right-side UNIT-08 / 24H industrial block to eliminate right void
        rx0 = int(w * 0.80)
        d.polygon([(rx0 + 28, 0), (w, 0), (w, h), (rx0, h)], fill=(255, 198, 48, 255))
        draw_text(alb, (int(w * 0.905), int(h * 0.42)), "24H", int(h * 0.36), "anton", (20, 22, 28, 255))
        draw_text(alb, (int(w * 0.905), int(h * 0.78)), "UNIT-08", max(18, int(h * 0.14)), "chakra_th", (164, 28, 22, 255))
        # Left crimson wing HV badge
        cx_g, cy_g = int(w * 0.108), h // 2
        r_g = int(h * 0.33)
        d.ellipse((cx_g - r_g, cy_g - r_g, cx_g + r_g, cy_g + r_g), outline=(255, 218, 92, 255), width=max(6, h // 32))
        draw_text(alb, (cx_g, cy_g), "HV", int(h * 0.31), "bungee", (255, 242, 212, 255))
        sz102 = fit_text_size("北汐重工", "dela_jp", w * 0.48, h * 0.64, max_sz=int(h * 0.64))
        draw_extrude_text(alb, (int(w * 0.295), int(h * 0.40)), "北汐重工", sz102, "dela_jp", (255, 238, 192, 255), (16, 14, 14, 255), depth=6, dx=4, dy=4, stroke_width=4, stroke_fill=(18, 14, 14, 255), anchor="lm")
        sub102 = "BEIXI HEAVY // TURBINE DIV."
        draw_text(alb, (int(w * 0.295), int(h * 0.80)), sub102, fit_text_size(sub102, "chakra_th", w * 0.46, h * 0.14), "chakra_th", (255, 188, 62, 255), anchor="lm")
        de = ImageDraw.Draw(em)
        de.ellipse((cx_g - r_g, cy_g - r_g, cx_g + r_g, cy_g + r_g), outline=(255, 188, 56, 255), width=6)
        draw_text(em, (int(w * 0.295), int(h * 0.40)), "北汐重工", sz102, "dela_jp", (255, 216, 138, 255), anchor="lm")
        draw_text(em, (int(w * 0.905), int(h * 0.42)), "24H", int(h * 0.36), "anton", (255, 198, 62, 255))

    elif cid == 103:
        # 103: 深栈诊疗 — Frosted Mint Cyber-Medical Lightbox (tighter full-width composition)
        alb = _add_acrylic_weather(_grad(w, h, (206, 248, 234), (156, 224, 198)), 2, False, 0.14, 103)
        d = ImageDraw.Draw(alb)
        d.rectangle((10, 10, w - 11, h - 11), outline=(18, 86, 72, 255), width=6)
        cx_c, cy_c = int(h * 0.54), h // 2
        cr = int(h * 0.32)
        d.rounded_rectangle((cx_c - cr, cy_c - cr // 3, cx_c + cr, cy_c + cr // 3), radius=6, fill=(22, 134, 102, 255))
        d.rounded_rectangle((cx_c - cr // 3, cy_c - cr, cx_c + cr // 3, cy_c + cr), radius=6, fill=(22, 134, 102, 255))
        # Right emerald 24H ER column
        d.rectangle((w - int(h * 0.85), 14, w - 14, h - 14), fill=(18, 92, 76, 255))
        draw_text(alb, (w - int(h * 0.46), int(h * 0.38)), "24H", int(h * 0.32), "anton", (236, 255, 244, 255))
        draw_text(alb, (w - int(h * 0.46), int(h * 0.74)), "ER", int(h * 0.24), "bungee", (118, 246, 208, 255))
        sz103 = fit_text_size("深栈诊疗", "dela_jp", w - h * 2.1, h * 0.62, max_sz=int(h * 0.60))
        draw_text(alb, (int(h * 1.05), int(h * 0.40)), "深栈诊疗", sz103, "dela_jp", (16, 56, 48, 255), anchor="lm")
        draw_text(alb, (int(h * 1.08), int(h * 0.80)), "MED-BAY 24H // TRAUMA CARE", max(18, int(h * 0.14)), "chakra_th", (22, 118, 92, 255), anchor="lm")
        de = ImageDraw.Draw(em)
        de.rectangle((10, 10, w - 11, h - 11), outline=(88, 232, 194, 255), width=6)
        draw_text(em, (int(h * 1.05), int(h * 0.40)), "深栈诊疗", sz103, "dela_jp", (112, 244, 206, 255), anchor="lm")
        draw_text(em, (w - int(h * 0.46), int(h * 0.38)), "24H", int(h * 0.32), "anton", (132, 248, 214, 255))

    elif cid == 104:
        # 104: 港内旅社 — Kowloon Crimson & Gold Vertical Neon Blade
        alb = _add_acrylic_weather(_grad(w, h, (166, 28, 28), (94, 14, 20)), 2, True, 0.18, 104)
        _neon_glow_box(alb, (12, 12, w - 13, h - 13), (255, 92, 92), width=5, radius=10)
        d = ImageDraw.Draw(alb)
        d.rectangle((28, 36, w - 28, int(h * 0.11)), fill=(255, 224, 148, 255))
        draw_text(alb, (w * 0.5, int(h * 0.072)), "FERRY INN", max(20, int(w * 0.13)), "bebas", (134, 18, 22, 255))
        draw_vertical_text(alb, w * 0.5, int(h * 0.24), int(h * 0.165), "港内旅社", int(w * 0.54), "yujiboku_jp", (255, 242, 208, 255), stroke_width=4, stroke_fill=(44, 8, 10, 255))
        draw_text(alb, (w * 0.5, h - int(h * 0.065)), "24H OPEN", max(22, int(w * 0.16)), "bungee", (255, 214, 78, 255))
        _neon_glow_box(em, (12, 12, w - 13, h - 13), (255, 72, 72), width=4, radius=10)
        draw_vertical_text(em, w * 0.5, int(h * 0.24), int(h * 0.165), "港内旅社", int(w * 0.54), "yujiboku_jp", (255, 168, 108, 255))

    elif cid == 105:
        # 105: 慢讯食堂 — Showa Warm Woodblock & Paper Lantern Fascia (packed wide composition)
        alb = _add_acrylic_weather(_grad(w, h, (56, 26, 18), (28, 14, 12)), 2, False, 0.16, 105)
        d = ImageDraw.Draw(alb)
        d.rectangle((10, 10, w - 11, h - 11), outline=(255, 188, 72, 245), width=6)
        # Flanking lanterns + vertical menu tags inside the 5:1 banner
        lr = int(h * 0.34)
        for lx, tag_x, tag_t in [(int(h * 0.54), int(h * 1.12), "拉麺"), (w - int(h * 0.54), w - int(h * 1.12), "焼鳥")]:
            d.ellipse((lx - lr, h // 2 - lr, lx + lr, h // 2 + lr), fill=(218, 56, 32, 255), outline=(255, 218, 128, 255), width=4)
            draw_text(alb, (lx, h // 2), "食", int(lr * 1.15), "yujiboku_jp", (255, 242, 208, 255))
            d.rectangle((tag_x - 24, 24, tag_x + 24, h - 24), fill=(255, 224, 148, 245))
            draw_vertical_text(alb, tag_x, int(h * 0.30), int(h * 0.38), tag_t, int(h * 0.22), "yujiboku_jp", (78, 22, 16, 255))
        sz105 = fit_text_size("慢讯食堂", "yujiboku_jp", w - h * 3.1, h * 0.62, max_sz=int(h * 0.62))
        draw_extrude_text(alb, (w * 0.5, int(h * 0.38)), "慢讯食堂", sz105, "yujiboku_jp", (255, 242, 196, 255), (28, 10, 8, 255), depth=5, dx=3, dy=3, stroke_width=2, stroke_fill=(28, 10, 8, 255))
        sub105 = "LATE KITCHEN // 22:00-05:00"
        draw_text(alb, (w * 0.5, int(h * 0.80)), sub105, fit_text_size(sub105, "chakra_th", w - h * 2.85, h * 0.15), "chakra_th", (255, 196, 92, 255))
        de = ImageDraw.Draw(em)
        for lx in (int(h * 0.54), w - int(h * 0.54)):
            de.ellipse((lx - lr, h // 2 - lr, lx + lr, h // 2 + lr), fill=(218, 74, 34, 255))
        draw_text(em, (w * 0.5, int(h * 0.38)), "慢讯食堂", sz105, "yujiboku_jp", (255, 216, 142, 255))

    elif cid == 106:
        # 106: 见微 · 视觉替换 — Full-Bleed 90s Cyber-Noir Cel Portrait + HUD Reticle + Massive Extruded 见微
        alb = load_stylized_photo("vr_woman_portrait.jpg", (w, h), mode="cel_comic", c_dark=(16, 14, 48), c_light=(78, 224, 255), halftone=True)
        # Cobalt/magenta duotone night wash over upper portrait so type and reticle pop cleanly
        tint_ov = _grad(w, h, (16, 22, 64), (112, 18, 86), 0.2, 0.8)
        alb = Image.blend(alb.convert("RGB"), tint_ov.convert("RGB"), 0.34).convert("RGBA")
        d = ImageDraw.Draw(alb)
        # Top dark neon header bar carrying MASSIVE 见微
        d.rectangle((0, 0, w, int(h * 0.22)), fill=(12, 16, 44, 232))
        d.line([(0, int(h * 0.22)), (w, int(h * 0.22))], fill=(72, 248, 255, 255), width=max(5, w // 90))
        sz106_t = fit_text_size("见微", "dela_jp", w * 0.84, h * 0.17, max_sz=int(w * 0.38))
        draw_extrude_text(alb, (w * 0.5, int(h * 0.108)), "见微", sz106_t, "dela_jp", (246, 252, 255, 255), (255, 48, 168, 255), depth=max(6, w // 64), dx=4, dy=4, stroke_width=4, stroke_fill=(12, 16, 44, 255))
        # Cyber-optics targeting HUD reticle over visor/eyes region
        cx, cy = int(w * 0.48), int(h * 0.44)
        rw_b, rh_b = int(w * 0.34), int(h * 0.10)
        brk = max(24, int(w * 0.08))
        for sx in (-1, 1):
            for sy in (-1, 1):
                px, py = cx + sx * rw_b, cy + sy * rh_b
                d.line([(px, py), (px - sx * brk, py)], fill=(72, 248, 255, 255), width=max(4, w // 96))
                d.line([(px, py), (px, py - sy * brk)], fill=(72, 248, 255, 255), width=max(4, w // 96))
        d.ellipse((cx - int(w * 0.11), cy - int(w * 0.11), cx + int(w * 0.11), cy + int(w * 0.11)), outline=(255, 214, 68, 245), width=3)
        d.line([(0, cy), (cx - int(w * 0.14), cy)], fill=(72, 248, 255, 190), width=2)
        d.line([(cx + int(w * 0.14), cy), (w, cy)], fill=(72, 248, 255, 190), width=2)
        draw_text(alb, (int(w * 0.08), cy - int(w * 0.05)), "f/0.95  //  8K", max(16, int(w * 0.045)), "orbitron", (255, 224, 92, 245), anchor="lm")
        # Rotated vertical tag along right margin
        d.rectangle((w - int(w * 0.13), int(h * 0.24), w - 8, int(h * 0.64)), fill=(14, 18, 48, 215))
        draw_rotated_text(alb, (w - int(w * 0.07), int(h * 0.44)), "OPTICS 09 // NEURAL", max(18, int(w * 0.052)), "chakra_th", (72, 248, 255, 255), 90)
        # Diagonal slanted bottom panel for 视觉替换 + SEE THE UNSEEN
        y_cut0, y_cut1 = int(h * 0.67), int(h * 0.62)
        d.polygon([(0, y_cut0), (w, y_cut1), (w, h), (0, h)], fill=(14, 16, 44, 245))
        d.line([(0, y_cut0), (w, y_cut1)], fill=(255, 58, 178, 255), width=max(6, w // 70))
        sz106_b = fit_text_size("视觉替换", "dela_jp", w * 0.84, h * 0.12, max_sz=int(w * 0.22))
        draw_extrude_text(alb, (w * 0.5, int(h * 0.745)), "视觉替换", sz106_b, "dela_jp", (112, 248, 255, 255), (255, 48, 168, 255), depth=5, dx=3, dy=3, stroke_width=3, stroke_fill=(12, 14, 36, 255))
        d.rounded_rectangle((int(w * 0.08), int(h * 0.82), int(w * 0.92), int(h * 0.895)), radius=8, fill=(255, 52, 168, 255))
        draw_text(alb, (w * 0.5, int(h * 0.858)), "SEE THE UNSEEN", fit_text_size("SEE THE UNSEEN", "bungee", w * 0.76, h * 0.06), "bungee", (255, 252, 255, 255))
        draw_barcode(alb, (int(w * 0.08), int(h * 0.918), int(w * 0.44), int(h * 0.968)), color=(112, 248, 255, 245), seed=106)
        draw_text(alb, (int(w * 0.92), int(h * 0.942)), "JW // SEC-18", max(18, int(w * 0.055)), "orbitron", (255, 224, 112, 255), anchor="rm")
        _neon_glow_box(alb, (8, 8, w - 9, h - 9), (82, 246, 255), width=max(4, w // 96), radius=8)
        # Selective emission
        de = ImageDraw.Draw(em)
        for sx in (-1, 1):
            for sy in (-1, 1):
                px, py = cx + sx * rw_b, cy + sy * rh_b
                de.line([(px, py), (px - sx * brk, py)], fill=(96, 248, 255, 255), width=max(4, w // 96))
                de.line([(px, py), (px, py - sy * brk)], fill=(96, 248, 255, 255), width=max(4, w // 96))
        de.ellipse((cx - int(w * 0.11), cy - int(w * 0.11), cx + int(w * 0.11), cy + int(w * 0.11)), outline=(255, 204, 72, 255), width=4)
        de.line([(0, y_cut0), (w, y_cut1)], fill=(255, 58, 178, 255), width=6)
        draw_text(em, (w * 0.5, int(h * 0.108)), "见微", sz106_t, "dela_jp", (210, 248, 255, 255))
        draw_text(em, (w * 0.5, int(h * 0.745)), "视觉替换", sz106_b, "dela_jp", (96, 244, 255, 255))
        draw_text(em, (w * 0.5, int(h * 0.858)), "SEE THE UNSEEN", fit_text_size("SEE THE UNSEEN", "bungee", w * 0.76, h * 0.06), "bungee", (255, 168, 228, 255))

    else:
        # 107: 泊岸 P-12 工业冷媒 — Retro-Industrial Cryo-Canister Poster (metallic shading, bolted collar, dial & bold type)
        alb = _grad(w, h, (238, 226, 192), (198, 184, 148))
        _add_halftone(alb, (0, int(h * 0.18), w, int(h * 0.68)), step=max(10, w // 42), color=(24, 96, 128), alpha=82)
        d = ImageDraw.Draw(alb)
        d.rectangle((10, 10, w - 11, h - 11), outline=(20, 42, 54, 255), width=max(6, w // 70))
        d.rectangle((14, 14, w - 15, int(h * 0.19)), fill=(18, 52, 68, 255))
        sz107_t = fit_text_size("泊岸", "potta_jp", w * 0.82, h * 0.15, max_sz=int(w * 0.34))
        draw_extrude_text(alb, (w * 0.5, int(h * 0.102)), "泊岸", sz107_t, "potta_jp", (255, 238, 178, 255), (10, 24, 34, 255), depth=5, dx=4, dy=4, stroke_width=3, stroke_fill=(10, 24, 34, 255))
        # Metallic shaded pressurized canister with collar, highlight ribs, and gauge dial
        cw_b, ch_b = int(w * 0.48), int(h * 0.42)
        x0, y0 = (w - cw_b) // 2, int(h * 0.235)
        d.rounded_rectangle((x0 - 12, y0 + 10, x0 + cw_b - 6, y0 + ch_b + 12), radius=int(cw_b * 0.18), fill=(24, 38, 48, 95))
        d.rounded_rectangle((x0, y0, x0 + cw_b, y0 + ch_b), radius=int(cw_b * 0.18), fill=(76, 152, 178, 255), outline=(18, 36, 46, 255), width=6)
        # Vertical specular highlight strip & shadow rib on cylinder
        d.rectangle((x0 + int(cw_b * 0.16), y0 + 18, x0 + int(cw_b * 0.28), y0 + ch_b - 18), fill=(192, 236, 246, 235))
        d.rectangle((x0 + int(cw_b * 0.72), y0 + 14, x0 + cw_b - 10, y0 + ch_b - 14), fill=(42, 102, 128, 210))
        # Bolted neck collar & red pressure gauge at top
        d.rectangle((x0 + int(cw_b * 0.22), y0 - 22, x0 + int(cw_b * 0.78), y0 + 18), fill=(24, 42, 54, 255), outline=(255, 224, 148, 255), width=3)
        gr = int(w * 0.09)
        d.ellipse((w // 2 - gr, y0 - gr + 4, w // 2 + gr, y0 + gr + 4), fill=(252, 244, 224, 255), outline=(208, 46, 38, 255), width=5)
        d.line([(w // 2, y0 + 4), (w // 2 + int(gr * 0.6), y0 - int(gr * 0.5))], fill=(208, 46, 38, 255), width=4)
        # Crimson P-12 label band around middle
        d.rectangle((x0 + 6, y0 + int(ch_b * 0.34), x0 + cw_b - 6, y0 + int(ch_b * 0.64)), fill=(214, 44, 36, 255), outline=(18, 36, 46, 255), width=4)
        draw_text(alb, (w * 0.5, y0 + int(ch_b * 0.49)), "P-12", fit_text_size("P-12", "bungee", cw_b * 0.80, ch_b * 0.26), "bungee", (255, 248, 232, 255))
        sz107_b = fit_text_size("工业冷媒", "dela_jp", w * 0.86, h * 0.11, max_sz=int(w * 0.21))
        draw_extrude_text(alb, (w * 0.5, int(h * 0.735)), "工业冷媒", sz107_b, "dela_jp", (18, 48, 64, 255), (255, 252, 240, 220), depth=4, dx=3, dy=3, stroke_width=0)
        d.rectangle((int(w * 0.08), int(h * 0.81), int(w * 0.92), int(h * 0.895)), fill=(214, 44, 36, 255))
        draw_text(alb, (w * 0.5, int(h * 0.852)), "BOAN // COLD 12", fit_text_size("BOAN // COLD 12", "bungee", w * 0.76, h * 0.06), "bungee", (255, 244, 214, 255))
        draw_diagonal_stripes(alb, (14, int(h * 0.92), w - 15, h - 15), stripe_w=max(14, w // 24), c0=(246, 198, 42, 255), c1=(20, 38, 48, 255))
        de = ImageDraw.Draw(em)
        de.rectangle((x0 + 6, y0 + int(ch_b * 0.34), x0 + cw_b - 6, y0 + int(ch_b * 0.64)), fill=(224, 64, 48, 255))
        draw_text(em, (w * 0.5, int(h * 0.102)), "泊岸", sz107_t, "potta_jp", (255, 224, 152, 255))
        draw_text(em, (w * 0.5, int(h * 0.735)), "工业冷媒", sz107_b, "dela_jp", (96, 224, 236, 255))

    return alb, em


def _apply_taxi_alpha(alb_rgba: Image.Image, em_rgba: Image.Image) -> Image.Image:
    """Packs selective emission into alpha for taxi_advert_surface.gdshader (EMISSION uses artwork.a)."""
    arr_a = np.asarray(alb_rgba.convert("RGB"), dtype=np.float32)
    arr_e = np.asarray(em_rgba.convert("RGB"), dtype=np.float32) / 255.0
    lum = (0.299 * arr_a[:, :, 0] + 0.587 * arr_a[:, :, 1] + 0.114 * arr_a[:, :, 2]) / 255.0
    em_peak = np.max(arr_e, axis=2)
    alpha = np.clip(0.38 + 0.40 * lum + 0.48 * em_peak, 0.38, 1.0)
    rgba = np.dstack([arr_a.astype(np.uint8), (alpha * 255.0).astype(np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def build_saloon_art_tile(idx: int) -> Image.Image:
    """Build 8 bespoke indoor signage & framed gallery print tiles for 0-7 Rooftop Diner Saloon."""
    if idx == 0:
        # S0 (1280x640): ORBIT DINER · 星轨餐吧 — Googie Chrome & Enamel Hero Marquee
        w, h = 1280, 640
        img = _grad(w, h, (18, 44, 48), (14, 18, 24))
        d = ImageDraw.Draw(img)
        # Warm Art-Deco sunburst rays radiating behind center
        cx_ray, cy_ray = w // 2, 268
        for a in range(-78, 82, 12):
            rad = math.radians(a)
            d.line(
                [(cx_ray, cy_ray), (cx_ray + int(680 * math.sin(rad)), cy_ray - int(360 * math.cos(rad)))],
                fill=(255, 198, 92, 46),
                width=6,
            )
        # Double Googie enamel & brass border + corner 4-point sparkles
        d.rounded_rectangle((14, 14, w - 15, h - 15), radius=24, outline=(255, 198, 92, 240), width=7)
        d.rounded_rectangle((28, 28, w - 29, h - 29), radius=16, outline=(228, 72, 54, 210), width=3)
        for sx, sy in ((54, 54), (w - 54, 54), (54, h - 54), (w - 54, h - 54)):
            draw_starburst(img, (sx, sy), 18, 6, 4, (255, 226, 138, 255), outline=(14, 18, 24, 255), width=2)
        d = ImageDraw.Draw(img)
        # Top skyline header + silver flanking speed bars
        for lx in range(3):
            y_bar = 68 + lx * 14
            d.line([(86, y_bar), (350 - lx * 26, y_bar)], fill=(122, 242, 218, 190), width=4)
            d.line([(w - 350 + lx * 26, y_bar), (w - 86, y_bar)], fill=(122, 242, 218, 190), width=4)
        draw_text(img, (w * 0.5, 80), "14F SKYLINE  ·  星轨餐吧", 36, "dela_jp", (255, 234, 174, 255))
        # Sweeping turquoise orbital arc & ringed Saturn emblem on right
        d.arc((180, 128, 1080, 392), 192, 348, fill=(84, 244, 214, 235), width=7)
        d.arc((220, 146, 1040, 376), 12, 168, fill=(255, 198, 92, 190), width=5)
        px, py = 1074, 224
        d.ellipse((px - 52, py - 52, px + 52, py + 52), fill=(214, 62, 42, 255), outline=(255, 232, 164, 255), width=5)
        d.arc((px - 96, py - 24, px + 96, py + 24), 335, 205, fill=(112, 248, 224, 255), width=7)
        # Massive slanted Fugaz One ORBIT hero lettering
        sz0 = fit_text_size("ORBIT", "fugaz", 840, 260, max_sz=240)
        draw_extrude_text(
            img, (w * 0.455, 254), "ORBIT", sz0, "fugaz",
            (255, 246, 220, 255), (156, 36, 28, 255),
            depth=10, dx=5, dy=6, stroke_width=3, stroke_fill=(14, 18, 24, 255),
        )
        _chrome_text(
            img, (w * 0.455, 254), "ORBIT", sz0, "fugaz",
            (255, 250, 232), (255, 206, 98), (228, 92, 48),
            stroke_col=(20, 14, 18, 255), shadow_col=(0, 0, 0, 0),
        )
        # Rich crimson-oxblood ribbon across lower third
        d = ImageDraw.Draw(img)
        d.rectangle((28, 426, w - 29, 554), fill=(184, 42, 34, 255))
        d.line([(28, 426), (w - 29, 426)], fill=(255, 214, 118, 255), width=5)
        d.line([(28, 554), (w - 29, 554)], fill=(255, 214, 118, 255), width=5)
        draw_text(img, (290, 490), "Diner", 98, "yellowtail", (255, 244, 216, 255))
        d.rounded_rectangle((490, 448, 940, 532), radius=14, fill=(22, 28, 34, 240), outline=(255, 214, 118, 255), width=3)
        draw_text(img, (715, 490), "MIDNIGHT NOODLES & COFFEE", 34, "bebas", (255, 232, 168, 255))
        d.rounded_rectangle((972, 448, 1214, 532), radius=14, fill=(255, 204, 72, 255))
        draw_text(img, (1093, 490), "OPEN 24H", 40, "anton", (28, 18, 18, 255))
        # Crisp bottom utility bar
        draw_text(img, (w * 0.5, 594), "COFFEE   ·   HOT SOUP   ·   WARM PIE   ·   ROOFTOP TERRACE", 30, "chakra_th", (142, 244, 222, 250))
        return img

    if idx == 1:
        # S1 (640x640): LATE PLATE · 深夜定食 — North Wall Slate & Enamel Diner Menu
        w, h = 640, 640
        img = _add_acrylic_weather(_grad(w, h, (30, 34, 38), (20, 23, 27)), 2, False, 0.10, 311)
        d = ImageDraw.Draw(img)
        d.rectangle((14, 14, w - 15, h - 15), outline=(228, 182, 92, 245), width=8)
        d.rectangle((28, 28, w - 29, h - 29), outline=(96, 134, 126, 160), width=3)
        # Full-width vermilion top banner
        d.rectangle((26, 26, w - 27, 152), fill=(188, 44, 36, 255))
        d.line([(26, 152), (w - 27, 152)], fill=(255, 218, 128, 255), width=5)
        draw_text(img, (54, 88), "LATE PLATE", 68, "anton", (255, 244, 216, 255), anchor="lm")
        d.rounded_rectangle((412, 48, 598, 130), radius=10, fill=(255, 206, 76, 255))
        draw_text(img, (505, 89), "深夜定食", 36, "dela_jp", (32, 18, 18, 255))
        # Illustrated soup bowl + pie slice icon bar
        # Bowl on left
        d.chord((68, 178, 184, 252), 0, 180, fill=(246, 234, 204, 255), outline=(228, 168, 72, 255), width=4)
        d.rectangle((96, 250, 156, 262), fill=(228, 168, 72, 255))
        for sx in (102, 126, 150):
            d.line([(sx, 198), (sx + 8, 182), (sx - 4, 168)], fill=(144, 238, 212, 220), width=4)
        # Center badge (clear of bowl and pie icons)
        draw_text(img, (w * 0.5, 206), "NIGHT COUNTER", 23, "chakra_th", (144, 238, 212, 240))
        d.line([(218, 232), (422, 232)], fill=(228, 182, 92, 190), width=3)
        # Pie wedge on right
        d.polygon([(454, 254), (566, 254), (548, 194)], fill=(244, 176, 68, 255), outline=(255, 240, 202, 255), width=3)
        d.rectangle((450, 248, 570, 258), fill=(198, 52, 40, 255))
        # Large legible menu rows
        rows = [("SOUP", "$6", 318), ("PIE", "$4", 408), ("SET", "$9", 498)]
        for label, price, ry in rows:
            draw_text(img, (54, ry), label, 64, "bungee", (252, 242, 216, 255), anchor="lm")
            draw_text(img, (w - 54, ry), price, 66, "anton", (255, 212, 74, 255), anchor="rm")
            dot_x0 = 264 if label == "SOUP" else 218
            for dx in range(dot_x0, 480, 22):
                d.ellipse((dx - 3, ry + 8, dx + 3, ry + 14), fill=(154, 168, 156, 200))
        # Bottom teal ticket strip
        d.rectangle((26, 554, w - 27, h - 27), fill=(26, 92, 82, 255))
        draw_text(img, (w * 0.5, 586), "HOT ALL NIGHT  ·  22:00–05:00", 28, "bebas", (255, 242, 208, 255))
        return img

    if idx == 2:
        # S2 (640x640): COFFEE BAR · 珈琲 — West Wall Split Showa Kissaten Enamel Sign
        w, h = 640, 640
        img = _grad(w, h, (242, 232, 204), (228, 216, 184))
        d = ImageDraw.Draw(img)
        # Lower deep roasted espresso half
        d.rectangle((14, 228, w - 15, h - 15), fill=(36, 23, 18, 255))
        d.rectangle((14, 14, w - 15, h - 15), outline=(186, 134, 62, 255), width=10)
        d.line([(14, 228), (w - 15, 228)], fill=(198, 52, 40, 255), width=8)
        # Upper cream header: bold script Coffee + mug illustration + red hanko seal 珈琲
        draw_text(img, (48, 88), "Coffee", 94, "kaushan", (44, 24, 18, 255), anchor="lm")
        draw_text(img, (52, 176), "SHOWA ROAST  ·  14F", 24, "chakra_th", (134, 48, 32, 255), anchor="lm")
        # Stylized espresso cup (cleanly clear of left subtitle & right seal)
        d.rounded_rectangle((366, 72, 456, 148), radius=16, fill=(56, 32, 24, 255), outline=(186, 134, 62, 255), width=4)
        d.arc((442, 88, 478, 128), -90, 90, fill=(56, 32, 24, 255), width=7)
        d.line([(352, 156), (470, 156)], fill=(134, 48, 32, 255), width=6)
        # Vermilion vertical stamp 珈琲
        d.rounded_rectangle((508, 40, 600, 198), radius=8, fill=(196, 42, 34, 255))
        draw_vertical_text(img, 554, 66, 62, "珈琲", 48, "yujiboku_jp", (255, 244, 218, 255))
        # Espresso menu rows
        c_rows = [("FILTER", "$3", 302), ("LATTE", "$5", 392), ("MOCHA", "$6", 482)]
        for label, price, ry in c_rows:
            draw_text(img, (54, ry), label, 56, "bungee", (248, 236, 206, 255), anchor="lm")
            draw_text(img, (w - 54, ry), price, 64, "anton", (255, 198, 82, 255), anchor="rm")
            dot_x0 = 342 if label == "FILTER" else (314 if label == "MOCHA" else 300)
            for dx in range(dot_x0, 488, 22):
                d.ellipse((dx - 3, ry + 8, dx + 3, ry + 14), fill=(168, 128, 92, 200))
        d.rectangle((24, 548, w - 25, h - 25), fill=(214, 154, 58, 255))
        draw_text(img, (w * 0.5, 580), "FRESH ROAST  ·  FILTERED ALL NIGHT", 28, "bebas", (28, 16, 12, 255))
        return img

    if idx == 3:
        # S3 (512x640): MIDNIGHT · 午夜港湾 — City-Pop Risograph Gallery Print
        w, h = 512, 640
        img = Image.new("RGBA", (w, h), (242, 234, 214, 255))
        pad = 24
        iw, ih = w - pad * 2, h - 98
        art = load_stylized_photo("megacity_neon_night.jpg", (iw, ih), mode="risograph", c_dark=(16, 26, 58), c_light=(248, 124, 82), halftone=True)
        # Warm twilight sky glow + top navy band for crisp MIDNIGHT readability
        sky_tint = _grad(iw, ih // 2, (255, 146, 88), (22, 34, 72))
        sky_tint.putalpha(88)
        art.alpha_composite(sky_tint, (0, 0))
        da = ImageDraw.Draw(art)
        da.rectangle((0, 0, iw, 96), fill=(14, 22, 52, 215))
        # Full moon on upper right
        mx, my = iw - 108, 168
        da.ellipse((mx - 62, my - 62, mx + 62, my + 62), fill=(255, 236, 188, 255), outline=(255, 182, 92, 230), width=4)
        # Crisp dark skyline accent & lit cyan/gold pixels along lower water edge
        for bx, bh_s, bw_s in ((18, 90, 44), (72, 130, 52), (138, 76, 38), (296, 118, 48), (360, 144, 58)):
            da.rectangle((bx, ih - 86 - bh_s, bx + bw_s, ih - 86), fill=(14, 20, 44, 235))
            for wy in range(ih - 76 - bh_s, ih - 102, 18):
                da.rectangle((bx + 8, wy, bx + 16, wy + 8), fill=(86, 240, 224, 235))
                da.rectangle((bx + 24, wy + 4, bx + 32, wy + 12), fill=(255, 214, 96, 225))
        da.rectangle((0, ih - 86, iw, ih), fill=(12, 22, 48, 240))
        for ry in range(ih - 72, ih - 10, 14):
            span = 68 - (ry - (ih - 72)) // 2
            da.line([(mx - span, ry), (mx + span, ry)], fill=(255, 224, 148, 200), width=4)
        # Bold poster typography + vermilion vertical stamp
        draw_extrude_text(art, (24, 48), "MIDNIGHT", 64, "anton", (255, 246, 226, 255), (16, 22, 52, 255), depth=5, dx=3, dy=4, stroke_width=2, stroke_fill=(14, 18, 40, 255), anchor="lm")
        da = ImageDraw.Draw(art)
        da.rectangle((iw - 62, 18, iw - 14, 184), fill=(208, 44, 38, 255))
        draw_vertical_text(art, iw - 38, 34, 34, "午夜港湾", 28, "yujiboku_jp", (255, 244, 218, 255))
        img.alpha_composite(art, (pad, pad))
        d = ImageDraw.Draw(img)
        d.rectangle((pad, pad, w - pad - 1, pad + ih - 1), outline=(22, 28, 48, 255), width=4)
        draw_text(img, (pad, h - 38), "NIGHT HARBOR  //  NO. 01", 26, "bebas", (22, 28, 48, 255), anchor="lm")
        draw_text(img, (w - pad, h - 38), "14F ARCHIVE", 22, "chakra_th", (188, 46, 38, 255), anchor="rm")
        return img

    if idx == 4:
        # S4 (512x640): NIGHT SHIFT · 深夜值班 — Constructivist Mid-Century Screenprint
        w, h = 512, 640
        img = Image.new("RGBA", (w, h), (242, 232, 206, 255))
        pad = 24
        iw, ih = w - pad * 2, h - 98
        art = _grad(iw, ih, (108, 24, 32), (62, 14, 22))
        da = ImageDraw.Draw(art)
        # Mid-century Constructivist cream wedge + turquoise band + golden disk
        da.polygon([(0, 0), (iw, 0), (iw, 176), (0, 294)], fill=(244, 230, 198, 255))
        da.rectangle((iw - 118, 0, iw, ih), fill=(42, 168, 156, 230))
        _add_halftone(art, (0, 196, iw, ih), step=14, color=(22, 10, 14), alpha=55)
        da = ImageDraw.Draw(art)
        # Giant Space-Age ringed planet + vinyl grooves
        cx_p, cy_p = 204, 326
        da.ellipse((cx_p - 102, cy_p - 102, cx_p + 102, cy_p + 102), fill=(255, 194, 72, 255), outline=(24, 14, 18, 255), width=5)
        da.ellipse((cx_p - 68, cy_p - 68, cx_p + 68, cy_p + 68), outline=(108, 24, 32, 190), width=4)
        da.ellipse((cx_p - 26, cy_p - 26, cx_p + 26, cy_p + 26), fill=(108, 24, 32, 255))
        # Diagonal orbital ring drawn cleanly via rotated canvas
        ring_cv = Image.new("RGBA", (360, 150), (0, 0, 0, 0))
        dr = ImageDraw.Draw(ring_cv)
        dr.arc((12, 20, 348, 130), 0, 360, fill=(248, 240, 218, 255), width=12)
        dr.arc((24, 30, 336, 120), 0, 360, fill=(42, 226, 204, 255), width=5)
        rot_ring = ring_cv.rotate(24, resample=Image.Resampling.BICUBIC, expand=True)
        art.alpha_composite(rot_ring, (cx_p - rot_ring.width // 2, cy_p - rot_ring.height // 2))
        # Bold typography lockup: NIGHT + overlapping yellowtail Shift cleanly inside upper wedge
        draw_text(art, (26, 68), "NIGHT", 90, "anton", (62, 16, 22, 255), anchor="lm")
        draw_text(art, (236, 148), "Shift", 100, "yellowtail", (198, 42, 34, 255), stroke_width=3, stroke_fill=(244, 230, 198, 255))
        da = ImageDraw.Draw(art)
        da.rectangle((0, ih - 64, iw, ih), fill=(20, 16, 20, 245))
        draw_text(art, (iw * 0.5, ih - 32), "22:00 – 05:00  //  深夜営業", 26, "dela_jp", (255, 222, 124, 255))
        img.alpha_composite(art, (pad, pad))
        d = ImageDraw.Draw(img)
        d.rectangle((pad, pad, w - pad - 1, pad + ih - 1), outline=(44, 16, 20, 255), width=4)
        draw_text(img, (pad, h - 38), "ORBIT JAZZ  //  NO. 02", 26, "bebas", (62, 16, 22, 255), anchor="lm")
        draw_text(img, (w - pad, h - 38), "深夜值班", 24, "dela_jp", (28, 108, 102, 255), anchor="rm")
        return img

    if idx == 5:
        # S5 (512x640): LAST TRAIN · 末班空轨 — Cassandre-style Art-Deco Sky-Rail Travel Poster
        w, h = 512, 640
        img = Image.new("RGBA", (w, h), (242, 232, 206, 255))
        pad = 24
        iw, ih = w - pad * 2, h - 98
        art = _grad(iw, ih, (16, 44, 58), (10, 20, 32))
        da = ImageDraw.Draw(art)
        # Dramatic Art-Deco horizon sunburst rays behind vanished sky-rail
        vx, vy = 352, 236
        for a in range(-120, 120, 15):
            rad = math.radians(a)
            da.line([(vx, vy), (vx + int(520 * math.sin(rad)), vy + int(520 * math.cos(rad)))], fill=(244, 186, 84, 38), width=10)
        # Monumental dark stepped Deco skyscraper silhouettes framing the elevated tracks
        da.polygon([(0, 120), (118, 120), (118, ih), (0, ih)], fill=(12, 28, 40, 255))
        da.polygon([(iw - 94, 140), (iw, 140), (iw, ih), (iw - 94, ih)], fill=(14, 32, 44, 255))
        for bwy in range(152, ih - 110, 26):
            da.rectangle((22, bwy, 54, bwy + 10), fill=(72, 214, 204, 165))
            da.rectangle((iw - 62, bwy + 12, iw - 24, bwy + 20), fill=(255, 198, 86, 155))
        _add_halftone(art, (0, 120, iw, ih), step=16, color=(8, 14, 22), alpha=48)
        da = ImageDraw.Draw(art)
        # Glowing warm portal horizon halo
        da.ellipse((vx - 54, vy - 54, vx + 54, vy + 54), fill=(255, 226, 134, 220))
        da.ellipse((vx - 30, vy - 30, vx + 30, vy + 30), fill=(255, 248, 220, 255))
        # Converging golden & cyan Art-Deco sky-rail steel beams
        for offset, col, lw in ((-148, (255, 202, 86, 245), 11), (-86, (92, 242, 224, 245), 7), (-22, (255, 202, 86, 245), 11), (42, (92, 242, 224, 225), 7)):
            da.line([(vx, vy), (max(0, min(iw, 94 + offset)), ih)], fill=col, width=lw)
        # Sleek streamlined Deco sky-tram gliding toward bottom-left with twin glowing headlamps
        da.polygon([(84, 386), (308, 244), (344, 264), (168, 446)], fill=(18, 28, 40, 255), outline=(255, 224, 140, 255), width=4)
        da.line([(122, 392), (314, 258)], fill=(86, 244, 224, 235), width=4)
        da.polygon([(92, 398), (0, ih), (126, ih)], fill=(255, 234, 148, 115))
        da.ellipse((94, 384, 120, 410), fill=(255, 248, 208, 255))
        da.ellipse((134, 418, 160, 444), fill=(116, 248, 228, 255))
        # Top railway header + bottom amber badge
        da.rectangle((0, 0, iw, 132), fill=(12, 30, 42, 250))
        draw_text(art, (iw * 0.5, 48), "LAST TRAIN", 56, "rubik_mono", (255, 238, 188, 255))
        draw_text(art, (iw * 0.5, 102), "SECTOR 18  ·  ELEVATED EXPRESS", 22, "chakra_th", (98, 244, 222, 255))
        da = ImageDraw.Draw(art)
        da.rectangle((18, ih - 70, iw - 18, ih - 14), fill=(238, 172, 56, 255), outline=(14, 24, 32, 255), width=3)
        draw_text(art, (iw * 0.5, ih - 42), "LINE 14  //  末班空轨", 30, "dela_jp", (16, 22, 28, 255))
        img.alpha_composite(art, (pad, pad))
        d = ImageDraw.Draw(img)
        d.rectangle((pad, pad, w - pad - 1, pad + ih - 1), outline=(14, 34, 46, 255), width=4)
        draw_text(img, (pad, h - 38), "SKY TRANSIT  //  NO. 03", 26, "bebas", (14, 34, 46, 255), anchor="lm")
        draw_text(img, (w - pad, h - 38), "05:00 DEPART", 22, "chakra_th", (184, 52, 34, 255), anchor="rm")
        return img

    if idx == 6:
        # S6 (512x256): HOUSE PIE · $4.50 — Cream & Oxblood Counter Card
        w, h = 512, 256
        img = _grad(w, h, (246, 236, 212), (226, 212, 182))
        d = ImageDraw.Draw(img)
        d.rectangle((10, 10, w - 11, h - 11), outline=(156, 38, 32, 255), width=8)
        d.rectangle((22, 22, 134, h - 22), fill=(156, 38, 32, 255))
        d.polygon([(38, 168), (118, 168), (102, 86)], fill=(246, 192, 76, 255), outline=(255, 244, 218, 255), width=3)
        draw_text(img, (316, 74), "HOUSE PIE", 50, "bungee", (134, 30, 26, 255))
        d.rounded_rectangle((158, 118, 474, 186), radius=10, fill=(156, 38, 32, 255))
        draw_text(img, (316, 152), "$4.50", 48, "anton", (255, 232, 142, 255))
        draw_text(img, (316, 214), "WARM CRUST  //  ALL NIGHT", 20, "chakra_th", (68, 42, 32, 255))
        return img

    # S7 (512x256): NIGHT BREW · $3.00 — Cream & Teal Counter Card
    w, h = 512, 256
    img = _grad(w, h, (244, 236, 214), (222, 214, 186))
    d = ImageDraw.Draw(img)
    d.rectangle((10, 10, w - 11, h - 11), outline=(26, 86, 76, 255), width=8)
    d.rectangle((22, 22, 134, h - 22), fill=(26, 86, 76, 255))
    d.rounded_rectangle((46, 98, 110, 162), radius=10, fill=(248, 238, 212, 255))
    d.arc((98, 110, 122, 146), -90, 90, fill=(248, 238, 212, 255), width=5)
    draw_text(img, (316, 74), "NIGHT BREW", 46, "bungee", (22, 72, 62, 255))
    d.rounded_rectangle((158, 118, 474, 186), radius=10, fill=(26, 86, 76, 255))
    draw_text(img, (316, 152), "$3.00", 48, "anton", (255, 224, 128, 255))
    draw_text(img, (316, 214), "DARK ROAST FILTER  //  24H", 20, "chakra_th", (52, 46, 36, 255))
    return img


# ---------------------------------------------------------------------------
# 3. ROOFTOP DINER ATLAS (D0..D9)
# ---------------------------------------------------------------------------

def build_diner_tile(idx: int) -> Image.Image:
    if idx == 0:
        # D0 (768x384): Keep rooftop_diner_signs_atlas consistent with S0 ORBIT DINER
        return build_saloon_art_tile(0).resize((768, 384), Image.Resampling.LANCZOS)
    if idx == 1:
        # D1 (512x768): TODAY — SOUP / COFFEE doorway chalkboard
        w, h = 512, 768
        img = _grad(w, h, (34, 42, 46), (22, 28, 32))
        d = ImageDraw.Draw(img)
        d.rectangle((14, 14, w - 15, h - 15), outline=(146, 98, 62, 255), width=10)
        d.rectangle((32, 32, w - 33, h - 33), outline=(232, 218, 182, 160), width=3)
        draw_text(img, (w * 0.5, 108), "TODAY", 74, "bungee", (255, 224, 152, 255))
        d.line([(86, 166), (w - 86, 166)], fill=(255, 198, 92, 210), width=4)
        # Hand-painted steaming mug graphic
        d.rounded_rectangle((176, 210, 336, 356), radius=24, fill=(238, 228, 206, 255), outline=(20, 24, 28, 255), width=4)
        d.arc((316, 238, 376, 324), -90, 90, fill=(238, 228, 206, 255), width=10)
        for sx in (216, 256, 296):
            d.line([(sx, 196), (sx + 10, 172), (sx - 6, 148)], fill=(255, 232, 188, 190), width=5)
        draw_text(img, (w * 0.5, 456), "HOT SOUP", 56, "potta_jp", (248, 240, 218, 255))
        draw_text(img, (w * 0.5, 548), "BLACK COFFEE", 46, "potta_jp", (142, 238, 208, 255))
        draw_text(img, (w * 0.5, 654), "OPEN TILL FIRST TRAIN", 24, "chakra_th", (255, 204, 128, 235))
        return img
    if idx == 2:
        # D2 (512x1024): 外带 SOUP 6 / PIE 4 oxblood enamel board
        w, h = 512, 1024
        img = _add_acrylic_weather(_grad(w, h, (132, 36, 40), (88, 22, 26)), 2, True, 0.16, 202)
        d = ImageDraw.Draw(img)
        d.rectangle((16, 16, w - 17, h - 17), outline=(255, 224, 152, 240), width=8)
        d.rounded_rectangle((56, 62, w - 56, 152), radius=12, fill=(255, 226, 158, 255))
        draw_text(img, (w * 0.5, 107), "TAKEAWAY", 44, "bebas", (92, 22, 26, 255))
        draw_text(img, (w * 0.5, 318), "外带", 162, "yujiboku_jp", (255, 244, 212, 255))
        d.line([(68, 464), (w - 68, 464)], fill=(255, 214, 128, 210), width=4)
        draw_text(img, (84, 594), "SOUP", 66, "bungee", (255, 236, 198, 255), anchor="lm")
        draw_text(img, (w - 84, 594), "$6", 74, "bungee", (255, 212, 72, 255), anchor="rm")
        draw_text(img, (84, 738), "PIE", 66, "bungee", (255, 236, 198, 255), anchor="lm")
        draw_text(img, (w - 84, 738), "$4", 74, "bungee", (255, 212, 72, 255), anchor="rm")
        draw_text(img, (w * 0.5, 906), "COUNTER PICKUP", 28, "chakra_th", (244, 228, 198, 235))
        return img
    if idx == 3:
        # D3 (512x768): LATE MENU PIE 4 standing chalkboard
        w, h = 512, 768
        img = _grad(w, h, (38, 32, 34), (24, 20, 24))
        d = ImageDraw.Draw(img)
        d.rectangle((14, 14, w - 15, h - 15), outline=(232, 186, 104, 240), width=8)
        draw_text(img, (w * 0.5, 114), "LATE", 88, "bungee", (255, 214, 126, 255))
        draw_text(img, (w * 0.5, 208), "MENU", 76, "bungee", (255, 242, 216, 255))
        d.line([(72, 274), (w - 72, 274)], fill=(255, 168, 96, 210), width=4)
        draw_text(img, (w * 0.5, 386), "WARM PIE · 4", 50, "potta_jp", (255, 226, 148, 255))
        draw_text(img, (w * 0.5, 492), "NIGHT BREW · 3", 46, "potta_jp", (146, 236, 208, 255))
        draw_text(img, (w * 0.5, 646), "TERRACE TABLES", 26, "chakra_th", (236, 224, 198, 235))
        return img
    if idx == 4:
        # D4 (1024x256): 雲記茶室 Showa kissaten fascia — huge calligraphy + right vermilion tag 銘茶甘味
        w, h = 1024, 256
        img = _add_acrylic_weather(_grad(w, h, (22, 82, 74), (14, 54, 48)), 2, False, 0.16, 204)
        d = ImageDraw.Draw(img)
        d.rectangle((10, 10, w - 11, h - 11), outline=(112, 238, 196, 235), width=6)
        d.ellipse((32, 28, 214, 210), fill=(242, 232, 202, 255), outline=(204, 148, 62, 255), width=6)
        draw_text(img, (123, 119), "茶", 122, "yujiboku_jp", (24, 68, 52, 255))
        d.rectangle((w - 148, 18, w - 18, h - 18), fill=(196, 46, 36, 255))
        draw_vertical_text(img, w - 83, 56, 44, "銘茶甘味", 34, "yujiboku_jp", (255, 244, 214, 255))
        sz4 = fit_text_size("雲記茶室", "yujiboku_jp", 600, 148, max_sz=144)
        draw_extrude_text(img, (242, 98), "雲記茶室", sz4, "yujiboku_jp", (255, 242, 182, 255), (10, 32, 28, 255), depth=5, dx=3, dy=3, stroke_width=2, stroke_fill=(10, 32, 28, 255), anchor="lm")
        draw_text(img, (246, 204), "YUNJI TEA HOUSE  ·  ROOFTOP KISSATEN  ·  14F", 26, "chakra_th", (142, 246, 208, 245), anchor="lm")
        return img
    if idx == 5:
        # D5 (1024x256): COIN LAUNDRY 24H — tight big typography + right 24H stamp + bubble rings
        w, h = 1024, 256
        img = _add_acrylic_weather(_grad(w, h, (138, 38, 48), (94, 24, 32)), 2, False, 0.16, 205)
        d = ImageDraw.Draw(img)
        d.rectangle((10, 10, w - 11, h - 11), outline=(255, 216, 142, 240), width=6)
        d.ellipse((30, 26, 214, 210), fill=(244, 238, 228, 255), outline=(56, 178, 228, 255), width=8)
        d.ellipse((74, 70, 170, 166), fill=(56, 178, 228, 255))
        d.rectangle((w - 168, 18, w - 18, h - 18), fill=(255, 204, 56, 255))
        draw_text(img, (w - 93, 98), "24H", 78, "anton", (28, 18, 22, 255))
        draw_text(img, (w - 93, 188), "DRY", 34, "bungee", (138, 38, 48, 255))
        sz5 = fit_text_size("COIN LAUNDRY", "bungee", 590, 118, max_sz=104)
        draw_text(img, (236, 94), "COIN LAUNDRY", sz5, "bungee", (255, 242, 208, 255), anchor="lm")
        draw_text(img, (240, 194), "SELF SERVICE  //  洗濯乾燥", 34, "potta_jp", (134, 236, 255, 255), anchor="lm")
        return img
    if idx == 6:
        # D6 (896x256): 14 · 末班 · >>> AIRLINE EXPRESS
        w, h = 896, 256
        img = _grad(w, h, (26, 34, 42), (18, 24, 32))
        d = ImageDraw.Draw(img)
        d.rectangle((10, 10, w - 11, h - 11), outline=(228, 182, 92, 240), width=6)
        d.rectangle((18, 18, 218, h - 18), fill=(228, 182, 92, 255))
        draw_text(img, (118, h * 0.5), "14", 132, "bungee", (22, 24, 28, 255))
        draw_text(img, (246, 98), "末班", fit_text_size("末班", "dela_jp", 360, 148, max_sz=144), "dela_jp", (255, 236, 188, 255), anchor="lm")
        draw_text(img, (w - 32, 102), ">>>", 92, "bungee", (255, 198, 72, 255), anchor="rm")
        draw_text(img, (248, 200), "LAST AIRLINE EXPRESS  ·  SECTOR 18", 28, "chakra_th", (255, 174, 72, 255), anchor="lm")
        return img
    if idx == 7:
        # D7 (512x384): HOUSE PIE 4.50 / NIGHT BREW 3.00 counter cards
        w, h = 512, 384
        img = _grad(w, h, (242, 232, 208), (218, 206, 178))
        d = ImageDraw.Draw(img)
        d.rectangle((14, 14, w - 15, h - 15), outline=(72, 42, 30, 255), width=8)
        draw_text(img, (w * 0.5, 92), "HOUSE PIE · 4.50", 42, "bungee", (142, 36, 28, 255))
        d.line([(56, 182), (w - 56, 182)], fill=(72, 42, 30, 200), width=4)
        draw_text(img, (w * 0.5, 266), "NIGHT BREW · 3.00", 40, "bungee", (36, 56, 48, 255))
        return img
    if idx == 8:
        # D8 (1024x192): 星轨餐吧 · ORBIT DINER 14F Showa-cyberpunk storefront marquee
        w, h = 1024, 192
        img = _add_acrylic_weather(_grad(w, h, (30, 24, 44), (72, 22, 34), 0.7, 0.3), 2, False, 0.14, 208)
        d = ImageDraw.Draw(img)
        # Warm Art-Deco sunburst rays radiating behind Saturn emblem
        cx_s, cy_s = 104, h // 2
        for a in range(0, 360, 24):
            rad = math.radians(a)
            d.line([(cx_s, cy_s), (cx_s + int(160 * math.cos(rad)), cy_s + int(160 * math.sin(rad)))], fill=(255, 196, 86, 62), width=3)
        d.rectangle((8, 8, w - 9, h - 9), outline=(255, 196, 86, 245), width=5)
        # Left sculpted Saturn/orbit planet crest inside marquee
        d.ellipse((cx_s - 42, cy_s - 42, cx_s + 42, cy_s + 42), fill=(224, 58, 42, 255), outline=(255, 232, 168, 255), width=5)
        d.arc((cx_s - 76, cy_s - 22, cx_s + 76, cy_s + 22), 340, 200, fill=(134, 248, 224, 255), width=6)
        # MASSIVE bold warm-gold/ivory 3D-extruded 星轨餐吧
        sz8 = fit_text_size("星轨餐吧", "dela_jp", 590, 128, max_sz=124)
        draw_extrude_text(img, (216, 78), "星轨餐吧", sz8, "dela_jp", (255, 244, 214, 255), (128, 22, 32, 255), depth=7, dx=4, dy=4, stroke_width=4, stroke_fill=(24, 12, 18, 255), anchor="lm")
        _chrome_text(img, (216, 78), "星轨餐吧", sz8, "dela_jp", (255, 250, 232), (255, 214, 118), (242, 126, 72), stroke_col=(24, 12, 18, 255), shadow_col=(0, 0, 0, 0), anchor="lm")
        draw_text(img, (220, 158), "ORBIT DINER  //  MIDNIGHT NOODLE & COFFEE", 22, "chakra_th", (142, 246, 216, 245), anchor="lm")
        # Right-side 14F // 深夜営業 crimson-gold badge
        d.rectangle((w - 178, 16, w - 16, h - 16), fill=(214, 46, 38, 255), outline=(255, 218, 128, 255), width=4)
        draw_text(img, (w - 97, 74), "14F", 62, "anton", (255, 238, 152, 255))
        draw_text(img, (w - 97, 144), "深夜営業", 26, "dela_jp", (255, 248, 224, 255))
        return img
    # D9 (384x160): OPEN · 24H storefront neon marquee panel
    w, h = 384, 160
    img = _grad(w, h, (56, 18, 36), (26, 14, 28))
    _neon_glow_box(img, (8, 8, w - 9, h - 9), (255, 72, 118), width=4, radius=12)
    sz9 = fit_text_size("OPEN", "bungee", 316, 94, max_sz=92)
    draw_extrude_text(img, (w * 0.5, 58), "OPEN", sz9, "bungee", (255, 244, 248, 255), (218, 32, 82, 255), depth=6, dx=3, dy=4, stroke_width=4, stroke_fill=(24, 10, 18, 255))
    d = ImageDraw.Draw(img)
    d.rectangle((18, 108, w - 18, h - 14), fill=(255, 206, 72, 255))
    draw_text(img, (w * 0.5, 127), "営業中 · 24H", 24, "dela_jp", (42, 14, 24, 255))
    return img


def _save_contact_sheet(tiles: list[tuple[str, Image.Image]], cols: int, cell_w: int, cell_h: int, out_path: Path) -> None:
    rows = math.ceil(len(tiles) / float(cols))
    pad_x, pad_y = 22, 46
    sheet = Image.new("RGBA", (cols * cell_w + (cols + 1) * pad_x, rows * cell_h + (rows + 1) * pad_y), (16, 20, 28, 255))
    for i, (lbl, im) in enumerate(tiles):
        r, c = i // cols, i % cols
        bx = pad_x + c * (cell_w + pad_x)
        by = pad_y + r * (cell_h + pad_y)
        thumb = ImageOps.contain(im.convert("RGBA"), (cell_w, cell_h - 26), method=Image.Resampling.LANCZOS)
        ox = bx + (cell_w - thumb.width) // 2
        oy = by + 26 + ((cell_h - 26) - thumb.height) // 2
        sheet.paste(thumb, (ox, oy))
        draw_text(sheet, (bx + cell_w // 2, by + 11), lbl, 16, "syne", (196, 238, 255, 255))
    sheet.save(out_path)


def main() -> None:
    ART_CH18.mkdir(parents=True, exist_ok=True)
    ART_CITY.mkdir(parents=True, exist_ok=True)
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Street Signboards Atlas (4096x4096 RGBA: V0..V7, H0..H7, S0..S7)
    street_atlas = Image.new("RGBA", (4096, 4096), (0, 0, 0, 0))
    street_tiles: list[tuple[str, Image.Image]] = []
    for i in range(8):
        vt = build_vertical_v(i)
        paste_with_extrude(street_atlas, vt, 32 + i * 448, 32, pad=8)
        street_tiles.append((f"V{i}", vt))
    for i in range(8):
        ht = build_horizontal_h(i)
        paste_with_extrude(street_atlas, ht, 32 + (i % 2) * 1088, 1120 + (i // 2) * 384, pad=8)
        street_tiles.append((f"H{i}", ht))
    for i in range(8):
        st = build_compact_s(i)
        paste_with_extrude(street_atlas, st, 32 + (i % 2) * 832, 2688 + (i // 2) * 320, pad=8)
        street_tiles.append((f"S{i}", st))
    st_path = ART_CH18 / "street_signboards_atlas.png"
    street_atlas.save(st_path)
    write_import_file(st_path, "uid://c18streetsign01", mipmaps=True, fix_alpha_border=True)
    _save_contact_sheet(street_tiles, 6, 360, 290, SCRATCH_DIR / "v9_street_signboards_24_sheet.png")
    # Save large high-res close-up of the 3 user-commented tiles (V3, V7, H0)
    v3_tile = street_tiles[3][1]
    v7_tile = street_tiles[7][1]
    h0_tile = street_tiles[8][1]
    closeup = Image.new("RGBA", (1860, 1080), (14, 18, 26, 255))
    closeup.paste(v3_tile, (30, 28))
    closeup.paste(v7_tile, (444, 28))
    closeup.paste(h0_tile, (828, 360))
    draw_text(closeup, (222, 14), "V3 CORAL 88", 20, "syne", (196, 238, 255, 255))
    draw_text(closeup, (636, 14), "V7 VINYL B1F", 20, "syne", (196, 238, 255, 255))
    draw_text(closeup, (1340, 336), "H0 TIDE RECORDS", 20, "syne", (196, 238, 255, 255))
    closeup.save(SCRATCH_DIR / "v10_fixed_3_closeup.png")
    print("DONE 24 street signboards -> street_signboards_atlas.png")

    # 2. Dream Window-Exterior City (100..107) + Prologue Taxi 6 Campaigns
    city_specs = [
        (100, (512, 1792), "100 GASWORKS"),
        (101, (640, 1536), "101 DATA"),
        (102, (1536, 384), "102 HEAVY WIDE"),
        (103, (1024, 256), "103 CLINIC"),
        (104, (384, 1152), "104 HOTEL"),
        (105, (1280, 256), "105 DINER"),
        (106, (768, 2048), "106 OPTICS"),
        (107, (896, 1792), "107 COOLANT"),
    ]
    city_tiles: list[tuple[str, Image.Image]] = []
    for cid, (cw, ch), clbl in city_specs:
        alb, em = _stylize_campaign_artwork(cw, ch, cid)
        alb_p = ART_CITY / f"ad_{cid}_albedo.png"
        em_p = ART_CITY / f"ad_{cid}_emission.png"
        alb.convert("RGB").save(alb_p)
        em.convert("RGB").save(em_p)
        write_import_file(alb_p, f"uid://c18cityad{cid}a", mipmaps=True, fix_alpha_border=False)
        write_import_file(em_p, f"uid://c18cityad{cid}e", mipmaps=True, fix_alpha_border=False)
        city_tiles.append((clbl, alb))
        if cid == 102:
            # Also save dedicated 4:1 un-stretched taxi wide banner
            heavy_t = _apply_taxi_alpha(alb, em)
            heavy_p = ART_CH18 / "taxi_heavy_wide_stylized.png"
            heavy_t.save(heavy_p)
            write_import_file(heavy_p, "uid://c18taxiheavy01", mipmaps=True, fix_alpha_border=False)
    _save_contact_sheet(city_tiles, 4, 420, 420, SCRATCH_DIR / "v9_city_window_ads_8_sheet.png")
    print("DONE 8 Dream city window-exterior ad pairs -> art/Dream/CityDepthShape/stylized_ads/")

    # Pack Prologue Taxi 3x2 Atlas (1536x2048, cells 512x1024):
    # Campaign enum order: OPTICS(0)=(0,0), COOLANT(1)=(1,0), GASWORKS(2)=(2,0), DATA(3)=(0,1), FERRY(4)=(1,1), HEAVY(5)=(2,1)
    taxi_atlas = Image.new("RGBA", (1536, 2048), (0, 0, 0, 255))
    taxi_map = [
        (0, 0, 106, "0 OPTICS"),
        (1, 0, 107, "1 COOLANT"),
        (2, 0, 100, "2 GASWORKS"),
        (0, 1, 101, "3 DATA"),
        (1, 1, 104, "4 FERRY"),
        (2, 1, 102, "5 HEAVY (PORTRAIT)"),
    ]
    taxi_tiles: list[tuple[str, Image.Image]] = []
    for gx, gy, src_id, lbl in taxi_map:
        if src_id == 102:
            # Portrait fallback cell for vertical HEAVY if ever mapped
            alb, em = _stylize_campaign_artwork(512, 1024, 108)
        else:
            alb, em = _stylize_campaign_artwork(512, 1024, src_id)
        cell_im = _apply_taxi_alpha(alb, em)
        taxi_atlas.paste(cell_im, (gx * 512, gy * 1024))
        taxi_tiles.append((lbl, alb))
    with Image.open(ART_CH18 / "taxi_heavy_wide_stylized.png") as hw:
        taxi_tiles.append(("5 HEAVY WIDE (4:1)", hw.convert("RGB")))
    tx_path = ART_CH18 / "taxi_campaigns_stylized.png"
    taxi_atlas.save(tx_path)
    write_import_file(tx_path, "uid://c18taxicamp01", mipmaps=True, fix_alpha_border=False)
    _save_contact_sheet(taxi_tiles, 4, 380, 420, SCRATCH_DIR / "v9_taxi_campaigns_6_sheet.png")
    print("DONE 6 Prologue Taxi stylized campaigns -> taxi_campaigns_stylized.png + taxi_heavy_wide_stylized.png")

    # 3. Rooftop Diner Painted Signs Atlas (2048x2048)
    diner_atlas = Image.new("RGBA", (2048, 2048), (0, 0, 0, 0))
    diner_rects = [
        ("D0 ORBIT", 32, 32),
        ("D1 TODAY", 832, 32),
        ("D2 TAKEAWAY", 1376, 32),
        ("D3 LATE MENU", 32, 448),
        ("D4 TEA HOUSE", 32, 1248),
        ("D5 LAUNDRY", 32, 1536),
        ("D6 TRANSIT 14", 1088, 1248),
        ("D7 PIE/BREW", 1088, 1536),
        ("D8 MARQUEE", 32, 1824),
        ("D9 OPEN", 1632, 1536),
    ]
    diner_tiles: list[tuple[str, Image.Image]] = []
    for idx_d, (dlbl, dx, dy) in enumerate(diner_rects):
        dt = build_diner_tile(idx_d)
        paste_with_extrude(diner_atlas, dt, dx, dy, pad=8)
        diner_tiles.append((dlbl, dt))
    dn_path = ART_CH18 / "rooftop_diner_signs_atlas.png"
    diner_atlas.save(dn_path)
    write_import_file(dn_path, "uid://c18dinersign01", mipmaps=True, fix_alpha_border=True)
    _save_contact_sheet(diner_tiles, 4, 420, 380, SCRATCH_DIR / "v9_rooftop_diner_signs_sheet.png")
    print("DONE 8 Rooftop Diner signboards -> rooftop_diner_signs_atlas.png")

    # 4. 0-7 Rooftop Diner Saloon Indoor Wall Art & Menu Atlas (2048x2048 RGBA)
    saloon_atlas = Image.new("RGBA", (2048, 2048), (0, 0, 0, 0))
    saloon_rects = [
        ("S0 ORBIT DINER (2:1)", 32, 32),
        ("S1 LATE PLATE (1:1)", 1344, 32),
        ("S2 COFFEE BAR (1:1)", 32, 1376),
        ("S3 MIDNIGHT PRINT (4:5)", 32, 704),
        ("S4 NIGHT SHIFT PRINT (4:5)", 576, 704),
        ("S5 LAST TRAIN PRINT (4:5)", 1120, 704),
        ("S6 HOUSE PIE CARD (2:1)", 704, 1376),
        ("S7 NIGHT BREW CARD (2:1)", 704, 1664),
    ]
    saloon_tiles: list[tuple[str, Image.Image]] = []
    for idx_s, (slbl, sx, sy) in enumerate(saloon_rects):
        st = build_saloon_art_tile(idx_s)
        paste_with_extrude(saloon_atlas, st, sx, sy, pad=8)
        saloon_tiles.append((slbl, st))
    sa_path = ART_CH18 / "saloon_wall_art_atlas.png"
    saloon_atlas.save(sa_path)
    write_import_file(sa_path, "uid://c18saloonart01", mipmaps=True, fix_alpha_border=True)
    _save_contact_sheet(saloon_tiles, 4, 420, 420, SCRATCH_DIR / "v10_saloon_wall_art_sheet.png")
    print("DONE 8 Saloon wall art tiles -> saloon_wall_art_atlas.png")


if __name__ == "__main__":
    main()
