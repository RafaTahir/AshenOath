"""Harl warming Elna's household shoes. Origin on floor, local +Z to hearth.
The left shoe has a real open, scorched rear counter. The worn pair are
separate from his own working boots. Native memory dressing only.
"""
import functools
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/"art_source/greyfen_gate_carter"))
from author_carter import Carter, Figure, Source, SOURCE, SCALE, SIDE, FRONT, UP, DIGITS, fingertip, transfer, turn, unit

V=np.asarray
TAU=math.tau
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
OUT=GAME/"assets/narrative_props/greyfen/harl_warms_elnas_shoes"
REST=V([-.105,.093,.307])
HELD=V([-.126,.195,.276])
RIGHT=V([.103,.093,.310])


def shoe_pose(k):
    if k==0:
        # Godot's YXZ Euler order used in the scene.
        return HELD,turn(UP,-.12)@turn(SIDE,-.105)@turn(FRONT,-.055)
    return REST,turn(UP,-.08)


def skin(p):
    """Wider chest, soft lower jowl, wider jaw and gently convex bridge."""
    xyz=V(p).copy()
    x,y,z=xyz.T.copy()
    head=(abs(x)<.15)&(y>1.50)
    cheek=np.exp(-((y-1.636)/.050)**2)
    jaw=np.exp(-((y-1.576)/.035)**2)
    brow=np.exp(-((y-1.690)/.022)**2)
    front=np.clip((z-.006)/.047,0,1)
    xyz[:,0]+=head*x*(.068*cheek+.105*jaw+.027*brow)
    xyz[:,2]+=head*front*(.0065*np.exp(-(x/.018)**2-((y-1.651)/.036)**2)+.0034*brow-.002*jaw)
    xyz[:,1]-=head*jaw*front*.0017
    shoulder=np.exp(-((y-1.385)/.165)**2)
    waist=np.exp(-((y-1.08)/.17)**2)
    degree=(shoulder*.16+waist*.09)*np.clip((.49-abs(x))/.21,0,1)*(1-head)
    xyz[:,0]+=x*degree
    xyz[:,2]+=(z+.021)*degree*.80
    return xyz


@functools.lru_cache(maxsize=15000)
def upper(side,s,a,inside=False):
    # Closed toe, asymmetric forefoot, shallow heel seat. The successive
    # rings are a continuous vamp and high quarters around the open throat.
    ca,sa=math.cos(a),math.sin(a)
    toe=max(-ca,0); heel=max(ca,0)
    sole_x=sa*(.0408+.0108*toe-.0051*heel)+side*.0068*toe**1.4
    sole_z=.122*ca-.004
    neck_x=sa*(.0268+.0033*toe)+side*.0012
    neck_z=.0465*ca+.036
    shoulder=math.sin(s*math.pi)**1.25
    x=(1-s)*sole_x+s*neck_x+sa*.014*shoulder*(.3+.7*toe)
    z=(1-s)*sole_z+s*neck_z+ca*shoulder*(.044*toe+.007*heel)
    y=.009+s*(.062+.017*heel-.021*toe)+.013*shoulder*(.7-.5*heel)
    x+=side*.00065*math.sin(4*a+1.5*s)*shoulder
    y+=.00085*math.cos(3*a+.7*side)*s
    if side<0:
        # The left toe has drawn up near the same heat that opened its heel.
        y+=.0087*toe**5*(1-s)**1.3
        z+=.0032*toe**6*(1-s)
        near=max(0,1-abs(math.atan2(math.sin(a-.10),math.cos(a-.10)))/.57)
        z-=.0016*near**2*math.exp(-((s-.32)/.22)**2)
    if inside: x-=sa*.0016;z-=ca*.0019;y-=.0013
    return V([x,y,z])


def sole_point(side,a,level):
    p=upper(side,0,a).copy()
    height=p[1]-.009
    p[0]+=math.sin(a)*.0017
    p[2]+=math.cos(a)*.0018
    p[1]=height+.0005+.008*level
    return p


def add_rings(fig,key,rings,wrap=True):
    if wrap: rings=[list(row)+[row[0]] for row in rings]
    fig.rings(key,rings)


def lip(side,a): return upper(side,1.,a)


def shoe(side):
    fig=Figure()
    n=72
    aa=np.arange(n)*TAU/n
    add_rings(fig,"sole",[[sole_point(side,a,t) for a in aa] for t in [0,.20,.55,.71,1.]])
    for t,reverse in [(0,False),(1,True)]:
        outline=[sole_point(side,a,t) for a in aa]
        center=np.mean(outline,axis=0); center[1]=.0005+.008*t
        tri=[(0,1+j,1+(j+1)%n) for j in range(n)]
        if reverse: tri=[(a,c,b) for a,b,c in tri]
        fig.add("lining" if t else "sole",[center]+outline,tri,[[.5,.5]]+[[.5+.46*math.sin(a),.5+.46*math.cos(a)] for a in aa])
    # A gently cupped insole is visible inside, below the rolled topline.
    foot=[]
    for frac in np.linspace(.009,.97,9):
        row=[]
        for angle in aa:
            base=upper(side,0.,angle)
            row.append(V([base[0]*frac,.0092+.0026*frac**3+max(0.,base[1]-.009)*frac**3,base[2]*frac]))
        foot.append(row)
    add_rings(fig,"lining",foot)
    levels=[0,.065,.13,.20,.27,.34,.41,.48,.55,.63,.74,.85,.94,1.]
    mid=levels.index(.27)
    rings={}
    for inside in [False,True]:
        rr=np.array([[upper(side,s,a,inside) for a in aa] for s in levels])
        uv=[(j/n,s) for s in levels for j in range(n)]
        faces=[]
        for i,s in enumerate(levels[:-1]):
            for j in range(n):
                # A continuous hole through both the outer left upper and lining.
                jd=j if j<n/2 else j-n
                if side<0 and -3<=jd<3 and mid-2<=i<mid+2: continue
                a=i*n+j;b=i*n+(j+1)%n;c=a+n;d=b+n
                faces.extend([(a,c,b),(b,c,d)] if inside else [(a,b,c),(b,d,c)])
        fig.add("lining" if inside else "upper",rr.reshape(-1,3),faces,uv)
        rings[inside]=rr
    add_rings(fig,"welt",[[upper(side,1.,a,inner) for a in aa] for inner in [True,False]])
    fig.cord("welt",[lip(side,t) for t in np.linspace(0,TAU,n+1)],[.0014]*(n+1),.72,6)
    seam=[upper(side,.044,t)+V([math.sin(t)*.0007,0,math.cos(t)*.0007]) for t in np.linspace(0,TAU,n+1)]
    fig.cord("welt",seam,[.0015]*(n+1),.70,6)
    for j in range(34):
        t=TAU*(j+.4)/34
        path=[upper(side,.074,t+d)+V([math.sin(t)*.0007,0,math.cos(t)*.0007]) for d in [-.030,-.014,.013,.029]]
        fig.cord("thread",path,[.00039,.00052,.00052,.00035],.66,4)
    # Center-back closing seam stops at the actual burn instead of crossing it.
    for s in np.linspace(.12,.93,10):
        if side<0 and .12<s<.51: continue
        fig.cord("thread",[upper(side,s+d,a)+V([0,0,.00063]) for d,a in [(-.022,-.015),(0,.017),(.021,.029)]],[.0004]*3,.72,4)
    if side<0:
        border=[]
        for j in range(-3,4): border.append((j,mid-2))
        for i in range(mid-1,mid+3): border.append((3,i))
        for j in range(2,-4,-1): border.append((j,mid+2))
        for i in range(mid+1,mid-2,-1): border.append((-3,i))
        rim=[]; inner_rim=[]; edge=[]
        for j,i in border:
            a=math.atan2((levels[i]-.27)/.14,j/3.)
            scale=1+.12*math.sin(5*a+.3)+.045*math.cos(9*a)
            angle=.218*math.cos(a)*scale
            s=.27+.107*math.sin(a)*scale
            rim.append(upper(side,s,angle)+V([0,0,.00043]))
            inner_rim.append(upper(side,s,angle,True))
            edge.append(upper(side,.27+1.35*(s-.27),angle*1.28)+V([0,0,.00047]))
        for inward in [False,True]:
            cut=[rings[inward][i,j%n] for j,i in border]
            add_rings(fig,"lining" if inward else "scorch",[cut,inner_rim if inward else edge])
        add_rings(fig,"scorch",[edge,rim])
        add_rings(fig,"char",[rim,inner_rim])
        for j in [1,4,6,11,13,15,18]:
            v=rim[j]; direction=unit(edge[j]-v)
            fig.cord("char_edge",[v,v+direction*.0013+UP*.00055,v+direction*.0022],[.00053,.00038,.00008],.69,5)
    return fig.surfaces


class Harl(Carter):
    def __init__(self,base,feet,k):
        self.base=base;self.p=base.pivots;self.at={};self.r={}
        self.k=k; self.contacts={}
        self.at["pelvis"]=V([-.008,.389+k*.005,-.110])
        self.r["pelvis"]=turn(UP,-.045)@turn(SIDE,.27)
        for bone,pitch,yaw in [("spine_01",.72,-.025),("spine_02",1.02,-.075),("spine_03",1.17,-.10),
                               ("neck_01",.93,-.20),("Head",.79,-.23)]:
            self.orient(bone,turn(UP,yaw)@turn(SIDE,pitch+(.045 if k==1 else 0.)))
        for side,sgn,target,twist in [("r",-1,[-.220,.070,-.265],-.17),("l",1,[.235,.070,-.005],.19)]:
            target=V(target)
            for iteration in range(3):
                for name in ("thigh_","calf_","foot_"):
                    self.at.pop(name+side,None);self.r.pop(name+side,None)
                self.limb("thigh","calf","foot",side,target,[sgn*.53,-.07,1])
                self.orient("foot_"+side,turn(UP,twist))
                if iteration<2:
                    verts=self.skin(feet,feet["POSITION"])
                    ground=verts[sgn*feet["POSITION"][:,0]>0,1].min()
                    target[1]+=.0005-ground
        self.place_shoe()
        self.brace()

    def place_shoe(self):
        pos,rot=shoe_pose(self.k)
        locations=dict(index=-.49,middle=-1.10,ring=-1.66,pinky=-2.28,thumb=.37)
        targets={f:pos+rot@(lip(-1,a)+V([0,.00155,0])) for f,a in locations.items()}
        if self.k==2:
            for f in targets:targets[f]+=V([-.030,.054,-.051])
        center=np.mean([targets[d] for d in ("index","middle","ring","pinky")],axis=0)
        # Choose a hand plane that can reach the whole quarter without
        # straightening the thumb or crowding the little finger into the heel.
        pads={f:fingertip(self.base,"r",f) for f in DIGITS}
        chains={f:[f+"_0"+str(j)+"_r" for j in [1,2,3]] for f in DIGITS}
        roots=V([self.p[chains[f][0]] for f in DIGITS])
        lengths=V([SCALE*sum(np.linalg.norm(b-a) for a,b in zip([self.p[c] for c in chains[f]],
                        [self.p[c] for c in chains[f][1:]]+[pads[f]])) for f in DIGITS])
        shoulder=self.origin("upperarm_r")
        reach=SCALE*(np.linalg.norm(self.p["lowerarm_r"]-self.p["upperarm_r"])+np.linalg.norm(self.p["hand_r"]-self.p["lowerarm_r"]))
        g=V([targets[f] for f in DIGITS])
        scores=[]
        for pitch in [.21,.37,.54,.72]:
            for yaw in [-.18,.03,.22]:
                along=unit([pitch,-1.,yaw])
                mat=transfer(-SIDE,FRONT,along,[-.14,.04,1.])
                from_wrist=SCALE*(roots-self.p["hand_r"])@mat.T
                for depth in [.112,.127,.141,.154]:
                    for h in [-.014,0,.012]:
                        w=center-along*depth+V([h,0,-.004])
                        delta=w-shoulder
                        w=shoulder+unit(delta)*min(reach-.002,np.linalg.norm(delta))
                        perc=np.linalg.norm(g-w-from_wrist,axis=1)/lengths
                        penalty=(np.maximum(perc-.97,0)**2).sum()*180.+(np.maximum(.35-perc,0)**2).sum()*8.
                        score=penalty+np.sum((perc-.74)**2)+.028*np.linalg.norm(w-center)/.15
                        scores.append((score,w,mat))
        _,wrist,mat=min(scores,key=lambda item:item[0])
        self.limb("upperarm","lowerarm","hand","r",wrist,[-.62,-.14,-.75])
        self.orient("hand_r",mat)
        for f in DIGITS:
            chain=chains[f];pad=pads[f]
            # A short 3-link finger chain fitted from its actual MCP to a
            # particular place on the leather. The bony middle knuckle bows
            # outward; the final pad turns in over the edge rather than spiking it.
            pts=V([self.p[c] for c in chain]+[pad]);rest=np.diff(pts,axis=0)
            l=np.linalg.norm(rest,axis=1)*SCALE
            start=self.origin(chain[0]);target=targets[f].copy()
            axis=unit(target-start)
            target=start+axis*min(np.linalg.norm(target-start),l.sum()-.00008)
            inward=V([.78,-.58,.00]) if f!="thumb" else V([-.76,-.61,-.12])
            for blend in np.linspace(0,1,20):
                end_dir=unit((1-blend)*inward+blend*axis)
                dip=target-l[2]*end_dir
                delta=dip-start;dist=np.linalg.norm(delta)
                if abs(l[0]-l[1])+.00003<dist<l[0]+l[1]-.00003:break
            axis=unit(dip-start)
            dist=np.clip(np.linalg.norm(dip-start),abs(l[0]-l[1])+.00002,l[0]+l[1]-.00002)
            drift=V([-.92,.18,-.08]) if f!="thumb" else V([.48,.28,.91])
            bend=unit(drift-axis*np.dot(drift,axis))
            along=(l[0]**2-l[1]**2+dist**2)/(2*dist)
            pip=start+axis*along+bend*math.sqrt(max(0,l[0]**2-along**2))
            joints=[start,pip,dip,target]
            for j,b in enumerate(chain):
                natural=self.rotation(self.base.parent[b]).copy()
                v=unit(natural@rest[j]);goal=unit(joints[j+1]-joints[j])
                turn_axis=np.cross(v,goal);theta=math.atan2(np.linalg.norm(turn_axis),np.clip(v@goal,-1,1))
                change=turn(unit(turn_axis),theta) if np.linalg.norm(turn_axis)>1e-9 else np.eye(3)
                self.orient(b,change@natural)
            self.contacts[f]=self.place(chain[-1],pad)

    def brace(self):
        knee=self.origin("calf_l")
        mat=transfer(SIDE,UP,[-.18,-.46,.87],[.10,.87,.47])
        self.limb("upperarm","lowerarm","hand","l",knee+V([-.016,.082,-.038]),[.65,.1,-.82])
        self.orient("hand_l",mat)
        for f in DIGITS:
            for i,a in enumerate([.22,.30,.13]):
                b=f+"_0"+str(i+1)+"_l"
                self.orient(b,self.rotation(self.base.parent[b])@turn(FRONT,-a))


class Groom:
    def __init__(self,part):
        p=skin(part["POSITION"])
        tr=part["tri"]
        good=(np.abs(p[:,0])<.15)&(p[:,1]>1.52)&(p[:,1]<1.715)
        t=p[tr[np.all(good[tr],axis=1)]]
        self.a=t[:,0]; self.e=t[:,1]-t[:,0]; self.f=t[:,2]-t[:,0]

    @functools.lru_cache(maxsize=30000)
    def at(self,a,y):
        ray=V([math.sin(a),0.,math.cos(a)])
        h=np.cross(ray,self.f); det=(self.e*h).sum(axis=1)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-12)
        for dy in [0.,.0016,-.002,.0041,.006,-.005,.009]:
            org=V([0.,y+dy,-.026]); q=org-self.a; u=(q*h).sum(axis=1)*inv
            w=np.cross(q,self.e); v=(w@ray)*inv; depth=(self.f*w).sum(axis=1)*inv
            hit=np.flatnonzero((u>=-.000001)&(v>=-.000001)&(u+v<=1.)&(depth>.012))
            if len(hit):return org+ray*depth[hit].max()
        raise ValueError(f"Missing Harl cheek skin at {a:.2f}/{y:.3f}")

    def hair_edge(self,a,v):
        abs_a=abs(a)
        knots=[0,.23,.46,.71,.96,1.16,1.32]
        top=np.interp(abs_a,knots,[1.608,1.605,1.616,1.627,1.643,1.658,1.671])
        base=np.interp(abs_a,knots,[1.586,1.588,1.594,1.601,1.616,1.638,1.658])
        root=self.at(a,top*(1-v)+base*v)
        direction=unit([math.sin(a)*.89,-.38-.36*v,math.cos(a)*.94])
        depth=(.0015+.007*v+.008*v*v)*(1-.38*abs_a/1.32)
        root=root+direction*depth
        root[1]-=(.004*v+.014*v*v)*max(.13,1-(abs_a/1.40)**2)
        return root

    def dress(self,fig,pose):
        grid=[]
        for v in np.linspace(0,1,12):
            row=[pose.place("Head",self.hair_edge(a,v)) for a in np.linspace(-1.30,1.30,69)]
            grid.append(row)
        fig.rings("chestnut",grid,3)
        rng=np.random.default_rng(220492)
        for k in range(270):
            a=float(rng.uniform(-1.295,1.295));v=float(rng.uniform(.015,.91))
            drift=rng.uniform(-.036,.031)-.045*math.sin(a)
            end=min(1.0,v+rng.uniform(.13,.32));thick=rng.uniform(.00045,.00112)
            label=rng.choice(["chestnut","umber","hazel","gray"],p=[.41,.29,.222,.078])
            strand=[]
            for t in np.linspace(0,1,6):
                ph=np.clip(a+drift*t,-1.30,1.30)
                vv=v+t*(end-v)
                p=self.hair_edge(float(ph),vv)+V([math.sin(ph),-.32,math.cos(ph)])*(.00075+.0015*math.sin(t*math.pi))
                p[1]-=t*t*.0045*end**3
                strand.append(pose.place("Head",p))
            fig.cord(label,strand,[thick*.47,thick,thick*.91,thick*.72,thick*.38,.00008],.68,4)
        # His short moustache turns with the upper lip, leaving a narrow
        # visible break across the middle rather than drawing a solid bar.
        for side in [-1,1]:
            for k in range(27):
                a=side*(.024+k*.012)
                y=1.623+.0027*math.sin(k*.12)
                start=self.at(a,y)
                aa=a+side*(.055+.074*k/26)
                end=self.at(aa,y-.0036-.0027*k/26)
                ray=V([math.sin(a),0,math.cos(a)])
                path=[pose.place("Head",start*(1-t)+end*t+ray*(.0012+.0034*math.sin(t*math.pi))) for t in np.linspace(0,1,7)]
                fig.cord("hazel" if k%5==0 else "chestnut",path,[.0006,.0014,.0016,.0013,.0010,.00055,.00016],.73,5)


def adult(pose,base,clothes,hair,beard):
    fig=Figure()
    part=base.parts["SuperHero_Male"]
    p=part["POSITION"]; tr=part["tri"]
    show=((abs(p[:,0])<.14)&(p[:,1]>1.48))|((abs(p[:,0])>.44)&(p[:,1]>1.30))
    fig.add("skin",pose.skin(part,skin(p)),tr[np.all(show[tr],axis=1)],part["TEXCOORD_0"])
    for name,part in [("eyes",base.parts["Eyes"]),("brows",base.parts["Eyebrows"]),("hair",hair.parts["Hair_Buzzed"])]:
        fig.add(name,pose.skin(part,skin(part["POSITION"])),part["tri"],part["TEXCOORD_0"])
    for orig,name in [("Body","shirt"),("Arms","sleeves"),("Legs","breeches"),("Feet","boots")]:
        part=clothes.parts["Male_Peasant_"+orig]
        shaped=skin(part["POSITION"])
        # A deep squat shortens the shirt at its lower front. Keep the
        # edge of the linen from passing through the planted knee.
        final=pose.skin(part,shaped)
        if name=="shirt":
            loose=np.clip((1.05-shaped[:,1])/.19,0,1)*np.clip((shaped[:,2]+.08)/.2,0,1)
            final[:,1]+=.018*loose
        fig.add(name,final,part["tri"],part["TEXCOORD_0"])
    beard.dress(fig,pose)
    return fig


def wear_images(tmp):
    rng=np.random.default_rng(7022)
    for key,file,size in [("skin","T_Superhero_Male_Dark_1K.png",512),("eyes","T_Eye_Brown.png",128),
                          ("hair","T_Hair_1_BaseColor_1K.png",192)]:
        with Image.open(SOURCE/file) as im:
            im=im.convert("RGB");im.thumbnail((size,size),Image.Resampling.LANCZOS)
            im.save(tmp/(key+".png"))
    with Image.open(SOURCE/"T_Peasant_BaseColor_1K.png") as im:
        orig=np.asarray(im.convert("L").resize((384,384),Image.Resampling.LANCZOS),float)
        low,high=np.quantile(orig,[.12,.94])
        tex=np.clip(171+(orig-low)/(high-low)*76,120,254)
        yy,xx=np.mgrid[:384,:384]; warp=(np.cos(xx*1.7)+np.cos(yy*2.0))*1.4
        Image.fromarray(np.uint8(np.clip(tex+warp,0,255))).save(tmp/"linen.png")
    y,x=np.mgrid[:160,:160]
    def field(n):
        return np.asarray(Image.fromarray(rng.integers(0,255,(n,n),dtype=np.uint8)).resize((160,160),Image.Resampling.BICUBIC),float)/255-.5
    leather=227+22*field(18)+17*field(79)+np.sin(.39*x+.09*y+3*field(12))*2.7
    Image.fromarray(np.uint8(np.clip(leather,0,255))).save(tmp/"leather.png")
    nap=216+10*np.sin(.81*x+.45*y+1.7*np.sin(y*.19))+19*field(35)
    Image.fromarray(np.uint8(np.clip(nap,0,255))).save(tmp/"nap.png")
    rock=220+30*field(18)+21*field(88)+11*field(115)
    vein=np.cos((y*.19+x*.063+field(21)*4))
    rock-=np.maximum(0.,vein-.8)*23
    Image.fromarray(np.uint8(np.clip(rock,0,255))).save(tmp/"stone.png")


def slab():
    fig=Figure()
    rng=np.random.default_rng(70011)
    # Broad, finely worn hearth fender. A very shallow bevel catches the
    # firelight; the top stays planar under both of Elna's soles.
    outline=[]
    for i in range(64):
        a=TAU*i/64;cc,ss=math.cos(a),math.sin(a)
        x=.269*math.copysign(abs(cc)**.35,cc);z=.154*math.copysign(abs(ss)**.35,ss)
        x+=rng.uniform(-.0025,.0025);z+=rng.uniform(-.0019,.0019)
        outline.append([x,z])
    rings=[]
    for h,f in [(-.092,.978),(-.079,1.),(-.021,1.),(-.008,.995),(0,.972)]:
        rings.append([V([x*f,h,z*f]) for x,z in outline])
    add_rings(fig,"slab",rings)
    top=[V([0.,0.,0.])]+rings[-1]
    fig.add("slab",top,[(0,1+(i+1)%64,i+1) for i in range(64)],[[p[0]/.55+.5,p[2]/.32+.5] for p in top])
    return fig.surfaces


def main():
    body=Source(SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    peasant=Source(SOURCE/"Male_Peasant.gltf")
    hair=Source(SOURCE/"Hair_Buzzed.gltf")
    beard=Groom(body.parts["SuperHero_Male"])
    marks={"HarlFace":[],"HarlFingers":[],"HeelInShoe":[upper(-1,.27,0).tolist()]}
    with tempfile.TemporaryDirectory(prefix="harl-by-the-hearth-") as folder:
        tmp=Path(folder);(tmp/"project.godot").write_text("config_version=5\n")
        def save(name,thing): (tmp/(name+".json")).write_text(json.dumps(thing,separators=(",",":")))
        for k,name in enumerate(("Figure","OnTheStone","Withdrawn")):
            pose=Harl(body,peasant.parts["Male_Peasant_Feet"],k)
            fig=adult(pose,body,peasant,hair,beard)
            data=fig.surfaces if k==0 else {name:{"p":part["p"],"n":part["n"]} for name,part in fig.surfaces.items()}
            save(name,data)
            # Sample the actual pads and eye line used on this posed body.
            eye=body.parts["Eyes"]; points=pose.skin(eye,skin(eye["POSITION"]))
            marks["HarlFace"].append(points.mean(axis=0).round(6).tolist())
            finger=(pose.contacts["index"]+pose.contacts["middle"])*.5
            marks["HarlFingers"].append(finger.round(6).tolist())
            if k<2:
                origin,rot=shoe_pose(k)
                errors=[np.linalg.norm(pose.contacts[f]-(origin+rot@(lip(-1,a)+V([0,.00155,0]))))
                        for f,a in dict(index=-.49,middle=-1.10,ring=-1.66,pinky=-2.28,thumb=.37).items()]
                print(name,"actual fingertips to leather (mm)",np.round(V(errors)*1000,2),flush=True)
        save("Marks",{key:V(value).ravel().tolist() for key,value in marks.items()});save("Left",shoe(-1));save("Right",shoe(1));save("Stone",slab())
        wear_images(tmp)
        print("Harl at hearth:",marks,flush=True)
        shutil.copy2(HERE/"bake_hearth.gd",tmp/"bake_hearth.gd")
        subprocess.run(["godot","--headless","--path",str(tmp),"--script","res://bake_hearth.gd","--",str(OUT)],check=True)


if __name__=="__main__": main()
