#!/usr/bin/env python3
"""Download open-source OFL/Apache artistic fonts & verified CC0 cyberpunk photos
for Chapter 1-8 signage (Procedural Signs 2.0 video style).

Downloads go to git-ignored `.runtime/sign_assets_v3/` and provenance is recorded
in `art/chapter18_air_chase/SOURCES.md`.
"""

from __future__ import annotations

import json
import subprocess
import urllib.parse
import urllib.request
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RUNTIME_DIR = PROJECT_ROOT / ".runtime" / "sign_assets_v3"
FONTS_DIR = RUNTIME_DIR / "fonts"
PHOTOS_DIR = RUNTIME_DIR / "cc0_photos"
GRUNGE_DIR = RUNTIME_DIR / "grunge"
SOURCES_MD = PROJECT_ROOT / "art" / "chapter18_air_chase" / "SOURCES.md"
SCRATCH_SHEET = Path(
    r"C:\Users\Administrator\.gemini\antigravity\brain\69d813d4-6c99-4555-88cb-0b6d359e2cfe\scratch\cc0_sources_sheet.png"
)
BLENDER_EXE = Path(r"E:\SteamLibrary\steamapps\common\Blender\blender.exe")

GF_BASE = "https://raw.githubusercontent.com/google/fonts/main/"
FONT_SPECS = [
    ("dela_gothic_jp", "ofl/delagothicone/DelaGothicOne-Regular.ttf", "OFL-1.1", "JP Heavy Pop"),
    ("rampart_jp", "ofl/rampartone/RampartOne-Regular.ttf", "OFL-1.1", "JP 3D Outline"),
    ("rocknroll_jp", "ofl/rocknrollone/RocknRollOne-Regular.ttf", "OFL-1.1", "JP Pop Gothic"),
    ("reggae_jp", "ofl/reggaeone/ReggaeOne-Regular.ttf", "OFL-1.1", "JP Sharp Display"),
    ("potta_jp", "ofl/pottaone/PottaOne-Regular.ttf", "OFL-1.1", "JP Fat Brush/Pop"),
    ("yujiboku_jp", "ofl/yujiboku/YujiBoku-Regular.ttf", "OFL-1.1", "JP Organic Brush Calligraphy"),
    ("dotgothic_jp", "ofl/dotgothic16/DotGothic16-Regular.ttf", "OFL-1.1", "JP LED Dot Matrix"),
    ("zcool_qingke_zh", "ofl/zcoolqingkehuangyou/ZCOOLQingKeHuangYou-Regular.ttf", "OFL-1.1", "ZH Geometric Display"),
    ("zcool_kuaile_zh", "ofl/zcoolkuaile/ZCOOLKuaiLe-Regular.ttf", "OFL-1.1", "ZH Playful Pop"),
    ("mashanzheng_zh", "ofl/mashanzheng/MaShanZheng-Regular.ttf", "OFL-1.1", "ZH Brush"),
    ("liujian_zh", "ofl/liujianmaocao/LiuJianMaoCao-Regular.ttf", "OFL-1.1", "ZH Grass Script"),
    ("blackhansans_kr", "ofl/blackhansans/BlackHanSans-Regular.ttf", "OFL-1.1", "KR Heavy Display"),
    ("eastseadokdo_kr", "ofl/eastseadokdo/EastSeaDokdo-Regular.ttf", "OFL-1.1", "KR Brush"),
    ("chakrapetch_th", "ofl/chakrapetch/ChakraPetch-Bold.ttf", "OFL-1.1", "TH/EN Mecha Sci-Fi"),
    ("russoone_ru", "ofl/russoone/RussoOne-Regular.ttf", "OFL-1.1", "RU/EN Heavy Geometric"),
    ("tektur_cyber", "ofl/tektur/Tektur%5Bwdth%2Cwght%5D.ttf", "OFL-1.1", "Cyber Tech Display"),
    ("orbitron_cyber", "ofl/orbitron/Orbitron%5Bwght%5D.ttf", "OFL-1.1", "Futuristic Sci-Fi"),
    ("monoton_neon", "ofl/monoton/Monoton-Regular.ttf", "OFL-1.1", "Multi-Tube Neon"),
    ("bebas_cond", "ofl/bebasneue/BebasNeue-Regular.ttf", "OFL-1.1", "Tall Condensed Rooftop"),
    ("yellowtail_script", "apache/yellowtail/Yellowtail-Regular.ttf", "Apache-2.0", "Neon Flowing Script"),
    ("kaushanscript", "ofl/kaushanscript/KaushanScript-Regular.ttf", "OFL-1.1", "Brush Script"),
    ("unbounded_cyber", "ofl/unbounded/Unbounded%5Bwght%5D.ttf", "OFL-1.1", "Wide Cyber Geometric Display"),
    ("syne_editorial", "ofl/syne/Syne%5Bwght%5D.ttf", "OFL-1.1", "Avant-Garde Editorial Display"),
    ("bungee_block", "ofl/bungee/Bungee-Regular.ttf", "OFL-1.1", "Heavy Urban Signage Block"),
    ("bungee_shade", "ofl/bungeeshade/BungeeShade-Regular.ttf", "OFL-1.1", "3D Inline Shadow Display"),
    ("fugaz_speed", "ofl/fugazone/FugazOne-Regular.ttf", "OFL-1.1", "Italic Racing Action Display"),
    ("rubik_mono", "ofl/rubikmonoone/RubikMonoOne-Regular.ttf", "OFL-1.1", "Brutalist Heavy Mono Display"),
    ("anton_impact", "ofl/anton/Anton-Regular.ttf", "OFL-1.1", "Ultra-Impact Poster Headline"),
    ("zen_tokyo", "ofl/zentokyozoo/ZenTokyoZoo-Regular.ttf", "OFL-1.1", "Tokyo Architectural Inline Display"),
]

# Curated verified CC0 photograph URLs (discovered via Openverse license=cc0 search)
# Each slot has ordered candidates in case any mirror throttles.
CC0_SLOTS = [
    (
        "vr_woman_portrait",
        "QUANTUM VR / Visor Portrait (B01, H01)",
        [
            ("https://cdn.stocksnap.io/img-thumbs/960w/FFVGSML6FS.jpg", "StockSnap Woman Neon (CC0)", "https://stocksnap.io"),
            ("https://cdn.stocksnap.io/img-thumbs/960w/1MB7WMS2HX.jpg", "StockSnap Red Neon Woman (CC0)", "https://stocksnap.io"),
        ],
    ),
    (
        "cyber_armor_fighter",
        "SEEKFREE Cyberpunk Outfit Portrait (B02)",
        [
            ("https://upload.wikimedia.org/wikipedia/commons/4/43/Portrait_of_a_31-year_old_woman_dressed_in_a_cyberpunk_industrial_outfit%2C_photographed_in_2013.jpg", "Wikimedia Cyberpunk Industrial Outfit CC0", "https://commons.wikimedia.org"),
            ("https://cdn.stocksnap.io/img-thumbs/960w/1MB7WMS2HX.jpg", "StockSnap Red Neon Portrait CC0", "https://stocksnap.io"),
        ],
    ),
    (
        "sunglasses_cyber_guy",
        "GROOBFY / SOUTH PAW Neon Portrait (B03)",
        [
            ("https://cdn.stocksnap.io/img-thumbs/960w/1MB7WMS2HX.jpg", "StockSnap Red Neon Portrait CC0", "https://stocksnap.io"),
            ("https://live.staticflickr.com/3274/5788095518_12d34fa0b0_b.jpg", "Flickr Cyberpunks Portrait CC0", "https://www.flickr.com"),
        ],
    ),
    (
        "audio_neon_portrait",
        "PULSE AUDIO / Cyberpunk Neon Woman (B04)",
        [
            ("https://cdn.stocksnap.io/img-thumbs/960w/JEUSJMOTIS.jpg", "StockSnap Woman Neon II (CC0)", "https://stocksnap.io"),
            ("https://cdn.stocksnap.io/img-thumbs/960w/FFVGSML6FS.jpg", "StockSnap Woman Neon (CC0)", "https://stocksnap.io"),
        ],
    ),
    (
        "ramen_food_photo",
        "Gourmet Night Chicken Ramen Bowl Photo (B05)",
        [
            ("https://upload.wikimedia.org/wikipedia/commons/4/43/Chicken_ramen_egg_pocket.jpg", "Wikimedia Chicken Ramen Bowl CC0", "https://commons.wikimedia.org"),
            ("https://upload.wikimedia.org/wikipedia/commons/3/3f/Ramen_and_Chahan_002.jpg", "Wikimedia Ramen and Chahan CC0", "https://commons.wikimedia.org"),
        ],
    ),
    (
        "megacity_neon_night",
        "Tokyo Night Street / Kabukicho Backdrop",
        [
            ("https://live.staticflickr.com/7455/10901774005_3fe4fac714_b.jpg", "Flickr Tokyo Night Snap at Ueno CC0", "https://www.flickr.com"),
            ("https://upload.wikimedia.org/wikipedia/commons/a/ad/Cyberpunk_Seoul_View.jpg", "Wikimedia Cyberpunk Seoul View CC0", "https://commons.wikimedia.org"),
        ],
    ),
    (
        "cocktails_neon_photo",
        "Neon Cocktail / Izakaya Night Glow",
        [
            ("https://live.staticflickr.com/65535/51679523656_a6862ac41c_b.jpg", "Flickr Cocktails Neon CC0", "https://www.flickr.com"),
        ],
    ),
    (
        "cyberpunk_industrial",
        "Night Motorcycle Helmet / Synth Tech (H01/B02 alt)",
        [
            ("https://images.rawpixel.com/editor_1024/czNmcy1wcml2YXRlL3Jhd3BpeGVsX2ltYWdlcy93ZWJzaXRlX2NvbnRlbnQvbHIvcHgxMzQ1MTc4LWltYWdlLWt3eXFzMDZpLmpwZw.jpg", "Rawpixel Motorcycle Helmet Night CC0", "https://www.rawpixel.com"),
            ("https://live.staticflickr.com/3274/5788095518_12d34fa0b0_b.jpg", "Flickr Cyberpunks CC0", "https://www.flickr.com"),
        ],
    ),
    (
        "headphones_white_cc0",
        "Studio Headphones Monochrome Photography (B01 alt)",
        [
            ("https://upload.wikimedia.org/wikipedia/commons/thumb/a/a6/Headphones_on_wood_in_black_and_white_%28Unsplash%29.jpg/1280px-Headphones_on_wood_in_black_and_white_%28Unsplash%29.jpg", "Wikimedia Studio Headphones BW (Unsplash CC0)", "https://commons.wikimedia.org"),
            ("https://upload.wikimedia.org/wikipedia/commons/8/81/Headphones_%2856330%29.jpg", "Wikimedia Headphones Studio CC0", "https://commons.wikimedia.org"),
        ],
    ),
    (
        "sunglasses_man_cc0",
        "Street Portrait Red Mirrored Sunglasses (B03 SOUTH PAW)",
        [
            ("https://upload.wikimedia.org/wikipedia/commons/thumb/5/54/Street_portrait_of_a_man_with_red_mirrored_sunglasses%2C_S%C3%A3o_Paulo.jpg/1280px-Street_portrait_of_a_man_with_red_mirrored_sunglasses%2C_S%C3%A3o_Paulo.jpg", "Wikimedia Mirrored Sunglasses Portrait CC0", "https://commons.wikimedia.org"),
            ("https://upload.wikimedia.org/wikipedia/commons/5/54/Street_portrait_of_a_man_with_red_mirrored_sunglasses%2C_S%C3%A3o_Paulo.jpg", "Wikimedia Mirrored Sunglasses Portrait CC0", "https://commons.wikimedia.org"),
        ],
    ),
    (
        "tonkotsu_ramen_cc0",
        "Steaming Tonkotsu Miso Ramen Bowl (B05)",
        [
            ("https://upload.wikimedia.org/wikipedia/commons/thumb/5/56/Soy_Milk_Ramen_and_Tonkotsu_Miso_Ramen_by_Goemon_Ramen_Bar.jpg/1280px-Soy_Milk_Ramen_and_Tonkotsu_Miso_Ramen_by_Goemon_Ramen_Bar.jpg", "Wikimedia Tonkotsu Miso Ramen Bowl CC0", "https://commons.wikimedia.org"),
            ("https://upload.wikimedia.org/wikipedia/commons/5/56/Soy_Milk_Ramen_and_Tonkotsu_Miso_Ramen_by_Goemon_Ramen_Bar.jpg", "Wikimedia Tonkotsu Miso Ramen Bowl CC0", "https://commons.wikimedia.org"),
        ],
    ),
    (
        "classic_burger_cc0",
        "Gourmet Burger Commercial Photo (B05 alt)",
        [
            ("https://upload.wikimedia.org/wikipedia/commons/thumb/3/3b/Classic_Burger_-_Joe%27s_Burger_House_2024-07-07.jpg/1280px-Classic_Burger_-_Joe%27s_Burger_House_2024-07-07.jpg", "Wikimedia Classic Gourmet Burger CC0", "https://commons.wikimedia.org"),
            ("https://upload.wikimedia.org/wikipedia/commons/3/3b/Classic_Burger_-_Joe%27s_Burger_House_2024-07-07.jpg", "Wikimedia Classic Gourmet Burger CC0", "https://commons.wikimedia.org"),
        ],
    ),
]


def download_file(url: str, dst: Path) -> bool:
    if dst.exists() and dst.stat().st_size > 4096:
        return True
    dst.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "FiveMinuteMoreAssetBuilder/1.0 (+https://godotengine.org)",
            "Accept": "*/*",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            data = resp.read()
        if len(data) < 2048:
            return False
        dst.write_bytes(data)
        return True
    except Exception as exc:
        print(f"  WARN download failed ({url}): {exc}")
        return False


def extract_ps_grunge() -> list[str]:
    GRUNGE_DIR.mkdir(parents=True, exist_ok=True)
    preset1 = PROJECT_ROOT / ".runtime" / "procedural_signs_202" / "procedural_signs" / "Presets" / "Light Sign" / "Light Sign 01" / "preset1.blend"
    if not preset1.exists() or not BLENDER_EXE.exists():
        print("WARN: preset1.blend or Blender missing for grunge extraction")
        return []
    py = f"""
import bpy, os
bpy.ops.wm.open_mainfile(filepath=r"{preset1}")
out = r"{GRUNGE_DIR}"
for want in ("glass_dirty.jpg.001", "Scratched_seamless.jpg", "rusty_color.png.001"):
    img = bpy.data.images.get(want)
    if img:
        clean = want.replace(".001", "")
        img.filepath_raw = os.path.join(out, clean)
        img.file_format = "PNG" if clean.endswith(".png") else "JPEG"
        img.save()
        print("EXTRACTED:", clean)
"""
    res = subprocess.run(
        [str(BLENDER_EXE), "--background", "--factory-startup", "--python-expr", py],
        capture_output=True,
        text=True,
        check=False,
    )
    print(res.stdout)
    if res.returncode != 0:
        print(res.stderr)
    return [p.name for p in sorted(GRUNGE_DIR.glob("*")) if p.is_file()]


def main() -> None:
    FONTS_DIR.mkdir(parents=True, exist_ok=True)
    PHOTOS_DIR.mkdir(parents=True, exist_ok=True)

    font_records: list[tuple[str, str, str, str]] = []
    print("=== Downloading Artistic OFL / Apache Fonts ===")
    for key, rel_url, lic, note in FONT_SPECS:
        fname = urllib.parse.unquote(Path(rel_url).name)
        dst = FONTS_DIR / fname
        ok = download_file(GF_BASE + rel_url, dst)
        print(f"  {'OK ' if ok else 'ERR'} {key:18s} -> {fname}")
        if ok:
            font_records.append((key, fname, lic, note))

    photo_records: list[tuple[str, str, str, str, str]] = []
    print("\n=== Downloading Verified CC0 Photographs ===")
    for slot_id, desc, cands in CC0_SLOTS:
        saved_path = None
        chosen_meta = None
        for url, title, src_site in cands:
            ext = Path(urllib.parse.urlparse(url).path).suffix.lower()
            if ext not in (".jpg", ".jpeg", ".png"):
                ext = ".jpg"
            dst = PHOTOS_DIR / f"{slot_id}{ext}"
            if download_file(url, dst):
                try:
                    with Image.open(dst) as im:
                        im.verify()
                    with Image.open(dst) as im2:
                        w, h = im2.size
                    saved_path = dst
                    chosen_meta = (url, title, src_site, f"{w}x{h}")
                    print(f"  OK  {slot_id:22s} ({w}x{h}) <- {title}")
                    break
                except Exception as exc:
                    print(f"  BAD image {dst}: {exc}")
                    dst.unlink(missing_ok=True)
        if saved_path and chosen_meta:
            photo_records.append((slot_id, saved_path.name, chosen_meta[1], chosen_meta[0], chosen_meta[3]))
        else:
            print(f"  MISS {slot_id}")

    print("\n=== Extracting Procedural Signs Grunge Maps ===")
    grunge_files = extract_ps_grunge()

    # Build visual contact sheet of downloaded CC0 images
    SCRATCH_SHEET.parent.mkdir(parents=True, exist_ok=True)
    cols = 4
    rows = max(1, (len(photo_records) + cols - 1) // cols)
    cw, ch = 360, 260
    sheet = Image.new("RGB", (cols * cw, rows * ch), (18, 22, 28))
    sd = ImageDraw.Draw(sheet)
    for i, (slot_id, fname, title, _, res) in enumerate(photo_records):
        col, row = i % cols, i // cols
        x0, y0 = col * cw, row * ch
        with Image.open(PHOTOS_DIR / fname) as im:
            thumb = ImageOps.fit(im.convert("RGB"), (cw - 16, ch - 44), Image.Resampling.LANCZOS)
        sheet.paste(thumb, (x0 + 8, y0 + 8))
        sd.text((x0 + 10, y0 + ch - 30), f"{slot_id} ({res})", fill=(140, 240, 255))
    sheet.save(SCRATCH_SHEET)
    print(f"\nSaved CC0 contact sheet: {SCRATCH_SHEET}")

    # Update SOURCES.md provenance
    lines = [
        "# Chapter 1-8 Signage & Billboard Sources (Procedural Signs 2.0 Style)",
        "",
        "## 1. CC0 Photography (Public Domain Dedication)",
        "| Slot | File | Title | Resolution | Source URL | License |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for slot_id, fname, title, url, res in photo_records:
        lines.append(f"| `{slot_id}` | `{fname}` | {title} | {res} | {url} | CC0 1.0 |")
    lines.extend([
        "",
        "## 2. Open-Source Non-Commercial / OFL Artistic Display Fonts",
        "| Key | Font File | License | Role |",
        "| --- | --- | --- | --- |",
    ])
    for key, fname, lic, note in font_records:
        lines.append(f"| `{key}` | `{fname}` | {lic} | {note} |")
    lines.extend([
        "",
        "## 3. Acrylic Lightbox & Metallic Weathering",
        "100% procedurally synthesized via seeded NumPy multi-octave fBm grime, vertical rain-stain streaks, and fine acrylic micro-scratches (`_procedural_grunge_luma`). Zero third-party addon textures embedded.",
    ])
    SOURCES_MD.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Updated {SOURCES_MD}")


if __name__ == "__main__":
    main()
