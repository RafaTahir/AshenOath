"""Fit the summer grain-boat volunteer's split, coarse beard to the retained C06.

Chapter 18 puts black mud in the beard after the man has been under the hull.
The mud is a separate optional surface. No skin or hair textures are copied.
Run this file using the repository's art Python and Godot tool paths.
"""
import json
import math
import subprocess
import sys
import tempfile
from functools import lru_cache
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl

LIMIT = 1.49
Y = np.array([0., 1., 0.])
RNG = np.random.default_rng(180441)


def unit(v):
    return v / max(np.linalg.norm(v), 1e-10)


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


class Face:
    def __init__(self):
        _, doc, raw = gl._read(GAME / "assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb")
        node = next(n for n in doc["nodes"] if n["name"] == "C06_MotionFittedAssembly")
        self.names = [doc["nodes"][i]["name"] for i in doc["skins"][node["skin"]]["joints"]]
        coords, bones, weights = [], [], []
        for pr in doc["meshes"][node["mesh"]]["primitives"]:
            mat = doc["materials"][pr["material"]]["name"]
            if not mat.endswith(("PrivateAnatomyAtlas", "AuthoredClothesAtlas")):
                continue
            def attr(key):
                return np.asarray(gl._accessor(doc, raw, pr["attributes"][key]))
            pos = attr("POSITION")
            tri = np.array(gl._accessor(doc,raw,pr["indices"])).reshape(-1,3)
            q = pos[tri]
            take = (q[:,:,1].min(1) < 1.68) & (q[:,:,1].max(1) > 1.565)
            if mat.endswith("AuthoredClothesAtlas"):
                # Original little beard tile only. Exclude crown, shirt and neck trim.
                uv = attr("TEXCOORD_0")[tri].mean(1)
                take &= (uv[:,0]>.25) & (uv[:,0]<.5) & (uv[:,1]<.5)
            idx = tri[take]
            coords.extend(pos[idx]); bones.extend(attr("JOINTS_0")[idx]); weights.extend(attr("WEIGHTS_0")[idx])
        self.tri = np.asarray(coords)
        self.bones = np.asarray(bones, dtype=int)
        self.weights = np.asarray(weights)
        self.lo = self.tri[:,:,1].min(1)
        self.hi = self.tri[:,:,1].max(1)

    def hit(self, angle, y):
        radial = np.array([math.sin(angle),0.,math.cos(angle)])
        side = np.array([radial[2],0.,-radial[0]])
        axis = np.array([0., y, -.020])
        ids = np.where((self.lo<=y) & (self.hi>=y))[0]
        q = self.tri[ids]-axis
        ab, ac = q[:,1]-q[:,0], q[:,2]-q[:,0]
        det = (ab@side)*ac[:,1]-(ac@side)*ab[:,1]
        valid = np.abs(det)>1e-10
        det[~valid] = 1.
        x, h = -q[:,0]@side, -q[:,0,1]
        u, v = (x*ac[:,1]-h*(ac@side))/det, ((ab@side)*h-x*ab[:,1])/det
        dist = (q[:,0]+u[:,None]*ab+v[:,None]*ac)@radial
        valid &= (u>=-1e-7)&(v>=-1e-7)&(u+v<=1.0000001)&(dist>.017)
        if not valid.any():
            raise ValueError(f"Missing jaw contact at {angle:.3f}, {y:.4f}")
        i = int(np.argmax(np.where(valid,dist,-np.inf)))
        tri = ids[i]
        wt = np.array([1-u[i]-v[i],u[i],v[i]])[:,None]*self.weights[tri]
        merged = np.bincount(self.bones[tri].ravel(), weights=wt.ravel(), minlength=len(self.names))
        keys = np.argsort(merged)[::-1][:4]
        ww = np.maximum(merged[keys],0.)
        return axis+radial*dist[i], keys, ww/ww.sum()


class Surface:
    def __init__(self):
        self.verts, self.normals, self.colours = [], [], []
        self.bones, self.weights, self.indices = [], [], []

    def vertex(self, p, n, rgb, sample):
        i = len(self.verts)
        self.verts.append(p); self.normals.append(unit(n)); self.colours.append(np.clip(rgb,0.,1.))
        self.bones.append(sample[1]); self.weights.append(sample[2])
        return i

    def face(self, a, b, c):
        n = np.cross(self.verts[b]-self.verts[a], self.verts[c]-self.verts[a])
        if n@self.normals[a] > 0:
            b,c = c,b
        self.indices.extend([a,b,c])

    def pack(self):
        return {k:np.round(np.asarray(v),7).tolist() for k,v in vars(self).items()}


def cut(face):
    @lru_cache(maxsize=18000)
    def sheet(a,t):
        s = abs(a)
        top = 1.612 + .027*smooth(.22,.98,s) + .028*smooth(.87,1.48,s)
        floor = 1.586 + .011*smooth(.12,1.15,s) + .026*smooth(1.,1.47,s)
        # The last two rows turn under the hanging locks and meet the true jaw.
        fall = min(t,1.)
        back = smooth(1.,1.32,t)
        y = top+(floor-top)*fall + back*.0035
        root, bones, weights = face.hit(a, y)
        side = np.array([math.sin(a),0.,math.cos(a)])
        edge = (.30+.70*smooth(0.,.13, LIMIT-s))
        cheek = smooth(1.48,.38,s)
        cleft = .007*math.exp(-((a-.070)/.155)**2)
        fringe = .0022*math.sin(a*19.+.5)+.0018*math.cos(a*9.-.4)
        length = .007+.037*cheek-cleft+fringe
        drift = .002*math.sin(15.*a+t*2.)*smooth(0.,.4,fall)
        thick = (.0008+.010*fall+.004*math.sin(fall*math.pi)+drift)*(1.-back)*edge
        p = root + side*thick - Y*length*(fall**1.28)*(1.-back)*edge
        p[0] += .0028*math.sin(a*4.-.5)*fall*(1.-back)*edge
        return p, bones, weights

    def basis(a,t):
        da = sheet(a+.00015,t)[0]-sheet(a-.00015,t)[0]
        dt = sheet(a,t+.00015)[0]-sheet(a,max(0.,t-.00015))[0]
        return unit(da), unit(np.cross(dt,da))

    coat, mud = Surface(), Surface()
    root_colour = np.array([.168,.148,.121])
    salt = np.array([.56,.533,.464])
    # A solid shaded undercoat, curled below the jaw. Taper into both sideburns.
    grid = []
    for a in np.linspace(-LIMIT,LIMIT,70):
        line = []
        for t in [0.,.10,.23,.37,.52,.68,.82,.92,1.,1.14,1.32]:
            sample = sheet(a,t)
            _, n = basis(a,min(t,1.319))
            v = .10+.105*math.cos(a*21.-t*1.8)+.17*math.exp(-((a+.65)/.55)**2)*t
            line.append(coat.vertex(sample[0], n, root_colour+max(.01,v)*(salt-root_colour), sample))
        grid.append(line)
    for l,r in zip(grid,grid[1:]):
        for i in range(len(l)-1):
            coat.face(l[i],r[i],l[i+1]); coat.face(r[i],r[i+1],l[i+1])

    def lock(a,t,end_t,sweep,width,pigment):
        # Wide at the lay, then forked into broken little wisps at the tip.
        strips=[]
        for f,width_factor,stand in ((0.,.32,.00050),(.29,1.,.00110),(.65,.84,.00180),(1.,.11,.00120)):
            aa = a+sweep*f+.007*math.sin(f*3.9+a*29.)
            tt = t+(end_t-t)*f
            sample=sheet(aa,tt)
            tangent,n=basis(aa,tt)
            row=[]
            for k in [-1,0,1]:
                p=sample[0]+tangent*k*width*width_factor+n*(stand if k else stand+.00105*width_factor)
                colour=pigment*(.70 if k==-1 else (.89 if k==1 else 1.))
                row.append(coat.vertex(p,n+tangent*k*.42,colour,sample))
            strips.append(row)
        for arow,brow in zip(strips,strips[1:]):
            for i in (0,1):
                coat.face(arow[i],brow[i],arow[i+1]); coat.face(arow[i+1],brow[i],brow[i+1])

    for row,(t,end) in enumerate(((.02,.44),(.24,.70),(.48,.92),(.73,1.0))):
        for c in range(58):
            a = -1.45+(c+RNG.uniform(.08,.92))*2.9/58
            start = max(0.,t+RNG.uniform(-.042,.039))
            stop = min(1.032,end+RNG.uniform(-.058,.044))
            mix = RNG.uniform(.05,.44)
            if RNG.random()<.21+.32*math.exp(-((a+.7)/.5)**2):
                mix=RNG.uniform(.56,.93)
            pigment = root_colour + mix*(salt-root_colour)
            lock(a,start,stop,-.043*math.sin(a*1.30)+RNG.uniform(-.035,.028),RNG.uniform(.0012,.0030),pigment)

    # Wet silt from under the hull sits on a handful of coalesced tips on one
    # cheek, not an all-over dirt mask. Each irregular patch conforms to the cut.
    for i in range(27):
        a,t = RNG.uniform(-.91,.03),RNG.uniform(.55,.96)
        sample=sheet(a,t)
        ax,n=basis(a,t)
        down=unit(np.cross(ax,n))
        centre=sample[0]+n*.0032
        w,h = RNG.uniform(.001,.0036),RNG.uniform(.0018,.0052)
        col=np.array([.091,.086,.065])*RNG.uniform(.78,1.27)
        top=mud.vertex(centre+n*.0008,n,col*1.18,sample)
        ring=[]
        for k in range(8):
            q=k*math.tau/8.
            scale=RNG.uniform(.70,1.15)
            ring.append(mud.vertex(centre+(ax*math.cos(q)*w+down*math.sin(q)*h)*scale,n, col,sample))
        for k in range(8): mud.face(top,ring[k-1],ring[k])
    return coat.pack(),mud.pack()


if __name__ == "__main__":
    donor=Face()
    beard,silt=cut(donor)
    with tempfile.TemporaryDirectory() as tmp:
        manifest=Path(tmp)/"grain_hand.json"
        manifest.write_text(json.dumps({"bones":donor.names,"beard":beard,"silt":silt},separators=(",",":")))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_beard.gd"),"--",str(manifest)],check=True)
