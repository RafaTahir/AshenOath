"""Pose Sella's own hand at the edge of Oren's first portrait."""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
PALETTE = HERE.parent / "narrative_props/prologue"
sys.path.insert(0,str(PALETTE))
import author_sella_gate as sella

OUT = sella.GAME / "assets/narrative_props/prologue/sella_offers_her_palm.res"
V = np.asarray


class OpenPalm(sella.Pose):
    def __init__(self, female, offered):
        self.base = female
        self.p = female.pivots
        self.at = {"upperarm_r":V([.419,.258,.166])}
        self.r = {"upperarm_r":np.eye(3)}
        wrist = V([.080,.007,.030]) if offered else V([.178,.010,.064])
        self.limb("upperarm","lowerarm","hand","r",wrist,[.22,-.83,.56])
        palm = sella.transfer(-sella.SIDE,sella.UP,[-.99,.025,-.105],
                              [.08,-.86,-.51] if offered else [.05,-.985,-.17])
        self.orient("hand_r",palm)
        for finger,fan,curl in (("index",-.09,.045),("middle",-.028,.068),
                                ("ring",.065,.104),("pinky",.132,.168)):
            for digit,factor in enumerate((.75,1.,.72),1):
                joint = f"{finger}_0{digit}_r"
                parent = self.rotation(self.base.parent[joint])
                spread = fan if digit == 1 else 0.
                self.orient(joint,parent @ sella.turn(sella.UP,spread) @
                            sella.turn(sella.FRONT,(curl+(0. if offered else .34))*factor))
        for digit in range(1,4):
            joint = f"thumb_0{digit}_r"
            parent = self.rotation(self.base.parent[joint])
            spread = (.235 if offered else .085) if digit == 1 else 0.
            self.orient(joint,parent @ sella.turn(sella.UP,spread) @
                        sella.turn(sella.FRONT,.085 if offered else .20))


def posed(female, peasant, offered):
    pose = OpenPalm(female,offered)
    fig = sella.Figure()
    body = female.parts["Superhero_Female"]
    p = body["POSITION"]
    tri = body["tri"]
    hand = (p[:,0]<-.596)&(p[:,1]>1.25)
    fig.add("hands",pose.skin(body,p),tri[hand[tri].all(axis=1)],body["TEXCOORD_0"])
    sleeve = peasant.parts["Female_Peasant_Arms"]
    p = sleeve["POSITION"].copy()
    tri = sleeve["tri"]
    visible = (p[:,0]<-.11)&(p[:,0]>-.652)
    axis = np.interp(abs(p[:,0]),[.14,.40,.59,.66],[1.425,1.417,1.419,1.418])
    ease = 1.04+.11*np.exp(-((abs(p[:,0])-.44)/.14)**2)
    p[:,1] = axis+(p[:,1]-axis)*ease
    p[:,2] = -.054+(p[:,2]+.054)*ease
    fig.add("sleeves",pose.skin(sleeve,p),tri[visible[tri].all(axis=1)],sleeve["TEXCOORD_0"])
    cuff = []
    wrist = pose.p["hand_r"]
    for t in np.linspace(0,1,6):
        cuff.append([pose.place("lowerarm_r",[-(.596+.042*t),wrist[1]+(.0295-.006*t)*math.sin(a),
                    wrist[2]+(.0345-.006*t)*math.cos(a)]) for a in np.linspace(0,sella.TAU,29)])
    fig.rings("cuffs",cuff,2)
    palm = .57*pose.origin("middle_01_r")+.43*pose.origin("hand_r")
    return fig.surfaces,palm


def crop_hand(folder,base):
    # Only the small native hand island is needed from Sella's skin swatch.
    uv = V(base["hands"]["uv"]).reshape(-1,2)
    with Image.open(folder/"skin.png") as im:
        dims = V(im.size)
        lo = np.maximum(0,np.floor(uv.min(0)*dims).astype(int)-3)
        hi = np.minimum(dims,np.ceil(uv.max(0)*dims).astype(int)+3)
        crop = im.crop((*lo,*hi))
        crop.save(folder/"skin.png")
    base["hands"]["uv"] = ((uv*dims-lo)/(hi-lo)).ravel().tolist()


def main():
    female = sella.Source(sella.SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    peasant = sella.Source(sella.SOURCE/"Female_Peasant.gltf")
    base,_ = posed(female,peasant,False)
    opened,palm = posed(female,peasant,True)
    with tempfile.TemporaryDirectory(prefix="sella-under-the-wagon-") as work:
        folder = Path(work)
        (folder/"project.godot").write_text("config_version=5\n")
        (folder/"palette.gd").write_bytes((PALETTE/"cook_sella_gate.gd").read_bytes())
        (folder/"cook.gd").write_bytes((HERE/"cook_hand.gd").read_bytes())
        sella.materials(folder)
        crop_hand(folder,base)
        targets = {name:{k:part[k] for k in ("p","n")} for name,part in opened.items()}
        (folder/"hand.json").write_text(json.dumps({"base":base,"open":targets,"palm":palm.tolist()},separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(folder),
                        "--script",str(folder/"cook.gd"),"--",str(OUT)],check=True)
        subprocess.run([sys.executable,str(HERE.parent/"character_resource_blocks/finish.py"),str(OUT)],check=True)


if __name__=="__main__":
    main()
