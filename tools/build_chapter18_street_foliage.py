"""Paint the original UV atlas used by the 1-8 promenade tree models."""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw


CELL = 96
SCALE = 4
PIGMENTS = (
    ((113, 58, 41), (192, 118, 69), (219, 151, 85)),  # copper beech
    ((83, 42, 51), (158, 81, 79), (197, 117, 113)),  # purple-leaf plum
    ((99, 67, 44), (162, 127, 69), (201, 155, 89)),  # zelkova
)


def paint_spray(species, alternate):
    rng = random.Random(4271 + 53 * species + 761 * alternate)
    transparent = (139, 92, 64, 0)
    im = Image.new("RGBA", (CELL * SCALE, CELL * SCALE), transparent)
    draw = ImageDraw.Draw(im)

    def pos(p):
        return (round(p.real * SCALE), round(p.imag * SCALE))

    def line(points, color, width):
        draw.line([pos(p) for p in points], fill=color, width=max(1, round(width * SCALE)))

    def leaf(root, direction, length):
        normal = direction * 1j
        half = length * (0.29, 0.33, 0.21)[species]
        side = [(0, 0), (.21, .56), (.46, 1), (.70, .75), (.83, .46), (1, 0)]
        a = [root + direction * t * length + normal * y * half for t, y in side]
        b = [root + direction * t * length - normal * y * half * .87 for t, y in side]
        ink = rng.choice(PIGMENTS[species])
        gain = rng.uniform(.88, 1.07)
        color = tuple(min(255, int(c * gain)) for c in ink)
        draw.polygon([pos(p) for p in a + b[-2:0:-1]], fill=(*color, 255))
        draw.polygon([pos(p) for p in b], fill=tuple(round(c * .78) for c in color) + (255,))
        if length > 8.6:
            line([root + direction * length * .14, root + direction * length * .77],
                 (*tuple(min(255, round(c * 1.13)) for c in color), 255), .47)

    bend = (-1 if alternate else 1) * rng.uniform(4, 9)

    def stem(t):
        return complex(48 + bend * math.sin(t * 2.6), 91 - 78 * t)

    twig = (94, 67, 52, 255)
    line([stem(i / 20) for i in range(21)], twig, 1.55)
    for row in range(7):
        for sign in (-1, 1):
            t = .075 + .114 * row + (.038 if sign > 0 else 0)
            start = stem(t)
            width = (12 + 19 * math.sin(math.pi * (t + .04))) * rng.uniform(.89, 1.04)
            axis = complex(sign * width, -rng.uniform(8, 14))
            arc = complex(-sign * 2, 4)
            def rachis(f):
                return start + axis * f + arc * math.sin(f * math.pi)
            line([rachis(f / 8) for f in range(9)], twig, .92)
            for pair in range(3):
                for side in (-1, 1):
                    f = .22 + pair * .26 + (.065 if side == 1 else 0)
                    direction = complex(sign * rng.uniform(.60, 1.04), side * rng.uniform(.44, .84) - .25)
                    leaf(rachis(f), direction / abs(direction), rng.uniform(6.8, 10.2) * (1 - .20 * t))
            leaf(rachis(.94), axis / abs(axis), rng.uniform(6.1, 9))
            if species == 1 and (row + sign + alternate) % 3 == 0:
                for j in range(4):
                    center = rachis(.45 + j * .11) + complex(rng.uniform(-2, 2), rng.uniform(-3, 2))
                    x, y = pos(center)
                    radius = SCALE * rng.uniform(.73, 1.28)
                    draw.ellipse((x-radius, y-radius, x+radius, y+radius), fill=(217, 163, 157, 255))
    leaf(stem(.94), complex(.17, -.985), 10)
    return im.resize((CELL, CELL), Image.Resampling.LANCZOS)


if __name__ == "__main__":
    atlas = Image.new("RGBA", (CELL * 2, CELL * 3))
    for kind in range(3):
        for variant in range(2):
            atlas.paste(paint_spray(kind, variant), (variant * CELL, kind * CELL))
    target = Path(__file__).resolve().parents[1] / "art/chapter18_air_chase/terrace_leaf_sprays.png"
    atlas.save(target)
