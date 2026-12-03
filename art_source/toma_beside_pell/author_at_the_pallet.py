"""Pose Greyfen's prepared C06 at the first fever pallet in Mira's west-lane house.

The child, her fist, pillow and quick breathing stay in the original scene.
Both transforms are in that scene's metres. Toma never lowers a finger onto it.
"""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "tor_at_the_yew"))
from author_tor_hand import Body, GAME, X, Y, Z, align, gl, turn, unit
sys.path.insert(0, str(HERE.parent / "greyfen_pell"))
import author_fever_bed as fever


class Toma:
    def __init__(self):
        _, doc, raw = gl._read(GAME / "assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb")
        skin = doc["skins"][0]
        self.names = [doc["nodes"][j]["name"] for j in skin["joints"]]
        a = doc["accessors"][skin["inverseBindMatrices"]]
        view = doc["bufferViews"][a["bufferView"]]
        mats = np.frombuffer(raw, "<f4", count=a["count"]*16,
                             offset=a.get("byteOffset", 0)+view.get("byteOffset", 0))
        self.rest = np.linalg.inv(mats.reshape(-1,4,4).transpose(0,2,1))
        self.parents = {doc["nodes"][kid]["name"]:node["name"]
                        for node in doc["nodes"] for kid in node.get("children",[])
                        if "name" in doc["nodes"][kid] and "name" in node}
        skin = next(p for m in doc["meshes"] for p in m["primitives"]
                    if doc["materials"][p["material"]]["name"] == "Farmer_Toma_MI_Regular_Male")
        def array(label):
            return np.asarray(gl._accessor(doc, raw, skin["attributes"][label]))
        self.points, self.normals = array("POSITION"), array("NORMAL")
        self.slots, self.weights = array("JOINTS_0").astype(int), array("WEIGHTS_0")

    def pad(self, digit):
        last = self.names.index(digit+"_03_r")
        end = self.names.index(digit+"_04_leaf_r")
        axis = unit(self.rest[end,:3,3]-self.rest[last,:3,3])
        wt = np.where(np.isin(self.slots,[last,end]), self.weights, 0.).sum(1)
        choices = np.flatnonzero(wt > .997)
        along = (self.points[choices]-self.rest[last,:3,3])@axis
        choices = choices[along>np.quantile(along,.69)]
        inside = unit(np.array([-.48,-.05,-.82])) if digit=="thumb" else -Y
        return choices[np.argmax(self.normals[choices]@inside + .2*(self.points[choices]@axis)/.025)]


class Watch(Body):
    def __init__(self, man, forehead, reached, expression="quiet"):
        self.names=man.names
        self.parents=man.parents
        self.p={name:man.rest[i,:3,3].astype(float) for i,name in enumerate(man.names)}
        self.rots, self.at={},{}
        forward=unit(np.array([.38,0.,.925])); across=unit(np.cross(Y,forward))
        self.root=align(Z,Y,forward,Y)
        self.at["pelvis"]=np.array([-.568,.893,-.487])
        self.offset=self.at["pelvis"]-self.root@self.p["pelvis"]
        self.rots["pelvis"]=self.root
        for bone, slope in (("spine_01",.035),("spine_02",.092),("spine_03",.165)):
            self.orient(bone,align(Y,X,unit(Y+(slope+(.035 if reached else 0.))*forward),across))
        self.leg("r",np.array([-.828,.087,-.447]), forward,across,unit(forward-.14*across))
        self.leg("l",np.array([-.489,.087,-.552]), forward,across,unit(forward+.08*across))
        eyes=self.origin("Head")
        toward=unit((forehead-eyes)*np.array([1,0,1]))
        neck=unit(.41*toward+.59*forward-.34*Y)
        face=unit(.78*toward+.22*forward-(.76 if reached else .69)*Y)
        self.orient("neck_01",align(Z,Y,neck,Y))
        self.orient("Head",align(Z,Y,face,Y))
        look=unit(forehead-self.origin("Face_Eye_R"))
        bedside=unit(.54*face+.46*look)
        # His head stays over the pallet. His eyes alone meet the adult on
        # the open room side, then find Pell before the unasked words stop.
        room=unit(.64*face+.43*forward+.18*Y+.095*across)
        eyes_at=room if expression in ("door","question") else bedside
        for side in ("L","R"):
            self.orient("Face_Eye_"+side,align(Z,Y,eyes_at,Y))
        if expression in ("door","question"):
            for side,amount in (("L",.0009),("R",.0012)):
                brow="Face_Brow_"+side
                self.at[brow]=self.origin(brow)+self.rotation("Head")@(Y*amount)
        if expression in ("question","child"):
            head_turn=self.rotation("Head")
            self.orient("Face_Jaw",head_turn@turn(X*.195))
            for side,sign in (("L",1),("R",-1)):
                corner="Face_Mouth_"+side
                # Relax both corners into the jaw opening; neither curls up.
                self.at[corner]=self.origin(corner)+head_turn@(-Y*.0023-X*sign*.0008)

        # The far arm hangs by the pocket; its relaxed fingers don't cross
        # into Pell's head, coverlet or the silhouette of his raised hand.
        far=self.origin("upperarm_l")-.442*Y+across*.046+forward*.114
        self.limb("upperarm_l","lowerarm_l","hand_l",far,across-forward*.77)
        self.orient("hand_l",align(X,Y,unit(-Y+.16*forward-.11*across),across))
        for d,b in (("index",.29),("middle",.41),("ring",.50),("pinky",.55),("thumb",.12)):
            for i,a in enumerate((b,.72*b,.30*b),1):
                n=f"{d}_0{i}_l"; self.orient(n,self.rotation(self.parents[n])@turn(-Z*a))

        # He starts from the edge of his thigh. His forearm lifts towards
        # the pillow, but the reach stops at the far lip of the bed.
        if reached:
            wrist=np.array([-.595,.816,-.180])
            fingers=unit(np.array([.34,-.825,.46]))
            back=unit(np.array([-.14,.77,.61]))
        else:
            wrist=np.array([-.757,.940,-.310])
            fingers=unit(np.array([.17,-.95,.26]))
            back=unit(np.array([-.55,.32,.62]))
        self.limb("upperarm_r","lowerarm_r","hand_r",wrist,-across*.74-forward*.25-Y*.34)
        self.orient("hand_r",align(-X,Y,fingers,back))
        bends=(.05,.085,.13,.21,.08) if reached else (.28,.36,.46,.53,.19)
        for d,b in zip(("index","middle","ring","pinky","thumb"),bends):
            for i,a in enumerate((b,.80*b,.43*b),1):
                n=f"{d}_0{i}_r"; self.orient(n,self.rotation(self.parents[n])@turn(Z*a))

        def skin_vertex(index):
            return sum(self.place(self.names[j],man.points[index])*w
                       for j,w in zip(man.slots[index],man.weights[index]) if w>0.)
        self.marks={d:skin_vertex(man.pad(d)) for d in ("index","middle","thumb")}
        self.marks["eyes"]=.5*(self.origin("Face_Eye_L")+self.origin("Face_Eye_R"))+.011*look
        self.transforms={}
        for name in self.names:
            rotation=self.rotation(name)
            self.transforms[name]=np.r_[rotation.ravel(),self.origin(name)-rotation@self.p[name]].round(8).tolist()


def main():
    source=fever.Source(fever.SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    pell=fever.SleepingPose(fever.ChildRig(source))
    forehead=pell.cloth("Head",[0.,1.687,.077])
    man=Toma()
    doc={"poses":{},"marks":{"pell_forehead":forehead.round(7).tolist()}}
    for name,moving in (("standing",False),("stopped",True),("door",False),("question",False),("child",False)):
        pose=Watch(man,forehead,moving,name)
        doc["poses"][name]=pose.transforms
        for key,point in pose.marks.items(): doc["marks"][key+"_"+name]=point.round(7).tolist()
    with tempfile.TemporaryDirectory(prefix="toma-stands-watch-") as tmp:
        path=Path(tmp)/"watch.json"; path.write_text(json.dumps(doc,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_at_the_pallet.gd"),"--",str(path)],check=True)


if __name__=="__main__":
    main()
