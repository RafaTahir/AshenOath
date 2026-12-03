"""Pose the same Sella seen at the gate against Oren's actual chin surface."""
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from author_sella_gate import (
    DIGITS, FRONT, GAME, HERE, SCALE, SIDE, SOURCE, UP, Figure, Pose, Source, V,
    body_parts, clothes, finish_portraits, gathered_hair, materials, transfer, turn, unit,
)

PROPS = GAME / "assets/narrative_props/prologue"
TOWARD_OREN = turn(UP, -1.15)
ORIGIN = V([.447, 0., -.074]) - TOWARD_OREN @ V([.218, 0., .113])


class Mother(Pose):
    def __init__(self, base, contact, before):
        self.base, self.p = base, base.pivots
        self.at, self.r = {}, {}
        self.r["pelvis"] = turn(UP, .16) @ turn(SIDE, .075)
        self.at["pelvis"] = V([.206, .847, .080])
        for name, yaw, pitch in [("spine_01", .15, .13), ("spine_02", .07, .175),
                                 ("spine_03", -.04, .22), ("neck_01", -.11, .24),
                                 ("Head", -.15, .29)]:
            self.orient(name, turn(UP, yaw) @ turn(SIDE, pitch + (.012 if before else 0.)))
        for side, end in [("r", [.085, .042, .165]), ("l", [.329, .043, .084])]:
            self.limb("thigh", "calf", "foot", side, end, [0., -.08, 1.])
            self.orient("foot_" + side, turn(UP, -.16 if side == "r" else .23))
        self.limb("upperarm", "lowerarm", "hand", "l", [.375, .969, .153], [.49, -.18, -.73])
        self.orient("hand_l", transfer(SIDE, UP, [-.008, -.974, .227], [.95, -.08, .18]))
        for digit in DIGITS:
            for k, angle in enumerate((.22, .32, .18)):
                bone = f"{digit}_0{k + 1}_l"
                self.orient(bone, self.rotation(self.base.parent[bone]) @ turn(FRONT, -angle))

        skin = base.parts["Superhero_Female"]
        self.pads = {digit: self.pad(skin, digit) for digit in DIGITS}
        thumb = TOWARD_OREN.T @ (contact - ORIGIN)
        # Her fingers pass beneath his chin, keeping his mouth uncovered.
        # The top of the thumb pad is the only part that meets the grease.
        fingers = TOWARD_OREN.T @ unit(V([-.52, -.62, .48]))
        dorsal = TOWARD_OREN.T @ unit(V([.13, -.13, .98]))
        palm = transfer(-SIDE, UP, fingers, dorsal)
        wrist = thumb - SCALE * palm @ (self.pads["thumb"] - self.p["hand_r"])
        # Fit the skin pad itself. A wrist fit alone loses the last few
        # millimetres to the donor's resting thumb arc on a turned hand.
        for _ in range(8):
            for bone in ["upperarm_r","lowerarm_r","hand_r","thumb_01_r","thumb_02_r","thumb_03_r"]:
                self.at.pop(bone, None)
                self.r.pop(bone, None)
            self.limb("upperarm", "lowerarm", "hand", "r", wrist, [-.47, -.80, -.35])
            self.orient("hand_r", palm)
            self.reach("thumb", thumb)
            correction = thumb - self.place("thumb_03_r", self.pads["thumb"])
            if np.linalg.norm(correction) < .00018: break
            wrist += correction
        for digit in ("index", "middle", "ring", "pinky"):
            for k, angle in enumerate((.215, .35, .18)):
                bone = f"{digit}_0{k + 1}_r"
                self.orient(bone, self.rotation(self.base.parent[bone]) @ turn(FRONT, angle))

    def scene_point(self, bone, point):
        return ORIGIN + TOWARD_OREN @ self.place(bone, point)


def bake_figure(work, female, peasant, phase, contact):
    pose = Mother(female, contact, phase == "Before")
    fig = Figure()
    body = body_parts(fig, pose, female, peasant)
    clothes(fig, pose)
    gathered_hair(fig, pose, body)
    for part in fig.surfaces.values():
        xyz = V(part["p"]).reshape(-1, 3) @ TOWARD_OREN.T + ORIGIN
        normals = V(part["n"]).reshape(-1, 3) @ TOWARD_OREN.T
        part["p"] = xyz.round(6).ravel().tolist()
        part["n"] = normals.round(6).ravel().tolist()
    (work / (phase + ".json")).write_text(json.dumps(fig.surfaces, separators=(",", ":")))
    eye_source = female.parts["Eyes"]["POSITION"].mean(axis=0)
    return pose.scene_point("thumb_03_r", pose.pads["thumb"]), pose.scene_point("Head", eye_source)


def main():
    female = Source(SOURCE / "runtime/Universal_Female_FullBody_1K.gltf")
    peasant = Source(SOURCE / "Female_Peasant.gltf")
    with tempfile.TemporaryDirectory(prefix="sella-shrine-") as directory:
        work = Path(directory)
        (work / "project.godot").write_text("config_version=5\n")
        shutil.copyfile(HERE / "cook_sella_gate.gd", work / "cook_sella_gate.gd")
        shutil.copyfile(HERE / "cook_porch_mother.gd", work / "cook.gd")
        shutil.copyfile(PROPS / "oren_at_the_porch.res", work / "oren.res")
        command = ["godot", "--headless", "--path", str(work), "--script", "res://cook.gd", "--"]
        subprocess.run(command + ["contacts"], check=True)
        marks = json.loads((work / "contacts.json").read_text())
        chin, edge = V(marks["chin_mark"]), V(marks["chin_edge"])
        bake_figure(work, female, peasant, "Before", chin + V([.075, -.070, .038]))
        contact, eyes = bake_figure(work, female, peasant, "Touch", chin)
        end, _ = bake_figure(work, female, peasant, "Wipe", edge)
        (work / "mother_marks.json").write_text(json.dumps({
            "eyes": eyes.tolist(), "thumb_contact": contact.tolist(), "thumb_end": end.tolist(),
        }))
        materials(work)
        output = "sella_at_the_porch.res"
        subprocess.run(command + [str(work / output)], check=True)
        shutil.copyfile(work / output, PROPS / output)
    finish_portraits()


if __name__ == "__main__":
    main()
