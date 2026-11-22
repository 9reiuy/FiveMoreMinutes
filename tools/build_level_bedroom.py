"""Build the cutaway bedroom in Godot metres, using the portrait room's embedded CC0 scans."""
from collections import defaultdict
import copy
import json
import math
from pathlib import Path
import random
import struct

import numpy as np

ART = Path(__file__).resolve().parents[1] / "art/preview/portrait_bedroom"
source = (ART / "portrait_bedroom.glb").read_bytes()
header_len = struct.unpack_from("<I", source, 12)[0]
old = json.loads(source[20:20 + header_len])
old_binary = memoryview(source)[28 + header_len:]
blob = bytearray()
doc = dict(asset=dict(version="2.0", generator="FiveMinuteMore bedroom workshop"),
           scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[], materials=[], images=[],
           samplers=old["samplers"], textures=old["textures"], bufferViews=[], accessors=[])
if "extensionsUsed" in old:
    doc["extensionsUsed"] = old["extensionsUsed"]


def view(data, target=None):
    blob.extend(b"\0" * (-len(blob) % 4))
    entry = dict(buffer=0, byteOffset=len(blob), byteLength=len(data))
    if target:
        entry["target"] = target
    blob.extend(data)
    doc["bufferViews"].append(entry)
    return len(doc["bufferViews"]) - 1


for im in old["images"]:
    src = old["bufferViews"][im["bufferView"]]
    ofs = src.get("byteOffset", 0)
    doc["images"].append(dict(im, bufferView=view(old_binary[ofs:ofs + src["byteLength"]])))

palette = {m["name"]: m for m in old["materials"]}


def linear(code):
    def one(i):
        c = int(code[i:i + 2], 16) / 255.
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
    return [one(i) for i in (0, 2, 4)]


def finish(name, color, surface=None, rough=.86, metal=0., glow=None):
    mat = copy.deepcopy(palette[surface]) if surface else {"pbrMetallicRoughness": {}}
    mat["name"] = name
    pbr = mat["pbrMetallicRoughness"]
    pbr.update(baseColorFactor=linear(color) + [1], metallicFactor=metal, roughnessFactor=rough)
    if glow:
        mat["emissiveFactor"] = linear(glow)
    doc["materials"].append(mat)
    return len(doc["materials"]) - 1


board = "Smoked floorboards"
weave = "Woven midnight runner"
cotton = "Indigo mattress ticking"
paint = "Indigo mineral paint"
floor_wood = [finish("Floor oak " + str(i), col, board, .81) for i, col in enumerate(
    ["897764", "82705e", "8a7969", "7e7060", "908071", "857562"])]
wall = finish("Mineral wall", "737079", paint)
ceiling = finish("Ceiling plaster", "565361", paint)
wall_border = finish("Oiled ash joinery", "63564d", board)
black = finish("Top_Black", "000000")
doc["materials"][black]["extensions"] = {"KHR_materials_unlit": {}}
if "KHR_materials_unlit" not in doc.setdefault("extensionsUsed", []):
    doc["extensionsUsed"].append("KHR_materials_unlit")
gaps = finish("Board and joinery recess", "24252c")
ward = finish("Stained wardrobe oak", "5d5b63", board, .84)
ward_edge = finish("Wardrobe stiles", "80757a", board, .81)
louvre = finish("Planed louvre faces", "9d9390", board, .86)
louvre_lip = finish("Burnished blade nose", "a79e9b", board, .78)
louvre_dark = finish("Louvre underside", "49474e", board, .93)
desk_wood = finish("Worktop walnut", "ae8058", board, .72)
veneer = finish("Desk veneer", "94704e", board)
lightwood = finish("Edge veneer", "bea07a", board)
hardware = finish("Dark brushed steel", "464950", rough=.66, metal=.32)
brass = finish("Dull brass", "a89569", rough=.61, metal=.34)
shell = finish("Warm grey computer ABS", "b2a999", rough=.76)
lip = finish("CRT warm bezel", "d0c4a9", rough=.69)
key = finish("Graphite keys", "454651")
key_light = finish("Letter keys", "8a8478")
rubber = finish("Rubber and cables", "34323a")
phosphor = finish("CRT phosphor", "cadee4", rough=.4, glow="a5e7fb")
led = finish("Power pilot", "9ac8a8", glow="a5d9b4")
frame = finish("Window enamel", "9c9c96", board, .75)
futon = finish("Futon cotton ticking", "b7ac8c", cotton)
linen = finish("Olive quilt", "798353", weave)
fold = finish("Quilt turned edge", "919972", weave)
stitch = finish("Quilt binding", "a7a884", cotton)
for fabric_finish in (linen, fold, stitch):
    doc["materials"][fabric_finish]["normalTexture"]["scale"] = .30
pillow = finish("Unbleached pillow", "ddcdb0", cotton)
rush = finish("Woven bed mat", "908262", weave)
chair_cloth = finish("Chair seat", "605f54", weave)
shade = finish("Roman shade linen", "b4a98d", weave)
amber = finish("Amber apothecary bottle", "9b6537", rough=.46)
label = finish("Bottle paper label", "d9c9a1", cotton)
bottle_lid = finish("Blue lacquer joinery", "a6a198", rough=.61)


class Surface:
    def __init__(self):
        self.pos, self.norm, self.uv, self.idx = [], [], [], []

    def polygon(self, points, wanted, uv=None, normals=None):
        points = np.asarray(points)
        norm = np.cross(points[1] - points[0], points[2] - points[0])
        if np.linalg.norm(norm) < 1e-9:
            return
        if np.dot(norm, wanted) < 0:
            points = points[::-1]
            if uv is not None:
                uv = uv[::-1]
            if normals is not None:
                normals = normals[::-1]
            norm = -norm
        norm /= np.linalg.norm(norm)
        if uv is None:
            axes = [(2, 1), (0, 2), (0, 1)][np.argmax(np.abs(norm))]
            uv = points[:, axes] / 4
        first = len(self.pos)
        self.pos.extend(points)
        self.norm.extend([norm] * len(points) if normals is None else normals)
        self.uv.extend(uv)
        for i in range(1, len(points) - 1):
            self.idx.extend((first, first + i, first + i + 1))


parts = defaultdict(lambda: defaultdict(Surface))
translations = {}
scales = {}
UP = np.array((0., 1., 0.))


def unit(a):
    return a / max(1e-8, np.linalg.norm(a))


def box(part, center, dims, mat, bevel=0., tilt=0., yaw=0.):
    """Bevel the cap, corner and vertical arrises; retain a flat middle for the silhouette."""
    center = np.array(center)
    a, h, b = np.asarray(dims) / 2
    r = min(bevel, a * .42, h * .48, b * .42)
    sx, cx = math.sin(tilt), math.cos(tilt)
    sy, cy = math.sin(yaw), math.cos(yaw)
    basis = np.array([(cy, sy*sx, sy*cx), (0, cx, -sx), (-sy, cy*sx, cy*cx)])

    def rim(ax, bz, y, chamfer):
        if chamfer == 0:
            coords = [(-ax,-bz), (ax,-bz), (ax,bz), (-ax,bz)]
        else:
            t = chamfer
            coords = [(-ax+t,-bz),(ax-t,-bz),(ax,-bz+t),(ax,bz-t),
                      (ax-t,bz),(-ax+t,bz),(-ax,bz-t),(-ax,-bz+t)]
        return np.array([center + basis @ (x, y, z) for x, z in coords])

    rings = ([rim(a,b,-h,0), rim(a,b,h,0)] if r < .0001 else
             [rim(a-r,b-r,-h,r*.44), rim(a,b,-h+r,r), rim(a,b,h-r,r), rim(a-r,b-r,h,r*.44)])
    mesh = parts[part][mat]
    mesh.polygon(rings[0], -basis[:,1])
    mesh.polygon(rings[-1], basis[:,1])
    for lo, hi in zip(rings,rings[1:]):
        for i in range(len(lo)):
            j = (i+1) % len(lo)
            points = [lo[i],lo[j],hi[j],hi[i]]
            mesh.polygon(points, np.mean(points,axis=0)-center)


def rod(part, start, end, radius, mat, sides=10, end_radius=None):
    start, end = np.array(start, float), np.array(end, float)
    axis = unit(end - start)
    x = unit(np.cross(axis, UP if abs(axis[1]) < .92 else (1.,0.,0.)))
    z = np.cross(axis,x)
    circle = [math.cos(a)*x + math.sin(a)*z for a in np.arange(sides)*math.tau/sides]
    near = [start + n*radius for n in circle]
    far = [end + n*(radius if end_radius is None else end_radius) for n in circle]
    mesh = parts[part][mat]
    for i in range(sides):
        j = (i+1) % sides
        mesh.polygon([near[i],near[j],far[j],far[i]],circle[i]+circle[j])
    mesh.polygon(near,-axis)
    mesh.polygon(far,axis)


def fabric(part, mat, x0, x1, z0, z1, cols, rows, height):
    mesh = parts[part][mat]
    grid = [[np.array([x,height(x,z),z]) for x in np.linspace(x0,x1,cols+1)]
            for z in np.linspace(z0,z1,rows+1)]
    def normal(x,z):
        dx = (height(x+.002,z)-height(x-.002,z))/.004
        dz = (height(x,z+.002)-height(x,z-.002))/.004
        return unit(np.array([-dx,1.,-dz]))
    for iz in range(rows):
        for ix in range(cols):
            points = [grid[j][i] for j,i in [(iz,ix),(iz+1,ix),(iz+1,ix+1),(iz,ix+1)]]
            mesh.polygon(points,UP,normals=[normal(p[0],p[2]) for p in points])
    return grid


def edge_strip(part, outside, mat, y_bottom):
    for a,b in zip(outside,outside[1:]):
        down_a,down_b = a.copy(),b.copy()
        down_a[1],down_b[1] = y_bottom,y_bottom
        points = [a,b,down_b,down_a]
        parts[part][mat].polygon(points, np.cross(-UP,b-a))


# A horizontal section through the camera-facing wall exposes the room.
W, D, H = 4.26, 2.63, 2.55
box("TopBlack",(0,-.139,0),(2*W+.32,.25,2*D+.22),black)
box("Floorboards",(0,-.021,0),(2*W,.04,2*D),gaps)
rng = random.Random(1903)
z = -D
while z < D-.01:
    depth = min(.174,D-z)
    x = -W
    first = True
    while x < W-.005:
        length = min(rng.uniform(.46,2.15) if first else rng.uniform(1.78,3.06),W-x)
        if 0 < W-x-length < .31:
            length = W-x
        box("Floorboards",(x+length/2,.004,z+depth/2),(length-.003,.014,depth-.003),rng.choice(floor_wood))
        first = False
        x += length
    z += depth

wx0, wx1, sill, head = .62, 3.98, .82, 2.41
def rear(x0,x1,y0,y1):
    box("NorthWall",((x0+x1)/2,(y0+y1)/2,-2.71),(x1-x0,y1-y0,.16),wall)
    box("TopBlack",((x0+x1)/2,(y0+y1)/2,-2.797),(x1-x0,y1-y0,.014),black)
rear(-W-.10,wx0,0,H)
rear(wx1,W+.10,0,H)
rear(wx0,wx1,0,sill)
rear(wx0,wx1,head,H)
box("NorthWall",(0,.102,-2.619),(W*2,.20,.055),wall_border,.009)
box("NorthWall",(0,H-.072,-2.61),(W*2,.092,.068),wall_border,.006)
box("Ceiling",(0,H+.036,0),(2*W+.16,.072,2*D+.13),ceiling)
box("TopBlack",(0,H+.116,0),(2*W+.32,.09,2*D+.24),black)
# The near cut reveals the ceiling edge and both end jambs. The opening,
# window aperture and the walking surface keep their actual depth.
box("TopBlack",(0,H+.03,D+.102),(2*W+.32,.11,.07),black)
box("TopBlack",(0,H+.038,-D-.12),(2*W+.32,.08,.085),black)
for side in [-1,1]:
    x = side*(W+.074)
    box("SideWalls",(x,H/2,0),(.148,H,2*D+.13),wall)
    box("TopBlack",(x,H/2,D+.082),(.16,H+.08,.035),black)
    box("TopBlack",(side*(W+.154),H/2,0),(.014,H+.08,2*D+.20),black)
    box("SideWalls",(side*(W-.004),H-.072,0),(.063,.092,2*D+.13),wall_border,.005)
    box("SideWalls",(side*(W-.004),.087,0),(.045,.17,D*2),wall_border,.005)
for xa, xb in [(-W-.12,-.94),(.30,W+.12)]:
    box("TopBlack",((xa+xb)/2,-.003,D+.085),(xb-xa,.038,.15),black)
box("Entry",(-.32,.027,D+.03),(1.24,.048,.23),lightwood,.008)
for x in [-.985,.345]:
    box("Entry",(x,.034,D+.07),(.092,.068,.19),wall_border,.006)
box("Entry",(-.32,-.057,D+.31),(1.32,.11,.44),wall_border,.016)

# Cabinet-local X runs along the west wall, and local +Z faces into the room.
translations["Wardrobe"] = (-W+.008,0,-.60)
left, right = -1.835,1.835
box("Wardrobe",(0,1.235,.277),(right-left,2.47,.55),ward,.016)
box("Wardrobe",(0,2.487,.305),(right-left+.036,.052,.61),ward_edge,.008)
box("Wardrobe",(0,.065,.319),(right-left+.015,.114,.61),ward_edge,.007)
leaf = (right-left-.08)/4
for j in range(4):
    x = left+.04+(j+.5)*leaf
    box("Wardrobe",(x,1.265,.574),(leaf-.013,2.35,.040),gaps,.006)
    for side in [-1,1]:
        box("Wardrobe",(x+side*(leaf/2-.034),1.267,.639),(.054,2.33,.095),ward_edge,.006)
    for y, height in [(.145,.105),(1.575,.115),(2.394,.118)]:
        box("Wardrobe",(x,y,.636),(leaf-.040,height,.092),ward_edge,.007)
    # Sloped timber noses, with a recessed dark gap visible in the raking light.
    profile=[(.037,.632),(.025,.625),(-.033,.661),(-.031,.681),(-.013,.682)]
    for first, count in [(.275,11),(1.710,6)]:
        for n in range(count):
            y = first+n*.118
            xl,xr=x-leaf/2+.059,x+leaf/2-.059
            for end,normal_x in [(xl,-1),(xr,1)]:
                parts["Wardrobe"][louvre_dark].polygon([(end,y+dy,zp) for dy,zp in profile],(normal_x,0,0))
            for k,(dy,zp) in enumerate(profile):
                ey,ep=profile[(k+1)%len(profile)]
                pts=[(xl,y+dy,zp),(xr,y+dy,zp),(xr,y+ey,ep),(xl,y+ey,ep)]
                normal=[(0,1,-.2),(0,-1,-1),(0,-1,.6),(0,0,1),(0,1,1)][k]
                finish_id=[louvre_dark,louvre_dark,louvre_dark,louvre_lip,louvre][k]
                parts["Wardrobe"][finish_id].polygon(pts,normal)
    gx=x+(leaf/2-.034)*(1 if j%2==0 else -1)
    for y in [.563,.656]:
        box("Wardrobe",(gx,y,.692),(.022,.019,.022),brass,.003)
    box("Wardrobe",(gx,.6095,.703),(.020,.112,.015),brass,.004)

# The desk has a clear knee opening, a drawer pedestal, and a compact network/drive tower.
dx,dz = .31,-2.075
box("Desk",(dx,.725,dz),(1.62,.077,.87),desk_wood,.019)
box("Desk",(dx,.685,dz+.388),(1.59,.047,.048),lightwood,.005)
for z in [dz-.33,dz+.31]:
    box("Desk",(dx-.72,.35,z),(.092,.70,.090),veneer,.011)
box("Desk",(dx,.61,dz-.34),(1.45,.15,.052),veneer,.009)
box("Desk",(.644,.349,dz),(.43,.69,.74),veneer,.015)
for m in range(3):
    y = .18+.184*m
    box("Desk",(.644,y,dz+.363),(.404,.173,.035),desk_wood,.007)
    box("Desk",(.644,y+.036,dz+.39),(.13,.014,.028),hardware,.003)

# A flared, rounded TV housing and a separate convex phosphor surface.
def rounded(x,y,w,h,z,r):
    ring=[]
    for ox,oy,base in [(1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)]:
        for a in np.radians(np.linspace(base,base+90,4)):
            ring.append(np.array([x+ox*(w/2-r)+r*math.cos(a),y+oy*(h/2-r)+r*math.sin(a),z]))
    return ring


def housing(part,x,y,sections,mats):
    rings=[rounded(x,y,*s) for s in sections]
    mesh=parts[part]
    for k,(a,b) in enumerate(zip(rings,rings[1:])):
        for i in range(len(a)):
            j=(i+1)%len(a)
            p=[a[i],a[j],b[j],b[i]]
            normal=np.cross(p[1]-p[0],p[3]-p[0])
            mesh[mats[k]].polygon(p,normal)
    mesh[mats[0]].polygon(rings[0],(0,0,-1))
    return rings[-1]


cx, cy = -.195,1.129
box("DeskCRT",(cx,.795,-2.10),(.51,.068,.43),hardware,.024)
sections=[(.43,.29,-2.452,.045),(.71,.52,-2.254,.055),(.74,.55,-1.924,.055),
          (.71,.52,-1.893,.052),(.599,.407,-1.890,.045),(.575,.389,-1.904,.044)]
rim = housing("DeskCRT",cx,cy,sections,[shell,shell,lip,lip,key])
inner = rounded(cx,cy,.476,.317,-1.881,.041)
for i in range(len(inner)):
    j=(i+1)%len(inner)
    parts["DeskCRT"][phosphor].polygon([rim[i],rim[j],inner[j],inner[i]],(0,0,1))
parts["DeskCRT"][phosphor].polygon(inner,(0,0,1))
for i in range(7):
    box("DeskCRT",(cx+.32,1.302,-2.23+i*.038),(.036,.015,.018),key,.003)
for j in range(3):
    box("DeskCRT",(cx+.14+j*.040,.892,-1.891),(.026,.013,.010),shell,.002)
box("DeskCRT",(cx+.269,.895,-1.885),(.012,.013,.011),led,.002)
box("Tower",(.021,1.04,-2.205),(.278,.552,.52),shell,.027)
for y in [1.215,1.139]:
    box("Tower",(.021,y,-1.943),(.231,.054,.017),lip,.005)
    box("Tower",(.012,y+.005,-1.930),(.181,.008,.008),key)
for j in range(4):
    box("Tower",(.002,.946+j*.027,-1.938),(.170,.010,.016),hardware)
box("Tower",(.105,1.018,-1.932),(.022,.022,.012),led,.004)
translations["Tower"]=(.434,0,0)
box("Keyboard",(cx,.786,-1.749),(.57,.035,.158),shell,.009)
for row in range(3):
    for col in range(12):
        box("Keyboard",(cx-.228+col*.040,.808,-1.797+row*.035),(.031,.012,.026),key_light if col%5 else key,.0015)
box("Keyboard",(cx-.01,.806,-1.685),(.235,.013,.020),key_light,.002)
box("Keyboard",(cx+.373,.788,-1.74),(.081,.041,.117),shell,.013)
for i in range(2):
    rod("DeskCables",(.19+i*.06,.4,-2.54),(.18+i*.07,.76,-2.39),.009,rubber,6)
box("DeskCables",(.34,.42,-2.607),(.20,.108,.027),lip,.007)

# The pickable bottle uses the shape and surface names of the other bedroom.
translations["Medicine"]=(.726,.841,-1.779)
for y0,r0,y1,r1,m in [(-.075,.038,-.069,.044,amber),(-.069,.044,.012,.045,amber),
                       (.012,.045,.037,.028,amber),(.037,.028,.053,.028,amber),
                       (-.049,.0455,.003,.0455,label),(.043,.038,.069,.038,bottle_lid),
                       (.069,.038,.074,.034,bottle_lid)]:
    rod("Medicine",(0,y0,0),(0,y1,0),r0,m,24,r1)

# Low swivelling desk chair, set aside from the knee opening like the reference.
sx,sz = -1.59,-1.38
for angle in np.arange(5)*math.tau/5:
    ax,az = math.cos(angle),math.sin(angle)
    rod("Chair",(sx,.115,sz),(sx+ax*.25,.061,sz+az*.25),.020,hardware)
    rod("Chair",(sx+ax*.25-.022,.049,sz+az*.25),(sx+ax*.25+.022,.049,sz+az*.25),.038,rubber,10)
rod("Chair",(sx,.101,sz),(sx,.277,sz),.033,hardware)
box("Chair",(sx,.277,sz),(.444,.061,.37),chair_cloth,.027,yaw=-.43)

# Recessed window. The glass scene sits behind these real sashes and the empty sill.
ww = wx1-wx0
wc = (wx1+wx0)/2
for x in [wx0+.046,wx1-.046]:
    box("WindowFrame",(x,(sill+head)/2,-2.632),(.088,head-sill,.22),frame,.009)
for y in [sill+.036,head-.039]:
    box("WindowFrame",(wc,y,-2.634),(ww,.08,.22),frame,.009)
for x in [wx0+ww*.347,wx0+ww*.663]:
    box("WindowFrame",(x,(sill+head)/2,-2.615),(.055,head-sill-.10,.105),frame,.005)
box("WindowFrame",(wc,sill-.017,-2.575),(ww+.16,.099,.345),lightwood,.015)
box("ShadeRail",(wc,head+.041,-2.506),(ww+.05,.098,.119),shade,.018)
rod("ShadeRail",(wx1-.07,head-.03,-2.495),(wx1-.07,1.54,-2.495),.008,brass,8)

# A nearly floor-level cotton shikibuton with an olive cover folded back below the pillow.
bx,bz = 2.48,-1.16
box("BedMat",(bx,.035,bz),(2.93,.052,1.43),rush,.020)
box("Mattress",(bx,.135,bz),(2.76,.185,1.32),futon,.070)
box("Mattress",(bx,.196,bz),(2.69,.073,1.29),pillow,.035)
x0,x1,z0,z1 = 1.068,3.273,-1.828,-.482
def quilt(x,z):
    u,v = (x-x0)/(x1-x0),(z-z0)/(z1-z0)
    roll = .064*math.exp(-((u-.921-.039*math.sin(v*4.0))/.060)**2)
    crease = -.029*math.exp(-((u-.51-.18*v)/.031)**2)*math.sin(math.pi*v)**2
    seam = -.011*math.exp(-((v-.42-.048*math.cos(5*u))/.046)**2)
    edges = .080*(abs(u-.5)*2)**12+.061*(abs(v-.5)*2)**12
    return .315+.021*math.sin(3.5*u+2*v)+.010*math.sin(10*v-5*u)+roll+crease+seam-edges

grid=fabric("Quilt",linen,x0,x1,z0,z1,40,19,quilt)
for outline in [grid[0][::-1],grid[-1],[r[0] for r in grid],[r[-1] for r in grid][::-1]]:
    edge_strip("Quilt",outline,linen,.132)
fabric("Quilt",fold,x1-.247,x1-.027,z0+.018,z1-.018,7,16,lambda x,z:quilt(x,z)+.005)
for off in [.073,.128]:
    fabric("Quilt",stitch,x0+off,x0+off+.012,z0+.009,z1-.009,1,16,lambda x,z:quilt(x,z)+.002)
px,pz=3.56,-1.18
def pillow_height(x,z):
    u,v=(x-px)/.301,(z-pz)/.473
    puff=max(0.,1-u*u)**.65*max(0.,1-v*v)**.68
    return .244+.151*puff+.013*math.cos(v*12+u*4)*abs(v)**2
pg=fabric("Pillow",pillow,px-.30,px+.30,pz-.472,pz+.472,16,20,pillow_height)
for outline in [pg[0][::-1],pg[-1],[r[0] for r in pg],[r[-1] for r in pg][::-1]]:
    edge_strip("Pillow",outline,pillow,.218)


def accessor(values, kind, component=5126, bounds=False):
    arr = np.array(values,dtype="<f4" if component == 5126 else "<u4")
    acc = dict(bufferView=view(arr.tobytes(),34962 if component==5126 else 34963),
               componentType=component, count=len(arr), type=kind)
    if bounds:
        acc.update(min=arr.min(axis=0).tolist(),max=arr.max(axis=0).tolist())
    doc["accessors"].append(acc)
    return len(doc["accessors"])-1


# Fit the furniture to the gameplay sprite's 35-pixel standing silhouette (1.09 m).
# Preserve the CRT aspect ratio and keep all the tabletop objects seated on the wood.
def fit_part(name, old_anchor, new_anchor, scale):
    old_offset = np.asarray(translations.get(name,(0,0,0)))
    translations[name] = (np.asarray(new_anchor)+(old_offset-np.asarray(old_anchor))*scale).tolist()
    scales[name] = scale

desk_top = .52
for name in ["Desk","DeskCables"]:
    fit_part(name,(dx,0,-2.61),(-.77,0,-2.61),(.83,desk_top/.7635,.86))
for name in ["DeskCRT","Tower","Keyboard"]:
    fit_part(name,(dx,.7635,-2.61),(-.77,desk_top,-2.61),(.80,.80,.80))
mx,_,mz = translations["Medicine"]
translations["Medicine"] = (-.77+(mx-dx)*.80,desk_top+.077,-2.61+(mz+2.61)*.80)
for name in ["BedMat","Mattress","Quilt","Pillow"]:
    fit_part(name,(bx,0,bz),(2.80,0,-1.32),(.60,.68,.82))

for name, surfaces in parts.items():
    primitives=[]
    for material, geo in surfaces.items():
        attrs=dict(POSITION=accessor(geo.pos,"VEC3",bounds=True),NORMAL=accessor(geo.norm,"VEC3"),
                   TEXCOORD_0=accessor(geo.uv,"VEC2"))
        primitives.append(dict(attributes=attrs,material=material,indices=accessor(geo.idx,"SCALAR",5125)))
    node = dict(name=name,mesh=len(doc["meshes"]))
    if name in translations:
        node["translation"]=translations[name]
    if name in scales:
        node["scale"]=scales[name]
    if name == "Wardrobe":
        node["rotation"]=[0,math.sin(math.pi/4),0,math.cos(math.pi/4)]
    doc["scenes"][0]["nodes"].append(len(doc["nodes"]))
    doc["nodes"].append(node)
    doc["meshes"].append(dict(name=name,primitives=primitives))
blob.extend(b"\0"*(-len(blob)%4))
doc["buffers"]=[dict(byteLength=len(blob))]
meta=json.dumps(doc,separators=(",",":")).encode()
meta+=b" "*(-len(meta)%4)
payload=struct.pack("<4sII",b"glTF",2,28+len(meta)+len(blob))
payload+=struct.pack("<I4s",len(meta),b"JSON")+meta+struct.pack("<I4s",len(blob),b"BIN\0")+blob
(ART/"level_bedroom.glb").write_bytes(payload)
print("Built",len(parts),"room components,",sum(len(g.idx)//3 for p in parts.values() for g in p.values()),"triangles.")
