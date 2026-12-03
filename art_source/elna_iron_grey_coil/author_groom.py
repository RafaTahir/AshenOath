"""Dress the actual C05 crown and low coil with shallow combed iron-grey locks.

Run with the workspace art Python. All strokes meet the original hair triangles.
The linen headband and its little temple ends are already separate native art.
"""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

CROWN = np.array([0., 1.665, -.015])
COIL = np.array([-.0015, 1.6397, -.107])


def unit(v):
    return v / max(1.e-12, np.linalg.norm(v))


class Hair:
    def __init__(self):
        path = GAME / "assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
        _, doc, data = gltf._read(path)
        assembly = next(n for n in doc["nodes"] if n.get("name") == "C05_MotionFittedAssembly")
        prim = next(p for p in doc["meshes"][assembly["mesh"]]["primitives"]
                    if doc["materials"][p["material"]]["name"] == "Widow_Elna_C05_AuthoredClothesAtlas")
        def attr(name):
            return np.asarray(gltf._accessor(doc, data, prim["attributes"][name]))
        v, uv = attr("POSITION"), attr("TEXCOORD_0")
        tri = np.asarray(gltf._accessor(doc, data, prim["indices"])).astype(int).reshape(-1, 3)
        # C05's two eyebrows use the hair square too, but are separate islands
        # on moving brow bones. Keep just the two original head-bound components.
        sk = doc["skins"][assembly["skin"]]
        head = [doc["nodes"][n]["name"] for n in sk["joints"]].index("Head")
        owns = np.sum((attr("JOINTS_0") == head) * attr("WEIGHTS_0"), axis=1)
        tri = tri[((4 * uv[tri].mean(1)[:,0]).astype(int) == 1) & (owns[tri].min(1) > .999)]
        self.p, self.n, self.uv = v[tri], attr("NORMAL")[tri], uv[tri]
        self.e1 = self.p[:,1]-self.p[:,0]
        self.e2 = self.p[:,2]-self.p[:,0]
        mat = doc["materials"][prim["material"]]["pbrMetallicRoughness"]
        image = doc["images"][doc["textures"][mat["baseColorTexture"]["index"]]["source"]]
        self.pixels = np.asarray(Image.open(path.parent / image["uri"]).convert("RGB"), dtype=float) / 255.

    def hit(self, origin, toward):
        ray = unit(toward)
        h = np.cross(ray, self.e2)
        det = np.einsum("ij,ij->i", self.e1, h)
        inv = np.divide(1., det, out=np.zeros_like(det), where=np.abs(det)>1.e-12)
        q = origin-self.p[:,0]
        b = np.einsum("ij,ij->i", q, h)*inv
        cross = np.cross(q, self.e1)
        c = np.einsum("ij,j->i", cross, ray)*inv
        t = np.einsum("ij,ij->i", self.e2, cross)*inv
        hits = np.flatnonzero((b>=-.000002)&(c>=-.000002)&(b+c<=1.000002)&(t>.001)&(t<.4))
        if not len(hits):
            return None
        i = hits[np.argmin(t[hits])]
        weights = np.array([1.-b[i]-c[i],b[i],c[i]])
        point = weights@self.p[i]
        normal = unit(weights@self.n[i])
        if normal@ray > 0.: normal = -normal
        tex = weights@self.uv[i]
        rows, cols = self.pixels.shape[:2]
        col = self.pixels[int(tex[1]*rows)%rows,int(tex[0]*cols)%cols]
        return point,normal,col

    def radial(self, direction):
        ray = unit(direction)
        return self.hit(CROWN+ray*.29, -ray)


class Groom:
    def __init__(self):
        self.positions = []
        self.normals = []
        self.colors = []
        self.indices = []

    def tress(self, samples, width, height, silver, phase, crown):
        # A broad crest and two flanks give each lock a darker turned-under
        # edge. Each tapers into the original atlas instead of ending square.
        previous = None
        for i, sample in enumerate(samples):
            if sample is None:
                previous=None
                continue
            t = i / (len(samples)-1)
            p, n, tint = sample
            left = samples[i-1] if i>0 else None
            right = samples[i+1] if i+1<len(samples) else None
            if left is None and right is None:
                previous=None
                continue
            tangent = unit((right[0] if right else p)-(left[0] if left else p))
            across = unit(np.cross(tangent,n))
            # Hide below the existing linen as the swept section passes under
            # it; pick up the same track farther back, below the actual band.
            angle = math.atan2(p[0], p[2]+.013)
            band_y = 1.704+.025*math.cos(angle)+.0014*math.sin(2*angle+.45)
            clearance = abs(p[1]-band_y)
            if crown and clearance<.0098:
                previous=None
                continue
            fade = min(1., max(0., (clearance-.0098)/.0028)) if crown else 1.
            end = (.09+.91*math.sin(math.pi*t)**.51)*fade
            swell = 1.+.17*math.sin(2.7*math.pi*t+phase)
            width_now = width*end*swell
            depth = height*end
            base = .78*tint+.22*np.array([.441,.448,.452])
            first = len(self.positions)
            for j,(u,crest,hue) in enumerate([(-1.,0.,.86),(-.28,.93,1.09),(.30,.79,1.02),(1.,0.,.81)]):
                self.positions.append((p+across*u*width_now+n*(.00021*fade+depth*crest)).round(7).tolist())
                self.normals.append(unit(n+across*u*.60).round(6).tolist())
                glint = silver * (.62+.38*math.sin(math.pi*t+.31*math.sin(phase))**2)
                yarn = base*(1.-glint)+np.array([.68,.684,.666])*glint
                self.colors.append(np.clip(yarn*hue*(1.+.025*math.sin(11*t+phase)),0,1).round(5).tolist())
                if previous is not None and j:
                    # Reverse the mathematical front winding for Godot.
                    self.indices.extend([previous+j-1,first+j-1,first+j,previous+j-1,first+j,previous+j])
            previous = first


def crown_tracks(hair, groom):
    for side,count in [(-1,11),(1,12)]:
        for i in range(count):
            u=(i+.4)/count
            phase=i*1.47+side*.84
            part=.65+1.54*u
            start=unit(np.array([.11+.031*math.sin(3.8*u),math.sin(part),math.cos(part)]))
            sweep=.47+1.80*u
            mid=unit(np.array([side*math.sin(sweep),.57+.46*u,math.cos(sweep)]))
            end_angle=1.59+.98*u
            end=unit(np.array([side*math.sin(end_angle),.12-.55*u,math.cos(end_angle)]))
            def sample(t):
                direction=unit(start*(1-t)**2+2*mid*t*(1-t)+end*t*t)
                return hair.radial(direction)
            samples=[sample(t) for t in np.linspace(0,1,23)]
            groom.tress(samples,.0018+.00066*math.sin(i+.9)**2,
                        .00063+.00053*u,.12+.30*math.sin(phase)**4,phase,True)
            # A few narrower, silver guard hairs follow a lock, rather than
            # uniformly outlining both sides of every section.
            if i in (1,5,8):
                filament=[]
                for t in np.linspace(.07,.94,17):
                    direction=unit(start*(1-t)**2+2*mid*t*(1-t)+end*t*t)
                    direction=unit(direction+np.array([side*.021,.012,-.019]))
                    filament.append(hair.radial(direction))
                groom.tress(filament,.00057,.00052,.56,phase+.7,True)


def coil_tracks(hair,groom):
    # From behind, a rolled length returns on itself against the existing
    # asymmetric 65-mm knot. Every little turn samples the visible head mesh;
    # nothing protrudes as a second bun or cuts across the back of the shawl.
    for strand in range(7):
        phase=strand*.88
        samples=[]
        for t in np.linspace(0,1,29):
            angle=2.59+phase+.92*math.tau*t
            r=.0275*(1.-.84*t)+.0010*math.sin(3*angle+phase)
            x=COIL[0]+r*math.cos(angle)+.0023*(1.-t)
            y=COIL[1]+r*.97*math.sin(angle)+.0014*math.sin(2*angle)
            samples.append(hair.hit(np.array([x,y,-.262]),np.array([0.,0.,1.])))
        groom.tress(samples,.00170-.00036*(strand%3),.00098,.14+.31*math.sin(phase)**4,phase,False)


if __name__ == "__main__":
    hair = Hair()
    groom = Groom()
    crown_tracks(hair,groom)
    coil_tracks(hair,groom)
    with tempfile.TemporaryDirectory(prefix="elna-combed-hair-") as folder:
        path=Path(folder)/"groom.json"
        path.write_text(json.dumps(dict(positions=groom.positions,normals=groom.normals,colors=groom.colors,indices=groom.indices)))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_groom.gd"),"--",str(path)],check=True)
