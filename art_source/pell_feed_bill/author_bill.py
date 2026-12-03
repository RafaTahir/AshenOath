"""Make Pell's two-sided feed bill from drawn pencil and pen strokes.

Coordinates are millimetres on the 184 by 141 mm sheet. Run with the project's
art Python. The Godot baker cooks the paper and its marks into one native mesh.
"""
import json
import math
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DEST = ROOT / "outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props/greyfen/pell_feed_bill.res"
W, H = 184., 141.
TAU = math.tau
DARK = np.array([.246, .213, .179])
LIGHT = np.array([.486, .405, .316])
PAPER = np.array([.831, .77, .648])
IRON_GALL = np.array([.379, .313, .232])
FLOWER = np.array([.490, .296, .205])


def wrinkle(x,y):
    # The two side grips are flat. Between them the old fold has a shallow
    # ridge, and the bottom of the sheet curls a little toward its reader.
    gate=min(1.,max(0.,min(x,W-x)/11.))
    gate=gate*gate*(3.-2.*gate)
    belly=.95*math.sin(math.pi*x/W)*math.sin(math.pi*y/H)
    diagonal=math.exp(-((x-(.43*W+.12*(y-H*.5)))/2.35)**2)
    bottom=1.25*(y/H)**5*math.sin(2.15*math.pi*x/W)
    return gate*(belly+.42*diagonal+bottom)


def xyz(x,y,side,layer=0.):
    return [(x-W/2)*.001,(H/2-y)*.001,(wrinkle(x,y)+side*(.12+layer))*.001]


class Surface:
    def __init__(self):
        self.p,self.uv,self.rgb,self.tri=[],[],[],[]

    def vertex(self,point,color,uv):
        self.p.append(point)
        self.rgb.append(list(color))
        self.uv.append(uv)
        return len(self.p)-1

    def data(self):
        return {"p":np.round(self.p,7).ravel().tolist(),"c":np.round(self.rgb,4).ravel().tolist(),
                "uv":np.round(self.uv,5).ravel().tolist(),"i":np.asarray(self.tri).ravel().tolist()}


class Sheet:
    def __init__(self):
        self.random=np.random.default_rng(1637)
        self.paper=Surface()
        self.graphite=Surface()
        self.receipt=Surface()
        self._paper()

    def _paper(self):
        cols,rows=65,53
        edge_rows={}
        for side in (1,-1):
            indices=[]
            for j in range(rows):
                row=[]
                for i in range(cols):
                    x,y=W*i/(cols-1),H*j/(rows-1)
                    if j in (0,rows-1):
                        y+=(.21*math.sin(x*1.13)+.14*math.cos(x*.31))*min(x,W-x,1.)
                    if i in (0,cols-1) and abs(y-H*.5)>17:
                        x+=.16*math.sin(y*.96)*min(y,H-y,1.)
                    crease=math.exp(-((x-(.43*W+.12*(y-H*.5)))/1.8)**2)
                    depth=max(0.,min(x,W-x,y,H-y))
                    patina=.024*math.exp(-depth/4.2)+.024*crease
                    tone=1.-patina+.008*math.cos(y*.11+x*.021)+.005*math.sin(x*.083-y*.092)
                    color=PAPER*tone if side==1 else PAPER*tone*np.array([.987,.972,.945])
                    row.append(self.paper.vertex(xyz(x,y,side),color,[x/35.,y/35.]))
                    if i and j:
                        a,b=indices[-1][i-1],indices[-1][i]
                        c,d=row[i],row[i-1]
                        self.paper.tri.extend([(a,b,c),(a,c,d)] if side==1 else [(a,c,b),(a,d,c)])
                indices.append(row)
            edge_rows[side]=indices[0]+[r[-1] for r in indices[1:]]+indices[-1][-2::-1]+[r[0] for r in indices[-2:0:-1]]
        front,back=edge_rows[1],edge_rows[-1]
        for i in range(len(front)):
            nxt=(i+1)%len(front)
            self.paper.tri.extend([(front[i],back[i],back[nxt]),(front[i],back[nxt],front[nxt])])

    def stroke(self,points,width=.85,color=DARK,*,back=False,straight=False,pressure=.85,grain=True):
        points=np.asarray(points,dtype=float)
        extended=np.vstack([points[0],points,points[-1]])
        path=[]
        for i in range(1,len(extended)-2):
            a,b,c,d=extended[i-1:i+3]
            length=np.linalg.norm(c-b)
            segments=max(2,math.ceil(length/.75))
            for t in np.linspace(0,1,segments,endpoint=False):
                point=b+(c-b)*t if straight else .5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)
                path.append(point)
        path.append(points[-1])
        p=np.array(path)
        # Merchant's handwriting is readable with the bill turned over.
        if back: p[:,0]=W-p[:,0]
        forward=np.gradient(p,axis=0)
        norms=np.linalg.norm(forward,axis=1).clip(.0001)
        normal=np.column_stack([-forward[:,1],forward[:,0]])/norms[:,None]
        cumulative=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
        phase=self.random.uniform(0,TAU)
        sway=(.061 if back else .17)*np.sin(cumulative*1.1+phase)*np.sin(cumulative*.23+phase)
        p+=normal*sway[:,None]
        varying=1.+(.055 if back else .14)*np.sin(cumulative*.67+phase)
        taper=np.clip(np.minimum(cumulative,cumulative[-1]-cumulative)/max(1.,width*1.4),.19,1.)
        halfwidth=width*.5*varying*taper
        surface=self.receipt if back else self.graphite
        side=-1 if back else 1
        last=None
        for i,point in enumerate(p):
            rim=.44 if grain else .16
            tooth=(self.random.uniform(-.052,.05) if grain else .0)+.08*math.sin(cumulative[i]*.38+phase)
            center=np.asarray(color)+(PAPER-np.asarray(color))*np.clip(1.-pressure+tooth,0,1)
            row=[]
            for lateral,light in ((-1.,rim),(-.57,.02),(.44,0.),(1.,rim+.05)):
                x,y=point+normal[i]*halfwidth[i]*lateral
                colour=center+(PAPER-center)*light
                row.append(surface.vertex(xyz(x,y,side,.15),colour,[x/35.,y/35.]))
            if last is not None:
                for j in range(3):
                    a,b,c,d=last[j],last[j+1],row[j+1],row[j]
                    surface.tri.extend([(a,b,c),(a,c,d)] if back else [(a,c,b),(a,d,c)])
            last=row

    def loop(self,x,y,rx,ry,width=.85,color=DARK,offset=.0,pressure=.85):
        n=27
        theta=np.linspace(0,TAU,n)
        w=1.+.048*np.sin(3*theta+offset)+.021*np.cos(5*theta-offset)
        self.stroke(np.c_[x+rx*np.cos(theta)*w,y+ry*np.sin(theta)*w],width,color,pressure=pressure)


def creature(s):
    # Work outwards from the body in three pairs. The ends double back
    # into small blunt fingers. The top pair reach, the lower pair trail.
    arms=[
        [(78,53),(72,53),(63,47),(54,38),(47,38),(44,34),(47,47),(57,48),(66,56),(77,61)],
        [(105,52),(115,52),(126,45),(134,39),(137,32),(139,36),(137,46),(128,53),(113,60),(104,62)],
        [(76,68),(65,67),(54,65),(45,69),(37,66),(38,70),(44,74),(57,71),(69,75),(77,75)],
        [(104,67),(117,64),(127,60),(133,61),(145,57),(141,64),(133,69),(126,66),(115,74),(105,75)],
        [(78,82),(67,84),(60,91),(53,95),(49,103),(52,101),(61,99),(67,92),(78,90)],
        [(102,82),(110,87),(119,90),(124,99),(131,102),(126,105),(119,102),(115,96),(103,94)]]
    for i,limb in enumerate(arms):
        s.stroke(limb,1.65 if i in (0,3) else 1.43)
        a,b=np.array(limb[1]),np.array(limb[3])
        s.stroke([a+[0,1.5],(a+b)*.5+[.6,1.7],b+[.1,1.3]],.55,LIGHT,pressure=.8)
    s.stroke([(78,51),(74,61),(77,71),(75,81),(77,92),(73,101),(82,99),(84,103),
              (91,99),(95,104),(100,99),(106,101),(103,91),(106,80),(103,71),(106,60),(103,51)],1.83)
    for x,y,dx,dy in [(79,62,3,7),(84,63,3,12),(88,69,2,6),(92,62,4,10),(97,65,2,6),
                        (80,81,2,10),(85,79,3,15),(92,84,1,8),(96,77,2,18),(100,82,1,8)]:
        s.stroke([(x,y),(x+dx*.7,y+dy*.44),(x+dx*.3,y+dy)],.75,LIGHT)
    s.loop(90.3,44.8,15.1,12.4,1.86,offset=.7)
    s.loop(84.9,42.,1.28,1.6,1.13)
    s.loop(95.3,41.2,1.53,1.72,1.06)
    s.stroke([(81.5,46),(82.8,48.2),(86.2,50.3),(91,50.6),(96,48.7),(99.2,45.6)],1.34)
    # A large, deliberately jaunty hat, with its own warm band.
    s.stroke([(68,35.8),(76,34.1),(84,33.4),(94,31.9),(104,31.4),(111,32.1),
              (108,34.2),(99,35.4),(87,36.1),(74,37.7),(68,35.8)],1.66)
    s.stroke([(78,33.7),(78.5,27.8),(80,21.9),(85,22.7),(89.4,21.6),(94,20.5),
              (99.5,20.9),(102,25.2),(103.4,31.6)],1.78)
    s.stroke([(78.8,29.7),(84,30.4),(93.2,28.9),(101.9,27.5)],1.7,FLOWER)
    s.stroke([(81,27.2),(82.2,25.1),(86.6,25.4)],.54,LIGHT)


def flower(s,x,y,r,ground,phase):
    s.stroke([(x,y+r*.50),(x-.5,y+r+4),(x+r*.18,ground-6),(x+r*.22,ground)],.96,LIGHT)
    s.stroke([(x+r*.13,ground-6),(x-r*.57,ground-12),(x-r*.5,ground-8),(x+r*.1,ground-5)],.82,LIGHT)
    petals=6 if r>8 else 5
    for j in range(petals):
        a=TAU*j/petals+phase
        ray=np.array([math.cos(a),math.sin(a)])
        across=np.array([-ray[1],ray[0]])
        origin=np.array([x,y])
        reach=r*(.91+.12*math.sin(2.1*j+phase))
        pts=[origin+ray*r*.19,origin+ray*reach*.74-across*r*.24,
             origin+ray*reach-across*r*.06,origin+ray*reach*.89+across*r*.18,origin+ray*r*.24+across*r*.07]
        s.stroke(pts,.91,FLOWER,pressure=.94)
    s.loop(x,y,r*.21,r*.19,.9,DARK,phase)
    s.stroke([(x-.45,y),(x+.55,y+.4)],.58,DARK)


def sheep(s,x,y,size,mirror=False):
    def line(pts,width=.65):
        s.stroke([(x+(-a if mirror else a)*size,y+b*size) for a,b in pts],width,DARK)
    line([(-6,0),(-6.8,-1.9),(-5.8,-3),(-4.4,-3),(-3.6,-4.6),(-2.3,-4.1),
          (-.7,-4.8),(1,-4),(2.5,-4.3),(3.3,-3.2),(4.8,-3.4),(6,-1.8),
          (5.2,-.7),(4.8,1.1),(2.4,1.8),(-1.2,1.7),(-4.7,1.4),(-6,0)])
    line([(4.6,-2),(6.1,-3.7),(7.1,-3.1),(7.5,-1.5),(7.0,-.2),(5.4,-.7)])
    for a in (-4.2,-2.8,2.8,4.0):
        line([(a,1.1),(a+.25,3.4),(a-.45,3.6)],.49)


def drawing(s):
    creature(s)
    for values in [(25,30,9.3,60,.34),(27,87,13.4,119,-.15),(150.5,28.5,9.6,49,.57),
                   (154,79,11.7,105,.12),(143,116,5.8,130,-.41),(48,112,5.2,127,.32)]:
        flower(s,*values)
    sheep(s,77,117.7,.86)
    sheep(s,111,122.1,.71,True)
    for pts in [[(12,123),(23,122),(34,123.8)],[(55,126),(66,124.7),(82,124)],
                [(98,128),(107,127.3),(114,128.4),(120,126.8)],[(153,125),(162,124.5),(171,122.9)]]:
        s.stroke(pts,.57,LIGHT,pressure=.72)
    # The lower grounding strokes are made with the side of the pencil.
    for i in range(22):
        x=71+i*1.7
        s.stroke([(x-2,107+.8*math.sin(i*.7)),(x+1.6,106+.8*math.sin(i*.6))],.55,LIGHT,pressure=.44)


# The account on the other side is a few workman's marks in iron gall.
# Draw the hand rather than placing UI text on the back of the sheet.
LETTERS={
    "F":(6,[[(.2,8),(.8,3.6),(1.3,.4),(5.9,.15)],[(.8,3.7),(4.5,3.5)]]),
    "e":(4.1,[[(0,6.8),(1.9,5.8),(3.1,4.2),(2.2,3.8),(.7,4.8),(.4,6.6),(1.3,7.7),(2.6,7.5),(4,6.6)]]),
    "d":(4.9,[[(3.5,4.2),(2.2,3.8),(.7,5),(.4,7),(1.3,7.8),(3.2,6.6),(4.4,.3),
               (3.8,.7),(3.1,6.8),(3.5,7.7),(4.7,7.2)]]),
    "O":(6.8,[[(4.2,.3),(2.2,.65),(.55,3),(.35,5.7),(1.15,7.3),(3.1,7.85),
               (5.2,6.5),(6,4.1),(6.0,1.4),(4.5,.28),(3.1,1.1)]]),
    "a":(4.8,[[(3.4,4),(2.3,3.9),(.7,5.2),(.55,7.1),(1.5,7.6),(3.5,5.4),
               (3.9,3.8),(3.54,6.6),(3.9,7.6),(4.85,7.0)]]),
    "t":(3.55,[[(2.0,1.25),(1.6,3.6),(1.1,6.8),(1.45,7.7),(3.15,7.0)],[(0,4.14),(3.35,3.83)]]),
    "s":(3.9,[[(3.55,3.95),(2.2,3.65),(.86,4.6),(1.2,5.35),(2.75,6.15),
               (2.74,7.12),(1.35,7.76),(.15,7.1)]]),
    "B":(6.3,[[(.45,7.9),(1.35,.5),(3.65,.35),(5.22,1.1),(5,2.48),
               (2.0,3.85),(4.75,3.72),(5.7,4.73),(5.25,6.6),(3.4,7.72),(.55,7.8)]]),
    "r":(3.9,[[(0,7.55),(.75,3.95),(1.14,3.9),(1.08,6),(2.45,4.03),(3.53,4.23)]]),
    "n":(5.0,[[(0,7.65),(.65,4.04),(1.32,3.72),(1.02,6.77),(2.44,4.8),(3.55,3.89),
               (4.13,4.63),(3.63,6.97),(4.19,7.59),(4.95,7.04)]])}


def merchant_word(s,x,y,word,scale):
    for i,char in enumerate(word):
        advance,lines=LETTERS[char]
        jiggle=.11*math.sin(i*1.9+x*.133)
        for path in lines:
            pts=[(x+(a+.10*(7.5-b))*scale,y+(b+jiggle)*scale) for a,b in path]
            s.stroke(pts,.57*scale,IRON_GALL,back=True,pressure=.96,grain=False)
        x+=advance*scale


def feed_account(s):
    merchant_word(s,24,19,"Feed",1.8)
    merchant_word(s,27,55,"Oats",1.09)
    merchant_word(s,28,78,"Bran",1.04)
    for y in (43,70,94,117):
        s.stroke([(22,y+.4),(65,y),(113,y+.2),(162,y-.5)],.40,LIGHT,back=True,pressure=.65)
    for x in (100,145):
        s.stroke([(x+.35,39),(x,69),(x+.58,96),(x+.08,119)],.46,IRON_GALL,back=True,pressure=.71)
    for y,count in ((57,4),(80,2)):
        for i in range(count):
            x=109+i*3.4
            s.stroke([(x+.6,y-.4),(x+.2,y+3.7),(x-.2,y+7.8)],.60,IRON_GALL,back=True)
        if count==4:
            s.stroke([(107,y+6),(115,y+3),(122,y+.7)],.58,IRON_GALL,back=True)


def main():
    sheet=Sheet()
    drawing(sheet)
    feed_account(sheet)
    with tempfile.TemporaryDirectory(prefix="pell-feed-bill-") as name:
        tmp=Path(name)
        (tmp/"project.godot").write_text("config_version=5\n")
        bulk={"paper":sheet.paper.data(),"drawing":sheet.graphite.data(),"bill":sheet.receipt.data()}
        (tmp/"sheet.json").write_text(json.dumps(bulk,separators=(",",":")))
        rng=np.random.default_rng(1994)
        y,x=np.mgrid[:192,:192]
        fibers=244.+1.30*np.cos(TAU*(x/32.+y/192.))+.84*np.sin(TAU*y/8.)+rng.normal(0,2.1,x.shape)
        for _ in range(210):
            i,j=rng.integers(0,192,size=2)
            length=rng.integers(3,13)
            for n in range(length):
                xx=(j+n)%192
                yy=(i+n//5)%192
                fibers[yy,xx]-=float(rng.uniform(2.5,6.5))
        Image.fromarray(np.uint8(fibers.clip(0,255))).convert("RGB").save(tmp/"grain.png")
        subprocess.run(["godot","--headless","--path",str(tmp),"--script",str(HERE/"bake_bill.gd"),
                        "--",str(DEST)],check=True)


if __name__=="__main__":
    main()
