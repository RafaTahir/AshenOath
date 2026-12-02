"""Fit the folds and working end to Nera's existing rust scarf and coat.

python3 cut_crossing_scarf.py /tmp/nera-scarf.json
Pass that pattern to bake_crossing_scarf.gd in the game project.
"""
import json
import math
import struct
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[2] / "outputs/AshenOathTheRoadBetweenCrowns"
source = GAME / "assets_external/design_pack_v1/humans/C12_Nera.glb"
blob = source.read_bytes()
length = struct.unpack_from("<I", blob, 12)[0]
document = json.loads(blob[20:20+length])
buffer = blob[28+length:]


def read(index):
    a = document["accessors"][index]
    view = document["bufferViews"][a["bufferView"]]
    fmt = "<" + str({"VEC2": 2, "VEC3": 3, "VEC4": 4, "SCALAR": 1}[a["type"]]) + {
        5121: "B", 5123: "H", 5125: "I", 5126: "f"
    }[a["componentType"]]
    offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = view.get("byteStride", struct.calcsize(fmt))
    return [struct.unpack_from(fmt, buffer, offset + i*stride) for i in range(a["count"])]


def mix(a,b,t):
    return tuple(x+(y-x)*t for x,y in zip(a,b))


def unit(v):
    length = math.sqrt(sum(x*x for x in v))
    return tuple(x/max(length,1e-8) for x in v)


def blend_skin(entries):
    sums = {}
    for skin, amount in entries:
        for bone, weight in skin:
            sums[bone] = sums.get(bone,0.) + weight*max(0.,amount)
    best = sorted(sums.items(),key=lambda b:-b[1])[:4]
    total = sum(w for _,w in best)
    return [(b,w/total) for b,w in best if w>0.0]


class Triangle:
    def __init__(self, coords, points, skin):
        self.a,self.b,self.c = coords
        self.points = points
        self.skin = skin
        self.xmin,self.ymin = map(min,zip(*coords))
        self.xmax,self.ymax = map(max,zip(*coords))

    def sample(self,x,y):
        if x<self.xmin-1e-6 or x>self.xmax+1e-6 or y<self.ymin-1e-6 or y>self.ymax+1e-6:
            return None
        ax,ay=self.a; bx,by=self.b; cx,cy=self.c
        area=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
        if abs(area)<1e-10:
            return None
        a=((by-cy)*(x-cx)+(cx-bx)*(y-cy))/area
        b=((cy-ay)*(x-cx)+(ax-cx)*(y-cy))/area
        weights=(a,b,1.-a-b)
        if min(weights)<-1e-5:
            return None
        p=tuple(sum(f*q[j] for q,f in zip(self.points,weights)) for j in range(3))
        return p,blend_skin(zip(self.skin,weights))


scarf=[]
breast=[]
for primitive in document["meshes"][0]["primitives"]:
    material = document["materials"][primitive["material"]]["name"]
    collar = "AuthoredClothesAtlas" in material
    if not collar and "MI_Peasant" not in material:
        continue
    attr=primitive["attributes"]
    xyz,uv,bi,bw=[read(attr[k]) for k in ("POSITION","TEXCOORD_0","JOINTS_0","WEIGHTS_0")]
    ids=[i for (i,) in read(primitive["indices"])]
    for corners in zip(ids[::3],ids[1::3],ids[2::3]):
        ps=[xyz[i] for i in corners]
        if collar:
            if any(not (.50 <= uv[i][0] < .75 and uv[i][1]>.50) for i in corners):
                continue
            coord=[uv[i] for i in corners]
        else:
            if max(p[1] for p in ps)<1.21 or min(p[1] for p in ps)>1.49 or max(p[2] for p in ps)<.005:
                continue
            coord=[p[:2] for p in ps]
        skin=[[(b,w) for b,w in zip(bi[i],bw[i]) if w>1e-6] for i in corners]
        (scarf if collar else breast).append(Triangle(coord,ps,skin))


def on_scarf(turn,height):
    u=.5+.25*(.02+.96*(turn%1.))
    v=.5+.5*(.02+.96*height)
    hits=[hit for t in scarf if (hit:=t.sample(u,v))]
    if not hits:
        # The scarf is longitudinally closed; its packed UV has duplicate
        # seam corners padded just inside the tile. Use the nearest seam yarn.
        neighbours=[(sum((m-n)**2 for m,n in zip(p,(u,v))),t.points[i],t.skin[i])
                    for t in scarf for i,p in enumerate((t.a,t.b,t.c))]
        _,at,skin=min(neighbours,key=lambda hit:hit[0])
        return at,skin
    return max(hits,key=lambda hit:hit[0][0]**2+(hit[0][2]+.025)**2)


def surface(x,y):
    hits=[hit for tri in breast if (hit:=tri.sample(x,y))]
    return max(hits,key=lambda hit:hit[0][2]) if hits else None


def clear_coat(p,lift):
    x,y,z=p
    coat=surface(x,y)
    if coat is not None:
        z=max(z,coat[0][2]+lift)
    return (x,y,z)


# The same skin and meridian as the original wrap. Leave valleys of its
# original wool visible between the lifted folds.
RUST=(157,96,68)
LIGHT=(182,123,86)
CREASE=(112,68,52)
YARN=(170,126,89)
vertices=[]
faces=[]


def grid(nx,ny,sample,width,length,reverse=False):
    start=len(vertices)
    for j in range(ny+1):
        for i in range(nx+1):
            u,v=i/nx,j/ny
            p,skin,col=sample(u,v)
            vertices.append([p,skin,[round(n) for n in col],(u*width*15,v*length*15)])
    for j in range(ny):
        for i in range(nx):
            a=start+j*(nx+1)+i
            pair=[(a,a+1,a+nx+2),(a,a+nx+2,a+nx+1)]
            faces.extend((c,b,a) if reverse else (a,b,c) for a,b,c in pair)


def fold(turn,h,bulge):
    at,skin=on_scarf(turn,h)
    nx,_,nz=unit((at[0],0.,at[2]+.025))
    p=(at[0]+nx*bulge,at[1],at[2]+nz*bulge)
    if nz>.2:
        p=clear_coat(p,.002+max(0.,bulge)*.73)
    return p,skin


def upper(u,v):
    turn=.47-.59*u
    taper=.12+.88*math.sin(math.pi*u)**.55
    course=.71-.25*u+.075*math.sin(math.pi*1.9*u)
    h=course+(v-.5)*.32*taper
    crown=math.sin(math.pi*v)**.7
    p,b=fold(turn,h,.0014+taper*(.001+.013*crown))
    return p,b,mix(CREASE,LIGHT,.29+.47*crown+.12*v)


def tuck(u,v):
    turn=-.38+.267*u
    taper=.14+.86*math.sin(math.pi*u)**.60
    h=.32+.22*u+(v-.5)*.27*taper
    crown=math.sin(math.pi*v)
    p,b=fold(turn,h,.0015+.009*taper*crown)
    return p,b,mix(CREASE,RUST,.29+.66*crown)


grid(54,7,upper,.41,.025,reverse=True)
grid(30,6,tuck,.19,.021)
root,root_skin=fold(-.116,.57,.009)
root=clear_coat(root,.006)


def loose(u,t):
    across=2*u-1
    # One short working end emerges from the pinched fold, bends around
    # the breast and shows its dull reverse as one edge turns out.
    width=.012+.016*math.sin(math.pi*t*.76)
    shift=-.034*t+.015*math.sin(math.tau*t)
    x=root[0]+shift+across*width
    y=root[1]-.158*t+.007*across*t-.008*t**5*(1.-across**2)
    y+=.0023*t**8*math.sin(7.7*u+.5)
    coat=surface(x,y)
    support_z,coat_skin=(coat[0][2],coat[1]) if coat else (root[2]-.006,root_skin)
    settle=min(1.,t/.20)
    crest=(.005+.006*math.sin(math.pi*t))*(1.+math.cos(4.0*u+2.1*t))
    rolled=.007*max(0.,across)**3*(.35+.65*t)
    z=(1.-settle)*root[2]+settle*(support_z+.004)+crest+rolled
    b=blend_skin([(root_skin,1.-settle),(coat_skin,settle)])
    color=mix(RUST,LIGHT,.14+.28*(1.+math.cos(4.*u+2.1*t))*.5)
    # A slightly paler selvedge and exposed wet/dry lines at the last inch.
    edge=max(0.,1.-min(u,1-u)*15.0)
    color=mix(color,YARN,.43*edge+.17*t**4)
    return (x,y,z),b,color


grid(16,31,loose,.055,.16,reverse=True)


def lock(u,v):
    dx=(u-.5)*.042
    dy=(v-.5)*.024+(u-.5)*.022
    x,y=root[0]+dx,root[1]+dy
    z=clear_coat((x,y,root[2]),.007)[2]
    z+=.006+.016*math.sin(math.pi*u)**.7*math.sin(math.pi*v)**.65
    color=mix(CREASE,LIGHT,.43+.35*math.sin(math.pi*v))
    return (x,y,z),root_skin,color


grid(13,7,lock,.044,.027)
for lane,reach in ((.07,.004),(.19,.003),(.30,.006),(.54,.0035),(.74,.0065),(.835,.003)):
    def yarn(u,v,lane=lane,reach=reach):
        p,b,_=loose(lane+(u-.5)*.033*(1.-.74*v),1.)
        return (p[0]-.0017*v,p[1]-reach*v,p[2]+.0007*v),b,YARN
    grid(1,2,yarn,.0018,reach,reverse=True)

names=[document["nodes"][i]["name"] for i in document["skins"][0]["joints"]]
Path(sys.argv[1]).write_text(json.dumps({"joints":names,"vertices":vertices,"faces":faces},separators=(",",":")))
