"""Oren's porch eyes. Borrow the standing boy's original skin, brow and eye maps."""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/oren_porch"))
from author_porch import Figure, GAME, Porch, SIDE, SOURCE, Source, UP, turn, young

OUTPUT = GAME / "assets/narrative_props/prologue/oren_seeks_the_bell_rope.res"
# Eye rotations in the boy's own head frame. Sella's hand comes in from his +X.
# His already-upturned head contributes another 13 degrees of elevation.
POSES = {
    "Keeper": (-4, 2, 0.0),
    "BellAbove": (-15, 22, 0.0),
    "MothersHand": (19, -17, 0.20),
    "ShieldEyes": (-4, 2, 0.75),
}


class FaceFront:
    """Nearest triangle in XY, retaining the actual eye/eyelid silhouette and UV."""
    def __init__(self, part):
        tri = part["tri"]
        p = part["POSITION"][tri]
        keep = (p[:, :, 1].max(1) > 1.67) & (p[:, :, 1].min(1) < 1.73)
        keep &= (abs(p[:, :, 0]).min(1) < .065) & (p[:, :, 2].max(1) > .035)
        self.a, b, c = p[keep].transpose(1, 0, 2)
        self.b = b - self.a
        self.c = c - self.a
        det = self.b[:, 0]*self.c[:, 1] - self.b[:, 1]*self.c[:, 0]
        self.inv = np.divide(1., det, out=np.zeros_like(det), where=abs(det) > 1e-11)
        self.uv = part["TEXCOORD_0"][tri[keep]]

    def hit(self, x, y):
        dx, dy = x - self.a[:, 0], y - self.a[:, 1]
        v = (dx*self.c[:, 1] - dy*self.c[:, 0])*self.inv
        w = (self.b[:, 0]*dy - self.b[:, 1]*dx)*self.inv
        inside = (self.inv != 0) & (v >= 0) & (w >= 0) & (v+w <= 1)
        if not inside.any():
            return None
        depth = self.a[:, 2] + v*self.b[:, 2] + w*self.c[:, 2]
        i = np.argmax(np.where(inside, depth, -np.inf))
        return depth[i], (1-v[i]-w[i])*self.uv[i, 0]+v[i]*self.uv[i, 1]+w[i]*self.uv[i, 2]


def lid_columns(eye, face, sign):
    def visible(x, y):
        e = eye.hit(x, y)
        s = face.hit(x, y)
        return e is not None and (s is None or e[0] > s[0])

    columns = []
    for distance in np.linspace(.0188, .04875, 39):
        x = sign * distance
        ys = [y for y in np.linspace(1.6834, 1.7137, 78) if visible(x, y)]
        if len(ys) < 2:
            continue
        top = ys[-1]
        hi = top + .00042
        for _ in range(9):
            mid = (top + hi) / 2
            if visible(x, mid):
                top = mid
            else:
                hi = mid
        # A sewn-on edge would show in the upward look. Root the entire mobile
        # margin beneath the real skin and use skin UVs from the lid just above it.
        for rise in (.0006, .0012, .0018, .0025):
            anchor = face.hit(x, hi + rise)
            if anchor is not None:
                break
        if anchor is not None:
            columns.append((x, ys[0], hi, anchor))
    if len(columns) < 6:
        raise ValueError("The donor's open eye lacks an upper-lid contour")
    return columns


def eyelid(fig, pose, columns, eye, face, closure, side):
    pts, uv, triangles = [], [], []
    for col, (x, low, top, anchor) in enumerate(columns):
        for row, t in enumerate((0., .32, .76, 1.)):
            y = top + .0008*(1-t) + t*(.00015 - closure*(top-low))
            e = eye.hit(x, y)
            s = face.hit(x, y)
            edge = e[0] if e is not None else anchor[0]-.001
            base = s[0] if s is not None else edge
            # Where the lid emerges over the globe it clears the cornea by
            # less than a millimetre. The gathered upper edge remains buried.
            z = max(base-.0004, edge+.00030*t) + .00015*math.sin(math.pi*t)*closure
            pts.append(pose.dressed("Head", np.array([x, y, z])))
            uv.append(anchor[1])
            if row and col:
                i = col*4+row
                pair = [(i-5, i-1, i), (i-5, i, i-4)]
                triangles.extend([p[::-1] for p in pair] if side > 0 else pair)
    fig.add("UpperLids", pts, triangles, uv)


def shape(name, pose, donor, eye, skin, contours):
    fig = Figure()
    yaw, pitch, close = POSES[name]
    part = donor.parts["Eyes"]
    raw = part["POSITION"]
    points = raw.copy()
    for side in (-1, 1):
        mask = side*raw[:, 0] > 0
        sphere = np.unique(raw[mask], axis=0)
        fit = np.column_stack([2*sphere, np.ones(len(sphere))])
        center = np.linalg.lstsq(fit, np.sum(sphere*sphere, axis=1), rcond=None)[0][:3]
        # Rotation before Oren's youthful head fit maintains the shape of the
        # two mildly oval finished globes and keeps the original atlas on them.
        convergence = .75 if name == "MothersHand" else .25
        rotation = turn(UP, math.radians(yaw-side*convergence)) @ turn(SIDE, math.radians(-pitch))
        points[mask] = center + (raw[mask]-center) @ rotation.T
    fig.add("WarmEyes", pose.skin(part, young(points)), part["tri"], part["TEXCOORD_0"])

    brow = donor.parts["Eyebrows"]
    points = brow["POSITION"].copy()
    x = points[:, 0]
    points[:, 1] = 1.708 + (points[:, 1]-1.708)*.72
    arch = np.exp(-((abs(x)-.031)/.022)**2)
    inner = np.exp(-((abs(x)-.018)/.015)**2)
    if name == "BellAbove":
        lift = arch*(.0039-.0011*(x>0))+.0007*inner
    elif name == "MothersHand":
        lift = .0016*inner*(x>0)-.0009*arch*(x<0)
    elif name == "ShieldEyes":
        lift = -.0022*arch
    else:
        lift = 0.
    points[:, 1] += lift
    points[:, 2] -= .12*lift
    fig.add("Brows", pose.skin(brow, young(points)), brow["tri"], brow["TEXCOORD_0"])
    for side, cols in contours.items():
        eyelid(fig, pose, cols, eye, skin, close, side)
    return fig.surfaces


def main():
    donor = Source(SOURCE / "runtime/Universal_Male_FullBody_1K.gltf")
    pose = Porch(donor, Source(SOURCE / "Male_Peasant.gltf"))
    eye = FaceFront(donor.parts["Eyes"])
    skin = FaceFront(donor.parts["SuperHero_Male"])
    contours = {side: lid_columns(eye, skin, side) for side in (-1, 1)}
    data = {name: shape(name, pose, donor, eye, skin, contours) for name in POSES}
    with tempfile.TemporaryDirectory(prefix="oren-porch-gaze-") as temp:
        work = Path(temp)
        (work / "project.godot").write_text("config_version=5\n")
        (work / "gaze.json").write_text(json.dumps(data, separators=(",", ":")))
        subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(work),
                        "--script", str(HERE / "bake_gaze.gd"), "--", str(OUTPUT)], check=True)
    finisher = ROOT / "art_source/character_resource_blocks/finish.py"
    subprocess.run([sys.executable, str(finisher), str(OUTPUT)], check=True)
    print(f"Oren's porch gaze: {OUTPUT.stat().st_size:,} native bytes")


if __name__ == "__main__":
    main()
