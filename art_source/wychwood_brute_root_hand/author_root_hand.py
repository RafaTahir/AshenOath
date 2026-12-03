"""Sculpt the Wychwood Brute's captive stone at the end of its left forearm.

The native haul performance already loads and drops this wrist. The root
begins in the original skinned hide. A river stone rides the existing hand
bone, gripped from three sides, while the original attack plays unchanged.
"""
import json
import math
from functools import lru_cache
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

V = np.asarray
TAU = math.tau
CENTER = V([.946,1.619,-.075])
RADII = V([.110,.089,.093])
UP = V([0.,1.,0.])


def unit(p):
    return p / np.maximum(np.linalg.norm(p,axis=-1,keepdims=True),1e-10)


@lru_cache(maxsize=None)
def color(code):
    return V([int(code[i:i+2],16)/255 for i in (0,2,4)])


def mix(a,b,t):
    return V(a)*(1-t)+V(b)*t


def smooth(t):
    t = np.clip(t,0.,1.)
    return t*t*(3.-2.*t)


def curve(data,t):
    """Short tensioned curves, including the original start and end."""
    data = V(data,dtype=float)
    station = np.clip(t,0.,1.)*(len(data)-1)
    i=min(int(station),len(data)-2)
    f=station-i
    p,q=data[i],data[i+1]
    d=(q-data[max(0,i-1)])*.43
    e=(data[min(len(data)-1,i+2)]-p)*.43
    return (1+2*f)*(1-f)**2*p+f*(1-f)**2*d+f*f*(3-2*f)*q+f*f*(f-1)*e


class SourceArm:
    def __init__(self):
        path=GAME/"assets_external/design_pack_v1/creatures/M20_Wychwood_Brute.glb"
        _,doc,data=gltf._read(path)
        node=next(n for n in doc["nodes"] if n.get("name")=="M20_Connected_Anatomy_SkinnedAssembly")
        self.names=[doc["nodes"][i]["name"] for i in doc["skins"][node["skin"]]["joints"]]
        self.hand=self.names.index("hand_l")
        part=next(p for p in doc["meshes"][node["mesh"]]["primitives"]
                  if doc["materials"][p["material"]]["name"]=="M20_CharcoalOliveHide")
        def read(k):
            return V(gltf._accessor(doc,data,part["attributes"][k]))
        p=read("POSITION")
        ix=V(gltf._accessor(doc,data,part["indices"])).reshape(-1,3)
        ix=ix[(p[ix,0].min(1)<.808)&(p[ix,0].max(1)>.715)]
        self.points=p[ix]
        self.normals=read("NORMAL")[ix]
        self.weights=read("WEIGHTS_0")[ix]
        self.joints=read("JOINTS_0")[ix].astype(int)

    def on_hide(self,x,a):
        center=V([x,1.630,-.092])
        out=V([0.,math.cos(a),math.sin(a)])
        aa,bb,cc=self.points.transpose(1,0,2)
        ab,ac=bb-aa,cc-aa
        h=np.cross(-out,ac)
        det=np.einsum("ij,ij->i",ab,h)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-10)
        u=np.einsum("ij,ij->i",center+out*.185-aa,h)*inv
        q=np.cross(center+out*.185-aa,ab)
        v=q@(-out)*inv
        t=np.einsum("ij,ij->i",ac,q)*inv
        hits=(abs(det)>1e-10)&(u>=-1e-7)&(v>=-1e-7)&(u+v<=1.0000001)&(t>0)&(t<.29)
        if not hits.any(): raise ValueError(f"M20 hide contact missing at wrist section {x}:{a}")
        face=np.argmin(np.where(hits,t,np.inf))
        bary=V([1.-u[face]-v[face],u[face],v[face]])
        bind=np.bincount(self.joints[face].ravel(),(self.weights[face]*bary[:,None]).ravel(),minlength=len(self.names))
        return bary@self.points[face],unit(bary@self.normals[face]),bind

    def held(self):
        weights=np.zeros(len(self.names))
        weights[self.hand]=1.
        return weights

    def bind_at(self,p):
        if p[0]>=.812: return self.held()
        radial=p-V([p[0],1.630,-.092])
        _,_,weight=self.on_hide(np.clip(p[0],.731,.795),math.atan2(radial[2],radial[1]))
        return mix(weight,self.held(),smooth((p[0]-.768)/.044))


class Surface:
    def __init__(self):
        self.p,self.n,self.c,self.uv,self.j,self.w,self.ix=[],[],[],[],[],[],[]

    def point(self,p,normal,col,uv,weight):
        joints=np.argsort(-weight)[:4]
        weights=weight[joints].clip(0,1)
        self.p.append(p)
        self.n.append(normal)
        self.c.append(np.clip(col,0,1))
        self.uv.append(uv)
        self.j.append(joints)
        self.w.append(weights/weights.sum())
        return len(self.p)-1

    def face(self,a,b,c):
        p,q,r=(self.p[i] for i in (a,b,c))
        if np.dot(np.cross(q-p,r-p),self.n[a]+self.n[b]+self.n[c])>0: b,c=c,b
        self.ix.extend((a,b,c))

    def bridge(self,a,b,close=True):
        for j in range(len(a) if close else len(a)-1):
            k=(j+1)%len(a)
            self.face(a[j],a[k],b[k])
            self.face(a[j],b[k],b[j])

    def pack(self):
        def save(v): return np.round(v,7).tolist()
        return dict(p=save(self.p),n=save(self.n),c=save(self.c),uv=save(self.uv),
                    j=save(self.j),w=save(self.w),i=self.ix)


PLANES=[(unit(V(n)),k) for n,k in [((.19,.50,.85),.814),((.22,-.82,.53),.843),
        ((.89,.33,.31),.89),((-.09,.96,-.20),.864),((-.64,-.17,-.76),.87),((.70,-.61,-.40),.83)]]


def rock_point(direction):
    n=unit(V(direction))
    # An asymmetric water-worn lump with three broad, flatter fractured
    # faces. No cut handle, head socket or manufactured striking edge.
    uneven=1+.038*math.sin(3.7*n[0]+2.6*n[2]-.4)*math.cos(3.2*n[1]-1.1*n[2])
    s=min([uneven]+[k/max(.01,np.dot(n,axis)) for axis,k in PLANES])
    dist=n*s*RADII
    return CENTER+dist+V([.009*n[1]*s,.004*n[2]*s,-.0045*n[0]*n[1]])


def rock_normal(direction):
    n=unit(direction)
    axis=V([1.,0.,0.]) if abs(n[0])<.78 else UP
    b=unit(np.cross(n,axis))
    c=np.cross(n,b)
    u=rock_point(n+b*.007)-rock_point(n-b*.007)
    v=rock_point(n+c*.007)-rock_point(n-c*.007)
    return unit(np.cross(u,v))


def stone(surf,arm):
    # Each old split has a broad face with rounded edges, not a uniformly
    # triangulated crystal. Elliptical grit and faint bedding cross the front.
    held=arm.held()
    def vert(direction):
        d=unit(direction)
        p=rock_point(d)
        n=rock_normal(d)
        grain=.5+.5*math.sin(3.9*d[0]+4.2*d[1]-1.9*d[2]+.5)
        seam=.5+.5*math.sin(13.4*d[1]+3.61*d[0]+1.15*d[2])
        col=mix(color("68695d"),color("959388"),.17+.51*grain)
        col=mix(col,color("aeaa98"),seam**9*.31*max(0.,d[2]+.19))
        col*=.96+.037*math.sin(24*d[0]+19*d[1]+7*d[2])
        uv=[p[0]*6.+p[2]*2.,p[1]*6.+p[2]*2.7]
        return surf.point(p,n,col,uv,held)
    south=vert(V([0.,-1.,0.]))
    prev=[]
    for y in range(1,16):
        phi=math.pi*y/16.
        ring=[]
        for i in range(34):
            a=TAU*(i+.23*(y%2)+.057*math.sin(y*.8+i))/34
            ring.append(vert(V([math.sin(phi)*math.cos(a),-math.cos(phi),math.sin(phi)*math.sin(a)])))
        if prev:surf.bridge(prev,ring)
        else:
            for i in range(len(ring)):surf.face(south,ring[i],ring[(i+1)%len(ring)])
        prev=ring
    top=vert(UP)
    for i in range(len(prev)):surf.face(top,prev[i],prev[(i+1)%len(prev)])


def knot(arm,surf):
    previous=[]
    for u in np.linspace(0,1,21):
        row=[]
        for j in range(64):
            a=TAU*j/64.
            root=.739+.011*math.sin(a*3.+.65)+.004*math.sin(a*7.)
            shoulder=.794+.003*math.sin(3*a)
            pos,n,bind=arm.on_hide(mix(root,shoulder,min(1.,u/.51)),a)
            bulge=.002+.0034*math.sin(3*a+2*u)**2+.0016*math.sin(8*a-4*u)**4
            # The beginning is partially under the existing hide, and
            # emerges along an irregular growth line far beyond the iron.
            pos=pos+n*(-.0025*(1-smooth(u/.11))+bulge*smooth(u/.13))
            rib=(.5+.5*math.cos(8*a+.8*math.sin(3*a+2*u)+1.2*u))**2
            end=V([.890+.015*math.sin(3*a),1.620+.050*math.cos(a),-.080+.047*math.sin(a)])
            f=smooth((u-.51)/.49)
            pos=mix(pos,end,f)+V([0.,math.cos(a),math.sin(a)])*(.006*math.sin(f*math.pi)+.0028*rib*f)
            n=unit(mix(n,V([.13,math.cos(a),math.sin(a)]),f))
            b=mix(bind,arm.held(),smooth((u-.29)/.52))
            base=mix(color("565944"),color("554534"),smooth(u/.72))
            col=mix(base,color("846a4a"),rib*smooth(u/.41)*.55)
            row.append(surf.point(pos,n,col,[j/64*3.,u*1.10],b))
        if previous:surf.bridge(previous,row)
        previous=row


def strand(surf,arm,anchors,contact_dirs,radii,width,seed,steps=43,panels=14):
    # First emerge out of the real wrist. Once on the stone, evaluate the
    # winding path on its true irregular surface all the way to the tip.
    def sample(t):
        radius=float(curve(radii,t))
        transition=.355
        if t<transition:
            p=curve(anchors+[rock_point(contact_dirs[0])+rock_normal(contact_dirs[0])*float(curve(radii,transition))*.22],t/transition)
            f=(t/transition)**2
            outward=unit(mix(unit(p-V([p[0],1.628,-.090])),rock_normal(contact_dirs[0]),f))
        else:
            d=unit(curve(contact_dirs,(t-transition)/(1-transition)))
            outward=rock_normal(d)
            p=rock_point(d)+outward*radius*.22
        return p,outward,radius
    previous=[]
    rings=[]
    for i in range(steps):
        t=i/(steps-1)
        p,normal,radius=sample(t)
        before=sample(max(0,t-.002))[0]
        after=sample(min(1,t+.002))[0]
        along=unit(after-before)
        normal=unit(normal-np.dot(normal,along)*along)
        across=unit(np.cross(along,normal))
        row=[]
        weight=arm.bind_at(p)
        for j in range(panels):
            a=TAU*j/panels
            winding=.34*math.sin(2.1*t+seed)+t*.81
            ridge=(.5+.5*math.cos(5*a+winding+.21*math.sin(a*3+1.8*t)))**1.6
            swell=1.+.105*ridge+.04*math.sin(3*a+4*t+seed)
            pos=p+radius*swell*(normal*math.cos(a)*.84+across*math.sin(a)*width)
            n=unit(normal*math.cos(a)/.84+across*math.sin(a)/width)
            gold=ridge*(.36+.15*math.sin(10*t+seed))
            col=mix(color("594837"),color("937753"),gold)
            col=mix(col,color("443c30"),.26*max(0.,-math.cos(a)))
            # Pale flattened areas belong on actual knuckles and bearing
            # surfaces; the tips are dark, rounded and worn down on stone.
            col=mix(col,color("aa9271"),.17*max(0.,math.cos(a))*(math.sin(4*t+seed)**4))
            col=mix(col,color("685645"),.31*smooth((t-.85)/.15))
            row.append(surf.point(pos,n,col,[j/panels*2,t*2.3+.07*math.sin(a*2)],weight))
        if previous:surf.bridge(previous,row)
        rings.append(row)
        previous=row
    # End inside the stone so the bearing tip cannot read as a free spike.
    end,normal,r=sample(1.)
    tip=surf.point(end-normal*r*.37,normal,color("67543e"),[0.,1.],arm.held())
    for i in range(len(previous)):surf.face(tip,previous[i],previous[(i+1)%len(previous)])
    return rings


def roots(surf,arm):
    knot(arm,surf)
    upper=strand(surf,arm,
           [[.752,1.664,-.119],[.796,1.677,-.116],[.836,1.686,-.108]],
           [[-.68,.76,-.25],[-.31,.92,-.035],[.15,.90,.37],[.53,.68,.57],[.76,.36,.57],[.79,.02,.61]],
           [.003,.019,.022,.018,.016,.0105,.0048],1.18,1.7)
    back=strand(surf,arm,
           [[.759,1.602,-.125],[.801,1.593,-.133],[.842,1.584,-.141]],
           [[-.71,-.29,-.66],[-.38,-.44,-.81],[.03,-.53,-.84],[.43,-.52,-.73],[.76,-.47,-.46],[.87,-.43,-.20]],
           [.0028,.020,.024,.021,.017,.011,.0058],1.24,4.8)
    front=strand(surf,arm,
           [[.755,1.611,-.049],[.799,1.600,-.035],[.841,1.591,-.026]],
           [[-.70,-.43,.57],[-.49,-.55,.65],[-.22,-.72,.67],[.04,-.72,.69],[.29,-.53,.80],[.37,-.32,.87]],
           [.0033,.018,.020,.019,.017,.012,.0054],1.23,.3)
    # A smaller, ground-down fork shares the upper root's origin and passes
    # behind the lump. The broad front fracture stays clear between grips.
    strand(surf,arm,
           [[.806,1.672,-.115],[.842,1.684,-.118],[.855,1.686,-.122]],
           [[-.56,.66,-.51],[-.17,.74,-.66],[.19,.69,-.68],[.42,.50,-.76]],
           [.006,.010,.011,.009,.005,.0025],1.10,2.9,33,10)
    return {"upper":upper,"back":back,"front":front}


def main():
    arm=SourceArm()
    bark,mineral=Surface(),Surface()
    roots(bark,arm)
    stone(mineral,arm)
    with tempfile.TemporaryDirectory(prefix="wychwood-brute-root-") as tmp:
        source=Path(tmp)/"root.json"
        source.write_text(json.dumps(dict(names=arm.names,bark=bark.pack(),stone=mineral.pack()),separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),"--script",
                        str(HERE/"bake_root_hand.gd"),"--",str(source)],check=True)


if __name__=="__main__":
    main()
