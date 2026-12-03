"""Tor supports a small pot with both of his actual C04 hands until it sits flat."""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/"tor_at_the_yew"))
from author_tor_hand import Body, Smith, align, gl, share_costume, turn, unit, X, Y, Z
from author_plant import GAME, PROFILE, HELD, SET, pot_point

V=np.asarray
DIGITS=("thumb","index","middle","ring","pinky")
STAGES=("held","seated","released","noticed")


class VesselGrip:
    def __init__(self,body,side):
        self.side=side; self.sign=1 if side=="l" else -1
        sg=self.sign
        self.w0=body.rest[body.names.index("hand_"+side),:3,3]
        self.grasp=align(sg*X,Y,unit(np.array([-sg*.21,-.20,.957])),unit(np.array([sg*.923,.347,.19])))
        self.p={};self.rest={};self.ids={};self.cloud={};self.weights={}
        self.pads={};self.norms={};self.goals={};self.goals_n={}
        for k,(d,y,angle) in enumerate(zip(DIGITS,[.126,.099,.078,.057,.039],[1.91,.77,.79,.90,1.01])):
            names=[f"{d}_0{i}_{side}" for i in (1,2,3)];self.ids[d]=names
            bones=[body.names.index(name) for name in names];leaf=body.names.index(d+"_04_leaf_"+side)
            self.p[d]=body.rest[bones,:3,3]
            direction=unit(body.rest[leaf,:3,3]-self.p[d][-1])
            sel=np.where(np.isin(body.j,[bones[-1],leaf]),body.w,0).sum(1)>.999
            ids=np.flatnonzero(sel);reach=(body.p[ids]-self.p[d][-1])@direction
            ids=ids[reach>=np.quantile(reach,.46)]
            ideal=unit(np.array([sg*.19,-1.,.09]) if d!="thumb" else np.array([sg*.63,.08,-.69]))
            anchor=ids[np.argmax(body.n[ids]@ideal+.20*((body.p[ids]-self.p[d][-1])@direction)/.024)]
            self.pads[d]=body.p[anchor];self.norms[d]=body.n[anchor]
            vertices=np.flatnonzero(np.isin(body.j,bones+[leaf]).any(1))
            _,unique=np.unique(body.p[vertices].round(6),axis=0,return_index=True)
            vertices=vertices[unique];self.cloud[d]=body.p[vertices]
            self.weights[d]=np.column_stack([
                np.where(np.isin(body.j[vertices],[i,leaf] if j==2 else [i]),body.w[vertices],0).sum(1) for j,i in enumerate(bones)])
            az=sg*angle
            target=pot_point(y,az)
            surface_normal=unit(np.cross(pot_point(y+.0001,az)-pot_point(y-.0001,az),
                        pot_point(y,az+.001)-pot_point(y,az-.001)))
            if surface_normal@target<0:surface_normal=-surface_normal
            self.goals[d]=target+.00015*surface_normal;self.goals_n[d]=surface_normal
            self.rest[d]=np.zeros((3,3))
            if d=="thumb":
                self.rest[d][:,1]=sg*np.array([-.31,-.12,-.08])
                self.rest[d][:,2]=sg*np.array([-.22,-.14,-.08])
            else:self.rest[d][:,2]=-sg*V([.34+.03*k,.63,.34])
        rotlist=[self.rest[d].copy() for d in DIGITS]
        pad=np.array([self.forward(d,r,np.zeros(3))[0] for d,r in zip(DIGITS,rotlist)])
        self.initial=np.mean(np.array([self.goals[d] for d in DIGITS])-pad,axis=0)
        self.fit(rotlist)

    def bones(self,d,angles):
        matrix=np.eye(3);at=self.p[d][0].copy();rots=[];pos=[]
        for j,rv in enumerate(angles):
            if j:at=at+matrix@(self.p[d][j]-self.p[d][j-1])
            matrix=matrix@turn(rv);rots.append(matrix);pos.append(at)
        return rots,pos

    def forward(self,d,angles,wrist):
        rot,p=self.bones(d,angles)
        return wrist+self.grasp@(p[-1]+rot[-1]@(self.pads[d]-self.p[d][-1])-self.w0), self.grasp@rot[-1]@self.norms[d]

    def skin(self,d,angles,wrist):
        rot,p=self.bones(d,angles)
        vertices=self.cloud[d];weight=self.weights[d]
        points=vertices*(1-weight.sum(1))[:,None]
        for i in range(3):points+=weight[:,i,None]*((vertices-self.p[d][i])@rot[i].T+p[i])
        return (points-self.w0)@self.grasp.T+wrist

    def cost(self,d,rot,wrist,clay):
        pt,n=self.forward(d,rot,wrist)
        error=[*(2.5*(pt-self.goals[d])),*(.006*(n+self.goals_n[d])),*(.00044*(rot-self.rest[d])).ravel()]
        if clay:
            cloud=self.skin(d,rot,wrist)
            # Protect against a knuckle or a fingertip visually cutting through
            # the sound pot while the real pad is seated on its circumference.
            h=cloud[:,1];a=np.arctan2(cloud[:,0],cloud[:,2])
            r=np.interp(h,PROFILE[:16,0],PROFILE[:16,1])+.00063*np.sin(3*a+.6+5*h)+.00040*np.sin(a-.37)+.00019*np.sin(7*a+9*h)
            depth=r-np.linalg.norm(cloud[:,[0,2]],axis=1)
            depth=np.minimum(depth,np.minimum(.145-h,h))
            error.extend(1.6*np.maximum(0.,np.sort(depth)[-8:]-.00040))
        return np.array(error)

    def fit(self,rots):
        wrist=self.initial.copy();h=.00005;eye=np.eye(12)*h
        for clay,it in ((False,75),(True,80)):
            def metric(rs,w):
                return np.concatenate([self.cost(d,r,w,clay) for d,r in zip(DIGITS,rs)]+[.030*(w-self.initial)])
            for _ in range(it):
                err=metric(rots,wrist);jac=np.zeros((len(err),48));row=0
                for k,(d,r) in enumerate(zip(DIGITS,rots)):
                    costs=self.cost(d,r,wrist,clay);n=len(costs)
                    part=np.column_stack([(self.cost(d,r+e[:9].reshape(3,3),wrist+e[9:],clay)-costs)/h for e in eye])
                    jac[row:row+n,9*k:9*(k+1)]=part[:,:9]
                    jac[row:row+n,45:]=part[:,9:]
                    row+=n
                jac[-3:,45:]=np.eye(3)*.030
                step=np.linalg.solve(jac.T@jac+np.eye(48)*3e-7,-jac.T@err)
                step*=min(1.,.24/max(.0001,np.linalg.norm(step[:-3])))
                for scale in (1.,.5,.23,.08):
                    r2=[r+scale*step[9*k:9*k+9].reshape(3,3) for k,r in enumerate(rots)]
                    w2=wrist+step[45:]*scale
                    if np.linalg.norm(metric(r2,w2))<np.linalg.norm(err):
                        rots=r2;wrist=w2;break
                else:break
                if np.linalg.norm(step)*scale<.000007:break
        self.wrist=wrist
        self.angles=dict(zip(DIGITS,rots))


class SmithAtStep(Body):
    def __init__(self,smith,hands,s,parents):
        self.names=smith.names;self.parents=parents
        self.p={k:smith.rest[i,:3,3].astype(float) for i,k in enumerate(self.names)}
        self.rots={};self.at={}
        forward=unit(V([.251,0,.968]));side=unit(np.cross(Y,forward))
        self.root=align(Z,Y,forward,Y)
        pelvis=V([.020,.292,-.546])
        self.offset=pelvis-self.root@self.p["pelvis"]
        self.at["pelvis"]=pelvis;self.rots["pelvis"]=self.root
        pot=HELD if s=="held" else SET
        release=s in ("released","noticed");look=s=="noticed"
        openness=.18 if s=="held" else (-.08 if look else .033 if release else .06)
        # Hips stay between his boot plants while he brings his shoulders over
        # the clay. No root or foot translation between the four captures.
        for bone,pitch in (("spine_01",.72),("spine_02",.97),("spine_03",1.075)):
            r=align(Y,X,unit(Y*math.cos(pitch-openness)+forward*math.sin(pitch-openness)),side)
            self.orient(bone,r)
        self.orient("neck_01",align(Z,Y,unit(forward-.50*Y+(.33*X if look else 0.)),Y))
        eyes_delta=.5*(self.p["Face_Eye_L"]+self.p["Face_Eye_R"])+.011*Z
        face=unit(V([.69,.04,.71])) if look else unit(pot+.205*Y-self.origin("Head"))
        for _ in range(3):
            self.orient("Head",align(Z,Y,face,Y))
            eyes=self.place("Head",eyes_delta)
            if not look:face=unit(pot+(.205 if s=="held" else .127)*Y-eyes)
        # One knee at the very edge of the flagstone path, one boot planted
        # wide of the step. His unused tools and forge filings stay at work.
        hip=self.origin("thigh_r");v=self.p["calf_r"]-self.p["thigh_r"]
        dy=.055-hip[1];knee=unit(forward-2.05*side)*math.sqrt(max(0.,np.dot(v,v)-dy*dy))+dy*Y
        self.orient("thigh_r",align(v,X,knee,side))
        self.orient("calf_r",align(self.p["foot_r"]-self.p["calf_r"],X,unit(-forward+.063*Y),side))
        self.orient("foot_r",align(Z,X,unit(-forward-.36*Y),side))
        self.leg("l",V([.474,.082,-.350]),unit(forward+side*.75+Y*.38),side,unit(forward+.19*side))
        self.marks={"eyes":eyes,"gaze":face,"pot":pot}
        for hand in hands:
            sg=hand.sign;side_name=hand.side
            target=pot+hand.wrist
            if release:
                target+=V([sg*(.038 if not look else .050),.012 if not look else .028,-.031 if not look else -.063])
            self.limb("upperarm_"+side_name,"lowerarm_"+side_name,"hand_"+side_name,target,
                      unit(sg*.86*side-.37*Y-forward*.34))
            handmat=hand.grasp if not release else turn(Y*(-sg*.10))@hand.grasp
            self.orient("hand_"+side_name,handmat)
            for d in DIGITS:
                angles=hand.angles[d]*(.58 if release else 1.)
                for bone,rv in zip(hand.ids[d],angles):self.orient(bone,self.rotation(self.parents[bone])@turn(rv))
                pad=self.place(hand.ids[d][-1],hand.pads[d])
                if d in ("thumb","index","middle"):self.marks[d+"_"+side_name]=pad
            self.marks["wrist_"+side_name]=self.origin("hand_"+side_name)
        self.transforms={}
        for n in self.names:
            r=self.rotation(n);t=self.origin(n)-r@self.p[n]
            self.transforms[n]=np.r_[r.ravel(),t].round(8).tolist()


def main():
    smith=Smith();hands=[VesselGrip(smith,s) for s in ("r","l")]
    _,g,_=gl._read(GAME/"assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb")
    parents={g["nodes"][c].get("name"):n.get("name") for n in g["nodes"] for c in n.get("children",[])}
    data={"poses":{},"marks":{}}
    for phase in STAGES:
        pose=SmithAtStep(smith,hands,phase,parents)
        data["poses"][phase]=pose.transforms
        for k,v in pose.marks.items():data["marks"][k+"_"+phase]=v.round(7).tolist()
        if phase in ("held","seated"):
            for hand in hands:
                gap=max(np.linalg.norm(pose.marks[d+"_"+hand.side]-(pose.marks["pot"]+hand.goals[d])) for d in ("index","thumb","middle"))
                if gap>.0030:
                    raise ValueError(f"True {hand.side} pads do not reach the {phase} clay: {gap:.4f} m, wrist {pose.marks['wrist_'+hand.side]}, target {pose.marks['pot']+hand.wrist}")
        print(phase,"C04 eyes",pose.marks["eyes"].round(6),"pot",pose.marks["pot"],flush=True)
    with tempfile.TemporaryDirectory(prefix="tor-shelters-the-pot-") as tmp:
        path=Path(tmp)/"poses.json";path.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_smith.gd"),"--",str(path)],check=True)
        share_costume("res://assets/narrative_props/greyfen/tor_sets_out_evins_plant.res")


if __name__=="__main__":main()
