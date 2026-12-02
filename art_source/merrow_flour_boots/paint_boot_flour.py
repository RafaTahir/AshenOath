"""Paint the C10 native shoe UVs in bind space; pass a temporary mask PNG path."""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


PROJECT = Path(__file__).resolve().parents[2] / "outputs/AshenOathTheRoadBetweenCrowns"
SOURCE = PROJECT / "assets_external/design_pack_v1/humans/C10_Steward_Merrow.glb"


def accessor(doc, data, index):
    spec = doc["accessors"][index]
    view = doc["bufferViews"][spec["bufferView"]]
    kind = np.dtype({5123: "<u2", 5125: "<u4", 5126: "<f4"}[spec["componentType"]])
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[spec["type"]]
    offset = spec.get("byteOffset", 0) + view.get("byteOffset", 0)
    return np.ndarray((spec["count"], width), kind, data, offset,
                      (view.get("byteStride", width * kind.itemsize), kind.itemsize))


def native_shoes(vertices, triangles):
    # Import seams split vertex indices. Weld by position to distinguish the
    # actual shoe uppers and soles from the overlapping cloth at the ankles.
    points = [tuple(p) for p in vertices.round(4)]
    parents = {}

    def find(point):
        parents.setdefault(point, point)
        while point != parents[point]:
            parents[point] = parents[parents[point]]
            point = parents[point]
        return point

    for a, b, c in triangles:
        root = find(points[a])
        parents[find(points[b])] = root
        parents[find(points[c])] = root
    islands = {}
    for point in parents:
        islands.setdefault(find(point), []).append(point)
    shoes = set()
    for root, group in islands.items():
        lo = np.min(group, axis=0)
        hi = np.max(group, axis=0)
        if lo[1] < 0.005 and 0.12 < hi[1] < 0.19 and hi[2] - lo[2] > 0.25:
            shoes.add(root)
    if len(shoes) != 2:
        raise ValueError("The native C10 body must supply two low, full-length shoe shells.")
    return np.array([find(points[index]) in shoes for index in triangles[:, 0]])


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grain(u, v, seed):
    """Continuous speckle in shoe space so the powder joins across UV seams."""
    x, y = np.floor(u), np.floor(v)
    sx, sy = smooth(0, 1, u - x), smooth(0, 1, v - y)

    def corner(dx, dy):
        h = np.sin((x + dx) * 123.7 + (y + dy) * 73.31 + seed) * 43758.5453
        return h - np.floor(h)

    return ((1 - sy) * ((1 - sx) * corner(0, 0) + sx * corner(1, 0)) +
            sy * ((1 - sx) * corner(0, 1) + sx * corner(1, 1)))


def flour(points, normals):
    x, y, z = points.T
    x = np.abs(x)
    grain_x = x + 0.61 * y
    grain_z = z - 0.49 * y
    clumps = grain(grain_x * 43, grain_z * 43, 7)
    flecks = grain(grain_x * 210, grain_z * 210, 19)
    grit = grain(grain_x * 520, grain_z * 520, 11)

    # The sole rises toward the toe. A broken line of flour collects at the
    # joint with the upper and just above that lip, rather than on the tread.
    lip = 0.013 + 0.012 * smooth(0.04, 0.165, z)
    welt = np.exp(-((y - lip - 0.002 * (clumps - 0.5)) / 0.0054) ** 2)
    welt *= 0.63 + 0.37 * (1 - np.abs(normals[:, 1]))
    lip_dust = np.exp(-((y - lip - 0.008) / 0.011) ** 2)
    side = smooth(-0.65, -0.04, normals[:, 1])
    upward = smooth(-0.08, 0.72, normals[:, 1])

    # A spill has settled into the toe and its shallow transverse flex folds.
    # The high oval of the vamp and two narrow rubbed streaks show leather.
    toe = smooth(0.012, 0.127, z) * (1 - smooth(0.071, 0.10, y))
    crown = np.exp(-((x - 0.103) / 0.027) ** 2 - ((z - 0.113) / 0.046) ** 2)
    curve = z + 0.27 * (x - 0.10) + 2.7 * (x - 0.10) ** 2
    wrinkles = (np.exp(-((curve - 0.061) / 0.0044) ** 2) +
                0.68 * np.exp(-((curve - 0.080) / 0.0035) ** 2))
    rubbed = np.exp(-((x - 0.088 - 0.10 * z) / 0.0045) ** 2)
    wear = 1 - np.minimum(0.97, 0.85 * crown + 0.65 * rubbed * toe)
    deposit = (0.72 * welt + 0.15 * lip_dust +
               upward * wear * (0.48 * toe + 0.31 * wrinkles))
    breakup = (0.32 + 0.68 * clumps) * (0.53 + 0.47 * flecks)
    dust = deposit * breakup + 0.13 * toe * upward * wear * smooth(0.74, 0.95, grit)
    return np.uint8(255 * np.clip(dust * side, 0, 0.85))


def bake(output):
    blob = SOURCE.read_bytes()
    length = struct.unpack_from("<I", blob, 12)[0]
    doc = json.loads(blob[20:20 + length])
    data = memoryview(blob)[28 + length:]
    material = next(i for i, m in enumerate(doc["materials"]) if m["name"] == "Steward_Merrow_MI_Peasant")
    part = next(p for p in doc["meshes"][0]["primitives"] if p["material"] == material)
    attr = part["attributes"]
    vertices = accessor(doc, data, attr["POSITION"])
    normals = accessor(doc, data, attr["NORMAL"])
    triangles = accessor(doc, data, part["indices"]).reshape(-1, 3)
    shoes = native_shoes(vertices, triangles)
    size = 1024
    uv = accessor(doc, data, attr["TEXCOORD_0"]) * size
    powder = np.zeros((size, size), dtype=np.uint8)
    reserved = np.zeros_like(powder)
    for tri, shoe in zip(triangles, shoes):
        a, b, c = uv[tri]
        lo = np.maximum(0, np.floor(np.min(uv[tri], axis=0)).astype(int))
        hi = np.minimum(size - 1, np.ceil(np.max(uv[tri], axis=0)).astype(int))
        ab, ac = b - a, c - a
        det = ab[0] * ac[1] - ab[1] * ac[0]
        if np.any(hi < lo) or abs(det) < 1e-6:
            continue
        yy, xx = np.mgrid[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1]
        dx, dy = xx + 0.5 - a[0], yy + 0.5 - a[1]
        u = (dx * ac[1] - dy * ac[0]) / det
        v = (ab[0] * dy - ab[1] * dx) / det
        inside = (u >= 0) & (v >= 0) & (u + v <= 1)
        rows, cols = yy[inside], xx[inside]
        if not shoe:
            reserved[rows, cols] = 255
            continue
        weights = np.column_stack((1 - u[inside] - v[inside], u[inside], v[inside]))
        n = weights @ normals[tri]
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-8)
        powder[rows, cols] = np.maximum(powder[rows, cols], flour(weights @ vertices[tri], n))
    # A two-texel margin protects the trousers along neighbouring UV islands
    # when texture filtering or lower mip levels sample across the shoe edge.
    protected = np.asarray(Image.fromarray(reserved).filter(ImageFilter.MaxFilter(5)))
    powder[protected != 0] = 0
    Image.fromarray(powder).save(output)


if __name__ == "__main__":
    bake(sys.argv[1])
