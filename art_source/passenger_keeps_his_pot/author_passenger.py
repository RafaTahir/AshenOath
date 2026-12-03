"""Seat the sixth chapter's passenger on Chair_1; his wife's pot is separately staged.

Run with the AshenOath launcher and art Python. This uses the same licensed
neutral anatomy and peasant tailoring as the early Greyfen cast. The face,
groom, coat folds, hand fit and three poses belong to this passenger.
"""
import functools
import json
import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "greyfen_gate_carter"))
from author_carter import Carter, DIGITS, Figure, FRONT, GAME, SCALE, SIDE, SOURCE, Source, UP, fingertip, transfer, turn, unit

V = np.asarray
TAU = math.tau
OUTPUT = GAME / "assets/narrative_props/greyfen/passenger_with_his_pot.res"
PROPS = GAME / "assets_external/environment/props"


def gauss(x, c, w):
    return np.exp(-((x-c)/w)**2)


def anatomy(points):
    p = points.copy()
    x,y,z = points.T
    face = (abs(x)<.115)&(y>1.505)
    front = np.clip((z+.006)/.063,0,1)
    socket = gauss(abs(x),.034,.022)*gauss(y,1.696,.021)
    jaw = gauss(y,1.606,.043)
    p[:,0] += face*x*(-.091*gauss(y,1.646,.028)-.052*jaw+.045*gauss(y,1.578,.019))
    p[:,2] += face*front*(.0102*gauss(x,0,.018)*gauss(y,1.649,.040)
                           -.0069*gauss(abs(x),.054,.024)*gauss(y,1.635,.027)
                           +.0050*gauss(abs(x),.047,.030)*gauss(y,1.590,.021)
                           -.0027*socket+.0026*gauss(y,1.714,.014))
    p[:,1] -= face*front*(.0038*gauss(x,.002,.020)*gauss(y,1.650,.025)
                           +.0071*gauss(abs(x),.051,.025)*jaw+.0016*socket)
    torso = (y<1.524)*np.clip((.46-abs(x))/.19,0,1)
    p[:,0] -= torso*x*(.086*gauss(y,1.43,.16)+.023*gauss(y,1.05,.16))
    p[:,2] += torso*(z+.03)*(.13*gauss(y,1.12,.15)-.11*gauss(y,1.40,.11))
    return p


class OuterSkin:
    """Cast onto the old man's actual sculpted scalp, including its loose wisps."""
    def __init__(self,part):
        points = anatomy(part["POSITION"])
        tris = part["tri"]
        inside = (abs(points[:,0])<.123)&(points[:,1]>1.50)
        tri = tris[np.all(inside[tris],axis=1)]
        self.tris = points[tri]
        self.uv = part["TEXCOORD_0"][tri]
        self.a,self.b,self.c = self.tris.transpose(1,0,2)
        self.ab,self.ac = self.b-self.a,self.c-self.a

    @functools.lru_cache(maxsize=26000)
    def sample(self, az, y):
        direction = V([math.sin(az),0.,math.cos(az)])
        h = np.cross(direction,self.ac)
        divisor = np.sum(self.ab*h,axis=1)
        inv = np.divide(1.,divisor,out=np.zeros_like(divisor),where=abs(divisor)>1.e-11)
        origin = V([0.,y,-.020])
        delta = origin-self.a
        u = np.sum(delta*h,axis=1)*inv
        q = np.cross(delta,self.ab)
        v = (q@direction)*inv
        ray = np.sum(self.ac*q,axis=1)*inv
        hit = (u>=-.00001)&(v>=-.00001)&(u+v<=1.00001)&(ray>.005)
        if not hit.any():
            raise ValueError(f"skull intersection missing at {az}, {y}")
        i=np.argmax(np.where(hit,ray,-np.inf))
        return origin+direction*ray[i], V([1-u[i]-v[i],u[i],v[i]])@self.uv[i]

    def point(self, az, y):
        return self.sample(az,y)[0]

    @staticmethod
    def lower(a):
        angle = abs(math.atan2(math.sin(a),math.cos(a)))
        return np.interp(angle,[0,.43,.80,1.16,1.38,1.54,1.72,2.2,math.pi],
                         [1.773,1.781,1.758,1.720,1.691,1.726,1.703,1.665,1.647])+.0023*math.sin(3*a+.6)

    def groom(self,fig,pose):
        angles = np.linspace(-math.pi,math.pi,79)
        def skin(a,y,offset):
            radial = unit([math.sin(a),max(0,(y-1.69)*9),math.cos(a)])
            return pose.place("Head",self.point(float(a),float(y))+radial*offset)
        bands=[]
        for u in np.linspace(0,1,11):
            row=[]
            for angle in angles:
                y=(1-u)*self.lower(angle)+u*(1.788+.002*math.sin(angle))
                row.append(skin(angle,y,.0019+.002*math.sin(math.pi*u)))
            bands.append(row)
        fig.rings("hair_under",bands)
        rng=np.random.default_rng(5906)
        for i in range(325):
            a=rng.uniform(-math.pi,math.pi)
            low=self.lower(a)
            u=rng.uniform(.0,1.)
            y=(1-u)*low+u*1.789
            end=y-(.012+.015*max(0,1-math.cos(a))+.011*rng.random())
            drift=.12+.20*rng.random()
            if a<-.12: drift=-drift
            path=[]
            for t in np.linspace(0,1,7):
                aa=a+drift*t+.015*math.sin(t*math.pi)
                yy=max(self.lower(aa)-.003, y+(end-y)*t)
                path.append(skin(aa,yy,.0025+.0045*math.sin(t*math.pi)))
            thick=rng.uniform(.00055,.00134)
            value=rng.choice(["gray","silver","slate"],p=[.53,.31,.16])
            fig.cord(value,path,np.array([.2,.79,1.,.90,.72,.49,.05])*thick,.57,5)


def obj_mesh(name):
    rows=(PROPS/(name+".obj")).read_text().splitlines()
    p=V([[float(v) for v in row.split()[1:4]] for row in rows if row.startswith("v ")])
    rows=[[int(c.split("/")[0])-1 for c in row.split()[1:]] for row in rows if row.startswith("f ")]
    return p,V([(row[0],row[i],row[i+1]) for row in rows for i in range(1,len(row)-1)])


class Vessel:
    def __init__(self):
        p,tri=obj_mesh("Pot_1_Lid")
        tris=p[tri]*.56
        raw=tris.mean(axis=1)/.56
        self.a=tris[:,0]
        self.ab,self.ac=tris[:,1]-self.a,tris[:,2]-self.a
        # Use actual metal on the hanging −X bail and the narrow raised strap.
        self.side=(raw[:,0]<-.232)&(raw[:,1]<.132)
        self.lid=(abs(raw[:,0])<.123)&(raw[:,1]>.217)&(abs(raw[:,2])<.019)
        self.lower=Height(tris,bottom=True)

    def nearest(self,want,mask):
        # Closest sample of the actual lid or bail triangle, including edges.
        a,b,c=self.a[mask],self.ab[mask],self.ac[mask]
        ab=(b*b).sum(1);ac=(c*c).sum(1);bc=(b*c).sum(1)
        ray=V(want)-a
        br=(b*ray).sum(1);cr=(c*ray).sum(1)
        den=np.maximum(ab*ac-bc*bc,1.e-20)
        u=(br*ac-cr*bc)/den;v=(cr*ab-br*bc)/den
        picks=[(a+b*np.clip(br/np.maximum(ab,1.e-15),0,1)[:,None]),
               (a+c*np.clip(cr/np.maximum(ac,1.e-15),0,1)[:,None])]
        d=c-b
        raw=((ray-b)*d).sum(1)/np.maximum((d*d).sum(1),1.e-15)
        picks.append(a+b+np.clip(raw,0,1)[:,None]*d)
        face=a+b*u[:,None]+c*v[:,None];face[(u<0)|(v<0)|(u+v>1.)]=np.inf
        picks.append(face)
        candidates=np.concatenate(picks)
        return candidates[np.argmin(np.linalg.norm(candidates-want,axis=1))]

    def grips(self,side):
        if side=="r":
            # Finger pads curl up under the bail. Thumb plants above its outer face.
            goals=[[-.141,.026,.020],[-.141,.020,.001],[-.143,.024,-.017],
                   [-.143,.030,-.035],[-.151,.037,.032]]
            return {digit:self.nearest(p,self.side) for digit,p in zip(DIGITS,goals)}
        goals=[[-.036,.146,.004],[-.018,.146,.003],[.002,.146,.004],
               [.019,.144,.006],[-.045,.137,-.010]]
        return {digit:self.nearest(p,self.lid) for digit,p in zip(DIGITS,goals)}


class Height:
    def __init__(self,triangles,bottom=False):
        self.a,b,c=triangles.transpose(1,0,2)
        self.ab,self.ac=b-self.a,c-self.a
        self.det=self.ab[:,0]*self.ac[:,2]-self.ab[:,2]*self.ac[:,0]
        self.inv=np.divide(1.,self.det,out=np.zeros_like(self.det),where=abs(self.det)>1.e-11)
        self.bottom=bottom

    def at(self,x,z,default=np.nan):
        dx,dz=x-self.a[:,0],z-self.a[:,2]
        u=(dx*self.ac[:,2]-dz*self.ac[:,0])*self.inv
        v=(self.ab[:,0]*dz-self.ab[:,2]*dx)*self.inv
        ok=(abs(self.det)>1.e-11)&(u>=-.00001)&(v>=-.00001)&(u+v<=1.00001)
        if not ok.any():return default
        vals=self.a[ok,1]+u[ok]*self.ab[ok,1]+v[ok]*self.ac[ok,1]
        return vals.min() if self.bottom else vals.max()


@functools.lru_cache(maxsize=12)
def skin_pad(base,side,digit):
    """One actual fingertip pad vertex and all of its original skin binds."""
    part=base.parts["SuperHero_Male"]
    distal=f"{digit}_03_{side}"; leaf=f"{digit}_04_leaf_{side}"
    weight=((part["JOINTS_0"]==part["skin"].index(distal))*part["WEIGHTS_0"]).sum(1)
    ids=np.flatnonzero(weight>.58)
    region=part["POSITION"][ids];axis=unit(base.pivots[leaf]-base.pivots[distal])
    along=(region-base.pivots[distal])@axis
    ids=ids[along>along.max()-.0062];tip=part["POSITION"][ids]
    aim=np.median(tip,axis=0);aim[1]=np.quantile(tip[:,1],.16)
    i=ids[np.argmin(np.linalg.norm(tip-aim,axis=1))]
    binds=[(part["skin"][int(j)],w) for j,w in zip(part["JOINTS_0"][i],part["WEIGHTS_0"][i]) if w>0]
    total=sum(w for _,w in binds)
    return part["POSITION"][i],[(name,w/total) for name,w in binds]


class Passenger(Carter):
    def __init__(self,base,clothes,phase,pelvis_height):
        self.base,self.p=base,base.pivots
        self.at,self.r={},{}
        self.phase=phase
        drawn=phase!="Rest"; up=phase=="LookUp"
        self.at["pelvis"]=V([-.004,pelvis_height,-.026])
        self.r["pelvis"]=turn(UP,-.028)@turn(SIDE,-.07)
        for j,pitch,yaw in [("spine_01",.04,.015),("spine_02",.14,.020),
                            ("spine_03",.19,-.015),("neck_01",.37,-.06),("Head",.48,-.093)]:
            cranial=j in ("neck_01","Head")
            if drawn:pitch+=.028 if cranial else .015
            if up and cranial:pitch-=.42 if j=="Head" else .25;yaw-=.20 if j=="Head" else .07
            self.orient(j,turn(UP,yaw)@turn(SIDE,pitch))
        foot=clothes.parts["Male_Peasant_Feet"]
        for side,sgn in (("r",-1),("l",1)):
            ankle=V([sgn*.146,.078,.335 if side=="r" else .295])
            for _ in range(2):
                for j in ("thigh","calf","foot"):
                    self.r.pop(j+"_"+side,None);self.at.pop(j+"_"+side,None)
                hip=self.origin("thigh_"+side)
                d=ankle-hip; axis=unit(d)
                v=self.p["calf_"+side]-self.p["thigh_"+side];w=self.p["foot_"+side]-self.p["calf_"+side]
                a,b=SCALE*np.linalg.norm(v),SCALE*np.linalg.norm(w)
                dist=np.linalg.norm(d);along=(a*a-b*b+dist*dist)/(2*dist)
                knee=hip+axis*along+unit(FRONT-axis*(FRONT@axis))*math.sqrt(max(0,a*a-along*along))
                guide=turn(UP,sgn*.085)@SIDE
                self.orient("thigh_"+side,transfer(v,SIDE,knee-hip,guide))
                self.orient("calf_"+side,transfer(w,SIDE,ankle-knee,guide))
                self.orient("foot_"+side,turn(UP,sgn*.135))
                pts=self.skin(foot,foot["POSITION"])
                ankle[1]+=.0006-pts[sgn*foot["POSITION"][:,0]>0,1].min()
        self.pads={}

    def grip(self,side,metal,origin):
        sign=1 if side=="l" else -1
        targets=V([origin+metal[d] for d in DIGITS])
        pads=V([skin_pad(self.base,side,d)[0] for d in DIGITS])
        chains=[[f"{d}_0{i}_{side}" for i in (1,2,3)] for d in DIGITS]
        pts=V([[self.p[b] for b in chain]+[pad] for chain,pad in zip(chains,pads)])
        lengths=np.linalg.norm(np.diff(pts,axis=1),axis=2)*SCALE
        first=pts[:,0]
        shoulder=self.origin("upperarm_"+side)
        reach=SCALE*(np.linalg.norm(self.p["lowerarm_"+side]-self.p["upperarm_"+side])+np.linalg.norm(self.p["hand_"+side]-self.p["lowerarm_"+side]))
        # Favor a comfortable diagonal across the lid, and an upright, hooked hand
        # at the side. Match the length of each real finger before solving its curl.
        if side=="l":
            direction=unit(V([-.58,-.34,.78]));dorsal=unit(V([-.21,.97,.12]))
        else:
            direction=unit(V([.49,-.85,-.10]));dorsal=unit(V([-.76,-.44,.48]))
        best=None
        for yaw in (-.37,-.16,0,.20,.38):
            for pitch in (-.33,-.16,0,.19,.39):
                rot=turn(UP,yaw)@turn(SIDE,pitch)
                direction2=rot@direction
                mat=transfer(sign*SIDE,UP,direction2,rot@dorsal)
                rel=SCALE*(first-self.p["hand_"+side])@mat.T
                for advance in (.119,.13,.14,.15,.16):
                    for depth in (-.010,.000,.010):
                        wrist=targets[:4].mean(0)-direction2*advance+rot@dorsal*depth
                        delta=wrist-shoulder
                        wrist=shoulder+unit(delta)*min(np.linalg.norm(delta),reach-.003)
                        ratio=np.linalg.norm(targets-(wrist+rel),axis=1)/lengths.sum(1)
                        score=np.sum((ratio-.73)**2)+180*np.sum(np.maximum(ratio-.965,0)**2)+6*np.sum(np.maximum(.32-ratio,0)**2)+.08*(yaw*yaw+pitch*pitch)
                        if best is None or score<best[0]:best=(score,wrist,mat)
        _,wrist,mat=best
        self.limb("upperarm","lowerarm","hand",side,wrist,[sign*.65,-.28,-.58])
        self.orient("hand_"+side,mat)
        for idx,(digit,chain,pad,target,lens) in enumerate(zip(DIGITS,chains,pads,targets,lengths)):
            direction=unit(target-self.origin(chain[0])); a=self.origin(chain[0])
            tip=a+direction*min(np.linalg.norm(target-a),lens.sum()-.0001)
            if side=="r":
                arrive=V([.64,.74,.07]) if digit!="thumb" else V([.72,-.44,-.48])
                back=V([-.83,-.24,.45]) if digit!="thumb" else V([-.58,.52,.41])
            else:
                arrive=V([-.22,-.91,-.16]) if digit!="thumb" else V([-.23,-.65,.72])
                back=V([-.15,.89,.40]) if digit!="thumb" else V([.21,.74,-.59])
            for t in np.linspace(0,1,35):
                end=tip-unit(arrive*(1-t)+t*direction)*lens[2]
                d=np.linalg.norm(end-a)
                if abs(lens[0]-lens[1])+.00002<d<lens[0]+lens[1]-.00002:break
            axis=unit(end-a);d=max(d,.0001)
            along=(lens[0]**2-lens[1]**2+d*d)/(2*d)
            pip=a+axis*along+unit(back-axis*(back@axis))*math.sqrt(max(0,lens[0]**2-along*along))
            joints=V([a,pip,end,tip])
            for i,b in enumerate(chain):
                natural=self.rotation(self.base.parent[b]);v=unit(natural@(pts[idx,i+1]-pts[idx,i]));w=unit(joints[i+1]-joints[i])
                axis=np.cross(v,w)
                self.orient(b,(turn(axis,math.atan2(np.linalg.norm(axis),v@w)) if np.linalg.norm(axis)>1e-9 else np.eye(3))@natural)
            binds=skin_pad(self.base,side,digit)[1]
            def baked_pad():
                return sum(w*self.place(b,pad) for b,w in binds)
            for _ in range(4):
                delta=target-baked_pad()
                if np.linalg.norm(delta)<.00015:break
                self.fit_digit(chain,pad,self.place(chain[-1],pad)+delta)
            self.pads[(side,digit)]=baked_pad()


def seated_points(pose,part):
    return pose.skin(part,anatomy(part["POSITION"]))


def breeches_top(pose,pattern):
    part=pattern.parts["Male_Peasant_Legs"]; p=seated_points(pose,part)
    return p,Height(p[part["tri"]])


def coat_skirts(fig,pose,pattern):
    """Extend the two existing shirt fronts over the lap. They are worn, not loose items."""
    _,support=breeches_top(pose,pattern)
    tris=[]
    for side in (-1,1):
        grid=[]
        for t in np.linspace(0,1,26):
            row=[]
            for f in np.linspace(0,1,24):
                width=.191-.029*t+.011*math.sin(math.pi*t)
                x=side*(.003+.015*t+width*f)
                z=-.030+.340*t-.017*math.sin(math.pi*f)*t+.007*side*f*t
                ref=support.at(x,z)
                central=support.at(side*.095,z,pose.at["pelvis"][1]+.010)
                # Broad near panel settles over the thigh. Its inside edge
                # bridges the valley, while the outside hangs over the knee.
                if not np.isfinite(ref): ref=central-.016*f
                floor=central-.019-.091*max(0.,(f-.55)/.45)**1.35
                top=max(ref+.0033,floor)
                lift=.0014+.0050*(.5+.5*math.sin(17*f+6*t+side))**4
                waist=(1-min(1.,t/.32))**1.6
                h=top+lift+waist*.051
                row.append([x,h,z])
            grid.append(row)
        if fig:
            fig.rings("coat_fall",grid if side<0 else [r[::-1] for r in grid],2)
            path=V(grid)[-1]
            fig.cord("bound_hem",path,[.0022]*len(path),.68,5)
            path=V(grid)[:,0]
            fig.cord("bound_hem",path,[.0021]*len(path),.62,5)
        g=V(grid)
        for i in range(len(grid)-1):
            for j in range(len(grid[0])-1):
                tris.extend(([g[i,j],g[i,j+1],g[i+1,j]], [g[i+1,j],g[i,j+1],g[i+1,j+1]]))
    return Height(V(tris))


def pot_height(pose,pattern,pot,z):
    coat=coat_skirts(None,pose,pattern)
    _,leg=breeches_top(pose,pattern)
    best=(-1,None)
    for x in np.linspace(-.133,.133,43):
        for dz in np.linspace(-.137,.137,41):
            bottom=pot.lower.at(x,dz)
            if not np.isfinite(bottom):continue
            h=max(coat.at(x,z+dz,-2),leg.at(x,z+dz,-2))
            if h-bottom>best[0]: best=(h-bottom,[x,h,z+dz])
    return best


def aged_features(fig,pose,scalp):
    # The paired nasolabial folds, slack jaw and three horizontal brow creases
    # have different arcs. Each starts on the original shaped skin.
    def crease(a0,a1,y_fn,width):
        az=np.linspace(a0,a1,15); points=[]; uv=[]
        for i,a in enumerate(az):
            t=i/(len(az)-1);p,at=scalp.sample(float(a),float(y_fn(t)));uv.append(at)
            points.append(p+V([math.sin(a),0,math.cos(a)])*.00042)
        q=np.array([pose.place("Head",v) for v in points])
        if np.linalg.norm(q[0]-q[-1])<.002:return
        rr=np.maximum(.00004,width*np.maximum(0,np.sin(np.linspace(0,math.pi,len(q))))**.64)
        fig.cord("fold_shadow",q,rr,.50,5)
        atlas=np.repeat(V(uv),6,axis=0).round(6).ravel().tolist()
        fig.surfaces["fold_shadow"]["uv"][-len(atlas):]=atlas
    for side in (-1,1):
        crease(side*.258,side*.48,lambda t:1.645-.031*t-.003*math.sin(math.pi*t),.00060)
        crease(side*.33,side*.62,lambda t:1.685-.0035*math.sin(math.pi*t)-.0009*t,.00050)
        for i in range(2):
            crease(side*.58,side*.80,lambda t:1.693+(i-.5)*.006*t-.002*t,.00043)
        crease(side*.47,side*.62,lambda t:1.611-.010*t,.00043)
    for i in range(2):
        crease(-.41+i*.045,.45-i*.055,lambda t:1.728+.009*i+.0011*math.cos(TAU*t+.2),.00048)


def sleeves(fig,pose,side):
    sign=1 if side=="l" else -1
    # The original short outer sleeve remains. Fitted linen runs on to the wrist.
    wrist=pose.p["hand_"+side];elbow=pose.p["lowerarm_"+side]
    radii=[(.00,.058,.061),(.08,.057,.060),(.25,.052,.054),(.46,.046,.049),
           (.62,.046,.048),(.76,.039,.043),(.83,.040,.043),(.87,.037,.040),
           (.89,.034,.036),(.94,.034,.036),(.96,.033,.036)]
    rings=[]
    for s,ry,rz in radii:
        centre=(1-s)*elbow+s*wrist
        ring=[]
        for a in np.linspace(0,TAU,39):
            gather=.0018*math.cos(7*a+3*s)+.0014*math.sin(4*a-7*s)
            p=centre+np.array([0,(ry+gather)*math.cos(a),(rz+gather)*math.sin(a)])
            mix=max(0,1-s/.20)*.35
            ring.append((1-mix)*pose.place("lowerarm_"+side,p)+mix*pose.place("upperarm_"+side,p))
        rings.append(ring)
    fig.rings("undersleeve",rings if sign>0 else [r[::-1] for r in rings],2)
    fig.rings("wrist_band",rings[-4:] if sign>0 else [r[::-1] for r in rings[-4:]],2)
    for i in (0,-1):
        fig.cord("hem_stitch",rings[-4:][i],[.0011]*len(rings[0]),.65,5)


def collar(fig,pose):
    for side in (-1,1):
        rows=[]
        for v in np.linspace(0,1,7):
            line=[]
            for t in np.linspace(0,1,42):
                a=side*(math.pi*(1-t)+.11*t)
                radius=.058+.029*v+.015*math.sin(math.pi*t)
                y=1.522-.065*t**2-.031*v-.044*t**4*v
                p=V([radius*math.sin(a),y,-.023+(radius+.033*v)*math.cos(a)])
                if t>.66:
                    p[2]+=.025*((t-.66)/.34)**1.3
                ox=pose.place("spine_03",anatomy(p[None,:])[0])
                line.append(ox)
            rows.append(line)
        fig.rings("turned_collar",rows,2)
        fig.cord("bound_hem",rows[-1],[.00165]*len(rows[-1]),.70,6)


def figure(pose,body,clothes,scalp):
    fig=Figure()
    part=body.parts["SuperHero_Male"]; raw=part["POSITION"]
    visible=((abs(raw[:,0])<.143)&(raw[:,1]>1.492))|((abs(raw[:,0])>.656)&(raw[:,1]>1.25))
    tri=part["tri"]
    fig.add("skin",seated_points(pose,part),tri[np.all(visible[tri],axis=1)],part["TEXCOORD_0"])
    for key,material in (("Eyes","eyes"),("Eyebrows","brow")):
        eyes=body.parts[key]
        fig.add(material,seated_points(pose,eyes),eyes["tri"],eyes["TEXCOORD_0"])
    scalp.groom(fig,pose)
    aged_features(fig,pose,scalp)
    for name,key in (("Body","coat"),("Arms","coat_sleeves"),("Legs","breeches"),("Feet","boots")):
        part=clothes.parts["Male_Peasant_"+name]
        fig.add(key,seated_points(pose,part),part["tri"],part["TEXCOORD_0"])
    for side in ("r","l"):sleeves(fig,pose,side)
    collar(fig,pose)
    coat_skirts(fig,pose,clothes)
    return fig.surfaces


def pictures(tmp):
    rng=np.random.default_rng(60459)
    with Image.open(SOURCE/"T_Superhero_Male_Dark_1K.png") as im:
        rgb=V(im.convert("RGB").resize((640,640),Image.Resampling.LANCZOS),float)
        # Preserve his source lip and skin UVs. Diffuse, uneven sun exposure and
        # subtle freckling stay with the skin when he draws his hands together.
        lum=rgb@V([.24,.64,.12])
        rgb=rgb*.73+lum[:,:,None]*V([1.05,1.,.98])*.27
        broad=V(Image.fromarray(rng.integers(0,255,(95,95),dtype=np.uint8)).resize((640,640),Image.Resampling.BICUBIC),float)/255.
        dust=np.minimum(0,broad-.30)*29.
        rgb+=dust[:,:,None]*V([.54,.85,1.])
        Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(tmp/"skin.png")
    with Image.open(SOURCE/"T_Eye_Brown.png") as im:
        im.convert("RGB").resize((128,128),Image.Resampling.LANCZOS).save(tmp/"eyes.png")
    with Image.open(SOURCE/"T_Peasant_BaseColor_1K.png") as im:
        raw=V(im.convert("L").resize((384,384),Image.Resampling.LANCZOS),float)
        lo,hi=np.quantile(raw,[.12,.92])
        shades=np.clip(163+76*(raw-lo)/(hi-lo),115,249)
        Image.fromarray(np.uint8(shades)).save(tmp/"road.png")
    yy,xx=np.mgrid[:144,:144]
    thread=210+4*np.sin(.93*xx+.53*yy)+3*np.sin(1.54*yy)-2*np.cos(1.7*xx-1.4*yy)+rng.normal(0,1.8,xx.shape)
    Image.fromarray(np.uint8(np.clip(thread,0,255))).save(tmp/"weave.png")


def dump(path,structure):
    path.write_text(json.dumps(structure,separators=(",",":")))


def main():
    base=Source(SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    clothes=Source(SOURCE/"Male_Peasant.gltf")
    scalp=OuterSkin(base.parts["SuperHero_Male"])
    pot=Vessel()
    chair,_=obj_mesh("Chair_1")
    board=chair[(abs(chair[:,0])<.28)&(abs(chair[:,1]-.498)<.002),1].max()
    height=.575
    # Only the rear seat of the cut breeches bears down onto the actual wood.
    for _ in range(3):
        pose=Passenger(base,clothes,"Rest",height)
        pants,_=breeches_top(pose,clothes)
        area=pants[(abs(pants[:,0])<.18)&(pants[:,2]<.15)&(pants[:,2]>-.204)]
        low=np.quantile(area[:,1],.022)
        height+=board-low
    poses=[Passenger(base,clothes,k,height) for k in ("Rest","DrawClose","LookUp")]
    y,base_contact=pot_height(poses[0],clothes,pot,.235)
    yd,_=pot_height(poses[1],clothes,pot,.181)
    rest=V([0.,y+.00035,.235]);drawn=V([0.,max(y+.018,yd+.001),.181])
    marks={"pot_rest":rest,"pot_drawn":drawn,"pot_support":base_contact,"chair_seat":[0,board,0]}
    with tempfile.TemporaryDirectory(prefix="passenger-keeps-his-pot-") as directory:
        tmp=Path(directory)
        (tmp/"project.godot").write_text("config_version=5\n")
        for p,label,where in zip(poses,("rest","drawn","up"),(rest,drawn,drawn)):
            for side in ("r","l"):p.grip(side,pot.grips(side),where)
            art=figure(p,base,clothes,scalp)
            if label!="rest":
                art={key:{"p":g["p"],"n":g["n"]} for key,g in art.items()}
            dump(tmp/(p.phase+".json"),art)
            eye=base.parts["Eyes"]
            marks["eyes_"+label]=seated_points(p,eye).mean(0)
            marks["right_pad_"+label]=p.pads["r","middle"]
            marks["left_pad_"+label]=p.pads["l","index"]
            marks["gaze_"+label]=p.rotation("Head")@FRONT
        pictures(tmp)
        marks={key:V(v).round(6).tolist() for key,v in marks.items()}
        dump(tmp/"marks.json",marks)
        print("Passenger placement",marks,flush=True)
        shutil.copy2(HERE/"bake_passenger.gd",tmp/"bake_passenger.gd")
        subprocess.run(["godot","--headless","--path",str(tmp),"--script","res://bake_passenger.gd","--",str(OUTPUT)],check=True)


if __name__=="__main__":main()
