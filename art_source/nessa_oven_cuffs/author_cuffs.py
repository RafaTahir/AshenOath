"""Turn two cuffs on Nessa's native sleeves. The dark threads stop at the linen."""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf
sys.path.insert(0,str(ROOT/"art_source/elna_mended_sleeve"))
from author_patch import Surface, unit

V=np.asarray
TAU=2*math.pi


class Sleeve:
    def __init__(self):
        _,doc,binary=gltf._read(GAME/"assets_external/design_pack_v1/humans/C11_Nessa.glb")
        arm=next(n for n in doc["nodes"] if n.get("name")=="C11_MotionFittedAssembly")
        sk=doc["skins"][arm["skin"]]
        self.names=[doc["nodes"][i]["name"] for i in sk["joints"]]
        accessor=doc["accessors"][sk["inverseBindMatrices"]]
        view=doc["bufferViews"][accessor["bufferView"]]
        mats=np.ndarray((accessor["count"],16),"<f4",binary,view.get("byteOffset",0)+accessor.get("byteOffset",0),(view.get("byteStride",64),4))
        rests=mats.reshape(-1,4,4).transpose(0,2,1)
        self.rest=np.linalg.inv(rests)
        pieces=[]
        for prim in doc["meshes"][arm["mesh"]]["primitives"]:
            if doc["materials"][prim["material"]]["name"]!="Nessa_MI_Peasant": continue
            def read(key): return V(gltf._accessor(doc,binary,prim["attributes"][key]))
            tri=V(gltf._accessor(doc,binary,prim["indices"])).astype(int).reshape(-1,3)
            p=read("POSITION")
            centers=p[tri].mean(axis=1)
            uv=read("TEXCOORD_0")[tri].mean(axis=1)
            # The linen forearm chart occupies the upper atlas band. Exclude
            # the hand's low UV island, the apron and the rolled-up elbow.
            keep=(abs(centers[:,0])>.475)&(abs(centers[:,0])<.624)&(abs(centers[:,1]-1.418)<.14)&(uv[:,1]>.62)
            t=tri[keep]
            if len(t):
                pieces.append([p[t],read("NORMAL")[t],read("JOINTS_0")[t].astype(int),read("WEIGHTS_0")[t]])
        self.section={}
        p,n,j,w=[np.concatenate(col) for col in zip(*pieces)]
        for side,s in [("r",-1),("l",1)]:
            keep=p[:,:,0].mean(axis=1)*s>0
            pp=p[keep]
            self.section[s]=(pp,n[keep],j[keep],w[keep],pp[:,1]-pp[:,0],pp[:,2]-pp[:,0],
                    self.rest[self.names.index("lowerarm_"+side)][:3,3],self.rest[self.names.index("hand_"+side)][:3,3])

    def hit(self,x,a,s):
        p,n,j,w,e1,e2,elbow,wrist=self.section[s]
        for dx,da in [(0,0),(0,.009),(0,-.012),(.0012,0),(-.0012,0)]:
            along=x+dx
            ph=a+da
            direction=V([0.,math.sin(ph),math.cos(ph)])
            f=(along*s-elbow[0])/(wrist[0]-elbow[0])
            origin=elbow*(1.-f)+wrist*f
            h=np.cross(direction,e2)
            det=(e1*h).sum(1)
            inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-11)
            q=origin-p[:,0]
            b=(q*h).sum(1)*inv
            cross=np.cross(q,e1)
            c=(cross@direction)*inv
            t=(e2*cross).sum(1)*inv
            good=np.flatnonzero((b>=-.00003)&(c>=-.00003)&(b+c<=1.00003)&(t>.004)&(t<.125))
            if not len(good): continue
            i=good[np.argmax(t[good])]
            blend=V([1.-b[i]-c[i],b[i],c[i]])
            normal=unit(blend@n[i])
            if normal@direction<.47: normal=unit(normal*.25+direction)
            weight=np.bincount(j[i].ravel(),(w[i]*blend[:,None]).ravel(),minlength=len(self.names))
            ids=np.argsort(weight)[-4:][::-1]
            return blend@p[i],normal,ids,weight[ids]/weight[ids].sum()
        raise ValueError(f"Missing original shirt section at {s*x:.4f} / {a:.3f}")


def burn_arc(a):
    angle=math.atan2(math.sin(a-.23),math.cos(a-.23))
    return math.exp(-(angle/.67)**4)


def cut(a,t,s):
    waves=.0018*math.sin(3*a+.6*s)+.0013*math.sin(5*a-.8)
    # The singed cuff is turned at a slant; its most heat-exposed crease
    # has drawn in. The other cuff was rolled more evenly to accept the repair.
    start=(.518 if s<0 else .512)+waves
    end=(.590 if s<0 else .584)+.0018*math.sin(a-.4)+waves*.64
    if s<0: end-=burn_arc(a)*(.0028+.0020*(.5+.5*math.sin(24*a+1))+.0016*max(0.,math.sin(43*a))**4)
    return start+(end-start)*t


def lift(a,t,s):
    ridge=.0080*math.exp(-((t-.146-.022*math.sin(3*a))/.108)**2)
    ridge+=.0041*math.exp(-((t-.51+.030*math.cos(2*a-s))/.133)**2)
    ridge+=.0065*math.exp(-((t-.891-.015*math.sin(3*a+s))/.087)**2)
    ease=math.sin(math.pi*t)**.48
    return .0016+ridge+.0027*ease+ease*(.0011*math.sin(7*a+2.6*t)+.00065*math.sin(12*a-4*t))


def tint(a,t,s):
    linen=V([.824,.787,.663])+.021*math.sin(4*a+3*t)+.018*math.sin(t*math.pi)
    if s>0: return np.clip(linen,0,1)
    heat=burn_arc(a)*max(0.,min(1.,(t-.28)/.66))**1.23
    toast=V([.46,.285,.155])
    cloth=linen*(1.-heat)+toast*heat
    char=burn_arc(a)*max(0.,(t-.75)/.25)**2*(.45+.51*max(0.,math.cos(15*a-2*t)))
    return cloth*(1.-char)+V([.205,.165,.121])*char


def sample(sleeve,s,a,t,extra=0):
    p,n,j,w=sleeve.hit(cut(a,t,s),a,s)
    return p+n*(lift(a,t,s)+extra),n,j,w


def piping(threads,points,shades,radius,uv_span=1.):
    prev=None
    for i,(p,n,j,w) in enumerate(points):
        tangent=unit(points[min(i+1,len(points)-1)][0]-points[max(i-1,0)][0])
        lateral=unit(np.cross(n,tangent))
        face=unit(np.cross(tangent,lateral))
        row=[]
        for k in range(6):
            ph=TAU*k/6
            out=unit(lateral*math.cos(ph)+face*math.sin(ph))
            thick=radius*(.55+.45*math.sin(math.pi*i/(len(points)-1))**.6)
            row.append(threads.vert(p+thick*out,out,j,w,[i/(len(points)-1)*uv_span,k/6],shades[i]))
        if prev:
            for k in range(6): threads.quad(prev[k],prev[(k+1)%6],row[(k+1)%6],row[k])
        prev=row


def build(sleeve):
    cloth=Surface();threads=Surface()
    rng=np.random.default_rng(11174)
    marks={}
    for s in [-1,1]:
        prev=None
        for t in [0,.018,.048,.085,.134,.18,.238,.32,.405,.50,.57,.65,.72,.78,.835,.885,.924,.96,.985,1.]:
            row=[]
            for a in np.linspace(0,TAU,97):
                p,n,j,w=sample(sleeve,s,a,t)
                row.append(cloth.vert(p,n,j,w,[a/TAU*3.5,t*.91],tint(a,t,s)))
            if prev:
                for k in range(96): cloth.quad(prev[k],prev[k+1],row[k+1],row[k])
            prev=row
        # Worked seam on the far side of each cuff, not a generic parallel trim ring.
        for i in range(10):
            t=.13+i*.076; a=2.40+.035*math.sin(i*.45)+.13*t
            pts=[sample(sleeve,s,a+.027*q,t+.034*q,.00065) for q in np.linspace(0,1,4)]
            piping(threads,pts,[V([.69,.61,.48])]*4,.00060)
        if s<0:
            # A few brittle warp ends of different length at the burned selvedge.
            for a in np.linspace(-.30,.65,18)+rng.normal(0,.013,18):
                t=rng.uniform(.89,.962)
                pts=[sample(sleeve,s,a+.019*math.sin(q*2.3),t+(1.-t)*q,.0008) for q in np.linspace(0,1,5)]
                p,n,j,w=pts[-1]
                pts.append((p+V([-rng.uniform(.0009,.0038),.0005,rng.uniform(-.0016,.0009)]),n,j,w))
                piping(threads,pts,[V([.33,.25,.18])*(1.-q*.35) for q in np.linspace(0,1,6)],rng.uniform(.00032,.00052))
            p,n,j,w=sample(sleeve,s,.22,.89)
            marks["scorch"]=[p.tolist(),j.tolist(),w.tolist()]
        else:
            # One carefully caught slit. A dark central line is held closed by
            # blue warp stitches doubled near either end, not by another patch.
            points=[sample(sleeve,s,a,.56+.042*math.sin(3*a),.0009) for a in np.linspace(-.22,.60,23)]
            piping(threads,points,[V([.38,.36,.32])]*len(points),.00062)
            for i,a in enumerate(np.linspace(-.22,.60,16)):
                t=.56+.042*math.sin(3*a)
                width=.034+.023*math.sin(math.pi*i/15)
                pts=[sample(sleeve,s,a+.045*q,t+(2*q-1)*width,.0006+.0011*math.sin(math.pi*q))
                     for q in np.linspace(0,1,6)]
                col=V([.247,.400,.493])*(.89+.16*rng.random())
                piping(threads,pts,[col*(.96+.08*math.sin(k*1.7)) for k in range(6)],.00079)
            p,n,j,w=sample(sleeve,s,.18,.565,.001)
            marks["mend"]=[p.tolist(),j.tolist(),w.tolist()]
    # The thick rolled ridges have their own changing normals. Smooth across
    # the texture cut at the back, but retain the skirt of the folded edge.
    pts=V(cloth.p)
    tris=V(cloth.faces)
    face=np.cross(pts[tris[:,2]]-pts[tris[:,0]],pts[tris[:,1]]-pts[tris[:,0]])
    normals=np.zeros_like(pts)
    for i in range(3): np.add.at(normals,tris[:,i],face)
    for start in range(0,len(pts),97):
        seam=normals[start]+normals[start+96]
        normals[start]=normals[start+96]=seam
    normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-12)
    cloth.n=normals*.86+V(cloth.n)*.14
    return {"cloth":cloth.data(),"threads":threads.data(),"names":sleeve.names,"marks":marks}


def linen(directory):
    y,x=np.mgrid[:144,:224]
    rng=np.random.default_rng(1184)
    warp=.5+.5*np.cos(TAU*x/4.5)
    weft=.5+.5*np.cos(TAU*(y+.20*np.cos(x/16))/4.)
    woven=np.where((np.floor(x/4.5)+np.floor(y/4.))%2==0,warp*.85+weft*.15,weft*.85+warp*.15)
    pale=np.clip(232+21*(woven-.5)+2.5*np.sin(y*.09)+rng.normal(0,2.2,x.shape),0,255)
    Image.fromarray(np.uint8(np.stack([pale,pale,pale],axis=-1))).save(directory/"linen.png")
    dy,dx=np.gradient(woven);n=np.stack([-.29*dx,-.32*dy,np.ones_like(dx)],axis=-1)
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    Image.fromarray(np.uint8((n*.5+.5)*255)).save(directory/"normal.png")


if __name__=="__main__":
    with tempfile.TemporaryDirectory(prefix="nessa-oven-linen-") as folder:
        out=Path(folder)
        linen(out)
        (out/"cuffs.json").write_text(json.dumps(build(Sleeve()),separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_cuffs.gd"),"--",str(out)],check=True)
