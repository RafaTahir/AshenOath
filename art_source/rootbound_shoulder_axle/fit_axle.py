"""Seat a salvaged wagon axle in the original Rootbound shoulder.

The wheel bearing, its empty cross-mortise and the squared stock are a
continuous piece of wood. Two bark lips grow from sampled M06 shoulder
surfaces to trap it. The actor's native upper arm carries the whole piece.
"""
import json
import math
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl


def unit(v):
    return v/max(1e-12,np.linalg.norm(v))


class Shoulder:
    def __init__(self):
        source=GAME/"assets_external/design_pack_v1/creatures/M06_Rootbound_Colossus.glb"
        _,doc,buf=gl._read(source)
        node=next(n for n in doc["nodes"] if n["name"]=="M06_Connected_Anatomy_SkinnedAssembly")
        skin=doc["skins"][node["skin"]]
        names=[doc["nodes"][i]["name"] for i in skin["joints"]]
        shoulder=names.index("Arm-1_0")
        self.joint=names[shoulder]
        prim=next(pr for pr in doc["meshes"][node["mesh"]]["primitives"] if doc["materials"][pr["material"]]["name"]=="M06_WeatheredBark")
        def attr(k):return np.asarray(gl._accessor(doc,buf,prim["attributes"][k]))
        p=attr("POSITION"); bones=attr("JOINTS_0"); weights=attr("WEIGHTS_0")
        arm=np.sum(weights*(bones==shoulder),axis=1)
        tri=np.asarray(gl._accessor(doc,buf,prim["indices"])).reshape(-1,3)
        tri=tri[(arm[tri].min(1)>.90)&(p[tri,1].min(1)<4.24)&(p[tri,1].max(1)>3.18)]
        self.p=p[tri]; self.e1=self.p[:,1]-self.p[:,0]; self.e2=self.p[:,2]-self.p[:,0]
        self.f=unit(np.array([-.76,.18,.625]))
        self.u=unit(np.array([0.,0.,1.])-self.f*self.f[2])
        self.v=unit(np.cross(self.f,self.u))
        self.axis=np.array([-1.10,3.79,.010])
        self.root=self.hit(0.,0.)

    def hit(self,x,y):
        origin=self.axis+x*self.u+y*self.v
        h=np.cross(self.f,self.e2)
        det=(self.e1*h).sum(1)
        iv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-10)
        offset=origin-self.p[:,0]
        k=np.cross(offset,self.e1)
        u=(offset*h).sum(1)*iv; v=(k@self.f)*iv; ray=(self.e2*k).sum(1)*iv
        candidate=ray[(u>=0)&(v>=0)&(u+v<=1)&(ray>-.10)&(abs(det)>1e-10)]
        if not len(candidate): raise ValueError(f"Outside the true shoulder bark: {x,y}")
        return origin+self.f*candidate.max()

    def local(self,s,x,y):
        return self.root+self.f*s+self.u*x+self.v*y


class Surface:
    def __init__(self):
        self.p=[]; self.n=[]; self.uv=[]; self.c=[]; self.i=[]

    def vert(self,p,n,uv,c):
        i=len(self.p);self.p.append(p);self.n.append(unit(n));self.uv.append(uv);self.c.append(c)
        return i

    def face(self,a,b,c):
        n=np.cross(self.p[b]-self.p[a],self.p[c]-self.p[a])
        self.i.extend((a,c,b) if n@(self.n[a]+self.n[b]+self.n[c])>0 else (a,b,c))

    def quad(self,a,b,c,d):
        self.face(a,b,c);self.face(a,c,d)

    def data(self):
        return {k:np.asarray(v).round(7).tolist() for k,v in vars(self).items()}


def radius(theta,rx,ry,shape):
    # A chamfered, hewn square under the bark; the outside is turned down
    # to a slightly oval, wheel-polished journal.
    c,s=math.cos(theta),math.sin(theta)
    r=(abs(c/rx)**shape+abs(s/ry)**shape)**(-1./shape)
    return r*(1.+.021*math.sin(theta*3+.22)+.009*math.cos(theta*5-.7))


def stock(body,shoulder):
    profile=[(-.23,.112,.102,6.),(-.04,.118,.110,6.),(.080,.116,.106,6.),
             (.178,.110,.101,6.),(.212,.106,.097,5.),(.230,.102,.095,4.8),
             (.239,.087,.081,3.3),(.252,.071,.064,2.3),(.272,.067,.061,2.),
             (.375,.062,.056,2.),(.473,.054,.048,2.),(.520,.047,.044,2.),
             (.537,.045,.042,2.),(.571,.044,.040,2.),(.591,.043,.039,2.),
             (.620,.041,.038,2.),(.628,.038,.035,2.)]
    angles=np.linspace(0.,math.tau,41)
    rings=[]
    coords=[]
    for row,(s,rx,ry,shape) in enumerate(profile):
        ring=[];marks=[]
        for j,theta in enumerate(angles):
            c,sn=math.cos(theta),math.sin(theta)
            r=radius(theta,rx,ry,shape)
            x,y=r*c,r*sn
            tilt=(.004*sn+.002*c)*max(0.,min(1.,(s-.57)/.037))
            p=shoulder.local(s+tilt,x,y)
            # The old inner shoulder is nearly square and changes face normal
            # quickly at its four rounded arrises; the axle end is cylindrical.
            norm=unit(shoulder.u*math.copysign(abs(x/rx)**(shape-1.)/rx,x)+shoulder.v*math.copysign(abs(y/ry)**(shape-1.)/ry,y))
            if 5<=row<=7: norm=unit(norm+shoulder.f*[.37,1.3,.49][row-5])
            aged=.77+.17*math.sin(3.*theta+.26)+.06*math.cos(theta*7.)
            if .24<s<.52: aged*=1.14
            ring.append(body.vert(p,norm,[.016+.715*((s+.23)/.858),.017+.964*j/40],np.array([1.,.985,.92])*aged))
            marks.append(p)
        rings.append(ring);coords.append(marks)
    # A cross-mortise for the absent linchpin. Opposing surface openings
    # have four actual internal walls and pass daylight all the way through.
    mortise=12
    holes={0,1,38,39,18,19,20,21}
    for j,(a,b) in enumerate(zip(rings,rings[1:])):
        for k in range(40):
            if j==mortise and k in holes:continue
            body.quad(a[k],b[k],b[k+1],a[k+1])
    # Traverse the two mortise rims by height from bottom to top. The far
    # opening is viewed from its reverse side, so its angular order reverses.
    aa=[38,39,0,1,2];bb=[22,21,20,19,18]
    inside=np.array([.25,.215,.17])
    for sign,row in [(-1,mortise),(1,mortise+1)]:
        a=[];b=[];normal=-sign*shoulder.f
        for ka,kb in zip(aa,bb):
            a.append(body.vert(coords[row][ka],normal,[.17,.28],inside))
            b.append(body.vert(coords[row][kb],normal,[.17,.28],inside))
        for k in range(4):body.quad(a[k],a[k+1],b[k+1],b[k])
    for sign,k in [(-1,0),(1,4)]:
        aa0,bb0=aa[k],bb[k]
        corners=[coords[mortise][aa0],coords[mortise+1][aa0],coords[mortise+1][bb0],coords[mortise][bb0]]
        ids=[body.vert(p,-sign*shoulder.v,[.17,.28],inside) for p in corners]
        body.quad(*ids)
    # The ends show real timber end grain. The hidden inner end stays capped.
    for cap,row in [(-1,0),(1,len(rings)-1)]:
        origin=np.mean(coords[row][:-1],axis=0)
        center=body.vert(origin,cap*shoulder.f,[.867,.49],[.93,.90,.84])
        rim=[]
        for i,p in enumerate(coords[row]):
            a=angles[i]
            uv=[.867+.107*math.cos(a),.49+.410*math.sin(a)]
            rim.append(body.vert(p,cap*shoulder.f,uv,[.92,.875,.81]))
        for a,b in zip(rim,rim[1:]):body.face(center,a,b)


def collar(iron,shoulder):
    # The narrow hoop retains the timber on the outside of its deep square shoulder.
    rings=[];n=48
    for s,r in [(.165,.001),(.170,.0065),(.192,.007),(.198,.0013)]:
        row=[]
        for k in range(n):
            t=k*math.tau/n;c,sn=math.cos(t),math.sin(t)
            rx=.110-(s-.178)*.12;ry=.101-(s-.178)*.11
            rad=radius(t,rx,ry,5.9)+r
            nib=.002*math.sin(5*t+.7)+.001*math.cos(11*t)
            p=shoulder.local(s+nib,rad*c,rad*sn)
            norm=unit(shoulder.u*math.copysign(abs(c)**3,c)+shoulder.v*math.copysign(abs(sn)**3,sn))
            tone=.27+.06*math.sin(7*t+.1)+(.075 if r<.002 else 0.)
            row.append(iron.vert(p,norm,[0,0],[tone*.92,tone*.89,tone*.79]))
        rings.append(row)
    for a,b in zip(rings,rings[1:]):
        for i in range(n):iron.quad(a[i],b[i],b[(i+1)%n],a[(i+1)%n])


def trapped_bark(bark,shoulder):
    # Two folds of split wood bridge from the original bark to the stock.
    # The open gap between their ends leaves the axle shoulder legible.
    for index,angle in enumerate((1.12,3.75)):
        rings=[]
        for t in np.linspace(0,1,17):
            a=angle-.42+.86*t
            r=.24*(1.-t)+.109*t-.026*math.sin(math.pi*t)
            x,y=r*math.cos(a),r*math.sin(a)
            hull=shoulder.hit(x,y)
            f=max(0.,min(1.,t/.6));blend=f*f*(3.-2.*f)
            base=(1.-blend)*hull+blend*shoulder.local(.060+.033*math.sin(t*math.pi),x,y)
            p=base+shoulder.f*(-.020*(1.-t)+.006*math.sin(t*math.pi))
            w=.042*(1.-.59*t);h=.016*(1.-.64*t)
            around=unit(-shoulder.u*math.sin(a)+shoulder.v*math.cos(a))
            radial=unit(shoulder.u*math.cos(a)+shoulder.v*math.sin(a))
            row=[]
            for k in range(10):
                q=k*math.tau/10
                fringe=1.+.11*math.sin(q*4.+t+index)
                off=w*around*math.cos(q)*fringe+h*radial*math.sin(q)*fringe
                tone=.177+.050*math.cos(3*q+.7)+.021*math.sin(7*t)
                row.append(bark.vert(p+off,unit(around*math.cos(q)+radial*math.sin(q)),[0,0],[tone*1.16,tone,.74*tone]))
            rings.append(row)
        for a,b in zip(rings,rings[1:]):
            for k in range(10):bark.quad(a[k],b[k],b[(k+1)%10],a[(k+1)%10])
        tip=np.mean([bark.p[i] for i in rings[-1]],axis=0)
        end=bark.vert(tip,shoulder.f,[0,0],[.21,.19,.15])
        for k in range(10):bark.face(end,rings[-1][k-1],rings[-1][k])


def timber_texture(path):
    y,x=np.mgrid[0:128,0:256]
    phase=y+.88*np.sin(x*.047+y*.082)+.45*np.sin(x*.128+y*.304)
    knot=np.exp(-((x-62)/35.)**2-((y-41)/10.)**2)
    phase=phase+3.6*knot*np.sin(y*.25)
    shade=5.*np.sin(phase*.71)+4.*np.sin(phase*2.8)+2.7*np.sin(phase*.25)
    shade-=10.*np.maximum(0,np.sin(phase*1.1+.25*np.sin(x*.05)))**8
    rng=np.random.default_rng(1002467)
    shade+=rng.normal(0,1.45,x.shape)
    bearing=np.clip((x-103)/8,0,1)*np.clip((175-x)/13,0,1)
    rgb=np.array([113.,91.,64.])+shade[:,:,None]-bearing[:,:,None]*np.array([15.,12.,9.])
    # A paler off-centre section cut straight across the grain, with a short
    # check running out to the rim. No symbols or false weak-point colour.
    xx=(x-219)*1.65; yy=y-65
    theta=np.arctan2(yy,xx); radius=np.hypot(xx,yy)
    rings=radius+.93*np.sin(theta*3.)+.70*np.cos(theta*5.+radius*.04)
    growth=3.8*np.sin(rings*.8)-9.*np.maximum(0,np.cos(rings*.82))**4
    check=(np.abs(yy+.72*xx-2*np.sin(xx/12))<1.2)&(xx>12)
    cap=np.array([135.,113.,84.])+growth[:,:,None]-check[:,:,None]*31.
    rgb[:,190:]=cap[:,190:]
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(path)


def main():
    shoulder=Shoulder();wood=Surface();iron=Surface();bark=Surface()
    stock(wood,shoulder);collar(iron,shoulder);trapped_bark(bark,shoulder)
    with tempfile.TemporaryDirectory(prefix="rootbound-axle-") as temp:
        d=Path(temp)
        timber_texture(d/"grain.png")
        data={"joint":shoulder.joint,"seat":shoulder.root.tolist(),"wood":wood.data(),"iron":iron.data(),"bark":bark.data()}
        (d/"axle.json").write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_axle.gd"),"--",str(d)],check=True)


if __name__=="__main__":main()
