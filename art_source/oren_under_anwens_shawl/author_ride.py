"""Oren with Anwen's shawl. Asset cook using the real porch child and seated pattern."""
from pathlib import Path
import json
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent/"oren_wagon_wave"))
import author_wave as wagon
import borrowed_wool as wool

oren = wagon.oren
V = np.asarray
X, Y, Z = wagon.X, wagon.Y, wagon.Z


class WoodRide(wagon.WagonPose):
    def __init__(self, donor):
        self.base = oren.Bind(donor)
        self.p = self.base.pivots
        self.at = {"pelvis":V([0., .079, -.014])}
        self.r = {"pelvis":oren.turn(Y,.032) @ oren.turn(X,-.146) @ oren.turn(Z,-.018)}
        for bone, yaw, pitch, roll in (
            ("spine_01",.033,-.113,-.011), ("spine_02",.028,-.045,-.016),
            ("spine_03",.046,.071,-.013), ("neck_01",.108,.127,-.025),
            ("Head",.168,.111,-.036)):
            self.orient(bone, oren.turn(Y,yaw) @ oren.turn(X,pitch) @ oren.turn(Z,roll))
        self.seated_leg("r",[-.108,-.279,.281],[-.042,.10,1.],-.097,.18)
        self.seated_leg("l",[.116,-.258,.335],[.057,.10,1.],.118,.265)
        # His palm is just forward of his breastbone, cupping the cord's
        # weight. The other hand gathers the open front of the borrowed wool.
        self.limb("upperarm","lowerarm","hand","r",[-.062,.344,.147],[-.73,-.60,.06])
        self.orient("hand_r",oren.transfer(-X,Y,[.65,.64,.41],[.28,-.70,.65]))
        self.fingers("r",(.19,.27,.35,.42,.46),(-.08,.045,0.,-.035,-.050))
        self.limb("upperarm","lowerarm","hand","l",[.114,.326,.133],[.67,-.67,-.04])
        self.orient("hand_l",oren.transfer(X,Y,[-.41,.25,.87],[.76,.62,.17]))
        self.fingers("l",(.26,.40,.47,.50,.55),(-.045,.033,0.,-.025,-.047))


def direction(points, vectors, stage):
    # Transport skin normals through the same smooth bend as the positions.
    points = np.atleast_2d(points)
    vectors = np.atleast_2d(vectors)
    guide = np.where((abs(vectors[:, 1]) < .8)[:, None], Y[None,:], X[None,:])
    a = np.cross(guide,vectors)
    b = np.cross(vectors,a)
    da = wool.pose(points+.0001*a,stage)-wool.pose(points-.0001*a,stage)
    db = wool.pose(points+.0001*b,stage)-wool.pose(points-.0001*b,stage)
    normal = np.cross(da,db)
    return normal/np.maximum(1.e-16,np.linalg.norm(normal,axis=1))[:,None]


def figure():
    donor = oren.Source(oren.SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    pattern = oren.Source(oren.SOURCE/"Male_Peasant.gltf")
    pose = WoodRide(donor)
    body = donor.parts["SuperHero_Male"]
    final = pose.skin(body,oren.young(body["POSITION"]))
    skin = oren.SkinSurface(body,final)
    fig = oren.Figure()
    oren.skin_and_nails(fig,donor,pose,skin,final)
    del fig.surfaces["ChinGrease"]
    oren.hair(fig,pose,skin)
    oren.clothing(fig,donor,pose,pattern)
    for coat_piece in ("DampWool","CoatFacing","HornButtons"):
        del fig.surfaces[coat_piece]
    pants = V(fig.surfaces["Breeches"]["p"]).reshape(-1,3)
    board = pants[(abs(pants[:,0])<.125)&(pants[:,2]<.135)]
    seat_height = np.quantile(board[:,1],.08)
    wagon.seat_contact(fig,seat_height)
    wool.cloth(fig)

    eye = donor.parts["Eyes"]
    eyes = pose.skin(eye,oren.young(eye["POSITION"]))
    left = eye["POSITION"][:,0]>0.
    globes = [eyes[mask] for mask in (left,~left)]
    ray = pose.rotation("Head") @ Z
    pupils = [g[np.argmax(g@ray)] for g in globes]
    palm, palm_out = wagon.palm_contact(body,donor.pivots,final)
    offset = Y*seat_height
    pants = V(fig.surfaces["Breeches"]["p"]).reshape(-1,3)
    planted = pants[(pants[:,1]<.00001)&(pants[:,2]<.135)&(abs(pants[:,0])<.125)]
    marks = dict(seat=np.mean(planted,axis=0), board_edge=V([0.,0.,wagon.BOARD_EDGE]),
                 eyes=np.mean(pupils,axis=0)-offset, palm=palm-offset,
                 outer_shoulder=wool.panel(*wool.SHOULDER),
                 left_shoulder=wool.panel(.253,.23), yellow_edge=wool.panel(.011,.59))
    for name in ("eyes","palm","outer_shoulder","left_shoulder","yellow_edge"):
        marks[name+"_held"] = wool.pose(marks[name],"held")
        marks[name+"_shiver"] = wool.pose(marks[name],"shiver")
    marks["palm_out"] = palm_out
    marks["palm_out_held"] = direction(marks["palm"],palm_out,"held")[0]
    marks["gaze"] = ray
    held_eyes = wool.pose(marks["eyes"],"held")
    marks["gaze_held"] = oren.unit(wool.pose(marks["eyes"]+.002*ray,"held")-held_eyes)

    targets = {}
    for name,stage in (("HoldClose","held"),("Shiver","shiver")):
        deltas={}
        for material,part in fig.surfaces.items():
            p = V(part["p"]).reshape(-1,3)
            n = V(part["n"]).reshape(-1,3)
            dp = np.round(wool.pose(p,stage)-p,5)
            dn = np.round(direction(p,n,stage)-n,5)
            deltas[material] = dict(p=dp.ravel().tolist(),n=dn.ravel().tolist())
        targets[name] = deltas
    return dict(parts=fig.surfaces,targets=targets,marks={k:v.round(7).tolist() for k,v in marks.items()})


def main():
    data=figure()
    with tempfile.TemporaryDirectory(prefix="oren-shawl-") as tmp:
        src=Path(tmp)
        (src/"child.json").write_text(json.dumps(data,separators=(",",":")))
        # Match the exact weave, dye and ochre selvedge of the later roadside shawl.
        y,x=np.mgrid[:160,:192]
        rng=np.random.default_rng(20286)
        weave=np.clip(221+6*np.cos(2*np.pi*x/4)*np.cos(2*np.pi*y/4.8)
                      +4*np.sin((x-y)*2*np.pi/8)+rng.normal(0,3,x.shape),192,246)
        Image.fromarray(weave.astype(np.uint8)).save(src/"yellowweave.png")
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(oren.GAME),
                        "--script",str(HERE/"bake_shawled_child.gd"),"--",str(src)],check=True)


if __name__=="__main__":
    main()
