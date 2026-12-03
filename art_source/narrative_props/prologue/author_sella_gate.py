"""Build Sella's gate performance from her CC0 anatomy and original tailoring.

The neutral Quaternius woman and peasant patterns are sources only. All joint
placement, figure shaping, skirt, collar, hair and finishes belong to this scene.
Run with the repository art Python and Godot on PATH. No game scene is launched.
"""
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
SOURCE = GAME / "assets_external/characters_universal"
OUTPUT = GAME / "assets/narrative_props/prologue/sella_gate_figure.res"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

V = np.asarray
TAU = math.tau
UP = V([0., 1., 0.])
SIDE = V([1., 0., 0.])
FRONT = V([0., 0., 1.])
SCALE = .925
DIGITS = ("index", "middle", "ring", "pinky", "thumb")


def unit(v):
    return v / max(np.linalg.norm(v), 1e-10)


def turn(axis, angle):
    x, y, z = unit(V(axis))
    k = V([[0., -z, y], [z, 0., -x], [-y, x, 0.]])
    return np.eye(3) + math.sin(angle) * k + (1 - math.cos(angle)) * (k @ k)


def frame(axis, up):
    along = unit(V(axis))
    cross = unit(np.cross(along, up))
    return np.column_stack((along, np.cross(cross, along), cross))


def transfer(direction, up, target, dorsal):
    return frame(target, dorsal) @ frame(direction, up).T


def mix(a, b, t):
    return (1 - t) * V(a) + t * V(b)


class Source:
    def __init__(self, path):
        self.doc = json.loads(path.read_text())
        self.bin = (path.parent / self.doc["buffers"][0]["uri"]).read_bytes()
        self.nodes = self.doc["nodes"]
        world = gltf._world_matrices(self.doc)
        self.pivots = {n["name"]: V(world[i])[12:15] for i, n in enumerate(self.nodes)}
        self.parent = {self.nodes[c]["name"]:n["name"] for n in self.nodes for c in n.get("children", [])}
        self.parts = {}
        for node in self.nodes:
            if "mesh" not in node:
                continue
            skin = [self.nodes[i]["name"] for i in self.doc["skins"][node["skin"]]["joints"]]
            part = self.doc["meshes"][node["mesh"]]["primitives"][0]
            att = {name: V(gltf._accessor(self.doc, self.bin, a)) for name, a in part["attributes"].items()}
            att["tri"] = V(gltf._accessor(self.doc, self.bin, part["indices"])).reshape(-1, 3)
            att["skin"] = skin
            self.parts[node["name"]] = att


class Pose:
    def __init__(self, base, gate_knot=None):
        self.base = base
        self.p = base.pivots
        self.r, self.at = {}, {}
        # A staggered stance on the ground in the opening between the tailboard
        # and the shrine gate. Increasing +Z leans towards the parcel and lens.
        self.r["pelvis"] = turn(UP, .31) @ turn(SIDE, .13)
        self.at["pelvis"] = V([.206, .847, .080])
        for name, pitch in [("spine_01", .33), ("spine_02", .55), ("spine_03", .76),
                            ("neck_01", .92), ("Head", 1.02)]:
            self.orient(name, turn(UP, .17 if name in ("Head", "neck_01") else .31) @ turn(SIDE, pitch))
        body = base.parts["Superhero_Female"]
        self.pads = {f:self.pad(body, f) for f in DIGITS}
        # Underlying token transform is (x, z-min_z, -y) at the existing
        # TokenSeat. These are the two high points on OldWrapping's closed flap.
        index_tip = V([.2443, .8368, .5364])
        middle_tip = V([.2320, .8376, .5460])
        palm = transfer(-SIDE, UP, [.53, -.60, .595], [0., 1., -.08])
        pad_center = (self.pads["index"] + self.pads["middle"]) * .5
        right_wrist = (index_tip + middle_tip) * .5 - SCALE * palm @ (pad_center - self.p["hand_r"])
        right_wrist += V([.002, .002, .002])
        targets = {"index":index_tip, "middle":middle_tip,
                   "ring":V([.219,.851,.552]), "pinky":V([.203,.866,.55]),
                   "thumb":V([.244,.864,.507])}
        if gate_knot is not None:
            # Approach from the outer side. The thumb stays on the lower red
            # knot while the index feels the ash-grey turn across its top.
            target = gate_knot["index"]
            wrist_delta = target-index_tip + V([.007,.002,.005])
            right_wrist += wrist_delta
            targets = {key:at+wrist_delta+V([0.,.006,.002]) for key,at in targets.items()}
            targets.update(gate_knot)
        self.limb("upperarm", "lowerarm", "hand", "r", right_wrist, [-.52, -.42, -.88])
        self.orient("hand_r", palm)
        for f, target in targets.items():
            self.reach(f, V(target))
        # The tendons spread across several joints. Match the two weighted
        # native skin vertices, not only their last phalanx, to the fine cord.
        if gate_knot is not None:
            for f in ("index","thumb"):
                i = np.argmin(np.linalg.norm(body["POSITION"]-self.pads[f],axis=1))
                pad_part = {**body, "JOINTS_0":body["JOINTS_0"][i:i+1], "WEIGHTS_0":body["WEIGHTS_0"][i:i+1]}
                for _ in range(10):
                    actual = self.skin(pad_part,body["POSITION"][i:i+1])[0]
                    error = gate_knot[f] - actual
                    if np.linalg.norm(error)<.00025: break
                    self.reach(f,self.place(f+"_03_r",self.pads[f])+error)
        # Her free hand gathers a fold at her own hip, away from the token.
        self.limb("upperarm", "lowerarm", "hand", "l", [.371, .971, .156], [.40, -.22, -.75])
        self.orient("hand_l", transfer(SIDE, UP, [-.008, -.974, .227], [.95, -.08, .18]))
        for digit in DIGITS:
            for k, angle in enumerate((.22, .32, .18)):
                bone = f"{digit}_0{k+1}_l"
                self.orient(bone, self.rotation(self.base.parent[bone]) @ turn(FRONT, -angle))
        for side, end in [("r", [.107, .042, .177]), ("l", [.319, .043, .109])]:
            self.limb("thigh", "calf", "foot", side, end, [0., -.12, 1.])
            self.orient("foot_" + side, turn(UP, -.17 if side == "r" else .23))

    def rotation(self, bone):
        if bone in self.r:
            return self.r[bone]
        return self.rotation(self.base.parent[bone]) if bone in self.base.parent else np.eye(3)

    def origin(self, bone):
        if bone in self.at:
            return self.at[bone]
        parent = self.base.parent.get(bone)
        if parent is None:
            return self.p[bone] * SCALE
        return self.place(parent, self.p[bone])

    def place(self, bone, points):
        return self.origin(bone) + SCALE * ((V(points) - self.p[bone]) @ self.rotation(bone).T)

    def orient(self, bone, rotation):
        self.at[bone] = self.origin(bone)
        self.r[bone] = rotation

    def limb(self, upper, lower, end, side, target, pole):
        a, b, c = (s + "_" + side for s in (upper, lower, end))
        start = self.origin(a)
        v, w = self.p[b] - self.p[a], self.p[c] - self.p[b]
        l1, l2 = SCALE * np.linalg.norm(v), SCALE * np.linalg.norm(w)
        delta = V(target) - start
        distance = np.clip(np.linalg.norm(delta), abs(l1 - l2) + .0001, l1 + l2 - .0001)
        along = unit(delta)
        off = unit(V(pole) - along * np.dot(along, pole))
        near = (l1*l1 - l2*l2 + distance*distance) / (2 * distance)
        joint = start + near * along + math.sqrt(max(0., l1*l1 - near*near)) * off
        target = start + distance * along
        up = FRONT if upper == "thigh" else UP
        guide = FRONT if upper == "thigh" else V([0., .55, -.84])
        self.orient(a, transfer(v, up, joint - start, guide))
        self.orient(b, transfer(w, up, target - joint, guide))

    def pad(self, part, digit):
        names = part["skin"]
        distal, leaf = digit + "_03_r", digit + "_04_leaf_r"
        amount = ((part["JOINTS_0"] == names.index(distal)) * part["WEIGHTS_0"]).sum(axis=1)
        points = part["POSITION"][amount > .65]
        axis = unit(self.p[leaf] - self.p[distal])
        length = (points - self.p[distal]) @ axis
        end = points[length >= np.quantile(length, .68)]
        # The pad is a real vertex on the underside of the distal phalanx.
        target = np.median(end, axis=0)
        target[1] = np.quantile(end[:, 1], .15)
        return end[np.argmin(np.linalg.norm(end - target, axis=1))]

    def reach(self, digit, destination):
        chain = [f"{digit}_0{i}_r" for i in (1, 2, 3)]
        for _ in range(24):
            for k, bone in reversed(list(enumerate(chain))):
                pivot = self.origin(bone)
                a = unit(self.place(chain[-1], self.pads[digit]) - pivot)
                b = unit(destination - pivot)
                cross = np.cross(a, b)
                if np.linalg.norm(cross) <= 1e-8:
                    continue
                radians = min(.20, math.acos(np.clip(a @ b, -1., 1.)))
                rotation = turn(cross, radians)
                originals = {n:self.rotation(n).copy() for n in chain[k:]}
                for n in chain[k:]:
                    self.r[n] = rotation @ originals[n]
                    self.at.pop(n, None)

    def skin(self, part, points):
        out = np.zeros_like(points)
        joints, weights = part["JOINTS_0"], part["WEIGHTS_0"].astype(float)
        weights /= weights.sum(axis=1)[:, None]
        for i, name in enumerate(part["skin"]):
            w = ((joints == i) * weights).sum(axis=1)
            if np.any(w):
                rows = w > 0
                out[rows] += w[rows, None] * self.place(name, points[rows])
        return out


def sculpt_head(p):
    q = p.copy()
    head = (np.abs(p[:,0]) < .115) & (p[:,1] > 1.48)
    x, y, z = p[head].T
    cheek = np.exp(-((y - 1.612) / .042) ** 2)
    jaw = np.exp(-((y - 1.560) / .033) ** 2)
    forward = np.clip((z - .004) / .042, 0, 1)
    bridge = np.exp(-(x / .015) ** 2 - ((y - 1.637) / .033) ** 2)
    q[head, 0] *= 1. + .066 * cheek - .054 * jaw
    q[head, 2] += forward * (.0045 * bridge + .003 * cheek - .0016 * jaw)
    return q


class Figure:
    def __init__(self):
        self.surfaces = {}

    def add(self, name, points, triangles, uv):
        points, triangles = V(points), V(triangles).astype(int)
        if not len(triangles):
            return
        # Compact the anatomical crops so hidden donor surfaces never travel.
        used, indices = np.unique(triangles, return_inverse=True)
        points, uv = points[used], V(uv)[used]
        triangles = indices.reshape(-1, 3)
        normals = np.zeros_like(points)
        a, b, c = points[triangles].transpose(1, 0, 2)
        cross = np.cross(b-a,c-a)
        for k in range(3):
            np.add.at(normals, triangles[:, k], cross)
        normals /= np.maximum(1e-10, np.linalg.norm(normals, axis=1))[:,None]
        # Godot takes clockwise fronts; normals above use the glTF outward winding.
        triangles = triangles[:,[0,2,1]]
        g = self.surfaces.setdefault(name, {"p":[], "n":[], "uv":[], "i":[]})
        offset = len(g["p"]) // 3
        for key, data in (("p",points),("n",normals),("uv",uv)):
            g[key].extend(data.round(6).ravel().tolist())
        g["i"].extend((triangles + offset).ravel().tolist())

    def rings(self, name, points, turns=1):
        p = V(points)
        rows, cols = p.shape[:2]
        faces, uv = [], []
        for i in range(rows):
            for j in range(cols):
                uv.append((turns*j/(cols-1),i/(rows-1)))
                if i and j:
                    k = i*cols+j
                    faces.extend(((k-cols-1,k-cols,k),(k-cols-1,k,k-1)))
        self.add(name, p.reshape(-1,3), faces, uv)

    def cord(self, name, path, radii, width=1., panels=7):
        points = []
        for i, p in enumerate(path):
            tangent = unit(V(path[min(i+1,len(path)-1)]) - path[max(0,i-1)])
            guide = UP if abs(tangent @ UP) < .87 else SIDE
            u = unit(np.cross(tangent, guide))
            v = unit(np.cross(tangent, u))
            points.append([V(p) + radii[i]*(math.cos(a)*u + width*math.sin(a)*v)
                           for a in np.linspace(0,TAU,panels+1)])
        self.rings(name, points)


def mouth_corner(fig, body, rest, posed):
    # On the original face atlas, the upper and lower lips meet at this
    # corner of the sculpted cheek. A few dry millimetres continue the seam.
    guide = V([[.02465, 1.58520], [.02525, 1.58513], [.02591, 1.58495],
               [.02647, 1.58468], [.02697, 1.58467], [.02749, 1.58442],
               [.02804, 1.58417]])
    half_width = [.00003, .00021, .00033, .00027, .00019, .00013, .00002]
    tri = body["tri"]
    vertices = rest[tri]
    lo, hi = guide.min(axis=0)-.00045, guide.max(axis=0)+.00045
    near = ((vertices[:, :, :2].max(axis=1) >= lo).all(axis=1) &
            (vertices[:, :, :2].min(axis=1) <= hi).all(axis=1) &
            (vertices[:, :, 2].min(axis=1) > .045))
    tri = tri[near]
    a, b, c = rest[tri].transpose(1, 0, 2)
    ab, ac = b-a, c-a
    det = ab[:,0]*ac[:,1] - ab[:,1]*ac[:,0]
    inv = np.divide(1., det, out=np.zeros_like(det), where=np.abs(det)>1e-10)
    points, uvs, faces = [], [], []
    for i, xy in enumerate(guide):
        tangent = unit(guide[min(i+1,len(guide)-1)] - guide[max(0,i-1)])
        across = V([-tangent[1], tangent[0]])
        for side in (-1, 0, 1):
            x, y = xy + across*side*half_width[i]
            v = ((x-a[:,0])*ac[:,1] - (y-a[:,1])*ac[:,0])*inv
            w = (ab[:,0]*(y-a[:,1]) - ab[:,1]*(x-a[:,0]))*inv
            inside = (np.abs(det)>1e-10) & (v>=-1e-7) & (w>=-1e-7) & (v+w<=1.0000001)
            if not inside.any():
                raise ValueError("Sella's lip corner lost its supporting cheek triangle")
            j = np.argmax(np.where(inside, a[:,2]+v*ab[:,2]+w*ac[:,2], -np.inf))
            weights = V([1-v[j]-w[j], v[j], w[j]])
            face = posed[tri[j]]
            normal = unit(np.cross(face[1]-face[0], face[2]-face[0]))*np.sign(det[j])
            # The middle remains close to the cheek. The dry edge catches
            # ordinary daylight. Both UV and pose match the underlying lip.
            points.append(weights@face + normal*(.00011 if side<=0 else .00021))
            uvs.append(weights@body["TEXCOORD_0"][tri[j]])
        if i:
            for j in range(2):
                k = 3*(i-1)+j
                faces.extend([(k,k+3,k+4),(k,k+4,k+1)])
    fig.add("mouth_split",points,faces,uvs)


def body_parts(fig, pose, female, peasant):
    body = female.parts["Superhero_Female"]
    points = sculpt_head(body["POSITION"])
    posed = pose.skin(body, points)
    tri = body["tri"]
    for name, keep in [("face", (np.abs(points[:,0]) < .124) & (points[:,1] > 1.459)),
                       ("hands", (np.abs(points[:,0]) > .596) & (points[:,1] > 1.25))]:
        fig.add(name, posed, tri[np.all(keep[tri],axis=1)], body["TEXCOORD_0"])
    mouth_corner(fig, body, points, posed)
    for donor, name in [("Eyebrows","brows"),("Eyes","eyes")]:
        part = female.parts[donor]
        fig.add(name, pose.skin(part, sculpt_head(part["POSITION"])), part["tri"], part["TEXCOORD_0"])
    for donor, name in [("Female_Peasant_Body","bodice"),("Female_Peasant_Arms","sleeves"),("Female_Peasant_Feet","boots")]:
        part = peasant.parts[donor]
        p = part["POSITION"].copy()
        tri = part["tri"]
        if name == "sleeves":
            tri = tri[np.all(np.abs(p[tri,0]) < .652, axis=1)]
            # Cut for movement at the working elbow and taper into cuffs.
            axis = np.interp(np.abs(p[:,0]), [.14,.40,.59,.66], [1.425,1.417,1.419,1.418])
            ease = 1.04 + .11*np.exp(-((np.abs(p[:,0])-.44)/.14)**2)
            p[:,1] = axis + (p[:,1]-axis)*ease
            p[:,2] = -.054 + (p[:,2]+.054)*ease
        fig.add(name, pose.skin(part,p), tri, part["TEXCOORD_0"])
    return body


def clothes(fig, pose):
    # Lower skirt hangs under gravity; only the upper gathers follow the waist.
    hem_centre = V([.218, .089, .113])
    angles = np.linspace(0, TAU, 77)
    def waist(a, y):
        return pose.place("spine_01", [.165*math.sin(a),y,-.018+.138*math.cos(a)])
    def skirt(a, t):
        fold = (1-t*.70)*(.012*math.sin(12*a+.72*t)+.006*math.sin(19*a-.80*t))
        hem = hem_centre + V([(.246+fold)*math.sin(a), .012*math.sin(5*a),
                             (.166+fold)*math.cos(a)])
        p = mix(hem, waist(a,1.058),t)
        p += V([.022*math.sin(a),.0,.013*math.cos(a)]) * math.sin(math.pi*t)
        # One pinched fold rises to the nonworking hand.
        pleat = math.exp(-((a-1.13)/.20)**2) * math.sin(math.pi*t)**1.5
        p[1] += .048*pleat
        p[2] += .014*pleat
        return p
    rows = [[skirt(a,t) for a in angles] for t in np.linspace(0,1,29)]
    fig.rings("skirt", rows, 5)
    fig.rings("hem", [[skirt(a,t)+V([.0014*math.sin(a),0,.0014*math.cos(a)]) for a in angles]
                      for t in [.012,.015,.020,.025]], 5)
    fig.rings("sash", [[waist(a,y)+V([.0016*math.sin(a),0,.0016*math.cos(a)]) for a in angles]
                       for y in np.linspace(1.035,1.073,5)], 5)
    # A narrow collar of unbleached linen crosses on her own breast.
    collar = []
    for r in np.linspace(0,1,9):
        ring = []
        for a in np.linspace(-math.pi,math.pi,57):
            front = max(0, math.cos(a))
            pt = [(.052+.046*r)*math.sin(a), 1.504-.011*r-.052*r*front**3,
                  -.034+(.052+.044*r)*math.cos(a)]
            ring.append(pose.place("spine_03", pt))
        collar.append(ring)
    fig.rings("collar", list(reversed(collar)), 4)
    # Turn each sleeve end over the actual wrist. A little extra gathered cloth
    # meets the visible anatomical wrist even when the forearm is rotated.
    for side, sign in [("r",-1),("l",1)]:
        name = "lowerarm_"+side
        wrist = pose.p["hand_"+side]
        p = []
        for t in np.linspace(0,1,6):
            x = sign*mix(.596,.638,t)
            p.append([pose.place(name, [x,wrist[1]+(.0295-.006*t)*math.sin(a),
                                       wrist[2]+(.0345-.006*t)*math.cos(a)])
                      for a in np.linspace(0,TAU,29)])
        fig.rings("cuffs",p if sign < 0 else list(reversed(p)),2)


def gathered_hair(fig, pose, body):
    original = sculpt_head(body["POSITION"])
    tri = body["tri"]
    mask = (np.abs(original[:,0]) < .13) & (original[:,1] > 1.50)
    a,b,c = original[tri[np.all(mask[tri],axis=1)]].transpose(1,0,2)
    ab,ac = b-a,c-a
    centre = V([0.,1.675,-.015])
    def scalp(angle,t):
        front = max(0.,math.cos(angle))
        back = max(0.,-math.cos(angle))
        fall = 1.82 - .46*front + .64*back
        phi = .007 + t*(fall-.007)
        ray = V([math.sin(phi)*math.sin(angle),math.cos(phi),math.sin(phi)*math.cos(angle)])
        pvec = np.cross(ray, ac)
        det = np.einsum("ij,ij->i",ab,pvec)
        inv = np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1e-10)
        tangent = centre-a
        u = np.einsum("ij,ij->i",tangent,pvec)*inv
        qvec = np.cross(tangent,ab)
        v = (qvec@ray)*inv
        depth = np.einsum("ij,ij->i",ac,qvec)*inv
        valid = (u>=0)&(v>=0)&(u+v<=1)&(depth>0)
        if not valid.any():
            raise ValueError("Neutral scalp no longer supports the swept hair section")
        loft = .0045+.006*back+.002*math.sin(8*angle+t*7)**2
        return centre+(max(depth[valid])+loft)*ray
    # Work upward so the surface normal faces out on the 0..2π ring.
    rings = []
    for t in np.linspace(1,0,17):
        rings.append([pose.place("Head",scalp(a,t)) for a in np.linspace(0,TAU,65)])
    fig.rings("hair",rings,6)
    for i in range(34):
        angular = -math.pi+TAU*(i+.20)/34
        path=[]
        for t in np.linspace(.11,.98,14):
            sweep = .23*math.sin(math.pi*t)*math.sin(angular+.6)
            p=scalp(angular+sweep,t)
            path.append(pose.place("Head",p+.0008*unit(p-centre)))
        fig.cord("hair_lights" if i%5 in (1,4) else "hair", path,
                 [.00025+.00165*max(0.,math.sin(math.pi*j/13))**.80 for j in range(14)], .74, 6)
    # Short, sideways-folded plait at the nape, tucked under its own length.
    for k in range(3):
        path = []
        variance = TAU*k/3
        for t in np.linspace(0,1,26):
            angle = -1.15 + 3.50*t
            spine = V([.01+.036*math.sin(angle),1.593-.032*math.cos(angle),-.096-.013*math.cos(angle)])
            wobble=TAU*t*1.75+variance
            spine += V([.007*math.cos(wobble),.006*math.sin(wobble),.005*math.cos(wobble)])
            path.append(pose.place("Head",spine))
        fig.cord("hair" if k==1 else "hair_lights",path,[.007+.002*math.sin(math.pi*t) for t in np.linspace(0,1,26)],.80,8)


def materials(work):
    original=SOURCE
    def shrink(path, name, extent):
        with Image.open(path) as src:
            im=src.convert("RGB")
            im.thumbnail((extent,extent),Image.Resampling.LANCZOS)
            im.save(work/(name+".png"))
    shrink(original/"T_Superhero_Female_Dark_BaseColor_1K.png","skin",512)
    shrink(original/"T_Eye_Brown.png","eyes",192)
    shrink(original/"T_Peasant_BaseColor_1K.png","peasant",384)
    rng=np.random.default_rng(417)
    y,x=np.mgrid[:128,:128]
    grain=rng.normal(0,1.2,(128,128))
    weave=(2.2*np.cos(TAU*x/8.0)+1.7*np.cos(TAU*y/4.0)
           +1.5*np.cos(TAU*(x+y)/16)+grain)
    Image.fromarray(np.uint8(np.clip(242+weave,0,255)),"L").save(work/"weave.png")
    # Recoloured peasant weave keeps the original seams and fitted cloth
    # folds. No named NPC costume or human texture pack is loaded in the game.
    with Image.open(work/"peasant.png") as source:
        light=np.asarray(source.convert("L"),dtype=float)
    lo,hi=np.quantile(light,[.10,.94])
    cloth=np.uint8(np.clip(164+(light-lo)/max(1.,hi-lo)*85,115,255))
    Image.fromarray(cloth,"L").save(work/"cut_cloth.png")


def finish_portraits():
    subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                    "--script","res://tools/share_character_portrait_maps.gd","--","sella"],check=True)


def main():
    female=Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    peasant=Source(SOURCE/"Female_Peasant.gltf")
    pose=Pose(female)
    fig=Figure()
    body=body_parts(fig,pose,female,peasant)
    clothes(fig,pose)
    gathered_hair(fig,pose,body)
    with tempfile.TemporaryDirectory(prefix="ashen-sella-gate-") as folder:
        work=Path(folder)
        pins_file=work/"knot.json"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"drape_gate_knot.gd"),"--",str(pins_file)],check=True)
        pins=json.loads(pins_file.read_text())
        # The card lays the original wrapping flat on its TokenSeat.
        seat=V([.23147,.825+pins["seat_height"],.54232])
        def on_deck(v):
            x,y,z=v
            return seat+V([x,z,-y])
        stages={}
        for name,suffix in (("TouchBinding",""),("TestKnot","_lift")):
            touch={f:on_deck(pins[f+suffix]) for f in ("index","thumb")}
            moved=Pose(female,touch)
            hands=Figure()
            body_parts(hands,moved,female,peasant)
            clothes(hands,moved)
            # Only these three surfaces move. Omit all stationary geometry
            # from the authored transport and the compressed relative targets.
            stages[name]={k:{"p":hands.surfaces[k]["p"],"n":hands.surfaces[k]["n"]}
                          for k in ("sleeves","hands","cuffs")}
        (work/"targets.json").write_text(json.dumps(stages,separators=(",",":")))
        (work/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Sella gate figure bake"\n')
        (work/"figure.json").write_text(json.dumps(fig.surfaces,separators=(",",":")))
        materials(work)
        shutil.copyfile(HERE/"cook_sella_gate.gd",work/"cook.gd")
        out=work/OUTPUT.name
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(work),
                        "--script","res://cook.gd","--",str(out)],check=True,timeout=180)
        shutil.copyfile(out,OUTPUT)
    finish_portraits()


if __name__=="__main__":
    main()
