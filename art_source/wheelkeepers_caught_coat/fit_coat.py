"""Cut the wheelkeeper's belted coat skirts on the original C06 workman's hips.

Run from the checkout with the art Python and Godot in PATH. The temporary
interchange is in the original native skin's bind space, including landmarks.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

TAU = 2 * math.pi
N = 48
CENTRE = np.array([0., -.037])


def original():
    _, doc, binary = gltf._read(GAME / "assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb")
    mesh = next(node for node in doc["nodes"] if node.get("name") == "C06_MotionFittedAssembly")
    faces = []
    for part in doc["meshes"][mesh["mesh"]]["primitives"]:
        points = np.asarray(gltf._accessor(doc, binary, part["attributes"]["POSITION"]))
        ids = np.asarray(gltf._accessor(doc, binary, part["indices"]), dtype=int).reshape(-1, 3)
        tri = points[ids]
        keep = (tri[:, :, 1].min(1) < 1.075) & (tri[:, :, 1].max(1) > .80)
        faces.extend(tri[keep])
    return np.asarray(faces)


def cross(a, b):
    return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]


def section(tri, y):
    cut = tri[(tri[:, :, 1].min(1) < y) & (tri[:, :, 1].max(1) >= y)]
    lines = []
    for face in cut:
        pts = []
        for a, b in zip(face, np.roll(face, -1, axis=0)):
            if (a[1] < y) != (b[1] < y):
                pt = a + (y-a[1]) / (b[1]-a[1]) * (b-a)
                pts.append(pt[[0, 2]]-CENTRE)
        if len(pts) == 2:
            lines.append(pts)
    seg = np.asarray(lines)
    start, end = seg[:, 0], seg[:, 1]
    edge = end-start
    radii = []
    for i in range(N):
        theta = TAU*i/N
        d = np.array([math.sin(theta), math.cos(theta)])
        denom = cross(d, edge)
        okay = abs(denom) > 1e-7
        r = cross(start[okay], edge[okay])/denom[okay]
        t = cross(start[okay], d)/denom[okay]
        hits = r[(r > .025) & (r < .29) & (t >= 0) & (t <= 1)]
        fallback = 1. / math.sqrt((d[0]/.156)**2+(d[1]/.120)**2)
        radii.append(max(hits) if len(hits) else fallback)
    # A tailored skirt bridges small gaps between overlapping donor panels.
    return np.maximum(radii, (np.roll(radii, 1) + 2*np.asarray(radii) + np.roll(radii, -1))/4)


class Cloth:
    def __init__(self):
        tri = original()
        self.rings = {y:section(tri, y) for y in [.815, .87, .925, .98, 1.015, 1.050]}
        self.surfaces = {}
        self.marks = {}

    def at(self, a, y, ease=0.):
        levels = list(self.rings)
        index = a/TAU*N % N
        j = int(index)
        rs = [ring[j]*(1-index+j)+ring[(j+1)%N]*(index-j) for ring in self.rings.values()]
        r = float(np.interp(y, levels, rs)) + ease
        return [CENTRE[0]+math.sin(a)*r, y, CENTRE[1]+math.cos(a)*r]

    def patch(self, name, rows, shade):
        out = self.surfaces.setdefault(name, dict(p=[], c=[], i=[]))
        n = len(rows[0])
        for j, row in enumerate(rows):
            base = len(out['p'])
            out['p'].extend(row)
            out['c'].extend([shade(j, i) for i in range(n)])
            if j:
                for i in range(n-1):
                    k = base+i
                    out['i'].extend([k-n,k,k-n+1,k-n+1,k,k+1])

    def build(self):
        for panel in range(8):
            angles = [TAU*(panel/8+i/N) for i in range(7)]
            rows = []
            for fraction in [0.,.12,.36,.62,.86,.97,1.]:
                row = []
                for i, a in enumerate(angles):
                    hem = .738+.009*math.sin(3*a+.5)+.005*math.cos(5*a)
                    y = 1.037 + (hem-1.037)*fraction
                    ease = .007 + fraction*(.017+.012*math.sin(a*8+.3)**2) + .020*fraction**3
                    if i in (0,6):
                        ease += .002
                    row.append(self.at(a,y,ease))
                rows.append(row)
            def wool(j,i):
                light = 1.03+.041*math.cos(angles[i]*3.1) - .028*(panel%3)
                dark = [1,1,.98,.94,.83,.66,.62][j]
                selvage = .88 if i in (0,6) else 1.
                return [v*light*dark*selvage for v in [.338,.322,.246]]
            self.patch("WheelkeepersWool",rows,wool)
        # The backward belly of the belt bows clear of the wool where Tor
        # gets his fingers through. Both ends remain sewn down at the hips.
        def belt(a,y,extra=0.):
            angle = math.atan2(math.sin(a-math.pi), math.cos(a-math.pi))
            arch = .032*max(0., math.cos(angle*math.pi/.74))**2 if abs(angle)<.37 else 0.
            return self.at(a, y, .019+arch+extra)
        rows = [[belt(TAU*i/N,y,b) for i in range(N+1)]
                for y,b in [(1.039,.0),(1.036,.003),(1.031,.002),(.998,.002),(.992,.003),(.990,.0)]]
        self.patch("BackBelt", rows, lambda j,i: [
            v*(1+.036*math.cos(i*.78))*(1.17 if j in [1,4] else 1.) for v in [.235,.156,.097]])
        self.marks['belt_grip'] = belt(math.pi,1.014,.002)
        self.marks['belt_axis'] = (np.array(belt(math.pi+.17,1.014,.002))-belt(math.pi-.17,1.014,.002)).tolist()
        # Real small iron frame and tongue at the front of the belt.
        front = np.array(belt(0,1.014,.007))
        def bar(a,b,r):
            a,b = front+a,front+b
            d=b-a
            side=np.cross(d,[0.,0.,1.]); side/=np.linalg.norm(side)
            other=np.cross(side,d/np.linalg.norm(d))
            rings=[[list(p+r*(side*math.cos(TAU*i/6)+other*math.sin(TAU*i/6))) for i in range(7)] for p in [a,b]]
            self.patch("BeltIron",rings,lambda j,i:[.34,.321,.263])
        corners=[[-.021,-.019,.001],[.021,-.019,.001],[.021,.019,.001],[-.021,.019,.001]]
        for a,b in zip(corners,corners[1:]+corners[:1]):
            bar(np.array(a),np.array(b),.0034)
        bar(np.array([0.,-.019,.003]),np.array([-.004,.013,.007]),.0022)
        # The pulled pleat emerges from the actual skirt over a single panel.
        self.marks['pleat_a']=self.at(.26,.843,.045)
        self.marks['pleat_b']=self.at(.88,.844,.045)
        self.marks['loose_hem']=self.at(.57,.684,.055)
        return dict(surfaces=self.surfaces, marks=self.marks)


if __name__ == "__main__":
    work=Cloth().build()
    output=GAME / "assets/narrative_props/field/wheelkeepers_caught_coat.res"
    with tempfile.TemporaryDirectory(prefix="wheelkeepers-coat-") as temp:
        folder=Path(temp)
        (folder/"project.godot").write_text("config_version=5\n")
        (folder/"coat.json").write_text(json.dumps(work,separators=(",",":")))
        subprocess.run(["godot","--headless","--path",temp,"--script",str(HERE/"bake_coat.gd"),"--",str(output)],check=True)
