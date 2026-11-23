"""Draw the sitting jacket from the registered garment, in its native palette and texels."""
from collections import Counter
from functools import lru_cache
from PIL import Image
from worker_rigid_parts import blank

# A cut through the waist exposes a near thigh-plane and the hanging front edge.
# The high corner sits under the rear quarter of the jacket. All exposed legs
# belong underneath this panel. Both feet are still vertical below the front edge.
FRONT = (
    "........issssi",
    ".....issffsfsi",
    "..isffffffsfsi",
    ".iffttffssffsi",
    "issssffssffssi",
    ".........sssi.",
)
BACK = (
    ".......issffsi",
    "....isffffsfsi",
    "..isfttfffsssi",
    ".ifssffsssffsi",
    "isssffssfffssi",
    ".........ssii.",
)


def luminance(ink):
    return .2126*ink[0]+.7152*ink[1]+.0722*ink[2]


@lru_cache(maxsize=32)
def lap_key(garment_bytes, rear):
    pixels = Image.frombytes('RGBA', (48,9), garment_bytes)
    colors = Counter(color for color in pixels.getdata() if color[3] > 12)
    fabric = max(colors, key=lambda c: colors[c] if luminance(c)>82 else 0)
    outline = min((c for c in colors if colors[c]>=2),key=luminance)
    neutral = [c for c in colors if abs(c[0]-c[2])<16 and luminance(c)>120]
    if fabric[0]-fabric[2]>55:  # safety jacket and reflective tape
        ochres = [c for c in colors if c[0]-c[2]>45 and c!=fabric]
        shade = min(ochres,key=luminance) if ochres else fabric
        tape = min(neutral,key=luminance) if neutral else fabric
    else:
        mates = [c for c in colors if 82<luminance(c)<luminance(fabric)-5]
        shade = max(mates,key=luminance) if mates else fabric
        tape = fabric
    inks = {'i':outline,'f':fabric,'s':shade,'t':tape}
    pattern = BACK if rear else FRONT
    tile = Image.new('RGBA',(len(pattern[0]),len(pattern)))
    for y,row in enumerate(pattern):
        for x,mark in enumerate(row):
            if mark!='.': tile.putpixel((x,y),inks[mark])
    return tile, inks


def jacket(top, rear, neck, waist, folded):
    source = top.crop((0,32,48,41))
    layer = blank()
    # This wedge starts hidden inside the jacket. The jacket tail settles onto
    # the bench and opens over it continuously, like cloth spreading over a lap.
    key,inks = lap_key(source.tobytes(),rear)
    width = round(5 + 9*folded)
    depth = round(1 + 5*folded)
    front = round(36 - 4*folded)
    hem = round(48 + 4*folded)
    patch = key.resize((width,depth),Image.Resampling.NEAREST)
    layer.alpha_composite(patch,(front,hem-depth))
    # The part above the waist uses the original lapels, blue collar or work
    # jacket stripes. The collar and waist travel on separate physical paths.
    first = round(neck[1])
    last = round(waist[1])
    remaining = 9-round(4*folded)
    for y in range(first,last+1):
        depth_fraction=(y+.5-first)/(last+1-first)
        scanline=min(remaining-1,int(depth_fraction*remaining))
        sleeve_x=neck[0]+(waist[0]-neck[0])*depth_fraction
        strip=source.crop((0,scanline,48,scanline+1))
        layer.alpha_composite(strip,(round(sleeve_x-22),y))
    # The top plane of the thighs turns out of the waist at this crease.
    # Extend its existing shadow in whole texels as weight reaches the bench.
    crease=((3,-1,'i'),(2,-1,'s'),(1,0,'s'),(0,0,'i'),(-1,0,'s'),(-2,1,'s'))
    length=round(len(crease)*max(0.,(folded-.46)/.54))
    for dx,dy,ink in crease[:length]:
        xy=(round(waist[0])+dx,last+dy)
        if layer.getpixel(xy)[3]>12:
            layer.putpixel(xy,inks[ink])
    return layer
