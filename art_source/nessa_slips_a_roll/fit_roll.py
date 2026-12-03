"""Fit the baker's native right fingertips to the crust of the one roll in Bera's parcel."""
from pathlib import Path
import json
import shutil
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
ART = GAME / "assets/narrative_props/greyfen"
sys.path.insert(0, str(ROOT / "art_source/nessas_cold_cup"))
from fit_cup import BakerHand, Finger, FRAME, BASE

ROLL_CENTER = np.array([.048, .080, -.003])
# Each value is a ray from the crumb to the actual fractured crust. Thumb faces
# the other four pads across the roll; the little finger trails its lower rim.
CONTACTS = {
    "thumb": (-.69, .56, -.72),
    "index": (-.78, .53, .64),
    "middle": (-.58, .14, .86),
    "ring": (-.54, -.35, .82),
    "pinky": (-.70, -.65, .55),
}


def unit(v):
    return v / np.linalg.norm(v)


def skin_contact(triangles, direction):
    """Intersect the requested contact ray with the original crust triangles."""
    a, b, c = triangles.transpose(1, 0, 2)
    ab, ac = b-a, c-a
    n = np.cross(ab, ac)
    with np.errstate(divide="ignore", invalid="ignore"):
        t = np.einsum("ij,ij->i", n, a)/(n@direction)
        p = t[:, None]*direction
        inside = np.ones(len(n), dtype=bool)
        for u,v in ((a,b),(b,c),(c,a)):
            inside &= np.einsum("ij,ij->i", np.cross(v-u, p-u), n) >= -1.e-15
    valid = np.flatnonzero(inside & np.isfinite(t) & (t > 0))
    index = valid[np.argmin(t[valid])]
    normal = unit(n[index])
    return p[index], normal*np.sign(normal@direction)


def author(crust):
    vertices = np.array(crust["points"]) - ROLL_CENTER
    indices = crust["triangles"] or np.arange(len(vertices))
    triangles = vertices[np.asarray(indices).reshape(-1,3)]
    hand = BakerHand()
    fingers = {name: Finger(hand,name) for name in CONTACTS}
    center = BASE.copy()
    center[2] = (fingers["middle"].bones[0,2]+fingers["index"].bones[0,2])*.5-.006
    result = {}
    for name,finger in fingers.items():
        p, normal = skin_contact(triangles, unit(np.array(CONTACTS[name])))
        goal = center + FRAME@p
        if finger.thumb:
            seed = np.array([-.31,-.07,-.65,-.20,.24,-.17,.20])
            lo = [-1.35,-1.15,-1.25,-1.05,-.88,-.95,-.86]
            hi = [1.30,1.20,1.25,1.05,.89,.95,.86]
        else:
            seed = np.array([.04,.69,.90,.57])
            lo, hi = [-.45,.05,.08,.04], [.45,1.54,1.67,1.30]
        def residual(q):
            points, facing = finger.posed(q)
            local = (points-center)@FRAME
            depth = .027*np.maximum(0, .97-np.linalg.norm(local/[.036,.027,.032],axis=1))
            return np.r_[2.0*(points[finger.pad]-goal), .005*(facing+FRAME@normal),
                         .37*depth, .00085*(q-seed)]
        q = seed.copy()
        for _ in range(65):
            distance = residual(q)
            jac = np.stack([(residual(q+axis*.0006)-distance)/.0006 for axis in np.eye(len(q))], axis=1)
            step = np.linalg.solve(jac.T@jac+np.eye(len(q))*.000008, -jac.T@distance)
            for gain in (1.,.5,.25,.10):
                trial = np.clip(q+step*gain,lo,hi)
                error = residual(trial)
                if error@error < distance@distance:
                    q = trial
                    break
            else:
                break
        result[name] = {"joints":finger.names[:3], "turn":[r.T.round(7).tolist() for r in finger.rolls(q)]}
    return {"center":center.tolist(), "fingers":result}


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="nessas-extra-roll-") as folder:
        work = Path(folder)
        (work/"project.godot").write_text("config_version=5\n")
        shutil.copyfile(HERE/"cook_grip.gd",work/"cook.gd")
        shutil.copyfile(ART/"nessas_little_roll.res",work/"roll.res")
        cmd = ["godot","--headless","--audio-driver","Dummy","--path",str(work),
               "--script","res://cook.gd","--"]
        subprocess.run(cmd+["crust",str(work/"crust.json")],check=True)
        (work/"grip.json").write_text(json.dumps(author(json.loads((work/"crust.json").read_text()))))
        name = "nessas_roll_grip.res"
        subprocess.run(cmd+["save",str(work/"grip.json"),str(work/name)],check=True)
        shutil.copyfile(work/name, ART/name)
        print(f"Cooked {name}, {(ART/name).stat().st_size} bytes")
