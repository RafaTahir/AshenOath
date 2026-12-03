"""Fit the small moving cheek fold inside the existing cart Raider's broken plank."""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/raiders_freight_boards"))
import author_boards as boards

NORMAL = np.cross(boards.unit([.26, .958, -.11]), boards.unit([-.955, .26, .18]))
NORMAL = boards.unit(NORMAL if NORMAL[2] > 0 else -NORMAL)
ALONG = boards.unit([.26, .958, -.11])
ACROSS = boards.unit(np.cross(NORMAL, ALONG))
CENTRE = np.array([.070, 1.771, .124])


def project(triangles, origin):
    """Hit the nearest front surface along the normal to the face board."""
    one = triangles[:, 1] - triangles[:, 0]
    two = triangles[:, 2] - triangles[:, 0]
    direction = -NORMAL
    h = np.cross(direction, two)
    det = np.einsum("ij,ij->i", one, h)
    divisor = np.where(abs(det) > 1.e-10, det, 1.0)
    s = origin - triangles[:, 0]
    u = np.einsum("ij,ij->i", s, h) / divisor
    q = np.cross(s, one)
    v = (q @ direction) / divisor
    distance = np.einsum("ij,ij->i", two, q) / divisor
    choice = (abs(det) > 1.e-10) & (u >= 0) & (v >= 0) & (u+v <= 1) & (distance > 0)
    hits = np.flatnonzero(choice)
    if not len(hits):
        return None
    i = hits[np.argmin(distance[hits])]
    return i, np.array([1-u[i]-v[i], u[i], v[i]]), distance[i]


def fit():
    _, doc, raw = boards.gl._read(GAME / "assets_external/design_pack_v1/creatures/M19_Wychwood_Raider.glb")
    body = next(n for n in doc["nodes"] if n.get("name") == "M19_Connected_Anatomy_SkinnedAssembly")
    surfaces = doc["meshes"][body["mesh"]]["primitives"]
    skin = next(x for x in surfaces if doc["materials"][x["material"]]["name"] == "M19_OliveGreyHide")
    eyes = [x for x in surfaces if "eye" in doc["materials"][x["material"]]["name"].lower()]
    def read(part, attr):
        return np.asarray(boards.gl._accessor(doc, raw, part["attributes"][attr]))
    pos, normals = read(skin, "POSITION"), read(skin, "NORMAL")
    joints, weights = read(skin, "JOINTS_0").astype(int), read(skin, "WEIGHTS_0")
    names = [doc["nodes"][x]["name"] for x in doc["skins"][body["skin"]]["joints"]]
    faces = np.asarray(boards.gl._accessor(doc, raw, skin["indices"])).reshape(-1,3)
    faces = faces[(pos[faces,1].max(1) > 1.70) & (pos[faces,1].min(1) < 1.79)]
    skin_tri = pos[faces]
    eye_tri = np.concatenate([read(s, "POSITION")[
        np.asarray(boards.gl._accessor(doc, raw, s["indices"])).reshape(-1, 3)]
        for s in eyes])
    timber = boards.build().parts[boards.wood]
    head = np.array(timber["bone"]) == "Head"
    mask = np.array(timber["p"])[head].reshape(-1,3,3)
    points, indices, lookup = [], [], {}
    for iy, t in enumerate(np.linspace(.235,.461,25)):
        for ix, v in enumerate(np.linspace(.440,.905,28)):
            # A rounded fold enters the missing bite from behind its jagged lip.
            x, y = (v-.645)/.246, (t-.354)/.125
            if x*x+y*y > 1.: continue
            start = CENTRE+ALONG*((t-.5)*.226)+ACROSS*((v-.5)*.122)+NORMAL*.17
            hit = project(skin_tri,start)
            if hit is None: continue
            i, bary, depth = hit
            timber_hit = project(mask,start)
            if timber_hit is not None and timber_hit[2] < depth: continue
            triangle = faces[i]
            source = bary@pos[triangle]
            # The native eyes are separate surfaces. Protect their actual
            # silhouettes, including when the board opens beside one of them.
            eye_hit = project(eye_tri, start)
            if eye_hit is not None and eye_hit[2] < depth+.003: continue
            n = boards.unit(bary@normals[triangle])
            if np.dot(n,NORMAL) < .22: continue
            edge = max(0.,1.-x*x-y*y)
            crease = y-.19*x+.12*math.cos(x*3.7)
            raised = math.exp(-((crease+.22)/.30)**2)
            moving = edge*(.72*math.exp(-((crease-.32)/.39)**2)-.33*raised)
            spot = source+n*(.00062+.0017*edge+.00135*edge*raised)
            # Keep the original skinned cheek under both poses. Its shallow
            # fold changes the highlight without shifting the nail or wood.
            delta = n*(.0027*moving)
            total = {}
            for vertex, share in zip(triangle,bary):
                for joint, w in zip(joints[vertex],weights[vertex]):
                    if w>0: total[names[joint]]=total.get(names[joint],0.)+share*w
            binds=sorted(total, key=total.get, reverse=True)[:4]
            w=np.array([total[j] for j in binds]); w/=w.sum()
            shade=.29+.23*(1.-edge)+.18*raised
            col=(np.array([.106,.118,.099])+shade*np.array([.112,.121,.102])).tolist()
            lookup[iy,ix]=len(points)
            points.append(dict(p=spot.tolist(),n=n.tolist(),d=delta.tolist(),c=col,
                               bones=binds,weights=w.tolist()))
    for iy,ix in lookup:
        for corners in (((iy,ix),(iy+1,ix),(iy+1,ix+1)),((iy,ix),(iy+1,ix+1),(iy,ix+1))):
            if all(k in lookup for k in corners):
                tri=[lookup[k] for k in corners]
                a,b,c=(np.array(points[k]['p']) for k in tri)
                if max(np.linalg.norm(b-a),np.linalg.norm(c-a),np.linalg.norm(c-b))>.011: continue
                if np.dot(np.cross(b-a,c-a),NORMAL)>0:tri.reverse()
                indices.extend(tri)
    if len(indices)<12: raise ValueError("The cheek did not meet the open notch")
    return dict(points=points,indices=indices)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=ROOT/".release-gate",prefix="raider-fold-") as temp:
        work=Path(temp)
        (work/"project.godot").write_text("config_version=5\n")
        for name in ("assets", "assets_external"):
            (work/name).symlink_to(GAME/name, target_is_directory=True)
        (work/".godot").mkdir()
        (work/".godot/imported").symlink_to(GAME/".godot/imported", target_is_directory=True)
        (work/"fold.json").write_text(json.dumps(fit(),separators=(",",":")))
        subprocess.run(["godot","--headless","--path",temp,"--script",str(HERE/"bake_fold.gd")],check=True)
