"""Level the retained Greyfen wagon on its axle and lower its original rear gate.

Run with the project art Python. Oren's seat is sampled on the opened inside
face of the two real tailboards. The rims and spokes turn about the old axle.
"""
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
SOURCE = GAME / "assets_external/environment/village/Prop_Wagon.gltf"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
from living_world_gltf_transport import _accessor


def islands(points, triangles):
    _, welded = np.unique(np.round(points, 5), axis=0, return_inverse=True)
    parent = list(range(int(welded.max()) + 1))

    def root(v):
        while parent[v] != v:
            parent[v] = parent[parent[v]]
            v = parent[v]
        return v

    for a, b, c in welded[triangles]:
        group = root(a)
        parent[root(b)] = group
        parent[root(c)] = group
    return np.array([root(i) for i in welded[triangles[:, 0]]])


def pitch(angle):
    c, s = math.cos(angle), math.sin(angle)
    return np.array([[1., 0., 0.], [0., c, -s], [0., s, c]])


def levels_at(faces, x, z):
    """Upper contact points along a vertical ray, in source wagon coordinates."""
    levels = []
    for a, b, c in faces:
        ab, ac = b - a, c - a
        axes = np.column_stack((ab[[0, 2]], ac[[0, 2]]))
        if abs(np.linalg.det(axes)) < 1e-9:
            continue
        u, v = np.linalg.solve(axes, [x - a[0], z - a[2]])
        if min(u, v, 1 - u - v) >= -1e-5:
            levels.append(a[1] + u * ab[1] + v * ac[1])
    return levels


def cargo_supports(top):
    # Stand the stave rings and the feet of the crate on the same plank tops.
    # The bed contains narrow open seams. Fit across the actual footprint.
    anchors = {}
    for name, x, z, half_x, half_z in [
        ("SaltBarrel1", -.302, -2.42, .245, .245),
        ("SaltBarrel2", .293, -2.20, .225, .225),
        ("IronFittingsCrate", -.035, -1.43, .36, .24),
        ("TokenSack", .272, -.895, .108, .094),
    ]:
        contacts = []
        for dx in np.linspace(-half_x, half_x, 5):
            for dz in np.linspace(-half_z, half_z, 5):
                heights = levels_at(top, x + dx, z + dz)
                if heights:
                    contacts.append((dx, dz, max(heights)))
        if len(contacts) < 5:
            raise ValueError(f"{name} has no plank under its feet")
        contacts = np.array(contacts)
        axes = np.column_stack([contacts[:, :2], np.ones(len(contacts))])
        a, b, height = np.linalg.lstsq(axes, contacts[:, 2], rcond=None)[0]
        normal = np.array([-a, 1, -b])
        anchors[name] = dict(point=[x, height, z], normal=(normal/np.linalg.norm(normal)).tolist())
    return anchors


def main():
    doc = json.loads(SOURCE.read_text())
    binary = (SOURCE.parent / doc["buffers"][0]["uri"]).read_bytes()
    prim, = doc["meshes"][0]["primitives"]
    attrs = prim["attributes"]
    p, n, uv = (np.asarray(_accessor(doc, binary, attrs[name])) for name in ("POSITION", "NORMAL", "TEXCOORD_0"))
    tri = np.asarray(_accessor(doc, binary, prim["indices"]), dtype=int).reshape(-1, 3)
    label = islands(p, tri)
    groups = {"Bed": [], "LeftWheel": [], "RightWheel": [], "Gate": []}
    for bucket in np.unique(label):
        faces = tri[label == bucket]
        vertices = p[np.unique(faces)]
        lo, hi = vertices.min(axis=0), vertices.max(axis=0)
        if hi[0] < -.80:
            name = "LeftWheel"
        elif lo[0] > .80:
            name = "RightWheel"
        elif hi[2] < -2.85 and lo[1] > .7:
            name = "Gate"
        else:
            name = "Bed"
        groups[name].append(faces)
    parts = {}
    axle = np.array([0., .555, -2.3615])
    level = pitch(-math.atan(.236))
    hinge = np.array([0., .743, -2.981])
    hinge = (hinge - axle) @ level.T + axle
    # Lay the inner face level on its stays. The old gate rakes backward,
    # so the hinge travels slightly less than a right angle.
    boards = np.concatenate(groups["Gate"])
    faces = p[boards] @ level.T
    area = np.cross(faces[:, 1] - faces[:, 0], faces[:, 2] - faces[:, 0])
    inward = n[boards].mean(axis=1) @ level.T
    inner = inward[:, 2] > .90
    facing = np.sign((area[inner] * inward[inner]).sum(axis=1))
    plank_normal = (area[inner] * facing[:, None]).sum(axis=0)
    lower = pitch(-math.atan2(plank_normal[2], plank_normal[1]))
    for name, faces in groups.items():
        triangles = np.concatenate(faces)
        ids, index = np.unique(triangles, return_inverse=True)
        verts = p[ids].copy()
        normals = n[ids].copy()
        origin = np.zeros(3)
        if name in ("LeftWheel", "RightWheel"):
            lo, hi = verts.min(axis=0), verts.max(axis=0)
            origin = (lo + hi) * .5
        else:
            verts = (verts - axle) @ level.T + axle
            normals = normals @ level.T
            if name == "Gate":
                verts = (verts - hinge) @ lower.T + hinge
                normals = normals @ lower.T
        faces_local = index.reshape(-1, 3)
        parts[name] = dict(p=(verts - origin).round(6).ravel().tolist(),
                           n=normals.round(6).ravel().tolist(), uv=uv[ids].round(6).ravel().tolist(),
                           i=faces_local[:, ::-1].ravel().tolist(), origin=origin.tolist())
        flat = verts[faces_local]
        face_normals = normals[faces_local].mean(axis=1)
        upward = flat[face_normals[:, 1] > .85]
        if name == "Bed":
            deck = upward[(upward[:, :, 1].max(axis=1) < .75) &
                          (upward[:, :, 1].min(axis=1) > .55)]
            parts["cargo"] = cargo_supports(deck)
        elif name == "LeftWheel":
            parts["rim_radius"] = float((hi[1] - lo[1]) * .5)
            parts["rim_bottom"] = float(lo[1])
        elif name == "Gate":
            # Intersect an exact x-slice of the rail to account for its bevel.
            seat_x = .035
            intersections = []
            for points in upward:
                for a, b in zip(points, np.roll(points, -1, axis=0)):
                    if min(a[0], b[0]) <= seat_x <= max(a[0], b[0]) and abs(b[0]-a[0]) > 1e-8:
                        intersections.append(a + (b-a) * ((seat_x-a[0])/(b[0]-a[0])))
            edge = min(intersections, key=lambda point: point[2])
            seat_z = float(edge[2]) + .125
            seat_y = max(levels_at(upward, seat_x, seat_z))
            parts["seat"] = [seat_x, float(seat_y), seat_z]
            parts["board_edge"] = edge.tolist()
    parts["axle_z"] = float(axle[2])
    with tempfile.TemporaryDirectory(prefix="oren-leaves-home-") as temp:
        layout = Path(temp) / "cart.json"
        layout.write_text(json.dumps(parts, separators=(",", ":")))
        subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
                        "--script", str(HERE / "bake_departing_wagon.gd"), "--", str(layout)], check=True)


if __name__ == "__main__":
    main()
