"""Anwen's right hand resting on Sella's sleeved forearm at Greyfen shrine.

Original C01 skin/atlas and C01 digit rig, the porch mother's own fitted
Peasant sleeve over her original female skin, and the same turned flax cuff.
"""
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
PROLOGUE=ROOT/"art_source/narrative_props/prologue"
sys.path.insert(0,str(PROLOGUE))
sys.path.insert(0,str(ROOT/"art_source/sella_wychwood"))
import author_sella_gate as mother
import author_oren_wash_hand as hand_tools
import author_shawl as sella
from anwen_binding_hand import gltf

V=np.asarray
unit=mother.unit
UP=mother.UP
FRONT=mother.FRONT
SIDE=mother.SIDE
GAME=mother.GAME


class RestingArm:
    def __init__(self):
        skin=mother.Source(mother.SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
        shirt=mother.Source(mother.SOURCE/"Female_Peasant.gltf")
        self.p=skin.pivots
        self.wrist=self.p["hand_r"]
        self.rotation=mother.transfer(-SIDE,UP,[.997,.018,.058],[-.025,.993,.079])
        self.target=V([.115,.001,.006])
        self.figure=mother.Figure()
        sella.limb(self.figure,self,skin,shirt)
        self.patches=[]
        for name in ["sleeves","cuffs"]:
            data=self.figure.surfaces[name]
            p=V(data["p"]).reshape(-1,3)
            n=V(data["n"]).reshape(-1,3)
            t=V(data["i"]).reshape(-1,3)
            self.patches.append((p[t],n[t]))

    def place(self,bone,p):
        return self.target+mother.SCALE*self.rotation@(V(p)-self.wrist)

    def skin(self,part,p):
        return self.target+mother.SCALE*(p-self.wrist)@self.rotation.T

    def point(self,x,theta):
        away=V([0.,math.cos(theta),math.sin(theta)])
        start=V([x,0.,.005])+away*.13
        direction=-away
        winner=None
        for tri,normal in self.patches:
            a,b,c=tri.transpose(1,0,2)
            ab,ac=b-a,c-a
            h=np.cross(direction,ac); det=(ab*h).sum(1)
            inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-10)
            s=start-a;u=(s*h).sum(1)*inv;q=np.cross(s,ab)
            v=q@direction*inv;distance=(ac*q).sum(1)*inv
            sel=(abs(det)>1e-10)&(u>=-1e-7)&(v>=-1e-7)&(u+v<=1.0000001)&(distance>=0)
            if not sel.any():continue
            ix=np.where(sel)[0];i=ix[np.argmin(distance[ix])]
            n=unit(V([1-u[i]-v[i],u[i],v[i]])@normal[i])
            if n@away<0:n=-n
            if winner is None or distance[i]<winner[0]:winner=(distance[i],start+direction*distance[i],n)
        if winner is None:raise ValueError(f"Sella sleeve missing at {x:.4f}, {theta:.3f}")
        return winner[1:]


class Keeper(hand_tools.Hand):
    def __init__(self,arm,folder):
        source=GAME/"assets_external/design_pack_v1/humans/C01_Anwen.glb"
        _,doc,raw=gltf._read(source)
        self.nodes=doc["nodes"];self.named={n["name"]:i for i,n in enumerate(self.nodes)}
        body=self.nodes[self.named["Anwen_Review_body"]]
        part=next(p for p in doc["meshes"][body["mesh"]]["primitives"] if doc["materials"][p["material"]]["name"]=="Anwen_Review_body_PBR")
        def read(key):return np.asarray(gltf._accessor(doc,raw,part["attributes"][key]))
        self.skin=doc["skins"][body["skin"]]["joints"];self.slots={node:i for i,node in enumerate(self.skin)}
        world=gltf._world_matrices(doc)
        self.wrist=V(world[self.named["hand_r"]])[12:15]
        self.pivots={i:V(world[i])[12:15]-self.wrist for i in self.skin}
        self.pose={i:np.eye(4) for i in self.skin}
        p=read("POSITION");tri=V(gltf._accessor(doc,raw,part["indices"])).reshape(-1,3)
        keep=tri[(p[tri,0]<self.wrist[0]+.229).all(1)];chosen,reindex=np.unique(keep,return_inverse=True)
        self.tris=reindex.reshape(-1,3)
        self.pos=p[chosen]-self.wrist;self.nor=read("NORMAL")[chosen]
        uv=read("TEXCOORD_0")[chosen];self.bones=read("JOINTS_0")[chosen].astype(int);self.weights=read("WEIGHTS_0")[chosen]
        self.weights/=self.weights.sum(axis=1)[:,None]
        mat=doc["materials"][part["material"]]["pbrMetallicRoughness"]
        image=doc["textures"][mat["baseColorTexture"]["index"]]["source"]
        atlas=Image.open(source.parent/doc["images"][image]["uri"]).convert("RGB")
        size=V(atlas.size);lo=np.maximum(0,np.floor(uv.min(0)*size).astype(int)-2)
        hi=np.minimum(size,np.ceil(uv.max(0)*size).astype(int)+2)
        patch=atlas.crop((*lo,*hi));patch.thumbnail((660,660),Image.Resampling.LANCZOS);patch.save(folder/"keeper.png")
        self.uv=(uv*size-lo)/(hi-lo)
        self.fingers={name:self.digit(name) for name in hand_tools.DIGITS}
        self.frame=mother.transfer(-SIDE,UP,[-.81,-.24,.54],[.08,.96,.28])
        self.rest=V([.072,.070,-.065])
        self.targets={}
        for name,x,angle,cut in [("index",-.064,.67,.0014),("middle",-.084,.35,.0012),
                                ("ring",-.087,-.12,.0013),("pinky",-.077,-.53,.0018),("thumb",.043,.91,.0014)]:
            location,n=arm.point(x,angle)
            self.targets[name]=location
            digit=self.fingers[name]
            if name!="thumb":
                for bone,radians in zip(digit["chain"],[.17,.25,.14]):
                    self.bend(bone,[0.,0.,1.],radians)
            self.pose_pad(digit,location+n*cut)
        # Rotate the thumbnail a little towards Sella's downward gaze. Its
        # flexible pad still rests on the same cleft in the sleeve weave.
        thumb=self.fingers["thumb"];end=thumb["chain"][-1]
        axis=unit(self.pose[end][:3,:3]@thumb["axis"])
        old=self.pose[end][:3,:3]@thumb["back"]
        target=self.frame.T@unit(V([.22,.64,.74]))
        old=unit(old-axis*(axis@old));target=unit(target-axis*(axis@target))
        twist=math.atan2(np.cross(old,target)@axis,old@target)
        self.bend(end,axis,np.clip(twist,-.85,.85))
        point,n=arm.point(.043,.91);self.pose_pad(thumb,point+.0014*n)
        bind=V([self.pose[k] for k in self.skin])
        transforms=np.sum(bind[self.bones]*self.weights[:,:,None,None],axis=1)
        self.final_pos=(np.einsum("nij,nj->ni",transforms[:,:3,:3],self.pos)+transforms[:,:3,3])@self.frame.T+self.rest
        self.final_nor=np.einsum("nij,nj->ni",np.linalg.inv(transforms[:,:3,:3]).transpose(0,2,1),self.nor)@self.frame.T
        self.final_nor/=np.linalg.norm(self.final_nor,axis=1)[:,None]

    def native(self):
        r=hand_tools.Surface()
        r.pos=list(self.final_pos);r.norm=list(self.final_nor);r.uv=list(self.uv)
        r.color=list(np.ones_like(self.final_pos))
        for a,b,c in self.tris:r.face(int(a),int(b),int(c))
        return r

    def nails(self):
        plate=hand_tools.Surface();cuticle=hand_tools.Surface();crescent=hand_tools.Surface()
        for name,length,width in (("thumb",.0131,.0059),("index",.0113,.00448),("middle",.0119,.00478),
                                   ("ring",.0103,.00437),("pinky",.00845,.00345)):
            f=self.fingers[name];end=f["along"]-.0014
            def nail(u,v):
                s=2*u-1.
                w=width*(.70+.30*max(0.,math.sin(math.pi*(.08+.87*min(v,1.))))**.65)
                axial=end-length+v*length+.0017*(1-v)*s*s-.00143*v*s*s
                return axial,s*w
            def sample(u,v):
                x,z=nail(u,v)
                lift=.00015+.00034*max(0,math.sin(math.pi*v))*(1.-(2*u-1.)**2)+.00028*max(0.,(v-.9)/.1)
                p,n=self.nail_surface(f,x,z,lift)
                shoulder=math.sin(math.pi*u)**.55
                base=V([.707,.534,.476]);keratin=V([.840,.727,.652])
                tone=.29+.2*v+.30*max(0.,(v-.88)/.12)+.045*math.sin(u*28.)*shoulder
                return p,n,base*(1.-tone)+keratin*tone,(u,v)
            plate.grid(19,16,sample)
            def nail_fold(u,v):
                s,h=nail(.06+.88*u,.025-.040*math.sin(math.pi*u)+.053*v)
                p,n=self.nail_surface(f,s,h,.00032+.00015*math.sin(v*math.pi))
                return p,n,V([.739,.572,.486])+.019*math.sin(math.pi*u),(u,v)
            cuticle.grid(18,3,nail_fold)
            if name!="thumb":continue
            def dried(u,v):
                # A small uneven residue below the keratin's free lip. No
                # change to the cuticle or any of the surrounding living skin.
                across=.13+.72*u
                thickness=(.016+.064*math.sin(math.pi*u)**.75)*(.89+.11*math.cos(11*u))
                station,z=nail(across,1.004+.014*math.sin(5.2*u)+v*thickness)
                p,n=self.nail_surface(f,station,z,.00011)
                c=V([.263,.139,.107])+V([.036,.019,.008])*(.5+.5*math.sin(16*u+2*v))
                return p,n,c,(u,v)
            crescent.grid(29,4,dried)
            self.mark,self.mark_n,_,_=dried(.46,.58)
            self.tipdir=unit(self.frame@self.pose[f["chain"][-1]][:3,:3]@f["axis"])
        return plate,cuticle,crescent


def pack_sella(arm):
    surfaces={}
    for name,source in arm.figure.surfaces.items():
        p=V(source["p"]).reshape(-1,3)
        surfaces[name]={"pos":source["p"],"norm":source["n"],"uv":source["uv"],"idx":source["i"],
                        "color":np.ones_like(p).ravel().tolist()}
    needle=hand_tools.Surface()
    # Light, slightly irregular running stitches in the folded linen belong
    # to Sella's own cuff and lie on its turned upper portion.
    for j in range(24):
        a0=.25+j*math.tau/24.
        def stitch(u,v):
            a=a0+(.062+.02*(j%3))*u
            t=.77+.025*math.sin(2*a)+(.012+.006*u)*(2*v-1)
            origin=arm.wrist
            p=arm.place("lowerarm_r",[-(.596+.042*t),origin[1]+(.0295-.006*t+.00065)*math.sin(a),
                                     origin[2]+(.0345-.006*t+.00065)*math.cos(a)])
            n=arm.rotation@V([0.,math.sin(a),math.cos(a)])
            return p,n,V([.719,.649,.545]),(u,v)
        needle.grid(4,2,stitch)
        if j==7: arm.stitch=stitch(.5,.5)[0]
    surfaces["flax stitch"]=needle.packed()
    return surfaces


def main():
    arm=RestingArm()
    with tempfile.TemporaryDirectory(prefix="sella-keeper-shrine-") as folder:
        work=Path(folder);keeper=Keeper(arm,work);plate,cuticle,crescent=keeper.nails()
        surfaces=pack_sella(arm)
        for label,draw in [("keeper",keeper.native()),("keratin",plate),("cuticle",cuticle),("thumbnail crescent",crescent)]:
            surfaces[label]=draw.packed()
        center=keeper.targets["index"];m=keeper.mark
        focus=.55*m+.45*center
        close=m+.100*unit(.60*keeper.mark_n+.63*keeper.tipdir+.20*UP+.21*FRONT)
        cuff=arm.stitch
        markers={"ThumbCrescent":m,"ForearmContact":center,"CuffStitch":cuff,"PairFocus":focus,
                 "PairView":focus+.235*unit(V([.07,.73,.76])),"CrescentView":close,"ThumbnailNormal":keeper.mark_n}
        (work/"stage.json").write_text(json.dumps({"parts":surfaces,"markers":{k:V(v).tolist() for k,v in markers.items()}},separators=(",",":")))
        subprocess.run([os.environ.get("GODOT","godot"),"--headless","--audio-driver","Dummy","--path",str(GAME),
                       "--script",str(HERE/"bake_contact.gd"),"--",str(work)],check=True)

if __name__=="__main__":
    main()
