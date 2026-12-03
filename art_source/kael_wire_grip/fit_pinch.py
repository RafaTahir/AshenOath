"""Author P01’s two-pad wire pinch in the played ranger’s bind space.

The printed finger angles, contact vertices, weights and orientation are carried
in kael_draws_the_wire.gd. No new hand or animation clip is shipped.
"""
import sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "outputs/AshenOathTheRoadBetweenCrowns/assets_external/design_pack_v1/humans/P01_Kael.glb"
sys.path.insert(0, str(ROOT / "art_source/edrics_cup"))
from fit_grip import Finger, gltf, unit


class Ranger:
    def __init__(self):
        _, doc, data = gltf._read(SOURCE)
        skin = doc["skins"][0]
        self.names = [doc["nodes"][i]["name"] for i in skin["joints"]]
        a = doc["accessors"][skin["inverseBindMatrices"]]
        view = doc["bufferViews"][a["bufferView"]]
        inverse = np.frombuffer(data, "<f4", count=a["count"] * 16,
                               offset=view.get("byteOffset", 0) + a.get("byteOffset", 0))
        self.rest = np.linalg.inv(inverse.reshape(-1, 4, 4).transpose(0, 2, 1))
        part = next(p for p in doc["meshes"][0]["primitives"]
                    if doc["materials"][p["material"]]["name"] == "Kael_MI_Regular_Male")
        def attr(k):
            return np.array(gltf._accessor(doc, data, part["attributes"][k]))
        self.v, self.n, self.j, self.w = map(attr, ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0"))
        self.w /= self.w.sum(1)[:, None]


def author():
    hand = Ranger()
    index, thumb = Finger(hand, "index"), Finger(hand, "thumb")
    iq = [.04,.56,.70,.41]
    tq = [-.32,-.07,-.58,-.22,.24,-.16,.19]
    original = np.array(iq + tq)
    lower = np.array([-.26,.24,.25,.1, -1.35,-1.05,-1.25,-.91,-.88,-.92,-.84])
    upper = np.array([.33,1.30,1.45,1.1, 1.21,1.12,1.20,.95,.89,.95,.89])
    base_index, initial_normal = index.posed(original[:4])
    target = base_index[index.pad]
    # Freedom to oppose the thumb, preserving the relaxed bend of the index.
    def contact(q):
        i, ni = index.posed(q[:4])
        t, nt = thumb.posed(q[4:])
        return i[index.pad], ni, t[thumb.pad], nt

    def residual(q, final):
        i, ni, t, nt = contact(q)
        between = unit(ni - nt)
        return np.r_[i + .00046 * between - t, .015 * (ni + nt),
                     (.07 if final else .19) * (i - target), .0012 * (ni - initial_normal),
                     (.00010 if final else .0013) * (q - original)]

    q = original.copy()
    for step in range(160):
        final = step >= 60
        r = residual(q, final)
        j = np.stack([(residual(q + d * .0001, final) - r) / .0001 for d in np.eye(len(q))], axis=1)
        change = np.linalg.solve(j.T @ j + np.eye(len(q)) * (.00000008 if final else .0000006), -j.T @ r)
        for fraction in (1., .55, .25, .1, .04):
            proposal = np.clip(q + change * fraction, lower, upper)
            loss = residual(proposal, final)
            if loss @ loss < r @ r:
                q = proposal
                break
        else:
            if final:
                break
    # Finish against the two opposite broad faces with the already seated
    # thumb roll fixed. This is the wire's actual thickness, not a stylized gap.
    def spacing(angles):
        index_tip, index_normal, thumb_tip, thumb_normal = contact(angles)
        return thumb_tip-index_tip-.00046*unit(index_normal-thumb_normal)
    for _ in range(14):
        error = spacing(q)
        if np.linalg.norm(error) < .0000005:
            break
        movable = np.flatnonzero((q > lower+.002) & (q < upper-.002))
        jac = np.stack([(spacing(q + np.eye(len(q))[k]*.00008)-error)/.00008 for k in movable],axis=1)
        delta = -jac.T @ np.linalg.solve(jac@jac.T+np.eye(3)*.0000001,error)
        q[movable] = np.clip(q[movable]+delta, lower[movable], upper[movable])
    i, ni, t, nt = contact(q)
    center = .5 * (i + t)
    up = unit(ni - nt)
    wrist = hand.rest[hand.names.index("hand_r"), :3, 3]
    tail = unit(wrist - center - np.dot(wrist-center, up) * up)
    print("index angles", q[:4].round(7), "thumb angles", q[4:].round(7))
    print("contact center", center.round(7), "broad face", up.round(7), "towards wrist", tail.round(7))
    print("index", index.sample, "thumb", thumb.sample)
    print("posed pads", i.round(7), t.round(7))

if __name__ == "__main__":
    author()
