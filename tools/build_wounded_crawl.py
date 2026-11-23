"""Bake the approved one-handed crawl onto the live characters' source pixels."""
import argparse
from itertools import groupby
from math import pi, sin
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

from worker_rigid_parts import blank, bounds, grip, low, piece, seat_at_collar, shift, turn

PROJECT = Path(__file__).resolve().parents[1]
ART = PROJECT / "art"
ROWS = (
    ("Employee_men_32x32", 32, 0, (11, 26), 12, (134, 149, 15), (-11, 4)),
    ("Engineer", 0, 0, (10, 26), 44, (102, 117, 79), (-12, 5)),
    ("waitress", 0, -3, (10, 27), 76, (102, 117, 47), (-12, 3)),
    ("Scientist", 0, -3, (10, 26), 44, (102, 117, 79), (-11, 4)),
    ("Scientist2", 0, -3, (10, 26), 44, (102, 117, 79), (-11, 4)),
)
GROUND = 54
CROP = (8, 0, 72, 56)
COLUMNS = 24
FALL_TICKS, PULL_TICKS, REST_TICKS = 36, 108, 20


def window(t, start, end):
    t = max(0., min(1., (t - start) / (end - start)))
    return t * t * (3. - 2. * t)


def effort(phase):
    weak = phase >= .5
    local = 2. * phase - int(weak)
    distance = 3. if weak else 7.
    reach = window(local, .23 if weak else .13, .48 if weak else .37)
    pull = window(local, .54 if weak else .42, .79 if weak else .73)
    release = window(local, .78 if weak else .72, .98)
    return distance, reach, pull, release, sin(pi * reach), reach * (1. - release)


def register(row):
    name, rear, back_x, (hip_x, hip_y), boot_y, (glove_left, glove_right, glove_y), sockets = row
    sheet = Image.open(ART / "Dream/enemy" / (name + ".png")).convert("RGBA")
    boots = [sheet.crop((x, boot_y, x+4, boot_y+9)) for x in (108, 113)]
    gloves = [sheet.crop((x, glove_y, x+5, glove_y+4)) for x in (glove_left, glove_right)]
    # Align the authored soles to one floor line, even with the different skirt.
    upper_y = 36 - hip_y
    tops, standing = [], []
    for eye in range(4):
        top = Image.new("RGBA", (48, 48))
        x, y = (64, rear) if eye == 3 else (32, eye * 32)
        top.alpha_composite(sheet.crop((x, y, x+32, y+32)), (8 + (back_x if eye == 3 else 0), upper_y))
        tops.append(top)
        original = Image.new("RGBA", (48, 48))
        for i, boot in enumerate(boots):
            original.alpha_composite(boot, (8 + hip_x + i*5, 36))
        original.alpha_composite(top)
        standing.append(original)
    collar_overlap = 2.0 if name == "waitress" else 0.0
    return standing, tops, boots, gloves, (40. + sockets[0] + 2.5, 40. + sockets[1] + 2.5), upper_y + 22, collar_overlap


def mark_main_component(image, threshold):
    mask = image.getchannel("A").point(lambda alpha: 255 if alpha > threshold else 0)
    points = ((x,y) for y in range(image.height) for x in range(image.width))
    runs = (list(run) for occupied, run in groupby(points, mask.getpixel) if occupied)
    ImageDraw.floodfill(mask, max(runs, key=len)[0], 128)
    return mask


def fit_dress_boot(boot, cloth):
    # A one-pixel fold of the rotated hem can split from the skirt.
    # Register each shoe on the connected fabric, with three pixels under it.
    offsets = sorted(((x,y) for x in range(-6,7) for y in range(-6,7)),
                     key=lambda p: p[0]**2 + 1.5*p[1]**2)
    for x,y in offsets:
        candidate = shift(boot,x,y)
        overlap = ImageChops.multiply(cloth, candidate.getchannel("A"))
        if sum(overlap.histogram()[65:]) >= 3:
            return candidate
    raise ValueError("Could not fit the dress boot on the hem")


def silhouette(outfit, eye, amount, phase, last_breath):
    standing, tops, boots, _, _, collar, collar_overlap = outfit
    if amount <= 0.0:
        body = blank()
        body.alpha_composite(standing[eye], (16, 9))
        return body
    distance, _, pull, release, _, strain = effort(phase)
    settled = window(amount, .15, .96)
    lean = window(amount, 0., .86)
    sag = window(amount, .65, 1.)
    breath = sin(2*pi*phase)**2
    cx = 38. - 2.4*lean - 1.15*strain*settled
    cy = 36.
    torso_pitch = amount * (84. - 4.*strain)
    torso = piece(tops[eye].crop((0, collar, 48, collar+10)), (22, 0), (cx, cy), torso_pitch)
    head = piece(standing[eye].crop((0, 0, 48, collar)), (22, collar),
                 (round(cx-.9*sag), round(cy)), amount*(63.-13.*strain+2.*breath+2.*last_breath))
    ground = low(torso) + 1
    head = shift(head, collar_overlap*settled, settled*(ground-low(head)-3.*strain+last_breath))
    head = seat_at_collar(head, torso, 64)
    cloth = mark_main_component(torso, 64).point(lambda alpha: 255 if alpha == 128 else 0) if collar_overlap else None
    feet = []
    local = 2.*phase - int(phase >= .5)
    for i, boot in enumerate(boots):
        hip_x, hip_y = turn(-2.+5.*i, 4., torso_pitch)
        lag = pull * (1.-release)
        angle = amount * ((88. if i == 0 else 78.) + (1.-2.*i)*2.1*lag)
        toe_release = window(local, .62+.05*i, .90+.05*i)
        drag = min(3.2, distance * max(0., pull-toe_release))
        shoe = piece(boot, (2,0), (cx+hip_x+sag*(1.4+drag), cy+hip_y), angle)
        shoe = shift(shoe, 0, settled * (ground - 2*i - low(shoe)))
        feet.append(fit_dress_boot(shoe, cloth) if cloth is not None else seat_at_collar(shoe, torso, 64))
    body = blank()
    for layer in (feet[1], feet[0], torso, head):
        body.alpha_composite(layer)
    return shift(body, 0, GROUND-low(body))


def draw(outfit, eye, amount, phase, brace, last_breath):
    body = silhouette(outfit, eye, amount, phase, last_breath)
    # Seed the main silhouette from its widest run. A rotated outline may
    # have a single dangling edge pixel below the main contact strip.
    mask = mark_main_component(body, 12)
    # Tiny diagonal hair or antialias fringes may be disconnected at source
    # resolution. A detached shoe or split collar fails the structural check.
    assert mask.histogram()[255] <= 12, ("disconnected", eye, amount, phase, mask.histogram()[255])

    distance, reach, pull, _, lift, strain = effort(phase)
    near_x, far_x = outfit[4]
    near = window(amount, .06, .83)
    far = window(amount, .17, .93)
    palm_x = brace - distance*(reach-pull)
    hands = (
        (near_x + (palm_x-near_x)*near, 44.+(8.-1.7*lift)*near+2.*sin(pi*near)),
        (far_x + (36.5-.8*strain-far_x)*far,
         44.+(5.+.7*sin(2*pi*phase)**2+last_breath)*far),
    )
    for glove, (x,y) in zip(outfit[3], hands):
        body.alpha_composite(grip(glove,x,y))
    box = bounds(body)
    assert box[0] >= CROP[0] and box[2] <= CROP[2] and box[3] == GROUND, box
    return body.crop(CROP)


def build(check):
    frames, tiles, unique = [], [], {}
    for row in ROWS:
        outfit = register(row)
        for eye in range(4):
            reference = silhouette(outfit, eye, 1., .20, 0.)
            # One support socket for the full stroke keeps the planted palm fixed.
            brace = min(x+max(0,50-y) for y in range(40,GROUND) for x in range(reference.width)
                        if reference.getpixel((x,y))[3]>12) + 3.5
            poses = [(window(t/FALL_TICKS,0.,1.), 0., 0.) for t in range(FALL_TICKS+1)]
            poses += [(1., t/PULL_TICKS, 0.) for t in range(PULL_TICKS+1)]
            poses += [(1., 0., window(t/REST_TICKS, 0., 1.)) for t in range(REST_TICKS+1)]
            indices = []
            for amount, phase, limp in poses:
                try:
                    tile = draw(outfit, eye, amount, phase, brace, limp)
                except (ValueError, AssertionError) as error:
                    raise ValueError((row[0], eye, amount, phase, limp, str(error))) from error
                pixels = tile.tobytes()
                if pixels not in unique:
                    unique[pixels] = len(tiles)
                    tiles.append(tile)
                indices.append(unique[pixels])
            assert indices[FALL_TICKS] == indices[FALL_TICKS+1] == indices[FALL_TICKS+1+PULL_TICKS]
            frames.append(indices)

    boxes = [tile.getbbox() for tile in tiles]
    centre_x = 40 - CROP[0]
    reach = max(max(centre_x - box[0], box[2] - centre_x) for box in boxes)
    top = min(box[1] for box in boxes)
    atlas_crop = (centre_x - reach, top, centre_x + reach, GROUND - CROP[1])
    width, height = reach * 2, atlas_crop[3] - top
    atlas = Image.new("RGBA", (COLUMNS*width, ((len(tiles)+COLUMNS-1)//COLUMNS)*height))
    for index, tile in enumerate(tiles):
        atlas.paste(tile.crop(atlas_crop), ((index%COLUMNS)*width, (index//COLUMNS)*height))
    target = ART / "characters/workers/wounded_crawl.png"
    registration = PROJECT / "scripts/story/wounded_crawl_registration.gd"
    data = "extends RefCounted\n## Generated by tools/build_wounded_crawl.py from the live character atlases.\n"
    data += f"const COLUMNS := {COLUMNS}\nconst CELL := Vector2i({width},{height})\n"
    data += f"const ORIGIN := Vector2({reach},{height})\n"
    data += f"const DOWN_TICKS := {FALL_TICKS}\nconst PULL_TICKS := {PULL_TICKS}\nconst REST_TICKS := {REST_TICKS}\n"
    data += "const FRAMES := [\n" + "".join("\t"+str(row)+",\n" for row in frames) + "]\n"
    if check:
        assert Image.open(target).convert("RGBA").tobytes() == atlas.tobytes()
        assert registration.read_text(encoding="utf-8") == data
    else:
        atlas.save(target)
        registration.write_text(data, encoding="utf-8")
    print(f"{len(ROWS)} costumes, {len(frames)} tracks, {len(tiles)} connected pixel cels ({atlas.width}x{atlas.height})")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    build(parser.parse_args().check)
