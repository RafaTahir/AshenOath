"""Two loaded steps, then a planted rest. Keep the original Siv, the full pail and its portrait materials."""
from pathlib import Path
import json
import shutil
import subprocess
import tempfile

import numpy as np

from author_siv import DIGITS, FRONT, GAME, SIDE, SOURCE, UP, Figure, Source, dress, hair, pail, transfer, turn
from author_through_gate import Ahead

HERE = Path(__file__).resolve().parent
ART = GAME / "assets/narrative_props/greyfen/siv_through_the_gate.res"
# elapsed seconds, travel from start, pelvis side shift, left/right ankle z,
# left/right sole clearance, free right wrist z, loaded grip z.
# At each grounded phase the sum of travel and the supporting ankle's z is fixed.
POSES = {
    "LeftSole":   (0.,    .000,  .009, .168,-.145, .000,.000, .170,.043),
    "RightPass":  (.41,   .132,  .021, .036, .010, .000,.057, .098,.060),
    "RightSole":  (.86,   .274, -.009,-.106, .145, .000,.000, .006,.078),
    "LeftPass":   (1.24,  .374, -.022,-.023, .045, .043,.000, .052,.059),
    "BothSoles":  (1.72,  .429, -.004, .041,-.010, .000,.000, .104,.048),
}


def hem_folds(fig,pose):
    # The unrigged apron panels hang from their original waistband. The shin,
    # and then the other shin, takes up the excess cloth rather than cutting through.
    for key in ("skirt","skirt_edge"):
        shape = fig.surfaces[key]
        p = np.reshape(shape["p"],(-1,3)).copy()
        x,y,z = p.T.copy()
        low = np.clip((.855-y)/.68,0,1)**1.52
        front = np.clip((z+.025)/.18,0,1)
        back = np.clip((-z+.012)/.18,0,1)
        for side,sign in (("l",1),("r",-1)):
            ankle = pose.origin("foot_"+side)
            leg = .16+.84*np.clip((sign*x+.05)/.16,0,1)
            p[:,2] += low*leg*(front*max(0.,ankle[2])*.70-back*max(0.,-ankle[2])*.62)
            p[:,1] += low*leg*front*max(0.,ankle[2])*.17
        p[:,0] -= .009*np.clip(x/.18,0,1)**3*np.exp(-((y-.53)/.16)**2)
        tri = np.reshape(shape["i"],(-1,3))[:,::-1]
        a,b,c = p[tri].transpose(1,0,2)
        normals = np.zeros_like(p)
        for index in range(3):
            np.add.at(normals,tri[:,index],np.cross(b-a,c-a))
        normals /= np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1.e-12)
        shape["p"],shape["n"] = p.round(6).ravel().tolist(),normals.round(6).ravel().tolist()


class LadenStep(Ahead):
    def __init__(self, base, boots, row):
        self.base, self.p = base, base.pivots
        self.at, self.r, self.grips = {}, {}, {}
        self.checking = False
        _,_,shift,left,right,lh,rh,swing,grip = row
        self.at["pelvis"] = np.array([shift,.835+.16*max(lh,rh),.012])
        self.r["pelvis"] = turn(UP,.25*(right-left))@turn(FRONT,-.032-1.05*shift)
        for name,yaw,pitch,roll in (("spine_01",-.027,.052,-.049),("spine_02",.018,.068,-.058),
                                   ("spine_03",.060,.064,-.071),("neck_01",.028,.023,-.022),("Head",.008,.013,-.009)):
            self.orient(name,turn(UP,yaw)@turn(SIDE,pitch)@turn(FRONT,roll))
        self.plant_at(boots,"l",1,left,lh)
        self.plant_at(boots,"r",-1,right,rh)
        self.hold("l",1,np.array([.291,.793+max(lh,rh)*.13,grip]))
        self.limb("upperarm","lowerarm","hand","r",[-.190,.882+.16*swing,swing],[-.62,-.27,-.49])
        palm = transfer(-SIDE,UP,[-.07,-.97,.12+swing],[-.96,.08,.28])
        self.orient("hand_r",palm)
        for digit in DIGITS:
            bend = {"index":.09,"middle":.13,"ring":.18,"pinky":.24,"thumb":.09}[digit]
            for joint,amount in enumerate([bend,bend*1.28,bend*.76],1):
                bone = f"{digit}_0{joint}_r"
                self.orient(bone,self.rotation(base.parent[bone])@turn(FRONT,amount))

    def plant_at(self, boots, side, sign, z, height):
        ankle = np.array([.10*sign,.075+height,z])
        # Find the real boot's ground point independently on each side. Keep
        # the support level; the swing toes clear the street between footfalls.
        occupied = boots["POSITION"][:,0]*sign>0
        for _ in range(4):
            for name in ("thigh","calf","foot"):
                self.at.pop(name+"_"+side,None)
                self.r.pop(name+"_"+side,None)
            self.limb("thigh","calf","foot",side,ankle,[sign*.16,-.06,1.])
            self.orient("foot_"+side,turn(UP,sign*.065)@turn(SIDE,height*2.1))
            shoe = self.skin(boots,boots["POSITION"])[occupied]
            ankle[1] += height+.0008-shoe[:,1].min()


def bake():
    original = Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    clothes = Source(SOURCE/"Female_Peasant.gltf")
    boots = clothes.parts["Female_Peasant_Feet"]
    figures,landmarks = {},{}
    for key,row in POSES.items():
        pose = LadenStep(original,boots,row)
        figure = Figure()
        skin = dress(figure,pose,original,clothes)
        hair(figure,pose,skin)
        hem_folds(figure,pose)
        pail(figure,pose.grips["l"],True,False)
        figures[key] = figure.surfaces if key=="BothSoles" else {name:{field:data[field] for field in ("p","n")} for name,data in figure.surfaces.items()}
        eye = np.median(pose.skin(original.parts["Eyes"],original.parts["Eyes"]["POSITION"]),axis=0)
        landmarks[key] = {"eyes":eye.tolist(), "grip":pose.grips["l"].tolist(),
                          "right_hand":pose.origin("hand_r").tolist(),"seconds":row[0],"travel":row[1],
                          "forward":(pose.rotation("Head")@FRONT).tolist()}
        for side,sign in [("l",1),("r",-1)]:
            shoe = pose.skin(boots,boots["POSITION"])[boots["POSITION"][:,0]*sign>0]
            landmarks[key]["sole_"+side] = np.median(shoe[shoe[:,1] <= shoe[:,1].min()+.0017],axis=0).tolist()
    with tempfile.TemporaryDirectory(prefix="siv-departs-") as tmp:
        out = Path(tmp)
        for key,data in figures.items():
            (out/(key+".json")).write_text(json.dumps(data,separators=(",",":")))
        (out/"marks.json").write_text(json.dumps({"poses":landmarks,"keys":list(POSES)},separators=(",",":")))
        # Her larger pail and the work clothes share the waiting figure’s materials.
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_departing_steps.gd"),"--",str(out)],check=True)
        final=out/ART.name
        before=ART.stat().st_size
        shutil.copyfile(final,ART)
        print(f"Siv's two steps and standing pose: {ART.stat().st_size} bytes (previous portrait {before})")


if __name__ == "__main__":
    bake()
