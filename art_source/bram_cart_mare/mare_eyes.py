"""Paint the bay mare's two native eyes and fit blinkable lids to their rims."""

import numpy as np
from PIL import Image


def unit(vector):
    return vector / np.maximum(np.linalg.norm(vector, axis=-1, keepdims=True), 1.e-12)


class Eye:
    def __init__(self, triangles, side):
        points = np.unique(triangles.reshape(-1, 3), axis=0)
        self.origin = points.mean(axis=0)
        self.out = np.linalg.svd(points-self.origin, full_matrices=False)[2][-1]
        if self.out[0]*side < 0:
            self.out *= -1
        self.up = unit(np.array([0., 1., 0.]) - self.out[1]*self.out)
        self.along = unit(np.cross(self.out, self.up))
        if self.along[2] < 0:
            self.along *= -1
        self.triangles = triangles
        self.flat = self.project(triangles)
        self.low = self.flat.min(axis=(0,1))
        self.high = self.flat.max(axis=(0,1))
        self.depths = (triangles-self.origin) @ self.out

    def project(self, points):
        return np.stack(((points-self.origin)@self.along, (points-self.origin)@self.up), axis=-1)

    def uv(self, points):
        result = (self.project(points) - self.low)/(self.high-self.low)
        result[..., 1] = 1. - result[..., 1]
        return result

    def borders(self, u):
        left = self.flat
        right = np.roll(self.flat, -1, axis=1)
        width = right[:,:,0] - left[:,:,0]
        crosses = ((left[:,:,0]-u)*(right[:,:,0]-u) <= 0.) & (np.abs(width)>1.e-9)
        a, b = left[crosses], right[crosses]
        v = a[:,1] + (u-a[:,0]) * (b[:,1]-a[:,1]) / (b[:,0]-a[:,0])
        return v.min(), v.max()

    def surface(self, u, v):
        a, b, c = self.flat.transpose(1,0,2)
        x, y = b-a, c-a
        q = np.array([u,v]) - a
        det = x[:,0]*y[:,1]-x[:,1]*y[:,0]
        good = np.abs(det)>1.e-12
        d = np.where(good, det, 1.)
        wb = (q[:,0]*y[:,1]-q[:,1]*y[:,0])/d
        wc = (x[:,0]*q[:,1]-x[:,1]*q[:,0])/d
        weights = np.stack([1.-wb-wc, wb, wc], axis=1)
        inside = good & (weights.min(axis=1)>-1.e-5)
        if not np.any(inside):
            raise ValueError("Mare lid missed its original eye surface")
        depth = np.max((self.depths[inside]*weights[inside]).sum(axis=1))
        return self.origin + u*self.along + v*self.up + depth*self.out


def iris_texture(folder):
    y, x = np.mgrid[:128, :192]
    horizontal = (x+0.5)/192. - .51
    vertical = (y+0.5)/128. - .49
    radius = np.hypot(horizontal/.46, vertical/.62)
    angle = np.arctan2(vertical/.62, horizontal/.46)
    def soft(edge, width, field):
        t = np.clip((field-edge)/width, 0., 1.)
        return t*t*(3.-2.*t)
    # A horse's pupil is a broad, softly squared horizontal slot. A slight
    # scallop on the upper margin breaks the straight line in close-up.
    scallop = .039*np.exp(-((horizontal+.006)/.095)**2) * (1.+.27*np.cos(84.*horizontal))
    pupil = ((np.abs(horizontal)/.27)**3.3 + (np.abs(vertical-scallop)/.123)**3.3)**(1./3.3)
    radial = .50+.50*np.cos(47.*angle + 3.*np.sin(19.*angle) + 1.8*radius)
    fibers = .50+.50*np.cos(103.*angle - 2.7*radius)
    amber = np.exp(-((radius-.60)/.28)**2) * (.52+.30*radial+.18*fibers)
    color = np.array([42.,32.,25.]) + amber[...,None]*[54.,34.,13.]
    limbus = soft(.81,.20,radius)
    color = color*(1.-limbus[...,None]) + np.array([29.,26.,23.])*limbus[...,None]
    corner = soft(1.02,.12,radius)*.74
    color = color*(1.-corner[...,None]) + np.array([77.,64.,54.])*corner[...,None]
    pupil_edge = soft(.93,.11,pupil)[...,None]
    color = color*pupil_edge + np.array([18.,18.,17.])*(1.-pupil_edge)
    Image.fromarray(np.uint8(np.clip(color,0.,255.))).save(folder/"mare_iris.png")


def normals(points, triangles):
    result = np.zeros_like(points)
    a, b, c = points[triangles].transpose(1,0,2)
    outward = np.cross(c-a,b-a)  # Clockwise front faces in Godot.
    for corner in range(3):
        np.add.at(result,triangles[:,corner],outward)
    return unit(result)


def fit_eyes(horse, coat, parts, folder):
    iris_texture(folder)
    raw = np.concatenate([p for name,p,_,_ in coat if name in ("Eye_Black","Eye_White")])
    all_points, all_left, all_right, colors, faces = [], [], [], [], []
    for side in (1,-1):
        eye = Eye(raw[side*raw[:,:,0].mean(axis=1)>0.], side)
        for name in ("Eye_Black","Eye_White"):
            part = parts[name]
            points = np.reshape(part["p"],(-1,3))
            uv = np.reshape(np.array(part["uv"]),(-1,2))
            select = points[:,0]*side>0.
            uv[select] = eye.uv(points[select])
            part["uv"] = uv.round(6).ravel().tolist()
        for upper in (True, False):
            start = len(all_points)
            for i in range(35):
                s = .0002 + .9996*i/34.
                u = (1.-s)*eye.low[0] + s*eye.high[0]
                lower, higher = eye.borders(u)
                height = higher-lower
                full = np.sin(np.pi*s)**.50
                border = higher if upper else lower
                # Both lids meet at one seam. The upper lid travels over
                # most of the cornea and the lower lid rises a little.
                open_edge = higher-.065*height if upper else lower+.055*height
                seam = lower + height*(.245+.012*np.cos(2.*np.pi*s))
                for j, depth in enumerate((0., .24, .63, .90, 1.)):
                    retracted = border + (open_edge-border)*depth
                    closed = border + (seam-border)*depth
                    # The leading margin stays on the outer side of the eye
                    # across the entire sweep, including its convex centre.
                    offset = .00075 + full*(.0016*np.sin(np.pi*depth) + .00075*depth)
                    p = eye.surface(u,retracted) + offset*eye.out
                    q = eye.surface(u,closed) + (offset+.00075*full*depth)*eye.out
                    # Sink the fixed outer root into the actual surrounding
                    # coat and shade down to a thin dark edge against the eye.
                    allowance = (.0025 if upper else .0017)*full*(1.-depth)
                    p += eye.up * allowance * (1. if upper else -1.)
                    q += eye.up * allowance * (1. if upper else -1.)
                    all_points.append(p)
                    all_left.append(q if side==1 else p)
                    all_right.append(q if side==-1 else p)
                    tint = np.array([91.,63.,45.]) if upper else np.array([84.,62.,49.])
                    edge = (.06, .11, .23, .49, .66)[j]
                    colors.append(((1.-edge)*tint + edge*np.array([28.,25.,24.]))/255.)
                    if i==0 or j==0: continue
                    c = start+5*i+j
                    triangles = [[c-6,c-5,c], [c-6,c,c-1]]
                    for tri in triangles:
                        a,b,d = (all_points[k] for k in tri)
                        if np.dot(np.cross(d-a,b-a),eye.out) < 0:
                            tri.reverse()
                        faces.append(tri)
    pts, left, right = map(np.asarray,(all_points,all_left,all_right))
    tri = np.asarray(faces)
    n = normals(pts,tri)
    ids = np.zeros((len(pts),4),dtype=int)
    ids[:,0] = horse.names.index("Head")
    weights = np.zeros_like(ids,dtype=float)
    weights[:,0] = 1.
    attributes = {"p":pts,"n":n,"j":ids,"w":weights,"color":colors,"i":tri,
                  "dl":left-pts,"nl":normals(left,tri)-n,"dr":right-pts,"nr":normals(right,tri)-n}
    return {key:np.asarray(value).round(6).ravel().tolist() for key,value in attributes.items()}
