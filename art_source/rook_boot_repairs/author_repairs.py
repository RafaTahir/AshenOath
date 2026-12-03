"""Cut Rook's two repairs from the native C02 shoes and bake the bound resource.

Run with Mint's art Python through the drive launcher. All modelling coordinates
are the source glTF bind coordinates, in metres, with +Z toward the toe.
"""
import json
import math
from pathlib import Path
import struct
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
DONOR = GAME / "assets_external/design_pack_v1/humans/C02_Rook.glb"


def unit(vector):
    return vector / max(np.linalg.norm(vector), 1e-12)


class Last:
    def __init__(self):
        raw = DONOR.read_bytes()
        length = struct.unpack_from("<I", raw, 12)[0]
        self.doc = json.loads(raw[20:20 + length])
        self.buffer = raw[28 + length:]
        self.names = [self.doc["nodes"][i]["name"] for i in self.doc["skins"][0]["joints"]]
        part = next(prim for prim in self.doc["meshes"][0]["primitives"]
                    if self.doc["materials"][prim["material"]]["name"] == "Rook_MI_Peasant")
        attrs = part["attributes"]
        p = self.array(attrs["POSITION"])
        tri = self.array(part["indices"]).reshape(-1, 3)
        # Weld positions across UV islands for component selection only. The
        # actual corner normals and native bindings remain on the original indices.
        keys = [tuple(pos) for pos in p.round(4)]
        parent = {}

        def root(k):
            parent.setdefault(k, k)
            while parent[k] != k:
                parent[k] = parent[parent[k]]
                k = parent[k]
            return k

        for a, b, c in tri:
            r = root(keys[a])
            parent[root(keys[b])] = r
            parent[root(keys[c])] = r
        groups = {}
        for k in parent:
            groups.setdefault(root(k), []).append(k)
        shells = set()
        for k, values in groups.items():
            low, high = np.min(values, axis=0), np.max(values, axis=0)
            if low[1] < .004 and .14 < high[1] < .18 and high[2] - low[2] > .28:
                shells.add(k)
        if len(shells) != 2:
            raise ValueError("Expected Rook's two complete shoe shells")
        tri = tri[[root(keys[indices[0]]) in shells for indices in tri]]
        self.p = p[tri]
        self.n = self.array(attrs["NORMAL"])[tri]
        self.j = self.array(attrs["JOINTS_0"])[tri]
        self.w = self.array(attrs["WEIGHTS_0"])[tri]

    def array(self, index):
        a = self.doc["accessors"][index]
        v = self.doc["bufferViews"][a["bufferView"]]
        dt = np.dtype({5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]])
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        offset = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.ndarray((a["count"], width), dt, self.buffer, offset,
                          (v.get("byteStride", width * dt.itemsize), dt.itemsize))

    def contact(self, i, bary):
        p = bary @ self.p[i]
        n = unit(bary @ self.n[i])
        weights = np.bincount(self.j[i].ravel(), (self.w[i] * bary[:, None]).ravel(),
                              minlength=len(self.names))
        binds = np.argsort(weights)[-4:][::-1]
        weights = np.maximum(weights[binds], 0.)
        return p, n, binds, weights / weights.sum()

    def shoot(self, origin, direction):
        origin = np.asarray(origin)
        direction = unit(np.asarray(direction))
        ab, ac = self.p[:, 1] - self.p[:, 0], self.p[:, 2] - self.p[:, 0]
        perp = np.cross(direction, ac)
        det = (perp * ab).sum(1)
        inv = np.divide(1., det, out=np.zeros_like(det), where=abs(det) > 1e-10)
        delta = origin - self.p[:, 0]
        u = (delta * perp).sum(1) * inv
        side = np.cross(delta, ab)
        v = (side @ direction) * inv
        along = (side * ac).sum(1) * inv
        hit = (u >= -1e-6) & (v >= -1e-6) & (u+v <= 1.000001) & (along > 0)
        if not hit.any():
            raise ValueError(f"No boot leather at {origin}")
        i = np.argmin(np.where(hit, along, np.inf))
        return self.contact(i, np.array([1-u[i]-v[i], u[i], v[i]]))

    def heel(self, angle, y):
        # From the open exterior to the genuine rear/outside quarter.
        rad = np.array([-math.sin(angle), 0., -math.cos(angle)])
        return self.shoot(np.array([-.091, y, -.067]) + rad*.22, -rad)


class Piece:
    def __init__(self):
        self.p, self.n, self.j, self.w, self.uv, self.col, self.tri = [], [], [], [], [], [], []

    def vertex(self, pos, normal, bones, weights, color, uv=(0., 0.)):
        self.p.append(pos)
        self.n.append(normal)
        self.j.append(bones)
        self.w.append(weights)
        self.uv.append(uv)
        self.col.append(np.clip(np.asarray(color) / 255., 0., 1.))
        return len(self.p)-1

    def face(self, a, b, c):
        face = np.cross(self.p[b] - self.p[a], self.p[c] - self.p[a])
        if face @ face < 1e-20:
            return
        if face @ (self.n[a] + self.n[b] + self.n[c]) > 0:
            b, c = c, b
        self.tri.append([a, b, c])

    def data(self):
        return {key: np.asarray(array).round(7).ravel().tolist() for key, array in
                [("p", self.p), ("n", self.n), ("j", self.j), ("w", self.w),
                 ("uv", self.uv), ("col", self.col), ("tri", self.tri)]}


def clip(polygon, signed):
    clipped = []
    for i, b in enumerate(polygon):
        a = polygon[i-1]
        sa, sb = a @ signed, b @ signed
        if (sa > 0) != (sb > 0):
            clipped.append(a + (b-a) * sa / (sa-sb))
        if sb > 0:
            clipped.append(b)
    return clipped


def toe_back(p):
    return p[2] - .067 - .16 * (p[0]-.102) - .24 * (.057-p[1])


def toe_welt(p):
    return p[1] - .0125 - .075*(p[2]-.06)


def quarter_front(p):
    return -p[0]-.086 - .62*(p[2]+.104)


def quarter_top(p):
    return .061 + .22*(p[2]+.11) + .12*(-p[0]-.104) - p[1]


def heel_welt(p):
    return p[1] - .0118 + .030*(p[2]+.12)


def tint(p, name):
    x, y, z = p
    if name == "cap":
        # The high central toe is repeatedly rubbed; the underside at the
        # welt remains wax-dark. Restrict the warmer colour to the cut cap.
        buff = math.exp(-((x-.100)/.058)**2 - ((z-.119)/.072)**2)
        burnish = buff * np.clip((y-.015)/.03, 0., 1.)
        return np.array([119., 76., 48.]) + np.array([40., 33., 23.])*burnish
    if name == "heel":
        lip = math.exp(-((y-.021)/.010)**2)
        faded = .5+.5*math.sin(71*z + 42*y)
        return np.array([75., 65., 57.]) + lip*np.array([24., 18., 10.]) + faded*5
    worn = .5 + .5*math.cos(80*z + 41*x)
    return np.array([88., 67., 52.]) + worn*np.array([31., 25., 17.])


def cut_leather(last, side, rules, name, lift):
    mesh = Piece()
    borders = [[] for _ in rules]
    for i, corners in enumerate(last.p):
        if corners[0, 0]*side < 0:
            continue
        polygon = list(np.eye(3))
        signs = [np.array([rule(p) for p in corners]) for rule in rules]
        for signed in signs:
            polygon = clip(polygon, signed)
            if len(polygon) < 3:
                break
        if len(polygon) < 3:
            continue
        indices = []
        contacts = []
        for bary in polygon:
            p, n, j, w = last.contact(i, bary)
            uv = (p[0]*11., (p[2] + .4*p[1])*11.) if side > 0 else ((p[2]-.52*p[0])*12., p[1]*12.)
            indices.append(mesh.vertex(p+n*lift, n, j, w, tint(p, name), uv))
            contacts.append((p, n, j, w))
        for t in range(1, len(indices)-1):
            mesh.face(indices[0], indices[t], indices[t+1])
        for k, signed in enumerate(signs):
            for n, b in enumerate(polygon):
                a = polygon[n-1]
                if max(abs(a @ signed), abs(b @ signed)) < 1e-6:
                    if np.linalg.norm(contacts[n][0]-contacts[n-1][0]) > 1e-6:
                        borders[k].append((contacts[n-1], contacts[n]))
    return mesh, borders


def joined(edges):
    # Imported hard edges split the shoe into several render indices. Join
    # them by the exact geometric cut so the stitch pitch never resets there.
    keyed = lambda c: tuple(c[0].round(5))
    graph = {}
    for a, b in edges:
        ka, kb = keyed(a), keyed(b)
        if ka != kb:
            graph.setdefault(ka, {})[kb] = a
            graph.setdefault(kb, {})[ka] = b
    chains = []
    while graph:
        start = next((k for k, adj in graph.items() if len(adj) == 1), next(iter(graph)))
        chain, key = [], start
        while key in graph:
            nxt, contact = next(iter(graph[key].items()))
            chain.append(contact)
            end = graph[nxt][key]
            del graph[key][nxt], graph[nxt][key]
            if not graph[key]:
                del graph[key]
            if not graph[nxt]:
                del graph[nxt]
                chain.append(end)
                break
            key = nxt
        if len(chain) > 1:
            chains.append(chain)
    return chains


def between(a, b, t):
    pos, normal = (1-t)*a[0]+t*b[0], unit((1-t)*a[1]+t*b[1])
    joints = np.concatenate((a[2], b[2]))
    weights = np.bincount(joints, np.concatenate(((1-t)*a[3], t*b[3])))
    indices = np.argsort(weights)[::-1][:4]
    if len(indices) < 4:
        indices = np.pad(indices, (0, 4-len(indices)))
    values = weights[indices]
    return pos, normal, indices, values/values.sum()


def cord(mesh, samples, radius, color, above=.0024):
    previous = None
    for i, (p, n, j, w) in enumerate(samples):
        tangent = unit(samples[min(i+1,len(samples)-1)][0]-samples[max(i-1,0)][0])
        cross = unit(np.cross(n, tangent))
        ring = []
        for s in range(6):
            ang = math.tau*s/6.
            normal = unit(n*math.cos(ang)+cross*math.sin(ang))
            shade = np.asarray(color) + 5*math.sin(ang + i*1.8)
            ring.append(mesh.vertex(p+n*above+normal*radius, normal, j, w, shade))
        if previous:
            for k in range(6):
                other = (k+1)%6
                mesh.face(previous[k], previous[other], ring[other])
                mesh.face(previous[k], ring[other], ring[k])
        previous = ring


def seam(thread, edges, dark, wax):
    for chain in joined(edges):
        lengths = np.cumsum([0.] + [np.linalg.norm(b[0]-a[0]) for a,b in zip(chain,chain[1:])])
        if lengths[-1] < .003:
            continue
        def point(distance):
            i = min(np.searchsorted(lengths, distance, side='right')-1, len(chain)-2)
            return between(chain[i], chain[i+1], (distance-lengths[i])/(lengths[i+1]-lengths[i]))
        cord(thread, chain, .00095, dark, .00165)
        for k, start in enumerate(np.arange(.003, lengths[-1]-.006, .009)):
            # Some old stitches have sunk into the edge. Keep the intact ones
            # individually visible, with no repeating painted dashed stripe.
            if k % 17 == 11:
                continue
            a, mid, b = [point(start+s) for s in (0., .0028, .0056)]
            tangent = unit(b[0]-a[0])
            samples = []
            for sample, shift in ((a,-.00045), (mid,0.), (b,.00045)):
                p,n,j,w = sample
                samples.append((p+unit(np.cross(n,tangent))*shift,n,j,w))
            cord(thread,samples,.00067,wax,.00260)


def heel_backstitch(last, thread):
    # The tear is on the outside/back, below the trouser hem. Its rough
    # dark edges disappear under five stout lengths of crossed waxed cord.
    tear = [last.heel(.94 + .045*math.sin(u*6.), .017+.037*u) for u in np.linspace(0.,1.,17)]
    cord(thread,tear,.00125,[47,37,33],.00160)
    for i in range(5):
        y = .018+i*.0071
        angle = .94+.045*math.sin(i*1.3)
        for flip in (-1,1):
            arc=[]
            for u in np.linspace(0.,1.,6):
                p,n,j,w=last.heel(angle+(u-.5)*.201, y+.0043*(u if flip==1 else 1-u))
                arc.append((p+n*.00125*math.sin(math.pi*u),n,j,w))
            cord(thread,arc,.00114,[65,52,43] if flip==1 else [57,47,41],.00217)


def grain(folder):
    rng = np.random.default_rng(6921)
    size = 256
    fine = rng.normal(0, 2.4, (size, size))
    cloud = Image.fromarray(rng.integers(68,191,(32,32),dtype=np.uint8)).resize((size,size),Image.Resampling.BICUBIC)
    pore = np.asarray(cloud, float)
    values = np.uint8(np.clip(231 + (pore-127)*.20 + fine, 0, 255))
    image = Image.fromarray(values)
    brush = ImageDraw.Draw(image)
    for k in range(290):
        x,y = rng.integers(0,size,2)
        dx,dy = rng.uniform(2,8),rng.uniform(-3.5,2.5)
        shade = int(rng.uniform(183,226))
        brush.line([(x,y),(x+dx*.52,y+dy*.65-.4),(x+dx,y+dy)],fill=shade,width=1)
    image.convert("RGB").save(folder / "grain.png")
    rough = np.asarray(image.filter(ImageFilter.GaussianBlur(.43)),float) / 255.
    dx=(np.roll(rough,-1,1)-np.roll(rough,1,1))*.9
    dy=(np.roll(rough,-1,0)-np.roll(rough,1,0))*.9
    nz=np.sqrt(np.maximum(0.,1.-dx*dx-dy*dy))
    Image.fromarray(np.uint8(np.clip((np.stack([-dx,dy,nz],axis=-1)*.5+.5)*255.,0,255))).save(folder/"nap.png")


def main():
    last = Last()
    toe, edges = cut_leather(last, 1, [toe_back,toe_welt], "cap", .00165)
    heel, borders = cut_leather(last, -1, [quarter_front,quarter_top,heel_welt], "heel", .00165)
    sole, _ = cut_leather(last, -1,
                          [quarter_front, lambda p: -heel_welt(p), lambda p: p[1]-.003,
                           lambda p: -.05-p[2]], "worn", .00095)
    thread = Piece()
    seam(thread, edges[0], [88,57,39], [161,129,95])
    seam(thread, borders[0], [50,43,36], [107,87,66])
    seam(thread, borders[1], [55,44,38], [109,91,70])
    heel_backstitch(last, thread)
    targets={}
    for label, sample in [("RookBootToeMend",last.shoot([.105,.20,.117],[0.,-1.,0.])),
                          ("RookBootHeelMend",last.heel(.94,.037))]:
        p,n,j,w = sample
        targets[label] = {"point": (p+n*.003).tolist(), "normal": n.tolist(),
                          "joint":last.names[j[0]],
                          "influences":[(last.names[i],float(t)) for i,t in zip(j,w) if t>1e-6]}
    model = {"joints":last.names, "targets":targets,
             "surfaces":dict(Cap=toe.data(),Quarter=heel.data(),WornHeel=sole.data(),Seams=thread.data())}
    with tempfile.TemporaryDirectory(prefix="rook-boot-last-") as work:
        folder=Path(work)
        grain(folder)
        (folder/"uppers.json").write_text(json.dumps(model, separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_repairs.gd"),"--",str(folder)], check=True)


if __name__=="__main__":
    main()
