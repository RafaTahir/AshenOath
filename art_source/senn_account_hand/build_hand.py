"""Bake Captain Senn's Chapter 20 table insert from his retained C07 body.

Run with the art Python through the Mint launcher. Godot reads the authored
local joint turns, then binds cropped copies of his two live body materials.
No part of the actor or his stance is modified.
"""
import argparse
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
GAME = REPO / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(REPO / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

OUTPUT = "res://assets/characters/senn_account_hand.res"
SURFACES = ("Captain_Senn_MI_Ranger", "Captain_Senn_MI_Regular_Male")
FINGERS = ("index", "middle", "ring", "pinky", "thumb")
# The GLTF's right arm runs along -X. On the table +Z goes to fingertips,
# +X to Senn's thumb. The root lies directly under the actual wrist.
TABLE = np.array([[0., 0., 1.], [0., 1., 0.], [-1., 0., 0.]])
WRIST_Y = .029
SLEEVE_END = -.207


def unit(vector):
    return vector / np.maximum(np.linalg.norm(vector, axis=-1, keepdims=True), 1.e-12)


def rotation(axis, angle):
    x, y, z = unit(np.asarray(axis))
    skew = np.array([[0., -z, y], [z, 0., -x], [-y, x, 0.]])
    return np.eye(3) + math.sin(angle) * skew + (1. - math.cos(angle)) * (skew @ skew)


def quaternion_matrix(q):
    xyz = np.asarray(q[:3])
    sine = np.linalg.norm(xyz)
    return rotation(xyz, 2. * math.atan2(sine, q[3])) if sine > 1.e-12 else np.eye(3)


def pack(array, precision=7):
    return np.round(array, precision).ravel().tolist()


class Actor:
    def __init__(self):
        source = GAME / "assets_external/design_pack_v1/humans/C07_Captain_Senn.glb"
        _, doc, binary = gltf._read(source)
        self.nodes = doc["nodes"]
        self.names = {n["name"]: i for i, n in enumerate(self.nodes)}
        body = self.nodes[self.names["C07_MotionFittedAssembly"]]
        self.skin = doc["skins"][body["skin"]]["joints"]
        self.world = {i: np.asarray(mat).reshape(4, 4).T for i, mat in gltf._world_matrices(doc).items()}
        self.wrist = self.world[self.names["hand_r"]][:3, 3]
        self.pose = {i: np.eye(4) for i in self.skin}
        self.surfaces = []
        for part in doc["meshes"][body["mesh"]]["primitives"]:
            name = doc["materials"][part["material"]]["name"]
            if name not in SURFACES:
                continue
            def read(attribute):
                return np.asarray(gltf._accessor(doc, binary, part["attributes"][attribute]))
            vertices = read("POSITION")
            triangles = np.asarray(gltf._accessor(doc, binary, part["indices"])).reshape(-1, 3)
            keep = triangles[np.any(vertices[triangles, 0] < self.wrist[0] - SLEEVE_END, axis=1)]
            rows, inverse = np.unique(keep, return_inverse=True)
            weights = read("WEIGHTS_0")[rows]
            weights = weights / np.maximum(weights.sum(axis=1, keepdims=True), 1.e-10)
            colors = read("COLOR_0")[rows]
            if colors.shape[1] == 3:
                colors = np.column_stack((colors, np.ones(len(colors))))
            self.surfaces.append(dict(name=name, vertices=vertices[rows], normals=read("NORMAL")[rows],
                                      uv=read("TEXCOORD_0")[rows], colors=colors,
                                      bones=read("JOINTS_0")[rows].astype(int), weights=weights,
                                      indices=inverse.reshape(-1, 3)))

    def turn(self, joint, orientation):
        bone = self.names[joint]
        pivot = (self.pose[bone] @ self.world[bone])[:3, 3]
        binding = np.eye(4)
        binding[:3, :3] = orientation
        binding[:3, 3] = pivot - orientation @ pivot
        descendants = [bone]
        while descendants:
            child = descendants.pop()
            if child in self.pose:
                self.pose[child] = binding @ self.pose[child]
            descendants.extend(self.nodes[child].get("children", []))

    def local_turn(self, joint, quat):
        i = self.names[joint]
        basis = (self.pose[i] @ self.world[i])[:3, :3]
        # Strip scale carried by the imported armature, leaving the actual
        # bind's orientation for the existing modifier's local quaternion.
        u, _, vt = np.linalg.svd(basis)
        axes = u @ vt
        self.turn(joint, axes @ quaternion_matrix(quat) @ axes.T)

    def points(self, surface):
        transforms = np.asarray([self.pose[i] for i in self.skin])
        weights = surface["weights"]
        matrices = np.sum(transforms[surface["bones"]] * weights[:, :, None, None], axis=1)
        points = np.einsum("nij,nj->ni", matrices[:, :3, :3], surface["vertices"]) + matrices[:, :3, 3]
        normal = np.einsum("nij,nj->ni", np.linalg.inv(matrices[:, :3, :3]).transpose(0, 2, 1), surface["normals"])
        return points, unit(normal)

    def contact(self, finger):
        surface = next(s for s in self.surfaces if s["name"] == SURFACES[1])
        end = self.names[finger + "_03_r"]
        next_bone = self.names[finger + "_04_leaf_r"]
        slot = self.skin.index(end)
        use = np.sum((surface["bones"] == slot) * surface["weights"], axis=1) > .47
        points, _ = self.points(surface)
        distal = points[use]
        direction = self.pose[end][:3, :3] @ unit(self.world[next_bone][:3, 3] - self.world[end][:3, 3])
        station = distal @ direction
        pad = distal[station > station.max() - .010]
        return pad[np.argmin(pad[:, 1])]

    def lay_hand(self, turns):
        # The exact healed shape is present at rest AND when the finger lifts.
        self.local_turn("pinky_02_r", turns["middle"])
        self.local_turn("pinky_03_r", turns["tip"])
        # Open the naturally opposed thumb onto its fleshy pad and settle the
        # other four individually. The hip/shoulder of the standing model
        # plays no part in the close-up's tangent basis.
        for finger in FINGERS:
            base = self.names[finger + "_01_r"]
            for _ in range(3):
                joint = (self.pose[base] @ self.world[base])[:3, 3]
                pad = self.contact(finger)
                span = pad - joint
                target_height = self.wrist[1] - WRIST_Y + .0003 - joint[1]
                flat = span.copy()
                flat[1] = 0.
                angle = math.asin(np.clip(target_height / np.linalg.norm(span), -.995, .995))
                angle -= math.atan2(span[1], np.linalg.norm(flat))
                self.turn(finger + "_01_r", rotation(np.cross(flat, [0., 1., 0.]), angle))

    def flex_little_finger(self):
        # The metacarpal remains down. A slight MCP extension lifts the pad
        # by 10 mm. Keep the old lateral break in both joint rotations.
        root = self.names["pinky_01_r"]
        base = self.world[root][:3, 3]
        pad = self.contact("pinky") - base
        flat = pad.copy()
        flat[1] = 0.
        angle = math.asin((pad[1] + .0100) / np.linalg.norm(pad))
        angle -= math.atan2(pad[1], np.linalg.norm(flat))
        self.turn("pinky_01_r", rotation(np.cross(flat, [0., 1., 0.]), angle))

    def on_table(self, surface):
        points, normals = self.points(surface)
        points = (points - self.wrist) @ TABLE.T
        normals = normals @ TABLE.T
        # The padded sleeve leaves the wrist obliquely towards the elbow.
        # At the cuff this curve starts flat so the skin/sleeve seam is kept.
        t = np.clip(-points[:, 2] / .207, 0., 1.)
        points[:, 1] += WRIST_Y + .047 * t * t * (3. - 2. * t)
        slope = -.047 * 6. * t * (1. - t) / .207
        normals[:, 2] -= slope * normals[:, 1]
        # Compress only the contact surface of the glove/pads onto the board.
        points[:, 1] = np.maximum(0., points[:, 1])
        return points, unit(normals)


def crop_triangles(surface, rest, raised):
    # Clip the original sleeve rather than terminating it on an arbitrary
    # triangle row. Keys preserve the original UV seams on both materials.
    p, n = rest
    q, m = raised
    data = np.column_stack((p, n, q, m, surface["uv"], surface["colors"]))
    vertices, triangles, rows = [], [], {}
    def index(key, row):
        if key not in rows:
            rows[key] = len(vertices)
            vertices.append(row)
        return rows[key]
    for face in surface["indices"]:
        polygon = []
        for a, b in zip(face, np.roll(face, -1)):
            va, vb = data[a], data[b]
            inside_a, inside_b = va[2] >= SLEEVE_END, vb[2] >= SLEEVE_END
            if inside_a:
                polygon.append(index(int(a), va))
            if inside_a != inside_b:
                fraction = (SLEEVE_END - va[2]) / (vb[2] - va[2])
                polygon.append(index((min(a, b), max(a, b)), va + fraction * (vb - va)))
        for k in range(1, len(polygon) - 1):
            triangles.append((polygon[0], polygon[k], polygon[k + 1]))
    return np.array(vertices), np.array(triangles)


def tangents(points, normals, uv, triangles):
    accum = np.zeros_like(points)
    bitangents = np.zeros_like(points)
    edges = points[triangles[:, 1:]] - points[triangles[:, 0]][:, None, :]
    uv_edges = uv[triangles[:, 1:]] - uv[triangles[:, 0]][:, None, :]
    det = uv_edges[:, 0, 0] * uv_edges[:, 1, 1] - uv_edges[:, 0, 1] * uv_edges[:, 1, 0]
    factor = np.divide(1., det, out=np.zeros_like(det), where=np.abs(det) > 1.e-12)
    tangent = (edges[:, 0] * uv_edges[:, 1, 1, None] - edges[:, 1] * uv_edges[:, 0, 1, None]) * factor[:, None]
    bitangent = (edges[:, 1] * uv_edges[:, 0, 0, None] - edges[:, 0] * uv_edges[:, 1, 0, None]) * factor[:, None]
    for col in triangles.T:
        np.add.at(accum, col, tangent)
        np.add.at(bitangents, col, bitangent)
    accum -= normals * np.sum(normals * accum, axis=1, keepdims=True)
    missing = np.linalg.norm(accum, axis=1) < 1.e-8
    axes = np.eye(3)[np.argmin(np.abs(normals[missing]), axis=1)]
    accum[missing] = np.cross(axes, normals[missing])
    tangent = unit(accum)
    handed = np.where(np.sum(np.cross(normals, tangent) * bitangents, axis=1) < 0., -1., 1.)
    return np.column_stack((tangent, handed))


def surface_data(surface, rest, raised):
    data, tri = crop_triangles(surface, rest, raised)
    pos, normal = data[:, :3], unit(data[:, 3:6])
    lifted, lifted_normal = data[:, 6:9], unit(data[:, 9:12])
    uv = data[:, 12:14]
    base_tangent = tangents(pos, normal, uv, tri)
    lifted_tangent = tangents(lifted, lifted_normal, uv, tri)
    tangent_delta = lifted_tangent - base_tangent
    tangent_delta[:, 3] = 0.
    return dict(material=surface["name"], vertices=pack(pos), normals=pack(normal),
                tangents=pack(base_tangent), colors=pack(data[:, 14:18]), uv=pack(uv),
                indices=tri[:, ::-1].ravel().tolist(), lift=pack(lifted - pos),
                normal_delta=pack(lifted_normal - normal), tangent_delta=pack(tangent_delta))


def build(godot):
    def native(*args):
        subprocess.run([godot, "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
                        "--script", str(HERE / "bake_hand.gd"), "--", *map(str, args)], check=True)
    with tempfile.TemporaryDirectory(prefix="ao-senn-account-hand-") as tmp:
        fit_file = Path(tmp) / "turns.json"
        bake_file = Path(tmp) / "mesh.json"
        native("read_turns", fit_file)
        hand = Actor()
        hand.lay_hand(json.loads(fit_file.read_text()))
        resting = [hand.on_table(s) for s in hand.surfaces]
        pad = (hand.contact("pinky") - hand.wrist) @ TABLE.T + [0., WRIST_Y, 0.]
        hand.flex_little_finger()
        raised = [hand.on_table(s) for s in hand.surfaces]
        tip = (hand.contact("pinky") - hand.wrist) @ TABLE.T + [0., WRIST_Y, 0.]
        rows = [surface_data(s, r, h) for s, r, h in zip(hand.surfaces, resting, raised)]
        bake_file.write_text(json.dumps(rows, separators=(",", ":")))
        native("mesh", bake_file, OUTPUT)
        coords = np.concatenate([np.reshape(s["vertices"], (-1, 3)) for s in rows])
        print("Bounds", np.round(coords.min(0), 4), np.round(coords.max(0), 4))
        print("Little-finger pad, rest and lifted", np.round(pad, 4), np.round(tip, 4))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    build(parser.parse_args().godot)
