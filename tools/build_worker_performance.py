"""Bake full, connected pixel poses from the three original worker sheets (requires Pillow)."""
from pathlib import Path
import argparse
import math
from PIL import Image, ImageChops, ImageDraw
from pixel_emotion_frames import bake as bake_emotions
from pixel_seat_frames import bake as bake_seating

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art/characters/workers"
DATA = ROOT / "scripts/story"
ROLES = ("Engineer", "Scientist", "Scientist2")
CELL = 48
LOWER_Y = 31
STRIDE_FRAMES = 32
SEAT_FRAMES = 15
STOMP_FRAMES = 17


def hull(image):
    points = set()
    for y in range(image.height):
        for x in range(image.width):
            if image.getpixel((x, y))[3] > 12:
                points.update((x + a - image.width/2, y + b - image.height/2)
                              for a,b in ((0,0),(1,0),(0,1),(1,1)))
    def half(sequence):
        chain = []
        for point in sequence:
            while len(chain) >= 2:
                a,b = chain[-2:]
                if (b[0]-a[0])*(point[1]-a[1]) > (b[1]-a[1])*(point[0]-a[0]): break
                chain.pop()
            chain.append(point)
        return chain[:-1]
    points = sorted(points)
    return half(points) + half(reversed(points))


def costume(role):
    src = Image.open(ROOT/"art/Dream/enemy"/(role+".png")).convert("RGBA")
    helmet = role == "Engineer"
    original = Image.new("RGBA", (CELL,CELL))
    original.alpha_composite(src.crop((0,0,32,56)), (8,-6 if helmet else 10))
    front = original.copy()
    gloves = []
    for x,part_x in ((4,102),(19,117)):
        box = (8+x,33,13+x,37)
        glove = original.crop(box)
        assert glove.getchannel("A").tobytes() == src.crop((part_x,79,part_x+5,83)).getchannel("A").tobytes()
        assert src.crop((32+x,23,37+x,27)).getchannel("A").getbbox() is None
        gloves.append(glove)
        front.paste((0,0,0,0),box)
    rebuilt = front.copy()
    for x,hand in zip((12,27),gloves): rebuilt.alpha_composite(hand,(x,33))
    assert ImageChops.difference(rebuilt,original).getbbox(alpha_only=False) is None
    bodies = [front]
    for eye in (1,2):
        image=front.copy()
        for y in range(12,20):
            for x in range(5,22):
                pixel=src.getpixel((32+x,eye*32+y))
                if pixel != src.getpixel((32+x,y)): image.putpixel((8+x,10+y),pixel)
        bodies.append(image)
    legs = [src.crop((x,44,x+4,53)) for x in (108,113)]
    tops=[]
    for col,at in ((32,(8,10)),(64,(5,10))):
        top=Image.new("RGBA",(CELL,CELL))
        top.alpha_composite(src.crop((col,0,col+32,32)),at)
        tops.append(top)
    back=Image.new("RGBA",(CELL,CELL))
    for x,leg in zip((18,23),legs): back.alpha_composite(leg,(x,36))
    back.alpha_composite(tops[1])
    if helmet: back.alpha_composite(src.crop((96,0,128,32)),(4,-2))
    bodies.append(back)
    for body in bodies:
        mask=body.getchannel("A").point(lambda a: 255 if a else 0)
        ImageDraw.floodfill(mask,(20,43),128)
        assert mask.getpixel((25,43))==128 and mask.getpixel((21,34))==128
    return bodies+gloves, tops, legs


def smooth(value):
    t=max(0.0,min(1.0,value))
    return t*t*(3-2*t)


def leg_basis(frame,side):
    """Two screen axes of one rigid 4 x 9 sprite pivoting at its hip."""
    if frame >= 2*STRIDE_FRAMES:
        seat=(frame-2*STRIDE_FRAMES)/(SEAT_FRAMES-1)
        swing=smooth((seat-(0.13 if side else 0.035))/(0.80 if side else 0.83))
        angle=math.radians((-62 if side else -77)*swing)
        depth=0.0
    else:
        run=frame>=STRIDE_FRAMES
        phase=((frame%STRIDE_FRAMES)/STRIDE_FRAMES+0.5*side)%1.0
        stance=0.30 if run else 0.60
        reach=5.8 if run else 4.4
        if phase<=stance:
            horizontal=reach*(2*phase/stance-1)
            depth=0.0
        else:
            air=(phase-stance)/(1-stance)
            if run and air<0.22:
                horizontal=reach+1.2*smooth(air/0.22)
            elif run:
                horizontal=(reach+1.2)-(2*reach+1.2)*smooth((air-0.22)/0.78)
            else:
                horizontal=reach*(1-2*smooth(air))
            # The entire rigid strip swings slightly out of the view plane on its return.
            depth=math.radians(57 if run else 37)*math.sin(math.pi*air)**1.35
        angle=math.asin(horizontal/9)
    sine,cosine=math.sin(angle),math.cos(angle)
    return (cosine,-sine*math.cos(depth)),(sine,cosine*math.cos(depth))


def rigid_leg(strip,hip,axes):
    u,v=axes
    det=u[0]*v[1]-v[0]*u[1]
    a,b=v[1]/det,-v[0]/det
    d,e=-u[1]/det,u[0]/det
    return strip.transform((CELL,CELL),Image.Transform.AFFINE,
        (a,b,2-a*hip[0]-b*hip[1],d,e,-d*hip[0]-e*hip[1]),Image.Resampling.NEAREST)


def stride_axes_table():
    """Export the same two pixel axes used to bake each walking and running leg."""
    rows = []
    for frame in range(2 * STRIDE_FRAMES):
        u, v = leg_basis(frame, 0)
        rows.append("    Vector4(%.8f, %.8f, %.8f, %.8f)," % (*u, *v))
    return "const STRIDE_AXES := [\n" + "\n".join(rows) + "\n]\n"


def legs_for(frame, top, strips):
    lower=Image.new("RGBA",(CELL,CELL))
    seated=max(0.0,(frame-2*STRIDE_FRAMES)/(SEAT_FRAMES-1))
    for side in (1,0):
        hip=(20+side*5,36)
        lower.alpha_composite(rigid_leg(strips[side],hip,leg_basis(frame,side)))
    if seated:
        lower.alpha_composite(top.crop((0,0,CELL,35)))
        last=40-round(3*seated)
        for y in range(35,last+1):
            t=(y-35)/(last-35)
            source_y=35+round(5*t)
            lower.alpha_composite(top.crop((0,source_y,CELL,source_y+1)),(-round(1.4*seated*t),y))
    else:
        lower.alpha_composite(top)
    alpha=lower.getchannel("A").point(lambda a: 255 if a else 0)
    ImageDraw.floodfill(alpha,(21,34),128)
    assert alpha.crop((0,LOWER_Y,CELL,CELL)).getextrema()[1] <= 128, frame
    return lower.crop((0,LOWER_Y,CELL,CELL))


def stomp_tile(body, coat, strips, lift):
    if lift == 0:
        return body.crop((0, LOWER_Y, CELL, CELL))
    angle = math.radians(-38.0 * lift)
    depth = math.cos(math.radians(56.0 * lift))
    u = (math.cos(angle), -math.sin(angle) * depth)
    v = (math.sin(angle), math.cos(angle) * depth)
    pose = Image.new("RGBA", (CELL, CELL))
    pose.alpha_composite(rigid_leg(strips[1], (25,36), ((1,0),(0,1))))
    pose.alpha_composite(rigid_leg(strips[0], (20,36), (u,v)))
    sole_x, sole_y = round(20+9*v[0]), round(36+9*v[1])
    pose.alpha_composite(strips[0].crop((0,6,4,9)), (sole_x-2,sole_y-3))
    pose.alpha_composite(coat.crop((0,32,CELL,41)), (0,32))
    pose.alpha_composite(body.crop((0,0,CELL,32)))
    return pose.crop((0,LOWER_Y,CELL,CELL))


def write_template(path):
    parts,tops,legs=costume(ROLES[0])
    image=Image.new("RGBA",(CELL*6,CELL*2))
    for i,part in enumerate(parts): image.alpha_composite(part,(i*CELL,0))
    for i,part in enumerate(tops+legs): image.alpha_composite(part,(i*CELL,CELL))
    path.parent.mkdir(parents=True,exist_ok=True)
    image.save(path)


def read_template(path):
    image=Image.open(path).convert("RGBA")
    if image.size != (CELL*6,CELL*2):
        raise ValueError("The registration sheet must be 288 x 96 pixels.")
    def cell(index,row,w=CELL,h=CELL):
        x,y=index*CELL,row*CELL
        return image.crop((x,y,x+w,y+h))
    parts=[cell(i,0) for i in range(4)]+[cell(i,0,5,4) for i in (4,5)]
    tops=[cell(i,1) for i in (0,1)]
    legs=[cell(i,1,4,9) for i in (2,3)]
    if any(not image.getchannel("A").getbbox() for image in parts+tops+legs):
        raise ValueError("A required body, upper-body, glove or leg cell is empty.")
    for body in parts[:4]:
        mask=body.getchannel("A").point(lambda a: 255 if a else 0)
        if mask.getpixel((21,34)) == 0:
            raise ValueError("Align the hips to the example before generating the motions.")
        ImageDraw.floodfill(mask,(21,34),128)
        if mask.crop((0,35,CELL,CELL)).getextrema()[1] > 128 or min(mask.getpixel(pos) for pos in ((20,43),(25,43))) != 128:
            raise ValueError("Both neutral shoes must be joined to the coat on every body cell.")
    return parts,tops,legs


def render(check, registered=None, output=None):
    basic = STRIDE_FRAMES*2+SEAT_FRAMES
    total = basic+STOMP_FRAMES
    costumes=[read_template(registered)] if registered else [costume(role) for role in ROLES]
    art=output if registered else ART
    if not check: art.mkdir(parents=True,exist_ok=True)
    atlas = Image.new("RGBA",(CELL*6,CELL*len(costumes)))
    motion = Image.new("RGBA",(CELL*basic,(CELL-LOWER_Y)*len(costumes)*4))
    outlines=[]; contacts=[]
    for row,(parts,tops,legs) in enumerate(costumes):
        for col,part in enumerate(parts): atlas.alpha_composite(part,(CELL*col,CELL*row))
        outlines.append([hull(image) for image in parts])
        for back,top in enumerate(tops):
            feet=[]
            for frame in range(total):
                bank_row = 2*row+back
                column = frame
                if frame >= basic:
                    column = frame-basic
                    bank_row += 2*len(costumes)
                    tile = stomp_tile(parts[3 if back else 0], top, legs, column/(STOMP_FRAMES-1))
                elif frame == 2*STRIDE_FRAMES:
                    tile=parts[3 if back else 0].crop((0,LOWER_Y,48,48))
                else:
                    tile=legs_for(frame,top,legs)
                motion.alpha_composite(tile,(CELL*column,bank_row*(CELL-LOWER_Y)))
                # Store the full contact hull so even a tilted planted shoe stays on the floor.
                h=[(x,y+LOWER_Y/2) for x,y in hull(tile)]
                feet.append(h)
            contacts.append(feet)
    header="extends RefCounted\n## Generated by tools/build_worker_performance.py. Coordinates are source pixels.\n"
    def table(name, groups):
        return "const "+name+" := [\n"+"".join("\t[\n"+"".join("\t\t["+", ".join("Vector2(%g,%g)"%pt for pt in h)+"],\n" for h in group)+"\t],\n" for group in groups)+"]\n"
    def emit_image(name,img):
        path=art/name
        if check:
            assert Image.open(path).convert("RGBA").tobytes()==img.tobytes(),path
        else: img.save(path)
    emit_image("performance.png",atlas)
    emit_image("steps.png",motion)
    text=header+f"const GAIT_FRAMES := {STRIDE_FRAMES}\nconst SEATED_FRAMES := {SEAT_FRAMES}\nconst STOMP_FRAMES := {STOMP_FRAMES}\nconst STOMP_ROW_OFFSET := {2*len(costumes)}\n"+table("CONTOURS",outlines)+table("STEP_CONTOURS",contacts)
    if not registered:
        text += stride_axes_table()
    target=(art/"contours.gd") if registered else (DATA/"worker_contours.gd")
    if check: assert target.read_text(encoding="utf8")==text
    else: target.write_text(text,encoding="utf8")
    emotion_contacts = art/"emotion_contours.gd" if registered else DATA/"pixel_emotion_contours.gd"
    bake_emotions(costumes, art, emotion_contacts, hull, rigid_leg, check)
    seat_registration = art/"seat_registration.gd" if registered else DATA/"worker_seat_registration.gd"
    bake_seating(costumes, art, seat_registration, check)
    if registered:
        resource = """[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://scripts/story/pixel_actor_appearance.gd" id="1"]
[ext_resource type="Texture2D" path="performance.png" id="2"]
[ext_resource type="Texture2D" path="steps.png" id="3"]
[ext_resource type="Script" path="contours.gd" id="4"]
[ext_resource type="Texture2D" path="emotions.png" id="5"]
[ext_resource type="Script" path="emotion_contours.gd" id="6"]
[ext_resource type="Texture2D" path="seated.png" id="7"]
[ext_resource type="Script" path="seat_registration.gd" id="8"]

[resource]
script = ExtResource("1")
body_atlas = ExtResource("2")
step_atlas = ExtResource("3")
contours = ExtResource("4")
emotion_atlas = ExtResource("5")
emotion_contours = ExtResource("6")
seated_atlas = ExtResource("7")
seat_registration = ExtResource("8")
"""
        if check: assert (art/"appearance.tres").read_text(encoding="utf8")==resource
        else: (art/"appearance.tres").write_text(resource,encoding="utf8")
    print(f"{len(costumes)} registered costumes; {total*len(contacts)} connected lower-body poses; neutral reconstruction exact.")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true",help="Verify generated assets without writing")
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument("--template",type=Path,help="Export the engineer's 288 x 96 registration sheet as an example")
    mode.add_argument("--registered",type=Path,help="Build the shared poses for another character from a registered sheet")
    parser.add_argument("--out",type=Path,help="Destination for the new character's appearance resource and atlases")
    args=parser.parse_args()
    if bool(args.registered)!=bool(args.out): parser.error("--registered and --out are used together")
    if args.template:
        if args.check: parser.error("--template writes an example; omit --check")
        write_template(args.template)
    else:
        render(args.check,args.registered,args.out)
