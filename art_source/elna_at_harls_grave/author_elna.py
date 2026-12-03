"""Pose the named C05 at Harl's existing winter herb border.

All points are in the original memorial's local metres. The installation
holds its stone 48 mm above the actual winter ground; the knees and soles
are set against that existing floor. Run with the AshenOath art Python.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/"elna_mended_sleeve"))
from author_patch import Sleeve, GAME
sys.path.insert(0,str(HERE.parent/"tor_at_the_yew"))
from author_tor_hand import Body, align, turn, unit, X, Y, Z

V=np.asarray
FLOOR=-.048
STEM=np.array([[-.293,.056,.481],[-.375,.152,.526],[-.480,-.044,.580]])
PHASES=("rest","lifted","set")
AXIS=unit(np.array([0.,.24,.971]))
HALF_WIDTH=.00080


class Native:
    def __init__(self):
        donor=Sleeve()
        self.names=donor.names
        self.parents={}
        for n in donor.doc["nodes"]:
            for c in n.get("children",[]):self.parents[donor.doc["nodes"][c].get("name")]=n.get("name")
        skin=donor.doc["skins"][0]
        self.bind=np.linalg.inv(donor.arr(skin["inverseBindMatrices"]).astype(float).reshape(-1,4,4).transpose(0,2,1))
        self.bones={name:self.bind[i,:3,3] for i,name in enumerate(self.names)}
        parts=donor.doc["meshes"][0]["primitives"]
        skinpart=next(pr for pr in parts if donor.doc["materials"][pr["material"]]["name"]=="Widow_Elna_MI_Peasant")
        attrs=skinpart["attributes"]
        self.p,self.n,self.j,self.w=[donor.arr(attrs[key]).astype(int if key=="JOINTS_0" else float) for key in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0")]
        bootpart=next(pr for pr in parts if donor.doc["materials"][pr["material"]]["name"]=="Widow_Elna_MI_Peasant.001")
        attrs=bootpart["attributes"]
        self.boot_p,self.boot_j,self.boot_w=[donor.arr(attrs[key]).astype(int if key=="JOINTS_0" else float) for key in ("POSITION","JOINTS_0","WEIGHTS_0")]

    def pad(self,digit):
        bones=[f"{digit}_0{i}_r" for i in (1,2,3)];tip=digit+"_04_leaf_r"
        j=[self.names.index(n) for n in bones];leaf=self.names.index(tip)
        finger=self.bones[tip]-self.bones[bones[2]];direction=unit(finger)
        # Actual skin vertices, including the original artist's face normals.
        contact=np.where(np.isin(self.j,[j[2],leaf]),self.w,0).sum(1)>.999
        ids=np.where(contact)[0]
        reach=(self.p[ids]-self.bones[bones[2]])@direction
        ids=ids[reach>=np.quantile(reach,.47)]
        normal=unit(np.array([-.17,-.98,.11]) if digit=="index" else np.array([-.72,.10,-.69]))
        i=ids[np.argmax(self.n[ids]@normal+.23*(self.p[ids]-self.bones[bones[2]])@direction/.027)]
        verts=np.flatnonzero(np.isin(self.j,j+[leaf]).any(1))
        _,uniq=np.unique(self.p[verts].round(6),axis=0,return_index=True);verts=verts[uniq]
        weights=np.column_stack([np.where(np.isin(self.j[verts],[v,leaf] if k==2 else [v]),self.w[verts],0).sum(1) for k,v in enumerate(j)])
        return bones,self.p[i],self.n[i],self.p[verts],weights


class LeafGrip:
    """One gentle pinch, fitted to the actual two native soft pads.

    Hold the points across the stem and keep the loose fingers above it.
    The small rest/lift/set later translates the whole contact; the fingers
    keep their shape and the adjoining herb leaves are free.
    """
    def __init__(self,body):
        self.data={d:body.pad(d) for d in ("thumb","index")}
        self.native=body;self.p=body.bones;self.hand=self.p["hand_r"]
        self.r=align(-X,Y,unit(np.array([.60,-.74,.24])),unit(np.array([.15,.69,-.76])))
        self.seed=np.zeros((2,3,3))
        self.seed[0,:,1]=[.28,.14,.08];self.seed[0,:,2]=[.12,.18,.07]
        self.seed[1,:,2]=[.37,.60,.32]
        self.goals={"thumb":-HALF_WIDTH*AXIS, "index":HALF_WIDTH*AXIS}
        x=self.seed.copy()
        first=np.array([self.forward(d,x[j],np.zeros(3))[0] for j,d in enumerate(self.data)])
        self.start=-first.mean(0)
        self.fit()

    def local(self,d,angles):
        names=self.data[d][0];r=np.eye(3);pos=self.p[names[0]]
        rots=[];joints=[]
        for j,rv in enumerate(angles):
            if j:pos=pos+r@(self.p[names[j]]-self.p[names[j-1]])
            r=r@turn(rv);rots.append(r);joints.append(pos)
        return names,rots,joints

    def forward(self,d,angles,wrist):
        names,r,loc=self.local(d,angles)
        _,p,n,_,_=self.data[d]
        return wrist+self.r@(loc[-1]+r[-1]@(p-self.p[names[-1]])-self.hand),self.r@r[-1]@n

    def finger_points(self,d,angles,wrist):
        names,r,loc=self.local(d,angles)
        _,_,_,base,w=self.data[d]
        cloud=(1-w.sum(1))[:,None]*base
        for j,name in enumerate(names):
            cloud+=w[:,j,None]*((base-self.p[name])@r[j].T+loc[j])
        return (cloud-self.hand)@self.r.T+wrist

    def fit(self):
        seed=self.seed.ravel()
        coeff=np.r_[seed,self.start]
        def cost(x,ground):
            out=[]
            for j,digit in enumerate(self.data):
                angles=x[j*9:(j+1)*9].reshape(3,3)
                pos,norm=self.forward(digit,angles,x[-3:])
                goal=self.goals[digit]; out.extend((pos-goal)*3.)
                out.extend(.007*(norm+(AXIS if digit=="index" else -AXIS)))
                out.extend(.00035*(angles-self.seed[j]).ravel())
                if ground:
                    cloud=self.finger_points(digit,angles,x[-3:])
                    # The same pinch must fit a leaf laid on real ground.
                    out.extend(1.7*np.minimum(np.sort(cloud[:,1])[:8]+.004,0))
            out.extend(.014*(x[-3:]-self.start))
            return V(out)
        for floor_fit in (False,True):
            for _ in range(80):
                err=cost(coeff,floor_fit)
                h=.00004;delta=np.eye(len(coeff))*h
                jac=np.column_stack([(cost(coeff+e,floor_fit)-err)/h for e in delta])
                step=np.linalg.solve(jac.T@jac+np.eye(len(coeff))*2.5e-7,-jac.T@err)
                step*=min(1.,.195/max(np.linalg.norm(step[:-3]),.0001))
                for size in (1.,.50,.22,.08):
                    if np.linalg.norm(cost(coeff+step*size,floor_fit))<np.linalg.norm(err):
                        coeff+=step*size;break
                else:break
                if np.linalg.norm(step)*size<.000006:break
        self.wrist=coeff[-3:]
        self.angles={d:coeff[9*j:9*(j+1)].reshape(3,3) for j,d in enumerate(self.data)}


class Kneeling(Body):
    def __init__(self,native,grip,stage):
        self.names=native.names;self.p=native.bones;self.parents=native.parents
        forward=unit(np.array([.989,0.,-.148]))
        side=unit(np.cross(Y,forward));self.root=align(Z,Y,forward,Y)
        self.rots={};self.at={}
        pelvis=np.array([-.823,.155,.341])
        self.offset=pelvis-self.root@self.p["pelvis"]
        self.at["pelvis"]=pelvis.copy();self.rots["pelvis"]=self.root
        # Lean from the hips, with the left shoulder lower than in her upright
        # conversations. The upper arm length always comes from the named C05.
        slump=(.0,-.095,.18)[stage]
        for bone,pitch in (("spine_01",.80),("spine_02",1.03),("spine_03",1.16)):
            r=align(Y,X,unit(math.cos(pitch+slump)*Y+math.sin(pitch+slump)*forward),side)
            self.orient(bone,r)
        stem=STEM[stage]
        eye_native=.5*(self.p["Face_Eye_L"]+self.p["Face_Eye_R"])+Z*.010
        self.orient("neck_01",align(Z,Y,unit(forward-.68*Y),Y))
        eyes=self.origin("Head")
        for _ in range(3):
            face=unit(stem-eyes)
            self.orient("Head",align(Z,Y,face,Y))
            eyes=self.place("Head",eye_native)
        # Right knee and instep down. The left foot remains flat and outside
        # the southwest plot edge, leaving room for the hand at all three marks.
        hip=self.origin("thigh_r");v=self.p["calf_r"]-self.p["thigh_r"]
        dy=FLOOR+.061-hip[1]
        knee=unit(forward-.075*side)*math.sqrt(max(0.,np.dot(v,v)-dy*dy))+dy*Y
        self.orient("thigh_r",align(v,X,knee,side))
        self.orient("calf_r",align(self.p["foot_r"]-self.p["calf_r"],X,unit(-forward+.065*Y),side))
        self.orient("foot_r",align(Z,X,unit(-forward-.33*Y),side))
        foot=np.array([-.638,FLOOR+.076,.087])
        left_verts=(native.boot_p[:,0]>.004)&(native.boot_p[:,1]<.151)
        for _ in range(3):
            for name in ("thigh_l","calf_l","foot_l"):
                self.at.pop(name,None);self.rots.pop(name,None)
            self.leg("l",foot,unit(forward+.53*side+.64*Y),side,unit(forward+.17*side))
            points=self.skin(native.boot_p[left_verts],native.boot_j[left_verts],native.boot_w[left_verts])
            foot[1]+=FLOOR+.00025-points[:,1].min()
        # Her free hand and mended elbow stay on her own side of the grave.
        # The hand lies along the outer left knee, fingers loosely separated.
        knee=self.origin("calf_l")
        hand=knee+.056*Y-.043*forward+.034*side
        self.limb("upperarm_l","lowerarm_l","hand_l",hand,side*.54-forward*.68+Y*.21)
        self.orient("hand_l",align(X,Y,unit(forward*.85-.36*Y+.20*side),Y))
        for f,depth in (("thumb",.12),("index",.20),("middle",.25),("ring",.29),("pinky",.34)):
            for j,mult in enumerate([.82,1.,.52],1):
                b=f+"_0"+str(j)+"_l"
                self.orient(b,self.rotation(self.parents[b])@turn(-Z*depth*mult))
        self.limb("upperarm_r","lowerarm_r","hand_r",stem+grip.wrist,
                  unit(-side*.64-forward*.43-.35*Y))
        self.orient("hand_r",grip.r)
        for name in ("index","thumb"):
            for b,angles in zip(grip.data[name][0],grip.angles[name]):
                self.orient(b,self.rotation(self.parents[b])@turn(angles))
        for name,curve in (("middle",(.74,.99,.56)),("ring",(.83,.99,.61)),("pinky",(.89,.99,.67))):
            for j,bend in enumerate(curve,1):
                b=name+"_0"+str(j)+"_r"
                self.orient(b,self.rotation(self.parents[b])@turn(Z*bend))
        # The three spare fingers do not press on the soil when she sets
        # the leaf down. Roll the middle knuckle uphill from its native MCP
        # until the true lowest skin vertex clears the final ground plane.
        chain=[f"middle_0{i}_r" for i in (1,2,3)]
        ids=[native.names.index(b) for b in chain+["middle_04_leaf_r"]]
        middle=np.flatnonzero(np.isin(native.j[np.arange(len(native.j)),native.w.argmax(1)],ids))
        for _ in range(4):
            cloud=self.skin(native.p[middle],native.j[middle],native.w[middle])
            at=cloud[np.argmin(cloud[:,1])]
            clearance=(at[1]-stem[1])+(STEM[-1,1]-FLOOR)
            if clearance>=.00048:break
            joint=self.origin(chain[0]); lever=np.cross(at-joint,Y)
            rotation=turn(unit(lever)*min(.18,(.00065-clearance)/max(.001,np.linalg.norm(lever))))
            saved=[self.rotation(b).copy() for b in chain]
            for b,r in zip(chain,saved):
                self.rots[b]=rotation@r
                self.at.pop(b,None)
        self.marks={"stem":stem,"eyes":eyes,"gaze":self.rotation("Head")@Z,
                    "wrist":self.origin("hand_r"),"knee":self.origin("calf_r")}
        for name in ("index","thumb"):
            bones,p,n,_,_=grip.data[name]
            self.marks[name]=self.place(bones[-1],p)
            self.marks[name+"_out"]=self.rotation(bones[-1])@n
        self.transforms={}
        for n in self.names:
            r=self.rotation(n);t=self.origin(n)-r@self.p[n]
            self.transforms[n]=np.r_[r.ravel(),t].round(9).tolist()

    def skin(self,raw,indices,weight):
        result=np.zeros_like(raw);terms=weight.sum(1)
        for i,j in enumerate(self.names):
            w=np.sum(np.where(indices==i,weight,0.),axis=1)/np.maximum(terms,1e-9)
            use=w>.00001
            if np.any(use):result[use]+=w[use,None]*(self.origin(j)+(raw[use]-self.p[j])@self.rotation(j).T)
        return result


def main():
    native=Native();grip=LeafGrip(native)
    data={"frames":{},"marks":{}}
    for i,phase in enumerate(PHASES):
        pose=Kneeling(native,grip,i)
        data["frames"][phase]=pose.transforms
        for key,v in pose.marks.items():data["marks"][key+"_"+phase]=v.round(7).tolist()
        err=[np.linalg.norm(pose.marks[d]-(STEM[i]+grip.goals[d])) for d in grip.goals]
        if max(err)>.0014:
            raise ValueError(f"Cannot fit the C05 pinch within the native arm reach at {phase}: "+str(err))
        print(phase,"actual stem, wrist, eyes",STEM[i],pose.marks["wrist"].round(6),pose.marks["eyes"].round(6),flush=True)
    with tempfile.TemporaryDirectory(prefix="elna-at-harls-grave-") as work:
        data_path=Path(work)/"cut.json";data_path.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),"--script",
                        str(HERE/"bake_elna.gd"),"--",str(data_path)],check=True)


if __name__=="__main__": main()
