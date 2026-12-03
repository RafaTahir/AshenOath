"""Sculpt and pose ten-year-old Pell on the pillows in her father's kitchen.

The village's neutral CC0 anatomy supplies eyes, hands and continuous skin.
All growth proportions, hair, shift, pallet, pillows and folds are local to Pell.
The drawing is a separate, single sheet that follows the measured grip.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/narrative_props/prologue"))
from author_sella_gate import Figure, Pose, Source, SOURCE, SCALE, UP, FRONT, SIDE, turn, transfer, unit

V = np.asarray
TAU = math.tau
OUT = ROOT / "outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props/greyfen/pell_kitchen_pallet.scn"
ANGLES = np.linspace(0, TAU, 53)


def child(points):
    """New rest landmarks, including a shorter midface, softer jaw and fuller cranium."""
    p = np.atleast_2d(points).astype(float)
    x, y, z = p.T
    h = np.interp(y, [0,.40,.94,1.055,1.291,1.418,1.485,1.55,1.60,1.66,1.74,1.82],
                  [0,.30,.729,.816,.995,1.094,1.148,1.200,1.231,1.279,1.357,1.434])
    head = np.clip((y-1.485)/.070,0,1) * np.clip((.16-abs(x))/.04,0,1)
    cheeks = np.exp(-((y-1.615)/.033)**2)
    chin = np.exp(-((y-1.567)/.024)**2)
    forehead = np.clip((y-1.66)/.08,0,1)
    # The arms and shoulders are narrower independently of the skull. The
    # father's body, adult proportions and finished facial materials are unused.
    width = (.735 + .011*np.clip((abs(x)-.24)/.30,0,1))*(1-head)
    width += (.866 + .062*cheeks - .065*chin + .097*forehead)*head
    front = np.clip((z-.015)/.058,0,1)
    bridge = np.exp(-(x/.021)**2-((y-1.630)/.040)**2)
    face_z = (-.005 - .008*bridge + .004*cheeks - .004*chin)*front
    depth = (z+.024)*(.76*(1-head)+(.883+.083*forehead)*head)-.020
    q = np.column_stack((x*width,h,depth+head*face_z))
    return (q if np.ndim(points)>1 else q[0]) / SCALE


class ChildRig:
    def __init__(self, donor):
        self.parent = donor.parent
        self.pivots = {n:child(p) for n,p in donor.pivots.items()}


class BedsidePose(Pose):
    def __init__(self, donor, rig, aside):
        self.base, self.p, self.at, self.r = rig, rig.pivots, {}, {}
        self.aside = aside
        self.at["pelvis"] = V([-.040,.364,-.165])
        self.r["pelvis"] = turn(SIDE,-.36)
        for joint, pitch, yaw in [("spine_01",-.42,.005), ("spine_02",-.45,.025),
                                  ("spine_03",-.35,.04), ("neck_01",-.12,-.065),
                                  ("Head",.05,-.095)]:
            look = (-.095 if joint == "Head" else -.026) if aside else 0
            self.orient(joint,turn(UP,yaw+look) @ turn(SIDE,pitch-.035*int(aside)))
        self.sheet = V([.111,.661,.114]) if not aside else V([.249,.684,.095])
        self.sheet_basis = turn(UP,-.21 if not aside else -.34) @ turn(FRONT,-.11 if not aside else .045) @ turn(SIDE,-.14)
        skin = donor.parts["Superhero_Female"]
        self.pads = {}
        for digit in ("thumb","index","middle","ring","pinky"):
            key = digit+"_03_l"
            idx = skin["skin"].index(key)
            mask = ((skin["JOINTS_0"] == idx)*skin["WEIGHTS_0"]).sum(1) > .58
            points = child(skin["POSITION"][mask])
            axis = unit(self.p[digit+"_04_leaf_l"]-self.p[key])
            reach = (points-self.p[key])@axis
            tip = points[reach>reach.max()-.004]
            self.pads[digit] = tip.mean(0)
        # Left side margin, with her index behind the page and thumb in front.
        # Pressure is confined to the blank edge even in the held-aside pose.
        pinch = self.sheet + self.sheet_basis @ V([-.088,.003,0.])
        palm = transfer(SIDE, UP, [.62,.69,.37], [-.35,.63,-.68])
        grasp = (self.pads["index"]+self.pads["thumb"])*.5
        hand_end = pinch - .83*SCALE*palm@(grasp-self.p["hand_l"])
        self.limb("upperarm","lowerarm","hand","l",hand_end,[.83,-.52,-.64])
        self.orient("hand_l",palm)
        # A child's reach determines the actual paper mark. The animation does
        # not stretch her forearm if the desired guiding position is farther.
        self.sheet += self.origin("hand_l")-hand_end
        for digit,edge in [("thumb",[-.088,-.003,.0019]),("index",[-.087,.009,-.0018]),
                           ("middle",[-.090,-.007,-.0038]),("ring",[-.103,-.014,-.009]),
                           ("pinky",[-.110,-.017,-.016])]:
            names = [digit+"_0"+str(i)+"_l" for i in (1,2,3)]
            for i,b in enumerate(names):
                self.orient(b,self.rotation(self.base.parent[b]) @ turn(FRONT,-[.23,.30,.24][i]))
            self.fit_pad(names,self.pads[digit],self.sheet + self.sheet_basis@V(edge))
            if digit=="thumb":
                self.sheet=self.place(names[-1],self.pads[digit])-self.sheet_basis@V(edge)
        self.limb("upperarm","lowerarm","hand","r",[-.142,.536,-.025],[-.83,-.38,-.35])
        self.orient("hand_r",transfer(-SIDE,UP,[.78,-.28,.56],[-.14,.84,.49]))
        for digit in ("index","middle","ring","pinky","thumb"):
            for i,a in enumerate((.14,.27,.24)):
                b=digit+"_0"+str(i+1)+"_r"
                self.orient(b,self.rotation(self.base.parent[b]) @ turn(FRONT,a))

    def fit_pad(self,joints,pad,wanted):
        for _ in range(48):
            for i in (2,1,0):
                pivot=self.origin(joints[i])
                a,b=unit(self.place(joints[-1],pad)-pivot),unit(wanted-pivot)
                axis=np.cross(a,b)
                if np.linalg.norm(axis)<1e-8: continue
                rotate=turn(axis,min(.21,math.acos(np.clip(a@b,-1.,1.))))
                previous=[self.rotation(n).copy() for n in joints[i:]]
                for n,old in zip(joints[i:],previous):
                    self.r[n]=rotate@old
                    self.at.pop(n,None)

    def cloth(self,bone,xyz):
        return self.place(bone,child(xyz))


def anatomy(fig, pose, donor):
    skin = donor.parts["Superhero_Female"]
    p,tri=skin["POSITION"],skin["tri"]
    face=(abs(p[:,0])<.125) & (p[:,1]>1.465)
    fingers=(abs(p[:,0])>.544) & (p[:,1]>1.28)
    sculpt = getattr(pose,"face_points",None)
    surface = sculpt(p,"Skin") if sculpt is not None else child(p)
    fig.add("Skin",pose.skin(skin,surface),tri[np.all((face|fingers)[tri],axis=1)],skin["TEXCOORD_0"])
    for source,mat in (("Eyes","Eyes"),("Eyebrows","Brows")):
        part=donor.parts[source]
        surface = sculpt(part["POSITION"],mat) if sculpt is not None else child(part["POSITION"])
        fig.add(mat,pose.skin(part,surface),part["tri"],part["TEXCOORD_0"])
    # A shoulder-seamed shift with room through the chest. The damp, sliding
    # blanket is outside the shift, leaving one fully dressed shoulder visible.
    levels=[(1.005,.154,.107),(1.110,.145,.111),(1.280,.149,.113),
            (1.377,.174,.108),(1.415,.164,.087),(1.463,.075,.065),(1.480,.061,.061)]
    rows=[]
    for y,rx,rz in levels:
        row=[]
        for a in ANGLES:
            w=.004*math.cos(12*a+.7*y)
            q=[(rx+w)*math.sin(a),y,-.025+(rz+w)*math.cos(a)]
            row.append(pose.cloth("spine_03" if y>1.25 else "spine_01",q))
        rows.append(row)
    fig.rings("Shift",rows,4)
    fig.cord("LinenFacing",rows[-1],[.0033]*len(ANGLES),.7,6)
    for s,sign in [("l",1),("r",-1)]:
        rings=[]
        for x,radius in [(.125,.070),(.17,.071),(.22,.059),(.28,.054),(.34,.053),
                         (.395,.048),(.44,.052),(.49,.042),(.54,.037),(.564,.034)]:
            row=[]
            for a in ANGLES:
                edge=radius+.004*math.sin(7*a+3*x)
                q=[sign*x,1.418+edge*math.cos(a),-.054+edge*.91*math.sin(a)]
                if x<.34: pt=pose.cloth("upperarm_"+s,q)
                elif x>.44: pt=pose.cloth("lowerarm_"+s,q)
                else:
                    f=np.clip((x-.34)/.10,0,1)
                    pt=(1-f)*pose.cloth("upperarm_"+s,q)+f*pose.cloth("lowerarm_"+s,q)
                row.append(pt)
            rings.append(row)
        fig.rings("Shift",rings if sign==1 else rings[::-1],3)
        fig.cord("LinenFacing",rings[-1],[.0031]*len(ANGLES),.8,6)


def hair(fig,pose,donor):
    # Fit the scalp first; its free length falls back into her pillow. One
    # side is flattened behind an ear, the other has escaped across the temple.
    skin=donor.parts["Superhero_Female"]
    p=skin["POSITION"]
    tri=skin["tri"]; tri=tri[np.all((p[tri,1]>1.51)&(np.abs(p[tri,0])<.13),axis=1)]
    a,b,c=p[tri].transpose(1,0,2)
    ab,ac=b-a,c-a
    origin=V([0.,1.675,-.015]); off=origin-a; qvec=np.cross(off,ab)
    numerator=(ac*qvec).sum(1)
    # The contact on her original scalp is identical for each facial pose.
    # Cut that surface once; the same child's head then carries it in each pose.
    if not hasattr(donor,"pell_scalp"): donor.pell_scalp={}
    def surface(angle,t):
        key=(float(angle),float(t))
        if key in donor.pell_scalp: return pose.cloth("Head",donor.pell_scalp[key])
        front,back=max(0.,math.cos(angle)),max(0.,-math.cos(angle))
        length=1.77-.49*front+.53*back+.095*math.sin(angle)
        phi=.012+(length-.012)*t
        ray=V([math.sin(phi)*math.sin(angle),math.cos(phi),math.sin(phi)*math.cos(angle)])
        cross=np.cross(ray,ac);det=(ab*cross).sum(1)
        inv=np.divide(1,det,out=np.zeros_like(det),where=np.abs(det)>1.e-9)
        u=(off*cross).sum(1)*inv;v=(qvec@ray)*inv;depth=numerator*inv
        hits=depth[(u>=0)&(v>=0)&(u+v<=1)&(depth>0)]
        radius=max(hits) if len(hits) else 1/np.linalg.norm(ray/V([.089,.091,.104]))
        pt=origin+ray*(radius+.0050+.004*back+.0017*math.sin(8*angle+3*t)**2)
        donor.pell_scalp[key]=pt
        return pose.cloth("Head",pt)
    fig.rings("Hair",[[surface(a,t) for a in ANGLES] for t in np.linspace(1,0,16)],4)
    for i in range(34):
        angle=-math.pi+TAU*(i+.41)/34
        path=[]
        for t in np.linspace(.15,1,13):
            path.append(surface(angle+.19*math.sin(math.pi*t)*math.cos(angle-.3),t))
        side=abs(math.sin(angle));back=max(0.,-math.cos(angle))
        extended=side+.8*back>.56
        if extended:
            drop=.018+.048*side+.041*back
            for t in np.linspace(.15,1,6):
                path.append(path[12]+V([.008*t*math.sin(angle+3*t),-drop*t,-.012*t-.035*back*t]))
        lengths=np.linspace(0,1,len(path))
        fig.cord("HairShade" if i%4==0 else "Hair",path,
                 [.0006+.005*(max(0,math.sin(math.pi*t))**.67) for t in lengths],.56,7)


def quilt(fig,pose):
    # A soft wool lap with the shape of her bent knees beneath it. The broad
    # folds continue round the front of the shirt into a slipping diagonal hem.
    def lap(u,t):
        z=-.14+1.03*t
        mid=.37+.140*math.exp(-((t-.44)/.24)**2)+.078*math.exp(-((t-.91)/.09)**2)
        width=.240+.046*math.sin(math.pi*t)+.020*t
        y=mid-(.100+.072*t)*abs(u)**2.4+.012*math.sin(11*u+.6*t)*(.24+.76*abs(u))
        return V([-.025+u*width,y,z+.024*math.sin(math.pi*t)*u])
    ugrid=np.linspace(-1,1,43)
    fig.rings("Coverlet",[[lap(u,t) for u in ugrid] for t in np.linspace(0,1,34)],5)
    for t0 in (.74,.77,.938):
        fig.rings("Selvedge",[[lap(u,t)+V([0,.0008,0]) for u in ugrid]
                              for t in (t0,t0+.009)],4)
    def wrap(a,t):
        sine,cosine=math.sin(a),math.cos(a)
        bottom=V([-.040+.232*sine,.342+.025*cosine,-.161+.222*cosine])
        drop=(.045 if pose.aside else .023)*max(0,sine)
        y=1.329-.119*sine-.037*cosine-drop
        top=pose.cloth("spine_03",[(.178+.018*max(0,-sine))*sine,y,-.025+.142*cosine])
        return (1-t)*bottom+t*top+V([.014*sine,-.024,.015*cosine])*math.sin(math.pi*t)*(1+.33*math.sin(9*a+4*t))
    fig.rings("Coverlet",[[wrap(a,t) for a in ANGLES] for t in np.linspace(0,1,20)],5)
    fig.cord("Selvedge",[wrap(a,1.) for a in ANGLES],[.0035]*len(ANGLES),.77,6)


def cushion(fig,name,centre,half,angle,dent,edge_name):
    # Squared ticking, raised corners and a shallow weight depression along
    # the face of each separate pillow. The top two pillows prop her back.
    rot=turn(SIDE,angle)
    def surface(a,v):
        s,c=math.sin(a),math.cos(a)
        radial=max(.001,abs(math.cos(v)))**.45
        x=math.copysign(abs(s)**.48,s)*radial
        z=math.copysign(abs(c)**.48,c)*radial
        y=math.copysign(abs(math.sin(v))**.62,math.sin(v))
        upper=max(0,y)
        y-=dent*upper*math.exp(-((x+.12)/.47)**2-((z-.07)/.63)**2)
        wrinkles=.014*math.cos(11*a+3*v)*radial**3
        point=V(half)*[x*(1+wrinkles),y,z*(1+wrinkles)]
        return V(centre)+rot@point
    fig.rings(name,[[surface(a,v) for a in ANGLES] for v in np.linspace(-1.564,1.564,21)],3)
    fig.cord(edge_name,[surface(a,0.) for a in ANGLES],[.0029]*len(ANGLES),.9,6)


def furnishings(fig):
    cushion(fig,"Pallet",[-.025,.185,.110],[.395,.135,.865],0,.20,"LinenFacing")
    cushion(fig,"Pillow",[-.040,.414,-.398],[.323,.104,.293],.72,.36,"LinenFacing")
    cushion(fig,"Pillow",[-.047,.581,-.448],[.251,.086,.231],.96,.39,"LinenFacing")


def images(path):
    with Image.open(SOURCE/"T_Superhero_Female_Dark_BaseColor_1K.png") as image:
        skin=image.convert("RGB").resize((512,512),Image.Resampling.LANCZOS)
        skin=Image.blend(skin,skin.filter(ImageFilter.GaussianBlur(1.45)),.55)
        skin.save(path/"skin.png")
    with Image.open(SOURCE/"T_Eye_Brown.png") as image:
        image.convert("RGB").resize((160,160),Image.Resampling.LANCZOS).save(path/"eyes.png")
    y,x=np.mgrid[:128,:128]
    rng=np.random.default_rng(737)
    weave=235+3.7*np.cos(TAU*x/4.0)+3.1*np.cos(TAU*y/6.4)+2*np.sin(TAU*(x+y)/12.8)+rng.normal(0,1.3,x.shape)
    Image.fromarray(np.uint8(np.clip(weave,0,255))).save(path/"weave.png")


def main():
    source=Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    rig=ChildRig(source)
    with tempfile.TemporaryDirectory(prefix="greyfen-pell-") as folder:
        path=Path(folder)
        (path/"project.godot").write_text("config_version=5\n")
        marks={}
        for name,aside in [("Looking",False),("Keeping",True)]:
            pose=BedsidePose(source,rig,aside)
            fig=Figure()
            anatomy(fig,pose,source)
            hair(fig,pose,source)
            quilt(fig,pose)
            part=fig.surfaces if not aside else {key:{"p":row["p"],"n":row["n"]} for key,row in fig.surfaces.items()}
            (path/(name+".json")).write_text(json.dumps(part,separators=(",",":")))
            marks[name]={"position":pose.sheet.tolist(),"axes":pose.sheet_basis.T.tolist()}
        from medicine_pell import write_medicine
        write_medicine(path,source,rig)
        fig=Figure()
        furnishings(fig)
        (path/"Bedding.json").write_text(json.dumps(fig.surfaces,separators=(",",":")))
        (path/"Marks.json").write_text(json.dumps(marks))
        images(path)
        OUT.parent.mkdir(exist_ok=True,parents=True)
        subprocess.run(["godot","--headless","--path",str(path),"--script",str(HERE/"bake_pallet.gd"),"--",str(OUT)],check=True)


if __name__=="__main__":
    main()
