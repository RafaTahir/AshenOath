"""Offline portrait fitting for the retained Godot 4.6 cast (NumPy and zstandard).

Run from the game directory with a separate destination directory. Reads the
prepared scenes whose digests are pinned in originals.json. No runtime mesh
copies, new materials or draw calls. Refit before deriving future variants.
"""

import hashlib
import struct
import math
import json
import re
import sys
from pathlib import Path as P

import numpy as np

import zstandard as zstd


def unpack(rs):
    magic, codec, size, length = struct.unpack_from("<4sIII", rs)
    assert magic == b"RSCC" and codec == 2
    count = length // size + 1
    sizes = struct.unpack_from("<%dI" % count, rs, 16)
    offset = 16 + count * 4
    slices = []
    for k in sizes:
        slices.append(rs[offset : offset + k])
        offset += k
    assert rs[offset:] == b"RSCC"
    dec = zstd.ZstdDecompressor()
    data = b"".join(dec.decompress(s, max_output_size=size) for s in slices)
    assert len(data) == length
    return data, slices, size


def repack(src, patch):
    # A larger native RSCC window improves repeated mesh and animation data.
    # The resource itself, offsets and byte lengths stay identical after decode.
    size = 65536
    assert len(patch) == struct.unpack_from("<I", src, 12)[0]
    enc = zstd.ZstdCompressor(level=15)
    blocks = [enc.compress(patch[i : i + size]) for i in range(0, len(patch) + 1, size)]
    header = struct.pack("<4sIII", b"RSCC", 2, size, len(patch))
    body = (
        header
        + struct.pack("<%dI" % len(blocks), *map(len, blocks))
        + b"".join(blocks)
        + b"RSCC"
    )
    assert unpack(body)[0] == patch
    return body


def donor(female):
    path = P("assets_external/characters_universal/runtime") / (
        ("Anwen" if female else "Kael") + "_A_Set_Atlas.gltf"
    )
    data = json.loads(path.read_bytes())
    buf = path.with_suffix(".bin").read_bytes()

    def read(key, n):
        ac = data["accessors"][data["meshes"][0]["primitives"][0]["attributes"][key]]
        bv = data["bufferViews"][ac["bufferView"]]
        return [
            struct.unpack_from(
                "<" + "f" * n,
                buf,
                bv.get("byteOffset", 0)
                + ac.get("byteOffset", 0)
                + i * bv.get("byteStride", n * 4),
            )
            for i in range(ac["count"])
        ]

    d = {}
    for v, uv in zip(read("POSITION", 3), read("TEXCOORD_0", 2)):
        if v[1] > 1.4:
            d.setdefault(tuple(round(a, 5) for a in uv), []).append(v)
    return d


def unit(v):
    return v / np.maximum(1e-12, np.linalg.norm(v, axis=-1, keepdims=True))


def lobes(x, width):
    return np.exp(-((x / width) ** 2))


class Surface:
    """Views onto existing uncompressed position, frame, skin and colour channels."""

    def __init__(self, data, index, posed=False):
        def array(key):
            start = list(re.finditer(key + b"\0\x1f\0\0\0", data))[index].end()
            (length,) = struct.unpack_from("<I", data, start)
            return memoryview(data)[start + 4 : start + 4 + length]

        vertices = array(b"vertex_data")
        count = len(vertices) // 20
        if not posed:
            self.skin = np.frombuffer(array(b"skin_data"), "<u2").reshape(-1, 8)
            assert count == len(self.skin)
        assert len(vertices) == count * 20
        self.v = np.frombuffer(vertices, "<3f", count)
        self.frame = np.frombuffer(vertices, "<4H", count, count * 12)
        self.tri = np.frombuffer(array(b"index_data"), "<3H")
        attributes = array(b"attribute_data")
        step = len(attributes) // count
        assert step in (12, 20)
        self.tint = np.ndarray((count, 4), "u1", attributes, 0, (step, 1))
        self.uv = np.ndarray((count, 2), "<f4", attributes, 4, (step, 4))

    def normals(self, select, groom=False):
        # Godot uses clockwise winding. Average at split UV corners too.
        a, b, c = self.v[self.tri].transpose(1, 0, 2)
        n = np.zeros_like(self.v)
        np.add.at(
            n, self.tri.ravel(), np.repeat(unit(np.cross(c - a, b - a)), 3, axis=0)
        )
        group, ind = np.unique(self.v, axis=0, return_inverse=True)
        totals = np.zeros_like(group)
        np.add.at(totals, ind.ravel(), n)
        n = unit(totals[ind.ravel()][select])
        self.frame[select, :2] = oct_encode(n)
        if groom:
            # U follows the sweep across the lip. Keep handedness in tangent Y.
            t = unit(np.cross(np.broadcast_to([0.0, 1.0, 0.0], n.shape), n))
            packed = oct_encode(t)
            sign = np.where(self.frame[select, 3] > 32767, 1, -1)
            packed[:, 1] = 32768 + sign * (packed[:, 1] // 2)
            self.frame[select, 2:] = packed


def oct_encode(n):
    octa = n / np.maximum(1e-12, np.abs(n).sum(axis=1, keepdims=True))
    xy = octa[:, :2]
    fold = (1 - np.abs(xy[:, ::-1])) * np.where(xy >= 0, 1.0, -1.0)
    return np.rint((np.where(octa[:, 2:] >= 0, xy, fold) + 1.0) * 32767.5).astype("<u2")


def fit_face(face, design, reference):
    # The legacy collar clamp projected some lip and chin loops inside the neck.
    # Match only the original head UV island. Preserve all role-specific proportions
    # by interpolating the displacement from the surrounding intact vertices.
    female = design["female"]
    head = []
    base = []
    for j, tex in enumerate(face.uv):
        if not (0.50 < tex[0] < 1 and tex[1] < 0.36):
            continue
        hits = reference.get(tuple(round(float(a), 5) for a in tex), [])
        if not hits:
            continue
        point = min(hits, key=lambda a: math.dist(a, face.v[j]))
        if point[1] < (1.533 if female else 1.572) or point[2] < 0.008:
            continue
        head.append(j)
        base.append(point)
    head = np.array(head)
    base = np.array(base)
    residual = face.v[head] - base
    lost = (residual[:, 2] < -0.021) & (base[:, 2] > 0.045)
    intact = np.flatnonzero(~lost & (base[:, 2] > 0.041))
    for k in np.flatnonzero(lost):
        delta = base[intact] - base[k]
        nearest = intact[np.argsort(np.linalg.norm(delta, axis=1))[:20]]
        # Local affine fit. Regularisation bounds extrapolation at the chin.
        dist = base[nearest] - base[k]
        weight = 1.0 / (0.003 + np.linalg.norm(dist, axis=1))
        X = np.column_stack((dist * 100.0, np.ones(len(dist)))) * weight[:, None]
        M = X.T @ X + np.diag([100.0, 100.0, 100.0, 0.0])
        offset = np.linalg.solve(M, X.T @ (residual[nearest] * weight[:, None]))[-1]
        face.v[head[k]] = base[k] + offset
    if lost.any():
        edited = np.zeros(len(face.v), bool)
        edited[head[lost]] = True
        edited[np.unique(face.tri[edited[face.tri].any(axis=1)])] = True
        face.normals(edited)
    # Colour in donor coordinates so the markings move with the lip and cheek
    # loops. No new map, no emissive light and no tint applied to the eyeballs.
    x, y, z = base.T * 1000.0
    x = np.abs(x)
    mouth = 1575.0 if female else 1621.0
    cheek = lobes(x - 46, 23) * lobes(y - mouth - 43, 20)
    nose = lobes(x, 16) * lobes(y - mouth - 33, 12)
    lip = np.exp(
        -(((y - mouth - 1.0) / (6.6 if female else 7.4)) ** 2) - (x / 26.0) ** 4
    )
    lid = lobes(x - 33, 18) * lobes(y - mouth - 70, 11)
    jaw = np.clip((mouth + 10.0 - y + 0.55 * x) / 30.0, 0, 1)
    jaw *= np.clip((z - 20.0) / 45.0, 0, 1) * np.clip((mouth + 44.0 - y) / 26.0, 0, 1)
    warmth = design["warmth"] * (cheek + 0.85 * nose)
    pigment = np.outer(warmth, [0, 19, 21]) + np.outer(lid, [20, 29, 27])
    pigment += np.outer(lip, [26, 83, 70] if female else [25, 66, 58])
    temple = lobes(x - 63, 15) * lobes(y - mouth - 66, 43)
    pigment += np.outer(temple, [14, 22, 23])
    pigment += np.outer(jaw * design.get("stubble", 0.0), [61, 52, 45])
    face.tint[head, :3] = np.rint(np.clip(255.0 - pigment, 0, 255))
    return int(lost.sum())


def fit_groom(face, cloth, style, center):
    # Two skins of the existing 21 x 9 sweep share UVs. Keep the closed ends
    # and map its inner skin just below the upper lip's animated surface.
    x, y, z = cloth.v.T * 1000.0
    select = np.flatnonzero(
        (y > 1600.0)
        & (y < 1681.0)
        & (z > 0.0)
        & (np.abs(x) < 73.0)
        & (cloth.uv[:, 0] < 0.51)
    )
    assert len(select) in (374, 378), len(select)
    width, rise, depth, drop, part, turn = style
    u = np.rint((cloth.uv[select, 0] - 0.375) / 0.012) / 10.0
    v = np.rint((cloth.uv[select, 1] - 0.01) / 0.06) / 8.0
    # Separate inner and outer loops by their winding, including at seams.
    outer = {}
    for tri in cloth.tri[np.isin(cloth.tri, select).all(axis=1)]:
        (a, b), (c, d), (e, f) = cloth.uv[tri]
        det = (c - a) * (f - b) - (d - b) * (e - a)
        if abs(det) > 1e-6:
            for j in tri:
                outer[j] = det < 0.0
    assert len(outer) == len(select)
    # Anchor both halves relative to this man's philtrum.
    a = np.abs(u)
    taper = 1.0 - 0.67 * a**4 - part * lobes(a, 0.085)
    arc = center + 8.2 - drop * a**1.7 + turn * a**6 + 0.55 * np.sin(9 * u)
    X = width * u * (1.0 + 0.085 * (1.0 - v))
    Y = arc + rise * taper * v + 1.5 * lobes(a - 0.25, 0.2) - 0.40 * np.cos(29 * u)
    tri = face.tri
    pts = face.v[tri].astype(float) * 1000.0
    mask = (
        (pts[:, :, 2].min(axis=1) > 35.0)
        & (pts[:, :, 1].max(axis=1) > 1590.0)
        & (pts[:, :, 1].min(axis=1) < 1660.0)
    )
    tri, pts = tri[mask], pts[mask]
    A, B, C = pts.transpose(1, 0, 2)

    def cross(p, q):
        return p[:, 0] * q[:, 1] - p[:, 1] * q[:, 0]

    den = cross(B - A, C - A)
    den[np.abs(den) < 1.0e-8] = np.nan
    for k, j in enumerate(select):
        q = np.array([X[k], Y[k], 0.0])
        b = cross(q - A, C - A) / den
        c = cross(B - A, q - A) / den
        bary = np.column_stack((1.0 - b - c, b, c))
        depths = (bary * pts[:, :, 2]).sum(axis=1)
        depths[~(bary.min(axis=1) >= -1.0e-6)] = -np.inf
        f = int(depths.argmax())
        assert np.isfinite(depths[f])
        # Follow the mouth corner and upper lip, not the rotating lower jaw.
        weights = {}
        for index, amount in zip(tri[f], bary[f]):
            for bone, weight in zip(face.skin[index, :4], face.skin[index, 4:]):
                weights[bone] = weights.get(bone, 0.0) + amount * weight
        best = sorted(weights, key=weights.get, reverse=True)[:4]
        norm = np.array([weights[b] for b in best])
        values = np.rint(norm / norm.sum() * 65535.0).astype(int)
        values[0] += 65535 - values.sum()
        cloth.skin[j] = 0
        cloth.skin[j, : len(best)] = best
        cloth.skin[j, 4 : 4 + len(best)] = values
        bulge = (1.3 + depth * np.sin(np.pi * (0.15 + 0.84 * v[k]))) * taper[k]
        q[2] = depths[f] + (bulge if outer[j] else -1.4)
        cloth.v[j] = q / 1000.0
    cloth.normals(select, True)
    return len(select)


def brows(points, width, angle, lift):
    # Widen across the fibre direction, preserving the original arch.
    x = np.abs(points[:, 0])
    origin = np.clip((x - 0.012) / 0.043, 0.0, 1.0)
    y = points[:, 1]
    arc = np.polyval(np.polyfit(origin, y, 2), origin)
    points[:, 1] += (y - arc) * (width - 1.0) + angle * 0.001 * (origin - 0.5)
    points[:, 2] += lift * 0.001
    return points


def finish_hair(hair, design):
    select = np.isin(hair.skin[:, 0], [55, 56])
    assert 100 < int(select.sum()) < 150
    hair.v[select] = brows(hair.v[select], *design["brow"])
    # Withdraw the thin, isolated scalp spikes projecting past the ears.
    x, y, z = hair.v.T
    beyond = (np.abs(x) > 0.086) & (z < -0.006) & (y > 1.60) & (z > -0.047)
    x[beyond] = np.sign(x[beyond]) * (0.083 + (np.abs(x[beyond]) - 0.086) * 0.20)
    hair.normals(select | beyond)


def keeper(data):
    # Anwen's brow fibres live in a separate shell, directly behind her skin
    # in some areas. Give them a little relief without flattening her forehead.
    pos = list(re.finditer(b"vertex_data\0\x1f\0\0\0", data))[3].end()
    assert struct.unpack_from("<I", data, pos)[0] == 686 * 20
    v = np.frombuffer(data, "<3f", 686, pos + 4)
    assert v[:, 1].min() > 1.68 and v[:, 1].max() < 1.70
    brows(v, 1.12, -0.7, 1.55)


def carry_portrait(data, original, revision, posed):
    """Dress copies with the same head, including the posed story-tableau meshes."""
    before = Surface(original, 0)
    after = Surface(revision, 0)
    outfit = Surface(data, 0, posed)
    assert np.array_equal(before.uv, outfit.uv)
    # The scene pose can contain a translated, scaled or nodding head.
    # Establish a local frame from undisturbed facial landmarks only.
    mask = (before.v[:, 1] > 1.56) & (before.v[:, 2] > 0.035)
    mask &= np.all(before.v == after.v, axis=1)
    x, y = before.v[mask].astype(float), outfit.v[mask].astype(float)
    anchor = x.mean(axis=0)
    U, sv, V = np.linalg.svd((x - anchor).T @ (y - y.mean(axis=0)))
    rotation = U @ V
    scale = sv.sum() / np.square(x - anchor).sum()
    error = (x - anchor) @ rotation * scale + y.mean(axis=0) - y
    assert (
        np.linalg.det(rotation) > 0.99 and np.max(np.linalg.norm(error, axis=1)) < 0.014
    )

    def project(points):
        result = []
        for p in points:
            dist = np.linalg.norm(x - p, axis=1)
            near = np.argsort(dist)[:24]
            w = 1.0 / (0.001 + dist[near]) ** 2
            result.append(
                (p - anchor) @ rotation * scale
                + y.mean(axis=0)
                - np.average(error[near], axis=0, weights=w)
            )
        return result

    for i in (0, 1):
        old, new = Surface(original, i), Surface(revision, i)
        part = Surface(data, i, posed)
        moved = np.any(old.v != new.v, axis=1)
        assert np.array_equal(old.uv[moved], part.uv[moved])
        if not posed:
            assert np.array_equal(part.v[moved], old.v[moved])
            part.v[moved] = new.v[moved]
            part.skin[moved] = new.skin[moved]
            modified = np.any(old.frame != new.frame, axis=1)
            part.frame[modified] = new.frame[modified]
        elif moved.any():
            part.v[moved] = project(new.v[moved])
            ring = moved.copy()
            ring[np.unique(part.tri[moved[part.tri].any(axis=1)])] = True
            part.normals(ring)
        painted = np.any(old.tint != new.tint, axis=1)
        part.tint[painted, :3] = np.rint(
            part.tint[painted, :3] * (new.tint[painted, :3] / 255.0)
        )


def main(destination):
    root = P(__file__).resolve().parent
    profiles = json.loads((root / "originals.json").read_bytes())
    catalog = P("data/prepared_actors.json")
    text = catalog.read_bytes()
    actors = json.loads(text)
    refs = {sex: donor(sex) for sex in (False, True)}
    for code, design in profiles.items():
        source = next(
            r for r in actors.values() if P(r["source"]).name.startswith(code + "_")
        )
        path = P(source["path"][6:])
        old = path.read_bytes()
        digest = hashlib.sha256(old).hexdigest()
        assert digest == source["compiled_sha256"] == design["original"], path
        data = bytearray(unpack(old)[0])
        groom = repaired = 0
        if code == "C01":
            keeper(data)
        else:
            face = Surface(data, 0)
            hair = Surface(data, 1)
            repaired = fit_face(face, design, refs[design["female"]])
            finish_hair(hair, design)
            if "groom" in design:
                groom = fit_groom(face, hair, design["groom"], design["mouth"])
        new = repack(old, data)
        target = destination / path
        target.parent.mkdir(exist_ok=True, parents=True)
        target.write_bytes(new)
        for name, variant in design.get("variants", {}).items():
            source_bytes = P(name).read_bytes()
            assert hashlib.sha256(source_bytes).hexdigest() == variant["original"]
            outfit = bytearray(unpack(source_bytes)[0])
            carry_portrait(outfit, unpack(old)[0], data, variant["posed"])
            dest = destination / name
            dest.parent.mkdir(exist_ok=True, parents=True)
            dest.write_bytes(repack(source_bytes, outfit))
        text = text.replace(digest.encode(), hashlib.sha256(new).hexdigest().encode())
        print(
            code,
            "folded vertices",
            repaired,
            "groom",
            groom,
            "bytes",
            len(new) - len(old),
        )
    (destination / "data").mkdir(parents=True, exist_ok=True)
    (destination / catalog).write_bytes(text)


if __name__ == "__main__":
    if len(sys.argv) != 2 or P(sys.argv[1]).resolve() == P.cwd():
        raise SystemExit("Pass a separate output folder to fit.py")
    if not __debug__:
        raise SystemExit("Run without -O so asset compatibility checks stay active")
    main(P(sys.argv[1]))
