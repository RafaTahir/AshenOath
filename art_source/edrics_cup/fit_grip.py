"""Fit an upright hand-thrown cup to the original assembled C08 right hand.

The two sets of local joint changes follow the same uncovered finger pads
round the curved body. No skin, garment or animation is replaced.
"""
from pathlib import Path
import json
import shutil
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
GAME = REPO / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(REPO / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

BASE = np.array([-.780, 1.398, -.122])
# Cup modelling frame in the source hand's rest coordinates. Vertical
# goes from little finger to index, and +Z points away from the palm.
FRAME = np.array([[1., 0, 0], [0, 0, -1.], [0, 1., 0]])
X, Y, Z = np.eye(3)


def unit(a):
    return a / max(np.linalg.norm(a), 1.e-10)


def rotation(axis, angle):
    x, y, z = axis
    skew = np.array([[0., -z, y], [z, 0., -x], [-y, x, 0.]])
    return np.eye(3) + np.sin(angle)*skew + (1.-np.cos(angle))*(skew@skew)


def radius(y):
    return np.interp(y, [0,.006,.014,.027,.045,.067,.089,.102,.107],
                     [.024,.029,.028,.0325,.0375,.0408,.042,.0426,.0432])


class Hand:
    def __init__(self):
        src = GAME / "assets_external/design_pack_v1/humans/C08_Lord_Edric_Vargan.glb"
        _, doc, data = gltf._read(src)
        skin = doc["skins"][0]
        self.names = [doc["nodes"][i]["name"] for i in skin["joints"]]
        acc = doc["accessors"][skin["inverseBindMatrices"]]
        view = doc["bufferViews"][acc["bufferView"]]
        inverse = np.frombuffer(data, "<f4", count=acc["count"]*16,
                   offset=acc.get("byteOffset", 0)+view.get("byteOffset", 0)).reshape(-1,4,4).transpose(0,2,1)
        self.rest = np.linalg.inv(inverse)
        src = next(p for p in doc["meshes"][0]["primitives"]
                   if doc["materials"][p["material"]]["name"].endswith("_MI_Regular_Male"))
        def field(key):
            return np.array(gltf._accessor(doc, data, src["attributes"][key]))
        self.v, self.n, self.j, self.w = field("POSITION"), field("NORMAL"), field("JOINTS_0"), field("WEIGHTS_0")
        self.w /= self.w.sum(1)[:,None]


class Finger:
    def __init__(self, hand, digit):
        self.thumb = digit == "thumb"
        self.names = [f"{digit}_0{i}_r" for i in (1,2,3)] + [digit+"_04_leaf_r"]
        joints = [hand.names.index(n) for n in self.names]
        self.bones = hand.rest[joints, :3, 3]
        weights = np.stack([(hand.w*(hand.j==joint)).sum(1) for joint in joints], axis=1)
        keep = np.flatnonzero(weights.sum(1)>.36)
        self.p, self.w, self.norm = hand.v[keep], weights[keep], hand.n[keep]
        # The plate on the dorsal side is never a pressure contact.
        along = unit(self.bones[3]-self.bones[2])
        near = self.w[:,2:].sum(1)>.67
        depth = (self.p-self.bones[2])@along
        pulp = np.array([-.1,-.5,-1.]) if self.thumb else -Y
        pulp = unit(pulp-along*(pulp@along))
        distal = near & (depth > depth[near].max()*.54) & (depth < depth[near].max()*.90) & ((self.norm@pulp)>.42)
        choices = np.flatnonzero(distal)
        self.pad = choices[np.argmin(np.linalg.norm(self.p[choices]-np.median(self.p[choices],axis=0),axis=1))]
        vertex = keep[self.pad]
        self.sample = {"point":hand.v[vertex].tolist(),
            "binds":[[hand.names[k],float(w)] for k,w in zip(hand.j[vertex],hand.w[vertex]) if w>1e-6]}
        self.rigid = 1.-self.w.sum(1)

    def rolls(self, a):
        if self.thumb:
            return [rotation(Y,a[0])@rotation(X,a[1])@rotation(Z,a[2]),
                    rotation(Y,a[3])@rotation(Z,a[4]),rotation(Y,a[5])@rotation(Z,a[6])]
        return [rotation(Y,a[0])@rotation(Z,a[1]),rotation(Z,a[2]),rotation(Z,a[3])]

    def posed(self, a):
        local = self.rolls(a)
        rot, xyz = np.eye(3), self.bones[0]
        out = self.p*self.rigid[:,None]
        normal = self.norm[self.pad]*self.rigid[self.pad]
        for i in range(4):
            if i: xyz = xyz + rot @ (self.bones[i]-self.bones[i-1])
            if i<3: rot = rot@local[i]
            out += self.w[:,i,None] * ((self.p-self.bones[i])@rot.T + xyz)
            normal += self.w[self.pad,i]*(rot@self.norm[self.pad])
        return out, unit(normal)

    def fit(self, target, direction, initial, low, high):
        def residual(q):
            points, n = self.posed(q)
            local = (points-BASE)@FRAME
            dist = np.sqrt(local[:,0]**2+local[:,2]**2)
            active = (local[:,1]>.004) & (local[:,1]<.107)
            # Fingertips and middle phalanges wrap the outside. Only soft-pad
            # compression may enter by half a millimetre at the tightest grip.
            inside = np.maximum(0., radius(local[:,1])-.00045-dist)*active
            return np.r_[points[self.pad]-target, .007*(n+direction), inside*.47, .002*(q-initial)]
        q = np.clip(initial.copy(),low,high)
        for _ in range(54):
            loss = residual(q)
            jac = np.stack([(residual(q+np.eye(len(q))[i]*.0008)-loss)/.0008 for i in range(len(q))],axis=1)
            change = np.linalg.solve(jac.T@jac + np.eye(len(q))*.00004, -jac.T@loss)
            improved = False
            for gain in [1., .5, .2, .08]:
                trial = np.clip(q+gain*change,low,high)
                other = residual(trial)
                if other@other < loss@loss:
                    q = trial
                    improved = True
                    break
            if not improved or np.max(np.abs(change)) < .0008: break
        p, _ = self.posed(q)
        return q, (p[self.pad]-BASE)@FRAME


def author():
    hand = Hand()
    result = {"base":BASE.tolist(), "fingers":{}, "pins":{}}
    for digit,angle,tighten in [("index",218.,9.),("middle",237.,8.),("ring",235.,9.),
                                  ("pinky",223.,12.),("thumb",138.,-6.)]:
        finger = Finger(hand,digit)
        height = .097 if finger.thumb else np.clip((finger.bones[0]-BASE)[2]-.002, .017, .093)
        initial = np.array([.04,.69,.90,.57])
        low,high = np.array([-.17,.16,.21,.1]),np.array([.18,1.44,1.64,1.16])
        if finger.thumb:
            initial = np.array([-.31,-.07,-.65,-.20,.24,-.17,.20])
            low,high = np.array([-1.35,-1.15,-1.25,-1.05,-.88,-.95,-.86]),np.array([1.30,1.2,1.25,1.05,.89,.95,.86])
        result["fingers"][digit] = {"joints":finger.names[:3], **finger.sample}
        for phase,pressure in [("hold",0.),("tight",1.)]:
            a = np.deg2rad(angle+pressure*tighten)
            outward = np.array([np.cos(a),np.sin(a),0.])
            target = BASE + np.array([0.,0.,height]) + outward*(radius(height) + (.0018 if not finger.thumb else .0003)*(1.-pressure))
            q, pad = finger.fit(target,outward,initial,low,high)
            result["fingers"][digit][phase] = [m.round(7).T.tolist() for m in finger.rolls(q)]
            result["pins"][digit+"_"+phase] = pad.round(6).tolist()
            initial = q
    return result


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="edrics-cup-") as folder:
        work=Path(folder)
        (work/"project.godot").write_text("config_version=5\n")
        (work/"grasp.json").write_text(json.dumps(author()))
        shutil.copyfile(HERE/"bake_cup.gd",work/"bake.gd")
        final=GAME/"assets/characters/edric/edrics_drinking_cup.res"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(work),"--script","res://bake.gd","--",str(work/final.name)],check=True)
        shutil.copyfile(work/final.name,final)
