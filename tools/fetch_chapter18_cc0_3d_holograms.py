"""Fetch and cache 4 high-detail CC0-1.0 3D models for Chapter 1-8 giant volumetric holograms."""

from __future__ import annotations

import json
import urllib.request
from pathlib import Path

ROOT = Path(r"E:\GameProjects\FiveMinuteMore")
MODEL_CACHE = ROOT / ".runtime" / "sign_assets_v3" / "cc0_models"
MODEL_CACHE.mkdir(parents=True, exist_ok=True)

HEADERS = {"User-Agent": "FiveMinuteMore-CC0-AssetPipeline/1.0"}


def _download(url: str, dst: Path, min_bytes: int = 1024) -> Path:
    if dst.exists() and dst.stat().st_size >= min_bytes:
        print(f"CACHED {dst.name} ({dst.stat().st_size} bytes)")
        return dst
    dst.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=45) as resp:
        data = resp.read()
    if len(data) < min_bytes:
        raise RuntimeError(f"Downloaded file too small ({len(data)} B) from {url}")
    dst.write_bytes(data)
    print(f"DOWNLOADED {dst.name} ({len(data)} bytes) <- {url}")
    return dst


def _fetch_json(url: str) -> dict:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _fetch_polyhaven_clean_gltf(slug: str) -> Path:
    out_dir = MODEL_CACHE / slug
    clean_gltf = out_dir / f"{slug}_clean.gltf"
    bin_path = out_dir / f"{slug}.bin"
    if clean_gltf.exists() and bin_path.exists() and bin_path.stat().st_size > 10000:
        print(f"CACHED PolyHaven {slug} ({bin_path.stat().st_size} B bin)")
        return clean_gltf

    files = _fetch_json(f"https://api.polyhaven.com/files/{slug}")
    gltf_info = files["gltf"]["1k"]["gltf"]
    raw_gltf_path = out_dir / f"{slug}_1k.gltf"
    _download(gltf_info["url"], raw_gltf_path, min_bytes=512)

    # Locate the binary geometry buffer URL
    bin_url = None
    for key, meta in gltf_info.get("include", {}).items():
        if key.endswith(".bin"):
            bin_url = meta["url"]
            break
    if not bin_url:
        raise RuntimeError(f"No .bin found in PolyHaven glTF manifest for {slug}")
    _download(bin_url, bin_path, min_bytes=10000)

    # Strip external PBR image/sampler/texture refs so Blender imports pure high-res geometry cleanly
    gltf_doc = json.loads(raw_gltf_path.read_text(encoding="utf-8"))
    for buf in gltf_doc.get("buffers", []):
        buf["uri"] = f"{slug}.bin"
    gltf_doc.pop("images", None)
    gltf_doc.pop("textures", None)
    gltf_doc.pop("samplers", None)
    for mat in gltf_doc.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        pbr.pop("baseColorTexture", None)
        pbr.pop("metallicRoughnessTexture", None)
        mat.pop("normalTexture", None)
        mat.pop("occlusionTexture", None)
    clean_gltf.write_text(json.dumps(gltf_doc, indent=2), encoding="utf-8")
    print(f"PREPARED clean PolyHaven glTF: {clean_gltf}")
    return clean_gltf


def main() -> None:
    # 1. H01 Koi base: Khronos BarramundiFish.glb (Microsoft, CC0-1.0)
    _download(
        "https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/BarramundiFish/glTF-Binary/BarramundiFish.glb",
        MODEL_CACHE / "BarramundiFish.glb",
        min_bytes=100000,
    )

    # 2. H02 Sky Whale base: Poly Haven bronze_whale_statue (CC0-1.0)
    _fetch_polyhaven_clean_gltf("bronze_whale_statue")

    # 3. H03 Cyber Oracle / Gothic Shrine Statue base: Poly Haven gothic_statue (CC0-1.0)
    _fetch_polyhaven_clean_gltf("gothic_statue")

    # 4. H04 Classical Cyber Venus base: Poly Haven marble_bust_01 (CC0-1.0)
    _fetch_polyhaven_clean_gltf("marble_bust_01")

    print("ALL 4 CC0-1.0 3D HOLOGRAM BASES READY.")


if __name__ == "__main__":
    main()
