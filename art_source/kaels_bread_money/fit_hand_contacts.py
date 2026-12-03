"""Fit the coppers to Kael's road glove and find the pad of his bare left thumb."""
from collections import defaultdict
from pathlib import Path
import sys

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent / "kael_wychwood_brow"))
from fit_brow import GAME, Surface, gl


def vector(values):
    return "Vector3(" + ", ".join(f"{value:.8f}" for value in values) + ")"


def contact(name, surface, x, z, joints):
    triangle = surface.at(x,z,highest=False)
    # Collapse corners controlled by the same joint. Linear skinning of
    # these weighted positions reproduces the exact native triangle point.
    groups = defaultdict(lambda: np.zeros(7))
    for corner in triangle["corners"]:
        for joint, weight in corner["skin"]:
            share = weight*corner["factor"]
            groups[joints[joint]] += share*np.r_[corner["p"],corner["n"],1.]
    rows = []
    for bone, sample in groups.items():
        weight = sample[-1]
        if weight < 1e-8: continue
        rows.append(f'\t[&"{bone}", {vector(sample[:3]/weight)}, {vector(sample[3:6]/weight)}, {weight:.9f}]')
    return "const " + name + " := [\n" + ",\n".join(rows) + "\n]\n"


def main():
    _, doc, blob = gl._read(GAME/"assets_external/design_pack_v1/humans/P01_Kael.glb")
    names = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    glove = Surface(doc,blob,"Kael_MI_Ranger",[0,2])
    skin = Surface(doc,blob,"Kael_MI_Regular_Male",[0,2])
    captures = [contact("PALM",glove,-.7515,-.064,names),
                contact("FINGERS",glove,-.776,-.063,names),
                contact("THUMB",skin,.7884,.0062,names)]
    target = GAME/"scripts/views/kaels_bread_money_contacts.gd"
    target.write_text("extends RefCounted\n## Cooked from Kael's fitted road glove and left thumb.\n\n"+"\n".join(captures))


if __name__ == "__main__":
    main()
