"""Pose the actual Greyfen C04 body and three real right pads around Tor's repair.

The stone wall and chain belong to the separate physical installation.
This bake writes only the smith; local +X runs along the wall, +Z outward.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/"tor_weighs_the_wire"))
from fit_pinch import Smith, gl, GAME, turn, unit

X,Y,Z=np.eye(3)
SEAT=np.array([0.,.910,.189])
RADIUS=.0045
LONG=.0135
CURVE=.0155
FEED=.140
PADS=("thumb","index","middle")
# Outward from iron to skin. The thumb meets the visible side. The two
# opposing fingertips land on separate spots across the far upper stock.
OUT=np.array([[0,.14,.99015],[0,.27,-.96286],[0,.18,-.98367]])
OUT/=np.linalg.norm(OUT,axis=1)[:,None]
PARAM=np.array([.0003,-.0091,.0092])
CONTACTS=SEAT+PARAM[:,None]*X+CURVE*Y+RADIUS*OUT


def align(a,b,u,v):
    def two(i,j):
        i=unit(i); j=unit(j-i*np.dot(j,i)); return np.column_stack((i,j,np.cross(i,j)))
    return two(u,v)@two(a,b).T


def ring_distance(p):
    """Clearance from the exterior of the entire round-ended repair link."""
    x=p[:,0]-SEAT[0]
    arc=np.hypot(x-np.clip(x,-LONG,LONG),p[:,1]-SEAT[1])
    return np.hypot(arc-CURVE,p[:,2]-SEAT[2])-RADIUS


class Grasp:
    def __init__(self,smith):
        self.smith=smith
        self.wrist=smith.rest[smith.names.index("hand_r"),:3,3]
        self.hand=align(-X,Y,unit(np.array([.05,-.81,-.58])),unit(np.array([-.03,.53,-.85])))
        self.grids={}
        self.contact={}
        self.ids={}
        self.orig={}
        self.vertex_weights={}
        self.skin_positions={}
        self.skin_samples={}
        self.seed={}
        for d in PADS:
            bones=[smith.names.index(f"{d}_0{i}_r") for i in (1,2,3)]
            leaf=smith.names.index(d+"_04_leaf_r")
            self.ids[d]=[smith.names[j] for j in bones]
            pivots=smith.rest[bones,:3,3]
            self.orig[d]=pivots
            tip=unit(smith.rest[leaf,:3,3]-pivots[-1])
            weight=np.where(np.isin(smith.j,[bones[-1],leaf]),smith.w,0).sum(1)
            region=np.where(weight>.998)[0]
            length=(smith.p[region]-pivots[-1])@tip
            region=region[length>=np.quantile(length,.48)]
            pulp=unit(np.array([-.22,-.97,.11]) if d!="thumb" else np.array([-.70,.10,-.68]))
            idx=region[np.argmax(smith.n[region]@pulp+.16*((smith.p[region]-pivots[-1])@tip)/.025)]
            self.contact[d]=(smith.p[idx],smith.n[idx])
            self.grids[d]=idx
            vertex=np.flatnonzero(np.isin(smith.j,bones+[leaf]).any(1))
            _, unique=np.unique(smith.p[vertex].round(6),axis=0,return_index=True)
            vertex=vertex[unique]
            self.skin_positions[d]=smith.p[vertex]
            self.vertex_weights[d]=np.column_stack([
                np.sum(np.where(np.isin(smith.j[vertex],[joint,leaf] if j==2 else [joint]),smith.w[vertex],0),axis=1)
                for j,joint in enumerate(bones)])
            self.seed[d]=np.zeros((3,3))
            if d=="thumb":
                self.seed[d][:]=np.array([[.0,-.16,.12],[.0,-.18,.13],[0,-.12,.13]])
            else:
                self.seed[d][:,2]=[.33,.79,.51] if d=="index" else [.44,.91,.50]
        guess=np.r_[self.seed["thumb"].ravel(),self.seed["index"].ravel(),self.seed["middle"].ravel()]
        xyz=np.array([self.forward(d,guess[k*9:(k+1)*9],np.zeros(3))[0] for k,d in enumerate(PADS)])
        self.w0=(CONTACTS-xyz).mean(0)
        self.fit(guess)

    def _poses(self,d,angles):
        rots=[];pivots=[]; r=np.eye(3);at=self.orig[d][0].copy()
        for j,rv in enumerate(angles.reshape(3,3)):
            if j: at=at+r@(self.orig[d][j]-self.orig[d][j-1])
            r=r@turn(rv);rots.append(r);pivots.append(at)
        return rots,pivots

    def forward(self,d,angles,wrist):
        r,p=self._poses(d,angles)
        point,normal=self.contact[d]
        return (wrist+self.hand@(p[-1]+r[-1]@(point-self.orig[d][-1])-self.wrist),
                self.hand@r[-1]@normal)

    def cloud(self,d,angles,wrist):
        r,p=self._poses(d,angles)
        native=self.skin_positions[d];w=self.vertex_weights[d]
        inside=native*(1.-w.sum(1))[:,None]
        for i in range(3):
            inside+=w[:,i,None]*((native-self.orig[d][i])@r[i].T+p[i])
        return (inside-self.wrist)@self.hand.T+wrist

    def residual(self,c,seed,barrier):
        out=[]
        for j,d in enumerate(PADS):
            theta=c[9*j:9*(j+1)]
            pos,normal=self.forward(d,theta,c[-3:])
            out.extend(pos-CONTACTS[j]);out.extend(.009*(normal+OUT[j]))
            out.extend(.00065*(theta-seed[9*j:9*(j+1)]))
            if barrier:
                clearance=ring_distance(self.cloud(d,theta,c[-3:]))
                out.extend(np.sort(np.minimum(clearance+.00006,0.))[:9]*1.16)
        out.extend(.055*(c[-3:]-self.w0))
        return np.asarray(out)

    def fit(self,seed):
        c=np.r_[seed,self.w0]
        for barrier,n in ((False,90),(True,95)):
            err=self.residual(c,seed,barrier)
            for _ in range(n):
                # Small Levenberg step with a bounded line search keeps each
                # digit on its own side of the ring even near a rounded pad.
                eye=np.eye(len(c))*.00004
                jac=np.column_stack([(self.residual(c+e,seed,barrier)-err)/.00004 for e in eye])
                damp=np.eye(len(c))*1.2e-7
                step=np.linalg.solve(jac.T@jac+damp,-jac.T@err)
                step*=min(1.,.18/max(1.e-8,np.linalg.norm(step[:-3])))
                for scale in (1.,.5,.25,.10):
                    trial=self.residual(c+scale*step,seed,barrier)
                    if np.linalg.norm(trial)<np.linalg.norm(err):
                        c+=scale*step;err=trial;break
                else:break
                if np.linalg.norm(step)<.000008:break
        self.wrist_goal=c[-3:].copy()
        self.angles={d:c[9*j:9*(j+1)].copy() for j,d in enumerate(PADS)}
        self.actual=np.array([self.forward(d,self.angles[d],self.wrist_goal)[0] for d in PADS])
        self.min_clearance={d:ring_distance(self.cloud(d,self.angles[d],self.wrist_goal)).min() for d in PADS}


class Body:
    def __init__(self,smith,grip,phase):
        self.names=smith.names
        self.p={n:smith.rest[i,:3,3].astype(float) for i,n in enumerate(smith.names)}
        _,doc,_=gl._read(GAME/"assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb")
        self.parents={}
        for n in doc["nodes"]:
            for child in n.get("children",[]):
                self.parents[doc["nodes"][child].get("name")]=n.get("name")
        direction=unit(np.array([.965,0,-.262]))
        side=unit(np.cross(Y,direction))
        self.rots={};self.at={}
        root=align(Z,Y,direction,Y)
        self.root=root
        self.offset=np.array([-.106,.448,.458])-root@self.p["pelvis"]
        self.at["pelvis"]=self.offset+root@self.p["pelvis"];self.rots["pelvis"]=root
        # A half-kneel lets Tor work below his chest without dragging either
        # boot or asking the full length of an arm to reach the masonry.
        for bone,pitch in (("spine_01",.12),("spine_02",.16),("spine_03",.21)):
            self.orient(bone,align(Y,X,unit(Y+.99*pitch*direction),side))
        face=unit(np.array([.68,-.44,-.566]))
        self.orient("neck_01",align(Z,Y,unit(direction+.20*face-.12*Y),Y))
        self.orient("Head",align(Z,Y,face,Y))
        # Right knee down, left boot planted a little forward. Work in each
        # leg's own two-link plane and keep the toe box on the ground.
        hip=self.origin("thigh_r")
        dy=.050-hip[1]
        thigh_len=np.linalg.norm(self.p["calf_r"]-self.p["thigh_r"])
        knee_dir=unit(direction-side*.09)*math.sqrt(max(0.,thigh_len**2-dy**2))+dy*Y
        self.orient("thigh_r",align(self.p["calf_r"]-self.p["thigh_r"],X,knee_dir,side))
        shin=unit(-direction-.12*side+.057*Y)
        self.orient("calf_r",align(self.p["foot_r"]-self.p["calf_r"],X,shin,side))
        self.orient("foot_r",align(Z,X,unit(-direction-.38*Y),side))
        self.leg("l",np.array([.13,.083,.323]),direction*.96+.12*side,side,direction)
        left_hand=self.origin("thigh_l")+(.135*direction)+(.17*Y)-(.024*side)
        self.limb("upperarm_l","lowerarm_l","hand_l",left_hand,side*.04-direction*.84-Y*.45)
        self.orient("hand_l",align(X,Y,unit(direction*.60-Y*.76+side*.19),side))
        for d in ("thumb","index","middle","ring","pinky"):
            for j,bend in enumerate((.14,.21,.12),1):
                n=f"{d}_0{j}_l";self.orient(n,self.rotation(self.parents[n])@turn(-Z*bend))
        target=grip.wrist_goal.copy()
        if phase!="rest":target+=FEED*X
        if phase=="ease":target+=np.array([-.017,.048,.005])
        self.limb("upperarm_r","lowerarm_r","hand_r",target,
                  unit(-direction*.70-Y*.88-side*.67))
        wrist_frame=grip.hand
        if phase=="ease":wrist_frame=turn(Y*.075)@wrist_frame
        self.orient("hand_r",wrist_frame)
        for d in PADS:
            angles=grip.angles[d].reshape(3,3)
            if phase=="ease": angles=angles*.57
            for i,n in enumerate(grip.ids[d]):
                self.orient(n,self.rotation(self.parents[n])@turn(angles[i]))
        for d,seed in (("ring",(.65,.92,.52)),("pinky",(.75,1.02,.59))):
            for j,bend in enumerate(seed,1):
                n=f"{d}_0{j}_r";self.orient(n,self.rotation(self.parents[n])@turn(Z*bend*(.78 if phase=="ease" else 1.)))
        self.marks={}
        for d in PADS:
            point,norm=grip.contact[d];last=grip.ids[d][-1]
            self.marks[d]=self.place(last,point)
            self.marks[d+"_normal"]=self.rotation(last)@norm
        # The dorsal knuckle landmark belongs to an actual patch of C04 skin,
        # just above the index metacarpal, rather than to the buried joint.
        knuckle=self.p["index_01_r"]
        close=np.flatnonzero((np.linalg.norm(smith.p-knuckle,axis=1)<.021)&(smith.n[:,1]>.50))
        at=close[np.argmin(np.linalg.norm(smith.p[close]-(knuckle+.011*Y),axis=1))]
        total=0.;surface=np.zeros(3)
        for idx,weight in zip(smith.j[at],smith.w[at]):
            if weight>0:
                surface+=self.place(smith.names[idx],smith.p[at])*weight;total+=weight
        self.marks["knuckle"]=surface/total
        self.marks["wrist"]=self.origin("hand_r")
        eye_points=[]
        for eye in ("Face_Eye_R","Face_Eye_L"):
            # The eye sockets belong to C04's original head. These points
            # are at the front of each globe rather than halfway through it.
            eye_points.append(self.origin(eye)+self.rotation("Head")@Z*.0107)
        self.marks["eyes"]=np.mean(eye_points,axis=0)
        self.marks["forward"]=self.rotation("Head")@Z
        self.marks["link"]=SEAT+(0 if phase=="rest" else FEED)*X
        self.transforms={}
        for n in self.names:
            r=self.rotation(n);t=self.origin(n)-r@self.p[n]
            self.transforms[n]=np.r_[r.ravel(),t].round(8).tolist()

    def rotation(self,n):
        if n in self.rots:return self.rots[n]
        parent=self.parents.get(n)
        return self.rotation(parent) if parent in self.p else self.root

    def origin(self,n):
        if n in self.at:return self.at[n]
        parent=self.parents.get(n)
        if parent not in self.p:return self.root@self.p[n]+self.offset
        return self.place(parent,self.p[n])

    def place(self,n,point):
        return self.origin(n)+self.rotation(n)@(point-self.p[n])

    def orient(self,n,r):
        self.at[n]=self.origin(n);self.rots[n]=r

    def limb(self,a,b,c,end,pole,secondary=None):
        start=self.origin(a);r1=self.p[b]-self.p[a];r2=self.p[c]-self.p[b]
        u,v=np.linalg.norm(r1),np.linalg.norm(r2);length=np.linalg.norm(end-start)
        delta=unit(end-start);length=np.clip(length,abs(u-v)+.00003,u+v-.00003)
        perp=unit(pole-delta*np.dot(pole,delta));along=(u*u-v*v+length*length)/(2.*length)
        mid=start+delta*along+perp*math.sqrt(max(0.,u*u-along*along))
        outward=secondary if secondary is not None else unit(np.cross(delta,perp))
        ori=X if secondary is not None else Y
        self.orient(a,align(r1,ori,mid-start,outward))
        self.orient(b,align(r2,ori,start+delta*length-mid,outward))

    def leg(self,side,foot,pole,lateral,toe):
        self.limb("thigh_"+side,"calf_"+side,"foot_"+side,foot,pole,secondary=lateral)
        self.orient("foot_"+side,align(Z,X,toe,lateral))


def share_costume(resource):
    subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
                    "--script", str(HERE/"share_portrait_textures.gd"), "--", resource], check=True)


def main():
    smith=Smith();grip=Grasp(smith)
    data={"poses":{},"marks":{}}
    for phase in ("rest","feed","ease"):
        body=Body(smith,grip,phase)
        data["poses"][phase]=body.transforms
        for key,point in body.marks.items():data["marks"][key+"_"+phase]=point.round(8).tolist()
        if phase!="ease":
            error=np.linalg.norm(np.array([body.marks[d] for d in PADS])-(CONTACTS+(FEED if phase=="feed" else 0)*X),axis=1)
            if max(error)>.0016:raise ValueError(f"{phase} working skin did not reach the upper stock: {error}")
    print("Native upper-stock pads (mm of clearance):",{d:round(float(x)*1000,2) for d,x in grip.min_clearance.items()},flush=True)
    with tempfile.TemporaryDirectory(prefix="ashen-tor-at-the-yew-") as tmp:
        path=Path(tmp)/"poses.json"
        path.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"author_tor_cook.gd"),"--",str(path)],check=True)
        share_costume("res://assets/narrative_props/greyfen/tor_at_the_yew.res")


if __name__=="__main__":
    main()
