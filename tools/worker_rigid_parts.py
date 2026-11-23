"""Rigid costume sampling on an 80 by 64 source cell."""
import math
from PIL import Image, ImageChops
SIZE = (80,64)
def turn(x,y,pitch):
    a=math.radians(pitch);c=math.cos(a);s=math.sin(a)
    return c*x+s*y,-s*x+c*y

def piece(image,pivot,at,pitch):
    c,s=turn(1,0,pitch);s=-s
    x,y=at
    return image.transform(SIZE,Image.Transform.AFFINE,
            (c,-s,pivot[0]-c*x+s*y,s,c,pivot[1]-s*x-c*y),Image.Resampling.NEAREST)

def blank():return Image.new('RGBA',SIZE)
def shift(layer,dx,dy):
    out=blank();out.alpha_composite(layer,(round(dx),round(dy)));return out
def bounds(img):
    return img.getchannel('A').point(lambda a:255 if a>12 else 0).getbbox()
def low(img):return bounds(img)[3]
def seat_at_collar(head,coat,max_bottom):
    # The collar is in a different place under each haircut. Fit the rigid head to actual cloth texels.
    mask=coat.getchannel("A").point(lambda a:255 if a>12 else 0)
    contact=mask.copy()
    for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
        around=Image.new("L",SIZE);around.paste(mask,(dx,dy))
        contact=ImageChops.lighter(contact,around)
    ordered=sorted(((x,y) for x in range(-5,6) for y in range(-4,5)),key=lambda d:(d[0]*d[0]+1.4*d[1]*d[1],-d[0]))
    base=low(head)
    for dx,dy in ordered:
        if base+dy>max_bottom: continue
        fitted=head if (dx,dy)==(0,0) else shift(head,dx,dy)
        overlap=ImageChops.multiply(contact,fitted.getchannel("A"))
        if sum(overlap.histogram()[13:])>=3: return fitted
    raise ValueError("Could not seat the registered head on its coat")

def grip(tile,x,y):
    im=blank();im.alpha_composite(tile,(round(x-2.5),round(y-2)));return im
