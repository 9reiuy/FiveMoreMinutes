"""Bake rigid faces, trouser legs and shoes from the registered source cells."""
from pathlib import Path

from PIL import Image, ImageDraw

FRAMES = 17
ACTIONS = ("cower", "fear")
CELL = 48
NECK = 32


def startled_face(open_face, closed_face, eye, original):
    head = original.crop((0,0,CELL,NECK))
    if eye == 3:
        return head
    # Blink pairs identify each character's actual eye openings. The lash and hair stay registered.
    if eye == 0:
        for left,right in ((13,20),(20,29)):
            change = [(x,y) for y in range(22,29) for x in range(left,right)
                      if open_face.getpixel((x,y))!=closed_face.getpixel((x,y))]
            if not change:
                continue
            top = min(y for x,y in change)
            row = [x for x,y in change if y == top+1]
            if len(row)<2:
                continue
            pupil = min(row)+1
            iris = open_face.getpixel((pupil,top+1))
            white = (255,255,255,255)
            for x,y in change:
                if y in (top+1,top+2):
                    head.putpixel((x,y),iris if x==pupil and y==top+1 else white)
    # Part the existing lip by one source pixel on the three original faces.
    lip = original.getpixel((19,29))
    if lip[:3] == (151,103,104):
        head.putpixel((20,29),lip)
        head.putpixel((20,30),lip)
        head.putpixel((21,29),original.getpixel((22,29)))
    return head


def posed(parts, top, legs, eye, action, t, rigid_leg):
    original = parts[eye]
    if t == 0:
        return original.copy()
    dx, dy = (-round(1.6*t),round(4.2*t)) if action=="cower" else (round(1.6*t),round(1.7*t))
    body = Image.new("RGBA", (CELL,CELL))
    coat_lift = 0
    tuck = 0
    if action == "cower":
        # Measure the garment above the two shoes. Retain the coloured boot toe and its original sole.
        cloth = top.getchannel("A").crop((18,NECK,27,41)).getbbox()
        hem_end = NECK + cloth[3] if cloth else 41
        coat_lift = round(2*t)
        standing_end = 36 + legs[0].height
        raised_hem = hem_end - 2
        tucked_end = raised_hem + 2
        tuck = round(max(0, standing_end-tucked_end)*t)
    for side in (1,0):
        hip_x,hip_y = 20+5*side,36
        # Both straight legs retreat on their original columns; the clear pixel between their soles is preserved.
        leg = rigid_leg(legs[side], (hip_x,hip_y-tuck), ((1,0),(0,1)))
        body.alpha_composite(leg)
    coat = top.crop((0,NECK,CELL,41))
    body.alpha_composite(coat,(0,NECK-coat_lift))
    # Copy every face pixel rigidly, including the helmet, hair, eyes and jaw.
    head = original.crop((0,0,CELL,NECK))
    if action=="fear" and t>=0.35:
        head = startled_face(parts[0],parts[2],eye,original)
    body.alpha_composite(head,(dx,dy))
    return body


def shelter_grip(body):
    head = body.getchannel("A").crop((0,0,CELL,NECK))
    top = head.getbbox()[1]
    near_y = top + round((NECK-top)*0.46)
    far_y = top + round((NECK-top)*0.24)
    near = head.crop((0,near_y,CELL,near_y+1)).getbbox()
    far = head.crop((0,far_y,CELL,far_y+1)).getbbox()
    return (near[0]+2.5, near_y+0.5, far[2]-3.25, far_y+0.5)


def bake(costumes, art, contacts_path, hull, rigid_leg, check):
    atlas = Image.new("RGBA", (len(ACTIONS)*FRAMES*CELL, 4*len(costumes)*CELL))
    groups = []
    grips = []
    for index, (parts,tops,legs) in enumerate(costumes):
        contacts = [[],[]]
        grips.append([shelter_grip(parts[eye]) for eye in (0,3)])
        for eye in range(4):
            back = int(eye==3)
            for action_index, name in enumerate(ACTIONS):
                for frame in range(FRAMES):
                    t = frame/(FRAMES-1)
                    body = posed(parts,tops[back],legs,eye,name,t,rigid_leg)
                    mask = body.getchannel("A").point(lambda a:255 if a>12 else 0)
                    ImageDraw.floodfill(mask, (22,35), 128)
                    if mask.crop((0,NECK,CELL,CELL)).getextrema()[1]>128:
                        raise ValueError(f"Disconnected coat or shoe in costume {index}, eye {eye}, {name} {frame}")
                    column = action_index*FRAMES+frame
                    atlas.alpha_composite(body,(column*CELL,(index*4+eye)*CELL))
                    if eye in (0,3):
                        contacts[back].append(hull(body))
        groups.extend(contacts)
    table = ["extends RefCounted", f"const FRAMES := {FRAMES}", f"const GROUPS := {len(ACTIONS)}", "const SHELTER_GRIPS := ["]
    for pair in grips:
        table.append("\t["+", ".join("Vector4(%g,%g,%g,%g)" % v for v in pair)+"],")
    table.extend(["]", "const CONTACTS := ["])
    for group in groups:
        table.append("\t[")
        for shape in group:
            table.append("\t\t["+", ".join("Vector2(%g,%g)" % p for p in shape)+"],")
        table.append("\t],")
    table.extend(["]",""])
    script = "\n".join(table)
    filename = Path(art)/"emotions.png"
    if check:
        with Image.open(filename) as saved:
            assert saved.convert("RGBA").tobytes() == atlas.tobytes(), filename
        assert contacts_path.read_text(encoding="utf8")==script, contacts_path
    else:
        atlas.save(filename)
        contacts_path.write_text(script,encoding="utf8")
    print(f"{len(costumes)} costumes; {4*len(costumes)*len(ACTIONS)*FRAMES} connected emotion cells")
