"""At the back of the burial, Mira's two real finger pads touch Kael's still right hand."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "tor_at_the_yew"))
from author_tor_hand import Body, GAME, X, Y, Z, align, gl, turn, unit

DIGITS = ("index", "middle", "ring", "pinky", "thumb")
PADS = DIGITS[:2]


class Native:
    def __init__(self, file, material):
        _, doc, binary = gl._read(GAME / "assets_external/design_pack_v1/humans" / file)
        skin = doc["skins"][0]
        self.names = [doc["nodes"][n]["name"] for n in skin["joints"]]
        acc = doc["accessors"][skin["inverseBindMatrices"]]
        view = doc["bufferViews"][acc["bufferView"]]
        mats = np.frombuffer(binary, "<f4", acc["count"] * 16, view.get("byteOffset", 0) + acc.get("byteOffset", 0))
        self.rest = np.linalg.inv(mats.reshape(-1, 4, 4).transpose(0, 2, 1))
        self.parents = {doc["nodes"][c]["name"]: n.get("name") for n in doc["nodes"] for c in n.get("children", [])}
        attrs = next(p["attributes"] for m in doc["meshes"] for p in m["primitives"] if doc["materials"][p["material"]]["name"] == material)
        self.p, self.n, self.j, self.w = [np.asarray(gl._accessor(doc, binary, attrs[k])) for k in ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0")]

    def pad(self, digit, dorsal):
        last = self.names.index(digit + "_03_r")
        tip = self.names.index(digit + "_04_leaf_r")
        direction = unit(self.rest[tip,:3,3] - self.rest[last,:3,3])
        region = np.flatnonzero(np.where(np.isin(self.j, [last, tip]), self.w, 0).sum(1) > .999)
        length = (self.p[region] - self.rest[last,:3,3]) @ direction
        if dorsal:  # Beyond the edge of the worn P01 fingerless leather, on the back of the finger.
            region = region[(self.p[region,0] < -.830) & (length <= np.quantile(length,.82))]
        else:  # Fleshy distal underside, clear of Mira's nail.
            region = region[length >= np.quantile(length,.46)]
        wanted = unit(Y * (1 if dorsal else -1) - X * (.07 if dorsal else .24))
        idx = region[np.argmax(self.n[region] @ wanted)]
        return self.p[idx], self.n[idx]


class Standing(Body):
    def __init__(self, native, center, forward):
        self.names = native.names
        self.parents = native.parents
        self.p = dict(zip(self.names, native.rest[:,:3,3].astype(float)))
        self.at, self.rots = {}, {}
        self.forward = unit(np.asarray(forward))
        self.side = unit(np.cross(Y, self.forward))
        self.root = align(Z, Y, self.forward, Y)
        self.offset = np.asarray(center)
        self.orient("spine_03", align(Y, X, unit(Y + .038*self.forward), self.side))
        self.orient("neck_01", align(Z, Y, unit(self.forward - .12*Y), Y))
        self.orient("Head", align(Z, Y, unit(self.forward - .18*Y), Y))
        for side, sign in (("l",1.), ("r",-1.)):
            # Preserve the actual rest heights at the two boot soles.
            toe = unit(self.forward + self.side * sign * .062)
            self.orient("foot_"+side, align(Z, X, toe, np.cross(Y, toe)))
        left = self.origin("upperarm_l") - .435*Y + .087*self.side + .052*self.forward
        self.arm("l", left, align(X,Y,unit(-Y+.19*self.forward),self.side))
        self.fingers("l", -.16)

    def arm(self, side, wrist, frame):
        pole = self.side * (.58 if side == "l" else -.58) - self.forward * .94 - Y*.44
        self.limb("upperarm_"+side,"lowerarm_"+side,"hand_"+side,wrist,unit(pole))
        self.orient("hand_"+side,frame)

    def fingers(self, side, bend, digits=DIGITS):
        for digit in digits:
            factor = {"thumb":.28, "index":.70, "middle":.94, "ring":1.2, "pinky":1.42}[digit]
            for j, v in enumerate((.78, 1., .62), 1):
                bone = "%s_0%d_%s" % (digit,j,side)
                self.orient(bone,self.rotation(self.parents[bone]) @ turn(Z*bend*factor*v))

    def skin(self, digit, point, normal):
        bone = digit + "_03_r"
        return self.place(bone,point), unit(self.rotation(bone) @ normal)

    def encode(self):
        pose = {}
        for bone in self.names:
            r = self.rotation(bone)
            pose[bone] = np.r_[r.ravel(),self.origin(bone)-r@self.p[bone]].round(8).tolist()
        return pose


def make_kael():
    native = Native("P01_Kael.glb", "Kael_MI_Regular_Male")
    figure = Standing(native, [-.273,0,0], [-.045,0,-1.])
    # The palm faces his thigh. The exposed backs of the fingers are available
    # to Mira without a turn, reach or answering movement from him.
    frame = align(-X,Y,unit(-Y+.087*X-.13*Z),unit(.53*X+.85*Z))
    wrist = figure.origin("upperarm_r") + .091*X - .423*Y +.018*Z
    figure.arm("r", wrist, frame)
    figure.fingers("r", .12)
    targets = {d: figure.skin(d,*native.pad(d,True)) for d in PADS}
    return figure, targets


class TwoFingers:
    def __init__(self, native, targets, direction):
        self.native = native
        self.targets = targets
        self.out = unit(sum(n for _,n in targets.values()))
        self.frame = align(-X, Y, direction, self.out)
        self.pivots, self.pads = {}, {}
        self.w0 = native.rest[native.names.index("hand_r"),:3,3]
        for d in PADS:
            ids = [native.names.index("%s_0%d_r" % (d,j)) for j in (1,2,3)]
            self.pivots[d] = native.rest[ids,:3,3]
            self.pads[d] = native.pad(d,False)
        self.seed = np.zeros((2,3,3))
        self.seed[:,:,2] = [[.07,.15,.11],[.10,.19,.13]]
        wrist = np.mean([targets[d][0]-self.forward(d,a)[0] for d,a in zip(PADS,self.seed)],axis=0)
        self.initial = wrist
        x = np.r_[self.seed.ravel(),wrist]
        def residual(v):
            angles = v[:-3].reshape(2,3,3)
            e = []
            for d,a in zip(PADS,angles):
                p,n = self.forward(d,a)
                target, normal = targets[d]
                e.extend(6.0*(v[-3:]+p-target-.00018*normal))
                e.extend(.0038*(n+normal))
            return np.r_[e,.00042*(angles-self.seed).ravel(),.018*(v[-3:]-wrist)]
        for _ in range(190):
            e = residual(x)
            h = .00005
            jac = np.column_stack([(residual(x+v)-e)/h for v in h*np.eye(len(x))])
            step = np.linalg.solve(jac.T@jac+np.eye(len(x))*3e-8,-jac.T@e)
            step *= min(1.,.18/max(1.e-8,np.linalg.norm(step)))
            for a in (1.,.45,.14):
                if np.linalg.norm(residual(x+a*step)) < np.linalg.norm(e):
                    x += a*step
                    break
            else:
                break
            if np.linalg.norm(step)*a < .000004: break
        self.angles, self.wrist = x[:-3].reshape(2,3,3), x[-3:]

    def forward(self, digit, a):
        pivots = self.pivots[digit]
        r, p = np.eye(3), pivots[0].copy()
        for i, rv in enumerate(a):
            if i: p = p + r @ (pivots[i]-pivots[i-1])
            r = r @ turn(rv)
        pad,normal = self.pads[digit]
        return self.frame @ (p+r@(pad-pivots[-1])-self.w0), self.frame @ r @ normal


def pack_cloth(directory):
    # Same two retained samples as author_pack.py. The original compressed
    # pack in older source snapshots did not retain its encodable buffers.
    rng = np.random.default_rng(72385)
    y,x = np.mgrid[:160,:192]
    tau = 2.*np.pi
    slub = 7.5*np.sin(x*tau/4.8)+4*np.sin((2*x+y)*tau/10)+3.6*np.cos(y*tau/4.)+rng.normal(0,3.5,x.shape)
    cloth = np.clip(225+slub,196,248)
    Image.fromarray(np.uint8(np.stack((cloth*1.018,cloth,cloth*.975),axis=-1))).save(directory/"weave.png")
    pore = rng.uniform(0,1,x.shape)
    hide = np.clip(220+8*np.sin(x*.31+np.cos(y*.16))+8*(pore-.5)-16*(pore>.92),175,243)
    Image.fromarray(np.uint8(np.stack((hide,hide,hide),axis=-1))).save(directory/"hide.png")


def main():
    kael, targets = make_kael()
    native = Native("C03_Mira_Fen.glb", "Mira_Fen_MI_Peasant")
    fingers = TwoFingers(native, targets, unit(-Y-.17*X-.10*Z))
    data = {"kael":{"still":kael.encode()}, "mira":{}, "marks":{}}
    center = .5*(targets["index"][0]+targets["middle"][0])
    data["marks"]["contact"] = center.tolist()
    for phase, offset in (("beside",.074),("brush",0.)):
        mira = Standing(native, [.242,0,.126], [-.98,0,.194])
        mira.orient("spine_02", align(Y, X, unit(Y-.095*X), mira.side))
        mira.orient("spine_03", align(Y, X, unit(Y-.13*X), mira.side))
        mira.orient("Head", align(Z,Y,unit(-.55*X-.77*Z-.30*Y),Y))
        wrist = fingers.wrist + fingers.out*offset + .10*offset*Y
        mira.arm("r",wrist,fingers.frame)
        mira.fingers("r",.26, DIGITS[2:])
        for d,a in zip(PADS,fingers.angles):
            for j,rv in enumerate(a,1):
                bone = "%s_0%d_r" % (d,j)
                mira.orient(bone,mira.rotation(mira.parents[bone])@turn(rv))
            touch,_ = mira.skin(d,*fingers.pads[d])
            data["marks"][d+"_"+phase] = touch.tolist()
            if phase=="brush" and np.linalg.norm(touch-targets[d][0])>.002:
                raise ValueError(f"{d} unable to reach Kael's exposed finger: {touch}, {targets[d][0]}, shoulder {mira.origin('upperarm_r')}, wrist {wrist}, reached {mira.origin('hand_r')}, solved {wrist+fingers.forward(d,a)[0]}, normal {targets[d][1]}")
        data["mira"][phase] = mira.encode()
    print("P01 held hand",center," C03 brush",data["marks"]["index_brush"],data["marks"]["middle_brush"],flush=True)
    with tempfile.TemporaryDirectory(prefix="willow-graves-") as temp:
        pack_cloth(Path(temp))
        path = Path(temp)/"pose.json"
        path.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_touch.gd"),"--",str(path)],check=True)


if __name__ == "__main__":
    main()
