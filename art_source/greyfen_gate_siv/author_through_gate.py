"""Bake Siv already walking up Greyfen's road, and the original pail Rook took.

Run with the art Python and Godot on PATH. Coordinates use +Y up and +Z
towards the open road. The spare pail has no character or locomotion logic.
"""
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np

from author_siv import Carrier, Figure, Source, SCALE, SOURCE, DIGITS, FRONT, SIDE, UP
from author_siv import dress, finish_portraits, hair, images, pail, transfer, turn

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
ART = GAME / "assets/narrative_props/greyfen"
V = np.asarray


class Ahead(Carrier):
    def __init__(self, base, pattern):
        self.base, self.p = base, base.pivots
        self.at, self.r, self.grips = {}, {}, {}
        self.checking = False
        # Short loaded stride. The left hip travels with the weighted foot,
        # while the shoulders counter-rotate and the face stays up the road.
        self.at["pelvis"] = V([.005, .839, .018])
        self.r["pelvis"] = turn(UP, -.107) @ turn(FRONT, -.045)
        for bone, yaw, pitch, roll in (("spine_01", -.053, .049, -.046),
                                       ("spine_02", .035, .059, -.057),
                                       ("spine_03", .098, .055, -.077),
                                       ("neck_01", .035, .021, -.020),
                                       ("Head", .008, .011, -.009)):
            self.orient(bone,turn(UP,yaw) @ turn(SIDE,pitch) @ turn(FRONT,roll))
        feet = pattern.parts["Female_Peasant_Feet"]
        self.plant(feet, "l", 1, [.087,.071,.165], -.040)
        self.plant(feet, "r", -1, [-.103,.124,-.135], .318)
        self.hold("l",1)
        # The free arm is in the opposite phase to its leg. The palm passes
        # the front of the skirt with space between the loosely bent digits.
        self.limb("upperarm","lowerarm","hand","r",[-.190,.909,.213],[-.62,-.27,-.49])
        palm = transfer(-SIDE, UP, [-.07,-.91,.38], [-.96,.08,.28])
        self.orient("hand_r",palm)
        for finger, bends in (("index",(.09,.17,.10)),("middle",(.13,.23,.13)),
                              ("ring",(.18,.29,.15)),("pinky",(.24,.32,.17)),
                              ("thumb",(.09,.12,.07))):
            for i, bend in enumerate(bends,1):
                joint = f"{finger}_0{i}_r"
                rotation = self.rotation(self.base.parent[joint])
                self.orient(joint, rotation @ turn(FRONT,bend))

    def plant(self, feet, side, sign, ankle, pitch):
        # Register each real sole to the road. The trailing heel rises around
        # its toe while the lead boot takes the weight on the sole.
        target = np.array(ankle,dtype=float)
        which = feet["POSITION"][:,0]*sign>0
        for attempt in range(3):
            for stem in ("thigh","calf","foot"):
                self.at.pop(stem+"_"+side,None)
                self.r.pop(stem+"_"+side,None)
            self.limb("thigh","calf","foot",side,target,[sign*.16,-.06,1.])
            self.orient("foot_"+side,turn(UP,sign*.065) @ turn(SIDE,pitch))
            points = self.skin(feet,feet["POSITION"])[which]
            if attempt<2:
                target[1] += .0008-points[:,1].min()


def walking_folds(figure):
    # Retain her same skirt panels. A little slack rides over the leading
    # shin; at the back the hem follows the nearer trailing boot.
    for name in ("skirt","skirt_edge"):
        surface = figure.surfaces[name]
        p = np.reshape(surface["p"],(-1,3)).copy()
        x,y,z = p.T.copy()
        low = np.clip((.84-y)/.68,0,1)**1.5
        forward = np.clip((z+.015)/.178,0,1)
        leading = .32+.68*np.clip((x+.08)/.17,0,1)
        rear = np.clip((-z-.015)/.173,0,1)*np.clip((.105-x)/.18,0,1)
        p[:,2] += low*(.083*forward*leading - .053*rear)
        p[:,1] += low*(.024*leading*forward+.012*rear)
        # Keep the hanging pail clear of the outside of her left knee.
        p[:,0] -= .009*np.clip(x/.18,0,1)**3*np.exp(-((y-.53)/.16)**2)
        tri = np.reshape(surface["i"],(-1,3))[:,::-1]
        normals = np.zeros_like(p)
        a,b,c = p[tri].transpose(1,0,2)
        area = np.cross(b-a,c-a)
        for k in range(3): np.add.at(normals,tri[:,k],area)
        normals /= np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1.e-12)
        surface["p"] = p.round(6).ravel().tolist()
        surface["n"] = normals.round(6).ravel().tolist()


def document(path, figure, metadata):
    path.write_text(json.dumps({"parts": figure.surfaces,"marks":{
        name: np.asarray(point).round(6).tolist() for name,point in metadata.items()}},
        separators=(",",":")))


def main():
    neutral = Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    pattern = Source(SOURCE/"Female_Peasant.gltf")
    walking = Ahead(neutral,pattern)
    figure = Figure()
    skin = dress(figure,walking,neutral,pattern)
    hair(figure,walking,skin)
    walking_folds(figure)
    pail(figure,walking.grips["l"],True,False)
    eyes = np.median(walking.skin(neutral.parts["Eyes"],neutral.parts["Eyes"]["POSITION"]),axis=0)
    boots = pattern.parts["Female_Peasant_Feet"]
    posed_boots = walking.skin(boots,boots["POSITION"])
    contacts = {}
    for side,sign in (("l",1),("r",-1)):
        sole = posed_boots[boots["POSITION"][:,0]*sign>0]
        contacts["sole_"+side]=np.median(sole[sole[:,1]<sole[:,1].min()+.0017],axis=0)
    marks = dict(road_forward=FRONT,face_mark=eyes,face_forward=walking.rotation("Head") @ FRONT,
                 left_grip=walking.grips["l"],free_hand=walking.origin("hand_r"),**contacts)
    spare = Figure()
    pail(spare,np.zeros(3),False,False)
    with tempfile.TemporaryDirectory(prefix="siv-through-gate-") as folder:
        tmp = Path(folder)
        (tmp/"project.godot").write_text("config_version=5\n")
        for script in ("bake_water_carrier.gd","bake_gate_departure.gd"):
            shutil.copyfile(HERE/script,tmp/script)
        images(tmp)
        document(tmp/"siv_through_the_gate.json",figure,marks)
        document(tmp/"siv_spare_pail.json",spare,dict(grip=np.zeros(3),grip_axis=FRONT,
                                                     water_up=UP,water_face=[0,-.145,0]))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(tmp),
                        "--script","res://bake_gate_departure.gd","--",str(ART)],check=True)
    finish_portraits()
    from author_departing_steps import bake as bake_steps
    bake_steps()
    scene = """[gd_scene load_steps=2 format=3]

[ext_resource type="ArrayMesh" path="res://assets/narrative_props/greyfen/siv_through_the_gate.res" id="1_siv"]

[node name="SivThroughTheGate" type="MeshInstance3D"]
mesh = ExtResource("1_siv")
"""
    (ART/"siv_through_the_gate.tscn").write_text(scene)
    for key,point in marks.items(): print(key, np.round(point,4))


if __name__=="__main__":
    main()
