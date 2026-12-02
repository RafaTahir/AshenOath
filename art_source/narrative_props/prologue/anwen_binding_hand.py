"""Pose Anwen's own right forearm, wrist and fingertips in the shrine memory."""

from pathlib import Path
import sys

import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ART / "art_recovery_v2/tools"))
import living_world_gltf_transport as gltf


def unit(vector):
    return vector / np.linalg.norm(vector)


def about(axis, radians):
    x, y, z = unit(np.asarray(axis))
    cross = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(radians) * cross + (1 - np.cos(radians)) * cross @ cross


def bind_hand(workdir, thread):
    source = ART.parent / "outputs/AshenOathTheRoadBetweenCrowns/assets_external/design_pack_v1/humans/C01_Anwen.glb"
    _, doc, binary = gltf._read(source)
    nodes = doc["nodes"]
    named = {node["name"]: index for index, node in enumerate(nodes)}
    body = nodes[named["Anwen_Review_body"]]
    mesh = doc["meshes"][body["mesh"]]
    part = next(p for p in mesh["primitives"] if doc["materials"][p["material"]]["name"] == "Anwen_Review_body_PBR")

    def read(attribute):
        return np.asarray(gltf._accessor(doc, binary, part["attributes"][attribute]))

    positions, normals = read("POSITION"), read("NORMAL")
    uv = read("TEXCOORD_0")
    joints, weights = read("JOINTS_0"), read("WEIGHTS_0")
    triangles = np.asarray(gltf._accessor(doc, binary, part["indices"])).reshape(-1, 3)
    skin = doc["skins"][body["skin"]]["joints"]
    rest = {i: np.reshape(matrix, (4, 4)).T for i, matrix in gltf._world_matrices(doc).items()}
    wrist = rest[named["hand_r"]][:3, 3]
    # Keep most of the real forearm. The cut is beyond the foreground even on
    # the wide layout; the fingers and native sleeve share their original seam.
    selected = triangles[np.all(positions[triangles, 0] < wrist[0] + 0.22, axis=1)]
    retained, indices = np.unique(selected, return_inverse=True)
    position, normal, uv = positions[retained], normals[retained], uv[retained].copy()
    joints, weights = joints[retained], weights[retained]
    # Each matrix is the bone's pose relative to bind space. Rotating an
    # upstream joint carries its already posed descendants with it.
    pose = {i: np.eye(4) for i in skin}

    def bend(bone, axis, angle):
        pivot = (pose[bone] @ rest[bone])[:3, 3]
        turn = np.eye(4)
        turn[:3, :3] = about(axis, angle)
        turn[:3, 3] = pivot - turn[:3, :3] @ pivot
        children = [bone]
        while children:
            child = children.pop()
            pose[child] = turn @ pose[child]
            children.extend(nodes[child].get("children", []))

    for digit, angles in {
        "index": (0.52, 0.87, 0.38), "middle": (0.49, 0.91, 0.50),
        "ring": (0.63, 0.98, 0.55), "pinky": (0.70, 1.02, 0.56),
    }.items():
        for segment, angle in enumerate(angles, 1):
            bend(named[f"{digit}_0{segment}_r"], [0, 0, 1], angle)

    def pinch(digit, target):
        chain = [named[f"{digit}_0{i}_r"] for i in range(1, 4)]
        leaf = named[f"{digit}_04_leaf_r"]
        direction = unit(rest[leaf][:3, 3] - rest[chain[-1]][:3, 3])
        distal = (joints == skin.index(chain[-1])) & (weights > 0.40)
        tips = position[np.any(distal, axis=1)]
        along = tips @ direction
        # Fit the pad itself. Leaf markers end inside the modeled nail.
        pad = tips[along > along.max() - 0.004].mean(axis=0)
        pad[1] -= 0.002
        pad = np.append(pad, 1.0)
        for _ in range(16):
            for joint in reversed(chain):
                point = (pose[chain[-1]] @ pad)[:3]
                pivot = (pose[joint] @ rest[joint])[:3, 3]
                current, desired = unit(point - pivot), unit(target - pivot)
                axis = np.cross(current, desired)
                if np.linalg.norm(axis) > 0.0001:
                    angle = np.arctan2(np.linalg.norm(axis), np.dot(current, desired))
                    bend(joint, axis, min(angle, 0.28))
        return (pose[chain[-1]] @ pad)[:3]

    grip = wrist + [-0.105, -0.065, 0.032]
    index_pad = pinch("index", grip + [-0.0017, 0, 0])
    thumb_pad = pinch("thumb", grip + [0.0017, 0, 0])
    contact = (index_pad + thumb_pad) * 0.5
    transforms = np.asarray([pose[i] for i in skin])
    blend = np.sum(transforms[joints] * weights[:, :, None, None], axis=1)
    position = np.einsum("nij,nj->ni", blend[:, :3, :3], position) + blend[:, :3, 3]
    normal = np.einsum("nij,nj->ni", np.linalg.inv(blend[:, :3, :3]).transpose(0, 2, 1), normal)

    # Enter from the near left. The thumb side sits low over the strand,
    # leaving space beneath the folded little fingers and above the crow.
    x_axis = unit(np.array([-0.72, 0.32, 0.62]))
    z_axis = about(x_axis, 0.44) @ unit(np.cross(x_axis, [0, 1, 0]))
    orient = np.column_stack((x_axis, np.cross(z_axis, x_axis), z_axis))
    position = (position - contact) @ orient.T + thread
    normal = normal @ orient.T
    normal /= np.linalg.norm(normal, axis=1)[:, None]

    material = doc["materials"][part["material"]]["pbrMetallicRoughness"]
    tex = doc["textures"][material["baseColorTexture"]["index"]]["source"]
    atlas = Image.open(source.parent / doc["images"][tex]["uri"]).convert("RGB")
    size = np.asarray(atlas.size)
    low = np.maximum(0, np.floor(uv.min(axis=0) * size).astype(int) - 2)
    high = np.minimum(size, np.ceil(uv.max(axis=0) * size).astype(int) + 2)
    tile = atlas.crop((*low, *high))
    tile.thumbnail((512, 512), Image.Resampling.LANCZOS)
    tile.save(workdir / "anwen_hand.png")
    uv = (uv * size - low) / (high - low)
    return {"pos": position.round(6).ravel().tolist(), "norm": normal.round(6).ravel().tolist(),
            "uv": uv.round(7).ravel().tolist(), "color": np.ones_like(position).ravel().tolist(),
            "idx": indices.reshape(-1, 3)[:, ::-1].ravel().tolist()}
