"""Bake Sella's seated question using her original gate anatomy, hair and tailoring."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
GATE = HERE.parent / "narrative_props/prologue"
sys.path.insert(0, str(GATE))
from author_sella_gate import (
    FRONT, GAME, SCALE, SIDE, SOURCE, UP, Figure, Pose, Source, V,
    body_parts, clothes, finish_portraits, gathered_hair, materials, sculpt_head, turn,
)

OUTPUT = GAME / "assets/narrative_props/prologue/sella_asks_anwen.res"
LAYERS = {"face", "mouth_split", "brows", "eyes", "bodice", "sleeves", "collar", "hair", "hair_lights"}
POSES = (
    # Absolute head pitch and yaw, ocular pitch, release of the lower lip.
    ("Hand", .245, -.210, .170, 0.),
    ("EyesUp", .230, -.213, -.165, .10),
    ("Keeper", -.095, -.260, -.113, .46),
    ("Question", -.085, -.265, -.119, 1.),
)


class SeatedPortrait(Pose):
    def __init__(self, female, pitch, yaw, ocular, release):
        self.base, self.p = female, female.pivots
        self.at, self.r = {}, {}
        self.ocular = ocular
        self.release = release
        self.at["pelvis"] = SCALE * self.p["pelvis"] - V([0., 1.15, 0.])
        self.r["pelvis"] = turn(UP, -.04)
        for name, torso_yaw, torso_pitch in [
            ("spine_01", -.06, .030), ("spine_02", -.08, .055),
            ("spine_03", -.09, .064), ("neck_01", yaw*.65, pitch*.51),
            ("Head", yaw, pitch),
        ]:
            self.orient(name, turn(UP, torso_yaw) @ turn(SIDE, torso_pitch))
        for side, sign in (("r", -1.), ("l", 1.)):
            # Relaxed upper arms forward of the torso; the forearms are out of shot.
            self.orient("upperarm_"+side, turn(UP, -.08) @ turn(FRONT, -1.27*sign))
            self.orient("lowerarm_"+side, self.rotation("upperarm_"+side) @ turn(UP, -.6*sign))

    def skin(self, part, points):
        points = points.copy()
        if part is self.base.parts["Eyes"]:
            for sign in (-1, 1):
                rows = points[:, 0]*sign > 0
                p = points[rows]
                # The original eyeballs are spherical. Rotate their own UV-mapped
                # irises about their fitted centres and leave the sockets in place.
                fit = np.column_stack((2*p, np.ones(len(p))))
                center = np.linalg.lstsq(fit, np.sum(p*p, axis=1), rcond=None)[0][:3]
                rotation = turn(UP, -.082-sign*.021) @ turn(SIDE, self.ocular)
                points[rows] = center + (p-center) @ rotation.T
        elif part is self.base.parts["Superhero_Female"]:
            x, y, z = points.T.copy()
            # The original upper lids follow the eyes a little. The iris and
            # the tired lid do different work, as the eyes move before the chin.
            upper_edge = np.exp(-((abs(x)-.035)/.016)**2 - ((y-1.663)/.008)**2)
            points[:, 1] -= .0052*self.ocular*upper_edge*np.clip((z-.044)/.018, 0, 1)
            # A small breath releases her lower lip. Keep the dry corner and
            # the upper lip seated on their original skin; this is not lip-sync.
            lower_lip = np.exp(-(x/.019)**2 - ((y-1.579)/.008)**2)
            points[:, 1] -= .0014*self.release*lower_lip*np.clip((z-.050)/.017, 0, 1)
        return super().skin(part, points)


def face_marks(pose, female, fig):
    eye = female.parts["Eyes"]
    rest = sculpt_head(eye["POSITION"])
    original = pose.skin(eye, rest)
    eyes = []
    for sign in (-1., 1.):
        ids = np.flatnonzero(rest[:, 0]*sign > 0.)
        # Actual iris centre at the pole of each eye texture.
        vertex = ids[np.argmax(rest[ids, 2])]
        eyes.append(original[vertex])
    skin = female.parts["Superhero_Female"]
    rest = sculpt_head(skin["POSITION"])
    seam = np.linalg.norm(rest[:, :2]-[0., 1.5852], axis=1) + np.maximum(.060-rest[:, 2], 0.)
    mouth = pose.skin(skin, rest)[np.argmin(seam)]
    collar = V(fig.surfaces["collar"]["p"]).reshape(-1, 3)
    hair = V(fig.surfaces["hair"]["p"]).reshape(-1, 3)
    return {name: point.round(6).tolist() for name, point in {
        "SellaEyes": np.mean(eyes, axis=0), "SellaNearEye": eyes[1], "SellaMouth": mouth,
        "SellaCollar": collar[np.argmax(collar[:, 2])], "SellaCrown": hair[np.argmax(hair[:, 1])],
    }.items()}


def section(source):
    p = V(source["p"]).reshape(-1, 3)
    tri = V(source["i"]).reshape(-1, 3)
    take = tri[p[tri][:, :, 1].max(axis=1) >= -.14]
    ids, remap = np.unique(take, return_inverse=True)
    return ids, remap.ravel().tolist()


def bake(work):
    female = Source(SOURCE / "runtime/Universal_Female_FullBody_1K.gltf")
    peasant = Source(SOURCE / "Female_Peasant.gltf")
    masks, marks = {}, {}
    for index, (name, pitch, yaw, ocular, release) in enumerate(POSES):
        pose = SeatedPortrait(female, pitch, yaw, ocular, release)
        fig = Figure()
        body = body_parts(fig, pose, female, peasant)
        clothes(fig, pose)
        gathered_hair(fig, pose, body)
        marks[name] = face_marks(pose, female, fig)
        surfaces = {}
        for key, source in fig.surfaces.items():
            if key not in LAYERS:
                continue
            if index == 0:
                masks[key] = section(source)
            ids, indices = masks[key]
            data = {field: V(source[field]).reshape(-1, columns)[ids].ravel().tolist()
                    for field, columns in [("p", 3), ("n", 3)]}
            if index == 0:
                data["uv"] = V(source["uv"]).reshape(-1, 2)[ids].ravel().tolist()
                data["i"] = indices
            surfaces[key] = data
        (work / (name+".json")).write_text(json.dumps(surfaces, separators=(",", ":")))
    (work / "marks.json").write_text(json.dumps(marks))
    materials(work)
    shutil.copyfile(GATE / "cook_sella_gate.gd", work / "cook_sella_gate.gd")
    shutil.copyfile(HERE / "cook_portrait.gd", work / "cook.gd")
    (work / "project.godot").write_text("config_version=5\n")
    subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(work),
                    "--script", "res://cook.gd", "--", str(work/OUTPUT.name)], check=True, timeout=180)
    shutil.copyfile(work / OUTPUT.name, OUTPUT)
    finish_portraits()
    print("Baked eye landmarks:", marks["Hand"]["SellaEyes"], marks["Keeper"]["SellaEyes"],
          "crown", marks["Keeper"]["SellaCrown"], "collar", marks["Keeper"]["SellaCollar"], flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="sella-shrine-question-") as directory:
        bake(Path(directory))
