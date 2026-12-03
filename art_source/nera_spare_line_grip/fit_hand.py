"""Shape Nera's actual two C12 fingertips against one turn of her shoulder rope.

Run in the Mint art Python. The fitted skin landmarks refer to the original
Nera_MI_Peasant triangles. The two receiving points are the baked coil_face
and coil_next on Nera's spare-line asset. No hand, hemp or skin is redrawn.
"""
from pathlib import Path
import math
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/tor_weighs_the_wire"))
from fit_pinch import gl, turn, unit

TARGET = np.array([[.005218, 1.313651, .128657], [.028978, 1.289074, .138463]])
OUTWARD = np.array([[-.282362, .190869, .940128], [.056031, .280562, .958199]])


def frame(across, front):
    x = unit(across)
    z = unit(front - x * np.dot(front, x))
    return np.column_stack((x, np.cross(z, x), z))


def contacts():
    _, doc, buf = gl._read(GAME / "assets_external/design_pack_v1/humans/C12_Nera.glb")
    skin = doc["skins"][0]
    names = [doc["nodes"][i]["name"] for i in skin["joints"]]
    acc = doc["accessors"][skin["inverseBindMatrices"]]
    view = doc["bufferViews"][acc["bufferView"]]
    bind = np.frombuffer(buf, "<f4", count=16*acc["count"],
                         offset=view.get("byteOffset", 0) + acc.get("byteOffset", 0))
    rest = np.linalg.inv(bind.reshape(-1,4,4).transpose(0,2,1))
    p = next(p for mesh in doc["meshes"] for p in mesh["primitives"]
             if doc["materials"][p["material"]]["name"] == "Nera_MI_Peasant")
    attr = lambda s: np.asarray(gl._accessor(doc, buf, p["attributes"][s]))
    points, normals, joints, weights = (attr(s) for s in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0"))
    digits = []
    for digit in ("middle","ring"):
        bones = [names.index(f"{digit}_0{k}_l") for k in (1,2,3)]
        leaf = names.index(f"{digit}_04_leaf_l")
        pivots = rest[bones, :3, 3]
        along = unit(rest[leaf,:3,3] - pivots[-1])
        usable = np.where(np.sum(weights*(joints == bones[-1]), axis=1) > .99999)[0]
        reach = (points[usable] - pivots[-1]) @ along
        usable = usable[reach >= np.quantile(reach, .35)]
        idx = usable[np.argmax(normals[usable] @ unit(np.array([.20,-1.,.15])) +
                               .15*((points[usable]-pivots[-1]) @ along)/.022)]
        digits.append((digit,bones,pivots,points[idx],normals[idx]))
    return digits, rest


def surface(curves, digit):
    _, _, pivots, pad, normal = digit
    r = np.eye(3)
    origin = pivots[0].copy()
    for i, rv in enumerate(curves.reshape(3,3)):
        if i: origin += r @ (pivots[i] - pivots[i-1])
        r = r @ turn(rv)
    return origin + r @ (pad-pivots[-1]), r @ normal


def fit():
    digits, rest = contacts()
    # Middle and ring take a soft curl. The open index stays above the
    # loaded turn; the thumb doesn't pinch the free end or pull it through.
    seeds = [np.array([[0.,0.,-x] for x in angles]) for angles in
             ((.19,.24,.09),(.24,.27,.10))]
    original = [surface(seed,digit) for seed,digit in zip(seeds,digits)]
    middle = (original[0][0] + original[1][0]) * .5
    # Orient the whole palm, not the curled pads. The wrist must stay on
    # the outside of the coat while the last phalanges meet the strand.
    pose = frame(original[1][0]-original[0][0], np.array([-.39,.92,.04]))
    receiving = frame(TARGET[1]-TARGET[0], np.sum(OUTWARD,axis=0))
    rope_to_hand = pose @ receiving.T
    turns = {}
    pads = {}
    for i,(digit,seed) in enumerate(zip(digits,seeds)):
        label,bones,_,source,_ = digit
        target = middle + rope_to_hand @ (TARGET[i] - TARGET.mean(axis=0))
        wanted_normal = rope_to_hand @ -OUTWARD[i]
        def residual(x):
            p,n = surface(x,digit)
            return np.r_[p-target, .00065*(n-wanted_normal), np.tile([.0015,.0010,.0008],3)*(x-seed.flatten())]
        x = seed.flatten().copy()
        low = np.array([-.16,-.29,-.90, -.10,-.12,-.95, -.08,-.10,-.76])
        high = np.array([.16,.29,.04, .10,.12,.04, .08,.10,.04])
        for _ in range(120):
            error = residual(x)
            jac = np.column_stack([(residual(x+v*.0001)-error)/.0001 for v in np.eye(9)])
            # Exclude a hinge only when the descent points past its limit.
            grad = jac.T @ error
            free = ~(((x <= low + 1.e-7) & (grad > 0)) | ((x >= high - 1.e-7) & (grad < 0)))
            if not np.any(free): break
            j = jac[:,free]
            step = np.zeros(9)
            step[free] = np.linalg.solve(j.T @ j + np.eye(np.sum(free))*2.e-8, -grad[free])
            step *= min(1., .15/max(.00001,np.linalg.norm(step)))
            for scale in (1.,.5,.25,.125,.0625):
                trial = np.clip(x + scale*step, low, high)
                if np.linalg.norm(residual(trial)) < np.linalg.norm(error):
                    x = trial
                    break
            else: break
            if np.linalg.norm(step) < 1.e-7: break
        seated, _ = surface(x,digit)
        if np.linalg.norm(seated-target) > .0012:
            raise ValueError(f"Could not seat {label} pad on genuine hemp ({np.linalg.norm(seated-target):.5f} m)")
        for k,(j,change) in enumerate(zip(bones,x.reshape(3,3))):
            axes = rest[j,:3,:3]
            axes = axes/np.linalg.norm(axes,axis=0)
            turns[f"{label}_0{k+1}_l"] = axes.T @ change
        pads[f"{label}_03_l"] = source
    wrist = np.array([.6411,1.4181,-.0516])
    fitted_wrist = TARGET.mean(axis=0) + receiving @ pose.T @ (wrist-middle)
    print("C12 left wrist outside the loaded turn:", np.round(fitted_wrist,4))
    def vector(v): return "Vector3("+", ".join(f"{x:.8f}" for x in v)+")"
    dest = GAME/"scripts/views/novel/nera_rope_hand_fit.gd"
    with dest.open("w") as handle:
        handle.write("extends RefCounted\n\n## C12 native skin fit generated by art_source/nera_spare_line_grip/fit_hand.py.\n")
        for name,val in (("CENTRE",middle),("ACROSS",pose[:,0]),("BACK",pose[:,2])):
            handle.write(f"const {name} := {vector(val)}\n")
        for name,table in (("FINGER_TURNS",turns),("DISTAL_PADS",pads)):
            handle.write("const "+name+" := {\n")
            for label,value in table.items(): handle.write(f'\t&"{label}": {vector(value)},\n')
            handle.write("}\n")
    print("Authored C12 middle/ring fit for the two native hemp contacts.")


if __name__ == "__main__":
    fit()
