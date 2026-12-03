"""Oren, on the aft board, waving at the upstairs room.

Build with the Mint art Python and Godot on PATH. Porch Oren supplies his
anatomy, cut shirt (including the actual holes), coat, boots and hair.
Figure space is metres, Y up and +Z aft. The wagon travels toward -Z.
"""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "oren_porch"))
import author_porch as oren

V = np.asarray
X, Y, Z = oren.SIDE, oren.UP, oren.FRONT
SCALE, turn, unit, transfer = oren.SCALE, oren.turn, oren.unit, oren.transfer
BOARD_EDGE = .209
STANDING_SHIFT = V([0., .003, .027])


def smooth(a, b, x):
    u = np.clip((x-a)/(b-a), 0, 1)
    return u*u*(3-2*u)


class WagonPose(oren.Pose):
    def __init__(self, donor, phase):
        self.base = oren.Bind(donor)
        self.p = self.base.pivots
        self.at = {"pelvis": V([0., .079, -.014])}
        self.r = {"pelvis": turn(Y, .032) @ turn(X, -.146) @ turn(Z, -.018)}
        for joint, yaw, pitch, roll in [
            ("spine_01", .038, -.13, -.013), ("spine_02", .063, -.052, -.021),
            ("spine_03", .118, .012, -.020), ("neck_01", .263, -.063, .003),
            ("Head", .411, -.066, -.012),
        ]:
            self.orient(joint, turn(Y, yaw) @ turn(X, pitch) @ turn(Z, roll))

        self.seated_leg("r", [-.108, -.279, .281], [-.042, .10, 1.], -.097, .18)
        self.seated_leg("l", [ .116, -.258, .335], [ .057, .10, 1.],  .118, .265)

        # His other hand stays on the upper thigh, near the turned shirt
        # cuff. Leave the brass crow/cord with the preceding prologue setup.
        self.limb("upperarm", "lowerarm", "hand", "l", [.110, .137, .111], [.80, -.30, -.60])
        left = transfer(X, Y, [-.12, -.32, .94], [.061, .94, .31])
        self.orient("hand_l", left)
        self.fingers("l", (.085, .13, .16, .21, .26), (0, .025, .007, -.023, -.055))

        if phase == "rest":
            wrist = [-.136, .168, .145]
            fingers = [-.44, -.27, .855]
            dorsal = [-.38, .86, .22]
            pole = [-.88, -.29, -.34]
            bends = (.10, .17, .205, .25, .32)
            spread = (-.02, .035, 0., -.035, -.065)
        else:
            # One greeting, issued from the elbow. The last motion is
            # chiefly at the wrist; the upper arm has already arrived.
            rock = phase == "wave"
            wrist = [-.244 if rock else -.238, .602 if rock else .606, .144 if rock else .140]
            fingers = [-.315, .944, .107] if rock else [.079, .991, .106]
            dorsal = [-.344, -.046, -.939] if rock else [-.384, .124, -.914]
            pole = [-.88, -.56, -.11]
            bends = (.095, .054, .045, .078, .11)
            spread = (-.070, .105, .039, -.042, -.118)
        self.limb("upperarm", "lowerarm", "hand", "r", wrist, pole)
        self.orient("hand_r", transfer(-X, Y, fingers, dorsal))
        self.fingers("r", bends, spread)

    def dressed(self, bone, p):
        return self.place(bone, oren.young(p))

    def seated_leg(self, side, ankle, pole, yaw, toe_drop):
        thigh, calf, foot = (name+"_"+side for name in ("thigh", "calf", "foot"))
        hip = self.origin(thigh)
        first, second = self.p[calf]-self.p[thigh], self.p[foot]-self.p[calf]
        a, b = SCALE*np.linalg.norm(first), SCALE*np.linalg.norm(second)
        delta = V(ankle)-hip
        length = min(np.linalg.norm(delta), a+b-.0001)
        axis = unit(delta)
        across = unit(V(pole)-axis*(V(pole)@axis))
        along = (a*a - b*b + length*length)/(2*length)
        knee = hip + along*axis + math.sqrt(max(0., a*a-along*along))*across
        lateral = turn(Y, .60*yaw) @ X
        # A thigh turning ninety degrees toward the camera must keep its
        # lateral seam outside; locking the front axis at the knee twists it.
        self.orient(thigh, transfer(first, X, knee-hip, lateral))
        self.orient(calf, transfer(second, X, hip+length*axis-knee, lateral))
        self.orient(foot, turn(Y, yaw) @ turn(X, toe_drop))

    def fingers(self, side, bends, spreads):
        sign = 1. if side == "r" else -1.
        for digit, bend, spread in zip(oren.DIGITS, bends, spreads):
            for i, portion in enumerate((1., .77, .48), 1):
                name = f"{digit}_0{i}_{side}"
                parent = self.rotation(self.base.parent[name])
                splay = turn(Y, sign*spread) if i == 1 else np.eye(3)
                self.orient(name, parent @ splay @ turn(Z, sign*bend*portion))


class Standing:
    def __init__(self, pose):
        self.pose = pose

    def origin(self, key):
        return self.pose.p[key]*SCALE + STANDING_SHIFT


class SeatedCoat:
    """Lay the actual open porch coat on the sitting body and timber."""
    def __init__(self, fig, pose):
        self.fig, self.pose = fig, pose

    def drape(self, raw):
        raw = V(raw)
        original_shape = raw.shape
        points = raw.reshape(-1, 3)
        p = (points-STANDING_SHIFT)/SCALE
        y = points[:, 1]
        upper = smooth(.81, 1.13, y)[:, None]
        placed = (1.-upper)*self.pose.place("spine_01", p) + upper*self.pose.place("spine_03", p)
        # The hem has real seat support at the back. At the front each open
        # corner rides separately over the top of its corresponding thigh.
        hem = 1.-smooth(.65, .813, y)
        front = smooth(-.025, .071, points[:, 2])
        placed[:, 2] += hem*(.033*front-.029*(1.-front))
        placed[:, 1] += hem*(.102*front + .004*(1.-front))
        return placed.reshape(original_shape)

    def rings(self, name, rings, turns=1):
        self.fig.rings(name, self.drape(rings), turns)

    def cord(self, name, path, radii, width, panels):
        self.fig.cord(name, self.drape(path), radii, width, panels)


def palm_contact(part, raw, final):
    # The same palmar skin triangle in all three poses. Cast from beneath the
    # donor's right palm at the middle/ring metacarpals, before posing.
    seeds = [raw["hand_r"], raw["middle_01_r"], raw["ring_01_r"]]
    middle = .39*seeds[0] + .37*seeds[1] + .24*seeds[2]
    origin = middle - Y*.11
    tris = part["tri"]
    face = part["POSITION"][tris]
    a, b, c = face.transpose(1, 0, 2)
    ab, ac = b-a, c-a
    cross = np.cross(Y, ac)
    det = np.sum(ab*cross, axis=1)
    inv = np.divide(1., det, out=np.zeros_like(det), where=abs(det)>1.e-10)
    offset = origin-a
    q = np.cross(offset, ab)
    u, v = np.sum(offset*cross, axis=1)*inv, (q@Y)*inv
    d = np.sum(ac*q, axis=1)*inv
    okay = (u>=0) & (v>=0) & (u+v<=1.) & (d>0) & (abs(det)>1.e-10)
    if not np.any(okay):
        raise ValueError("Original right palm has no skin at metacarpal sample")
    k = int(np.argmin(np.where(okay, d, np.inf)))
    triangle = final[tris[k]]
    normal = unit(np.cross(triangle[1]-triangle[0], triangle[2]-triangle[0]))
    return V([1-u[k]-v[k], u[k], v[k]]) @ triangle, normal


def seat_contact(fig, offset):
    # Only textile which actually extends into the board comes to rest on
    # its top. The knees and boots are ahead of this timber and hang freely.
    for key, surface in fig.surfaces.items():
        points = V(surface["p"]).reshape(-1,3)
        points[:, 1] -= offset
        if key in ("Breeches", "DampWool", "CoatFacing", "GoodShirt"):
            z = points[:, 2]
            support = 1.-smooth(BOARD_EDGE+.001, BOARD_EDGE+.019, z)
            points[:, 1] += support*np.maximum(0., -points[:, 1])
            idx = V(surface["i"]).reshape(-1,3)[:, [0,2,1]]
            normals = np.zeros_like(points)
            a,b,c = points[idx].transpose(1,0,2)
            cross = np.cross(b-a,c-a)
            for col in range(3):
                np.add.at(normals, idx[:,col], cross)
            normals /= np.maximum(1e-12, np.linalg.norm(normals, axis=1))[:,None]
            surface["n"] = normals.round(6).reshape(-1).tolist()
        surface["p"] = points.round(6).reshape(-1).tolist()


def shape(donor, clothes, phase, seat_height=None):
    pose = WagonPose(donor, phase)
    body = donor.parts["SuperHero_Male"]
    final = pose.skin(body, oren.young(body["POSITION"]))
    skin = oren.SkinSurface(body, final)
    fig = oren.Figure()
    oren.skin_and_nails(fig, donor, pose, skin, final)
    # This departure precedes his Greyfen pastry. The ink that survived
    # washing under his thumbnail is already fitted to the native nail.
    fig.surfaces.pop("ChinGrease")
    oren.hair(fig, pose, skin)
    # Author the familiar shirt with its actual worn elbow openings. The coat
    # below uses the same pattern as the porch, laid separately onto the seat.
    shirt = oren.Figure()
    oren.clothing(shirt, donor, pose, clothes)
    for key, part in shirt.surfaces.items():
        if key not in ("DampWool", "CoatFacing", "HornButtons"):
            fig.surfaces[key] = part
    oren.coat(SeatedCoat(fig, pose), Standing(pose))
    if seat_height is None:
        pants = V(fig.surfaces["Breeches"]["p"]).reshape(-1, 3)
        seat_rows = pants[(abs(pants[:,0])<.125)&(pants[:,2]<.135)]
        seat_height = np.quantile(seat_rows[:,1], .08)
    seat_contact(fig, seat_height)
    eyes = donor.parts["Eyes"]
    eye_skin = pose.skin(eyes, oren.young(eyes["POSITION"]))
    eye_side = eyes["POSITION"][:,0]>0.
    eye_pair = [.5*(eye_skin[side].max(0)+eye_skin[side].min(0)) for side in (eye_side,~eye_side)]
    forward = unit(pose.rotation("Head")@Z)
    depth = np.mean([np.max((eye_skin[side]-c)@forward) for side,c in zip((eye_side,~eye_side),eye_pair)])
    pos = V([0., seat_height, 0.])
    palm, normal = palm_contact(body, donor.pivots, final)
    marks = {"eyes": .5*(eye_pair[0]+eye_pair[1])+forward*depth-pos,
             "gaze": forward, "palm": palm-pos, "palm_out": normal,
             "elbow":pose.origin("lowerarm_r")-pos}
    if phase=="rest":
        # Each socket keeps its original posed centre. Fit the globe to the
        # donor's whole eye surface, including its back underneath the lid.
        for name, mask in (("eye_left", eye_side), ("eye_right", ~eye_side)):
            globe = np.unique(eye_skin[mask], axis=0)
            mean = globe.mean(axis=0)
            centered = globe - mean
            radius_sq = np.sum(centered**2, axis=1)
            center_offset = np.linalg.lstsq(2*centered, radius_sq-radius_sq.mean(), rcond=None)[0]
            marks[name] = mean + center_offset - pos
        pants = V(fig.surfaces["Breeches"]["p"]).reshape(-1,3)
        on_board = pants[(pants[:,1]<.00001)&(pants[:,2]<.135)&(abs(pants[:,0])<.125)]
        marks["seat"] = np.mean(on_board,axis=0)
        marks["board_edge"] = V([0., 0., BOARD_EDGE])
    return fig.surfaces, marks, seat_height


def main():
    donor = oren.Source(oren.SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    clothes = oren.Source(oren.SOURCE/"Male_Peasant.gltf")
    original, marks, seat_height = shape(donor, clothes, "rest")
    samples = {"palm_rest": marks.pop("palm"), "palm_out_rest": marks.pop("palm_out"),
               "elbow_rest": marks.pop("elbow"), **marks}
    targets = {}
    for name, phase in (("LiftHand","up"), ("Wave","wave")):
        parts, moved, _ = shape(donor, clothes, phase, seat_height)
        targets[name] = {k: {"p":v["p"], "n":v["n"]} for k,v in parts.items()}
        for key in ("palm", "palm_out", "elbow"):
            samples[key+"_"+phase] = moved[key]
    with tempfile.TemporaryDirectory(prefix="orens-window-wave-") as tmp:
        folder = Path(tmp)
        (folder/"project.godot").write_text("config_version=5\n")
        # The porch cooker provides the identical material and embedded texture
        # palette. Only the independent pose cooker changes.
        (folder/"palette.gd").write_bytes((HERE.parent/"oren_porch/bake_porch.gd").read_bytes())
        (folder/"cook.gd").write_bytes((HERE/"bake_wave.gd").read_bytes())
        data = {"parts": original, "targets": targets, "marks":{k:v.round(7).tolist() for k,v in samples.items()}}
        (folder/"wave.json").write_text(json.dumps(data, separators=(",",":")))
        oren.images(folder)
        output = oren.GAME/"assets/narrative_props/prologue/oren_waves_from_the_wagon.res"
        subprocess.run(["godot", "--headless","--audio-driver","Dummy","--path",str(folder),
                        "--script","res://cook.gd","--",str(output)],check=True)
    oren.finish_portraits()


if __name__ == "__main__":
    main()
