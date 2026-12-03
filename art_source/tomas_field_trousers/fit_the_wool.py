"""Cut two different work repairs on Toma's original C06 moving trouser knees.

The panel triangles end at the original peasant-trouser triangle boundaries.
Every stitched corner inherits its cloth's own barycentric skin weights. The
outer knee is recut wool; the other has a much smaller selvedge and re-darning.
Run with the art Python and Godot on PATH.
"""
import json
import math
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
sys.path.insert(0, str(ROOT / "art_source/elna_mended_sleeve"))
import living_world_gltf_transport as gl
from author_patch import Surface, unit


def det(a, b):
    return a[0]*b[1]-a[1]*b[0]


def clipped(points, a, b):
    """Clip barycentric points to the left of the directed pattern edge."""
    result=[]
    for prev, cur in zip(points[-1:]+points[:-1], points):
        old=det(b-a,prev[:2]-a)
        new=det(b-a,cur[:2]-a)
        if (old>=0)!=(new>=0):
            result.append(prev+(cur-prev)*old/(old-new))
        if new>=0: result.append(cur)
    return result


class Trouser:
    def __init__(self):
        donor=GAME/"assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb"
        _, doc, buf=gl._read(donor)
        node=next(n for n in doc["nodes"] if n["name"]=="C06_MotionFittedAssembly")
        skin=doc["skins"][node["skin"]]
        self.names=[doc["nodes"][j]["name"] for j in skin["joints"]]
        acc=doc["accessors"][skin["inverseBindMatrices"]]
        view=doc["bufferViews"][acc["bufferView"]]
        mats=np.frombuffer(buf,"<f4",count=16*acc["count"],offset=view.get("byteOffset",0)+acc.get("byteOffset",0))
        self.bind=np.linalg.inv(mats.reshape(-1,4,4).transpose(0,2,1))
        prim=next(p for p in doc["meshes"][node["mesh"]]["primitives"] if doc["materials"][p["material"]]["name"]=="Farmer_Toma_MI_Peasant")
        def attr(key): return np.asarray(gl._accessor(doc,buf,prim["attributes"][key]))
        ix=np.asarray(gl._accessor(doc,buf,prim["indices"])).reshape(-1,3)
        pos=attr("POSITION")
        q=pos[ix]
        # The boot ends at .448. The lower edge of either repair is above it.
        ix=ix[(q[:,:,1].max(1)>.451)&(q[:,:,1].min(1)<.664)]
        self.p=pos[ix]; self.n=attr("NORMAL")[ix]
        self.j=attr("JOINTS_0")[ix]; self.w=attr("WEIGHTS_0")[ix]

    def point(self, f, bary):
        p=bary@self.p[f]; n=unit(bary@self.n[f])
        weights=np.bincount(self.j[f].ravel(), weights=(self.w[f]*bary[:,None]).ravel(),minlength=len(self.names))
        bones=np.argsort(weights)[::-1][:4]; kept=weights[bones]
        return p,n,bones,kept/kept.sum()


def outline(large):
    # The first cut is a broad hand-rounded trapezoid; the later splint is a
    # narrow strip of darker cloth, turned on the bias. Both have a folded lip.
    return np.array([[-.62,-.96],[.45,-1.0],[.76,-.83],[.94,-.46],[1.00,.52],
                     [.84,.86],[.44,1.0],[-.66,.91],[-.95,.64],[-1.0,.04],[-.90,-.67]]
                    if large else
                    [[-.55,-.96],[.37,-1.0],[.76,-.77],[.96,-.17],[.90,.73],
                     [.53,.91],[-.49,.99],[-.86,.76],[-.99,.04],[-.89,-.56]],dtype=float)


def axis(side):
    yaw=side*(.27 if side==1 else .41)
    out=np.array([math.sin(yaw),0.,math.cos(yaw)])
    across=np.array([out[2],0.,-out[0]])
    angle=side*(.095 if side==1 else -.30)
    u=across*math.cos(angle)+np.array([0.,math.sin(angle),0.])
    v=-across*math.sin(angle)+np.array([0.,math.cos(angle),0.])
    return out,u,v


def draft(donor, side, cloth, rng):
    large=(side==1)
    center=donor.bind[donor.names.index("calf_l" if large else "calf_r"),:3,3].copy()
    center[1] += .020 if large else -.015
    out,u,v=axis(side)
    size=np.array([.057,.084] if large else [.029,.0475])
    world=donor.p-center
    chart=np.stack([world@u/size[0],world@v/size[1]],axis=2)
    visible=(world.mean(1)@out>.026)&(donor.n.mean(1)@out>.22)&(donor.p.mean(1)[:,0]*side>0)
    visible&=(chart.min(1)<1.02).all(1)&(chart.max(1)>-1.02).all(1)
    ids=np.where(visible)[0]
    edge=outline(large)
    triangles=[]
    # The middle stays flat to the yarn; the .93–.97 annulus is the thick
    # turned seam, with the very outside edge tucked down into the older cloth.
    for lo,hi,lip_low,lip_high in [(0.,.91,.0010,.00110),(.91,.965,.00110,.00215),(.965,1.,.00215,.00072)]:
        for a,b in zip(edge,np.roll(edge,-1,axis=0)):
            triangles.append((np.array([lo*a,hi*a,hi*b]),np.array([lip_low,lip_high,lip_high])))
            if lo: triangles.append((np.array([lo*a,hi*b,lo*b]),np.array([lip_low,lip_high,lip_low])))
    count=0
    def atlas(q):
        uvt=np.clip((q+1)*.5,0.,1.)
        return [(4+uvt[0]*151+(0 if large else 160))/320,(4+(1-uvt[1])*247)/256]

    for f in ids:
        orig=np.column_stack((chart[f],np.eye(3)))
        for path,lip in triangles:
            if np.any(orig[:,:2].min(0)>path.max(0)) or np.any(orig[:,:2].max(0)<path.min(0)):continue
            poly=list(orig)
            for a,b in zip(path,np.roll(path,-1,axis=0)):
                poly=clipped(poly,a,b)
                if len(poly)<3:break
            if len(poly)<3:continue
            m=np.column_stack([path[1]-path[0],path[2]-path[0]])
            vs=[]
            for q in poly:
                p,n,j,w=donor.point(f,q[2:])
                s,t=np.linalg.solve(m,q[:2]-path[0])
                thick=lip[0]+s*(lip[1]-lip[0])+t*(lip[2]-lip[0])
                vs.append(cloth.vert(p+n*thick,n,j,w,atlas(q[:2]),[1,1,1]))
            for k in range(1,len(vs)-1):
                cloth.tri(vs[0],vs[k],vs[k+1]); count+=1
    if not count: raise ValueError("C06 trouser surface no longer covers the cut")

    def seat(q):
        hits=[]
        for f in ids:
            a,b,c=chart[f]
            den=det(b-a,c-a)
            if abs(den)<.000001:continue
            s=det(q-a,c-a)/den;t=det(b-a,q-a)/den
            if min(s,t,1.-s-t)>=-.000005:
                cut=donor.point(f,np.array([1.-s-t,s,t]))
                hits.append((cut[0]@out,cut))
        if not hits:raise ValueError(f"No yarn below stitch on {side} knee at {q}")
        return max(hits,key=lambda h:h[0])[1]

    def stitch(a,b,width,col):
        rows=[]
        for f,depth,radius in [(0.,.0011,.40),(.26,.00225,1.),(.72,.00245,1.),(1.,.00105,.38)]:
            q=a+(b-a)*f
            p,n,j,w=seat(q)
            tangent=(b[0]-a[0])*size[0]*u+(b[1]-a[1])*size[1]*v
            across=unit(np.cross(n,tangent))
            row=[]
            for k in [-1,0,1]:
                # Use a reserved neutral texel for actual dyed thread.
                row.append(cloth.vert(p+n*(depth+(.00028 if not k else 0.))+across*width*radius*k,
                                      unit(n+.48*k*across),j,w,[.5/320,.5/256],col))
            rows.append(row)
        for a,b in zip(rows,rows[1:]):
            for k in (0,1):cloth.quad(a[k],b[k],b[k+1],a[k+1])

    for ea,eb in zip(edge,np.roll(edge,-1,axis=0)):
        steps=max(1,round(np.linalg.norm((eb-ea)*size)/.011))
        for k in range(steps):
            q=ea+(eb-ea)*(k+.28+rng.uniform(-.10,.10))/steps
            tip=(ea+(eb-ea)*(k+.63)/steps)*.900
            rgb=np.array([.48,.377,.237] if large else [.34,.302,.234])*rng.uniform(.81,1.10)
            stitch(q*.994,tip,.00057,rgb)
    if not large:
        for k in range(8):
            x=-.67+k*.175
            stitch(np.array([x-.085,-.064+.05*math.cos(k)]),np.array([x+.039,.252+.04*math.sin(k)]),.00072,[.415,.321,.220])


def paint(path):
    rng=np.random.default_rng(3306)
    y,x=np.mgrid[0:256,0:160]
    grains=[]
    for large in [True,False]:
        u=x+(y*.17 if large else -y*.29)
        v=y+(-x*.14 if large else x*.19)
        over=((np.floor(u/3.)+np.floor(v/3.6))%4)<2
        warp=.5+.5*np.cos(u*math.tau/3.)
        weft=.5+.5*np.cos(v*math.tau/3.6)
        twill=np.where(over,.77*warp+.23*weft,.76*weft+.24*warp)
        nap=rng.normal(0,1.6,(256,160))
        knee=np.exp(-((x-80)/51.)**2-((y-115)/73.)**2)
        wash=3.0*np.sin(u*.116)+1.4*np.cos(v*.075)
        shade=(twill-.5)*14+wash+nap+knee*(13 if large else 7)
        base=np.array([88,72,53] if large else [66,65,49])
        rgb=np.clip(base+shade[...,None],0,255).astype(np.uint8)
        grains.append(rgb)
    atlas=np.concatenate(grains,axis=1)
    # Four neutral pixels for the small raised darning yarn.
    atlas[:4,:4,:]=255
    Image.fromarray(atlas).save(path)


def main():
    donor=Trouser();cloth=Surface();rng=np.random.default_rng(6039)
    draft(donor,1,cloth,rng);draft(donor,-1,cloth,rng)
    with tempfile.TemporaryDirectory(prefix="toma-work-trousers-") as tmp:
        directory=Path(tmp)
        paint(directory/"grain.png")
        (directory/"cut.json").write_text(json.dumps({"names":donor.names,"cloth":cloth.data()},separators=(",",":")))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_wool.gd"),"--",str(directory)],check=True)


if __name__=="__main__":
    main()
