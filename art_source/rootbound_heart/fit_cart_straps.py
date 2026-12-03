"""Fit the tally-house cart iron to the registered M06 trunk in its mesh space.

Run with the project's NumPy art Python and pass a temporary JSON filename.
bake_cart_straps.gd takes that file and the native M06 heartwood surface.
"""
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np


ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
SOURCE = GAME / "assets_external/design_pack_v1/creatures/M06_Rootbound_Colossus.glb"
TAU = math.tau


class Trunk:
    def __init__(self):
        raw = SOURCE.read_bytes()
        json_length = struct.unpack_from("<I", raw, 12)[0]
        self.doc = json.loads(raw[20:20 + json_length])
        self.binary = raw[28 + json_length:]
        joints = [self.doc["nodes"][i]["name"] for i in self.doc["skins"][0]["joints"]]
        body = joints.index("Body")
        pieces = []
        for primitive in self.doc["meshes"][0]["primitives"]:
            attr = primitive["attributes"]
            points = self.access(attr["POSITION"])
            joints = self.access(attr["JOINTS_0"])
            weights = self.access(attr["WEIGHTS_0"])
            trunk = np.sum(weights * ((joints == body) | (joints == 1)), axis=1)
            tris = self.access(primitive["indices"]).reshape((-1, 3))
            tris = tris[np.mean(trunk[tris], axis=1) > .55]
            tri = points[tris]
            tri = tri[(tri[:, :, 1].max(axis=1) > 2.08) & (tri[:, :, 1].min(axis=1) < 3.01)]
            pieces.append(tri)
        self.tri = np.concatenate(pieces)

    def access(self, index):
        accessor = self.doc["accessors"][index]
        view = self.doc["bufferViews"][accessor["bufferView"]]
        count = {"VEC3": 3, "VEC4": 4, "SCALAR": 1}[accessor["type"]]
        dtype = np.dtype({5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[accessor["componentType"]])
        return np.ndarray((accessor["count"], count), dtype, buffer=self.binary,
                          offset=view.get("byteOffset", 0) + accessor.get("byteOffset", 0),
                          strides=(view.get("byteStride", count * dtype.itemsize), dtype.itemsize))

    def _section(self, theta, y):
        # Intersect the true fitted torso in a horizontal plane. Feet, free
        # arms and the head cannot push the hoop away from the chest.
        tri = self.tri
        local_y = tri[:, :, 1] - y
        tri = tri[(local_y.min(axis=1) <= 0.) & (local_y.max(axis=1) >= 0.)]
        h = tri[:, :, 1] - y
        c, s = math.cos(theta), math.sin(theta)
        lateral = tri[:, :, 0] * c - tri[:, :, 2] * s
        radial = tri[:, :, 0] * s + tri[:, :, 2] * c
        u, v = lateral[:, 1] - lateral[:, 0], lateral[:, 2] - lateral[:, 0]
        a, b = h[:, 1] - h[:, 0], h[:, 2] - h[:, 0]
        det = u * b - v * a
        det[abs(det) < 1e-9] = np.nan
        p = (-lateral[:, 0] * b + v * h[:, 0]) / det
        q = (-u * h[:, 0] + lateral[:, 0] * a) / det
        inside = (p >= -.0001) & (q >= -.0001) & (p + q <= 1.0001)
        radii = radial[:, 0] + p * (radial[:, 1] - radial[:, 0]) + q * (radial[:, 2] - radial[:, 0])
        return float(radii[inside].max()) if inside.any() else None

    def radius(self, theta, y):
        hit = self._section(theta, y)
        if hit is not None and hit > 0.2:
            return hit
        # A strap bridges small gaps between individual bark plates.
        for width in (.026,.055,.095):
            neighbors = [self._section(theta+dt, y+dy) for dt,dy in
                         ((-width,0.),(width,0.),(0.,-width),(0.,width))]
            sides = [r for r in neighbors if r is not None and r > .2]
            if len(sides) >= 2:
                return sum(sides)/len(sides)
        raise ValueError(f"No adjacent chest surface at {theta:.4f}, y {y:.4f}")


def ease(t):
    t = max(0., min(t, 1.))
    return t*t*(3. - 2.*t)


class Iron:
    def __init__(self):
        self.surface = {key: [] for key in ("rest", "loose", "open", "colors", "triangles")}

    def vertex(self, poses, color):
        index = len(self.surface["rest"])
        for key, pos in zip(("rest", "loose", "open"), poses):
            self.surface[key].append([round(float(v), 6) for v in pos])
        self.surface["colors"].append([round(float(v), 4) for v in color])
        return index

    def face(self, a, b, c, outward):
        points = np.array([self.surface["rest"][i] for i in (a, b, c)])
        # Native Godot front faces wind clockwise.
        if np.dot(np.cross(points[1]-points[0], points[2]-points[0]), outward) > 0.:
            b, c = c, b
        self.surface["triangles"].extend([a, b, c])

    def quad(self, a, b, c, d, outward):
        self.face(a, b, c, outward)
        self.face(a, c, d, outward)


class Fitting:
    def __init__(self):
        self.trunk = Trunk()
        self.iron, self.rivets = Iron(), Iron()

    @staticmethod
    def level(theta, lower):
        return (2.40 if lower else 2.74) + (.104 if lower else -.054)*math.sin(theta) + .028*math.cos(2.2*theta + .45)

    def poses(self, p, t, side, lower):
        # Each half remains fast at the flank. The overlapping broken ends
        # curl forward off the heart, never pass through it as they part.
        a = abs(t)
        influence = 1. - ease((a-.06)/1.22)
        hinge = np.array([side*.51, self.level(t, lower), .345])
        poses = [p]
        for amount in ((.16 if side > 0 else .08), (1. if side > 0 else .85)):
            yaw = side * amount * influence * (.87 if lower else 1.02)
            c, s = math.cos(yaw), math.sin(yaw)
            d = p - hinge
            q = hinge + np.array([c*d[0]+s*d[2], d[1], -s*d[0]+c*d[2]])
            q[0] += side*.084*amount*influence
            q[1] += amount*influence*(.073 if side > 0 else -.045)*(.75 if lower else 1.)
            poses.append(q)
        return poses

    def strip(self, start, end, side, lower, breadth, stand, patina):
        steps = max(3, math.ceil(abs(end - start) / .071))
        cross = [(-1, .005), (-.91, .016), (.83,.019), (1.,.011), (1.,-.001), (.89,-.004), (-.93,-.004), (-1.,-.001)]
        rows = []
        for i in range(steps+1):
            t = start + (end-start)*i/steps
            y = self.level(t,lower)
            scale = 1. + .038*math.sin(13.1*t+.51) + .044*math.sin(6.3*t)
            w = breadth * scale
            support = max(self.trunk.radius(t,y+offset*w) for offset in (-1.,0.,1.)) + stand
            row = []
            for k,(across,depth) in enumerate(cross):
                radius = support + depth + .0018*math.sin(t*26.6 + across)
                p = np.array([radius*math.sin(t),y+across*w,radius*math.cos(t)])
                glint = [1.22,1.35,1.07,1.20,.74,.69,.68,.78][k]
                age = .91 + .13*math.sin(19*t+2*across) + .055*math.cos(47*t-across)
                row.append(self.iron.vertex(self.poses(p,t,side,lower), np.array(patina)*age*glint))
            rows.append(row)
        for i in range(steps):
            t=start+(end-start)*(i+.5)/steps
            radial=np.array([math.sin(t),0.,math.cos(t)])
            up = np.array([0.,1.,0.])
            normals=[radial-.72*up, radial, radial+.67*up, up, -radial+.70*up,-radial,-radial-.65*up,-up]
            for k,n in enumerate(normals):
                m=(k+1)%len(cross)
                self.iron.quad(rows[i][k],rows[i+1][k],rows[i+1][m],rows[i][m],n)
        for row,t,sign in [(rows[0],start,-1.),(rows[-1],end,1.)]:
            normal = np.array([math.cos(t),0.,-math.sin(t)])*sign*np.sign(end-start)
            for k in range(1,len(cross)-1):
                self.iron.face(row[0],row[k],row[k+1],normal)

    def head(self, theta, side, lower, yoff, radius, torn=False, empty=False):
        y = self.level(theta,lower)
        radial=np.array([math.sin(theta),0.,math.cos(theta)])
        tangent=np.array([math.cos(theta),0.,-math.sin(theta)])
        up=np.array([0.,1.,0.])
        height = .053 if lower else .062
        support=max(self.trunk.radius(theta,y+o*height) for o in [-1.,0.,1.])
        p=radial*(support+.042)+up*(y+yoff)
        rings=[]
        profile = [(1.,.001),(.90,.008),(.58,.013),(.42,.011)] if empty else [(1.16,.0),(1.12,.007),(.82,.009),(.77,.022),(.38,.03)]
        for k,(r,z) in enumerate(profile):
            row=[]
            for i in range(12):
                v=TAU*i/12.
                rr=radius*r*(1.+.065*math.sin(3*v+.7))
                pos=p+rr*(math.cos(v)*tangent+.88*math.sin(v)*up)+radial*z
                shapes=self.poses(pos,theta,side,lower)
                if torn and k>=2:
                    # The shank draws up against the lip before both ends open.
                    shapes[1]=shapes[1]+radial*.022
                    shapes[2]=shapes[2]+radial*.029
                value=.30+.08*math.cos(2*v+.6)
                if k in (0,1): value*=.71
                if empty and k==3: value*=.40
                row.append(self.rivets.vertex(shapes, np.array([value*1.10,value*.94,value*.76])))
            rings.append(row)
        for k in range(len(rings)-1):
            for i in range(12):
                n=(i+1)%12
                self.rivets.quad(rings[k][i],rings[k][n],rings[k+1][n],rings[k+1][i],radial+math.cos(TAU*i/12)*tangent*.55)
        if not empty:
            for i in range(1,11):
                self.rivets.face(rings[-1][0],rings[-1][i],rings[-1][i+1],radial)

    def make(self):
        # Wide upper cart iron is made from four different lengths; lower
        # brace is a narrower, rising repair pinned into it at each side.
        for side in (-1,1):
            front = -.061 if side==1 else -.037
            self.strip(side*front,side*.93,side,False,.063,.013+(side>0)*.010,(.291,.245,.197))
            self.strip(side*.85,side*2.10,side,False,.052,.011,(.242,.219,.189))
            self.strip(side*2.03,side*math.pi,side,False,.058,.006,(.255,.214,.162))
            self.strip(side*front,side*1.10,side,True,.052,.011+(side>0)*.008,(.294,.244,.180))
            for t in (.89,2.065):
                self.head(side*t,side,False,.0,.022)
            self.head(side*.97,side,True,0.,.022)
            for lower in (False,True):
                self.head(side*.036,side,lower,0.,.025,torn=side==1,empty=side==-1)
        return {"iron":self.iron.surface,"fastenings":self.rivets.surface}


if __name__=="__main__":
    Path(sys.argv[1]).write_text(json.dumps(Fitting().make(), separators=(",",":")))
