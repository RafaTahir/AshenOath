"""Pose Anwen's own C01 thumb and index around a coin, then free its rim."""
from pathlib import Path
import json
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT/"art_source/narrative_props/prologue"))
from author_oren_wash_hand import Hand, DIGITS, gltf, hand_frame, unit

OUT = GAME/"assets/narrative_props/greyfen/anwen_counts_the_silver_hand.res"


class CountingHand(Hand):
    def __init__(self):
        source = GAME/"assets_external/design_pack_v1/humans/C01_Anwen.glb"
        _, doc, raw = gltf._read(source)
        self.nodes = doc["nodes"]
        self.named = {node["name"]: i for i, node in enumerate(self.nodes)}
        body = self.nodes[self.named["Anwen_Review_body"]]
        part = next(p for p in doc["meshes"][body["mesh"]]["primitives"]
                    if doc["materials"][p["material"]]["name"] == "Anwen_Review_body_PBR")
        def read(key):
            return np.asarray(gltf._accessor(doc, raw, part["attributes"][key]))
        self.skin = doc["skins"][body["skin"]]["joints"]
        self.slots = {bone: i for i, bone in enumerate(self.skin)}
        world = gltf._world_matrices(doc)
        self.wrist = np.asarray(world[self.named["hand_r"]])[12:15]
        self.pivots = {i: np.asarray(world[i])[12:15]-self.wrist for i in self.skin}
        pts = read("POSITION")
        tris = np.asarray(gltf._accessor(doc, raw, part["indices"])).reshape(-1, 3)
        # Use the same atlas rectangle as the C01 hand on the keeper's spool.
        kept = tris[np.all(pts[tris, 0] < self.wrist[0] + .22, axis=1)]
        chosen, ix = np.unique(kept, return_inverse=True)
        self.tris = ix.reshape(-1, 3)
        self.pos = pts[chosen]-self.wrist
        self.nor = read("NORMAL")[chosen]
        self.bones, self.weights = read("JOINTS_0")[chosen].astype(int), read("WEIGHTS_0")[chosen]
        from PIL import Image
        tex = doc["materials"][part["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        with Image.open(source.parent/doc["images"][doc["textures"][tex]["source"]]["uri"]) as image:
            size = np.asarray(image.size)
        uv = read("TEXCOORD_0")[chosen]
        lo = np.maximum(0, np.floor(uv.min(0)*size).astype(int)-2)
        hi = np.minimum(size, np.ceil(uv.max(0)*size).astype(int)+2)
        self.uv = (uv*size-lo)/(hi-lo)
        self.frame, self.rest = np.eye(3), np.zeros(3)
        self.fingers = {name: self.digit(name) for name in DIGITS}

    def form(self, opened):
        self.pose = {bone: np.eye(4) for bone in self.skin}
        for name, angles in (("index", (.40, .76, .26)), ("middle", (.55, .94, .36)),
                             ("ring", (.65, 1.01, .45)), ("pinky", (.75, 1.02, .44))):
            for bone, bend in zip(self.fingers[name]["chain"], angles):
                self.bend(bone, [0., 0., 1.], bend)
        grip = np.array([-.109, -.056, .028])
        # Determine the pinch axis from the modeled tip pads' natural approach.
        direction = unit(self.fingers["thumb"]["pad"]-self.fingers["index"]["pad"])
        direction = unit(direction*np.array([.15, .28, 1.]))
        span = .011 if opened else .0009
        if opened:
            grip = self.grasp + np.array([.002, .007, 0.])
        # Both terminal joints have finite reach. Project the common grip into
        # their overlapping range before adopting its actual midpoint.
        for _ in range(24):
            for name, sign in (("thumb", 1), ("index", -1)):
                self.pose_pad(self.fingers[name], grip+direction*span*sign)
            pads = []
            for name in ("thumb", "index"):
                f = self.fingers[name]
                pads.append((self.pose[f["chain"][-1]] @ np.r_[f["pad"], 1.])[:3])
            if np.linalg.norm(pads[0]-pads[1]-2*span*direction) < .00015:
                break
            grip = np.mean(pads, axis=0)
        if not opened:
            self.grasp = np.mean(pads, axis=0)
        transforms = np.asarray([self.pose[i] for i in self.skin])
        bind = np.sum(transforms[self.bones]*self.weights[:, :, None, None], axis=1)
        p = np.einsum("nij,nj->ni", bind[:, :3, :3], self.pos)+bind[:, :3, 3]
        n = np.einsum("nij,nj->ni", np.linalg.inv(bind[:, :3, :3]).transpose(0, 2, 1), self.nor)
        # The hand enters from the table's left foreground, palm towards the
        # wood; the right sleeve carries on towards the keeper and past camera.
        if not opened:
            self.center = np.mean(pads, axis=0)
            self.orient = hand_frame([-.76, .58, -.30], -.16)
        p = (p-self.center) @ self.orient.T
        n = n @ self.orient.T
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        return p, n, [(pad-self.center) @ self.orient.T for pad in pads]


def main():
    hand = CountingHand()
    shut, sn, pads = hand.form(False)
    opened, on, _ = hand.form(True)
    data = {"p": shut, "n": sn, "dp": opened-shut, "dn": on-sn, "uv": hand.uv,
            "indices": hand.tris[:, ::-1], "face": unit(pads[0]-pads[1])}
    serial = {k: np.asarray(v).round(7).flatten().tolist() for k, v in data.items()}
    with tempfile.TemporaryDirectory(prefix="anwen-silver-") as directory:
        work = Path(directory)
        (work/"project.godot").write_text("config_version=5\n")
        (work/"hand.json").write_text(json.dumps(serial, separators=(",", ":")))
        subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(work),
                        "--script", str(HERE/"bake_hand.gd"), "--", str(OUT)], check=True)
    subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
                    "--script", str(HERE/"bake_purses.gd")], check=True)
    assets = [OUT, OUT.with_name("anwens_contract_bags.res"), OUT.with_name("anwens_contract_silver.res")]
    subprocess.run([sys.executable, str(ROOT/"art_source/character_resource_blocks/finish.py"),
                    *map(str, assets)], check=True)
    print("Anwen’s actual pinch faces", unit(pads[0]-pads[1]), "pad separation", np.linalg.norm(pads[0]-pads[1]))


if __name__ == "__main__":
    main()
