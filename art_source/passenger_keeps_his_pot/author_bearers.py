"""Two ordinary passengers lower the old man's own chair, one on each side.

All placements use metres in the unmodified Chair_1.gltf coordinate system.
The pot, chair and seated passenger are separate assets. Only the bearers
are baked here. SetDown is an absolute pose with their boots still planted.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl
sys.path.insert(0,str(ROOT/"art_source/tor_weighs_the_wire"))
from fit_pinch import turn,unit
sys.path.insert(0,str(ROOT/"art_source/tor_at_the_yew"))
from author_tor_hand import align,Body

X,Y,Z=np.eye(3)
DIGITS=("thumb","index","middle","ring","pinky")
LIFT=.04


def document(path):
    info=json.loads(path.read_text())
    return info,(path.parent/info['buffers'][0]['uri']).read_bytes()


class Timber:
    def __init__(self):
        info,binary=document(GAME/"assets_external/environment/props/Chair_1.gltf")
        prim=info["meshes"][0]["primitives"][0]
        p=np.array(gl._accessor(info,binary,prim["attributes"]["POSITION"]))
        ids=np.array(gl._accessor(info,binary,prim["indices"]),int).reshape(-1,3)
        raw=p[ids]
        self.rails={}
        self.posts={}
        for side in (-1,1):
            outer=np.all(raw[:,:,0]*side>.19,axis=1)
            rail=raw[outer&(raw[:,:,1].min(1)>.38)&(raw[:,:,1].max(1)<.47)]
            # Only the two longitudinal rails run under the middle of the seat.
            self.rails[side]=rail
            self.posts[side]=raw[outer&(raw[:,:,2].max(1)<-.19)&(raw[:,:,1].max(1)>.55)]

    @staticmethod
    def section(tris,axis,at):
        points=[]
        for tri in tris:
            for a,b in zip(tri,np.roll(tri,-1,axis=0)):
                if (a[axis]-at)*(b[axis]-at)<=0 and abs(b[axis]-a[axis])>1e-9:
                    points.append(a+(b-a)*((at-a[axis])/(b[axis]-a[axis])))
        return np.unique(np.round(points,8),axis=0)

    def contact(self,side,z,digit):
        points=self.section(self.rails[side],2,z)
        # Interpolate the two true lower corners, retaining their fitted height.
        floor=points[points[:,1]<.405]
        floor=floor[np.argsort(side*floor[:,0])]
        a,b=floor[0],floor[-1]
        if digit=="thumb":
            outside=points[side*points[:,0]>side*b[0]-.001]
            lo,hi=outside[outside[:,1].argmin()],outside[outside[:,1].argmax()]
            return lo+.40*(hi-lo)
        frac={"index":.44,"middle":.34,"ring":.39,"pinky":.55}[digit]
        return a+(b-a)*frac

    def post(self):
        pts=self.section(self.posts[1],1,.874)
        exterior=pts[pts[:,0]>pts[:,0].max()-.0019]
        return (exterior.min(0)+exterior.max(0))*.5


class Passenger:
    def __init__(self,label,side):
        self.label=label;self.side=side;self.inside="l" if side<0 else "r"
        path=GAME/f"assets_external/characters_universal/runtime/Villager_{label}_Atlas.gltf"
        doc,binary=document(path);sel=doc["meshes"][0]["primitives"][0]
        self.attrs={k:np.asarray(gl._accessor(doc,binary,a)) for k,a in sel["attributes"].items()}
        self.i=np.array(gl._accessor(doc,binary,sel["indices"]),int).reshape(-1,3)
        skin=doc["skins"][0];self.names=[doc["nodes"][i]["name"] for i in skin["joints"]]
        acc=doc["accessors"][skin["inverseBindMatrices"]];view=doc["bufferViews"][acc["bufferView"]]
        inv=np.frombuffer(binary,"<f4",count=acc["count"]*16,offset=view.get("byteOffset",0)+acc.get("byteOffset",0)).reshape(-1,4,4).transpose(0,2,1)
        rest=np.linalg.inv(inv)
        self.parents={doc["nodes"][ch]["name"]:n["name"] for n in doc["nodes"] for ch in n.get("children",[]) if "name" in n and "name" in doc["nodes"][ch]}
        # Preserve fingers and their own joints. The taller woman has leaner
        # shoulders; the compact man wears a shorter, broader traveling coat.
        self.shape=np.array([.968,.974,.97] if side<0 else [1.018,.905,1.024])
        self.xyz=self.attrs["POSITION"]*self.shape
        self.j=self.attrs["JOINTS_0"].astype(int);self.weights=self.attrs["WEIGHTS_0"]
        self.weights=self.weights/np.maximum(self.weights.sum(axis=1,keepdims=True),1e-8)
        self.norm=self.attrs["NORMAL"]/self.shape
        self.norm/=np.maximum(np.linalg.norm(self.norm,axis=1,keepdims=True),1e-8)
        self.p={name:rest[k,:3,3]*self.shape for k,name in enumerate(self.names)}
        self.texture=path.parent/doc["images"][0]["uri"]

    def skin(self,pose):
        xyz=np.zeros_like(self.xyz)
        norm=np.zeros_like(self.norm)
        for i,name in enumerate(self.names):
            w=np.where(self.j==i,self.weights,0).sum(1)
            hot=w>0
            if not np.any(hot):continue
            r=pose.rotation(name)
            xyz[hot]+=w[hot,None]*((self.xyz[hot]-self.p[name])@r.T+pose.origin(name))
            norm[hot]+=w[hot,None]*(self.norm[hot]@r.T)
        norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-8)
        # Below the same ground line, the feet compress at their existing soles.
        xyz[:,1]=np.maximum(xyz[:,1],.00025)
        return xyz,norm

    def cloth_color(self):
        raw=self.attrs["POSITION"];j=self.j;w=self.weights
        col=np.ones_like(raw)
        # A faded road-blue overdress and an earth-red traveling tunic. Cloth
        # and skin share an atlas, so select whole connected garment pieces,
        # leaving hair, eyelids and bare arms their actual native colours.
        parent=np.arange(len(raw))
        def root(a):
            while parent[a]!=a:
                parent[a]=parent[parent[a]];a=parent[a]
            return a
        _,weld=np.unique(raw.round(5),axis=0,return_inverse=True)
        for a,b,c in weld[self.i]:
            u=root(a);parent[root(b)]=parent[root(c)]=u
        label=np.array([root(a) for a in weld])
        for k in np.unique(label):
            ids=np.flatnonzero(label==k);p=raw[ids];lo=p.min(0);hi=p.max(0)
            width=hi[0]-lo[0]
            if lo[1]>.88 and hi[1]<1.565 and width>.27 and lo[0]<-.065 and hi[0]>.065:
                tint=np.array([.68,.79,.92] if self.side<0 else [.95,.72,.55])
                col[ids]=tint
            elif lo[1]<.46 and hi[1]<1.15 and width>.15:
                col[ids]=np.array([.79,.81,.77] if self.side<0 else [.78,.80,.73])
        return col


class Grip:
    def __init__(self,person,rail):
        self.b=person;self.side=person.side
        self.arm=person.inside
        self.sign=1 if self.arm=="l" else -1
        self.target={};self.data={};self.coeff={}
        self.z=.085 if self.side<0 else -.075
        # The hand comes down outside the seat. Flexing toward the palm wraps
        # the four actual finger pulps up against the lower timber face.
        self.basis=align(X*self.sign,Y,unit(np.array([.045*self.side,-.993,.099])),unit(np.array([self.side,.04,-.12])))
        self.wrist=person.p["hand_"+self.arm]
        for k,d in enumerate(DIGITS):
            z=self.z+[.028,-.020,-.001,.019,.038][k]
            self.target[d]=rail.contact(self.side,z,d)
            ids=[person.names.index(f"{d}_0{i}_{self.arm}") for i in (1,2,3)]
            leaf=person.names.index(f"{d}_04_leaf_{self.arm}")
            pivots=np.array([person.p[person.names[j]] for j in ids])
            tip=unit(person.p[person.names[leaf]]-pivots[-1])
            candidates=np.flatnonzero(np.where(np.isin(person.j,[ids[-1],leaf]),person.weights,0).sum(1)>.97)
            length=(person.xyz[candidates]-pivots[-1])@tip
            region=candidates[length>=np.quantile(length,.44)]
            pulp=unit(np.array([self.sign*.24,-.96,.07]) if d!="thumb" else np.array([self.sign*.65,.10,-.71]))
            pin=region[np.argmax(person.norm[region]@pulp+.17*((person.xyz[region]-pivots[-1])@tip)/.022)]
            seed=np.zeros((3,3))
            if d=="thumb": seed[:,2]=[-self.sign*.09,-self.sign*.14,-self.sign*.15]
            else: seed[:,2]=-self.sign*np.array([.58,.98,.58])
            self.data[d]=(pivots,person.xyz[pin],person.norm[pin],seed,ids)
            self.coeff[d]=seed.copy()
        origins=[self.digit(d,self.coeff[d],np.zeros(3))[0] for d in DIGITS]
        self.wanted=np.mean([self.target[d]-point for d,point in zip(DIGITS,origins)],axis=0)
        self.solve(rail)

    def digit(self,d,angle,wrist):
        pivots,pad,normal,_,_=self.data[d]
        r=np.eye(3);p=pivots[0].copy()
        for i,rv in enumerate(angle):
            if i:p=p+r@(pivots[i]-pivots[i-1])
            r=r@turn(rv)
        return wrist+self.basis@(p+r@(pad-pivots[-1])-self.wrist),self.basis@r@normal

    def solve(self,rail):
        # Alternating five independent native joint chains with their shared
        # wrist keeps the grip physically consistent as the carrier lowers.
        wrist=self.wanted.copy()
        for sweep in range(9):
            for d in DIGITS:
                seed=self.data[d][3]
                norm=-self.side*X if d=="thumb" else Y
                def residual(coeff):
                    p,n=self.digit(d,coeff.reshape(3,3),wrist)
                    return np.r_[p-self.target[d],.0075*(n-norm),.00062*(coeff-seed.ravel())]
                c=self.coeff[d].ravel().copy();err=residual(c)
                for _ in range(38):
                    jac=np.column_stack([(residual(c+h)-err)/.00008 for h in np.eye(9)*.00008])
                    st=np.linalg.solve(jac.T@jac+1.2e-7*np.eye(9),-jac.T@err)
                    st*=min(1.,.17/max(np.linalg.norm(st),1e-8))
                    candidate=residual(c+st)
                    if np.linalg.norm(candidate)>np.linalg.norm(err):
                        st*=.25;candidate=residual(c+st)
                    if np.linalg.norm(candidate)>=np.linalg.norm(err):break
                    c+=st;err=candidate
                    if np.linalg.norm(st)<.00005:break
                self.coeff[d]=c.reshape(3,3)
            misses=[self.target[d]-self.digit(d,self.coeff[d],wrist)[0] for d in DIGITS]
            wrist+=.78*np.mean(misses,axis=0)
        self.wanted=wrist


class Stance(Body):
    def __init__(self,b,grip,chair,raised):
        self.p=b.p;self.parents=b.parents;self.rots={};self.at={}
        side=b.side;lift=LIFT if raised else 0.
        front=unit(np.array([-.24*side,0,.971]))
        lateral=unit(np.cross(Y,front))
        self.root=align(Z,Y,front,Y)
        pelvic=np.array([side*(.570 if side<0 else .584),(.538 if side<0 else .574)+lift*.89, -.20 if side<0 else -.425])
        self.offset=pelvic-self.root@self.p["pelvis"]
        self.at["pelvis"]=pelvic;self.rots["pelvis"]=align(Y,X,unit(.34*front+Y),lateral)
        for n,pitch in (("spine_01",.70),("spine_02",.91),("spine_03",1.03)):
            self.orient(n,align(Y,X,unit(Y+(pitch+(.0 if raised else .028))*front),lateral))
        # Each looks at the person helping, or the chair they are setting down.
        gaze=unit(np.array([-.51*side,-.33,.67])) if side<0 else unit(np.array([-.665,-.21,.64]))
        self.orient("neck_01",align(Z,Y,unit(.52*front+.48*gaze-.15*Y),Y))
        self.orient("Head",align(Z,Y,gaze,Y+.035*side*lateral))
        for code,sign in (("l",1),("r",-1)):
            depth=.140 if sign==side else -.071
            ankle=pelvic+.112*sign*lateral+depth*front
            ankle[1]=b.p["foot_"+code][1]+.003
            toe=unit(front+.115*sign*lateral)
            self.leg(code,ankle,unit(front+.18*sign*lateral),lateral,toe)
        work=b.inside;other="r" if work=="l" else "l"
        goal=grip.wanted+Y*lift
        self.limb("upperarm_"+work,"lowerarm_"+work,"hand_"+work,goal,
                  unit(side*lateral*.6-front*.92-Y*.18))
        self.orient("hand_"+work,grip.basis)
        self.marks={}
        for d in DIGITS:
            for i,angle in enumerate(grip.coeff[d]):
                n=f"{d}_0{i+1}_{work}"
                self.orient(n,self.rotation(self.parents[n])@turn(angle))
            self.marks[d]=self.place(f"{d}_03_{work}",grip.data[d][1])
        if side>0:
            # The far palm steadies the existing rear post on its outer face.
            # It stays on it behind his shoulder, clear of the pot and lap.
            post=chair.post()+lift*Y
            self.post_hand(b,other,post)
        else:
            # Her outer arm remains free for balance, just outside her thigh.
            support=self.origin("thigh_"+other)-.08*Y+front*.127+side*.077*lateral
            self.limb("upperarm_"+other,"lowerarm_"+other,"hand_"+other,support,
                      unit(side*lateral-front*.55))
            sign=-1 if other=="r" else 1
            self.orient("hand_"+other,align(sign*X,Y,unit(-Y+.44*front),side*lateral))
            for d in DIGITS:
                for i,angle in enumerate((.18,.32,.21),1):
                    n=f"{d}_0{i}_{other}";self.orient(n,self.rotation(self.parents[n])@turn(-sign*angle*Z))
        self.marks["shoulder"]=self.origin("upperarm_"+work)
        self.marks["wrist"]=self.origin("hand_"+work)
        self.marks["eyes"]=(self.origin("Face_Eye_L")+self.origin("Face_Eye_R"))*.5+self.rotation("Head")@Z*.012

    def post_hand(self,b,hand,post):
        sign=1 if hand=="l" else -1
        q=align(sign*X,Y,unit(.976*Y-.218*Z),X)
        b0=b.names.index("hand_"+hand);source=b.p["hand_"+hand]
        ids=np.flatnonzero(np.where(b.j==b0,b.weights,0).sum(1)>.8)
        rel=(b.xyz[ids]-source)@q.T
        # Capture a point on the actual heel of the palm facing the post.
        depth=np.quantile(rel[:,1],.60)
        chosen=np.argmin(rel[:,0]+.53*abs(rel[:,1]-depth)+.34*abs(rel[:,2]))
        at=ids[chosen]
        # Tiny clearance on the very edge of the timber avoids embedding the
        # palm heel as the chair moves down.
        wrist=post+.0003*X-rel[chosen]
        self.limb("upperarm_"+hand,"lowerarm_"+hand,"hand_"+hand,wrist,
                  unit(X*.48-Z*.90-.17*Y))
        self.orient("hand_"+hand,q)
        for d in DIGITS:
            for i,angle in enumerate((-.024,-.018,-.012),1):
                n=f"{d}_0{i}_{hand}";self.orient(n,self.rotation(self.parents[n])@turn(sign*angle*Z))
        self.marks["post_palm"]=self.place("hand_"+hand,b.xyz[at])


def write(path,label,a,kind):
    np.asarray(a,dtype=kind).tofile(path/(label+".bin"))


def scarf(b,pose):
    # Soft short wool at the second traveler's throat, following his native
    # neck and shoulders. There is no badge, uniform or shared journey mark.
    p=[];uv=[];faces=[];angles=np.linspace(0,math.tau,49)
    native=b.p["neck_01"]
    for k,(dy,rx,rz) in enumerate(((-.047,.080,.066),(-.033,.083,.069),(-.011,.070,.060),(.015,.060,.055),(.022,.061,.054))):
        for j,a in enumerate(angles):
            folds=.0018*math.cos(5*a+.7*k)
            raw=native+np.array([(rx+folds)*math.sin(a),dy-.012*max(0.,math.cos(a))+.005*math.sin(2*a),(.010+(rz+folds)*math.cos(a))])
            p.append(pose.place("neck_01",raw));uv.append([j/8.,k*.29])
            if k and j:
                n=len(p)-1;faces.extend(((n-50,n-49,n),(n-50,n,n-1)))
    # One short tucked end overlaps the front, and doesn't cross either arm.
    for k in range(9):
        for j in range(6):
            frac=k/8.;s=j/5.
            raw=native+np.array([.030+.045*frac+(s-.5)*(.040-.018*frac),
                -.030-.093*frac+.004*math.sin(math.pi*s),.062+.024*frac+.003*math.sin(math.pi*s)])
            p.append(pose.place("spine_03",raw));uv.append([s*2.,frac*3.])
            if k and j:
                n=len(p)-1;faces.extend(((n-7,n-6,n),(n-7,n,n-1)))
    p=np.asarray(p);faces=np.asarray(faces)
    normals=np.zeros_like(p);a,c,d=p[faces].transpose(1,0,2);area=np.cross(c-a,d-a)
    for j in range(3):np.add.at(normals,faces[:,j],area)
    normals/=np.maximum(1e-10,np.linalg.norm(normals,axis=1,keepdims=True))
    return p,normals,np.asarray(uv),faces[:,::-1]


def bake():
    chair=Timber();meta={};sections=[]
    with tempfile.TemporaryDirectory(prefix="ashen-two-passengers-") as tmp:
        path=Path(tmp)
        for label,side in (("Female",-1),("Male",1)):
            b=Passenger(label,side);grip=Grip(b,chair)
            up=Stance(b,grip,chair,True);down=Stance(b,grip,chair,False)
            for phase,stance,lift in (("lifted",up,LIFT),("down",down,0.)):
                for key,pos in stance.marks.items(): meta[("left" if side<0 else "right")+"_"+key+"_"+phase]=pos.round(7).tolist()
                if side>0 and np.linalg.norm(stance.marks["post_palm"]-chair.post()-lift*Y)>.002:
                    raise ValueError(f"Outer palm cannot steady the native chair upright at {chair.post()} from {stance.marks['post_palm']}")
                for d in ("thumb","index","middle"):
                    gap=np.linalg.norm(stance.marks[d]-(grip.target[d]+Y*lift))
                    if gap>.003:
                        raise ValueError(f"{label} {phase} {d} is {gap*1000:.2f}mm off the actual rail")
            positions,normals=b.skin(up);final,normal_down=b.skin(down)
            for field,array in (("p",positions),("n",normals),("d",final),("dn",normal_down),
                                ("uv",b.attrs["TEXCOORD_0"]),("color",b.cloth_color())):
                write(path,label+field,array,"<f4")
            write(path,label+"i",b.i[:,::-1],"<i4")
            im=Image.open(b.texture).convert("RGB");im.thumbnail((640,640),Image.Resampling.LANCZOS);im.save(path/(label+".png"))
            sections.append(label)
            if side>0:
                p,n,uv,i=scarf(b,up);end,en,_,_=scarf(b,down)
                for k,a in (("p",p),("n",n),("d",end),("dn",en),("uv",uv),("color",np.ones_like(p))):
                    write(path,"RoadWool"+k,a,"<f4")
                write(path,"RoadWooli",i,"<i4");sections.append("RoadWool")
        (path/"figure.json").write_text(json.dumps({"parts":sections,"marks":meta}))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),"--script",
                        str(HERE/"bake_bearers.gd"),"--",tmp],check=True)


if __name__=="__main__":
    bake()
