"""Pell's existing Greyfen likeness holds her original feed bill at the fold window.

The pane's inner face is z=0; the child and both open hands are inside (z<0).
Use the same registered child's face, shirt, hair, skin and coverlet colours
as the two pallet sculptures. Only this waist-up, window-height pose is new.
"""
from pathlib import Path
import json
import math
import shutil
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FAMILY = ROOT / "art_source/greyfen_pell"
sys.path.insert(0, str(FAMILY))
from author_pell import (ANGLES, BedsidePose, ChildRig, Figure, FRONT, SCALE, SIDE,
                         SOURCE, Source, UP, anatomy, child, hair, images, transfer, turn, unit)

V = np.asarray
OUT = ROOT / "outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props/greyfen/pell_shows_the_window.res"
SHEET = V([-.018, 1.141, -.0028])
SHEET_BASIS = turn(FRONT, -.037)


class WindowPose(BedsidePose):
    def __init__(self, donor, rig):
        self.base, self.p, self.at, self.r = rig, rig.pivots, {}, {}
        self.aside = False
        # No pallet is moved. A small forward lean keeps her eyes above the
        # bill while the nearer shoulder accepts some of the blanket's weight.
        self.at["pelvis"] = self.p["pelvis"]*SCALE + V([.021, .002, -.235])
        self.r["pelvis"] = turn(UP, -.042)
        for joint, pitch, yaw, roll in [("spine_01",.035,-.055,.015),("spine_02",.070,-.043,.016),
                                       ("spine_03",.090,-.039,.007),("neck_01",.047,-.091,-.024),
                                       ("Head",.007,-.115,-.026)]:
            self.orient(joint, turn(FRONT,roll) @ turn(UP,yaw) @ turn(SIDE,pitch))
        self.contacts = {}
        self.sheet = SHEET
        self.sheet_basis = SHEET_BASIS
        for suffix, sign in [("l", 1.),("r",-1.)]:
            self._hand(donor, suffix, sign)

    def _pad(self, donor, digit, side):
        skin = donor.parts["Superhero_Female"]
        bone = digit+"_03_"+side
        idx = skin["skin"].index(bone)
        selected = ((skin["JOINTS_0"]==idx)*skin["WEIGHTS_0"]).sum(1)>.60
        points = child(skin["POSITION"][selected])
        axis = unit(self.p[digit+"_04_leaf_"+side]-self.p[bone])
        depth = (points-self.p[bone])@axis
        closed = points[depth>depth.max()-.0032]
        return closed.mean(axis=0)

    def _hand(self, donor, side, sign):
        pads={finger:self._pad(donor,finger,side) for finger in ("thumb","index","middle","ring","pinky")}
        # Pads come up against the reverse of the paper and brush the glass
        # on either side. Only her little thumb tips wrap around the edges.
        # All ten joints belong to the same child's original source anatomy.
        xhand = sign*.087
        high = .017 if side=="l" else -.004
        offsets={"index":(xhand,high+.012,-.0032),
                 "middle":(sign*.096,high+.004,-.0025),
                 "ring":(sign*.102,high-.005,-.0030),
                 "pinky":(sign*.106,high-.017,-.0064),
                 "thumb":(sign*.087,high-.032,.00055)}
        targets={d:SHEET + SHEET_BASIS@V(v) for d,v in offsets.items()}
        wrist = self.p["hand_"+side]
        direction=unit(V([-.30*sign,.90,.33]))
        palm=transfer(SIDE*sign,UP,direction,[.08*sign,.22,-.97])
        target=targets["index"] - SCALE*palm@(pads["index"]-wrist)
        self.limb("upperarm","lowerarm","hand",side,target,[.78*sign,-.76,-.34])
        self.orient("hand_"+side,palm)
        for digit in ("middle","index","ring","pinky","thumb"):
            chain=[digit+"_0"+str(j)+"_"+side for j in [1,2,3]]
            for joint, flex in zip(chain,(.09,.14,.10)):
                self.orient(joint,self.rotation(self.base.parent[joint])@turn(FRONT,-sign*flex))
            self.fit_pad(chain,pads[digit],targets[digit])
            self.contacts[digit+"_"+side] = self.place(chain[-1],pads[digit])


def blanket(fig,pose):
    # Pell's kitchen coverlet is gathered below her armpits, with one corner
    # higher as in her established portrait. The checked hem trails below the sill.
    def edge(a,t,offset=0.):
        sine,cosine=math.sin(a),math.cos(a)
        y=1.338-.078*sine-.050*cosine
        up=pose.cloth("spine_03",[(.162+.021*max(0,-sine))*sine,y,-.026+.131*cosine])
        lower=pose.origin("pelvis")+V([.185*sine,-.135,.133*cosine])
        wave=.007*math.sin(7*a+.8*t)+.004*math.sin(11*a-1.4*t)
        return (1-t)*lower+t*up+V([sine,-.17,cosine])*(offset+wave*(1-t*t))
    fig.rings("Coverlet",[[edge(a,t) for a in ANGLES] for t in np.linspace(0,1,26)],5)
    for row,width in [(.24,.012),(.271,.010),(.958,.014)]:
        fig.rings("Selvedge",[[edge(a,t,.0008) for a in ANGLES] for t in (row,row+width)],4)
    fig.cord("Selvedge",[edge(a,1.) for a in ANGLES],[.003]*len(ANGLES),.75,6)


def main():
    donor=Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    pose=WindowPose(donor,ChildRig(donor))
    figure=Figure()
    anatomy(figure,pose,donor)
    # A fingertip pressing a hard pane flattens a little. Keep that small skin
    # contact behind the pane and keep the picture's middle free of hands.
    skin = figure.surfaces["Skin"]
    xyz = np.asarray(skin["p"]).reshape(-1,3)
    at_glass = (xyz[:,1] > 1.07) & (xyz[:,1] < 1.28) & (xyz[:,2] > -.0008)
    xyz[at_glass,2] = -.0008
    skin["p"] = xyz.ravel().tolist()
    hair(figure,pose,donor)
    blanket(figure,pose)
    eyes=pose.cloth("Head",[0,1.653,.071])
    # A real fitted eye band is the second landmark; the first is the picture
    # itself. The runtime lens can keep both in view at normal & portrait sizes.
    marks={"eyes":eyes.tolist(),"sheet":SHEET.tolist(),"roll":-.037,
           "left_pad":pose.contacts["index_l"].tolist(),"right_pad":pose.contacts["index_r"].tolist()}
    with tempfile.TemporaryDirectory(prefix="pell-at-the-glass-") as folder:
        path=Path(folder)
        (path/"project.godot").write_text("config_version=5\n")
        (path/"Window.json").write_text(json.dumps(figure.surfaces,separators=(",",":")))
        (path/"Marks.json").write_text(json.dumps(marks))
        images(path)
        shutil.copy2(FAMILY/"bake_pallet.gd",path/"pallet_materials.gd")
        shutil.copy2(HERE/"bake_window.gd",path/"bake_window.gd")
        subprocess.run(["godot","--headless","--path",str(path),"--script","res://bake_window.gd","--",str(OUT)],check=True)


if __name__=="__main__":
    main()
