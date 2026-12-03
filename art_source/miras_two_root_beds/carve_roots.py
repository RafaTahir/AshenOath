"""Carve Mira's two small upper-bed roots and fit them to her actual C03 palm."""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile
import numpy as np

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(HERE.parent / "art_recovery_v2/tools"))
import living_world_gltf_transport as gl


def unit(v):
    return v / np.linalg.norm(v)


def palm_frames():
    _, doc, raw = gl._read(PROJECT / "assets_external/design_pack_v1/humans/C03_Mira_Fen.glb")
    node = next(n for n in doc["nodes"] if n.get("name") == "C03_MotionFittedAssembly")
    skin = doc["skins"][node["skin"]]
    names = [doc["nodes"][n]["name"] for n in skin["joints"]]
    accessor = doc["accessors"][skin["inverseBindMatrices"]]
    view = doc["bufferViews"][accessor["bufferView"]]
    binds = np.ndarray((accessor["count"], 16), "<f4", raw,
        view.get("byteOffset", 0) + accessor.get("byteOffset", 0), (view.get("byteStride", 64), 4))
    binds = binds.reshape(-1, 4, 4).transpose(0, 2, 1)
    panels = []
    for part in doc["meshes"][node["mesh"]]["primitives"]:
        if doc["materials"][part["material"]]["name"] != "Mira_Fen_MI_Peasant":
            continue
        panels.append([np.asarray(gl._accessor(doc, raw, part["attributes"][k]))
                       for k in ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0")])
    positions, normals, joints, weights = [np.concatenate(a) for a in zip(*panels)]
    marks = {}
    for side in ("l", "r"):
        bone = names.index("hand_" + side)
        bind = binds[bone]
        wrist = np.linalg.inv(bind)[:3, 3]
        knuckle = np.linalg.inv(binds[names.index("middle_01_" + side)])[:3, 3]
        center = wrist * .41 + knuckle * .59
        weight = np.sum((joints == bone) * weights, axis=1)
        ids = np.flatnonzero((weight > .88) & (normals[:, 1] < -.76))
        i = ids[np.argmin(np.linalg.norm(positions[ids] - center, axis=1))]
        marks[side+"_palm"] = (bind[:3,:3] @ positions[i] + bind[:3,3]).tolist()
        marks[side+"_out"] = unit(np.linalg.inv(bind[:3,:3]).T @ normals[i]).tolist()
        marks[side+"_fingers"] = unit(bind[:3,:3] @ (knuckle-wrist)).tolist()
        corners = []
        for slot, amount in zip(joints[i], weights[i]):
            if amount < 1.e-6:
                continue
            ref = binds[int(slot)]
            corners.append(dict(bone=names[int(slot)], weight=float(amount),
                pos=(ref[:3,:3] @ positions[i]+ref[:3,3]).tolist(),
                out=unit(np.linalg.inv(ref[:3,:3]).T @ normals[i]).tolist(),
                distal=unit(ref[:3,:3] @ (knuckle-wrist)).tolist()))
        marks[side+"_weights"] = corners
    return marks


class Carving:
    def __init__(self):
        self.vertices, self.triangles, self.colors = [], [], []

    def stem(self, rows, sides=9, seed=0, tone=(.70,.54,.32)):
        # Coordinates and diameters are carved in millimetres. Consecutive
        # collars give the crown, the shoulder wrinkles, the taper and fibres.
        center = np.asarray(rows, dtype=float)[:, :3]
        rings = []
        for i, ((x,y,z,r), point) in enumerate(zip(rows, center)):
            along = unit(center[min(i+1,len(center)-1)]-center[max(0,i-1)])
            a = unit(np.cross(along, [0.,1.,0.]))
            b = np.cross(along, a)
            ring = []
            for j in range(sides):
                theta = math.tau * j / sides
                rib = 1.0 + .13*math.cos(3*theta+.19*i+seed) + .06*math.sin(5*theta-seed)
                pos = point + (a*math.cos(theta) + b*.86*math.sin(theta))*r*rib
                ring.append(len(self.vertices))
                self.vertices.append((pos/1000).tolist())
                c = .96 + .053*math.cos(3*theta+seed) - .085*(i in (1,3))
                # Pale earth remains in a few individual grooves.
                clay = .36 if (i*7+j*11+seed)%31 in (4,6,12) else 0.
                self.colors.append([(t*c)*(1-clay)+earth*clay for t,earth in zip(tone,(.73,.67,.53))])
            rings.append(ring)
        for ring, nxt in zip(rings, rings[1:]):
            for j in range(sides):
                k=(j+1)%sides
                self.triangles.extend([(ring[j],nxt[k],ring[k]),(ring[j],nxt[j],nxt[k])])
        for j in range(1,sides-1):
            self.triangles.append((rings[0][0],rings[0][j],rings[0][j+1]))
            self.triangles.append((rings[-1][0],rings[-1][j+1],rings[-1][j]))


def main():
    art = Carving()
    art.stem([(-15,6,-23,2.8),(-14,5,-21,4.5),(-12,5,-18,4.9),(-10,5,-15,4.1),
              (-8,5,-10,4.7),(-8,4,-4,3.8),(-10,3,4,2.9),(-9,2,12,1.95),
              (-4,1.4,21,.94),(-3,1,27,.27)],seed=2)
    art.stem([(-9,3,2,2.0),(-14,2.1,8,1.27),(-18,1.3,13,.72),(-21,.9,18,.22)],6,5)
    art.stem([(5,5,-17,2.5),(7,5,-15,4.1),(9,4,-12,4.65),(10,4,-8,3.9),
              (13,4,-3,3.8),(14,3,3,2.8),(13,2,10,1.8),(15,1.4,17,.85),
              (18,.9,22,.22)],seed=7,tone=(.64,.48,.29))
    art.stem([(12,3,3,1.2),(9,1.8,8,.76),(8,1.1,13,.28)],6,3)
    # The torn, flattened leaf stalks leave the two ends legible on a phone.
    for rows in [[(-15,6,-22,1.9),(-18,5,-27,1.6),(-22,3.5,-31,.7)],
                 [(-15,6,-22,1.45),(-14,5,-27,1.1),(-12,4,-30,.38)],
                 [(5,5,-17,1.85),(4,6,-22,1.28),(5,5,-26,.57)]]:
        art.stem(rows,6,1,(.45,.46,.28))
    payload = dict(vertices=art.vertices,colors=art.colors,triangles=art.triangles,marks=palm_frames())
    destination = PROJECT / "assets/narrative_props/greyfen/miras_two_upper_bed_roots.res"
    with tempfile.TemporaryDirectory() as temp:
        place = Path(temp)
        (place/"project.godot").write_text("config_version=5\n")
        (place/"cook.gd").write_bytes((HERE/"bake_roots.gd").read_bytes())
        (place/"roots.json").write_text(json.dumps(payload))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",temp,
            "--script","res://cook.gd","--",str(destination)],check=True)


if __name__ == "__main__":
    main()
