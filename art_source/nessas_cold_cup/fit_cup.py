"""Fit Nessa's original hand to the outside of her folded-lip earthenware cup."""
from pathlib import Path
import json
import shutil
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
sys.path.insert(0, str(ROOT / "art_source/edrics_cup"))
import living_world_gltf_transport as gltf
from fit_grip import Finger, FRAME

# Nessa's smaller palm: the foot lies below her little finger in cup space.
BASE = np.array([-.7140, 1.3723, -.1008])
PROFILE = np.array([[.0,.0220],[.004,.0240],[.012,.0240],[.025,.0300],
                    [.046,.0341],[.065,.0355],[.080,.0372],[.087,.0395],[.090,.0385]])


class BakerHand:
    def __init__(self):
        _, source, data = gltf._read(GAME / "assets_external/design_pack_v1/humans/C11_Nessa.glb")
        assembly = next(n for n in source["nodes"] if n.get("name") == "C11_MotionFittedAssembly")
        skin = source["skins"][assembly["skin"]]
        self.names = [source["nodes"][n]["name"] for n in skin["joints"]]
        acc = source["accessors"][skin["inverseBindMatrices"]]
        view = source["bufferViews"][acc["bufferView"]]
        inverse = np.ndarray((acc["count"],16), "<f4", data,
                            acc.get("byteOffset",0)+view.get("byteOffset",0),
                            (view.get("byteStride",64),4))
        self.rest = np.linalg.inv(inverse.reshape(-1,4,4).transpose(0,2,1))
        pieces = [p for p in source["meshes"][assembly["mesh"]]["primitives"]
                  if source["materials"][p["material"]]["name"] == "Nessa_MI_Peasant"]
        def field(key):
            return np.concatenate([np.array(gltf._accessor(source,data,p["attributes"][key])) for p in pieces])
        self.v, self.n = field("POSITION"), field("NORMAL")
        self.j, self.w = field("JOINTS_0").astype(int), field("WEIGHTS_0")
        self.w /= self.w.sum(axis=1)[:,None]


def radius(h):
    return np.interp(h, PROFILE[:,0], PROFILE[:,1])


def fit(finger, polar, height):
    phi = np.deg2rad(polar)
    normal = np.array([np.cos(phi), np.sin(phi), 0.])
    target = BASE + normal*(radius(height)+.0001) + [0,0,height]
    if finger.thumb:
        start = np.array([-.31,-.07,-.65,-.20,.24,-.17,.20])
        low = np.array([-1.35,-1.15,-1.25,-1.05,-.88,-.95,-.86])
        high = np.array([1.30,1.2,1.25,1.05,.89,.95,.86])
    else:
        start = np.array([.04,.69,.90,.57])
        low,high = np.array([-.24,.12,.16,.1]),np.array([.25,1.44,1.64,1.16])
    def residual(q):
        pts,n = finger.posed(q)
        cup = (pts-BASE) @ FRAME
        depth = np.maximum(0., radius(cup[:,1])-.0005-np.hypot(cup[:,0],cup[:,2]))
        depth *= (cup[:,1]>.004) & (cup[:,1]<.090)
        return np.r_[1.6*(pts[finger.pad]-target),.008*(n+normal),.49*depth,.0011*(q-start)]
    q = start.copy()
    for _ in range(66):
        loss = residual(q)
        jac = np.stack([(residual(q+v*.00065)-loss)/.00065 for v in np.eye(len(q))],axis=1)
        change = np.linalg.solve(jac.T@jac + np.eye(len(q))*.000017,-jac.T@loss)
        for gain in (1.,.5,.25,.09):
            trial = np.clip(q+change*gain,low,high)
            test = residual(trial)
            if test@test < loss@loss:
                q = trial
                break
        else:
            break
    contact = (finger.posed(q)[0][finger.pad]-BASE) @ FRAME
    return {"joints":finger.names[:3], "turn":[v.T.tolist() for v in finger.rolls(q)],
            "contact":contact.round(7).tolist(), **finger.sample}


def author():
    hand = BakerHand()
    grips = {}
    for digit,angle in [("index",217.),("middle",235.),("ring",236.),("pinky",222.),("thumb",136.)]:
        finger = Finger(hand,digit)
        h = .083 if finger.thumb else np.clip((finger.bones[0]-BASE)[2]-.002,.013,.082)
        grips[digit] = fit(finger,angle,h)
    return {"bind_base":BASE.tolist(),"grip":grips,"profile":PROFILE.tolist()}


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="nessa-cold-cup-") as folder:
        work = Path(folder)
        (work/"project.godot").write_text("config_version=5\n")
        (work/"hand.json").write_text(json.dumps(author()))
        shutil.copyfile(HERE/"bake_cup.gd", work/"bake.gd")
        final = GAME/"assets/characters/nessas_cold_cup.res"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(work),
                        "--script","res://bake.gd","--",str(work/final.name)], check=True)
        shutil.copyfile(work/final.name,final)
