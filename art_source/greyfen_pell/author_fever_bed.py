"""Pell asleep at Mira's, before she is well enough to draw at home."""
import json
import math
from pathlib import Path
import shutil
import subprocess
import tempfile

import numpy as np

from author_pell import (
    BedsidePose, ChildRig, Figure, FRONT, HERE, ROOT, SCALE, SIDE, SOURCE,
    Source, UP, V, anatomy, cushion, hair, images, transfer, turn,
)

OUT = ROOT / "outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props/greyfen/pell_fever_pallet.scn"


class SleepingPose(BedsidePose):
    def __init__(self, rig):
        self.base, self.p, self.at, self.r = rig, rig.pivots, {}, {}
        self.at["pelvis"] = V([.18, .365, -.075])
        self.r["pelvis"] = turn(FRONT, 1.46) @ turn(UP, -.20)
        for joint, tilt, roll in (("spine_01", 1.48, -.18), ("spine_02", 1.49, -.12),
                                  ("spine_03", 1.51, -.08), ("neck_01", 1.52, -.02),
                                  ("Head", 1.56, .04)):
            self.orient(joint, turn(FRONT, tilt) @ turn(UP, roll))
        # Set the palm from the child's own middle knuckle and lower cheek.
        # The wrist and sleeve approach from below the chin, at pillow height.
        cheek = self.cloth("Head", [-.068, 1.619, .042])
        palm = transfer(-SIDE, UP, [-.93, .10, .32], [.04, .98, -.13])
        wrist = cheek - .008*UP - SCALE*palm@(self.p["middle_01_r"]-self.p["hand_r"])
        self.limb("upperarm", "lowerarm", "hand", "r", wrist, [.45, -.27, 1.0])
        self.orient("hand_r", palm)
        # Her other arm rests across her middle beneath the coverlet.
        self.limb("upperarm", "lowerarm", "hand", "l", [.086, .451, -.041], [.39, -.35, -.72])
        self.orient("hand_l", transfer(SIDE, UP, [.91, -.19, -.27], [.18, .97, .03]))
        for side, curl in (("r", 1.), ("l", -.37)):
            for digit, tension in (("index", .84), ("middle", 1.), ("ring", 1.), ("pinky", .98), ("thumb", .62)):
                for i, angle in enumerate((.81, 1.06, .72), 1):
                    joint = f"{digit}_0{i}_{side}"
                    self.orient(joint, self.rotation(self.base.parent[joint]) @ turn(FRONT, angle*curl*tension))


class FacialSurface:
    """Front intersection and original facial UV for the new closed lids."""
    def __init__(self, part):
        xyz = part["POSITION"]
        tris = part["tri"]
        tris = tris[np.all((xyz[tris, 1] > 1.58) & (xyz[tris, 1] < 1.72)
                           & (abs(xyz[tris, 0]) < .097), axis=1)]
        self.points = xyz[tris]
        self.uv = part["TEXCOORD_0"][tris]
        a, b, c = self.points.transpose(1, 0, 2)
        self.a, self.ab, self.ac = a, b-a, c-a
        self.det = self.ab[:, 0]*self.ac[:, 1] - self.ab[:, 1]*self.ac[:, 0]

    def hit(self, x, y):
        dx, dy = x-self.a[:, 0], y-self.a[:, 1]
        inv = np.divide(1., self.det, out=np.zeros_like(self.det), where=np.abs(self.det)>1.e-12)
        u = (dx*self.ac[:, 1]-dy*self.ac[:, 0])*inv
        v = (self.ab[:, 0]*dy-self.ab[:, 1]*dx)*inv
        hits = np.flatnonzero((u>=0) & (v>=0) & (u+v<=1) & (inv!=0))
        if not len(hits):
            return None
        depths = self.a[:, 2] + self.ab[:, 2]*u + self.ac[:, 2]*v
        i = hits[np.argmax(depths[hits])]
        return depths[i], (1.-u[i]-v[i])*self.uv[i, 0]+u[i]*self.uv[i, 1]+v[i]*self.uv[i, 2]


def shut_lids(fig, pose, donor):
    del fig.surfaces["Eyes"]
    skin = FacialSurface(donor.parts["Superhero_Female"])
    eyes = FacialSurface(donor.parts["Eyes"])
    landmarks = [.0168, .019, .024, .030, .035, .040, .045, .049, .0525]
    lower = [1.6524, 1.6515, 1.6486, 1.6478, 1.6478, 1.6478, 1.6486, 1.6512, 1.6540]
    upper = [1.6530, 1.6540, 1.6571, 1.6586, 1.6590, 1.6594, 1.6600, 1.6590, 1.6550]
    for sign in (-1, 1):
        pts, uvs, seam, faces = [], [], [], []
        for col, dist in enumerate(np.linspace(landmarks[0], landmarks[-1], 35)):
            x = sign*dist
            lo = np.interp(dist, landmarks, lower) - .0015
            hi = np.interp(dist, landmarks, upper) + .0015
            meet = lo + .33*(hi-lo)
            bottom = skin.hit(x, lo-.0008)
            top = skin.hit(x, hi+.0008)
            for row, y in enumerate(np.r_[np.linspace(lo, meet, 4), np.linspace(meet, hi, 7)[1:]]):
                u = (y-lo)/(hi-lo)
                eye_hit, skin_hit = eyes.hit(x, y), skin.hit(x, y)
                anchor = top if top is not None else bottom
                if anchor is None:
                    anchor = skin.hit(x, hi+.006)
                depth = max([hit[0] for hit in (eye_hit, skin_hit) if hit is not None] or [anchor[0]])
                depth += .00035 + .00085*math.sin(math.pi*u)
                pos = pose.cloth("Head", [x, y, depth])
                pts.append(pos)
                uv1 = bottom[1] if bottom is not None else anchor[1]
                uv2 = top[1] if top is not None else anchor[1]
                uvs.append((1-u)*uv1+u*uv2)
                if row == 3:
                    seam.append(pose.cloth("Head", [x, y, depth+.00022]))
                if col and row:
                    n = col*10+row
                    pair = [(n-11, n-1, n), (n-11, n, n-10)]
                    faces.extend(pair if sign>0 else [tuple(reversed(t)) for t in pair])
        fig.add("Skin", pts, faces, uvs)
        fig.cord("Brows", seam, [.00015+.00039*math.sin(t*math.pi) for t in np.linspace(0, 1, len(seam))], .75, 7)


def cover(fig, pose):
    chest = pose.cloth("spine_03", [.15, 1.365, .015])
    def surface(t, u):
        x = chest[0] + (.928-chest[0])*t - .037*u + .018*math.sin(5*u+t)
        width = .255+.036*math.sin(math.pi*t)
        z = -.075+width*u+.026*math.sin(3*t)*t
        crown = .425+.112*math.exp(-((x-(chest[0]+.09))/.22)**2)
        crown += .050*math.exp(-((t-.67)/.13)**2)-.061*t
        y = crown-(crown-.224)*abs(u)**2.1-.058*t**8
        y += (.004+.003*abs(u))*math.sin(16*u-2.3*t) + .007*math.cos(8*u+9*t)*t
        return V([x,y,z])
    across = np.linspace(-1,1,47)
    fig.rings("Coverlet", [[surface(t,u) for u in across] for t in np.linspace(0,1,42)], 6)
    for offset in (.014,.037,.865):
        fig.rings("Selvedge", [[surface(t,u)+.0009*UP for u in across] for t in (offset,offset+.008)], 5)
    top = [surface(0,u) for u in across]
    fig.cord("Selvedge", top, [.0037]*len(top), .72, 7)
    return chest


def inhale(row, chest, active):
    pts = V(row["p"]).reshape(-1,3).copy()
    normals = V(row["n"]).reshape(-1,3).copy()
    if active:
        dx = (pts[:,0]-chest[0]-.065)/.145
        dz = (pts[:,2]+.044)/.169
        weight = np.exp(-dx*dx-dz*dz) * np.clip((pts[:,1]-.272)/.15,0,1)
        pts[:,1] += .0054*weight
        pts[:,2] += .0015*weight
        normals[:,0] += normals[:,1]*.0108*dx*weight/.145
        normals[:,2] += normals[:,1]*.0108*dz*weight/.169
        normals /= np.maximum(1.e-10, np.linalg.norm(normals, axis=1))[:,None]
    return {"p":pts.round(6).ravel().tolist(), "n":normals.round(6).ravel().tolist()}


def main():
    donor = Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    pose = SleepingPose(ChildRig(donor))
    figure, bedding = Figure(), Figure()
    anatomy(figure,pose,donor)
    shut_lids(figure,pose,donor)
    hair(figure,pose,donor)
    chest = cover(figure,pose)
    cheek = pose.cloth("Head", [-.068,1.619,.042])
    cushion(bedding,"Pallet",[.117,.115,-.057],[.849,.112,.323],0,.10,"LinenFacing")
    cushion(bedding,"Pillow",cheek+V([-.023,-.100,-.065]),[.205,.102,.209],.03,.23,"LinenFacing")
    # The focus lies between the sleeping child's cheek/knuckles and her breathing chest.
    face = pose.cloth("Head", [0.,1.642,.071])
    focus = (.72*face + .28*chest + .018*UP).tolist()
    morph = {k:inhale(row,chest,k in ("Shift","LinenFacing","Coverlet","Selvedge"))
             for k,row in figure.surfaces.items()}
    with tempfile.TemporaryDirectory(prefix="pell-at-miras-") as folder:
        path = Path(folder)
        (path/"project.godot").write_text("config_version=5\n")
        for name, data in (("Rest",figure.surfaces),("Inhale",morph),("Linen",bedding.surfaces),("Focus",{"at":focus})):
            (path/(name+".json")).write_text(json.dumps(data,separators=(",",":")))
        images(path)
        shutil.copyfile(HERE/"bake_pallet.gd", path/"pell_art.gd")
        shutil.copyfile(HERE/"bake_fever_bed.gd", path/"cook.gd")
        subprocess.run(["godot","--headless","--path",str(path),"--script","res://cook.gd","--",str(OUT)],check=True)


if __name__ == "__main__":
    main()
