"""Fit the clearing's sweat and wiping contacts to P01's original brow and glove."""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl


class Surface:
    def __init__(self, document, blob, material, axes):
        part = next(p for mesh in document["meshes"] for p in mesh["primitives"]
                    if document["materials"][p["material"]]["name"] == material)
        def array(name):
            return np.asarray(gl._accessor(document, blob, part["attributes"][name]))
        self.positions = array("POSITION")
        self.normals = array("NORMAL")
        self.joints = array("JOINTS_0").astype(int)
        self.weights = array("WEIGHTS_0")
        self.uvs = array("TEXCOORD_0")
        self.faces = np.asarray(gl._accessor(document, blob, part["indices"]), int).reshape(-1, 3)
        self.axes = axes
        self.depth = next(axis for axis in range(3) if axis not in axes)
        self.screen = self.positions[self.faces][:, :, axes]

    def at(self, x, y, highest=True):
        origin = self.screen[:, 0]
        a, b, offset = self.screen[:, 1] - origin, self.screen[:, 2] - origin, [x, y] - origin
        def cross(u, v):
            return u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
        det = cross(a, b)
        usable = abs(det) > 1e-10
        det = np.where(usable, det, 1.)
        t, s = cross(offset, b) / det, cross(a, offset) / det
        bary = np.stack((1.-t-s, t, s), axis=1)
        candidates = np.flatnonzero(usable & np.all(bary >= -1e-7, axis=1))
        if not len(candidates):
            raise ValueError(f"No native triangle at {x}, {y}")
        depth = np.sum(self.positions[self.faces[candidates], self.depth] * bary[candidates], axis=1)
        candidate = candidates[np.argmax(depth) if highest else np.argmin(depth)]
        tri = self.faces[candidate]
        factors = np.maximum(bary[candidate], 0.)
        factors /= factors.sum()
        normal = factors @ self.normals[tri]
        normal /= np.linalg.norm(normal)
        corners = []
        totals = {}
        for vertex, amount in zip(tri, factors):
            skin = [[int(j), float(w)] for j, w in zip(self.joints[vertex], self.weights[vertex]) if w > 0]
            corners.append(dict(p=self.positions[vertex].tolist(), n=self.normals[vertex].tolist(),
                                factor=float(amount), skin=skin))
            for joint, weight in skin:
                totals[joint] = totals.get(joint, 0.) + weight * amount
        weights = sorted(totals.items(), key=lambda item: -item[1])[:4]
        total = sum(w for _, w in weights)
        return dict(p=(factors @ self.positions[tri]).tolist(), n=normal.tolist(),
                    uv=(factors @ self.uvs[tri]).tolist(), skin=[[i,w/total] for i,w in weights], corners=corners)


def main():
    _, doc, blob = gl._read(GAME / "assets_external/design_pack_v1/humans/P01_Kael.glb")
    brow = Surface(doc, blob, "Kael_P01_PrivateAnatomyAtlas", [0, 1])
    glove = Surface(doc, blob, "Kael_MI_Ranger", [0, 2])
    data = dict(joints=[doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]],
                marks={}, tracks=[])
    for name, contact in [("inside", brow.at(.0285, 1.7258)), ("temple", brow.at(.0602, 1.7292)),
                          ("glove", glove.at(.754, -.055)), ("toward_fingers", glove.at(.777, -.055))]:
        data["marks"][name] = contact["corners"]
        print(name, np.round(contact["p"], 5), np.round(contact["n"], 4), flush=True)
    for i in range(1, 4):
        t = i/4
        hit = brow.at(.0285 + t*.0317, 1.7258 + .0034*t + .0013*np.sin(np.pi*t))
        data["marks"][f"ridge{i}"] = hit["corners"]
    # Interrupted sweat just above the brow ridge. Each ridge is a curved
    # cross-section on its own face triangles, grazing light on a narrow crest.
    for cx, cy, length, radius, lean in [(.0474,1.7372,.0101,.00124,-.0009),
                                          (.0553,1.7335,.0061,.00077,.00055),
                                          (.0378,1.7320,.0040,.00070,-.00025)]:
        track = []
        for row in range(13):
            t = row/12
            taper = max(.025, np.sin(t * np.pi) ** .66)
            bulb = 1. + .52 * np.exp(-((t-.78)/.15)**2)
            for across in [-1., -.53, 0., .53, 1.]:
                hit = brow.at(cx+lean*t+.00044*np.sin(t*np.pi)+across*radius*taper*bulb, cy-length*t)
                ridge = (1.-across*across)*taper*bulb
                base_n = np.asarray(hit["n"])
                right = np.array([1.,0.,0.])
                right -= base_n*(right@base_n)
                right /= np.linalg.norm(right)
                normal = base_n + right * across * taper * .37
                hit["p"] = (np.array(hit["p"])+base_n*(.00020+.00042*ridge)).tolist()
                hit["n"] = (normal / np.linalg.norm(normal)).tolist()
                hit["coverage"] = .15 + .70*(1.-abs(across))**.48
                del hit["corners"]
                track.append(hit)
        data["tracks"].append(track)
    with tempfile.TemporaryDirectory(prefix="kael-brow-") as folder:
        pattern = Path(folder)/"brow.json"
        pattern.write_text(json.dumps(data))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_brow.gd"),
                        "--",str(pattern)],check=True)


if __name__ == "__main__":
    main()
