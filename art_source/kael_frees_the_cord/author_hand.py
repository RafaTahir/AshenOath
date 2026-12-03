"""Pose the real P01 right glove on Kael's existing Wychwood prop.

The posed skin uses original P01 joints, source triangles and UVs. The texture
crop is identical to the existing carter inspection so both share one palette.
Run using the Mint art Python with Godot available from the project launcher.
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/kael_wire_grip"))
from fit_pinch import Ranger, Finger, SOURCE, gltf, unit
sys.path.insert(0,str(ROOT/"art_source/kaels_road_sheath"))
from author_case import Painting, wood

# Across the four knuckles in the native right hand. +X of the art points
# towards the butt; +Y is the glove's dorsal side. Units are source metres.
U = unit(np.array([.212,-.018,-1.]))
V = unit(np.array([0.,1.,0.])-U*U[1])
W = np.cross(U,V)
FRAME = np.stack([U,V,W])
ORIGIN = np.array([-.804,1.4185,-.0174])


class Grip:
    def __init__(self):
        original=Painting()
        wood(original)
        a,b,c=np.asarray(original.vertices)[np.asarray(original.tris)].transpose(1,0,2)
        self.a,self.e,self.f=a,b-a,c-a

    def surface(self,x,angle):
        direction=np.array([0.,np.cos(angle),np.sin(angle)])
        origin=np.array([x,-.0016,0.])
        cross=np.cross(direction,self.f)
        det=np.sum(self.e*cross,axis=1)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-11)
        delta=origin-self.a
        u=np.sum(delta*cross,axis=1)*inv
        q=np.cross(delta,self.e)
        v=q@direction*inv
        d=np.sum(q*self.f,axis=1)*inv
        good=(u>=0)&(v>=0)&(u+v<=1)&(d>0)
        i=np.argmax(np.where(good,d,-np.inf))
        if not np.any(good): raise ValueError("No surface on the original grip")
        face=unit(np.cross(self.f[i],self.e[i]))
        if face@direction<0: face=-face
        return origin+direction*d[i],face

    @staticmethod
    def interior(p):
        # Rounded profile of the authored broad faces; restrain the rest of
        # each finger as well as its pad when its knuckles change angle.
        x=p[:,0]
        cuts=[-.006,-.002,.009,.031,.058,.084,.097,.104]
        ry=np.interp(x,cuts,[.011,.015,.016,.0145,.014,.015,.014,.008])
        rz=np.interp(x,cuts,[.0055,.0085,.0091,.0095,.0096,.0092,.008,.0055])
        y=p[:,1]+.0022*np.sin(np.pi*np.clip(x,0,.104)/.104)
        dist=(abs(y/ry)**3.03 + abs(p[:,2]/rz)**3.03)**(1./3.03)
        return np.maximum(0.,.97-dist)*np.minimum(ry,rz)*(x>cuts[0])*(x<cuts[-1])


def fit(digit,hand,grip):
    finger=Finger(hand,digit)
    root=(finger.bones[0]-ORIGIN)@FRAME.T
    if finger.thumb:
        station=.024
        angle=np.deg2rad(-33.)
        seed=np.array([-.36,-.08,-.52,-.190,.20,-.16,.20])
        lower=np.array([-1.37,-1.10,-1.35,-1.02,-1.,-.97,-.89])
        upper=np.array([1.25,1.18,1.24,1.09,1.03,.95,.95])
    else:
        station=np.clip(root[0]-.001,.008,.095)
        angle=np.deg2rad({"index":94.,"middle":99.,"ring":104.,"pinky":112.}[digit])
        seed=np.array([.025,.86,1.04,.69])
        lower=np.array([-.26,.26,.27,.08])
        upper=np.array([.36,1.56,1.81,1.49])
    contact,out=grip.surface(station,angle)
    target=ORIGIN+(contact+.00030*out)@FRAME
    def residual(q):
        p,n=finger.posed(q)
        return np.r_[p[finger.pad]-target,.006*(n+out@FRAME),
                     .53*grip.interior((p-ORIGIN)@FRAME.T),.00027*(q-seed)]
    q=seed.copy()
    for _ in range(72):
        r=residual(q)
        jac=np.column_stack([(residual(q+inc*.00045)-r)/.00045 for inc in np.eye(len(q))])
        change=np.linalg.solve(jac.T@jac+np.eye(len(q))*.0000013,-jac.T@r)
        for scale in (1.,.5,.25,.12,.05):
            other=np.clip(q+change*scale,lower,upper)
            rr=residual(other)
            if rr@rr < r@r:
                q=other
                break
        else: break
    # Allow a pad to settle against its physically reachable side. Keep its
    # axial station free: the four fingers are different lengths.
    def gap(a):
        points,_=finger.posed(a)
        pad=(points[finger.pad]-ORIGIN)@FRAME.T
        theta=np.arctan2(pad[2],pad[1]+.0016)
        face,normal=grip.surface(np.clip(pad[0],-.004,.102),theta)
        return (pad-face)@normal-.00018
    for _ in range(22):
        err=gap(q)
        if abs(err)<.00012: break
        grad=np.array([(gap(q+d*.0003)-err)/.0003 for d in np.eye(len(q))])
        delta=np.clip(-err*grad/(grad@grad+.00000012),-.19,.19)
        for alpha in (1.,.5,.25,.1):
            new=np.clip(q+alpha*delta,lower,upper)
            if abs(gap(new))<abs(err):
                q=new
                break
        else: break
    p,_=finger.posed(q)
    return finger,q,(p[finger.pad]-ORIGIN)@FRAME.T


def author():
    hand=Ranger()
    grip=Grip()
    rotations=np.repeat(np.eye(3)[None],len(hand.names),axis=0)
    offsets=np.zeros((len(hand.names),3))
    marks={}
    for digit in ("thumb","index","middle","ring","pinky"):
        finger,angles,marks[digit]=fit(digit,hand,grip)
        r,origin=np.eye(3),finger.bones[0]
        turns=finger.rolls(angles)
        for i,joint in enumerate(finger.names):
            if i: origin=origin+r@(finger.bones[i]-finger.bones[i-1])
            if i<3: r=r@turns[i]
            bone=hand.names.index(joint)
            rotations[bone]=r
            offsets[bone]=origin-r@finger.bones[i]
    marks["wrist"]=(hand.rest[hand.names.index("hand_r"),:3,3]-ORIGIN)@FRAME.T
    _,doc,data=gltf._read(SOURCE)
    parts=[]
    allowed=np.array([b.endswith("_r") and any(k in b for k in
        ("lowerarm","hand","thumb","index","middle","ring","pinky")) for b in hand.names])
    for surface in doc["meshes"][0]["primitives"]:
        def attr(k):
            return np.asarray(gltf._accessor(doc,data,surface["attributes"][k]))
        p,n,j,w,uv=[attr(k) for k in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0","TEXCOORD_0")]
        tri=np.asarray(gltf._accessor(doc,data,surface["indices"])).reshape(-1,3)
        influence=(allowed[j]*w).sum(1)/np.maximum(w.sum(1),1e-9)
        tri=tri[(influence[tri].min(1)>.91)&(p[tri,0].max(1)<-.43)]
        if not len(tri): continue
        used,idx=np.unique(tri,return_inverse=True)
        p,n,j,w,uv=(a[used] for a in (p,n,j,w,uv))
        w=w/w.sum(1)[:,None]
        posed=(np.sum((np.einsum("nkij,nj->nki",rotations[j],p)+offsets[j])*w[:,:,None],axis=1)-ORIGIN)@FRAME.T
        nor=np.sum(np.einsum("nkij,nj->nki",rotations[j],n)*w[:,:,None],axis=1)@FRAME.T
        nor/=np.maximum(np.linalg.norm(nor,axis=1)[:,None],1e-12)
        material=doc["materials"][surface["material"]]
        texture=material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        image=doc["textures"][texture]["source"]
        with Image.open(SOURCE.parent/doc["images"][image]["uri"]) as im:
            wh=np.array(im.size)
        pixel=uv*wh
        lo=np.maximum(0,np.floor(pixel.min(0))-2)
        hi=np.minimum(wh,np.ceil(pixel.max(0))+2)
        parts.append(dict(name=material["name"],p=posed.round(7).tolist(),n=nor.round(7).tolist(),
                          uv=((pixel-lo)/(hi-lo)).round(7).tolist(),
                          i=idx.reshape(-1,3)[:,::-1].ravel().tolist()))
    return dict(parts=parts,marks={name:v.round(7).tolist() for name,v in marks.items()})


if __name__=="__main__":
    with tempfile.TemporaryDirectory(prefix="kael-frees-cord-") as tmp:
        source=Path(tmp)/"hand.json"
        source.write_text(json.dumps(author(),separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_hand.gd"),"--",str(source)],check=True)
