"""Static geometry in zone space, exported by shelter_survey.gd.

A separate from-geometry clearance pass catches solid-looking trees or
masonry in a road even if the physics sweep is clear. Visual warnings are
inspected against the paired cameras before any edit to a placement.
"""
from pathlib import Path
import json
import os
import re
import numpy as np

FOLDER = Path(os.environ["AO_STUDIO"]) / "light"


def arrays(zone, limit=47):
    survey = json.loads((FOLDER / (zone + ".json")).read_bytes())
    data = (FOLDER / (zone + ".bin")).read_bytes()
    for path, key, finish, transforms in survey["items"]:
        mesh, surfaces = survey["table"][key]
        if not transforms:
            continue
        matrices = np.asarray(transforms, np.float32).reshape(-1, 4, 3)
        for offset, nv, ni, layer in surfaces:
            if not nv or (ni or nv) % 3:
                continue
            p = np.frombuffer(data, "<f4", nv * 3, offset).reshape(nv, 3)
            f = np.frombuffer(data, "<i4", ni, offset + 12 * nv) if ni else None
            for k, m in enumerate(matrices):
                q = p @ m[:3] + m[3]
                lower, upper = q.min(0), q.max(0)
                if upper[1] < .079 or lower[1] > 16 or max(lower[0], -upper[0], lower[2], -upper[2]) > limit:
                    continue
                key_path = path + ("#" + str(k) if len(matrices) > 1 else "")
                yield key_path, mesh, finish, layer, lower, upper, q, f


def narrow(t, center, half):
    """Axis-aligned box vs triangles, remaining 10 separating directions."""
    a = t - center
    c = np.roll(a, 1, axis=1) - a
    n = np.cross(c[:, 0], c[:, 1])
    keep = np.abs((a[:, 0] * n).sum(1)) <= (np.abs(n) * half).sum(1)
    for e in np.eye(3):
        axes = np.cross(c, e)
        r = (np.abs(axes) * half).sum(2)
        d = a @ axes.transpose(0, 2, 1)
        keep &= ((d.min(1) <= r) & (d.max(1) >= -r)).all(1)
    return keep


def segments(zone, radius=0.63):
    structure = json.loads((FOLDER / (zone + ".json")).read_bytes())
    rows = []
    for name, points in structure["roads"].items():
        points = np.array(points)
        assert not np.any(np.diff(points[:, 1]))
        p = points[0] - (points[1] - points[0]) * (5.6 / 6.)
        path = np.vstack((p, points))
        for i, (a, b) in enumerate(zip(path, path[1:])):
            assert a[0] == b[0] or a[2] == b[2]
            mid = (a + b) * .5
            mid[1] = 1.17
            box = .5 * np.abs(a - b) + np.array([radius, .89, radius])
            rows.append((name, i, mid - box, mid + box, mid, box))
    return rows


def crossings(zone, radius=.63):
    boxes = segments(zone, radius=radius)
    problems = []
    for part, mesh, finish, layer, lo, hi, q, f in arrays(zone):
        if lo[1] > 2.06 or hi[1] < .28:
            continue
        hits = []
        for name, i, a, b, mid, size in boxes:
            if (lo > b).any() or (hi < a).any():
                continue
            tris = (q[f] if f is not None else q).reshape(-1, 3, 3)
            masked = tris[((tris.min(1) < b) & (tris.max(1) > a)).all(1)]
            if len(masked) and narrow(masked, mid, size).any():
                hits.append([name, i])
        if hits:
            problems.append([part, layer, mesh.rsplit("/", 1)[-1], np.round((lo + hi) / 2., 2).tolist(), hits])
    return problems


if __name__ == "__main__":
    import sys
    for zone in sys.argv[1:] or [f.stem for f in FOLDER.glob("*.json")]:
        flags = crossings(zone)
        print(zone, len(flags), flush=True)
        for path, layer, mesh, pos, hits in flags[:16]:
            print("    ", path[-70:], layer, round(pos[0], 1), round(pos[2], 1), str(hits))
