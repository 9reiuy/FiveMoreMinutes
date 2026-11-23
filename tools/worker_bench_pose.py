"""Seated performance on the same support marks as the standing costume."""
from PIL import ImageDraw
from worker_rigid_parts import SIZE, blank, piece, seat_at_collar
from worker_seated_cloth import jacket


def ease(x):
    x=min(1.,max(0.,x))
    return x*x*(3-2*x)


def keyed(t, keys):
    for (a,one),(b,two) in zip(keys,keys[1:]):
        if t<=b:
            weight=ease((t-a)/(b-a))
            return tuple(u+(v-u)*weight for u,v in zip(one,two))
    return keys[-1][1]


# Anticipate forward, lower the hips over the seat, then let the back settle.
# The collar does not share the root or head rotation. This gives the small
# strip of visible costume two different axes above and below the waist.
COLLAR=((0,(38,41)),(.22,(36,41.4)),(.49,(36.6,43.3)),
        (.72,(39.5,45.6)),(.87,(41.8,45)),(1,(41.5,44.4)))
WAIST=((0,(38,49)),(.22,(38.2,49)),(.50,(39.6,49.2)),
       (.72,(39.4,49.2)),(1,(38.3,48.1)))
CHIN=((0,(0,)),(.25,(6,)),(.52,(7,)),(.72,(.5,)),(.91,(-6.5,)),(1,(-6.,)))
NEAR_HAND=((0,(30.5,44)),(.21,(29.8,43.3)),(.46,(30.8,45.3)),
           (.74,(33.1,47.8)),(1,(35.0,48.9)))
FAR_HAND=((0,(45.5,44)),(.16,(46.2,44.1)),(.47,(47.5,47.3)),
          (.67,(47.5,48.3)),(.81,(46.8,48.3)),(1,(45.5,47.2)))
SOLES=((36,54),(41,54))


def bench_parts(parts,tops,legs,eye,progress,fatigue=0.):
    progress=max(0.,min(1.,progress))
    bow=ease(min(1.,max(0.,fatigue)))
    folded=ease((progress-.17)/.70)
    neck_x,neck_y=keyed(progress,COLLAR)
    waist=keyed(progress,WAIST)
    neck=(neck_x-5.6*bow,neck_y+1.6*bow)
    pitch=keyed(progress,CHIN)[0]+18.*ease((fatigue-.06)/.89)
    coat=jacket(tops[int(eye==3)],eye==3,neck,waist,folded)
    head=piece(parts[eye].crop((0,0,48,32)),(22,32),(round(neck[0]),round(neck[1])),pitch)
    head=seat_at_collar(head,coat,SIZE[1])
    body=blank()
    shoes=[]
    trousers=[]
    for strip,(x,y) in zip(legs,SOLES):
        trouser=blank()
        covered=round(5*folded)
        trouser.alpha_composite(strip.crop((0,covered,4,strip.height)),(x-2,y-strip.height+covered))
        shoe=blank()
        shoe.alpha_composite(strip.crop((0,6,4,9)),(x-2,y-3))
        trousers.append(trouser)
        shoes.append(shoe)
        body.alpha_composite(trouser)
    body.alpha_composite(coat)
    body.alpha_composite(head)
    if progress<=0 and fatigue<=0:
        body=blank()
        body.alpha_composite(parts[eye],(16,9))
    near=keyed(progress,NEAR_HAND)
    far=keyed(progress,FAR_HAND)
    # The planted near wrist stays on the near thigh. The other hand loosens
    # a fraction later than the chest. Neither hand gets pulled with the head.
    far=(far[0]-.8*ease((fatigue-.3)/.70),far[1]+.8*ease((fatigue-.45)/.55))
    return body,[near,far],{'soles':SOLES,'hips':((36,48),(41,48)),'neck':neck,
        'head':head,'coat':coat,'shoes':shoes,'trousers':trousers,
        'seat':(41,48),'pitch':pitch}


def verify_connected(body,soles):
    mask=body.getchannel("A").point(lambda a:255 if a>12 else 0)
    floor_seed=next((x,53) for x in range(SIZE[0]) if mask.getpixel((x,53))==255)
    ImageDraw.floodfill(mask,floor_seed,128)
    for x,y in soles:
        xy=(round(x),round(y)-2)
        if mask.getpixel(xy)!=128: raise ValueError(("disconnected shoe",xy))
    return mask.histogram()[255]
