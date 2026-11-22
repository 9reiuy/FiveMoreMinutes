"""Rebuild the tutorial's articulated CRT, enamel atlas and pixel expressions."""
from collections import defaultdict
import json
import math
from pathlib import Path
import random
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFont


DEST = Path(__file__).resolve().parents[1] / "art/story/tutorial/ceiling_terminal"
DEST.mkdir(parents=True, exist_ok=True)
TILE = 64
ATLAS_SIZE = 256
paint = Image.new("RGB", (ATLAS_SIZE, ATLAS_SIZE))
palette = {
    "ivory": "#c6c6b2", "light": "#dfe0cd", "grey": "#83958d", "edge": "#64736e",
    "steel": "#47565a", "rubber": "#252c30", "silver": "#a4b1ac", "brass": "#c69a4a",
    "stripe": "#d3a94f", "vents": "#697d75", "plate": "#354447", "keys": "#354447",
    "service": "#a5afa0", "number": "#c6c6b2", "orange": "#f0773b", "black": "#171f21",
}
tiles = {}
font = ImageFont.load_default(size=9)
rng = random.Random(107)
for i, (name, base) in enumerate(palette.items()):
    ox, oy = (i % 4) * TILE, (i // 4) * TILE
    tile = Image.new("RGB", (TILE, TILE), base)
    d = ImageDraw.Draw(tile)
    rgb = tile.getpixel((0, 0))
    for _ in range(64):
        x, y = rng.randrange(2, 62), rng.randrange(2, 62)
        change = rng.choice((-12, -8, -5, 5, 9))
        d.line((x, y, x+rng.choice((0, 0, 1, 2)), y), fill=tuple(max(0, min(255, c+change)) for c in rgb))
    if name == "stripe":
        for x in range(-64, 90, 22):
            d.polygon([(x, 0), (x+10, 0), (x+50, 63), (x+40, 63)], fill="#363c3b")
    elif name == "vents":
        d.rectangle((3, 3, 60, 60), outline="#909f92")
        for y in range(11, 56, 7):
            for x1, x2 in [(8, 29), (34, 55)]:
                d.line((x1, y, x2, y), fill="#233135", width=3)
                d.line((x1, y+2, x2, y+2), fill="#a8b2a3")
    elif name in ("plate", "service", "number"):
        ink = "#c6cfbd" if name == "plate" else "#435252"
        d.rectangle((3, 3, 60, 60), outline=ink)
        for x in (7, 56):
            for y in (7, 56):
                d.point((x, y), fill="#1c2729")
        if name == "plate":
            d.text((9, 12), "OHI", font=ImageFont.load_default(size=16), fill=ink)
            d.line((10, 32, 51, 32), fill="#e48b47", width=2)
            d.text((10, 35), "VT-09", font=font, fill=ink)
            for x in range(10, 49, 3):
                d.line((x, 49, x, 52), fill=ink)
        elif name == "number":
            d.text((9, 8), "09", font=ImageFont.load_default(size=28), fill=ink)
            d.line((10, 41, 51, 41), fill="#b77540", width=3)
            d.text((10, 45), "OHI / VT", font=font, fill=ink)
        else:
            d.polygon([(32, 10), (47, 32), (17, 32)], outline="#956931", width=2)
            d.line((33, 15, 28, 22, 34, 22, 30, 27), fill=ink, width=2)
            for y, end in [(40, 49), (44, 40), (48, 46)]:
                d.line((14, y, end, y), fill=ink)
    elif name == "keys":
        for row in range(4):
            for col in range(9):
                x, y = 3+col*6, 4+row*14
                d.rectangle((x, y, x+4, y+10), fill="#62736e")
                d.line((x, y, x+3, y), fill="#9aa89a")
                d.point((x+2, y+3), fill="#bac2af")
    paint.paste(tile, (ox, oy))
    tiles[name] = (ox, oy)
paint.save(DEST / "monitor_enamel.png")

# The faces use the same 12px bitmap font as the interactive OHI check-in.
face_font = ImageFont.truetype(str(DEST.parents[3] / "assets/fonts/fusion_pixel/fusion-pixel-12px-proportional-zh_hans.ttf"), 12)
faces = Image.new("L", (48*3, 34))
ink = ImageDraw.Draw(faces)
ink.fontmode = "1"
for idx, expression in enumerate(("(^_^)", "(-_-)", "(^o^)")):
    left, top, right, bottom = ink.textbbox((0,0), expression, font=face_font)
    pen = (idx*48 + (48-right+left)//2-left, (34-bottom+top)//2-top)
    ink.text(pen, expression, font=face_font, fill=255)
faces.save(DEST / "terminal_faces.png")


class Shell:
    def __init__(self):
        self.pos, self.norm, self.uv, self.index = [], [], [], []

    def face(self, points, exterior, finish, uv=None):
        pts = np.asarray(points, dtype=float)
        n = np.cross(pts[1]-pts[0], pts[2]-pts[0])
        n /= np.linalg.norm(n)
        if uv is None:
            # Use about 32 painted texels per metre on broad unprinted surfaces.
            axes = [(2, 1), (0, 2), (0, 1)][np.argmax(abs(n))]
            coord = pts[:, axes]
            uv = np.clip((coord-coord.mean(axis=0))*.49+.5, 0, 1)
        else:
            uv = np.array(uv)
        if np.dot(n, exterior) < 0:
            n, pts, uv = -n, pts[::-1], uv[::-1]
        offset = len(self.pos)
        self.pos.extend(pts)
        self.norm.extend([n]*len(pts))
        self.uv.extend((np.array(tiles[finish])+2+uv*(TILE-5))/ATLAS_SIZE)
        for k in range(1, len(pts)-1):
            self.index.extend((offset, offset+k, offset+k+1))


meshes = defaultdict(Shell)


def octagon(w, h, cut):
    x, y = w/2, h/2
    return np.array([(-x+cut, -y), (x-cut, -y), (x, -y+cut), (x, y-cut),
                     (x-cut, y), (-x+cut, y), (-x, y-cut), (-x, -y+cut)])


def casing(part, center, levels, finish, cap=None):
    """Stack clipped rectangular profiles along Z, including angled shoulders and back cap."""
    obj = meshes[part]
    rings = []
    for z, w, h, bevel in levels:
        xy = octagon(w, h, bevel)
        rings.append(np.c_[xy, np.full(8, z)]+center)
    obj.face(rings[0], (0, 0, -1), finish)
    for a, b in zip(rings, rings[1:]):
        for k in range(8):
            j = (k+1) % 8
            pts = np.array([a[k], a[j], b[j], b[k]])
            out = pts.mean(axis=0)-center
            out[2] = 0
            obj.face(pts, out, finish)
    obj.face(rings[-1], (0, 0, 1), cap or finish)


def block(part, xyz, dims, finish, bevel=.025):
    w, h, depth = dims
    cut = min(bevel, w*.19, h*.19)
    lip = min(cut*.55, depth*.2)
    casing(part, xyz, [(-depth/2, w-lip*2, h-lip*2, cut*.5),
                       (-depth/2+lip, w, h, cut), (depth/2-lip, w, h, cut),
                       (depth/2, w-lip*2, h-lip*2, cut*.5)], finish)


def plate(part, center, right, up, finish):
    c, u, v = map(np.asarray, (center, right, up))
    meshes[part].face([c-u+v, c+u+v, c+u-v, c-u-v], np.cross(u, v), finish,
                      [(0, 0), (1, 0), (1, 1), (0, 1)])


def tube(part, path, radius, finish, sides=8):
    pts = np.array(path, dtype=float)
    rings = []
    for i, c in enumerate(pts):
        tangent = pts[min(i+1, len(pts)-1)] - pts[max(i-1, 0)]
        tangent /= np.linalg.norm(tangent)
        guide = (0, 0, 1) if abs(tangent[2]) < .92 else (0, 1, 0)
        u = np.cross(tangent, guide)
        u /= np.linalg.norm(u)
        v = np.cross(tangent, u)
        rings.append([c+radius*(u*math.cos(2*math.pi*j/sides)+v*math.sin(2*math.pi*j/sides))
                      for j in range(sides)])
    obj = meshes[part]
    obj.face(rings[0], pts[0]-pts[1], finish)
    obj.face(rings[-1], pts[-1]-pts[-2], finish)
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for j in range(sides):
            k = (j+1) % sides
            poly = np.array([a[j], a[k], b[k], b[j]])
            obj.face(poly, poly.mean(axis=0)-(pts[i]+pts[i+1])*.5, finish)


def bearing(part, x, y, z, radius):
    # Dark separator, cast cover, recessed steel race, concentric axle and four fasteners.
    for back, front, scale, coat in [(-.28, .18, 1, "steel"), (-.21, .23, .96, "ivory"),
                                     (.23, .25, .77, "rubber"), (.25, .278, .63, "grey"),
                                     (.278, .29, .37, "steel"), (.29, .30, .22, "silver")]:
        tube(part, [(x,y,z+back), (x,y,z+front)], radius*scale, coat, 16)
    for angle in (45, 135, 225, 315):
        a = math.radians(angle)
        cx, cy = x+radius*.83*math.cos(a), y+radius*.83*math.sin(a)
        tube(part, [(cx,cy,z+.228), (cx,cy,z+.246)], .023, "steel", 6)


# Telescopic lift and a pair of boxed, pivoting links. The links have separate local pivots.
block("Lift", (0,.42,-.016), (.38,1.13,.36), "steel", .05)
for x in (-.24,.24):
    tube("Lift", [(x,.09,-.03),(x,1.24,-.03)], .047, "silver")
block("Lift", (0,.13,0), (.59,.28,.48), "grey", .06)
bearing("Shoulder", 0,0,0,.315)
block("Shoulder", (.88,0,-.025), (1.48,.30,.38), "steel", .08)
block("Shoulder", (.90,.015,.029), (1.39,.25,.40), "ivory", .09)
block("Shoulder", (.86,.13,.028), (.71,.065,.32), "light")
plate("Shoulder", (.87,.01,.232), (.308,0,0), (0,.081,0), "number")
for x in (.38,1.40):
    block("Shoulder", (x,0,.04), (.075,.30,.39), "grey")
tube("Shoulder", [(.10,-.08,-.16),(.22,-.27,-.19),(.52,-.32,-.18),
                  (1.35,-.29,-.18),(1.63,-.13,-.12)], .045, "rubber")
bearing("Elbow", 0,0,0,.31)
block("Elbow", (0,-.61,-.02), (.39,.89,.39), "ivory", .07)
block("Elbow", (0,-.57,.165), (.26,.54,.095), "light", .045)
plate("Elbow", (0,-.51,.216), (.085,0,0), (0,.117,0), "service")
for y in (-.28,-.335,-.92):
    block("Elbow", (0,y,.002), (.42,.05,.42), "rubber")
for x in (-.135,.135):
    tube("Elbow", [(x,-.87,-.02),(x,-1.27,-.02)], .061, "silver")
block("Elbow", (0,-1.075,-.018), (.33,.19,.34), "grey")
tube("Elbow", [(.16,-.16,-.10),(.30,-.31,-.12),(.30,-.72,-.15),
               (.24,-1.00,-.12),(.17,-1.12,-.09)], .041, "rubber")
bearing("Wrist", 0,0,0,.225)
# A short clevis holds the tube by the circular trunnion moulded into its right side.
tilt_pin = (-.38, .105, .18)
case_pin = (.945, .02, -.30)
case_scale = .76
block("Wrist", (-.17,.03,.025), (.42,.24,.35), "grey", .05)
block("Wrist", (-.23,.07,.13), (.20,.30,.30), "ivory", .045)
plate("Wrist", (-.20,.07,.288), (.073,0,0), (0,.047,0), "stripe")
for x0,x1,radius,finish in [(-.38,-.32,.105,"steel"),(-.32,-.16,.15,"grey"),
                             (-.16,-.14,.126,"rubber"),(-.14,-.115,.092,"silver")]:
    tube("Wrist", [(x0,tilt_pin[1],tilt_pin[2]), (x1,tilt_pin[1],tilt_pin[2])], radius, finish, 14)

# CRT origin is the centre of the glass. The deep tail, octagonal front surround,
# broad chin and projecting keyboard shelf stay readable even at room-camera distance.
p = "Terminal"
casing(p, (0,-.015,0), [(-.94,1.12,.85,.13),(-.79,1.38,1.10,.14),
                         (-.38,1.78,1.38,.15),(-.10,1.84,1.42,.105)], "grey")
casing(p, (0,-.075,0), [(-.21,1.84,1.53,.11),(-.04,1.84,1.53,.09),
                         (.038,1.76,1.45,.088)], "grey")
# Frame is built from open rings: the curved tube seats in a continuous recessed rubber lip.
def surround():
    levels = [(1.69,1.19,.083,.040,"edge"),(1.66,1.16,.081,.077,"light"),
              (1.59,1.10,.073,.078,"rubber"),(1.54,1.065,.066,.043,"black")]
    for a,b in zip(levels,levels[1:]):
        outer, inner = octagon(*a[:3]), octagon(*b[:3])
        for i in range(8):
            j=(i+1)%8
            meshes[p].face([(*outer[i],a[3]),(*outer[j],a[3]),(*inner[j],b[3]),(*inner[i],b[3])],
                           (0,0,1),a[4])
surround()
block(p, (0,-.665,.04), (1.72,.22,.15), "grey", .035)
plate(p, (-.53,-.663,.117), (.23,0,0), (0,.068,0), "plate")
plate(p, (.38,-.66,.118), (.33,0,0), (0,.068,0), "vents")
for x in (-.60,-.47):
    block(p, (x,-.648,.129), (.063,.031,.027), "orange", .006)
deck_start = len(meshes[p].pos)
block(p, (0,-.825,.18), (1.79,.16,.68), "edge", .065)
block(p, (0,-.767,.21), (1.73,.118,.62), "grey", .045)
plate(p, (-.13,-.698,.22), (.62,0,0), (0,0,-.205), "keys")
for x in (.59,.73):
    block(p, (x,-.699,.25), (.107,.055,.15), "orange" if x==.59 else "steel", .014)
block(p, (0,-.822,.52), (1.54,.028,.04), "rubber", .009)
# The front lip slopes towards a standing operator, leaving the keycaps exposed.
tilt = math.radians(14)
deck_basis = np.array([(1,0,0),(0,math.cos(tilt),-math.sin(tilt)),(0,math.sin(tilt),math.cos(tilt))])
hinge = np.array((0,-.76,-.08))
for vertex in range(deck_start,len(meshes[p].pos)):
    meshes[p].pos[vertex] = hinge + deck_basis @ (meshes[p].pos[vertex]-hinge)
    meshes[p].norm[vertex] = deck_basis @ meshes[p].norm[vertex]
for side in (-1,1):
    block(p, (side*.907,-.07,-.206), (.055,.88,.37), "edge", .025)
    plate(p, (side*.937,-.092,-.208), (0,0,-side*.14), (0,.35,0), "vents")
    tube(p, [(side*.873,.02,-.30),(side*.956,.02,-.30)], .115, "steel", 12)
    plate(p, (side*.932,.32,-.23), (0,0,-side*.132), (0,.092,0), "service")
plate(p, (0,.704,-.23), (.57,0,0), (0,0,-.105), "vents")
plate(p, (0,-.015,-.942), (-.39,0,0), (0,.25,0), "vents")
tube(p, [(.65,-.57,-.37),(.69,-.83,-.41),(.47,-.96,-.46),(.20,-.94,-.52),
         (.04,-.74,-.61),(.02,-.60,-.63)], .034, "rubber")


binary = bytearray()
doc = {"asset":{"version":"2.0","generator":"FiveMinuteMore / OHI ceiling terminal"},
       "scene":0,"scenes":[{"nodes":[0]}],"nodes":[],"meshes":[],"bufferViews":[],"accessors":[],
       "images":[{"bufferView":0,"mimeType":"image/png","name":"Enamel"}],"textures":[{"sampler":0,"source":0}],
       "samplers":[{"magFilter":9728,"minFilter":9984,"wrapS":33071,"wrapT":33071}],
       "materials":[{"name":"OHI painted enamel","pbrMetallicRoughness":{
           "baseColorTexture":{"index":0},"metallicFactor":0.04,"roughnessFactor":0.81}}]}
binary.extend((DEST / "monitor_enamel.png").read_bytes())
doc["bufferViews"].append({"buffer":0,"byteOffset":0,"byteLength":len(binary)})


def accessor(data, kind, index=False):
    array = np.array(data, dtype="<u2" if index else "<f4")
    binary.extend(b"\0"*(-len(binary)%4))
    entry = {"buffer":0,"byteOffset":len(binary),"byteLength":array.nbytes}
    if index or kind in ("VEC2","VEC3"):
        entry["target"] = 34963 if index else 34962
    binary.extend(array.tobytes())
    acc = {"bufferView":len(doc["bufferViews"]),"componentType":5123 if index else 5126,
           "count":len(array),"type":kind}
    if kind=="SCALAR" and not index:
        acc.update(min=[float(array.min())],max=[float(array.max())])
    elif kind=="VEC3":
        acc.update(min=array.min(axis=0).tolist(),max=array.max(axis=0).tolist())
    doc["bufferViews"].append(entry)
    doc["accessors"].append(acc)
    return len(doc["accessors"])-1


nodes = {}
for name,parent,offset in [
    ("CeilingTerminal",None,None),
    ("Lift","CeilingTerminal",(-.64,2.885,-.285)),("Shoulder","Lift",(0,0,0)),
    ("Elbow","Shoulder",(1.77,0,.36)),("Wrist","Elbow",(0,-1.23,.055)),
    ("TiltAxle","Wrist",tilt_pin),("Terminal","TiltAxle",tuple(-case_scale * c for c in case_pin))]:
    node = {"name":name}
    nodes[name] = len(doc["nodes"])
    if parent is not None:
        doc["nodes"][nodes[parent]].setdefault("children",[]).append(nodes[name])
        node["translation"] = offset
    if name == "Terminal":
        node["scale"] = [case_scale] * 3
    if name in meshes:
        geo = meshes[name]
        attrs = {"POSITION":accessor(geo.pos,"VEC3"),"NORMAL":accessor(geo.norm,"VEC3"),
                 "TEXCOORD_0":accessor(geo.uv,"VEC2")}
        node["mesh"] = len(doc["meshes"])
        doc["meshes"].append({"name":name+"Casting","primitives":[{
            "attributes":attrs,"indices":accessor(geo.index,"SCALAR",True),"material":0}]})
    doc["nodes"].append(node)


def motor(start, end, progress):
    """Distance travelled by a motor with a constant-speed run and short braking ramps."""
    t = max(0., min(1., (progress-start)/(end-start)))
    ramp = .18
    if t < ramp:
        return t*t/(2*ramp*(1-ramp))
    if t > 1-ramp:
        return 1-(1-t)**2/(2*ramp*(1-ramp))
    return (t-.5*ramp)/(1-ramp)


def hinge(axis, degrees):
    half = math.radians(degrees)*.5
    return (*[v*math.sin(half) for v in axis], math.cos(half))


def pose(p):
    # The folded carriage leaves the overhead pocket behind the north fascia.
    # Headroom over the wall and clearance under the lip both exist at y=3.62.
    lift_y = 5.30 - 1.68*motor(0, .23, p) - .735*motor(.36, .50, p)
    lift_z = -1.285 + motor(.22, .38, p)
    shoulder = 8 - 15*motor(.49, .65, p)
    elbow = -82 + 91*motor(.60, .845, p)
    pitch = -77 + 55*motor(.85, 1, p)
    z = (0,0,1)
    return [(-.64,lift_y,lift_z),hinge(z,shoulder),hinge(z,elbow),
            hinge(z,-shoulder-elbow),hinge((1,0,0),pitch)]


tracks = [(nodes["Lift"],"translation")] + [
    (nodes[name],"rotation") for name in ("Shoulder","Elbow","Wrist","TiltAxle")]
for (which,prop),value in zip(tracks,pose(1)):
    doc["nodes"][which][prop] = list(value)
doc["animations"] = []
for clip,duration,reverse in [("Deploy",2.94,False),("Retract",2.65,True)]:
    steps=100
    times=np.linspace(0,duration,steps+1)
    keys=[pose(1-t if reverse else t) for t in np.linspace(0,1,steps+1)]
    time_id=accessor(times,"SCALAR")
    channels,samplers=[],[]
    for i,(which,prop) in enumerate(tracks):
        output=accessor([row[i] for row in keys],"VEC3" if prop=="translation" else "VEC4")
        # Animation outputs are CPU data, unlike mesh vertex attribute buffers.
        doc["bufferViews"][doc["accessors"][output]["bufferView"]].pop("target",None)
        samplers.append({"input":time_id,"output":output,"interpolation":"LINEAR"})
        channels.append({"sampler":i,"target":{"node":which,"path":prop}})
    doc["animations"].append({"name":clip,"channels":channels,"samplers":samplers})
binary.extend(b"\0"*(-len(binary)%4))
doc["buffers"]=[{"byteLength":len(binary)}]
meta=json.dumps(doc,separators=(",",":")).encode()
meta+=b" "*(-len(meta)%4)
glb=struct.pack("<4sII",b"glTF",2,28+len(meta)+len(binary))
glb+=struct.pack("<I4s",len(meta),b"JSON")+meta+struct.pack("<I4s",len(binary),b"BIN\0")+binary
(DEST / "ceiling_terminal.glb").write_bytes(glb)
print(f"{len(meshes)} rigid castings, {sum(len(s.index)//3 for s in meshes.values())} triangles, {len(glb):,} bytes")
