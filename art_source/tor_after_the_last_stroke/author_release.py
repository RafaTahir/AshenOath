"""Pose C04 at the fallen chain. Reuse the three actual C04 contact pads and
the iron stock from the original yew work, now at the height of his low hand.
Only this brief performance, its native skin and its joints are cooked.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "tor_at_the_yew"))
from author_tor_hand import Body, Smith, Grasp, SEAT, PADS, X, Y, Z, GAME, align, gl, turn, unit

LINK = np.array([-.245, .207, .223])
TIMES = [0., .95, 1.90, 2.55, 3.15, 4.30]
STATES = ["held", "notices", "stares", "unlatches", "opens", "rests"]


class After(Body):
    def __init__(self, body, grip, parents, step):
        self.parents, self.names = parents, body.names
        self.p = dict(zip(body.names, body.rest[:, :3, 3]))
        self.rots, self.at = {}, {}
        facing = unit(np.array([.12, 0., .993]))
        right_axis = unit(np.cross(Y, facing))
        self.root = align(Z, Y, facing, Y)
        self.at["pelvis"] = np.array([.035, .135, -.245])
        self.offset = self.at["pelvis"] - self.root @ self.p["pelvis"]
        self.rots["pelvis"] = align(Y, X, unit(Y + .19 * X - .35 * Z), right_axis)
        relax = [0., 0., 0., .18, .78, 1.][step]
        watch = [0., .64, 1., 1., 1., .78][step]
        for bone, slant in [("spine_01", .56), ("spine_02", .48), ("spine_03", .31)]:
            axis = unit(Y + (.36 + .045*relax)*X - (slant + .04*relax)*Z)
            self.orient(bone, align(Y, X, axis, right_axis))
        # His left hand bears his weight behind the seated hip; both soles
        # stay on the ground throughout. There is no second man or new tool.
        for side, x, z, outward in [("l", .40, .38, .57), ("r", -.26, .50, -.28)]:
            toe = unit(facing + outward*right_axis)
            self.leg(side, np.array([x, .084, z]), unit(Y + outward*X + .23*Z), right_axis, toe)
        self.limb("upperarm_l", "lowerarm_l", "hand_l", np.array([.46,.078,-.34]), unit(.8*X - .42*Z - .28*Y))
        self.orient("hand_l", align(X, Y, unit(.61*X-.10*Y+.79*Z), Y))
        for digit in ["thumb","index","middle","ring","pinky"]:
            for k in range(1,4):
                bone=f"{digit}_0{k}_l"
                self.orient(bone,self.rotation(self.parents[bone])@turn(-Z*(.08 if digit!="thumb" else .015)))
        # Hold the very same repaired link that Tor tested before the fight.
        # First the thumb clears it. Only then do the opposing pads open.
        shifts = [[0,0,0],[0,0,0],[0,0,0],[-.002,.002,.001],[-.012,.019,.011],[-.014,.007,.017]]
        # Place the held link from the actual seated shoulder and two original
        # limb lengths. Reserve a little flexion for the release; the chain's
        # trajectory uses precisely the resulting pivot exported with the skin.
        if step == 0:
            shoulder = self.origin("upperarm_r")
            upper = np.linalg.norm(self.p["lowerarm_r"]-self.p["upperarm_r"])
            lower = np.linalg.norm(self.p["hand_r"]-self.p["lowerarm_r"])
            offset = grip.wrist_goal-SEAT
            reach = LINK + offset-shoulder
            LINK[:] = shoulder + unit(reach)*min(np.linalg.norm(reach),upper+lower-.093)-offset
        wrist = grip.wrist_goal + LINK - SEAT + np.array(shifts[step])
        self.limb("upperarm_r", "lowerarm_r", "hand_r", wrist, unit(-.82*X - .63*Y - .24*Z))
        self.orient("hand_r", turn(Z*(.095*relax)) @ grip.hand)
        for digit in PADS:
            openness = (.86 if digit == "thumb" else .32) if step == 3 else (.88 if step >= 4 else 0.)
            angles = grip.angles[digit].reshape(3,3)*(1.-openness)
            for bone, rv in zip(grip.ids[digit], angles):
                self.orient(bone,self.rotation(self.parents[bone])@turn(rv))
        for digit, bends in [("ring", [.73,1.02,.61]), ("pinky", [.80,1.11,.66])]:
            for k,angle in enumerate(bends,1):
                bone=f"{digit}_0{k}_r"
                self.orient(bone,self.rotation(self.parents[bone])@turn(Z*angle*(1.-.79*relax)))
        forward = unit(np.array([-.38,-.16,.91]))
        self.orient("neck_01",align(Z,Y,unit(forward+.47*Z-.16*watch*Y),Y))
        eye_bind = (self.p["Face_Eye_L"] + self.p["Face_Eye_R"])*.5 + .011*Z
        for _ in range(4):
            target = unit(LINK + .023*Y - self.place("Head",eye_bind))
            gaze=unit((1.-.82*watch)*forward+.82*watch*target)
            self.orient("Head",align(Z,Y,gaze,Y))
        head = self.rotation("Head")
        for side, sg in [("L",1.),("R",-1.)]:
            # Actual C04 lids, brow and eye rotation – avoid stretching its
            # skin into tracks or drawing artificial water below the eyes.
            eye = "Face_Eye_"+side
            focus = unit(LINK + .022*Y - self.origin(eye))
            self.orient(eye,align(Z,Y,unit(.27*gaze+.73*focus),head@Y))
            brow="Face_Brow_"+side
            self.at[brow]=self.origin(brow) + head@np.array([-.0016*sg, -.0023*(1.-.58*relax),.0007])
            lid="Face_LidLower_"+side
            self.at[lid]=self.origin(lid)+head@np.array([0,.0012*(1.-.45*relax),.0004])
            lip="Face_Mouth_"+side
            self.at[lip]=self.origin(lip)+head@np.array([sg*.0011*(1.-relax),-.0007,.0004])
        self.orient("Face_Jaw",head@turn(X*(.010+.037*relax)))
        self.marks={"eyes":self.place("Head",eye_bind), "palm":self.origin("hand_r"),
                    "link":LINK, "mouth":.5*(self.origin("Face_Mouth_L")+self.origin("Face_Mouth_R"))}
        for d in PADS:self.marks[d]=self.place(grip.ids[d][-1],grip.contact[d][0])
        self.transforms={}
        for name in self.names:
            r=self.rotation(name)
            self.transforms[name]=np.r_[r.ravel(),self.origin(name)-r@self.p[name]].round(9).tolist()


def lower_lids(body):
    result={}
    for side in ("L","R"):
        lid=body.names.index("Face_LidLower_"+side)
        globe=body.rest[body.names.index("Face_Eye_"+side),:3,3]
        weighted=np.where(body.j==lid,body.w,0.).sum(1)
        candidates=np.where((weighted>.07)&(body.n[:,2]>.10)&(np.abs(body.p[:,0]-globe[0])<.014)&(body.p[:,1]<globe[1]+.001))[0]
        if len(candidates)<3: continue
        points=[]
        for x in np.linspace(globe[0]-.0095,globe[0]+.0095,7):
            # Native topmost forward margin of this lower lid within a
            # narrow horizontal slice. Work from the same skinned clay.
            cost=2.5*np.abs(body.p[candidates,0]-x)-body.p[candidates,1]-.32*body.p[candidates,2]
            i=candidates[np.argmin(cost)]
            if i not in points:points.append(i)
        if len(points)>2:
            result[side]=[[body.p[i].tolist(),body.n[i].tolist(),[[body.names[b],float(w)] for b,w in zip(body.j[i],body.w[i]) if w>0]] for i in sorted(points,key=lambda i:body.p[i,0])]
    return result


def main():
    body=Smith();grip=Grasp(body)
    _,doc,_=gl._read(GAME/"assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb")
    parents={doc["nodes"][i].get("name"):node.get("name") for node in doc["nodes"] for i in node.get("children",[])}
    frames=[After(body,grip,parents,i) for i in range(len(STATES))]
    # The fitted clean undersleeves at the yew are already in the static
    # portrait's rest position. Rebind each sleeve to the same native ulna.
    orig=Body(body,grip,"rest")
    data={"poses":[f.transforms for f in frames],"times":TIMES,"marks":{},"waterline":lower_lids(body),
          "sleeve_from":{n:orig.transforms[n] for n in ["lowerarm_l","lowerarm_r"]}}
    for tag,f in zip(STATES,frames):
        for key,p in f.marks.items():data["marks"][key+"_"+tag]=p.tolist()
    with tempfile.TemporaryDirectory(prefix="tor-fallen-chain-") as folder:
        path=Path(folder)/"native.json";path.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),"--script",str(HERE/"cook_release.gd"),"--",str(path)],check=True)


if __name__=="__main__":main()
