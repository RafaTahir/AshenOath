"""Fit the Greyfen carter and his load poses to the two square barrow shafts.

Run through the Ashen Oath launcher using its art Python. The neutral CC0
anatomy and work clothes are shared with the game's human art pipeline.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/narrative_props/prologue"))
from author_sella_gate import Figure, Pose, Source, SOURCE, SCALE, SIDE, FRONT, UP, turn, transfer, unit

GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
DEST = GAME / "assets/narrative_props/greyfen/gate_carter.res"
V = np.asarray
DIGITS = ("index", "middle", "ring", "pinky", "thumb")


def fingertip(base, side, digit):
    hand = base.parts["SuperHero_Male"]
    distal, leaf = digit+"_03_"+side, digit+"_04_leaf_"+side
    bind = hand["skin"].index(distal)
    skin = ((hand["JOINTS_0"]==bind)*hand["WEIGHTS_0"]).sum(axis=1)
    region = hand["POSITION"][skin>.55]
    direction = unit(base.pivots[leaf]-base.pivots[distal])
    depth = (region-base.pivots[distal])@direction
    return region[depth>depth.max()-.004].mean(axis=0)


class Carter(Pose):
    def __init__(self, base, lift, travel, watch=0.0, loose_head=None, reach=None):
        self.base = base
        self.p = base.pivots
        self.at, self.r = {}, {}
        shoulder_turn = travel * .13
        self.at["pelvis"] = V([.008, .642 + .51*lift + .045*travel, -.095 + .58*travel])
        self.r["pelvis"] = turn(UP, -.046) @ turn(SIDE, .41)
        for bone, angle in (("spine_01", .68), ("spine_02", .96), ("spine_03", 1.11),
                            ("neck_01", .59), ("Head", .39)):
            yaw = -.025 if bone not in ("Head", "neck_01") else -.17 + .28*travel
            if bone in ("Head","neck_01"):
                yaw += .19*watch
                angle += (.155 if bone=="Head" else .045)*watch
            elif bone == "spine_03":
                angle -= .024*watch
            if loose_head is not None and bone in ("Head","neck_01"):
                # First see it tip over the basket, then follow it down the road.
                # Leave the torso bearing on the other hand and both boots planted.
                share = 1. if bone == "Head" else .48
                yaw += (.17 + loose_head*.83)*share
                angle += (.68 if bone == "Head" else .20)*share
            self.orient(bone, turn(UP,yaw) @ turn(SIDE,angle + shoulder_turn))
        for side, sign in (("r",-1), ("l",1)):
            # The stone threshold is under the boots through the whole roll.
            ankle = [sign*.133, .083, -.145 if side=="r" else .076]
            self.limb("thigh","calf","foot",side,ankle,[sign*.12,.03,1.])
            self.orient("foot_"+side, turn(UP,sign*.10))
            if reach is not None and reach[0] == side:
                self.reach_off_shaft(side,sign,reach[1])
            else:
                self.grip(side, sign, lift, travel)

    def reach_off_shaft(self, side, sign, extend):
        # Peel the thumb over the near edge before moving the arm out and down.
        # The falling cabbage is beyond the shaft ends and he never catches it.
        if extend:
            wrist = [.421*sign,.379,.552]
            toward = [.52*sign,-.39,.83]
            dorsal = [.13*sign,.92,.31]
        else:
            wrist = [.297*sign,.461,.420]
            toward = [.81*sign,-.29,.50]
            dorsal = [.28*sign,.95,.09]
        self.limb("upperarm","lowerarm","hand",side,wrist,[.62*sign,-.15,-.74])
        self.orient("hand_"+side,transfer(sign*SIDE,UP,toward,dorsal))
        # The forefinger unfolds first. Leave the last two fingers turned
        # slightly back toward the palm, away from the outside of the rail.
        for digit, bend in (("index",.035),("middle",.085),("ring",.17),("pinky",.24)):
            for joint, share in enumerate((.85,1.,.65),1):
                bone=f"{digit}_0{joint}_{side}"
                self.orient(bone,self.rotation(self.base.parent[bone]) @ turn(FRONT,-sign*bend*share))

    def grip(self, side, sign, lift, travel):
        # A square, 70 mm handle. Native fingertips turn under its flat
        # lower face while the thumb finds the near edge on the other side.
        center = V([.23*sign, .420+lift, .427+travel])
        mat = transfer(sign*SIDE, UP, [sign*.93,-.28,.24], [sign*.24,.95,-.17])
        wrist = "hand_"+side
        middle = "middle_01_"+side
        upper_edge = center + V([sign*.037,.031,0.])
        joint = upper_edge - SCALE * mat @ (self.p[middle]-self.p[wrist])
        self.limb("upperarm","lowerarm","hand",side,joint,[.48*sign,-.08,-.88])
        self.orient(wrist, mat)
        for digit in DIGITS:
            chain = [f"{digit}_0{i}_{side}" for i in (1,2,3)]
            root = self.origin(chain[0]).copy()
            if digit == "thumb":
                target = center+V([-sign*.039,.004,.037])
            else:
                for bone, radians in zip(chain,(.58,.85,.47)):
                    self.orient(bone,self.rotation(self.base.parent[bone]) @ turn(FRONT,-sign*radians))
                target = V([center[0]+sign*(.021 if digit=="pinky" else .011),
                            center[1]-.0375, root[2]+.005])
            self.fit_digit(chain, fingertip(self.base,side,digit), target)

    def fit_digit(self, chain, tip, target):
        for _ in range(24):
            for j in (2,1,0):
                bone = chain[j]
                pivot = self.origin(bone)
                old = unit(self.place(chain[-1],tip)-pivot)
                new = unit(target-pivot)
                axis = np.cross(old,new)
                if np.linalg.norm(axis)<1e-7:
                    continue
                rotate = turn(axis, min(.19, math.acos(np.clip(old@new,-1.,1.))))
                orientations = [self.rotation(n).copy() for n in chain[j:]]
                for n,r in zip(chain[j:],orientations):
                    self.r[n] = rotate @ r
                    self.at.pop(n,None)

    def cap_point(self, p):
        return self.place("Head",p)


class AtTheDoors(Carter):
    def __init__(self, base):
        self.base, self.p = base, base.pivots
        self.at, self.r = {}, {}
        self.at["pelvis"] = V([0.,.854,-.016])
        self.r["pelvis"] = turn(UP,.055)
        for bone, angle in (("spine_01",.045),("spine_02",.10),("spine_03",.12),
                            ("neck_01",.23),("Head",.36)):
            self.orient(bone,turn(UP,-.13 if bone=="Head" else .045) @ turn(SIDE,angle))
        for side,sign in (("r",-1),("l",1)):
            self.limb("thigh","calf","foot",side,[sign*.104,.083,.055 if side=="r" else -.038],
                      [sign*.11,0.,1.])
            self.orient("foot_"+side, turn(UP,sign*.095))
            self.clasp(side,sign)

    def cap_point(self, p):
        local = V(p)-V([0.,1.725,-.015])
        # The soft crown gives where his fingers close around both sides.
        local[0] *= 1.-.095*np.exp(-((local[1]-.035)/.031)**2)
        rotation = turn(FRONT,-.14) @ turn(SIDE,1.50)
        return V([-.009,.971,.158]) + SCALE*rotation@local

    def clasp(self,side,sign):
        targets={}
        for digit,angle,height in (("index",.80,1.765),("middle",.49,1.764),
                                   ("ring",.20,1.755),("pinky",-.11,1.749)):
            targets[digit]=self.cap_point([sign*.106*math.cos(angle)-.007,height,
                                          -.014+.111*math.sin(angle)])
        targets["thumb"]=self.cap_point([sign*.065,1.724,.069])
        wrist="hand_"+side
        dorsal=unit(V([sign*.62,.12,.85]))
        mat=transfer(sign*SIDE,UP,[-sign*.73,.30,.53],dorsal)
        anchor=targets["middle"] - SCALE*mat@(fingertip(self.base,side,"middle")-self.p[wrist])
        self.limb("upperarm","lowerarm","hand",side,anchor,[sign*.68,-.70,-.15])
        self.orient(wrist,mat)
        for digit in DIGITS:
            chain=[f"{digit}_0{i}_{side}" for i in (1,2,3)]
            self.fit_digit(chain,fingertip(self.base,side,digit),targets[digit])


def face_shape(points):
    p = points.copy()
    x,y,z = p.T.copy()
    on_head = (abs(x)<.115)&(y>1.52)
    p[:,0] += on_head*x*(.047*np.exp(-((y-1.630)/.043)**2)-.045*np.exp(-((y-1.565)/.036)**2))
    p[:,2] += on_head*np.clip((z-.008)/.060,0,1)*(
        .006*np.exp(-(x/.025)**2-((y-1.660)/.04)**2)
        -.003*np.exp(-((abs(x)-.035)/.022)**2-((y-1.675)/.015)**2))
    return p


def cap(fig, pose):
    theta = np.linspace(0,math.tau,65)
    rings = []
    for y,rx,rz,slouch in [(1.707,.084,.094,0.),(1.711,.089,.100,0.),
                           (1.727,.090,.103,-.001),(1.732,.098,.108,-.002),
                           (1.745,.104,.114,-.005),(1.770,.108,.111,-.010),
                           (1.796,.095,.093,-.014),(1.815,.072,.069,-.018),
                           (1.827,.039,.039,-.021),(1.832,.001,.001,-.021)]:
        ring=[]
        for a in theta:
            seam = .0010*math.cos(6*a+.30)
            p=[slouch+(rx+seam)*math.cos(a),
               y-.007*math.cos(a)-.004*math.sin(a),
               -.014+(rz+seam)*math.sin(a)]
            ring.append(pose.cap_point(p))
        rings.append(ring)
    fig.rings("cap",rings[2:][::-1],2)
    fig.rings("band",rings[0:3][::-1],2)
    for column in [4,14,24,34,44,54]:
        path=[ring[column] for ring in rings[3:-1]]
        fig.cord("seams",path,np.linspace(.0015,.0008,len(path)),.72,6)
    # A short curved peak shades the eyes without hiding the cheek profile.
    visor=[]
    for depth in [0.,.04,.35,.72,.97,1.]:
        strip=[]
        for a in np.linspace(-1.30,1.30,41):
            reach=math.cos(a/1.31*math.pi/2)**.75
            p=[.092*math.sin(a)*(1.+.12*depth),1.723-.013*abs(math.sin(a))-.012*depth*reach,
               -.014+.102*math.cos(a)+.045*depth*reach]
            strip.append(pose.cap_point(p))
        visor.append(strip)
    fig.rings("peak",visor[::-1])
    fig.cord("band",visor[-1],[.0018]*len(visor[-1]),.78)


def cut(pose, body, peasant, hair):
    fig=Figure()
    skin=body.parts["SuperHero_Male"]
    p=skin["POSITION"]
    tri=skin["tri"]
    keep=((abs(p[:,0])<.14)&(p[:,1]>1.48)) | ((abs(p[:,0])>.43)&(p[:,1]>1.32))
    fig.add("skin",pose.skin(skin,face_shape(p)),tri[np.all(keep[tri],axis=1)],skin["TEXCOORD_0"])
    for name, part in [("eyes",body.parts["Eyes"]),("brows",body.parts["Eyebrows"]),
                       ("hair",hair.parts["Hair_Buzzed"])]:
        fig.add(name,pose.skin(part,face_shape(part["POSITION"])),part["tri"],part["TEXCOORD_0"])
    for part_name, material in (("Body","coat"),("Arms","sleeves"),("Legs","trousers"),("Feet","boots")):
        part=peasant.parts["Male_Peasant_"+part_name]
        fig.add(material,pose.skin(part,part["POSITION"]),part["tri"],part["TEXCOORD_0"])
    cap(fig,pose)
    return fig.surfaces


def images(folder):
    for name,file,limit in (("skin","T_Superhero_Male_Dark_1K.png",512),
                            ("eyes","T_Eye_Brown.png",128),("hair","T_Hair_1_BaseColor_1K.png",192)):
        with Image.open(SOURCE/file) as src:
            im=src.convert("RGB")
            im.thumbnail((limit,limit),Image.Resampling.LANCZOS)
            im.save(folder/(name+".png"))
    with Image.open(SOURCE/"T_Peasant_BaseColor_1K.png") as src:
        im=src.convert("L").resize((384,384),Image.Resampling.LANCZOS)
        a=np.asarray(im,dtype=float)
        lo,hi=np.quantile(a,[.10,.94])
        Image.fromarray(np.uint8(np.clip(160+(a-lo)/(hi-lo)*88,112,251))).save(folder/"tailoring.png")
    y,x=np.mgrid[:96,:96]
    grain=np.random.default_rng(223).normal(0,1.8,(96,96))
    wool=226+4*np.cos(math.tau*(x+y)/6)+2.8*np.cos(math.tau*(x-y)/8)+grain
    Image.fromarray(np.uint8(np.clip(wool,0,255))).save(folder/"wool.png")


def main():
    body=Source(SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    peasant=Source(SOURCE/"Male_Peasant.gltf")
    hair=Source(SOURCE/"Hair_Buzzed.gltf")
    poses=[("Rest",0.,0.,0.),("InRut",-.028,0.,0.),("Braced",.060,0.,0.),
           ("Rolled",0.,.18,0.),("RaisedAndRolled",.060,.18,0.),("WatchTheWheel",0.,0.,1.),
           ("CapInHands",0.,0.,0.)]
    loose_looks={"LookDownRoad":0.,"LookDownLeft":1.,"LookDownRight":-1.}
    # The basket lands on the road side, beside his right-hand shaft.
    loose_hands={"LooseRight":("r",False),"MissRight":("r",True)}
    for name in (*loose_looks,*loose_hands):
        poses.append((name,-.028,0.,0.))
    with tempfile.TemporaryDirectory(prefix="ashen-gate-carter-") as tmp:
        work=Path(tmp)
        (work/"project.godot").write_text("config_version=5\n")
        for name, lift, travel, watch in poses:
            pose=AtTheDoors(body) if name=="CapInHands" else Carter(
                body,lift,travel,watch,loose_looks.get(name),loose_hands.get(name))
            if name=="InRut":
                eye=body.parts["Eyes"]
                center=pose.skin(eye,eye["POSITION"]).mean(axis=0)
                (work/"gaze.json").write_text(json.dumps(center.tolist()))
            parts=cut(pose,body,peasant,hair)
            if name!="Rest":
                parts={key:{"p":s["p"],"n":s["n"]} for key,s in parts.items()}
            (work/(name+".json")).write_text(json.dumps(parts,separators=(",",":")))
        images(work)
        DEST.parent.mkdir(parents=True,exist_ok=True)
        subprocess.run(["godot","--headless","--path",str(work),"--script",str(HERE/"bake_carter.gd"),
                        "--",str(DEST)],check=True)


if __name__=="__main__":
    main()
