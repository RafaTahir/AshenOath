"""Cut Edric’s C08 court cloth from the actual two coat fronts and back.
Run with a temporary pattern path, then pass that path to bake_court_coat.gd.
Coordinates in the pattern use the published skin’s metre-scale glTF bind pose.
"""
import json
import math
import struct
import sys
from collections import defaultdict
from pathlib import Path

GAME = Path(__file__).resolve().parents[2] / "outputs/AshenOathTheRoadBetweenCrowns"
DONOR = GAME / "assets_external/design_pack_v1/humans/C08_Lord_Edric_Vargan.glb"
encoded = DONOR.read_bytes()
chunk = struct.unpack_from("<I", encoded, 12)[0]
model = json.loads(encoded[20:20 + chunk])
binary = encoded[28 + chunk:]


def read(index):
    a = model["accessors"][index]
    view = model["bufferViews"][a["bufferView"]]
    fmt = "<" + str({"VEC3": 3, "VEC4": 4, "SCALAR": 1}[a["type"]]) + {
        5126: "f", 5123: "H", 5125: "I", 5121: "B"
    }[a["componentType"]]
    base = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = view.get("byteStride", struct.calcsize(fmt))
    return [struct.unpack_from(fmt, binary, base + stride*i) for i in range(a["count"])]


def unit(v):
    length = math.sqrt(sum(n*n for n in v))
    return tuple(n/max(1e-8, length) for n in v)


def smooth(a, b, x):
    t = min(1., max(0., (x-a)/(b-a)))
    return t*t*(3.-2.*t)


def groups(points, triangles):
    parent = {}
    keys = [tuple(round(n, 5) for n in p) for p in points]

    def root(k):
        while k != parent.setdefault(k, k):
            parent[k] = parent[parent[k]]
            k = parent[k]
        return k

    for a, b, c in triangles:
        parent[root(keys[b])] = root(keys[a])
        parent[root(keys[c])] = root(keys[a])
    parts = defaultdict(list)
    for face in triangles:
        parts[root(keys[face[0]])].append(face)
    return list(parts.values())


part = next(p for p in model["meshes"][0]["primitives"]
            if "AuthoredClothesAtlas" in model["materials"][p["material"]]["name"])
attributes = part["attributes"]
points = read(attributes["POSITION"])
normals = read(attributes["NORMAL"])
weights = read(attributes["WEIGHTS_0"])
joints = read(attributes["JOINTS_0"])
indices = [i for (i,) in read(part["indices"])]
panels = []
for faces in groups(points, list(zip(indices[::3], indices[1::3], indices[2::3]))):
    ys = [points[i][1] for face in faces for i in face]
    # Only the three full-length panels span from the shoulder to below the hip.
    # The original skin, hair, belt, seal, hanging strap and case stay on C08.
    if max(ys) - min(ys) > .78 and max(ys) > 1.49 and min(ys) < .76:
        panels.append(faces)
if len(panels) != 3:
    raise ValueError("Expected the two C08 coat fronts and their back.")

verts, triangle_runs = [], []
for faces in panels:
    ids = sorted(set(i for face in faces for i in face))
    back = min(points[i][0] for i in ids) < -.18 and max(points[i][0] for i in ids) > .18
    # Follow the long raking opening actually cut on this side of the coat.
    # Sample intersections of the original triangles, not a generic V neckline.
    leading = []
    for row in range(122):
        y = min(1.529, .37 + row*.01)
        values = []
        if not back:
            for face in faces:
                for a,b in zip(face, (face[1],face[2],face[0])):
                    x0,y0,z0 = points[a]
                    x1,y1,z1 = points[b]
                    if not (min(y0,y1) <= y <= max(y0,y1)) or abs(y1-y0) < 1e-7:
                        continue
                    t = (y-y0)/(y1-y0)
                    if z0+(z1-z0)*t >= -.015:
                        values.append(abs(x0+(x1-x0)*t))
        leading.append(min(values) if values else (leading[-1] if leading else .026))
    conversion = {}
    for i in ids:
        x,y,z = points[i]
        # Release paired folds gradually below the belt. A measured rim at the
        # knees changes the profile without carrying the seal or widening sleeves.
        below = 1.-smooth(.48, 1.048, y)
        angle = math.atan2(abs(x), z+.036)
        ridge = .5+.5*math.cos((angle-.51)*8.5)
        flare = .0045 + below*(.016+.022*ridge**2)
        flare *= 1. - .66 * (smooth(.975,1.014,y)*(1.-smooth(1.122,1.153,y)))
        direction = unit((x,0.,z+.036))
        pos = (x+direction[0]*flare, y-below*.0045, z+direction[2]*flare)
        row = max(0., min(120.99, (y-.37)/.01))
        edge = leading[int(row)] + (row % 1.)*(leading[int(row)+1]-leading[int(row)])
        d = abs(x) if back else max(0.,abs(x)-edge)
        u = (.509 if back else .009) + .482*min(1.,d/.38)
        v = .009 + .937*max(0.,min(1.,(y-.36)/1.19))
        conversion[i] = len(verts)
        verts.append([pos,normals[i],(u,v),joints[i],weights[i]])
    for face in faces:
        triangle_runs.append([conversion[i] for i in face])

# A shaped standing collar, open over the doublet. The neck-facing lip is only
# a few millimetres wide; the top stays below the beard and clear of the jaw.
anchors = [i for faces in panels for face in faces for i in face
           if abs(points[i][0])<.13 and 1.47<points[i][1]<1.54]
collar = []
for k in range(45):
    a = .42 + (math.tau-.84)*k/44.
    sx,cz = math.sin(a), math.cos(a)
    rise = .5-.5*cz
    lower, upper = 1.49+.04*rise, 1.556+.023*rise
    column = []
    # Outside, pressed roll, pale linen just inside the wool, then dark lining.
    rows = [(.0,.107,.111,.956),(.52,.099,.102,.961),(.93,.092,.096,.966),
            (1.,.091,.095,.972),(1.015,.088,.092,.988),(.975,.086,.090,.988),
            (.91,.087,.091,.980),(.0,.101,.106,.980)]
    for t,rx,rz,v in rows:
        p = (sx*rx, lower+t*(upper-lower), -.033+cz*rz)
        fitted = min(anchors, key=lambda i: sum((n-b)**2 for n,b in zip(points[i],(p[0],lower,p[2]))))
        n = unit((sx,.16,cz)) if t<1 and len(column)<4 else (
            unit((sx,.93,cz)) if len(column)<5 else unit((-sx,.04,-cz)))
        column.append(len(verts))
        verts.append([p,n,(.01+.48*k/44,v),joints[fitted],weights[fitted]])
    collar.append(column)
for left,right in zip(collar,collar[1:]):
    for h in range(len(left)-1):
        triangle_runs += [(left[h],right[h+1],right[h]),(left[h],left[h+1],right[h+1])]

names = [model["nodes"][j]["name"] for j in model["skins"][0]["joints"]]
Path(sys.argv[1]).write_text(json.dumps({"joints":names,"vertices":verts,"triangles":triangle_runs},separators=(",",":")))
