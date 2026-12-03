"""Fit Kael's worn road sheath to the right quarter of his original travelling coat."""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "art_source/kael_travel_cloak"))
from author_cloak import Coat, GAME, unit


def pigment(value):
    return np.array([int(value[i:i+2], 16) for i in (0, 2, 4)]) / 255.


class Painting:
    def __init__(self):
        self.vertices, self.color, self.tris = [], [], []

    def point(self, point, color):
        self.vertices.append(np.asarray(point))
        self.color.append(np.clip(color,0.,1.))
        return len(self.vertices)-1

    def face(self, a, b, c, outward):
        p, q, r = (self.vertices[i] for i in (a,b,c))
        if np.dot(np.cross(q-p,r-p), outward)>0: b,c=c,b
        self.tris.append((a,b,c))

    def export(self):
        p = np.asarray(self.vertices)
        tri = np.asarray(self.tris)
        a,b,c = p[tri].transpose(1,0,2)
        n = np.zeros_like(p)
        for corner in range(3):
            np.add.at(n, tri[:,corner], np.cross(c-a,b-a))
        def flat(a): return np.round(a,6).ravel().tolist()
        return {"p":flat(p),"n":flat(unit(n)),"colors":flat(self.color),"i":tri.ravel().tolist()}

    def profile(self, sections, color_at, flatten, sides=32):
        rings = []
        for x,y,z,wide,deep in sections:
            row = []
            for i in range(sides):
                a = math.tau*i/sides
                c,s = math.cos(a),math.sin(a)
                uv = np.sign([c,s])*np.abs([c,s])**flatten
                row.append(self.point([x,y+wide*uv[0],z+deep*uv[1]],color_at(x,a)))
            rings.append(row)
        for i,row in enumerate(rings):
            for j in range(sides):
                k = (j+1)%sides
                if i:
                    prev = rings[i-1]
                    normal = self.vertices[row[j]]-np.array(sections[i][:3])
                    self.face(prev[j],prev[k],row[j],normal)
                    self.face(row[j],prev[k],row[k],normal)
                if i in (0,len(rings)-1) and 0 < j < sides-1:
                    self.face(row[0],row[j],row[k],[-1 if i==0 else 1,0,0])

    def mark(self, path, width, shade, sides=6):
        path = np.asarray(path)
        rings = []
        for i,p in enumerate(path):
            tangent = unit(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            a = unit(np.cross(tangent, [0,0,1] if abs(tangent[2])<.9 else [0,1,0]))
            b = np.cross(tangent,a)
            ring=[]
            for angle in np.arange(sides)*math.tau/sides:
                ring.append(self.point(p+width*(math.cos(angle)*a+math.sin(angle)*b),shade))
            if rings:
                for j in range(sides):
                    k = (j+1)%sides
                    n = self.vertices[ring[j]]-p
                    self.face(rings[-1][j],rings[-1][k],ring[j],n)
                    self.face(ring[j],rings[-1][k],ring[k],n)
            rings.append(ring)


def wood(mesh):
    x = np.array([-.006,-.002,.009,.031,.058,.084,.097,.104])
    widths = np.array([.011,.015,.016,.0145,.014,.015,.014,.008])
    depths = np.array([.0055,.0085,.0091,.0095,.0096,.0092,.008,.0055])
    def grain(t,a):
        silk = .5+.5*math.cos(13*a+14*t+1.25*math.sin(3*a-9*t))
        palm = math.sin(min(max(t/.112,0.),1.)*math.pi)
        return pigment("6b4c36")*(.88+.13*silk+.09*palm)
    sections=[]
    for t in np.unique(np.r_[x,np.linspace(x[0],x[-1],21)]):
        sections.append([t,-.0022*math.sin(math.pi*max(t,0)/.104),0.,
                         np.interp(t,x,widths),np.interp(t,x,depths)])
    mesh.profile(sections,grain,.66)
    for place,offset in [(.023,0.),(.081,.0009)]:
        for side in (1,-1):
            # One dull head sits a little proud; its darker seat shows on the lower edge.
            depth = np.interp(place,x,depths)
            mid = np.array([place, -.002, side*(depth+.00010)])
            skew = np.array([.00035,offset,0.])
            ring = []
            for radius, rise, shade in [(.0040,0.,"372e26"),(.00325,.00022,"62564a"),(.00255,.00072+offset,"9c9484")]:
                rim = []
                for a in np.arange(14)*math.tau/14:
                    p = mid + skew*rise/.0016 + [radius*math.cos(a),radius*math.sin(a),side*rise]
                    rim.append(mesh.point(p,pigment(shade)))
                if ring:
                    for j in range(14):
                        k = (j+1)%14
                        mesh.face(ring[j],ring[k],rim[j],[0,0,side])
                        mesh.face(rim[j],ring[k],rim[k],[0,0,side])
                ring = rim
            for j in range(1,len(ring)-1): mesh.face(ring[0],ring[j],ring[j+1],[0,0,side])


def carrying_case(mesh):
    x = np.array([-.176,-.17,-.15,-.105,-.054,-.015,-.003,.003])
    w = np.array([.002,.007,.012,.016,.020,.022,.023,.022])
    d = np.array([.003,.006,.007,.0075,.009,.010,.011,.010])
    def hide(t,a):
        edge = abs(math.cos(a))**4
        rubbed = .03*math.cos(26*a+17*t) + .11*edge
        return pigment("554133")*(.95+rubbed)
    mesh.profile([(t,.0028*(t/.176)**2,0.,a,b) for t,a,b in zip(x,w,d)],hide,.72)
    mesh.profile([(-.013,0.,0.,.0225,.0108),(-.011,0.,0.,.0230,.0112),
                  (.001,0.,0.,.0240,.0122),(.003,0.,0.,.0233,.0119)],
                 lambda t,a: pigment("776151")*(1.+.065*math.cos(3*a)),.74)
    for t in np.linspace(-.159,-.021,18):
        side = np.interp(t,x,w)*.846
        z = np.interp(t,x,d)*.76
        mesh.mark([[t-.0018,side,z],[t+.0002,side+.0003,z+.0005],[t+.0018,side+.0007,z]],
                  .00065,pigment("a18c73"))
    # The keeper folds up behind the sheath and comes forward onto its face.
    path = [(-.032,.0096),(-.033,.013),(-.018,.0137),(-.004,.010),
            (.005,.005),(.016,-.003),(.031,-.010),(.034,-.017),
            (.028,-.021),(.003,-.021),(-.030,-.011)]
    edge=[]
    for i,(t,z) in enumerate(path):
        row=[]
        for across in [-.011,-.010,.010,.011]:
            row.append(mesh.point([t,across,z+(.0007 if abs(across)<.011 else -.0004)],
                                  pigment("786251") if abs(across)>.0105 else pigment("614a39")))
        if edge:
            tangent=np.array([t-path[i-1][0],0.,z-path[i-1][1]])
            normal=np.cross(tangent,[0.,1.,0.])
            for j in range(3):
                mesh.face(edge[j],edge[j+1],row[j],normal)
                mesh.face(row[j],edge[j+1],row[j+1],normal)
        edge=row


def main():
    coat=Coat()
    outward=unit(np.array([-.97,0.,.23]))
    anchor,indices,weights=coat.touch(np.array([-.16,1.045,.029]),outward)
    up=unit(np.array([0.,.963,.269]))
    z=unit(outward-up*(outward@up))
    frame=np.stack([up,np.cross(z,up),z])
    body=Painting()
    wood(body)
    grip=body.export()
    carrying_case(body)
    origin=anchor+z*.019-up*.018
    wardrobe=body.export()
    wardrobe["p"]=(np.array(wardrobe["p"]).reshape(-1,3)@frame+origin).round(6).ravel().tolist()
    wardrobe["n"]=(np.array(wardrobe["n"]).reshape(-1,3)@frame).round(6).ravel().tolist()
    data={"worn":wardrobe,"grip":grip,"bones":[coat.names[i] for i in indices],"weights":weights.tolist()}
    with tempfile.TemporaryDirectory(prefix="kaels-belt-") as folder:
        source=Path(folder)/"case.json"
        source.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_case.gd"),"--",str(source)],check=True)


if __name__=="__main__":
    main()
