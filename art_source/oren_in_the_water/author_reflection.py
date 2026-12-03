"""Make the chapter-eight water impression at the Wychwood crossing.

Run with the Mint art Python. Repose Oren's original child anatomy and fringe,
then project only the head, working hand and a shawl into broken water light.
The exported plate is top-up, straight-alpha sRGB. Its coverage has no backplate.
"""
from pathlib import Path
import math
import sys

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/oren_porch"))
import author_porch as porch

V = np.asarray
UP, SIDE, FRONT = porch.UP, porch.SIDE, porch.FRONT
SOURCE = porch.SOURCE / "runtime/Universal_Male_FullBody_1K.gltf"
OUTPUT = porch.GAME / "assets/landscape/oren_at_the_crossing.png"
SIZE = 384
SAMPLES = 2
PIXELS = SIZE * SAMPLES


def smooth(low, high, v):
    t = np.clip((v - low) / (high - low), 0., 1.)
    return t * t * (3. - 2. * t)


class WorkPose(porch.Pose):
    def __init__(self, donor):
        self.base = porch.Bind(donor)
        self.p = self.base.pivots
        self.r, self.at = {}, {}
        self.at["pelvis"] = V([0., .739, -.008])
        self.r["pelvis"] = np.eye(3)
        # Rotations are absolute. He bends at the back as well as the nape;
        # the eyes travel down the near side of the shawl towards his fingers.
        for bone, yaw, lean, tilt in [
            ("spine_01", -.03, .09, .008), ("spine_02", -.04, .18, -.024),
            ("spine_03", -.03, .29, -.031), ("neck_01", -.05, .49, -.060),
            ("Head", -.12, .80, -.094)
        ]:
            self.orient(bone, porch.turn(UP, yaw) @ porch.turn(SIDE, lean) @ porch.turn(FRONT, tilt))

        eyes = donor.parts["Eyes"]
        self.eye = np.median(self.skin(eyes, porch.young(eyes["POSITION"])), axis=0)
        self.work = self.eye + self.rotation("Head") @ FRONT * .105 + V([-.020, -.107, -.013])
        skin = donor.parts["SuperHero_Male"]
        self.pads = {}
        for finger in porch.DIGITS:
            key = finger + "_03_r"
            weight = ((skin["JOINTS_0"] == skin["skin"].index(key)) * skin["WEIGHTS_0"]).sum(1)
            vertices = porch.young(skin["POSITION"][weight > .51])
            aim = porch.unit(self.p[finger + "_04_leaf_r"] - self.p[key])
            length = (vertices - self.p[key]) @ aim
            self.pads[finger] = vertices[length >= np.quantile(length, .85)].mean(0)
        # The back of the working hand is towards the side light. The fingers
        # turn inward and bunch a little wool. There is nothing in his grasp
        # that would identify a particular piece of work.
        palm = porch.transfer(-SIDE, UP, [.66, .65, .32], [-.65, .28, .83])
        pinch = .5 * (self.pads["thumb"] + self.pads["index"])
        wrist = self.work - porch.SCALE * palm @ (pinch - self.p["hand_r"])
        self.limb("upperarm", "lowerarm", "hand", "r", wrist, [-.81, -.81, -.23])
        self.orient("hand_r", palm)
        for name, bends in zip(porch.DIGITS, [
            (.13, .13, .09), (.15, .26, .14), (.36, .49, .31),
            (.43, .59, .36), (.51, .69, .38)
        ]):
            for j, angle in enumerate(bends, 1):
                joint = f"{name}_0{j}_r"
                self.orient(joint, self.rotation(self.base.parent[joint]) @ porch.turn(FRONT, angle))
        self.reach("index", self.work + V([.004, .003, .001]))
        self.reach("thumb", self.work + V([-.003, -.0006, .002]))

    def dressed(self, bone, points):
        return self.place(bone, porch.young(points))


def shawl(fig, pose):
    # The broad fold leaves the working fingers outside the hem. All folds
    # run out from the pinch or a shoulder instead of making a separate mound.
    left = pose.origin("upperarm_l")
    right = pose.origin("upperarm_r")
    nape = pose.origin("neck_01") + V([0., -.009, -.026])
    pinch = pose.work + V([0., -.001, -.006])
    wrist = pose.origin("hand_r")
    edge = np.linspace(0., 1., 54)
    for start, side in ((left, 1.), (right, -1.)):
        rows = []
        for t in np.linspace(0., 1., 32):
            line = []
            for u in edge:
                crest = (1.-u)**2*nape + 2.*(1.-u)*u*(start+V([.06*side,.014,.001])) + u*u*pinch
                extent = .115 + .19*math.sin(math.pi*(u*.71+.10))
                pleat = (.0025+.007*(1.-u)) * math.sin(29*u+4.6*t+2.*math.sin(8*u-t))
                fold = .015*math.sin(11.*u+.56+1.4*t) * math.sin(math.pi*u)
                p = crest + V([side*(.041*t+.045*math.sin(math.pi*t))*math.sin(math.pi*u),
                               -t*extent + fold*t,
                               (.042 + pleat)*math.sin(math.pi*t)*math.sin(math.pi*u)
                               + pleat*(.51+.49*t) - .028*t])
                line.append(p)
            rows.append(line)
        fig.rings("Shawl", rows if side<0 else rows[::-1], 3)
    # A narrow broken ridge catches light under the bent wrist. The cloth
    # continues over the forearm, hiding skin behind the actual working hand.
    start = pose.origin("lowerarm_r")
    along = porch.unit(wrist - start)
    across = porch.unit(np.cross(along, FRONT))
    out = porch.unit(np.cross(along, across))
    rows = []
    for t in np.linspace(0., 1., 21):
        c = (1.-t)*start+t*wrist - .009*along*t
        ring = []
        for angle in np.linspace(0., math.tau, 38):
            depth = 1. + .063*math.cos(6.*angle+4.1*t) + .033*math.cos(10.*angle-t)
            ring.append(c + depth*((.038-.014*t)*math.cos(angle)*across +
                                    (.040-.016*t)*math.sin(angle)*out))
        rows.append(ring)
    fig.rings("Shawl", rows, 3)


def surfaces(donor, pose):
    fig = porch.Figure()
    part = donor.parts["SuperHero_Male"]
    raw = part["POSITION"]
    final = pose.skin(part, porch.young(raw))
    head = (abs(raw[:,0]) < .14) & (raw[:,1] > 1.553)
    hand = raw[:,0] < -.685
    for name, selected in (("Face", head), ("Knuckles", hand)):
        tris = part["tri"][np.all(selected[part["tri"]], axis=1)]
        fig.add(name, final, tris, part["TEXCOORD_0"])
    native = porch.SkinSurface(part, final)
    porch.hair(fig, pose, native)
    for key, name in (("Eyebrows","Brows"), ("Eyes","Eyes")):
        e = donor.parts[key]
        fig.add(name, pose.skin(e,porch.young(e["POSITION"])), e["tri"], e["TEXCOORD_0"])
    shawl(fig, pose)
    return fig


def project(fig, pose):
    # The unobtrusive three-quarter view exposes his thumb, fringe and nose
    # against water. Nothing is projected from below the upper shawl.
    toward = porch.unit(V([-.66, .22, .75]))
    horizontal = porch.unit(np.cross(UP, toward))
    vertical = porch.unit(np.cross(toward, horizontal))
    center = .59*pose.eye + .41*pose.work + V([0,-.012,0])
    scale = PIXELS/.47
    light = porch.unit(-horizontal*.69 + vertical*.61 + toward*.28)
    buffer = np.zeros((PIXELS, PIXELS, 4), dtype=np.float32)
    depth = np.full((PIXELS,PIXELS), -np.inf, dtype=np.float32)
    material = {
        # colour, shadow coverage, extra coverage in side light
        "Face": ([116,130,122], .32,.57),
        "Knuckles": ([130,139,123], .46,.49),
        "Shawl": ([91,85,65], .21,.45),
        "ChestnutHair": ([77,84,69], .40,.49),
        "CopperHair": ([103,104,77], .47,.44),
        "Brows": ([55,65,60], .38,.43),
        "Eyes": ([60,72,66], .25,.32)
    }
    for name, mesh in fig.surfaces.items():
        pos = V(mesh["p"],float).reshape(-1,3)
        normals = V(mesh["n"],float).reshape(-1,3)
        uv = V(mesh["uv"],float).reshape(-1,2)
        tri = V(mesh["i"],int).reshape(-1,3)
        screen = np.column_stack((PIXELS*.5 + (pos-center)@horizontal*scale,
                                  PIXELS*.48 - (pos-center)@vertical*scale))
        z = (pos-center) @ toward
        if name=="Shawl":
            normals = np.where(((normals @ toward) < 0.)[:,None], -normals, normals)
        diffuse = np.clip(normals @ light,0.,1.)
        glint = np.maximum(0.,normals @ porch.unit(light+toward))**13
        base, low, lit = material[name]
        value = .49 + .58*diffuse + (.24 if name!="Shawl" else .08)*glint
        if name=="Shawl":
            value *= .95+.05*np.cos(22.*uv[:,0]+15.*uv[:,1])
        alpha = low + lit*diffuse
        color = np.column_stack((value[:,None]*V(base),alpha))
        for ids in tri:
            p = screen[ids]
            low_xy = np.maximum(0, np.floor(p.min(0)).astype(int))
            high_xy = np.minimum(PIXELS, np.ceil(p.max(0)).astype(int))
            x0,y0 = low_xy
            x1,y1 = high_xy
            if x1<=x0 or y1<=y0:
                continue
            a,b,c = p
            u,v = b-a,c-a
            det = u[0]*v[1]-u[1]*v[0]
            if abs(det)<.0001:
                continue
            yy,xx = np.ogrid[y0:y1,x0:x1]
            dx,dy = xx+.5-a[0],yy+.5-a[1]
            w1 = (dx*v[1]-dy*v[0])/det
            w2 = (u[0]*dy-u[1]*dx)/det
            w0 = 1.-w1-w2
            mask = (w0>=0)&(w1>=0)&(w2>=0)
            d = w0*z[ids[0]]+w1*z[ids[1]]+w2*z[ids[2]]
            previous = depth[y0:y1,x0:x1]
            mask &= d>previous
            if not mask.any():
                continue
            previous[mask] = d[mask]
            weights = np.stack((w0[mask], w1[mask], w2[mask]),axis=1)
            buffer[y0:y1,x0:x1][mask] = weights @ color[ids]
    return buffer


def water(buf):
    rng = np.random.default_rng(1964)
    y,x = np.mgrid[0:PIXELS,0:PIXELS] / SAMPLES
    # Longer banks of open water alternate with fine ripples. The boy's
    # contour is displaced with the glints, so a solid silhouette can't remain
    # visible behind them if the game composites the plate over bright water.
    def field(w,h):
        a = rng.integers(0,256,(h,w),dtype=np.uint8)
        return np.asarray(Image.fromarray(a).resize((PIXELS,PIXELS), Image.Resampling.BICUBIC),float)/255.
    broad, grain = field(8,14),field(5,98)
    crest = y + 2.12*np.sin(x*.033+y*.012) + 3.6*broad + .78*np.sin(x*.087-y*.041)
    drift = 1.3*np.sin(.44*crest)+1.9*np.sin(.19*crest+1.3)+2.5*(grain-.5)
    j = np.clip(np.rint(SAMPLES*(x+drift)).astype(int),0,PIXELS-1)
    i = np.clip(np.rint(SAMPLES*(y+.65*np.sin(.17*crest))).astype(int),0,PIXELS-1)
    scene = buf[i,j]
    fine = smooth(-.88, -.03, np.sin(.49*crest+.83*np.cos(.14*crest)) + .42*(grain-.56))
    openings = smooth(.16,.68, .55*broad + .45*grain)
    wide = smooth(-1.04,-.10,np.sin(.139*crest)+.83*(broad-.37))
    strength = (.20+.80*fine)*(.43+.57*wide)*(.23+.77*openings)
    unit_x,unit_y = x/SIZE,y/SIZE
    banks = smooth(.035,.19,unit_x)*smooth(.018,.18,1.-unit_x)
    banks *= smooth(.014,.096,unit_y)*smooth(.060,.30,1.-unit_y)
    # Keep the bottom as stray diagonal traces of wool. No level bust crop.
    drift_edge = .91+.045*np.sin(.017*x+.6)+.075*(broad-.5)
    banks *= smooth(-.010,.19,drift_edge-unit_y)
    a = np.clip(scene[:,:,3]*strength*banks,0.,1.)
    diffuse = np.clip(.90+.13*broad+.055*np.sin(.50*crest),0.,1.14)
    tone = np.clip(scene[:,:,:3]*diffuse[:,:,None],0.,255.)
    # Downsample premultiplied to preserve smooth near-transparent edges.
    channels = [tone[:,:,i]*a for i in range(3)] + [255*a]
    small = []
    for channel in channels:
        raw = Image.fromarray(np.rint(channel).clip(0,255).astype(np.uint8))
        soft = raw.filter(ImageFilter.GaussianBlur(.74*SAMPLES))
        raw = Image.blend(raw, soft, .34)
        small.append(np.asarray(raw.resize((SIZE,SIZE),Image.Resampling.LANCZOS),float))
    a = small[-1]
    straight = np.stack([np.divide(ch*255,a,out=np.zeros_like(a),where=a>=3) for ch in small[:3]]+[a],axis=2)
    straight[a<3] = 0.
    return Image.fromarray(np.uint8(np.clip(np.rint(straight),0,255)),"RGBA")


def main():
    donor = porch.Source(SOURCE)
    pose = WorkPose(donor)
    plate = water(project(surfaces(donor,pose),pose))
    OUTPUT.parent.mkdir(parents=True,exist_ok=True)
    plate.save(OUTPUT,optimize=True)
    print(f"Authored {SIZE} × {SIZE} RGBA at {OUTPUT}")


if __name__=="__main__":
    main()
