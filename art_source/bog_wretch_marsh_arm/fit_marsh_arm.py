"""Cut the Wretch's silt and ribbon weed on its original, mixed-weight right forearm.

The retained hide is sampled by intersecting each radial section with the original
triangles. No body surface is copied into the fallen knot. Its fork is the same
indexed weed, laid down using its own coordinates on the forearm.
"""
import functools
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl

TAU = 2 * math.pi

def unit(v):
    return v / max(1e-10, np.linalg.norm(v))

def ease(x):
    x = np.clip(x, 0., 1.)
    return x*x*(3.-2.*x)

def polar_delta(a):
    return (a+math.pi)%TAU-math.pi

def cross2(a,b):
    return a[...,0]*b[...,1]-a[...,1]*b[...,0]

def lobe(x, a, center, direction, width, arc):
    d=((x-center)/width)**2+(polar_delta(a-direction)/arc)**2
    return float(max(0., 1.-d)**1.55)

def bank(x,a):
    # Connected wet deposits. One diagonal lip winds around the arm but
    # opens toward the back, leaving the elbow and webbed hand readable.
    L=[lobe(x,a,.533,1.80,.087,1.86),lobe(x,a,.593,.92,.092,1.45),
       lobe(x,a,.640,2.32,.083,1.42),lobe(x,a,.673,2.71,.047,.77),
       lobe(x,a,.505,2.99,.051,.88),lobe(x,a,.572,-.16,.054,.91)]
    bed=min(1.,max(L)+.27*(sum(L)-max(L)))
    groove=math.sin(128*x+3.8*a+.43*math.sin(11*a))*.0019+math.sin(246*x-3.1*a)*.0012
    lump=.0024*math.sin(81*x+2.1*a)+.002*math.cos(13*a-39*x)
    h=max(0.,bed*(.039+groove+lump)+bed**2*.007)
    return bed,h

class Arm:
    def __init__(self):
        _,d,b=gl._read(GAME/"assets_external/design_pack_v1/creatures/M03_Bog_Wretch.glb")
        prim=next(p for m in d["meshes"] for p in m["primitives"] if d["materials"][p["material"]]["name"]=="M03_WaterloggedOliveHide")
        get=lambda key:np.asarray(gl._accessor(d,b,prim["attributes"][key]))
        self.v,self.n=get("POSITION"),get("NORMAL")
        self.j,self.w=get("JOINTS_0").astype(int),get("WEIGHTS_0")
        self.names=[d["nodes"][j]["name"] for j in d["skins"][0]["joints"]]
        t=np.asarray(gl._accessor(d,b,prim["indices"])).reshape(-1,3).astype(int)
        within=(self.v[t,0].min(1)<-.430)&(self.v[t,0].max(1)>-.735)
        self.t=t[within]
        self.extent=np.sort(-self.v[self.t,0],axis=1)

    @functools.lru_cache(maxsize=768)
    def section(self,x):
        faces=self.t[(self.extent[:,0]<x)&(self.extent[:,2]>=x)]
        aa,bb,ta,ba,bbary=[],[],[],[],[]
        I=np.eye(3)
        for face in faces:
            vv=self.v[face]
            plane=-vv[:,0]
            ends=[]
            for i,j in ((0,1),(1,2),(2,0)):
                if (plane[i]<x<=plane[j]) or (plane[j]<x<=plane[i]):
                    u=(x-plane[i])/(plane[j]-plane[i]); ends.append(I[i]*(1-u)+I[j]*u)
            if len(ends)==2:
                aa.append(ends[0]@vv[:,1:]);bb.append(ends[1]@vv[:,1:])
                ta.append(face);ba.append(ends[0]);bbary.append(ends[1])
        aa,bb=np.asarray(aa),np.asarray(bb)
        center=(np.minimum(aa.min(0),bb.min(0))+np.maximum(aa.max(0),bb.max(0)))*.5
        return aa-center,bb-center,np.asarray(ta),np.asarray(ba),np.asarray(bbary)

    def hit(self,x,angle):
        aa,bb,tr,wa,wb=self.section(round(float(x),8))
        direction=np.array([math.cos(angle),math.sin(angle)])
        dv=bb-aa;det=cross2(direction,dv); good=abs(det)>1e-10
        radius=np.divide(cross2(aa,dv),det,out=np.zeros_like(det),where=good)
        s=np.divide(cross2(aa,direction),det,out=np.zeros_like(det),where=good)
        radius[~(good&(s>=-1e-6)&(s<=1.000001)&(radius>0))]=-np.inf
        i=int(np.argmax(radius))
        if not np.isfinite(radius[i]): raise ValueError(f"Missing M03 right forearm at {x}: {angle}")
        t=tr[i]; bary=(1-s[i])*wa[i]+s[i]*wb[i]
        bands=np.bincount(self.j[t].ravel(),weights=(self.w[t]*bary[:,None]).ravel(),minlength=len(self.names))
        ids=np.argsort(-bands)[:4];k=np.maximum(bands[ids],0.); k/=k.sum()
        return bary@self.v[t],unit(bary@self.n[t]),ids,k

class Piece:
    def __init__(self):
        self.points=[];self.out=[];self.chart=[];self.color=[];self.uv=[]
        self.j=[];self.w=[];self.tris=[];self.keep=[]
    def add(self,p,n,chart,c,uv,j,w):
        i=len(self.points);self.points.append(p);self.out.append(n);self.chart.append(chart)
        self.color.append(np.clip(c,0,1));self.uv.append(uv);self.j.append(j);self.w.append(w);return i
    def face(self,a,b,c,drop=False):
        if np.dot(np.cross(self.points[b]-self.points[a],self.points[c]-self.points[a]),self.out[a]+self.out[b]+self.out[c])>0:b,c=c,b
        self.tris.append((a,b,c));self.keep.append(drop)
    def fork_drop(self,soil):
        o=Piece()
        # Unwrap the local knot: length runs along the laid strand while the
        # weight of the water presses its blade and backed silt to the floor.
        tris=np.asarray(self.tris)[np.asarray(self.keep,dtype=bool)]
        ids=np.unique(tris); lookup={k:i for i,k in enumerate(ids)}
        rng=[]
        for k in ids:
            x,a,h=self.chart[k]; lateral=polar_delta(a-1.93)
            footprint=((x-.604)/.074)**2+(lateral/1.06)**2
            support=.019*(max(0.,1.-footprint)**1.45)
            y=.0002+support if soil else .0016+support+max(0.,h-bank(x,a)[1])*.31
            p=np.array([x-.604,y,.064*lateral+.005*math.sin((x-.59)*36)])
            o.add(p,np.array([0.,1.,0.]),self.chart[k],self.color[k],self.uv[k],self.j[k],self.w[k])
            rng.append(k)
        for a,b,c in tris:o.face(lookup[a],lookup[b],lookup[c])
        if soil:
            # Close only the ragged cut face of the fallen silt.
            edges={}
            for tri in list(o.tris):
                for a,b in zip(tri,[tri[1],tri[2],tri[0]]):
                    key=tuple(sorted((a,b)));edges[key]=None if key in edges else (a,b)
            floor={}
            for edge in edges.values():
                if not edge:continue
                a,b=edge
                for k in (a,b):
                    if k not in floor:
                        p=o.points[k].copy();p[1]=.00005
                        floor[k]=o.add(p,o.out[k],o.chart[k],np.asarray(o.color[k])*.77,o.uv[k],o.j[k],o.w[k])
                o.tris.extend([(b,a,floor[a]),(b,floor[a],floor[b])])
        return o,lookup
    def data(self,skin):
        # Drop untaken mask vertices before accumulating the cut normals.
        tri=np.array(self.tris,dtype=int); ids,remap=np.unique(tri,return_inverse=True);tri=remap.reshape(-1,3)
        p=np.asarray(self.points)[ids];norm=np.zeros_like(p)
        fn=np.cross(p[tri[:,2]]-p[tri[:,0]],p[tri[:,1]]-p[tri[:,0]])
        for a in range(3):np.add.at(norm,tri[:,a],fn)
        length=np.linalg.norm(norm,axis=1);good=length>1e-10;norm[good]/=length[good,None];norm[~good]=np.asarray(self.out)[ids[~good]]
        uv=np.asarray(self.uv)[ids]
        ab=p[tri[:,1]]-p[tri[:,0]]; ac=p[tri[:,2]]-p[tri[:,0]]
        du=uv[tri[:,1]]-uv[tri[:,0]];dv=uv[tri[:,2]]-uv[tri[:,0]]
        det=cross2(du,dv);valid=abs(det)>1.e-10
        scale=np.divide(np.linalg.norm(fn,axis=1),det,out=np.zeros_like(det),where=valid)
        directions=(ab*dv[:,1,None]-ac*du[:,1,None])*scale[:,None]
        sides=(ac*du[:,0,None]-ab*dv[:,0,None])*scale[:,None]
        tx=np.zeros_like(p);ty=np.zeros_like(p)
        for k in range(3):
            np.add.at(tx,tri[:,k],directions);np.add.at(ty,tri[:,k],sides)
        tx-=norm*(tx*norm).sum(axis=1)[:,None]
        lengths=np.linalg.norm(tx,axis=1);ok=lengths>1.e-10;tx[ok]/=lengths[ok,None]
        for i in np.flatnonzero(~ok):
            axis=np.array([0.,0.,1.]) if abs(norm[i,1])>.97 else np.array([0.,1.,0.])
            tx[i]=unit(np.cross(norm[i],axis))
        hand=np.where((np.cross(norm,tx)*ty).sum(1)<0.,-1.,1.)
        flat=lambda a:np.asarray(a).round(7).ravel().tolist()
        out={"p":flat(p),"n":flat(norm),"t":flat(np.column_stack([tx,hand])),"uv":flat(uv),"c":flat(np.asarray(self.color)[ids]),"i":tri.ravel().tolist()}
        if skin:out.update(j=flat(np.asarray(self.j)[ids]),w=flat(np.asarray(self.w)[ids]))
        return out

def silt(arm):
    soil=Piece(); xs=np.linspace(.441,.722,54); angular=68
    mask=[]
    for xi,x in enumerate(xs):
        for ai in range(angular):
            a=-math.pi+TAU*ai/angular
            p,n,j,w=arm.hit(x,a); bed,h=bank(x,a)
            pigment=.5+.23*math.sin(93*x+2*a)+.17*math.cos(7.1*a-31*x)+.11*math.sin(195*x+7.9*a)
            c=np.array([.197,.174,.128])+np.array([.109,.103,.070])*pigment
            h-=.0022
            soil.add(p+n*h,n,(x,a,h),c,[x*12.,a*.46],j,w)
            mask.append(bed)
    for k in range(len(xs)-1):
        for r in range(angular):
            a=k*angular+r;b=k*angular+(r+1)%angular;c=a+angular;d=b+angular
            for tri in ((a,b,c),(b,d,c)):
                if max(mask[v] for v in tri)<.064:continue
                x,phi,_=np.mean(np.asarray([soil.chart[v] for v in tri]),axis=0)
                footprint=((x-.604)/.074)**2+(polar_delta(phi-1.93)/1.06)**2
                soil.face(*tri,drop=footprint<1)
    return soil

def reeds(arm):
    weave=Piece()
    # (elbow/wrist start, terminal x, start/end angle, arc, half breadth,
    # loose-tip height). The first ribbon has one identifiable chewed fork.
    pattern=[(.522,.696,2.52,1.35,-.49,.0155,.028),
             (.662,.482,1.23,.28,.36,.0090,.017),
             (.488,.638,1.76,2.88,.49,.0098,.021),
             (.574,.708,2.80,2.29,.35,.0070,.012),
             (.590,.473,.48,1.02,-.46,.0062,.021),
             (.666,.567,3.05,2.09,.42,.0080,.017)]
    target=None
    for strand,(x0,x1,a0,a1,sweep,breadth,tip) in enumerate(pattern):
        fork=strand==0;steps=33;cols=4
        for wing in (-1,1):
            first=len(weave.points)
            for k in range(steps+1):
                t=k/steps; tear=float(ease((t-.62)/.38)) if fork else 0.
                tail=t*t*t*t
                x=x0+(x1-x0)*t+wing*.010*tear
                theta=a0+(a1-a0)*t+sweep*math.sin(math.pi*t)+.075*math.sin(TAU*t+.89*strand)*math.sin(math.pi*t)
                theta+=wing*.20*tear
                half=breadth*(.19+.81*math.sin(math.pi*t)**.44)
                if fork:half*=1.-.43*tear
                for l in range(cols+1):
                    cross=l/cols;side=wing*cross
                    # Both wings share the midrib until the bite tears the
                    # lamina into a longer, curled tongue and a narrow stub.
                    station=x+side*half*.24*math.sin(theta+.2)
                    angle=theta+side*half/.057
                    p,n,j,w=arm.hit(station,angle)
                    bed,h=bank(station,angle)
                    S=math.sin(math.pi*t)**.53
                    fold=.0027*(1.-abs(side))+.0011*math.sin(3.*math.pi*t+.55*strand)*side+.0015*abs(side)**2
                    lift= (-.0014*(1.-t)**7+.00065+S*fold+tail*tip)
                    if not fork:lift-=.0033*math.exp(-((t-(.25+.07*(strand%4)))/.085)**2)
                    if fork:lift+=wing*.001*tear
                    p=p+n*(h+lift)
                    c=np.array([.174,.197,.093])* (1.+.16*math.sin(2.3*strand+.6)+.10*math.sin(11*t+1.7*strand))
                    c+=np.array([.105,.074,.028])*abs(side)**4
                    c+=np.array([.044,.048,.018])*(1.-cross)**5
                    if fork:c=c*np.array([1.17,1.13,1.06])
                    idx=weave.add(p,n,(station,angle,h+lift),c,[(side+1.)*.5,t],j,w)
                    if fork and k==21 and l==0 and wing==1:target=idx
            for k in range(steps):
                for l in range(cols):
                    a=first+k*(cols+1)+l;b=a+cols+1
                    weave.face(a,b,b+1,drop=fork);weave.face(a,b+1,a+1,drop=fork)
    return weave,target

def main():
    arm=Arm();soil=silt(arm);weed,split=reeds(arm)
    fallen_silt,_=soil.fork_drop(True);fallen_weed,fall_indices=weed.fork_drop(False)
    near=fall_indices[split]
    # The chosen native branch is on the rigid central span of the forearm.
    j,w=weed.j[split],weed.w[split]
    if arm.names[j[0]]!="lowerarm_r" or w[0]<.999:raise ValueError("The fork has left its true right forearm bind.")
    def marker(part,i):
        return {"point":np.asarray(part.points[i]).tolist(),"normal":np.asarray(part.out[i]).tolist()}
    fork=marker(weed,split)
    fork["bind"]="lowerarm_r"
    layout={"bones":arm.names,"fitted":[soil.data(True),weed.data(True)],"shed":[fallen_silt.data(False),fallen_weed.data(False)],
            "arm_pin":fork,"fallen_pin":marker(fallen_weed,near)}
    with tempfile.TemporaryDirectory(prefix="m03-marsh-arm-") as temp:
        data=Path(temp)/"cut.json"
        data.write_text(json.dumps(layout,separators=(",",":")))
        subprocess.run([os.environ.get("GODOT","godot"),"--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_marsh_arm.gd"),"--",str(data)], check=True)
if __name__=="__main__":main()
