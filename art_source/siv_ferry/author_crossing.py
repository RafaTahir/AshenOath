"""Fit Siv's Greyfen figure to her shoulder yoke and her father's coat.

The three native poses share the Greyfen face, braid, sleeves and skirt.
Run with the drive launcher's art Python.
"""
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/greyfen_gate_siv"))
from author_siv import DIGITS, FRONT, SIDE, UP, SCALE, SOURCE, Figure, Pose, Source, dress, hair, images, transfer, turn, unit

V = np.asarray
DEST = ROOT / "outputs/AshenOathTheRoadBetweenCrowns/assets/characters"


class Crossing(Pose):
    def __init__(self, base, clothes, shoulder_height=None):
        self.base, self.p = base, base.pivots
        self.at, self.r = {}, {}
        self.checking = False
        supporting = shoulder_height is not None
        self.at["pelvis"] = V([.012, .862, -.009])
        self.r["pelvis"] = turn(UP, .074 if supporting else -.067)
        for bone,yaw,pitch in [("spine_01",.065,.03),("spine_02",.092,.07),
                               ("spine_03",.115,.092),("neck_01",.21,.105),("Head",.41,.093)]:
            self.orient(bone,turn(UP,yaw if supporting else -.32*yaw) @
                        turn(SIDE,pitch if supporting else -.17*pitch))
        for side,sgn in (("l",1),("r",-1)):
            self.limb("thigh","calf","foot",side,[sgn*.134,.071,.07 if side=="l" else -.072],
                      [sgn*.08,0.,1.])
            self.orient("foot_"+side,turn(UP,sgn*.14))
            self.resting_arm(side,sgn)
        if supporting:
            self.under_the_coat(shoulder_height)
        else:
            shoulder = self.origin("upperarm_r")
            self.seat = V([shoulder[0]+.029,shoulder[1]+.05,shoulder[2]])
            self.seat[1] = self.shoulder_surface(clothes)
            self.take_the_pole()
            self.seat[1] = self.shoulder_surface(clothes)
            self.take_the_pole()

    def resting_arm(self,side,sign):
        self.limb("upperarm","lowerarm","hand",side,[sign*.203,.858,.069], [sign*.62,-.35,-.62])
        self.orient("hand_"+side,transfer(sign*SIDE,UP,[sign*.12,-.982,.142],[sign*.94,.14,.24]))
        for digit in DIGITS:
            for i,bend in enumerate((.15,.27,.18),1):
                bone=f"{digit}_0{i}_{side}"
                self.orient(bone,self.rotation(self.base.parent[bone]) @ turn(FRONT,-sign*bend))

    def release_arm(self,side):
        chain=["upperarm","lowerarm","hand"]+[f"{digit}_0{i}" for digit in DIGITS for i in (1,2,3)]
        for bone in chain:
            self.at.pop(bone+"_"+side,None)
            self.r.pop(bone+"_"+side,None)

    def shoulder_surface(self,clothes):
        # Locate the upper face of the actual shift and sleeve under the
        # shallow centre seat. The polished underside rests on this seam.
        triangles = []
        for key in ("Female_Peasant_Body","Female_Peasant_Arms"):
            part=clothes.parts[key]
            triangles.append(self.skin(part,part["POSITION"])[part["tri"]])
        a,b,c = np.concatenate(triangles).transpose(1,0,2)
        ab,ac=b-a,c-a
        det=ab[:,0]*ac[:,2]-ab[:,2]*ac[:,0]
        det=np.where(abs(det)>1e-9,det,np.nan)
        heights=[]
        for distance in np.linspace(-.06,.07,13):
            point=self.pole_center(distance)
            dx,dz=point[0]-a[:,0],point[2]-a[:,2]
            u,v=(dx*ac[:,2]-dz*ac[:,0])/det,(ab[:,0]*dz-ab[:,2]*dx)/det
            ys=(a[:,1]+u*ab[:,1]+v*ac[:,1])[(u>=0)&(v>=0)&(u+v<=1)]
            ys=ys[(ys>1.0)&(ys<1.56)]
            if len(ys):
                heights.append(ys.max()+.019-(point[1]-self.seat[1]))
        if not heights: raise ValueError("The yoke must bear on Siv's work clothes")
        return max(heights)

    def pole_center(self,t):
        return self.seat+V([-.095*t,.105*t-.065*t*t,.995*t])

    def take_the_pole(self):
        self.release_arm("r")
        center=self.pole_center(.288)
        mat=transfer(-SIDE,UP,[-.943,-.29,-.16],[-.27,.95,-.085])
        joint="middle_01_r"
        knuckle=center+V([-.016,.017,0.])
        wrist=knuckle-SCALE*mat@(self.p[joint]-self.p["hand_r"])
        self.limb("upperarm","lowerarm","hand","r",wrist,[-.65,-.83,-.16])
        self.orient("hand_r",mat)
        body=self.base.parts["Superhero_Female"]
        self.pads={digit:self.pad(body,digit) for digit in DIGITS}
        for digit in DIGITS:
            for i,bend in enumerate((.55,.77,.41),1):
                bone=f"{digit}_0{i}_r"
                self.orient(bone,self.rotation(self.base.parent[bone]) @ turn(FRONT,bend))
            root=self.origin(digit+"_01_r")
            target=center+V([.014,.005,.040]) if digit=="thumb" else V([center[0]-.004,center[1]-.014,root[2]])
            self.reach(digit,target)

    def under_the_coat(self,height):
        self.release_arm("l")
        # These two palm points are the ends of the coat-height blend in
        # the ferry scene. Both boots stay in exactly the same place.
        palm=V([.245,height,.351])
        mat=transfer(SIDE,UP,[.30,-.24,.92],[.10,.97,.22])
        body=self.base.parts["Superhero_Female"]
        ref=self.p["hand_l"]*.39+self.p["middle_01_l"]*.61
        cloud=body["POSITION"]
        palm_region=cloud[(abs(cloud[:,0]-ref[0])<.014)&(abs(cloud[:,2]-ref[2])<.012)&(abs(cloud[:,1]-ref[1])<.027)]
        if len(palm_region):
            ref=ref.copy()
            ref[1]=np.quantile(palm_region[:,1],.14)
        wrist=palm-SCALE*mat@(ref-self.p["hand_l"])
        self.limb("upperarm","lowerarm","hand","l",wrist,[.88,-.37,.04])
        self.orient("hand_l",mat)
        for digit in DIGITS:
            for i,bend in enumerate((.13,.23,.11) if digit!="thumb" else (.09,.12,.09),1):
                bone=f"{digit}_0{i}_l"
                self.orient(bone,self.rotation(self.base.parent[bone]) @ turn(FRONT,-bend))


def carrying_pole(pose):
    fig=Figure()
    # An unloaded ash pole with a broader shoulder bearing, a narrow grip
    # and a shallow worn groove for the sling at each end.
    def section(t):
        belly=.012*math.exp(-(t/.165)**4)
        grooves=.0038*math.exp(-((abs(t)-.623)/.012)**2)
        edge=np.interp(abs(t),[0,.48,.63,.685,.69],[1,1,.92,.78,.58])
        return (.016+belly-grooves)*edge,(.014+.005*math.exp(-(t/.16)**4)-.68*grooves)*edge
    def surface(t,angle):
        rx,ry=section(t)
        return pose.pole_center(t)+V([rx*math.cos(angle),ry*math.sin(angle),.095*rx*math.cos(angle)])
    stations=np.unique(np.r_[np.linspace(-.69,.69,89),[-.635,-.624,-.612,.612,.624,.635]])
    angles=np.linspace(0,math.tau,25)
    fig.rings("ash_stave",[[surface(t,a) for a in angles] for t in stations],2)
    for sign in (-1,1):
        tip=sign*.69
        centre=pose.pole_center(tip)
        ring=[surface(tip,a) for a in angles]
        fig.rings("pale_stave",[ring,[centre+.001*(p-centre) for p in ring]])
        # A short spliced loop hangs at either empty end. No bucket hangs
        # over the passengers or follows the family aboard the lighter.
        loop=[]
        for angle in np.linspace(0,math.tau,41):
            loop.append(pose.pole_center(sign*.622)+V([.0185*math.cos(angle),
                        -.048+.063*math.sin(angle),.009*math.cos(angle+.46)]))
        fig.cord("waist_edge",loop,[.0033]*len(loop),.87,7)
    return fig


def write_surfaces(folder,name,figure,only_pose=False):
    surfaces=figure.surfaces
    if only_pose:
        surfaces={k:{"p":s["p"],"n":s["n"]} for k,s in surfaces.items()}
    (folder/(name+".json")).write_text(json.dumps(surfaces,separators=(",",":")))


def main():
    base=Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    peasant=Source(SOURCE/"Female_Peasant.gltf")
    with tempfile.TemporaryDirectory(prefix="siv-crossing-") as name:
        tmp=Path(name)
        (tmp/"project.godot").write_text("config_version=5\n")
        shutil.copyfile(ROOT/"art_source/greyfen_gate_siv/bake_water_carrier.gd",tmp/"carrier_bake.gd")
        shutil.copyfile(HERE/"bake_crossing.gd",tmp/"bake_crossing.gd")
        for label,height in (("Waiting",None),("CareLow",1.24),("CareHigh",1.48)):
            pose=Crossing(base,peasant,height)
            figure=Figure()
            skin=dress(figure,pose,base,peasant)
            hair(figure,pose,skin)
            write_surfaces(tmp,label,figure,height is not None)
            if height is None: write_surfaces(tmp,"Pole",carrying_pole(pose))
        images(tmp)
        subprocess.run(["godot","--headless","--path",str(tmp),"--script","res://bake_crossing.gd","--",str(DEST)],check=True)


if __name__=="__main__":
    main()
