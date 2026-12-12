"""Build a Spine skin atlas from the game's original pixel sheets.

The skeleton JSON contains the editable bone hierarchy and animations. Only its
skins and their atlas are rebuilt. Extra editor images can be unpacked on demand.
"""
import argparse
import json
from pathlib import Path

from PIL import Image

PROJECT = Path(__file__).resolve().parents[1]
OUT = PROJECT / "art/characters/humanoid_spine"
SKELETON = OUT / "humanoid.spine-json"
DREAM = PROJECT / "art/Dream"
NPC = DREAM / "enemy"
# Absolute bind points measured in source pixels, X right / Y upwards.
PIVOT = {"chest": (0, 15), "head": (0, 23), "hand_l": (-8, 10),
         "hand_r": (7, 10), "foot_l": (-3, 2), "foot_r": (2, 2),
         "thigh_l": (-3, 8), "shin_l": (-3, 5),
         "thigh_r": (2, 8), "shin_r": (2, 5),
         "hair_l": (-9, 22), "hair_r": (9, 22), "accessory": (0, 24)}
# source, basic shoe/hand layout, location of the back-facing upper cell
SKINS = {
    "player": (DREAM / "dream_chr_32x32.png", "player", None),
    "player2": (DREAM / "dream_chr2_32x32.png", "player2", None),
    "employee": (NPC / "Employee_men_32x32.png", "employee", (64, 32)),
    "engineer": (NPC / "Engineer.png", "uniform", (64, 0)),
    "scientist": (NPC / "Scientist.png", "uniform", (64, 0)),
    "scientist2": (NPC / "Scientist2.png", "uniform", (64, 0)),
    "waitress": (NPC / "waitress.png", "waitress", (64, 0)),
    "tourist": (NPC / "Tourist.png", "uniform", (64, 0)),
    "tourist2": (NPC / "Tourist2.png", "uniform", (64, 0)),
    "manager": (NPC / "Manager.png", "uniform", (64, 0)),
    "reception": (NPC / "npc1.png", "separate", None),
    "metro_boss": (NPC / "boss1.png", "separate", None),
    "mannequin": (NPC / "Human body model.png", "separate", None),
}
VIEWS = [(6, 0), (5, 0), (4, 0), (3, 0), (2, 0), (3, 4), (4, 4), (5, 4)]

# These sheets have a single set of head and jacket parts for both directions.
# Jacket rectangle, jacket X, head X. The collar is 28 rows below the head
# cell origin in each assembled reference, including transparent rows.
SPLIT_UPPERS = {
    "reception": ((75, 13, 11, 8), -6, -16),
    "metro_boss": ((75, 13, 10, 9), -7, -16),
    "mannequin": ((75, 13, 11, 8), -5, -14),
}
EXPOSED_LEG_ROWS = 5


def skin_parts(name, source, layout, back):
    parts = {}
    image = Image.open(source).convert("RGBA")

    def part(slot, attachment, rect, top_left, flip=False):
        x, y, w, h = rect
        crop = image.crop((x, y, x+w, y+h))
        if flip:
            crop = crop.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if crop.getchannel("A").getbbox() is None:
            return
        px, py = PIVOT[slot]
        parts[(slot, attachment)] = (crop, top_left[0]+w/2-px, top_left[1]-h/2-py)

    def upper(label, x, y):
        if layout == "separate":
            jacket, jacket_x, head_x = SPLIT_UPPERS[name]
            collar = EXPOSED_LEG_ROWS + jacket[3]
            part("head", label, (x, y, 32, 32), (head_x, collar + 28))
            part("chest", label, jacket, (jacket_x, collar))
            return

        # Combined cells are split at the same collar row on every expression.
        cut = 23
        top = 37 if layout == "player2" and label.startswith("view_") else 35
        part("head", label, (x,y,32,cut), (-16,top))
        part("chest", label, (x,y+cut,32,32-cut), (-16,top-cut))

    if layout.startswith("player"):
        for view, (col,row) in enumerate(VIEWS):
            if layout=="player2" and view in (0,4):
                col = 5 if view==0 else 3
            upper("view_"+str(view), col*32, row*32)
            if row==0:
                for suffix, eye_row in (("_blink",1),("_closed",2),("_talk",3)):
                    upper("view_"+str(view)+suffix, col*32, eye_row*32)
        upper("front",128,0)
        upper("blink",128,32)
        upper("closed",128,64)
        upper("speak",128,96)
        if layout=="player2":
            part("hair_l","front",(37,70,3,15),(-11,20))
            part("hair_r","front",(56,70,3,16),(8,20))
            feet = [(74,107,5,9),(80,107,5,9)]
        else:
            feet = [(43,76,4,9),(48,76,4,9)]
        hands = [(37,16,5,4),(52,16,5,4)]
    else:
        upper("front",32,0)
        if name!="mannequin":
            upper("blink",32,32)
            upper("closed",32,64)
        if back:
            upper("back",*back)
        elif layout == "separate":
            for slot in ("head", "chest"):
                parts[(slot, "back")] = parts[(slot, "front")]
        if layout=="uniform":
            feet = [(108,44,4,9),(113,44,4,9)]
            hands = [(102,79,5,4),(117,79,5,4)]
        elif layout=="waitress":
            feet = [(108,76,4,9),(113,76,4,9)]
            hands = [(102,47,5,4),(117,47,5,4)]
        else:
            feet = [(108,12,4,9),(113,12,4,9)]
            hands = [(134,15,5,4),(149,15,5,4)]
        if name=="engineer":
            part("accessory","helmet",(98,6,29,21),(-14,41))
    for i, suffix in enumerate(("l","r")):
        # Three overlapping slices keep the trouser, knee and boot attached
        # when crouching, sitting, stepping or turning in the air.
        x, y, w, h = feet[i]
        origin = (-5, 0)[i]
        for bone, start, end in (("thigh_", 0, 4), ("shin_", 3, 7), ("foot_", 6, h)):
            part(bone + suffix, "front", (x, y + start, w, end - start), (origin, 9 - start))
        part("hand_"+suffix,"front",hands[i],((-11,4)[i],12))
    if layout.startswith("player"):
        # The game positions and layers these strands per view at runtime. Each
        # attachment is registered at its top centre, so its root stays in the hair.
        if layout == "player2":
            strands = [[(36,44,3,19),(37,70,3,15),(34,106,5,20),(34,138,5,20)],
                       [(57,42,4,22),(56,70,3,16),(57,106,5,21),(57,138,5,21)]]
        else:
            strands = [[(46,43,4,11)], []]
        for side, regions in zip(("l", "r"), strands):
            slot = "hair_" + side
            px, py = PIVOT[slot]
            for x,y,w,h in regions:
                for flipped in (False, True):
                    label = f"strand_{x}_{y}" + ("_flip" if flipped else "")
                    part(slot, label, (x,y,w,h), (px-w/2, py), flip=flipped)
        for index, suffix in enumerate(("l", "r")):
            x, _, w, h = feet[index]
            y = 140
            for bone, start, end in (("thigh_",0,4),("shin_",3,7),("foot_",6,h)):
                part(bone+suffix,"back",(x,y+start,w,end-start),((-5,0)[index],9-start))
        # The phone and palm are local attachments on the animated wrist.
        for index, label in ((0, "phone_closed"), (3, "phone_open")):
            x = 5 if layout == "player2" else 6
            y = 19 if index == 3 else 23
            w = 6
            h = 8 if index == 3 else 6
            # The source origin describes the held register. The phone curve
            # handles its change in elevation, not whole-body cel swaps.
            part("hand_l", label, (index*32+x,192+y,w,h), (-11,16 if index==3 else 12))
        for idx, label in ((3, "phone_read"), (5, "phone_read_alt")):
            part("head", label, (idx*32,192,32,22), (-16,35))
    for label in ("blink", "closed", "speak", "phone_read", "phone_read_alt"):
        parts.setdefault(("head", label), parts[("head", "front")])
    for label in ("phone_closed", "phone_open"):
        parts.setdefault(("hand_l", label), parts[("hand_l", "front")])
    # The open hand uses the game's palm silhouettes in the skin's glove colours.
    palm = Image.open(PROJECT / "art/characters/workers/wave_palm_mask.png").convert("RGB")
    for side in ("l", "r"):
        slot = "hand_" + side
        glove = parts[(slot, "front")][0]
        colours = [glove.getpixel((min(x,glove.width-1),min(y,glove.height-1)))
                   for x,y in ((1,3),(1,2),(2,1))]
        ink = [c for c in glove.getdata() if c[3]>120]
        if not ink:
            continue
        shades = sorted(ink,key=lambda c:sum(c[:3]))
        colours = [c if c[3]>120 else shades[(len(shades)-1)*k//2] for k,c in enumerate(colours)]
        for frame in range(palm.width//7):
            cut = Image.new("RGBA",(7,7))
            for y in range(7):
                for x in range(7):
                    value = palm.getpixel((frame*7+x,y))[0]
                    if value >= 38:
                        cut.putpixel((6-x if side=="l" else x,y),colours[0 if value<128 else 1 if value<212 else 2])
            if cut.getbbox():
                parts[(slot,"wave_"+str(frame))] = (cut,0,0)
    return parts


def mesh_attachment(image, region, dx, dy):
    # A rotated rectangular region also rotates its transparent corners. Fit a
    # convex outline to the ink so the runtime's floor contact follows the shoe.
    w,h=image.size
    alpha=image.getchannel("A")
    points=set()
    for y in range(h):
        for x in range(w):
            if alpha.getpixel((x,y)) > 12:
                points.update(((x,y),(x+1,y),(x,y+1),(x+1,y+1)))
    def hull_half(ordered):
        hull=[]
        for point in ordered:
            while len(hull)>=2:
                a,b=hull[-2:]
                cross=(b[0]-a[0])*(point[1]-a[1])-(b[1]-a[1])*(point[0]-a[0])
                if cross>0:
                    break
                hull.pop()
            hull.append(point)
        return hull
    vertices=sorted(points)
    polygon=hull_half(vertices)[:-1]+hull_half(reversed(vertices))[:-1]
    return {"type":"mesh","path":region,
            "uvs":[round(v,7) for x,y in polygon for v in (x/w,y/h)],
            "vertices":[v for x,y in polygon for v in (dx+x-w/2,dy+h/2-y)],
            "triangles":[v for i in range(1,len(polygon)-1) for v in (0,i,i+1)],
            "hull":len(polygon),"width":w,"height":h}


def strand_mesh(image, region):
    # The runtime bends these same rows using the gameplay ribbon solver.
    w, h = image.size
    steps = 22
    outline = ([(0, r) for r in range(steps + 1)]
               + [(1, r) for r in range(steps, -1, -1)])
    triangles = []
    last = len(outline) - 1
    for r in range(steps):
        triangles.extend((r, last-r, r+1, r+1, last-r, last-r-1))
    return {"type": "mesh", "path": region,
            "uvs": [v for edge, row in outline for v in (edge, row/steps)],
            "vertices": [v for edge, row in outline for v in ((edge-.5)*w, -h*row/steps)],
            "triangles": triangles, "hull": len(outline), "width": w, "height": h}


def rebuild(unpack=None):
    skeleton = json.loads(SKELETON.read_text(encoding="utf-8"))
    existing = {s["name"] for s in skeleton["slots"]}
    for side in ("l", "r"):
        at = next(i for i, s in enumerate(skeleton["slots"]) if s["name"] == "foot_" + side)
        for kind in ("thigh_", "shin_"):
            name = kind + side
            if name not in existing:
                skeleton["slots"].insert(at, {"name": name, "bone": name, "attachment": "front"})
                at += 1
    # The far hand passes behind the coat. Hair and boots can independently
    # change depth when turning. These slots reuse the same bones and artwork.
    def add_before(anchor, names):
        index = next(i for i, slot in enumerate(skeleton["slots"]) if slot["name"] == anchor)
        for slot, bone in names:
            if slot not in existing:
                skeleton["slots"].insert(index, {"name":slot, "bone":bone})
                index += 1
                existing.add(slot)
    add_before("thigh_l", [(part+"_r_far", part+"_r") for part in ("thigh","shin","foot")])
    add_before("chest", [("hand_l_far","hand_l"), ("hand_r_far","hand_r")])
    add_before("hand_l", [("hair_l_fore","hair_l"), ("hair_r_fore","hair_r")])
    # A transparent 1-pixel gutter preserves hard outlines under sampling.
    width=512
    page=Image.new("RGBA",(width,512))
    x=y=line_height=1
    atlas=[]
    skins=[]
    shared={}
    for name, spec in SKINS.items():
        attachments={}
        for (slot,label),(im,dx,dy) in skin_parts(name,*spec).items():
            key=(im.size,im.tobytes())
            region=shared.get(key)
            if region is None:
                region=f"{name}/{slot}_{label}"
                shared[key]=region
                w,h=im.size
                if x+w+1>width:
                    x=1
                    y+=line_height+2
                    line_height=0
                if y+h+1>page.height:
                    raise ValueError("Spine texture atlas overflow")
                page.paste(im,(x,y))
                atlas.extend([region,f"  bounds: {x}, {y}, {w}, {h}"])
                x+=w+2
                line_height=max(line_height,h)
                if unpack:
                    target=unpack/(region+".png")
                    target.parent.mkdir(parents=True,exist_ok=True)
                    im.save(target)
            mesh = strand_mesh(im, region) if slot.startswith("hair_") and label.startswith("strand_") else mesh_attachment(im, region, dx, dy)
            attachments.setdefault(slot, {})[label] = mesh
        skins.append({"name":name,"attachments":attachments})
    skeleton["skins"]=skins
    used_height=1<<(y+line_height+1).bit_length()
    page.crop((0,0,width,used_height)).save(OUT/"humanoid.png",optimize=True)
    header=["humanoid.png",f"size: {width}, {used_height}","filter: Nearest, Nearest","pma: false"]
    (OUT/"humanoid.atlas").write_text("\n".join(header+atlas)+"\n",encoding="utf-8")
    SKELETON.write_text(json.dumps(skeleton,ensure_ascii=False,indent=1)+"\n",encoding="utf-8")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--unpack",type=Path,help="also write individual images for the Spine editor")
    rebuild(parser.parse_args().unpack)
