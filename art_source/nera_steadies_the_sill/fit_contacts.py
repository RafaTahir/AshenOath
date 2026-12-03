"""Fit C04's working thumb to the try-square and both C12 hands to the sill.

Contact frames are centered on an upper bevel. +Z is outside the timber,
+X runs along the edge, +Y is up. The original hands/sleeves stay skinned.
Run with the Mint art Python and Godot in PATH.
"""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
sys.path.insert(0,str(ROOT/"art_source/tor_weighs_the_wire"))
import living_world_gltf_transport as gl
from fit_pinch import turn, unit


class Hand:
    def __init__(self,model,side,angle,tor):
        _,d,b=gl._read(GAME/("assets_external/design_pack_v1/humans/"+model+".glb"))
        node=next(n for n in d["nodes"] if n.get("name")==model[:3]+"_MotionFittedAssembly")
        skin=d["skins"][node["skin"]]
        self.names=[d["nodes"][i]["name"] for i in skin["joints"]]
        acc=d["accessors"][skin["inverseBindMatrices"]]
        view=d["bufferViews"][acc["bufferView"]]
        matrices=np.frombuffer(b,"<f4",count=acc["count"]*16,offset=view.get("byteOffset",0)+acc.get("byteOffset",0))
        self.rest=np.linalg.inv(matrices.reshape(-1,4,4).transpose(0,2,1))
        fields={s:[] for s in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0")}
        for pr in d["meshes"][node["mesh"]]["primitives"]:
            label=d["materials"][pr["material"]]["name"]
            if ("MI_Regular_Male" if tor else "MI_Peasant") not in label:continue
            for s in fields:fields[s].extend(gl._accessor(d,b,pr["attributes"][s]))
        self.p,self.n,self.js,self.ws=[np.asarray(data) for data in fields.values()]
        self.side=side
        self.sign=1 if side=="l" else -1
        self.tor=tor
        self.wrist=self.rest[self.names.index("hand_"+side),:3,3]
        self.basis=turn(np.array([0.,angle,0.]))@np.array([[0.,0.,-self.sign],[0.,1.,0.],[self.sign,0.,0.]])
        self.seat=np.array([0.,.033,-.082 if tor else -.064])
        self.turns={}
        self.marks={}

    def digit(self,name,i):
        chain=[self.names.index(f"{name}_0{j}_{self.side}") for j in (1,2,3)]
        leaf=self.names.index(name+"_04_leaf_"+self.side)
        pivot=self.rest[chain,:3,3]
        ext=unit(self.rest[leaf,:3,3]-pivot[-1])
        use=np.flatnonzero(np.sum(np.where(np.isin(self.js,[chain[-1],leaf]),self.ws,0),1)>.999)
        along=(self.p[use]-pivot[-1])@ext
        use=use[along>=np.quantile(along,.28)]
        thumb=name=="thumb"
        inward=unit(np.array([self.sign*.60,.14,-.74]) if thumb else np.array([self.sign*.16,-1.,.08]))
        row=use[np.argmax(self.n[use]@inward+.09*((self.p[use]-pivot[-1])@ext)/.025)]
        pad=self.p[row]
        normal=self.n[row]
        neutral=self.seat+self.basis@(pad-self.wrist)
        if thumb:
            # In the top plane, inside the bevel of the stock. The open
            # span is set by this actor's own thumb, not C04's arm length.
            z=np.clip(neutral[2],-.043,-.012) if self.tor else min(-.023,neutral[2])
            target=np.array([neutral[0],.0008,z])
            want=np.array([0.,-1.,0.])
        else:
            depths=[.019,.021,.016,.011] if self.tor else [.038,.046,.039,.024]
            target=np.array([neutral[0]*.77,.0-depths[i-1],.0009])
            want=np.array([0.,0.,-1.])
        seed=np.zeros((3,3))
        seed[:,2]=(np.array([.04,-.04,.02]) if thumb else np.array([-.09,-.63,-.46]))*self.sign
        def sample(x):
            rotation=np.eye(3)
            pos=pivot[0].copy()
            for j,v in enumerate(x.reshape(3,3)):
                if j:pos+=rotation@(pivot[j]-pivot[j-1])
                rotation=rotation@turn(v)
            return self.seat+self.basis@(pos+rotation@(pad-pivot[2])-self.wrist), self.basis@rotation@normal
        def residual(x):
            pos,n=sample(x)
            return np.r_[pos-target,.009*(n-want),.00065*(x-seed.ravel())]
        x=seed.ravel().copy()
        for it in range(210):
            r=residual(x)
            jac=np.column_stack([(residual(x+h)-r)*10000 for h in np.eye(9)*.0001])
            v=np.linalg.solve(jac.T@jac+np.eye(9)*1.5e-7,-jac.T@r)
            x+=v*min(1.,.17/max(np.linalg.norm(v),1.e-8))
            if np.linalg.norm(v)<1.e-7:break
        pos,n=sample(x)
        # A short finger may land a little further along the length of the
        # beam. Only distance to the physical bearing face matters there.
        error=abs(pos[1] if thumb else pos[2])
        if error>.004:
            raise ValueError(f"{self.side} {name}: {pos} cannot bear against {target}")
        for joint,rv in zip(chain,x.reshape(3,3)):
            frame=self.rest[joint,:3,:3]
            frame=frame/np.linalg.norm(frame,axis=0)
            self.turns[self.names[joint]]=(frame.T@rv).round(8).tolist()
        self.marks[name]=pos.round(7).tolist()

    def data(self):
        for i,name in enumerate(["thumb","index","middle","ring","pinky"]):self.digit(name,i)
        return {"basis":self.basis.T.tolist(),"seat":self.seat.tolist(),"turns":self.turns,"contacts":self.marks}


if __name__=="__main__":
    data={key:Hand(model,side,angle,tor).data() for key,model,side,angle,tor in [
        ("square","C04_Blacksmith_Tor","r",.42,True),
        ("near","C12_Nera","r",.72,False),("far","C12_Nera","l",-.72,False)]}
    with tempfile.TemporaryDirectory(prefix="gallery-measure-") as tmp:
        folder=Path(tmp)
        (folder/"project.godot").write_text("config_version=5\n")
        (folder/"poses.json").write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--path",tmp,"--script",str(HERE/"bake_contacts.gd"),"--",
                        str(GAME/"assets/narrative_props/field/sill_measuring_hands.res")],check=True)
