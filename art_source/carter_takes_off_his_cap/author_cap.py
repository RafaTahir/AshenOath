"""Fit the gate carter's own cap to his hands as the two doors are set down."""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "greyfen_gate_carter"))
import author_carter as carter

V = np.asarray
X, Y, Z = carter.SIDE, carter.UP, carter.FRONT
CENTER = V([0., 1.725, -.015])
STAGES = ("Wearing", "TouchPeak", "ClearBrow", "Pause", "Clutch")


class AtTheLatch(carter.AtTheDoors):
    def __init__(self, donor, stage):
        self.stage = stage
        super().__init__(donor)

    def cap_point(self, point):
        if self.stage == "Clutch":
            return super().cap_point(point)
        p = V(point)
        rest = self.place("Head", CENTER)
        rotation = self.rotation("Head")
        center = rest
        if self.stage == "ClearBrow":
            center = rest + V([-.041, .081, .113])
            rotation = carter.turn(Z, .12) @ carter.turn(X, -.21) @ rotation
        elif self.stage == "Pause":
            center = V([-.050, 1.275, .238])
            rotation = carter.turn(Z, -.20) @ carter.turn(X, 1.14)
        local = p - CENTER
        if self.stage in ("ClearBrow", "Pause"):
            # A crease runs back into the crown from his pinching thumb.
            pressure = np.exp(-((local[0]+.063)/.036)**2
                              - ((local[2]-.082)/.045)**2)
            local = local + V([.004*pressure, -.005*pressure, -.002*pressure])
        return center + carter.SCALE*rotation@local

    def clasp(self, side, sign):
        if self.stage == "Clutch":
            return super().clasp(side, sign)
        if side == "l" or self.stage == "Wearing":
            awaiting = self.stage == "Pause" and side == "l"
            wrist = [.134, .934, .142] if awaiting else [sign*.195, .791, .081]
            self.limb("upperarm", "lowerarm", "hand", side, wrist, [sign*.60, -.60, -.38])
            orientation = carter.transfer(sign*X, Y,
                                          [-sign*.45, .17, .88] if awaiting else [-sign*.20, -.96, .19],
                                          [sign*.69, .61, .18] if awaiting else [sign*.88, -.14, .32])
            self.orient("hand_"+side, orientation)
            for digit, bend in zip(carter.DIGITS, (.12, .18, .24, .29, .16)):
                for joint in (1, 2, 3):
                    key = f"{digit}_0{joint}_{side}"
                    self.orient(key, self.rotation(self.base.parent[key])@carter.turn(Z, -sign*bend))
            return

        def edge(angle, t):
            spread = math.cos(angle/1.31*math.pi*.5)**.75
            return V([.092*math.sin(angle)*(1.+.12*t),
                      1.723-.013*abs(math.sin(angle))-.012*t*spread,
                      -.014+.102*math.cos(angle)+.045*t*spread])
        targets = {}
        for digit, angle, t in (("index", -.38, .86), ("middle", -.54, .89),
                                ("ring", -.71, .87), ("pinky", -.88, .75)):
            targets[digit] = self.cap_point(edge(angle,t)+V([0., .0011, 0.]))
        targets["thumb"] = self.cap_point(edge(-.48,.69)-V([0., .0016, 0.]))
        along = carter.unit(targets["index"]-targets["pinky"])
        normal = carter.unit(self.cap_point(CENTER + .01*Y)-self.cap_point(CENTER))
        mat = carter.transfer(-X, Y, along - .43*normal, normal)
        wrist = targets["middle"] - carter.SCALE*mat@(carter.fingertip(self.base,"r","middle")-self.p["hand_r"])
        self.limb("upperarm", "lowerarm", "hand", "r", wrist, [-.94,-.34,.22])
        self.orient("hand_r", mat)
        for digit in carter.DIGITS:
            chain = [f"{digit}_0{i}_r" for i in (1,2,3)]
            self.fit_digit(chain, carter.fingertip(self.base,"r",digit), targets[digit])


def main():
    donor = carter.Source(carter.SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    clothes = carter.Source(carter.SOURCE/"Male_Peasant.gltf")
    hair = carter.Source(carter.SOURCE/"Hair_Buzzed.gltf")
    output = carter.GAME/"assets/narrative_props/greyfen/carter_lifts_his_cap.res"
    with tempfile.TemporaryDirectory(prefix="carter-bareheaded-") as temp:
        folder = Path(temp)
        (folder/"project.godot").write_text("config_version=5\n")
        data, marks = {}, {}
        for stage in STAGES:
            pose = AtTheLatch(donor, stage)
            parts = carter.cut(pose, donor, clothes, hair)
            data[stage] = parts if stage == "Wearing" else {
                key: {"p":part["p"], "n":part["n"]} for key, part in parts.items()}
            marks[stage] = pose.cap_point(CENTER).round(6).tolist()
        (folder/"poses.json").write_text(json.dumps({"poses":data, "marks":marks}, separators=(",",":")))
        subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(folder),
                        "--script", str(HERE/"bake_cap.gd"), "--", str(output)], check=True)


if __name__ == "__main__":
    main()
