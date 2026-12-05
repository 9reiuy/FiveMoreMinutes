"""Generate game-ready stylized 3D signage GLBs matching Procedural Signs 2.0 video.

Run via Blender 5.2+:
  blender --background --factory-startup --python tools/build_chapter18_procedural_signs_blender.py

Reads source node groups & preset curve geometry from:
  E:/GameProjects/FiveMinuteMore/.runtime/procedural_signs_202/procedural_signs/
Reads open-source OFL/Apache artistic fonts from:
  E:/GameProjects/FiveMinuteMore/.runtime/sign_assets_v3/fonts/
Outputs:
  E:/GameProjects/FiveMinuteMore/art/chapter18_air_chase/models/*.glb
  E:/GameProjects/FiveMinuteMore/art/chapter18_air_chase/models/signs_manifest.json
"""

from __future__ import annotations

import json
import math
import os
from pathlib import Path
from typing import Any

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

PS_ROOT = Path(
    r"E:\GameProjects\FiveMinuteMore\.runtime\procedural_signs_202\procedural_signs"
)
V3_FONTS = Path(
    r"E:\GameProjects\FiveMinuteMore\.runtime\sign_assets_v3\fonts"
)
OUT_DIR = Path(
    r"E:\GameProjects\FiveMinuteMore\art\chapter18_air_chase\models"
)

FONTS = {
    "dela_jp": str(V3_FONTS / "DelaGothicOne-Regular.ttf"),
    "rampart_jp": str(V3_FONTS / "RampartOne-Regular.ttf"),
    "rocknroll_jp": str(V3_FONTS / "RocknRollOne-Regular.ttf"),
    "reggae_jp": str(V3_FONTS / "ReggaeOne-Regular.ttf"),
    "potta_jp": str(V3_FONTS / "PottaOne-Regular.ttf"),
    "yujiboku_jp": str(V3_FONTS / "YujiBoku-Regular.ttf"),
    "dotgothic_jp": str(V3_FONTS / "DotGothic16-Regular.ttf"),
    "zcool_qingke": str(V3_FONTS / "ZCOOLQingKeHuangYou-Regular.ttf"),
    "zcool_kuaile": str(V3_FONTS / "ZCOOLKuaiLe-Regular.ttf"),
    "mashan_zh": str(V3_FONTS / "MaShanZheng-Regular.ttf"),
    "blackhan_kr": str(V3_FONTS / "BlackHanSans-Regular.ttf"),
    "dokdo_kr": str(V3_FONTS / "EastSeaDokdo-Regular.ttf"),
    "chakra_th": str(V3_FONTS / "ChakraPetch-Bold.ttf"),
    "kanit_th": str(V3_FONTS / "Kanit-Bold.ttf"),
    "russo_ru": str(V3_FONTS / "RussoOne-Regular.ttf"),
    "tektur": str(V3_FONTS / "Tektur[wdth,wght].ttf"),
    "orbitron": str(V3_FONTS / "Orbitron[wght].ttf"),
    "monoton": str(V3_FONTS / "Monoton-Regular.ttf"),
    "bebas": str(V3_FONTS / "BebasNeue-Regular.ttf"),
    "yellowtail": str(V3_FONTS / "Yellowtail-Regular.ttf"),
    "kaushan": str(V3_FONTS / "KaushanScript-Regular.ttf"),
    "tsunagi": r"C:\Windows\Fonts\TsunagiGothic-Black.ttf",
    "ebihara": r"C:\Windows\Fonts\EbiharaNoKuseji.ttf",
    "source_serif": r"C:\Windows\Fonts\Source Han Serif SC Heavy (TrueType).ttf",
    "msjhbd": r"C:\Windows\Fonts\msjhbd.ttc",
}


# ---------------------------------------------------------------------------
# Helpers: Blender scene / modifier / material / curve construction
# ---------------------------------------------------------------------------

def set_mod_in(mod: bpy.types.Modifier, identifier: str, value: Any) -> None:
    props = getattr(mod, "properties", None)
    inputs = getattr(props, "inputs", None) if props else None
    if inputs and hasattr(inputs, identifier):
        sock = getattr(inputs, identifier)
        if hasattr(sock, "value"):
            sock.value = value
            return
    mod[identifier] = value


def load_font_once(font_key: str) -> bpy.types.VectorFont:
    fpath = FONTS[font_key]
    for f in bpy.data.fonts:
        if os.path.normcase(bpy.path.abspath(f.filepath)) == os.path.normcase(fpath):
            return f
    return bpy.data.fonts.load(fpath)


def optimize_ps_neon_nodetrees(
    tube_circle_res: int = 6,
    wire_circle_res: int = 4,
    grip_circle_res: int = 4,
    resample_scale: float = 2.4,
) -> None:
    """Dial down GeoNode curve/circle subdivisions for game-ready polycounts."""
    for g in bpy.data.node_groups:
        gn = g.name.lower()
        for n in g.nodes:
            if n.type == "CURVE_PRIMITIVE_CIRCLE":
                if "grip" in gn:
                    n.inputs["Resolution"].default_value = grip_circle_res
                elif "neon" in gn or "curve" in gn or "solidify" in gn:
                    n.inputs["Resolution"].default_value = tube_circle_res
                else:
                    n.inputs["Resolution"].default_value = wire_circle_res
            elif n.type == "RESAMPLE_CURVE":
                mode_sock = n.inputs.get("Mode")
                if mode_sock and mode_sock.default_value == "Length":
                    cur = n.inputs["Length"].default_value
                    if "grip" in gn:
                        n.inputs["Length"].default_value = max(cur * 2.8, 0.55)
                    elif "round" in gn:
                        n.inputs["Length"].default_value = max(cur * 2.4, 0.045)
                    else:
                        n.inputs["Length"].default_value = max(cur * resample_scale, 0.055)
                elif "generate back" in gn or "support" in gn:
                    cnt = n.inputs.get("Count")
                    if cnt and cnt.default_value > 4:
                        cnt.default_value = 4
            elif n.type == "SET_SPLINE_RESOLUTION":
                n.inputs["Resolution"].default_value = 4


def create_poly_spline_xy(
    curve_data: bpy.types.Curve,
    points_2d: list[tuple[float, float]],
    closed: bool = True,
    smooth_bevel: bool = False,
) -> None:
    pts = list(points_2d)
    if closed and not smooth_bevel and len(pts) >= 3:
        x0, y0 = pts[-1]
        x1, y1 = pts[0]
        pts.append((x0 + (x1 - x0) * 0.94, y0 + (y1 - y0) * 0.94))
    if smooth_bevel:
        sp = curve_data.splines.new("NURBS")
        sp.points.add(len(pts) - 1)
        for i, (x, y) in enumerate(pts):
            sp.points[i].co = (x, y, 0.0, 1.0)
        sp.use_cyclic_u = closed
        sp.use_endpoint_u = not closed
        sp.resolution_u = 4
    else:
        sp = curve_data.splines.new("POLY")
        sp.points.add(len(pts) - 1)
        for i, (x, y) in enumerate(pts):
            sp.points[i].co = (x, y, 0.0, 1.0)
        sp.use_cyclic_u = False


def make_curve_object_with_ps_modifier(
    name: str,
    node_group_template: str,
    splines_2d: list[tuple[list[tuple[float, float]], bool, bool]],
    resolution_u: int = 3,
) -> bpy.types.Object:
    cdata = bpy.data.curves.new(name + "_curve", "CURVE")
    cdata.dimensions = "3D"
    cdata.resolution_u = resolution_u
    for pts, closed, smooth in splines_2d:
        create_poly_spline_xy(cdata, pts, closed=closed, smooth_bevel=smooth)
    obj = bpy.data.objects.new(name, cdata)
    bpy.context.collection.objects.link(obj)
    mod = obj.modifiers.new("Procedural Sign", "NODES")
    mod.node_group = bpy.data.node_groups[node_group_template].copy()
    return obj


def append_preset_curves_with_ps_modifier(
    name: str,
    preset_rel_path: str,
    curve_data_names: list[str],
    node_group_template: str,
    target_w: float,
    target_h: float,
    offset_xz: tuple[float, float] = (0.0, 0.0),
) -> list[bpy.types.Object]:
    """Append real spline artwork from Procedural Signs Presets and wrap in Neon_Curve."""
    blend_path = PS_ROOT / preset_rel_path
    with bpy.data.libraries.load(str(blend_path), link=False) as (data_from, data_to):
        data_to.objects = [o for o in curve_data_names if o in data_from.objects]

    loaded_objs = []
    for o in data_to.objects:
        if o is None or o.type != "CURVE":
            continue
        bpy.context.collection.objects.link(o)
        o.modifiers.clear()
        # Reset object rot/loc so curves stay in local XY ready for Neon_Curve + upright rot
        o.location = (0.0, 0.0, 0.0)
        o.rotation_euler = (0.0, 0.0, 0.0)
        o.scale = (1.0, 1.0, 1.0)
        # Convert cyclic splines to open gap splines so _trim_curve preserves closed rings
        for sp in o.data.splines:
            if sp.type == "BEZIER" and sp.use_cyclic_u and len(sp.bezier_points) >= 3:
                sp.use_cyclic_u = False
            elif sp.type == "POLY" and sp.use_cyclic_u and len(sp.points) >= 3:
                sp.use_cyclic_u = False
        o.data.resolution_u = 3
        loaded_objs.append(o)

    if not loaded_objs:
        return []

    # Measure combined XY bounding box of raw preset splines
    pts_all = [o.matrix_world @ Vector(c) for o in loaded_objs for c in o.bound_box]
    min_x, max_x = min(p.x for p in pts_all), max(p.x for p in pts_all)
    min_y, max_y = min(p.y for p in pts_all), max(p.y for p in pts_all)
    cx, cy = 0.5 * (min_x + max_x), 0.5 * (min_y + max_y)
    span_x = max(0.01, max_x - min_x)
    span_y = max(0.01, max_y - min_y)
    s = min(target_w / span_x, target_h / span_y)

    # Bake centered/scaled XY coordinates directly into spline points BEFORE modifier
    for idx, o in enumerate(loaded_objs):
        for sp in o.data.splines:
            if sp.type == "BEZIER":
                for bp in sp.bezier_points:
                    for attr in ("co", "handle_left", "handle_right"):
                        v = getattr(bp, attr)
                        setattr(bp, attr, Vector(((v.x - cx) * s + offset_xz[0], (v.y - cy) * s + offset_xz[1], 0.0)))
            else:
                for pt in sp.points:
                    vx, vy = pt.co.x, pt.co.y
                    pt.co = ((vx - cx) * s + offset_xz[0], (vy - cy) * s + offset_xz[1], 0.0, 1.0)
        mod = o.modifiers.new("Procedural Sign", "NODES")
        mod.node_group = bpy.data.node_groups[node_group_template].copy()
        set_mod_in(mod, "Input_5", 0.016)
        set_mod_in(mod, "Input_76", False)
        set_mod_in(mod, "Input_53", False)
        set_mod_in(mod, "Input_107", False)
        set_mod_in(mod, "Input_40", 0.04)
        o.name = f"{name}_p{idx}"
    return loaded_objs


def make_text_object_with_ps_modifier(
    name: str,
    base_template_obj_name: str,
    text: str,
    font_key: str,
    text_scale: float = 0.72,
    char_spacing: float = 1.05,
    line_spacing: float = 0.92,
) -> bpy.types.Object:
    src = bpy.data.objects[base_template_obj_name]
    obj = src.copy()
    obj.data = src.data.copy()
    obj.name = name
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.collection.objects.link(obj)

    mod = obj.modifiers["Procedural Sign"]
    mod.node_group = mod.node_group.copy()

    font = load_font_once(font_key)
    font_node = mod.node_group.nodes.get("Font")
    if font_node and "Font" in font_node.inputs:
        font_node.inputs["Font"].default_value = font

    if mod.node_group.name.startswith("Neon_Text"):
        set_mod_in(mod, "Input_2", text)
        set_mod_in(mod, "Input_86", text_scale)
        set_mod_in(mod, "Input_8", char_spacing)
        set_mod_in(mod, "Input_112", line_spacing)
    else:
        set_mod_in(mod, "Input_3", text)
        set_mod_in(mod, "Input_11", text_scale)
        set_mod_in(mod, "Input_4", char_spacing)
        set_mod_in(mod, "Input_45", line_spacing)
    return obj


def realize_to_mesh_object(
    obj: bpy.types.Object,
    target_name: str,
    rotate_to_upright: bool = False,
) -> bpy.types.Object:
    obj.update_tag()
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(deps)
    me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=deps)
    mobj = bpy.data.objects.new(target_name, me)
    mobj.matrix_world = obj.matrix_world.copy()
    bpy.context.collection.objects.link(mobj)
    bpy.data.objects.remove(obj, do_unlink=True)

    if rotate_to_upright:
        bpy.ops.object.select_all(action="DESELECT")
        mobj.select_set(True)
        bpy.context.view_layer.objects.active = mobj
        mobj.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return mobj


def get_or_create_mat(
    name: str,
    base_color: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.5,
    emit_strength: float = 0.0,
    use_vcol_emit: bool = False,
    use_vcol_base: bool = False,
) -> bpy.types.Material:
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = base_color
            bsdf.inputs["Metallic"].default_value = metallic
            bsdf.inputs["Roughness"].default_value = roughness
            vnode = None
            if use_vcol_emit or use_vcol_base:
                vnode = nt.nodes.new("ShaderNodeVertexColor")
                vnode.layer_name = "Col"
                nt.links.new(vnode.outputs["Alpha"], bsdf.inputs["Alpha"])
            if use_vcol_base and vnode:
                nt.links.new(vnode.outputs["Color"], bsdf.inputs["Base Color"])
            if emit_strength > 0.0 and "Emission Color" in bsdf.inputs:
                if use_vcol_emit and vnode:
                    nt.links.new(vnode.outputs["Color"], bsdf.inputs["Emission Color"])
                else:
                    bsdf.inputs["Emission Color"].default_value = base_color
                bsdf.inputs["Emission Strength"].default_value = emit_strength
    return mat


def classify_neon_material(mat_name: str) -> str:
    m = (mat_name or "").lower()
    if "bulb_emission" in m or "bulb_glass_on" in m or "led_0" in m or "lp_ledon" in m:
        return "bulb_emissive"
    if "neon" in m or "plastic_emissive" in m:
        return "neon_tube"
    if "wire" in m or "grip" in m or "bulb_base" in m or "painted" in m:
        return "wire_dark"
    return "frame_metal"


def bake_vertex_colors_and_remap_materials(
    mesh_obj: bpy.types.Object,
    role_rules: list[tuple[str, tuple[float, float, float], float]],
    target_tris: int = 3800,
    is_channel_sign: bool = False,
    center_xz_to_origin: bool = False,
    dead_u_ranges: list[tuple[float, float, float]] | None = None,
) -> dict[str, int]:
    """Remap PS materials onto clean buckets & bake RGBA into Col.

    `dead_u_ranges` encodes [(u_min, u_max, anim_override), ...] across normalized X
    so individual rooftop neon letters can be dead glass (0.02) or sputtering (0.65).
    """
    me = mesh_obj.data
    if center_xz_to_origin and len(me.vertices) > 0:
        xs = [v.co.x for v in me.vertices]
        zs = [v.co.z for v in me.vertices]
        cx = 0.5 * (min(xs) + max(xs))
        cz = 0.5 * (min(zs) + max(zs))
        for v in me.vertices:
            v.co.x -= cx
            v.co.z -= cz
        me.update()

    orig_mats = [m.name if m else "" for m in me.materials]

    vcol_name = "Col"
    vcol = me.color_attributes.get(vcol_name)
    if vcol is None:
        vcol = me.color_attributes.new(name=vcol_name, type="BYTE_COLOR", domain="CORNER")
    me.color_attributes.active_color = vcol
    me.color_attributes.render_color_index = list(me.color_attributes).index(vcol)

    xs = [v.co.x for v in me.vertices] or [0.0]
    zs = [v.co.z for v in me.vertices] or [0.0]
    min_x, max_x = min(xs), max(xs)
    min_z, max_z = min(zs), max(zs)
    span_x = max(max_x - min_x, 0.001)
    span_z = max(max_z - min_z, 0.001)

    bucket_names = (
        ["channel_front", "frame_metal", "wire_dark"]
        if is_channel_sign
        else ["neon_tube", "frame_metal", "wire_dark", "bulb_emissive"]
    )
    bucket_mats = {
        "neon_tube": get_or_create_mat("neon_tube", (1, 1, 1, 1), 0.0, 0.15, emit_strength=1.5, use_vcol_emit=True, use_vcol_base=True),
        "channel_front": get_or_create_mat("channel_front", (1, 1, 1, 1), 0.05, 0.25, emit_strength=1.4, use_vcol_emit=True, use_vcol_base=True),
        "frame_metal": get_or_create_mat("frame_metal", (0.10, 0.11, 0.13, 1.0), 0.78, 0.42, emit_strength=0.0, use_vcol_base=True),
        "wire_dark": get_or_create_mat("wire_dark", (0.04, 0.045, 0.055, 1.0), 0.25, 0.65, emit_strength=0.0),
        "bulb_emissive": get_or_create_mat("bulb_emissive", (1.0, 0.85, 0.55, 1.0), 0.0, 0.12, emit_strength=1.4, use_vcol_emit=True, use_vcol_base=True),
    }

    poly_new_bucket: list[str] = []
    for p in me.polygons:
        oname = orig_mats[p.material_index] if p.material_index < len(orig_mats) else ""
        oname_l = oname.lower()
        rgb = (0.10, 0.11, 0.13)
        anim = 0.05
        matched = False
        for sub, c_rgb, c_anim in role_rules:
            if sub in oname_l:
                rgb = c_rgb
                anim = c_anim
                matched = True
                break
        if not matched and is_channel_sign:
            rgb, anim = (0.10, 0.11, 0.13), 0.05

        cx = p.center.x
        cz = p.center.z
        u_h = (cx - min_x) / span_x
        if dead_u_ranges and ("neon" in oname_l or "plastic_emissive" in oname_l):
            for u0, u1, a_ovr in dead_u_ranges:
                if u0 <= u_h <= u1:
                    anim = a_ovr
                    if a_ovr < 0.04:
                        rgb = (0.03, 0.035, 0.045)
                    break
        if abs(anim - 0.24) < 0.015:
            t_v = 1.0 - (cz - min_z) / span_z
            step_idx = min(4, max(0, int(t_v * 5.0)))
            anim = 0.20 + step_idx * 0.07
        elif abs(anim - 0.34) < 0.015:
            step_idx = min(4, max(0, int(u_h * 5.0)))
            anim = 0.20 + step_idx * 0.07
        elif abs(anim - 0.44) < 0.015:
            ang = (math.atan2(cz - 0.5 * (min_z + max_z), cx - 0.5 * (min_x + max_x)) + math.pi) / (2.0 * math.pi)
            step_idx = int(ang * 5.0) % 5
            anim = 0.20 + step_idx * 0.07

        r = max(0.0, min(1.0, rgb[0]))
        g = max(0.0, min(1.0, rgb[1]))
        b = max(0.0, min(1.0, rgb[2]))
        a = max(0.0, min(1.0, anim))
        for li in p.loop_indices:
            vcol.data[li].color = (r, g, b, a)

        if is_channel_sign:
            if "plastic_emissive" in oname_l or matched and anim > 0.08:
                poly_new_bucket.append("channel_front")
            elif "wire" in oname_l or "painted" in oname_l:
                poly_new_bucket.append("wire_dark")
            else:
                poly_new_bucket.append("frame_metal")
        else:
            poly_new_bucket.append(classify_neon_material(oname))

    me.materials.clear()
    for bname in bucket_names:
        me.materials.append(bucket_mats[bname])
    b_idx = {bname: i for i, bname in enumerate(bucket_names)}
    for p, bname in zip(me.polygons, poly_new_bucket):
        p.material_index = b_idx[bname]

    cur_tris = sum(max(1, len(p.vertices) - 2) for p in me.polygons)
    if cur_tris > target_tris:
        ratio = max(0.10, min(0.95, float(target_tris) / float(cur_tris)))
        dmod = mesh_obj.modifiers.new("DecimateGame", "DECIMATE")
        dmod.decimate_type = "COLLAPSE"
        dmod.ratio = ratio
        dmod.use_collapse_triangulate = True
        bpy.ops.object.select_all(action="DESELECT")
        mesh_obj.select_set(True)
        bpy.context.view_layer.objects.active = mesh_obj
        bpy.ops.object.modifier_apply(modifier=dmod.name)

    stats: dict[str, int] = {}
    for p in mesh_obj.data.polygons:
        m = mesh_obj.data.materials[p.material_index].name
        stats[m] = stats.get(m, 0) + max(1, len(p.vertices) - 2)
    return stats


# ---------------------------------------------------------------------------
# Video-Accurate Backing Hardware (Wire-Grid Scaffold / Corrugated Rusty Pan / Sleeves)
# ---------------------------------------------------------------------------

def _bm_add_strut(bm: bmesh.types.BMesh, p0: Vector, p1: Vector, thickness: float) -> None:
    d = p1 - p0
    length = d.length
    if length < 1e-4:
        return
    mid = 0.5 * (p0 + p1)
    q = Vector((1.0, 0.0, 0.0)).rotation_difference(d.normalized())
    mat = (
        Matrix.Translation(mid)
        @ q.to_matrix().to_4x4()
        @ Matrix.Diagonal(Vector((length, thickness, thickness))).to_4x4()
    )
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def _bm_add_box(bm: bmesh.types.BMesh, center: Vector, size: Vector) -> None:
    mat = Matrix.Translation(center) @ Matrix.Diagonal(size).to_4x4()
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def add_video_backing(
    name: str,
    style: str,
    w: float,
    h: float,
    pan_rgb: tuple[float, float, float] = (0.10, 0.085, 0.075),
    light_bars: bool = False,
    side_rail: bool = False,
) -> list[bpy.types.Object]:
    """Build video-accurate backing structure:
      - 'wire_grid': Dense rooftop steel wire mesh + heavy I-beams (00:10 PROCEDURAL Signs)
      - 'rusty_pan': Corrugated weathered metal backing box + interior horizontal tie-bars + optional warm bars (00:01 RAMEN / 00:06 SUSHI)
      - 'ladder': Open street cantilever truss rack (Kabukicho / 最高のカラオケ)
    """
    bm = bmesh.new()
    y_back = 0.06
    objs: list[bpy.types.Object] = []

    if style == "wire_grid":
        hw, hh = w * 0.5, h * 0.5
        # Perimeter angle iron & heavy horizontal raceway crossbars
        t_bar = 0.036
        _bm_add_box(bm, Vector((0.0, y_back + 0.04, hh)), Vector((w + 0.1, 0.06, t_bar)))
        _bm_add_box(bm, Vector((0.0, y_back + 0.04, -hh)), Vector((w + 0.1, 0.06, t_bar)))
        _bm_add_box(bm, Vector((-hw, y_back + 0.04, 0.0)), Vector((t_bar, 0.06, h)))
        _bm_add_box(bm, Vector((hw, y_back + 0.04, 0.0)), Vector((t_bar, 0.06, h)))
        # Heavy mid structural beam (just like the thick beam crossing PROCEDURAL Signs!)
        _bm_add_box(bm, Vector((0.0, y_back + 0.08, -hh * 0.06)), Vector((w + 0.35, 0.11, 0.09)))
        _bm_add_box(bm, Vector((0.0, y_back + 0.08, -hh * 0.86)), Vector((w + 0.35, 0.10, 0.08)))
        # Dense thin wire-grid lattice behind letters (10 cols x 5 rows)
        cols = max(6, int(w * 2.2))
        rows = max(4, int(h * 1.8))
        for c in range(1, cols):
            vx = -hw + w * (c / float(cols))
            _bm_add_box(bm, Vector((vx, y_back + 0.03, 0.0)), Vector((0.014, 0.014, h)))
        for r in range(1, rows):
            vz = -hh + h * (r / float(rows))
            _bm_add_box(bm, Vector((0.0, y_back + 0.03, vz)), Vector((w, 0.014, 0.014)))
        # Diagonal rooftop anchor struts behind
        for sx in (-hw * 0.65, 0.0, hw * 0.65):
            _bm_add_strut(bm, Vector((sx, y_back + 0.08, hh * 0.65)), Vector((sx, y_back + 0.65, -hh * 0.85)), 0.038)
            _bm_add_strut(bm, Vector((sx, y_back + 0.08, -hh * 0.65)), Vector((sx, y_back + 0.65, -hh * 0.85)), 0.038)
    elif style == "rusty_pan":
        hw, hh = w * 0.5, h * 0.5
        # Solid weathered metal signbox pan + deep raised rim
        _bm_add_box(bm, Vector((0.0, y_back + 0.11, 0.0)), Vector((w, 0.16, h)))
        for sx, sy, sz, cx, cz in [
            (w + 0.08, 0.22, 0.06, 0.0, hh + 0.03),
            (w + 0.08, 0.22, 0.06, 0.0, -hh - 0.03),
            (0.06, 0.22, h + 0.08, -hw - 0.03, 0.0),
            (0.06, 0.22, h + 0.08, hw + 0.03, 0.0),
        ]:
            _bm_add_box(bm, Vector((cx, y_back + 0.09, cz)), Vector((sx, sy, sz)))
        # Vertical corrugated metal ribs + horizontal neon tie bars (matches 00:01 RAMEN plate!)
        n_ribs = max(6, int(w * 3.5))
        for i in range(1, n_ribs):
            rx = -hw + w * (i / float(n_ribs))
            _bm_add_box(bm, Vector((rx, y_back + 0.025, 0.0)), Vector((0.025, 0.022, h * 0.94)))
        for bar_i in range(4):
            bz = -hh * 0.62 + hh * 1.24 * (bar_i / 3.0)
            _bm_add_box(bm, Vector((0.0, y_back - 0.005, bz)), Vector((w * 0.92, 0.015, 0.018)))
    else:
        # Open street cantilever ladder rack (Kabukicho side/wall signs)
        hw, hh = w * 0.5, h * 0.5
        bar_t = 0.028
        _bm_add_strut(bm, Vector((-hw, y_back, -hh)), Vector((-hw, y_back, hh)), bar_t)
        _bm_add_strut(bm, Vector((hw, y_back, -hh)), Vector((hw, y_back, hh)), bar_t)
        _bm_add_strut(bm, Vector((-hw, y_back, hh)), Vector((hw, y_back, hh)), bar_t)
        _bm_add_strut(bm, Vector((-hw, y_back, -hh)), Vector((hw, y_back, -hh)), bar_t)
        rungs = max(3, int(h * 1.6))
        for i in range(1, rungs + 1):
            z = -hh + h * (i / (rungs + 1.0))
            _bm_add_strut(bm, Vector((-hw, y_back, z)), Vector((hw, y_back, z)), bar_t * 0.72)
        if side_rail:
            rail_x = hw + 0.14
            back_y = y_back + 0.58
            _bm_add_strut(bm, Vector((rail_x, back_y * 0.55, -hh * 0.94)), Vector((rail_x, back_y * 0.55, hh * 0.94)), bar_t * 0.85)
            _bm_add_strut(bm, Vector((rail_x, back_y, -hh * 0.94)), Vector((rail_x, back_y, hh * 0.94)), bar_t * 0.95)
            for i in range(rungs + 2):
                z = -hh * 0.92 + h * 0.92 * (i / float(rungs + 1))
                _bm_add_strut(bm, Vector((rail_x, back_y * 0.55, z)), Vector((rail_x, back_y, z)), bar_t * 0.65)
            for zf in (-0.36, 0.0, 0.36):
                z = h * zf
                _bm_add_strut(bm, Vector((hw, y_back, z)), Vector((rail_x, back_y, z)), bar_t * 0.72)

    me = bpy.data.meshes.new(name + "_bg_me")
    bm.to_mesh(me)
    bm.free()
    vcol = me.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    for li in range(len(vcol.data)):
        vcol.data[li].color = (*pan_rgb, 0.05)
    me.materials.append(get_or_create_mat("frame_metal", (*pan_rgb, 1.0), 0.76, 0.48, emit_strength=0.0, use_vcol_base=True))
    bg_obj = bpy.data.objects.new(name + "_bg", me)
    bpy.context.collection.objects.link(bg_obj)
    objs.append(bg_obj)

    # Optional warm horizontal top/bottom fluorescent bars (exact 00:01 RAMEN framing!)
    if light_bars:
        lbm = bmesh.new()
        hw, hh = w * 0.46, h * 0.5 - 0.08
        for lz in (hh, -hh):
            _bm_add_box(lbm, Vector((0.0, 0.0, lz)), Vector((w * 0.94, 0.036, 0.036)))
        lme = bpy.data.meshes.new(name + "_bars_me")
        lbm.to_mesh(lme)
        lbm.free()
        lvcol = lme.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
        for li in range(len(lvcol.data)):
            lvcol.data[li].color = (1.0, 0.74, 0.38, 0.10)
        lme.materials.append(get_or_create_mat("neon_tube", (1, 1, 1, 1), 0.0, 0.15, emit_strength=1.5, use_vcol_emit=True, use_vcol_base=True))
        lobj = bpy.data.objects.new(name + "_bars", lme)
        bpy.context.collection.objects.link(lobj)
        objs.append(lobj)

    return objs


def join_and_center_export(
    objs: list[bpy.types.Object],
    export_path: Path,
    rot_fix_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    center_y: bool = False,
) -> tuple[float, float, float, int]:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active

    if any(abs(v) > 1e-5 for v in rot_fix_euler):
        merged.rotation_euler = rot_fix_euler
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

    pts = [merged.matrix_world @ Vector(c) for c in merged.bound_box]
    min_x, max_x = min(p.x for p in pts), max(p.x for p in pts)
    min_y, max_y = min(p.y for p in pts), max(p.y for p in pts)
    min_z, max_z = min(p.z for p in pts), max(p.z for p in pts)

    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y) if center_y else min_y
    cz = 0.5 * (min_z + max_z)
    merged.location = (-cx, -cy, -cz)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    merged.data.validate(verbose=False)
    tris = sum(max(1, len(p.vertices) - 2) for p in merged.data.polygons)
    export_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    merged.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(export_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
        export_vertex_color="ACTIVE",
        export_normals=True,
        export_texcoords=True,
        export_yup=True,
    )
    w = max_x - min_x
    h = max_z - min_z
    d = max_y - min_y
    return (round(w, 3), round(h, 3), round(d, 3), tris)


def pts_rounded_rect(w: float, h: float, r: float = 0.14, segs: int = 3) -> list[tuple[float, float]]:
    hw, hh = w * 0.5, h * 0.5
    r = min(r, hw * 0.45, hh * 0.45)
    pts: list[tuple[float, float]] = []
    corners = [
        (hw - r, hh - r, 0.0),
        (-hw + r, hh - r, math.pi * 0.5),
        (-hw + r, -hh + r, math.pi),
        (hw - r, -hh + r, math.pi * 1.5),
    ]
    for cx, cy, a0 in corners:
        for i in range(segs + 1):
            a = a0 + (math.pi * 0.5) * (i / float(segs))
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def pts_circle(rx: float, ry: float, n: int = 20, offset: tuple[float, float] = (0.0, 0.0)) -> list[tuple[float, float]]:
    ox, oy = offset
    return [(ox + math.cos(2.0 * math.pi * i / n) * rx, oy + math.sin(2.0 * math.pi * i / n) * ry) for i in range(n)]


# ---------------------------------------------------------------------------
# Builders: 14 Video-Authentic Multilingual Neon Signs (n01..n14)
# ---------------------------------------------------------------------------

def build_all_neon_signs(manifest: dict[str, Any]) -> None:
    neon_blend = PS_ROOT / "Signs" / "Neon" / "Neon.blend"

    CYAN = (0.06, 0.96, 1.0)
    ICE_CYAN = (0.12, 0.88, 1.0)
    CORAL = (1.0, 0.18, 0.24)
    CRIMSON = (1.0, 0.08, 0.18)
    AMBER = (1.0, 0.66, 0.12)
    GOLD = (1.0, 0.84, 0.22)
    EMERALD = (0.10, 1.0, 0.54)
    MAGENTA = (1.0, 0.14, 0.70)
    VIOLET = (0.72, 0.28, 1.0)
    LIME = (0.68, 1.0, 0.14)
    WARM_WHITE = (1.0, 0.82, 0.62)

    specs = [
        {
            "id": "n01",
            "title": "CYBERPORT Nightpulse (Chunky Rooftop Wire-Grid Hero)",
            "lines": [
                {"text": "CYBERPORT", "font": "bebas", "scale": 1.38, "tube_r": 0.029, "solid_core": False, "color": ICE_CYAN, "anim": 0.10, "offset": (0.0, 0.50), "dead_u": [(0.0, 0.34, 0.02), (0.66, 0.77, 0.65)]},
                {"text": "Nightpulse", "font": "kaushan", "scale": 1.18, "tube_r": 0.024, "solid_core": True, "color": AMBER, "anim": 0.85, "offset": (0.08, -0.52), "dead_u": None},
            ],
            "border_color": ICE_CYAN, "border_anim": 0.10,
            "backing": ("wire_grid", 6.4, 2.60, (0.09, 0.10, 0.12), False, False),
            "target_tris": 7400,
        },
        {
            "id": "n02",
            "title": "RAMEN ラーメン屋本舗 (Thick Steel Pan + Bowl Preset)",
            "lines": [
                {"text": "RAMEN", "font": "monoton", "scale": 1.06, "tube_r": 0.024, "solid_core": True, "color": CORAL, "anim": 0.10, "offset": (0.72, 0.40), "dead_u": None},
                {"text": "ラーメン屋本舗", "font": "rocknroll_jp", "scale": 0.56, "tube_r": 0.022, "solid_core": True, "color": AMBER, "anim": 0.34, "offset": (0.72, -0.40), "dead_u": None},
            ],
            "preset_curves": (r"Presets\Neon\Neon 02\preset2.blend", ["logo_01_edit", "logo_02_edit", "logo_03_edit"], 1.48, 1.48, (-1.62, 0.0), CORAL, 0.85),
            "backing": ("rusty_pan", 5.05, 1.98, (0.12, 0.085, 0.065), True, False),
            "target_tris": 6800,
        },
        {
            "id": "n03",
            "title": "寿司 SUSHI (Thick Metal Pan + Stylized Sushi Art)",
            "lines": [
                {"text": "寿司", "font": "dela_jp", "scale": 0.84, "tube_r": 0.025, "solid_core": True, "color": WARM_WHITE, "anim": 0.10, "offset": (-0.75, 0.32), "dead_u": None},
                {"text": "SUSHI", "font": "bebas", "scale": 0.72, "tube_r": 0.023, "solid_core": True, "color": CORAL, "anim": 0.34, "offset": (-0.75, -0.42), "dead_u": None},
            ],
            "curves": [
                (pts_rounded_rect(3.35, 1.72, 0.22, 3), True, False),
                (pts_circle(0.32, 0.32, 18, (0.68, -0.25)), True, True),
                (pts_circle(0.13, 0.13, 12, (0.68, -0.25)), True, True),
                ([(x + 0.78, y + 0.34) for x, y in pts_rounded_rect(1.06, 0.40, 0.14, 2)], True, False),
                ([(0.10, 0.62), (1.42, 0.36)], False, False),
                ([(0.10, 0.44), (1.42, 0.20)], False, False),
            ],
            "border_color": AMBER, "border_anim": 0.44,
            "backing": ("rusty_pan", 3.25, 1.64, (0.10, 0.08, 0.08), False, False),
            "target_tris": 6000,
        },
        {
            "id": "n04",
            "title": "最高のカラオケ (Bold Full-Height Karaoke Neon)",
            "lines": [
                {"text": "最高のカラオケ", "font": "dela_jp", "scale": 0.76, "scale_z": 1.36, "tube_r": 0.024, "solid_core": True, "color": WARM_WHITE, "anim": 0.34, "offset": (0.0, 0.0), "dead_u": None},
            ],
            "curves": [
                (pts_rounded_rect(4.45, 1.54, 0.10, 2), True, False),
                (pts_rounded_rect(4.26, 1.36, 0.08, 2), True, False),
            ],
            "border_color": MAGENTA, "border_anim": 0.10,
            "backing": ("rusty_pan", 4.40, 1.50, (0.09, 0.09, 0.10), False, False),
            "target_tris": 6200,
        },
        {
            "id": "n05",
            "title": "네온포차 (Bold Korean Wire-Grid Neon)",
            "lines": [
                {"text": "네온포차", "font": "blackhan_kr", "scale": 1.12, "tube_r": 0.025, "solid_core": True, "color": MAGENTA, "anim": 0.34, "offset": (0.0, 0.0), "dead_u": [(0.72, 0.96, 0.65)]},
            ],
            "curves": [
                (pts_rounded_rect(4.20, 1.62, 0.14, 2), True, False),
            ],
            "border_color": CYAN, "border_anim": 0.85,
            "backing": ("wire_grid", 4.30, 1.72, (0.09, 0.10, 0.12), False, False),
            "target_tris": 5800,
        },
        {
            "id": "n06",
            "title": "九龍冰室 (Bold ZH Marquee + Bulbs)",
            "lines": [
                {"text": "九龍冰室", "font": "zcool_qingke", "scale": 1.08, "tube_r": 0.025, "solid_core": True, "color": EMERALD, "anim": 0.34, "offset": (0.0, 0.0), "dead_u": None},
            ],
            "curves": [
                (pts_rounded_rect(4.05, 1.62, 0.30, 3), True, False),
            ],
            "border_color": GOLD, "border_anim": 0.44, "has_bulbs": True,
            "backing": ("rusty_pan", 4.00, 1.56, (0.07, 0.11, 0.10), False, False),
            "target_tris": 5800,
        },
        {
            "id": "n07",
            "title": "КИБЕР-БАР (Bold Cyrillic Wire-Grid)",
            "lines": [
                {"text": "КИБЕР-БАР", "font": "russo_ru", "scale": 1.02, "tube_r": 0.025, "solid_core": True, "color": ICE_CYAN, "anim": 0.10, "offset": (0.0, 0.0), "dead_u": [(0.12, 0.24, 0.65)]},
            ],
            "curves": [
                ([(-2.55, 0.85), (2.55, 0.85)], False, False),
                ([(-2.55, -0.85), (2.55, -0.85)], False, False),
            ],
            "border_color": CRIMSON, "border_anim": 0.34,
            "backing": ("wire_grid", 5.10, 1.78, (0.09, 0.10, 0.12), False, False),
            "target_tris": 5800,
        },
        {
            "id": "n08",
            "title": "SODA BAR ไซเบอร์ (Bold Thai Acid-Lime Neon)",
            "lines": [
                {"text": "ไซเบอร์โซดา", "font": "kanit_th", "scale": 0.94, "tube_r": 0.024, "solid_core": True, "color": LIME, "anim": 0.85, "offset": (0.0, 0.0), "dead_u": None},
            ],
            "curves": [
                (pts_rounded_rect(4.15, 1.56, 0.24, 3), True, False),
            ],
            "border_color": MAGENTA, "border_anim": 0.44,
            "backing": ("ladder", 4.10, 1.50, (0.09, 0.10, 0.12), False, True),
            "target_tris": 5600,
        },
        {
            "id": "n09",
            "title": "映画館 CINEMA (Bold Popcorn Preset + Steel Pan)",
            "lines": [
                {"text": "映画館", "font": "reggae_jp", "scale": 0.92, "tube_r": 0.024, "solid_core": True, "color": GOLD, "anim": 0.10, "offset": (0.62, 0.38), "dead_u": None},
                {"text": "CINEMA", "font": "bebas", "scale": 0.78, "tube_r": 0.023, "solid_core": True, "color": CYAN, "anim": 0.34, "offset": (0.62, -0.40), "dead_u": None},
            ],
            "preset_curves": (r"Presets\Neon\Neon 04\preset4.blend", ["popcorn_01_edit", "popcorn_02_edit", "popcorn_03_edit"], 1.32, 1.52, (-1.28, 0.0), CORAL, 0.44),
            "backing": ("rusty_pan", 4.15, 1.85, (0.11, 0.08, 0.10), True, False),
            "target_tris": 6200,
        },
        {
            "id": "n10",
            "title": "MOTEL 空室あり (Bold Vertical Chasing Arrow)",
            "lines": [
                {"text": "空\n室\nあ\nり", "font": "rocknroll_jp", "scale": 0.80, "tube_r": 0.024, "solid_core": True, "color": CRIMSON, "anim": 0.24, "offset": (0.0, 0.22), "dead_u": None},
                {"text": "MOTEL", "font": "bebas", "scale": 0.58, "tube_r": 0.022, "solid_core": True, "color": GOLD, "anim": 0.10, "offset": (0.0, -1.48), "dead_u": None},
            ],
            "curves": [
                (pts_rounded_rect(1.56, 4.10, 0.12, 2), True, False),
                ([(-0.48, -1.86), (0.0, -2.18), (0.48, -1.86)], False, False),
            ],
            "border_color": CYAN, "border_anim": 0.24,
            "backing": ("ladder", 1.58, 4.18, (0.09, 0.10, 0.12), False, True),
            "target_tris": 5800,
        },
        {
            "id": "n11",
            "title": "深夜酒場 (Bold Calligraphy Vertical Cantilever)",
            "lines": [
                {"text": "深\n夜\n酒\n場", "font": "yujiboku_jp", "scale": 0.92, "tube_r": 0.024, "solid_core": True, "color": CRIMSON, "anim": 0.24, "offset": (0.0, 0.0), "dead_u": None},
            ],
            "curves": [
                (pts_rounded_rect(1.52, 4.12, 0.06, 2), True, False),
                (pts_rounded_rect(1.34, 3.92, 0.04, 2), True, False),
            ],
            "border_color": CYAN, "border_anim": 0.10,
            "backing": ("ladder", 1.56, 4.15, (0.09, 0.10, 0.12), False, True),
            "target_tris": 6200,
        },
        {
            "id": "n12",
            "title": "CYBER REPAIR 義体整備 (Bold Ribbed Pan)",
            "lines": [
                {"text": "義体整備", "font": "dela_jp", "scale": 0.88, "tube_r": 0.024, "solid_core": True, "color": CYAN, "anim": 0.65, "offset": (0.0, 0.34), "dead_u": None},
                {"text": "CYBER REPAIR", "font": "chakra_th", "scale": 0.54, "tube_r": 0.022, "solid_core": True, "color": AMBER, "anim": 0.10, "offset": (0.0, -0.46), "dead_u": None},
            ],
            "backing": ("rusty_pan", 4.30, 1.85, (0.10, 0.11, 0.12), True, False),
            "target_tris": 6000,
        },
        {
            "id": "n13",
            "title": "CLUB PULSE Live 24H (Bold Rooftop Grid)",
            "lines": [
                {"text": "CLUB PULSE", "font": "bebas", "scale": 1.26, "tube_r": 0.027, "solid_core": True, "color": VIOLET, "anim": 0.34, "offset": (0.0, 0.54), "dead_u": [(0.45, 0.58, 0.65)]},
                {"text": "Live 24H", "font": "kaushan", "scale": 0.96, "tube_r": 0.024, "solid_core": True, "color": EMERALD, "anim": 0.85, "offset": (0.05, -0.56), "dead_u": None},
            ],
            "backing": ("wire_grid", 5.50, 2.45, (0.09, 0.10, 0.12), False, False),
            "target_tris": 6800,
        },
        {
            "id": "n14",
            "title": "24H 営業中 (Bold Oval Raceway)",
            "lines": [
                {"text": "24H 営業中", "font": "dotgothic_jp", "scale": 0.86, "tube_r": 0.024, "solid_core": True, "color": CORAL, "anim": 0.34, "offset": (0.0, 0.0), "dead_u": None},
            ],
            "curves": [
                (pts_circle(2.28, 0.96, 22), True, False),
                (pts_circle(2.06, 0.78, 20), True, False),
            ],
            "border_color": CYAN, "border_anim": 0.44,
            "backing": ("rusty_pan", 4.25, 1.72, (0.09, 0.09, 0.11), False, True),
            "target_tris": 5800,
        },
    ]

    for spec in specs:
        bpy.ops.wm.open_mainfile(filepath=str(neon_blend))
        optimize_ps_neon_nodetrees()
        parts: list[bpy.types.Object] = []

        # Text layers (supports dual-tier contrasting fonts like PROCEDURAL Signs & RAMEN!)
        for li, ldef in enumerate(spec["lines"]):
            tobj = make_text_object_with_ps_modifier(
                name=f"{spec['id']}_txt_{li}",
                base_template_obj_name="Neon_Text",
                text=ldef["text"],
                font_key=ldef["font"],
                text_scale=ldef["scale"],
                char_spacing=1.10,
                line_spacing=0.92,
            )
            tmod = tobj.modifiers["Procedural Sign"]
            set_mod_in(tmod, "Input_5", float(ldef.get("tube_r", 0.023)))
            set_mod_in(tmod, "Input_12", False)
            set_mod_in(tmod, "Input_76", False)
            set_mod_in(tmod, "Input_53", False)
            set_mod_in(tmod, "Input_98", False)
            set_mod_in(tmod, "Input_40", 0.04)

            tmesh = realize_to_mesh_object(tobj, f"{spec['id']}_tm_{li}", rotate_to_upright=True)
            bake_vertex_colors_and_remap_materials(
                tmesh,
                role_rules=[
                    ("neon", ldef["color"], ldef["anim"]),
                    ("wire", (0.04, 0.04, 0.05), 0.05),
                    ("grip", (0.06, 0.07, 0.08), 0.05),
                    ("metal", (0.10, 0.12, 0.15), 0.05),
                ],
                target_tris=int(spec["target_tris"] * 0.48),
                center_xz_to_origin=True,
                dead_u_ranges=ldef.get("dead_u"),
            )
            sz_mul = float(ldef.get("scale_z", 1.0))
            if abs(sz_mul - 1.0) > 1e-4:
                tmesh.scale = (1.0, 1.0, sz_mul)
                bpy.ops.object.select_all(action="DESELECT")
                tmesh.select_set(True)
                bpy.context.view_layer.objects.active = tmesh
                bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

            # Matching solid glowing core inside glass contour so CJK/display characters read thick and bold!
            if ldef.get("solid_core", True):
                t_pts = [Vector(c) for c in tmesh.bound_box]
                t_min_x, t_max_x = min(p.x for p in t_pts), max(p.x for p in t_pts)
                t_min_z, t_max_z = min(p.z for p in t_pts), max(p.z for p in t_pts)
                t_mid_y = 0.5 * (min(p.y for p in t_pts) + max(p.y for p in t_pts))

                core_font = bpy.data.curves.new(f"{spec['id']}_core_f_{li}", "FONT")
                core_font.body = ldef["text"]
                core_font.font = load_font_once(ldef["font"])
                core_font.size = ldef["scale"]
                core_font.space_character = 1.10
                core_font.space_line = 0.92
                core_font.align_x = "CENTER"
                core_font.fill_mode = "BOTH"
                core_font.extrude = 0.012
                core_font.bevel_depth = 0.005
                core_font.resolution_u = 3
                core_obj = bpy.data.objects.new(f"{spec['id']}_core_o_{li}", core_font)
                bpy.context.collection.objects.link(core_obj)
                core_mesh = realize_to_mesh_object(core_obj, f"{spec['id']}_cm_{li}", rotate_to_upright=True)

                c_pts = [Vector(c) for c in core_mesh.bound_box]
                c_span_x = max(0.01, max(p.x for p in c_pts) - min(p.x for p in c_pts))
                c_span_z = max(0.01, max(p.z for p in c_pts) - min(p.z for p in c_pts))
                core_mesh.scale = ((t_max_x - t_min_x) / c_span_x * 0.97, 1.0, (t_max_z - t_min_z) / c_span_z * 0.96)
                bpy.ops.object.select_all(action="DESELECT")
                core_mesh.select_set(True)
                bpy.context.view_layer.objects.active = core_mesh
                bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

                c_pts2 = [Vector(c) for c in core_mesh.bound_box]
                c_cx = 0.5 * (min(p.x for p in c_pts2) + max(p.x for p in c_pts2))
                c_cy = 0.5 * (min(p.y for p in c_pts2) + max(p.y for p in c_pts2))
                c_cz = 0.5 * (min(p.z for p in c_pts2) + max(p.z for p in c_pts2))
                core_mesh.location = (0.5 * (t_min_x + t_max_x) - c_cx, t_mid_y - c_cy + 0.004, 0.5 * (t_min_z + t_max_z) - c_cz)
                bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

                bake_vertex_colors_and_remap_materials(
                    core_mesh,
                    role_rules=[("", ldef["color"], ldef["anim"])],
                    target_tris=1800,
                    is_channel_sign=False,
                    dead_u_ranges=ldef.get("dead_u"),
                )
                nt_mat = get_or_create_mat("neon_tube", (1, 1, 1, 1), 0.0, 0.15, emit_strength=1.5, use_vcol_emit=True, use_vcol_base=True)
                core_mesh.data.materials.clear()
                core_mesh.data.materials.append(nt_mat)
                for p in core_mesh.data.polygons:
                    p.material_index = 0
                ox, oz = ldef["offset"]
                if abs(ox) > 1e-4 or abs(oz) > 1e-4:
                    core_mesh.location = (ox, 0.0, oz)
                    bpy.ops.object.select_all(action="DESELECT")
                    core_mesh.select_set(True)
                    bpy.context.view_layer.objects.active = core_mesh
                    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
                parts.append(core_mesh)

            ox, oz = ldef["offset"]
            if abs(ox) > 1e-4 or abs(oz) > 1e-4:
                tmesh.location = (ox, 0.0, oz)
                bpy.ops.object.select_all(action="DESELECT")
                tmesh.select_set(True)
                bpy.context.view_layer.objects.active = tmesh
                bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
            parts.append(tmesh)

        # Appended Preset curves (ramen bowl, sushi, popcorn)
        if "preset_curves" in spec:
            p_rel, p_names, pw, ph, poff, pcol, panim = spec["preset_curves"]
            p_objs = append_preset_curves_with_ps_modifier(
                spec["id"], p_rel, p_names, "Neon_Curve", pw, ph, poff
            )
            for pi, po in enumerate(p_objs):
                pm = realize_to_mesh_object(po, f"{spec['id']}_pm_{pi}", rotate_to_upright=True)
                bake_vertex_colors_and_remap_materials(
                    pm,
                    role_rules=[
                        ("neon", pcol, panim),
                        ("wire", (0.04, 0.04, 0.05), 0.05),
                        ("metal", (0.10, 0.12, 0.15), 0.05),
                    ],
                    target_tris=1200,
                )
                parts.append(pm)

        # Border / custom neon splines
        if spec.get("curves"):
            crv_obj = make_curve_object_with_ps_modifier(
                name=f"{spec['id']}_crv",
                node_group_template="Neon_Curve",
                splines_2d=spec["curves"],
                resolution_u=3,
            )
            cmod = crv_obj.modifiers["Procedural Sign"]
            set_mod_in(cmod, "Input_5", 0.026)
            set_mod_in(cmod, "Input_76", False)
            set_mod_in(cmod, "Input_53", bool(spec.get("has_bulbs", False)))
            set_mod_in(cmod, "Input_52", True)
            set_mod_in(cmod, "Input_94", 0.42)
            set_mod_in(cmod, "Input_107", False)
            set_mod_in(cmod, "Input_40", 0.04)

            cmesh = realize_to_mesh_object(crv_obj, f"{spec['id']}_cm", rotate_to_upright=True)
            bake_vertex_colors_and_remap_materials(
                cmesh,
                role_rules=[
                    ("bulb_emission", GOLD, 0.44),
                    ("bulb_glass_on", GOLD, 0.44),
                    ("bulb_glass_off", (0.15, 0.12, 0.10), 0.05),
                    ("neon", spec["border_color"], spec["border_anim"]),
                    ("wire", (0.04, 0.04, 0.05), 0.05),
                    ("metal", (0.10, 0.12, 0.15), 0.05),
                ],
                target_tris=int(spec["target_tris"] * 0.35),
            )
            parts.append(cmesh)

        b_style, bw, bh, bcol, lbars, srail = spec["backing"]
        parts.extend(add_video_backing(spec["id"], b_style, bw, bh, bcol, lbars, srail))

        out_glb = OUT_DIR / f"{spec['id']}.glb"
        w, h, d, tris = join_and_center_export(parts, out_glb)
        manifest["assets"][spec["id"]] = {
            "category": "neon",
            "title": spec["title"],
            "path": f"res://art/chapter18_air_chase/models/{spec['id']}.glb",
            "size": [w, h, d],
            "tris": tris,
            "style": b_style,
        }
        print(f"EXPORTED {spec['id']}: size=({w}, {h}, {d}) tris={tris}")


# ---------------------------------------------------------------------------
# Builders: 6 Video-Accurate 3D Extruded Channel Signs (h05..h10)
# ---------------------------------------------------------------------------

def build_all_channel_signs(manifest: dict[str, Any]) -> None:
    cs_blend = PS_ROOT / "Signs" / "Channel Sign" / "Channel Sign.blend"
    specs = [
        {"id": "h05", "title": "ライブ音楽 (Spandrel Mint 3D Channel)", "text": "ライブ音楽", "font": "dela_jp",
         "color": (0.72, 1.0, 0.84), "anim": 0.10, "scale": 1.0, "board": None, "emblem": None},
        {"id": "h06", "title": "寿司バー (Transom Ice-Cyan 3D Channel)", "text": "寿司バー", "font": "potta_jp",
         "color": (0.62, 0.94, 1.0), "anim": 0.10, "scale": 1.05, "board": None, "emblem": None},
        {"id": "h07", "title": "北汐整骨院 (Green Framed Board + Spotlights)", "text": "北汐整骨院", "font": "reggae_jp",
         "color": (0.98, 0.96, 0.88), "anim": 0.10, "scale": 1.05, "board": (0.07, 0.24, 0.16), "emblem": None},
        {"id": "h08", "title": "DIFFUSE // 24H (Rooftop Truss White Channel)", "text": "DIFFUSE", "font": "bebas",
         "color": (0.94, 0.97, 1.0), "anim": 0.10, "scale": 1.18, "board": "truss", "emblem": None},
        {"id": "h09", "title": "심야식당 (KR Gold Channel + Cup Emblem)", "text": "심야식당", "font": "blackhan_kr",
         "color": (1.0, 0.78, 0.22), "anim": 0.34, "scale": 1.05, "board": None,
         "emblem": [(-0.48, 0.35), (0.48, 0.35), (0.36, -0.45), (-0.36, -0.45)]},
        {"id": "h10", "title": "КИБЕРТЕХ (RU Magenta Channel + Wing)", "text": "КИБЕРТЕХ", "font": "russo_ru",
         "color": (1.0, 0.24, 0.74), "anim": 0.85, "scale": 0.96, "board": None,
         "emblem": [(-0.55, -0.35), (0.15, 0.55), (0.55, -0.35), (0.05, -0.05)]},
    ]

    for spec in specs:
        bpy.ops.wm.open_mainfile(filepath=str(cs_blend))

        # Build matching solid acrylic front cap + metal side walls from identical FONT data
        # so glyphs align to 0.000mm across CJK/KR/RU/Latin without GeoNode spacing drift.
        cap_font_data = bpy.data.curves.new(f"{spec['id']}_cap_font", "FONT")
        cap_font_data.body = spec["text"]
        cap_font_data.font = load_font_once(spec["font"])
        cap_font_data.size = spec["scale"] * 0.96
        cap_font_data.space_character = 1.08
        cap_font_data.fill_mode = "BOTH"
        cap_font_data.extrude = 0.012
        cap_font_data.resolution_u = 3

        walls_font_data = cap_font_data.copy()
        walls_font_data.name = f"{spec['id']}_walls_font"
        walls_font_data.fill_mode = "NONE"
        walls_font_data.extrude = 0.12
        walls_font_data.bevel_depth = 0.008
        walls_font_data.bevel_resolution = 1

        walls_obj = bpy.data.objects.new(f"{spec['id']}_walls_obj", walls_font_data)
        bpy.context.collection.objects.link(walls_obj)
        txt_mesh = realize_to_mesh_object(walls_obj, f"{spec['id']}_txt_me", rotate_to_upright=True)

        cap_obj = bpy.data.objects.new(f"{spec['id']}_cap_obj", cap_font_data)
        bpy.context.collection.objects.link(cap_obj)
        cap_mesh = realize_to_mesh_object(cap_obj, f"{spec['id']}_cap_me", rotate_to_upright=True)

        cap_mesh.location = (0.0, -0.125, 0.0)
        bpy.ops.object.select_all(action="DESELECT")
        cap_mesh.select_set(True)
        bpy.context.view_layer.objects.active = cap_mesh
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

        t_pts = [Vector(c) for c in txt_mesh.bound_box]
        t_min_x, t_max_x = min(p.x for p in t_pts), max(p.x for p in t_pts)
        t_min_y, t_max_y = min(p.y for p in t_pts), max(p.y for p in t_pts)
        t_min_z, t_max_z = min(p.z for p in t_pts), max(p.z for p in t_pts)

        bake_vertex_colors_and_remap_materials(
            txt_mesh,
            role_rules=[("", (0.10, 0.12, 0.15), 0.05)],
            target_tris=2200,
            is_channel_sign=False,
        )
        fm_mat = get_or_create_mat("frame_metal", (0.10, 0.12, 0.15, 1.0), 0.78, 0.42, emit_strength=0.0, use_vcol_base=True)
        txt_mesh.data.materials.clear()
        txt_mesh.data.materials.append(fm_mat)
        for p in txt_mesh.data.polygons:
            p.material_index = 0

        bake_vertex_colors_and_remap_materials(
            cap_mesh,
            role_rules=[("", spec["color"], spec["anim"])],
            target_tris=1800,
            is_channel_sign=True,
        )
        cf_mat = get_or_create_mat("channel_front", (1, 1, 1, 1), 0.05, 0.25, emit_strength=1.4, use_vcol_emit=True, use_vcol_base=True)
        cap_mesh.data.materials.clear()
        cap_mesh.data.materials.append(cf_mat)
        for p in cap_mesh.data.polygons:
            p.material_index = 0

        parts: list[bpy.types.Object] = [txt_mesh, cap_mesh]

        if spec.get("emblem"):
            emb_pts = spec["emblem"]
            emblem_obj = make_curve_object_with_ps_modifier(
                name=f"{spec['id']}_cs_emb",
                node_group_template="Channel Sign_Curve",
                splines_2d=[(emb_pts, True, False)],
                resolution_u=3,
            )
            emod = emblem_obj.modifiers["Procedural Sign"]
            set_mod_in(emod, "Input_2", 0.22)
            set_mod_in(emod, "Input_34", False)
            set_mod_in(emod, "Input_19", False)
            set_mod_in(emod, "Input_26", False)
            emb_mesh = realize_to_mesh_object(emblem_obj, f"{spec['id']}_emb_me", rotate_to_upright=True)

            ecap_cdata = bpy.data.curves.new(f"{spec['id']}_ecap_c", "CURVE")
            ecap_cdata.dimensions = "2D"
            ecap_cdata.fill_mode = "BOTH"
            ecap_cdata.extrude = 0.015
            esp = ecap_cdata.splines.new("POLY")
            esp.points.add(len(emb_pts) - 1)
            for pi, (ex, ey) in enumerate(emb_pts):
                esp.points[pi].co = (ex, ey, 0.0, 1.0)
            esp.use_cyclic_u = True
            ecap_obj = bpy.data.objects.new(f"{spec['id']}_ecap_o", ecap_cdata)
            bpy.context.collection.objects.link(ecap_obj)
            ecap_mesh = realize_to_mesh_object(ecap_obj, f"{spec['id']}_ecap_me", rotate_to_upright=True)

            t_mid_z = 0.5 * (t_min_z + t_max_z)
            for eo in (emb_mesh, ecap_mesh):
                eo.location = (t_min_x - 0.85, -0.015 if eo is ecap_mesh else 0.0, t_mid_z)
                bpy.ops.object.select_all(action="DESELECT")
                eo.select_set(True)
                bpy.context.view_layer.objects.active = eo
                bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
            bake_vertex_colors_and_remap_materials(emb_mesh, role_rules=[("border", (0.11, 0.13, 0.16), 0.05)], target_tris=800)
            bake_vertex_colors_and_remap_materials(ecap_mesh, role_rules=[("", spec["color"], spec["anim"])], target_tris=600, is_channel_sign=True)
            ecap_mesh.data.materials.clear()
            ecap_mesh.data.materials.append(cf_mat)
            for p in ecap_mesh.data.polygons:
                p.material_index = 0
            parts.extend([emb_mesh, ecap_mesh])

        # Backing board (green framed panel for h07, open roof truss for h08, sleek rail for facade signs)
        bm_bg = bmesh.new()
        w_span = (t_max_x - t_min_x) + (1.45 if spec.get("emblem") else 0.65)
        h_span = (t_max_z - t_min_z) + 0.55
        cx = 0.5 * ((t_min_x - (1.1 if spec.get("emblem") else 0.0)) + t_max_x)
        cz = 0.5 * (t_min_z + t_max_z)
        board_mode = spec.get("board")
        if isinstance(board_mode, tuple):
            # Dark emerald green shopboard + overhead gooseneck spotlights! (00:06 北汐整骨院 style)
            _bm_add_box(bm_bg, Vector((cx, t_max_y + 0.08, cz)), Vector((w_span + 0.4, 0.14, h_span + 0.35)))
            for lx_off in (-w_span * 0.25, w_span * 0.25):
                _bm_add_strut(
                    bm_bg,
                    Vector((cx + lx_off, t_max_y + 0.04, cz + h_span * 0.52)),
                    Vector((cx + lx_off, t_max_y - 0.55, cz + h_span * 0.68)),
                    0.045,
                )
                _bm_add_box(bm_bg, Vector((cx + lx_off, t_max_y - 0.58, cz + h_span * 0.62)), Vector((0.16, 0.16, 0.11)))
            bg_col = board_mode
        elif board_mode == "truss":
            # Open rooftop truss struts (00:10 DIFFUSE style)
            for sx in (cx - w_span * 0.42, cx, cx + w_span * 0.42):
                _bm_add_box(bm_bg, Vector((sx, t_max_y + 0.08, cz)), Vector((0.08, 0.08, h_span + 0.4)))
                _bm_add_strut(bm_bg, Vector((sx, t_max_y + 0.1, cz + h_span * 0.4)), Vector((sx, t_max_y + 0.7, cz - h_span * 0.45)), 0.06)
            _bm_add_box(bm_bg, Vector((cx, t_max_y + 0.08, cz)), Vector((w_span + 0.2, 0.07, 0.08)))
            bg_col = (0.10, 0.12, 0.15)
        else:
            # Thin horizontal brushed steel mounting rail cleanly behind letters
            _bm_add_box(bm_bg, Vector((cx, t_max_y + 0.04, cz)), Vector((w_span, 0.06, 0.07)))
            bg_col = (0.10, 0.12, 0.15)
        bg_me = bpy.data.meshes.new(f"{spec['id']}_b_me")
        bm_bg.to_mesh(bg_me)
        bm_bg.free()
        bvcol = bg_me.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
        for li in range(len(bvcol.data)):
            bvcol.data[li].color = (*bg_col, 0.05)
        bg_mat_name = "board_green" if isinstance(board_mode, tuple) else "frame_metal"
        bg_me.materials.append(get_or_create_mat(bg_mat_name, (*bg_col, 1.0), 0.20 if isinstance(board_mode, tuple) else 0.78, 0.52, emit_strength=0.0, use_vcol_base=True))
        bg_obj = bpy.data.objects.new(f"{spec['id']}_b_obj", bg_me)
        bpy.context.collection.objects.link(bg_obj)
        parts.append(bg_obj)

        out_glb = OUT_DIR / f"{spec['id']}.glb"
        w, h, d, tris = join_and_center_export(parts, out_glb)
        manifest["assets"][spec["id"]] = {
            "category": "brand_channel",
            "title": spec["title"],
            "path": f"res://art/chapter18_air_chase/models/{spec['id']}.glb",
            "size": [w, h, d],
            "tris": tris,
        }
        print(f"EXPORTED {spec['id']}: size=({w}, {h}, {d}) tris={tris}")


# ---------------------------------------------------------------------------
# Builders: 5 Video-Accurate Structural Rigs for Category B (Screens & Lightboxes)
# ---------------------------------------------------------------------------

def remap_rig_materials(mesh_obj: bpy.types.Object, screen_mat_substr: str, target_frame_tris: int = 2000) -> dict[str, int]:
    me = mesh_obj.data
    orig_mats = [m.name if m else "" for m in me.materials]
    vcol = me.color_attributes.get("Col") or me.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    me.color_attributes.active_color = vcol

    m_screen = get_or_create_mat("screen_surface", (1, 1, 1, 1), 0.0, 0.25, emit_strength=1.0)
    m_frame = get_or_create_mat("frame_metal", (0.10, 0.11, 0.14, 1), 0.78, 0.44, emit_strength=0.0, use_vcol_base=True)
    m_bulb = get_or_create_mat("bulb_emissive", (1.0, 0.88, 0.65, 1), 0.0, 0.15, emit_strength=1.4, use_vcol_emit=True, use_vcol_base=True)

    poly_bucket: list[int] = []
    for p in me.polygons:
        oname = (orig_mats[p.material_index] if p.material_index < len(orig_mats) else "").lower()
        if screen_mat_substr in oname:
            poly_bucket.append(0)
            col = (1.0, 1.0, 1.0, 1.0)
        elif "bulb_emission" in oname or "bulb_glass_on" in oname or "led_0" in oname:
            poly_bucket.append(2)
            col = (1.0, 0.84, 0.50, 0.44)
        else:
            poly_bucket.append(1)
            col = (0.10, 0.11, 0.14, 0.05)
        for li in p.loop_indices:
            vcol.data[li].color = col

    me.materials.clear()
    for m_item in (m_screen, m_frame, m_bulb):
        me.materials.append(m_item)
    for p, bi in zip(me.polygons, poly_bucket):
        p.material_index = bi

    cur_tris = sum(max(1, len(p.vertices) - 2) for p in me.polygons)
    if cur_tris > target_frame_tris:
        v_protect = set()
        for p in me.polygons:
            if p.material_index == 0:
                for vi in p.vertices:
                    v_protect.add(vi)
        if len(v_protect) < len(me.vertices):
            vg = mesh_obj.vertex_groups.new(name="FrameOnly")
            vg.add([v.index for v in me.vertices if v.index not in v_protect], 1.0, "REPLACE")
            ratio = max(0.08, min(0.95, float(target_frame_tris) / float(max(1, cur_tris))))
            dmod = mesh_obj.modifiers.new("DecimateRig", "DECIMATE")
            dmod.ratio = ratio
            dmod.vertex_group = vg.name
            bpy.ops.object.select_all(action="DESELECT")
            mesh_obj.select_set(True)
            bpy.context.view_layer.objects.active = mesh_obj
            bpy.ops.object.modifier_apply(modifier=dmod.name)

    stats: dict[str, int] = {}
    for p in mesh_obj.data.polygons:
        m = mesh_obj.data.materials[p.material_index].name
        stats[m] = stats.get(m, 0) + max(1, len(p.vertices) - 2)
    return stats


def build_all_rigs(manifest: dict[str, Any]) -> None:
    bs_blend = PS_ROOT / "Signs" / "Big Screen" / "Big Screen.blend"
    for rig_id, bend_deg, r_scr in [("rig_bigscreen_curved", 24.0, False), ("rig_bigscreen_corner", 0.0, True)]:
        bpy.ops.wm.open_mainfile(filepath=str(bs_blend))
        o = bpy.data.objects["Screen"]
        m = o.modifiers["Procedural Sign"]
        set_mod_in(m, "Input_17", 1.0)
        set_mod_in(m, "Input_29", 2.0)
        set_mod_in(m, "Input_12", 0.0)
        set_mod_in(m, "Input_19", r_scr)
        set_mod_in(m, "Input_20", False)
        set_mod_in(m, "Input_18", 0.0)
        set_mod_in(m, "Input_32", True)
        mo = realize_to_mesh_object(o, rig_id)
        bpy.ops.object.select_all(action="DESELECT")
        mo.select_set(True)
        bpy.context.view_layer.objects.active = mo
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        remap_rig_materials(mo, "screen_shader", target_frame_tris=2200)
        if bend_deg > 1.0:
            sub = mo.modifiers.new("SubdivSimple", "SUBSURF")
            sub.subdivision_type = "SIMPLE"
            sub.levels = 1
            sub.render_levels = 1
            defm = mo.modifiers.new("BendCurve", "SIMPLE_DEFORM")
            defm.deform_method = "BEND"
            defm.deform_axis = "Z"
            defm.angle = math.radians(bend_deg)
            bpy.ops.object.select_all(action="DESELECT")
            mo.select_set(True)
            bpy.context.view_layer.objects.active = mo
            bpy.ops.object.modifier_apply(modifier=sub.name)
            bpy.ops.object.modifier_apply(modifier=defm.name)
        w, h, d, tris = join_and_center_export([mo], OUT_DIR / f"{rig_id}.glb")
        manifest["assets"][rig_id] = {"category": "rig", "path": f"res://art/chapter18_air_chase/models/{rig_id}.glb", "size": [w, h, d], "tris": tris}
        print(f"EXPORTED {rig_id}: size=({w}, {h}, {d}) tris={tris}")

    # Wide horizontal LightSign cabinet (クリーニング, 元祖わら屋, 鳥貴族, 大起水産) & Vertical Sleeve LightSign (カラオケ館, 磯丸水産)
    ls_blend = PS_ROOT / "Signs" / "Light Sign" / "Light Sign.blend"
    for rig_id, sx, sz, round_c, bulbs, wall_side in [
        ("rig_lightsign_wide", 2.4, 1.0, 0.02, False, False),
        ("rig_lightsign_sleeve", 0.85, 2.8, 0.08, True, True),
    ]:
        bpy.ops.wm.open_mainfile(filepath=str(ls_blend))
        for g in bpy.data.node_groups:
            for n in g.nodes:
                if n.type == "CURVE_PRIMITIVE_CIRCLE":
                    n.inputs["Resolution"].default_value = 4
        o = bpy.data.objects["LightSign"]
        m = o.modifiers["Procedural Sign"]
        set_mod_in(m, "Input_70", 1.2)
        set_mod_in(m, "Input_2", 0.16)
        set_mod_in(m, "Input_38", round_c)
        set_mod_in(m, "Input_54", False)
        set_mod_in(m, "Input_55", bulbs)
        set_mod_in(m, "Input_60", 0.24)
        set_mod_in(m, "Input_44", wall_side)
        mo = realize_to_mesh_object(o, rig_id)
        bpy.ops.object.select_all(action="DESELECT")
        mo.select_set(True)
        bpy.context.view_layer.objects.active = mo
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        remap_rig_materials(mo, "fast wok", target_frame_tris=1800)
        mo.scale = (sx, 1.0, sz)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        w, h, d, tris = join_and_center_export([mo], OUT_DIR / f"{rig_id}.glb")
        manifest["assets"][rig_id] = {"category": "rig", "path": f"res://art/chapter18_air_chase/models/{rig_id}.glb", "size": [w, h, d], "tris": tris}
        print(f"EXPORTED {rig_id}: size=({w}, {h}, {d}) tris={tris}")

    bb_blend = PS_ROOT / "Signs" / "Billboard" / "Billboard.blend"
    bpy.ops.wm.open_mainfile(filepath=str(bb_blend))
    o = bpy.data.objects["Cartel4"]
    m = o.modifiers["Procedural Sign"]
    set_mod_in(m, "Input_3", 2.0)
    set_mod_in(m, "Input_6", False)
    set_mod_in(m, "Input_22", 1)
    set_mod_in(m, "Input_4", 1.4)
    set_mod_in(m, "Input_25", True)
    mo = realize_to_mesh_object(o, "rig_billboard_gantry")
    remap_rig_materials(mo, "billboard_front_none", target_frame_tris=2000)
    w, h, d, tris = join_and_center_export([mo], OUT_DIR / "rig_billboard_gantry.glb")
    manifest["assets"]["rig_billboard_gantry"] = {"category": "rig", "path": "res://art/chapter18_air_chase/models/rig_billboard_gantry.glb", "size": [w, h, d], "tris": tris}
    print(f"EXPORTED rig_billboard_gantry: size=({w}, {h}, {d}) tris={tris}")


# ---------------------------------------------------------------------------
# Builders: 4 Sculpted True-3D Volumetric Holograms (holo_01..holo_04)
# ---------------------------------------------------------------------------

def _holo_add_loft(
    bm: bmesh.types.BMesh,
    rings: list[list[Vector]],
    cap_start: bool = True,
    cap_end: bool = True,
) -> list[bmesh.types.BMFace]:
    faces: list[bmesh.types.BMFace] = []
    v_rings = [[bm.verts.new(p) for p in ring] for ring in rings]
    n_seg = len(v_rings[0])
    for ri in range(len(v_rings) - 1):
        r0, r1 = v_rings[ri], v_rings[ri + 1]
        for si in range(n_seg):
            sn = (si + 1) % n_seg
            try:
                faces.append(bm.faces.new((r0[si], r0[sn], r1[sn], r1[si])))
            except ValueError:
                pass
    if cap_start and len(v_rings[0]) >= 3:
        try:
            faces.append(bm.faces.new(tuple(reversed(v_rings[0]))))
        except ValueError:
            pass
    if cap_end and len(v_rings[-1]) >= 3:
        try:
            faces.append(bm.faces.new(tuple(v_rings[-1])))
        except ValueError:
            pass
    return faces


def _holo_add_tube(
    bm: bmesh.types.BMesh,
    pts: list[Vector],
    radii: list[float] | float,
    segs: int = 8,
    closed: bool = False,
    cap_ends: bool = True,
) -> list[bmesh.types.BMFace]:
    rings: list[list[Vector]] = []
    n = len(pts)
    for i, p in enumerate(pts):
        if closed:
            t = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        else:
            if i == 0:
                t = (pts[1] - pts[0]).normalized()
            elif i == n - 1:
                t = (pts[-1] - pts[-2]).normalized()
            else:
                t = (pts[i + 1] - pts[i - 1]).normalized()
        if t.length < 1e-6:
            t = Vector((0.0, 0.0, 1.0))
        ref = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.92 else Vector((1.0, 0.0, 0.0))
        u = t.cross(ref).normalized()
        v = t.cross(u).normalized()
        r = radii[i] if isinstance(radii, list) else float(radii)
        ring = [p + (u * math.cos(2.0 * math.pi * k / segs) + v * math.sin(2.0 * math.pi * k / segs)) * r for k in range(segs)]
        rings.append(ring)
    if closed and len(rings) >= 3:
        rings_loop = rings + [rings[0]]
        faces: list[bmesh.types.BMFace] = []
        v_rings = [[bm.verts.new(p) for p in ring] for ring in rings[:-1]]
        v_rings_loop = v_rings + [bm.verts.new(p) for p in rings[-1]]
        # Actually reuse vertices cleanly across closed seams:
        bm.verts.ensure_lookup_table()
        for vr in v_rings_loop[len(v_rings):]:
            bm.verts.remove(vr)
        v_all = [[bm.verts.new(p) for p in ring] for ring in rings]
        for ri in range(len(v_all)):
            r0 = v_all[ri]
            r1 = v_all[(ri + 1) % len(v_all)]
            for si in range(segs):
                sn = (si + 1) % segs
                try:
                    faces.append(bm.faces.new((r0[si], r0[sn], r1[sn], r1[si])))
                except ValueError:
                    pass
        return faces
    return _holo_add_loft(bm, rings, cap_start=cap_ends, cap_end=cap_ends)


def _holo_add_torus(
    bm: bmesh.types.BMesh,
    major_r: float,
    minor_r: float,
    maj_segs: int = 32,
    tube_segs: int = 8,
    matrix: Matrix | None = None,
    arc_fraction: float = 1.0,
) -> list[bmesh.types.BMFace]:
    steps = max(4, int(maj_segs * arc_fraction))
    pts: list[Vector] = []
    for i in range(steps):
        ang = 2.0 * math.pi * arc_fraction * (i / float(steps))
        p = Vector((math.cos(ang) * major_r, math.sin(ang) * major_r, 0.0))
        if matrix is not None:
            p = matrix @ p
        pts.append(p)
    return _holo_add_tube(bm, pts, minor_r, segs=tube_segs, closed=(arc_fraction >= 0.999), cap_ends=(arc_fraction < 0.999))


def _holo_paint(bm: bmesh.types.BMesh, face_tags: list[tuple[list[bmesh.types.BMFace], tuple[float, float, float]]]) -> bpy.types.Mesh:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new("holo_tmp_me")
    bm.to_mesh(me)
    bm.free()
    vcol = me.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    # Build face index -> rgb lookup
    face_rgb = [(0.3, 0.95, 1.0)] * len(me.polygons)
    for flist, rgb in face_tags:
        for f in flist:
            if f.is_valid and 0 <= f.index < len(face_rgb):
                face_rgb[f.index] = rgb
    for p in me.polygons:
        c = (*face_rgb[p.index], 1.0)
        for li in p.loop_indices:
            vcol.data[li].color = c
    mat = get_or_create_mat("holo_mesh", (1.0, 1.0, 1.0, 1.0), 0.1, 0.25, emit_strength=1.5, use_vcol_emit=True, use_vcol_base=True)
    me.materials.append(mat)
    for p in me.polygons:
        p.material_index = 0
    return me


CC0_MODELS_DIR = Path(r"E:\GameProjects\FiveMinuteMore\.runtime\sign_assets_v3\cc0_models")


def _import_cc0_merged_mesh(filepath: Path, name: str) -> bpy.types.Object:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(filepath))
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not mesh_objs:
        raise RuntimeError(f"No MESH objects imported from {filepath}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.rotation_mode = "XYZ"
    for o in list(bpy.context.scene.objects):
        if o != obj:
            bpy.data.objects.remove(o, do_unlink=True)
    obj.data.materials.clear()
    return obj


def _normalize_mesh_center(obj: bpy.types.Object, scale_to: float, axis: str = "x") -> tuple[Vector, Vector]:
    vs = [v.co for v in obj.data.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    cen = (mn + mx) * 0.5
    idx = {"x": 0, "y": 1, "z": 2}[axis]
    span = max(mx[idx] - mn[idx], 1e-4)
    sc = scale_to / span
    for v in obj.data.vertices:
        v.co = (v.co - cen) * sc
    obj.data.update()
    vs2 = [v.co for v in obj.data.vertices]
    mn2 = Vector((min(v.x for v in vs2), min(v.y for v in vs2), min(v.z for v in vs2)))
    mx2 = Vector((max(v.x for v in vs2), max(v.y for v in vs2), max(v.z for v in vs2)))
    return mn2, mx2


def _finalize_holo_object(obj: bpy.types.Object, color_fn) -> None:
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(me)
    bm.free()

    while me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])
    vcol = me.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    verts = me.vertices
    loops = me.loops
    for p in me.polygons:
        for li in p.loop_indices:
            co = verts[loops[li].vertex_index].co
            r, g, b = color_fn(co, p)
            vcol.data[li].color = (max(0.0, min(1.0, r)), max(0.0, min(1.0, g)), max(0.0, min(1.0, b)), 1.0)

    me.materials.clear()
    me.materials.append(get_or_create_mat("holo_mesh", (1, 1, 1, 1), 0.1, 0.25, emit_strength=1.5, use_vcol_emit=True, use_vcol_base=True))
    for p in me.polygons:
        p.material_index = 0


def _mix_rgb(c0: tuple[float, float, float], c1: tuple[float, float, float], t: float) -> tuple[float, float, float]:
    t = max(0.0, min(1.0, t))
    return (c0[0] + (c1[0] - c0[0]) * t, c0[1] + (c1[1] - c0[1]) * t, c0[2] + (c1[2] - c0[2]) * t)


def _add_mesh_ribbon(bm: bmesh.types.BMesh, cols: list[list[Vector]]) -> list[bmesh.types.BMFace]:
    v_cols = [[bm.verts.new(p) for p in col] for col in cols]
    faces: list[bmesh.types.BMFace] = []
    for ci in range(len(v_cols) - 1):
        c0, c1 = v_cols[ci], v_cols[ci + 1]
        for ri in range(len(c0) - 1):
            try:
                faces.append(bm.faces.new((c0[ri], c1[ri], c1[ri + 1], c0[ri + 1])))
            except ValueError:
                pass
    return faces


def _build_holo_01_cc0_koi() -> bpy.types.Object:
    obj = _import_cc0_merged_mesh(CC0_MODELS_DIR / "BarramundiFish.glb", "holo_01_obj")
    # Weld UV splits cleanly & smooth-subdivide high-detail CC0 fish body
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00025)
    bm.to_mesh(obj.data)
    bm.free()

    sub = obj.modifiers.new("KoiSmooth", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 1
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=sub.name)

    # Orient snout (-Y) -> +X, tail (+Y) -> -X, dorsal (+Z) stays +Z (+90 deg around Z)
    obj.rotation_mode = "XYZ"
    obj.rotation_euler = (0.0, 0.0, math.pi * 0.5)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    mn, mx = _normalize_mesh_center(obj, 3.55, axis="x")
    # Graceful Koi lateral plumpness & subtle head arch
    for v in obj.data.vertices:
        v.co.y *= 1.24
        v.co.z *= 1.06
    obj.data.update()

    # Graft Cyberpunk 2077 flowing veil-tail ribbons, elongated dorsal crest, pectoral veils & barbels
    bm_fin = bmesh.new()
    fin_faces: list[bmesh.types.BMFace] = []
    GOLD = (1.0, 0.72, 0.22)
    CORAL = (1.0, 0.24, 0.54)
    CYAN = (0.30, 0.96, 1.0)

    # Double flowing translucent caudal veil-tail ribbons extending from x=-1.45 back to x=-3.10
    for lobe_sign in (-1.0, 1.0):
        cols: list[list[Vector]] = []
        for si in range(22):
            u = si / 21.0
            px = -1.42 - u * 1.72
            center_z = lobe_sign * (0.04 + 0.72 * (u ** 0.92)) + 0.14 * math.sin(u * 4.4)
            half_h = 0.09 + 0.42 * math.sin(min(1.0, u * 1.1) * math.pi * 0.78)
            wave_y = 0.16 * math.sin(u * 5.2 + lobe_sign * 0.8) * u
            col_pts: list[Vector] = []
            for ri in range(8):
                v_t = -1.0 + 2.0 * (ri / 7.0)
                py = wave_y + 0.06 * math.sin(u * 6.0 + v_t * 2.2) * u
                pz = center_z + v_t * half_h
                col_pts.append(Vector((px, py, pz)))
            cols.append(col_pts)
        fin_faces.extend(_add_mesh_ribbon(bm_fin, cols))

    # Elongated flowing dorsal silk ribbon along spine
    dorsal_cols: list[list[Vector]] = []
    for si in range(18):
        u = si / 17.0
        px = 0.62 - u * 1.95
        base_z = 0.52 - 0.34 * (u ** 1.3)
        crest_h = 0.44 * math.sin(max(0.05, min(0.98, u)) * math.pi) + 0.26 * (u ** 1.5)
        wave_y = 0.12 * math.sin(u * 5.5)
        col_pts = []
        for ri in range(5):
            r_t = ri / 4.0
            col_pts.append(Vector((px - r_t * 0.28 * u, wave_y * r_t, base_z + r_t * crest_h)))
        dorsal_cols.append(col_pts)
    fin_faces.extend(_add_mesh_ribbon(bm_fin, dorsal_cols))

    # Sweeping pectoral veil fins flaring gracefully left & right
    for side in (-1.0, 1.0):
        pec_cols: list[list[Vector]] = []
        for si in range(14):
            u = si / 13.0
            px = 0.78 - u * 1.48
            root_y = side * 0.24
            span_y = side * (0.28 + 0.78 * math.sin(min(1.0, u * 1.08) * math.pi * 0.72))
            base_z = -0.22 - 0.14 * u
            col_pts = []
            for ri in range(6):
                r_t = ri / 5.0
                py = root_y + span_y * r_t
                pz = base_z - 0.16 * r_t + 0.08 * math.sin(u * 5.0 + r_t * 2.0) * r_t
                col_pts.append(Vector((px - r_t * 0.26, py, pz)))
            pec_cols.append(col_pts)
        fin_faces.extend(_add_mesh_ribbon(bm_fin, pec_cols))

    # 4 Curved Koi Barbels from snout (+X ≈ +1.68)
    for side in (-1.0, 1.0):
        for pair, rad_s, droop in [(0, 1.0, 0.24), (1, 0.62, 0.38)]:
            pts = [
                Vector((1.62 - pair * 0.12, side * 0.11 * rad_s, -0.10)),
                Vector((1.84 - pair * 0.10, side * 0.24 * rad_s, -0.18 - droop * 0.4)),
                Vector((1.72 - pair * 0.16, side * 0.36 * rad_s, -0.24 - droop)),
            ]
            fin_faces.extend(_holo_add_tube(bm_fin, pts, [0.026, 0.018, 0.008], segs=6))

    fin_me = bpy.data.meshes.new("koi_fins_tmp")
    bm_fin.to_mesh(fin_me)
    bm_fin.free()
    fin_obj = bpy.data.objects.new("koi_fins_obj", fin_me)
    bpy.context.collection.objects.link(fin_obj)

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    fin_obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()

    def koi_color(co: Vector, _p) -> tuple[float, float, float]:
        # Veil tail & outer fin tips -> electric cyan-gold shimmer
        if co.x < -1.60 or abs(co.y) > 0.56 or co.z > 0.72:
            t_edge = max(0.0, min(1.0, max((-1.45 - co.x) / 1.4, (abs(co.y) - 0.38) / 0.65, (co.z - 0.52) / 0.55)))
            base_c = _mix_rgb((1.0, 0.42, 0.14), CORAL, 0.45)
            return _mix_rgb(base_c, CYAN, t_edge * 0.82)
        # Organic Kohaku crimson-magenta patches on fiery golden-orange body
        patch = math.sin(co.x * 2.5 + co.y * 2.1 + co.z * 1.4) + 0.35 * math.cos(co.x * 4.2 - co.y * 3.0)
        body_c = _mix_rgb((1.0, 0.52, 0.12), GOLD, max(0.0, min(1.0, (co.x + 1.4) / 3.0)))
        if co.z > -0.12 and patch > 0.25:
            return _mix_rgb(body_c, CORAL, min(1.0, (patch - 0.25) * 1.25))
        return body_c

    _finalize_holo_object(obj, koi_color)
    return obj


def _build_holo_02_cc0_whale() -> bpy.types.Object:
    obj = _import_cc0_merged_mesh(CC0_MODELS_DIR / "bronze_whale_statue" / "bronze_whale_statue_clean.gltf", "holo_02_obj")
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    bm.to_mesh(obj.data)
    bm.free()

    # Separate pedestal shell from floating whale sculpture cleanly
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.mesh.separate(type="LOOSE")
    shells = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    shells.sort(key=lambda o: min(v.co.z for v in o.data.vertices), reverse=True)
    whale = shells[0]
    for extra in shells[1:]:
        bpy.data.objects.remove(extra, do_unlink=True)
    whale.name = "holo_02_obj"

    sub = whale.modifiers.new("WhaleSubsurf", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 1
    bpy.ops.object.select_all(action="DESELECT")
    whale.select_set(True)
    bpy.context.view_layer.objects.active = whale
    bpy.ops.object.modifier_apply(modifier=sub.name)

    # Rotate +90 deg Z so whale nose (-Y) faces +X, tail fluke (+Y) points -X, dorsal (+Z) up
    whale.rotation_mode = "XYZ"
    whale.rotation_euler = (0.0, 0.0, math.pi * 0.5)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    _normalize_mesh_center(whale, 5.2, axis="x")

    def whale_color(co: Vector, _p) -> tuple[float, float, float]:
        # Electric ocean cyan underbelly -> aurora violet dorsal -> icy cyan flipper/fluke tips
        t_z = max(0.0, min(1.0, (co.z + 0.8) / 2.2))
        col = _mix_rgb((0.12, 0.94, 1.0), (0.78, 0.24, 1.0), t_z * 0.85)
        tip = max(0.0, min(1.0, max((abs(co.y) - 1.1) / 1.4, (-1.85 - co.x) / 0.85)))
        return _mix_rgb(col, (0.64, 0.98, 1.0), tip * 0.85)

    _finalize_holo_object(whale, whale_color)
    return whale


def _build_holo_03_cc0_gothic_oracle() -> bpy.types.Object:
    obj = _import_cc0_merged_mesh(CC0_MODELS_DIR / "gothic_statue" / "gothic_statue_clean.gltf", "holo_03_obj")
    cur_tris = sum(max(1, len(p.vertices) - 2) for p in obj.data.polygons)
    if cur_tris > 15500:
        dec = obj.modifiers.new("DecimateOracle", "DECIMATE")
        dec.ratio = 15500.0 / float(cur_tris)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=dec.name)

    # Gothic statue already faces -Y (+Z in Godot); scale height Z to 4.8m centered at origin
    mn, mx = _normalize_mesh_center(obj, 4.8, axis="z")

    # Add 2 concentric sacred cyber-halo rings behind the veiled crown (+Y in Blender -> -Z in Godot)
    bm_halo = bmesh.new()
    halo_z = mx.z - 0.58
    halo_y = 0.28
    rot_front = Matrix.Translation((0.0, halo_y, halo_z)) @ Euler((math.pi * 0.5, 0.0, 0.0)).to_matrix().to_4x4()
    _holo_add_torus(bm_halo, 0.92, 0.032, maj_segs=42, tube_segs=8, matrix=rot_front, arc_fraction=1.0)
    _holo_add_torus(bm_halo, 1.24, 0.024, maj_segs=48, tube_segs=8, matrix=rot_front, arc_fraction=1.0)
    for ti in range(12):
        ang = 2.0 * math.pi * ti / 12.0
        p0 = rot_front @ Vector((math.cos(ang) * 0.96, math.sin(ang) * 0.96, 0.0))
        p1 = rot_front @ Vector((math.cos(ang) * 1.20, math.sin(ang) * 1.20, 0.0))
        _bm_add_strut(bm_halo, p0, p1, 0.022)

    halo_me = bpy.data.meshes.new("oracle_halo_tmp")
    bm_halo.to_mesh(halo_me)
    bm_halo.free()
    halo_obj = bpy.data.objects.new("oracle_halo_obj", halo_me)
    bpy.context.collection.objects.link(halo_obj)

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    halo_obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()

    def oracle_color(co: Vector, _p) -> tuple[float, float, float]:
        # Halo rings & high crown rim -> blazing crimson-magenta; robes -> imperial cyber-gold
        if co.y > 0.14 and abs(co.z - halo_z) < 1.35 and (co.x * co.x + (co.z - halo_z) ** 2) > 0.62:
            return (1.0, 0.20, 0.50)
        t_h = max(0.0, min(1.0, (co.z + 2.4) / 4.8))
        base_g = _mix_rgb((1.0, 0.62, 0.12), (1.0, 0.92, 0.46), t_h)
        if co.z > mx.z - 0.36:
            return _mix_rgb(base_g, (1.0, 0.28, 0.56), 0.65)
        return base_g

    _finalize_holo_object(obj, oracle_color)
    return obj


def _build_holo_04_cc0_cyber_venus() -> bpy.types.Object:
    obj = _import_cc0_merged_mesh(CC0_MODELS_DIR / "marble_bust_01" / "marble_bust_01_clean.gltf", "holo_04_obj")
    mn, mx = _normalize_mesh_center(obj, 4.4, axis="z")

    # Compute exact eye-line position (~73% of height, frontmost Y on face center) for razor-accurate optic visor
    z_eye = mn.z + (mx.z - mn.z) * 0.725
    eye_verts = [v.co for v in obj.data.vertices if abs(v.co.z - z_eye) < 0.22 and v.co.y < 0.0]
    cx_eye = sum(v.x for v in eye_verts) / max(1, len(eye_verts)) if eye_verts else 0.0
    front_y = min(v.y for v in eye_verts) if eye_verts else -0.58

    bm_cyber = bmesh.new()
    # Curved wrap-around translucent cyber optic visor blade floating cleanly across both eyes
    visor_rings: list[list[Vector]] = []
    rad_v = 0.64
    cy_v = front_y + rad_v * 0.88
    for k in range(15):
        ang = math.radians(-74.0 + 148.0 * (k / 14.0))
        vx = cx_eye + math.sin(ang) * rad_v
        vy = cy_v - math.cos(ang) * (rad_v * 0.92)
        visor_rings.append([
            Vector((vx * 0.95, vy - 0.03, z_eye - 0.11)),
            Vector((vx * 1.03, vy - 0.07, z_eye - 0.11)),
            Vector((vx * 1.03, vy - 0.07, z_eye + 0.13)),
            Vector((vx * 0.95, vy - 0.03, z_eye + 0.13)),
        ])
    _holo_add_loft(bm_cyber, visor_rings, True, True)

    # Tilted orbital cyber crown halo hovering behind head
    m_crown = Matrix.Translation((cx_eye, 0.18, mx.z - 0.36)) @ Euler((math.radians(68.0), math.radians(-16.0), 0.0)).to_matrix().to_4x4()
    _holo_add_torus(bm_cyber, 1.08, 0.028, maj_segs=40, tube_segs=8, matrix=m_crown, arc_fraction=0.88)

    cyb_me = bpy.data.meshes.new("venus_cyber_tmp")
    bm_cyber.to_mesh(cyb_me)
    bm_cyber.free()
    cyb_obj = bpy.data.objects.new("venus_cyber_obj", cyb_me)
    bpy.context.collection.objects.link(cyb_obj)

    n_bust_polys = len(obj.data.polygons)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    cyb_obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()

    def venus_color(co: Vector, poly) -> tuple[float, float, float]:
        if poly.index >= n_bust_polys:
            return (1.0, 0.18, 0.66)
        t_z = max(0.0, min(1.0, (co.z + 2.2) / 4.4))
        return _mix_rgb((0.20, 0.88, 1.0), (0.64, 0.98, 1.0), t_z)

    _finalize_holo_object(obj, venus_color)
    return obj


def build_all_3d_holograms(manifest: dict[str, Any]) -> None:
    specs = [
        ("holo_01", "H01 龍門巨鯉 · CC0 High-Detail Cyber Veil-Tail Koi", _build_holo_01_cc0_koi),
        ("holo_02", "H02 浮港天鯨 · CC0 High-Detail Sky Whale", _build_holo_02_cc0_whale),
        ("holo_03", "H03 圣殿神像 · CC0 Gothic Shrine Oracle + Halo", _build_holo_03_cc0_gothic_oracle),
        ("holo_04", "H04 霓虹神像 · CC0 Classical Cyber Venus + Visor", _build_holo_04_cc0_cyber_venus),
    ]
    for hid, title, builder in specs:
        obj = builder()
        w, h, d, tris = join_and_center_export([obj], OUT_DIR / f"{hid}.glb", center_y=True)
        manifest["assets"][hid] = {
            "category": "hologram_3d",
            "title": title,
            "path": f"res://art/chapter18_air_chase/models/{hid}.glb",
            "size": [w, h, d],
            "tris": tris,
        }
        print(f"EXPORTED {hid}: size=({w}, {h}, {d}) tris={tris}")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    m_path = OUT_DIR / "signs_manifest.json"
    only = os.environ.get("BUILD_ONLY", "").strip().lower()
    if only == "holo" and m_path.exists():
        manifest = json.loads(m_path.read_text(encoding="utf-8"))
        build_all_3d_holograms(manifest)
    else:
        manifest = {"generator": "Procedural Signs 2.0.2 + Blender 5.2 (Video-Style V5)", "assets": {}}
        build_all_neon_signs(manifest)
        build_all_channel_signs(manifest)
        build_all_rigs(manifest)
        build_all_3d_holograms(manifest)
    m_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"DONE: {len(manifest['assets'])} GLBs written to {OUT_DIR}")


if __name__ == "__main__":
    main()
