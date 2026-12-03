"""Unbuckle the original P01 bag for the three-stone test at the Deep Wood fork."""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/kael_travel_pack"))
from author_pack import Bag, Coat, GAME, Part, TAU, UP, V, interpolate, unit


class OpenBag(Bag):
    def hull(self, angle, height):
        p = super().hull(angle, height)
        # The same gusset unfolds at the mouth. The bottom keeps its old footprint.
        side = math.cos(angle)
        p[2] += math.copysign(abs(side) ** .68, side) * .049 * height ** 1.7
        p[1] -= height ** 3 * (.026 + .022 * max(0., side))
        return p

    def cloth(self):
        super().cloth()
        part = self.parts["waxed canvas"]
        cap = next(i for i, p in enumerate(part.p) if np.allclose(p, [0, .230, 0]))
        part.faces = [face for face in part.faces if cap not in face]
        angles = np.linspace(0, TAU, 81)
        rim = [self.hull(a, 1.) for a in angles]
        self.tube("edge binding", rim, .0028)
        lining = self.parts["linen lining"]
        previous = []
        for h in np.linspace(1., .12, 13):
            row = []
            for k, a in enumerate(angles):
                q = self.hull(a, h)
                q[[0, 2]] *= .951
                row.append(lining.point(q, [k / 80., h], self.jw, .72 + h * .21))
            if previous:
                for k, a in enumerate(angles[:-1]):
                    n = -V([math.sin(a), 0, math.cos(a)])
                    lining.quad(previous[k], previous[k+1], row[k+1], row[k], n)
            previous = row
        base = lining.point([.002, .028, 0], [.5, .5], self.jw, .72)
        for k in range(80):
            lining.face(previous[k], previous[k+1], base, UP)

    def flap_at(self, u, v):
        # Same panel width and dark whipstitched hem, turned back over the far gusset.
        original = super().flap_at(u, v)
        return V([original[0], .208 + .027 * math.sin(math.pi * min(1., v * 2.))
                  - .106 * v ** 1.55 + .009*u - .005*u*u,
                  -.058 - .032*math.sin(math.pi*v) - .039*v
                  + .003*math.cos(4.8*u+1.8*v)])

    def hardware(self):
        super().hardware()
        # The buckle and side rings are on the body. Replace just the two long,
        # closed tongue straps; the tongues now hang from the turned-back flap.
        leather = self.parts["oil rubbed hide"]
        leather.faces = [f for f in leather.faces
                         if not all(abs(leather.p[i][0]) < .10 for i in f)]
        for u in [-.43, .54]:
            x, _, z = self.flap_at(u, 1.)
            q = V([x, .123, z-.004])
            self.local_ribbon(interpolate([q+[0,.031,-.003], q, q+[.003,-.029,-.002],
                                          q+[.008,-.052,.006]], 4),
                              .0084, "oil rubbed hide", [0,0,-1])
            x = -.044 if u < 0 else .071
            y = .110 if u < 0 else .115
            self.local_ribbon(interpolate([[x,y-.043,.051],[x,y-.019,.059],
                                           [x,y-.007,.060]], 4),
                              .009, "oil rubbed hide", [0,0,1])

    def sling(self):
        stations = [[-.119,.238,0],[-.147,.218,.012],[-.155,.14,.027],[-.162,.039,.065],
                    [-.202,.015,.096],[-.207,.013,.146],[-.124,.013,.160],
                    [-.061,.013,.152],[.012,.013,.133],[.076,.021,.094],
                    [.12,.064,.061],[.147,.159,.025],[.131,.240,0]]
        path = interpolate(stations, 5)
        surface = [unit(V([p[0]*2, max(.11, 1.-p[1]*6), .75])) for p in path]
        self.broad_strap(path, surface, [self.jw]*len(path))

    def spare_shirt(self):
        # Rumpled linen inside the bag bears the stones. Only the untrimmed
        # turned-over edge is visible; it is Kael's spare shirt from the passage.
        part = self.parts["spare shirt"]
        rows = []
        for v in np.linspace(-1, 1, 19):
            row = []
            for u in np.linspace(-1, 1, 33):
                p = V([.005+.108*u*(1.-.09*v*v), .163+.012*(1.-u*u)
                       + .0048*math.sin(10.1*u+1.2*v)+.0031*math.cos(12*v-3*u),
                       v*(.045-.006*u*u)])
                row.append(part.point(p,[(u+1.)*.79,v*.5+.5],self.jw,.90+.065*math.cos(10.1*u+v)))
            if rows:
                for k in range(32):
                    part.quad(rows[-1][k],rows[-1][k+1],row[k+1],row[k], UP)
            rows.append(row)
        for edge in [rows[0],rows[-1]]:
            self.tube("linen stitch",[part.p[i] for i in edge],.0014,.87)

    def make(self):
        self.parts["linen lining"] = Part()
        self.parts["spare shirt"] = Part()
        self.spare_shirt()
        return super().make()


def stone(index):
    # Each weight has its own bedding plane, rubbed ridges and broken facets.
    rng = np.random.default_rng(1105 + index)
    part = Part()
    radii = V([[.042,.027,.026],[.032,.031,.029],[.029,.026,.034]][index])
    rings = []
    angles = np.linspace(0, TAU, 14, endpoint=False)
    edge = rng.uniform(-.10,.10,len(angles))
    jw = ([0,0,0,0], [1.,0.,0.,0.])
    for level, (h,breadth) in enumerate([(0.,.64),(.15,.92),(.49,1.),(.78,.91),(.97,.55)]):
        row=[]
        for k,a in enumerate(angles):
            a+=.075*(level%2)
            exterior=(1.+edge[k]+.056*math.cos(3*a+.7*index))*breadth
            xyz=radii*V([math.cos(a)*exterior,
                         2*h+(.052*math.cos(2*a+index) if level else 0),
                         math.sin(a)*exterior])+V([.004*h,0,-.003*h])
            row.append(part.point(xyz,[a/TAU,h],jw,.87+rng.random()*.13+.07*h))
        if rings:
            for k,a in enumerate(angles):
                j=(k+1)%len(angles)
                part.quad(rings[-1][k],rings[-1][j],row[j],row[k],[math.cos(a),0,math.sin(a)])
        rings.append(row)
    for row,h,n in [(rings[0],0.,-UP),(rings[-1],2.,UP)]:
        center=part.point([.004*h,h*radii[1],-.002*h],[.5,.5],jw,.97)
        for i in range(len(row)): part.face(row[i],row[(i+1)%len(row)],center,n)
    return part.encode()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="nera-test-load-") as directory:
        output=Path(directory)/"open.json"
        geometry=OpenBag(Coat(),True).make()
        output.write_text(json.dumps({"bag":geometry, "stones":[stone(i) for i in range(3)]}, separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path", str(GAME),
                        "--script",str(HERE/"bake_test_load.gd"),"--",str(output)],check=True)
