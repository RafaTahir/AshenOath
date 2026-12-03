"""Trace the cut edges of Mira's original C03 nail plates. Cook both hands.

Geometry is measured in C03 mesh space, in metres. A skin vertex may be split
at the leading edge of a nail: the dorsal plate and the skin beneath it have
different normals at the same position. Everything here lies on the lower of
those two original faces, with the source corner weights.
"""
from collections import defaultdict
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
PROJECT = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl


def unit(v):
    return v / max(np.linalg.norm(v), 1.e-12)


class Fingertips:
    def __init__(self):
        source = PROJECT / "assets_external/design_pack_v1/humans/C03_Mira_Fen.glb"
        _, doc, raw = gl._read(source)
        body = next(n for n in doc["nodes"] if n.get("name") == "C03_MotionFittedAssembly")
        part = next(p for p in doc["meshes"][body["mesh"]]["primitives"]
                    if doc["materials"][p["material"]]["name"] == "Mira_Fen_MI_Peasant")
        self.p, self.n, self.j, self.w = [
            np.array(gl._accessor(doc, raw, part["attributes"][name]))
            for name in ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0")]
        self.tri = np.array(gl._accessor(doc, raw, part["indices"])).reshape(-1, 3)
        _, self.weld = np.unique(self.p.round(6), axis=0, return_inverse=True)
        skin = doc["skins"][body["skin"]]
        self.names = [doc["nodes"][i]["name"] for i in skin["joints"]]
        ac = doc["accessors"][skin["inverseBindMatrices"]]
        view = doc["bufferViews"][ac["bufferView"]]
        matrices = np.ndarray((ac["count"], 16), "<f4", raw,
                              view.get("byteOffset", 0) + ac.get("byteOffset", 0),
                              (view.get("byteStride", 64), 4))
        self.rest = np.linalg.inv(matrices.reshape(-1, 4, 4).transpose(0, 2, 1))

    def free_edge(self, side, digit):
        start, end = [self.names.index(f"{digit}_{joint}_{side}") for joint in ("03", "04_leaf")]
        origin = self.rest[start, :3, 3]
        axis = unit(self.rest[end, :3, 3] - origin)
        dorsal = np.array([0., 1., 0.])
        dorsal = unit(dorsal - axis * (axis @ dorsal))
        width = unit(np.cross(axis, dorsal))
        weights = np.where(np.isin(self.j, [start, end]), self.w, 0.).sum(axis=1)
        along = (self.p - origin) @ axis
        tip = along[weights > .99].max()
        cap = self.tri[(weights[self.tri].min(axis=1) > .92) & (along[self.tri].max(axis=1) > tip * .64)]
        edges = defaultdict(list)
        for face in cap:
            for i in range(3):
                a, b, c = np.roll(face, -i)
                key = tuple(sorted((self.weld[a], self.weld[b])))
                edges[key].append((a, b, c))
        candidates = []
        for key, adjacent in edges.items():
            if len(adjacent) != 2:
                continue
            left, right = adjacent
            normals = [unit(self.n[a] + self.n[b]) for a, b, _ in adjacent]
            if normals[0] @ axis > normals[1] @ axis:
                lower, nlow, nplate = left, normals[0], normals[1]
            else:
                lower, nlow, nplate = right, normals[1], normals[0]
            a, b, c = lower
            delta = self.p[b] - self.p[a]
            length = np.linalg.norm(delta)
            if length < .0006 or along[[a, b]].min() < tip * .67:
                continue
            ledge = (nlow - nplate) @ axis
            if ledge < .20 or nplate @ dorsal < .27 or nlow @ axis < .30:
                continue
            across = abs(unit(delta) @ width)
            if across < .27:
                continue
            score = (along[a] + along[b]) / (2 * tip) + .48 * ledge + .18 * across
            candidates.append((score, key, lower))
        if not candidates:
            raise ValueError(f"No authored nail lip for {digit}_{side}")
        candidates.sort(reverse=True)
        # Follow one connected run at the front of the plate, along its actual
        # facets. Separate nail bed/cuticle creases are never joined to it.
        group = [candidates.pop(0)]
        endpoints = set(group[0][1])
        for _ in range(2):
            adjacent = [candidate for candidate in candidates if endpoints.intersection(candidate[1])]
            if not adjacent:
                break
            best = adjacent[0]
            group.append(best)
            endpoints.update(best[1])
            candidates.remove(best)
        return [row[2] for row in group]

    def finish(self, side):
        rows, faces = [], []
        palette = []

        def vertex(face, bary, height, shade):
            normal = unit(bary @ self.n[face])
            position = bary @ self.p[face] + height * normal
            source = defaultdict(float)
            for i, influence in zip(face, bary):
                for joint, weight in zip(self.j[i], self.w[i]):
                    if influence * weight > 1.e-8:
                        source[self.names[int(joint)]] += influence * weight
            bound = sorted(source, key=source.get, reverse=True)[:4]
            total = sum(source[joint] for joint in bound)
            for joint in bound:
                if joint not in palette:
                    palette.append(joint)
            weights = [source[joint] / total for joint in bound] + [0.] * (4-len(bound))
            slots = [palette.index(joint) for joint in bound] + [0] * (4-len(bound))
            rows.append([position.tolist(), normal.tolist(), slots, weights, shade])
            return len(rows)-1

        def triangle(a, b, c):
            points = np.array([rows[i][0] for i in (a, b, c)])
            normal = np.array(rows[a][1])
            faces.extend((a, c, b) if np.cross(points[1]-points[0], points[2]-points[0]) @ normal > 0 else (a, b, c))

        # These three fingers have a distinct modeled seam between nail and pulp.
        for count, digit in enumerate(("index", "middle", "ring")):
            edges = self.free_edge(side, digit)
            rng = np.random.default_rng(142 + count * 61 + int(side == "l") * 71)
            for order, indices in enumerate(edges[:1 if digit == "ring" else 3]):
                face = np.array(indices)
                a, b, c = self.p[face]
                depth = np.linalg.norm(np.cross(unit(b-a), c-a))
                if depth < .0003:
                    continue
                # Damp loam in the recess and a few dry crumbs at its lip.
                lo = .06 + rng.uniform(0., .09)
                hi = .90 - rng.uniform(0., .12)
                width = rng.uniform(.00060, .00114) * (.67 if digit == "ring" else 1.)
                prior = []
                for s in np.linspace(0., 1., 9):
                    u = lo + (hi - lo) * s
                    taper = .13 + .87 * math.sin(math.pi*s)**.60
                    noise = .86 + .22*math.sin(11.*s+count) + .07*math.cos(17.*s+order)
                    row = []
                    for v in (0., .42, 1.):
                        inset = min(.63, (.00013 + v*width*taper*noise)/depth)
                        bary = np.array([(1-u)*(1-inset), u*(1-inset), inset])
                        shade = .13 + .20*v + .21*math.sin(s*12+order)**2
                        row.append(vertex(face, bary, .000075 + .000105*taper*math.sin(v*math.pi), shade))
                    if prior:
                        for j in range(2):
                            triangle(prior[j], row[j], prior[j+1])
                            triangle(prior[j+1], row[j], row[j+1])
                    prior = row
                if not order and digit != "ring":
                    for u in (rng.uniform(.25,.37), rng.uniform(.64,.76)):
                        f = min(.65, (width*1.45+.00016)/depth)
                        dx = min(.071, .00020/np.linalg.norm(b-a))
                        dy = min(.1, .00022/depth)
                        corners = []
                        for x, y in ((u-dx,f),(u,f+dy),(u+dx,f-.16*dy),(u+.25*dx,f-.6*dy)):
                            corners.append(vertex(face, np.array([(1-x)*(1-y),x*(1-y),y]), .00010, .58))
                        top = vertex(face, np.array([(1-u)*(1-f),u*(1-f),f]), .00029, .98)
                        for j in range(4):
                            triangle(corners[j], corners[(j+1)%4], top)
        return {"corners":rows, "indices":faces, "palette":palette}


if __name__ == "__main__":
    donor = Fingertips()
    art = {side:donor.finish(side) for side in ("l","r")}
    with tempfile.TemporaryDirectory(prefix="mira-rootbed-earth-") as temp:
        directory = Path(temp)
        (directory/"project.godot").write_text("config_version=5\n")
        (directory/"hands.json").write_text(json.dumps(art, separators=(",",":")))
        output = PROJECT/"assets/narrative_props/greyfen/miras_rootbed_earth.res"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",temp,
                        "--script",str(HERE/"bake_rootbed_earth.gd"),"--",str(output)],check=True)
