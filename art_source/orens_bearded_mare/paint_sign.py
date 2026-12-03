"""Rook's recollection of the painted wagon sign. No change to Bram's mare."""
from pathlib import Path
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent / "bram_cart_mare"))
from author_mare import Horse

W, H = 672, 388
V = np.asarray
DEST = HERE.parents[1]/"outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props/greyfen/orens_bearded_mare.webp"
INK = {"Main":(203,159,112), "Main_Dark":(175,126,86), "Main_Light":(215,173,122),
       "Muzzle":(190,162,130), "Hair":(96,77,65), "Hooves":(99,81,63),
       "Eye_White":(204,183,146), "Eye_Black":(54,49,43)}


def plank():
    y,x = np.mgrid[:H,:W]
    rng = np.random.default_rng(5103)
    rings = y*.25 + .000043*(x-179)**2 + 2.3*np.sin(x*.009+y*.024)
    figure = 2.8*np.sin(rings) + 2.3*np.sin(rings*3.7) + 1.2*np.sin(rings*10.1)
    base = 8*np.exp(-((x-285)/280)**2-((y-131)/176)**2) + figure + rng.normal(0,1.1,x.shape)
    shade = np.array([95.,66.,43.])+base[:,:,None]
    board = Image.fromarray(np.uint8(np.clip(shade,0,255))).convert("RGBA")
    mask = Image.new("L",(W,H))
    perimeter = [(36,53),(115,46),(167,47),(208,45),(337,43),(455,45),(491,42),
                 (624,49),(637,62),(639,175),(637,181),(640,196),(637,324),(626,338),
                 (573,338),(564,335),(545,339),(387,341),(353,340),(202,345),
                 (126,344),(46,347),(33,338),(32,253),(35,228),(32,201),(34,83)]
    ImageDraw.Draw(mask).polygon(perimeter,fill=255)
    draw = ImageDraw.Draw(board)
    draw.line(perimeter+[perimeter[0]],fill=(65,47,36),width=4)
    draw.line([(40,59),(119,51),(210,50),(339,48),(457,50),(491,47),(620,55)],fill=(143,105,75),width=2)
    draw.line([(39,200),(143,201),(249,198),(418,197),(519,195),(635,198)],fill=(69,47,36),width=2)
    draw.line([(39,202),(143,203),(249,200),(418,199),(519,197),(635,200)],fill=(123,88,60))
    brush = random.Random(338)
    for _ in range(145):
        sx,sy = brush.uniform(39,628),brush.uniform(53,337)
        l = brush.uniform(2,31)
        draw.line([(sx,sy),(sx+.45*l,sy+.6),(sx+l,sy+brush.uniform(-.5,.9))],fill=(86,61,44))
    for cx,cy in [(64,74),(608,69),(65,319),(606,311)]:
        draw.ellipse((cx-3,cy-2,cx+4,cy+4),fill=(57,46,38))
        draw.line((cx-1,cy-1,cx+2,cy-1),fill=(135,117,91),width=1)
    board.putalpha(mask)
    return board


def picture():
    horse = Horse()
    # A slightly oblique profile separates the near and far legs. The outline
    # comes straight from the same shaped, unsaddled horse that pulls Bram's cart.
    side = V([.22,0.,-.976]); depth = V([.976,.04,.22])
    rows = []
    lo = np.full(2,np.inf)
    hi = -lo
    for material,p,tri,_ in horse.parts:
        plane = np.column_stack((p@side, -p[:,1]))
        lo,hi = np.minimum(lo,plane.min(axis=0)), np.maximum(hi,plane.max(axis=0))
        for face in tri:
            rows.append((p[face].mean(axis=0)@depth, material, plane[face], p[face]))
    scale = min(434/(hi[0]-lo[0]),242/(hi[1]-lo[1]))
    def project(v):
        return ((v-(hi+lo)*.5)*scale+V([335,184]))
    canvas = plank()
    paint = Image.new("RGBA",(W,H))
    draw = ImageDraw.Draw(paint)
    for _,material,tri,points in sorted(rows,key=lambda a:a[0]):
        rgb = V(INK[material],float)
        if material.startswith("Main"):
            # Broad painted value masses carry the belly and haunch; render no wire edges.
            rgb += 5*np.sin(points[:,1].mean()*3.6)
        draw.polygon([tuple(q) for q in project(tri)],fill=tuple(np.uint8(rgb))+(255,))
    # Oren's alteration is a child's bunched set of strokes. Start each at
    # the underside of the painted muzzle and trail back into one wonky point.
    horse_mask = paint.getchannel("A")
    muzzle = next(p for k,p,_,_ in horse.parts if k=="Muzzle")
    chin = muzzle[np.argmin(np.linalg.norm(muzzle-[.058,1.49,1.45],axis=1))]
    jawx,jawy = project(V([chin@side,-chin[1]]))
    rng = random.Random(1825)
    roots = []
    for x in np.linspace(jawx-11,jawx+22,13):
        marks = [y for y in range(int(jawy)-17,int(jawy)+23) if horse_mask.getpixel((round(x),y))>0]
        roots.append((x,(max(marks) if marks else jawy)-2.))
    tail = (jawx+19,max(y for _,y in roots)+34.)
    shape = roots+[(jawx+20,tail[1]-3),tail,(jawx+12,tail[1]-5)]
    draw.polygon(shape,fill=(62,56,51,255))
    for i,(x,y) in enumerate(roots):
        dy = rng.uniform(21,38)
        ex = tail[0]+(i-6)*.8 + rng.uniform(-2.8,2.)
        rgb = rng.choice([(58,53,50),(66,60,55),(77,67,57),(86,75,65)])
        draw.line([(x,y-1),(x+1+rng.uniform(-1,1),y+dy*.29),(ex-2,y+dy*.78),(ex,y+dy)],fill=rgb+(255,),width=rng.choice([2,3,4]))
    # Pigment skips some pores of the grain. Both pictures belong on this wood.
    a = np.asarray(paint.getchannel("A"),dtype=float)
    y,x = np.mgrid[:H,:W]
    grain = .81+.11*np.sin(y*.71+.43*np.sin(x*.045))**2
    grain *= 1-.46*(np.random.default_rng(378).random(a.shape)>.966)
    paint.putalpha(Image.fromarray(np.uint8(a*grain)))
    return Image.alpha_composite(canvas,paint)


if __name__ == "__main__":
    picture().save(DEST,lossless=False,quality=88,method=6,exact=True)
    print(DEST.name,DEST.stat().st_size,"bytes")
