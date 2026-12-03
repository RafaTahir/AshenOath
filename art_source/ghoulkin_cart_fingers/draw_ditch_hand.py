"""Draw the ditch Ghoulkin's five-digit right hand and its two additional hinges.

The first drawing uses the original palm, retained nails, iron and reshaped
index and middle fingers. The second is a second impression of those same two
fingers at the gathered end of their native strike. Run with the art Python.
"""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(HERE.parent / "stalker_field_sketch"))
from make_study import W, H, unit, blur, coarse_noise, hatching

OUTPUT = GAME / "assets/characters/wychwood_hunters/ditch_hand_study.png"


def draw(parts, bounds, view, tilt, field):
    view = unit(np.array(view))
    right = unit(np.array([-1., 0., 0.]) + view * view[0])
    up = unit(np.cross(view, right))
    right, up = (right * np.cos(tilt) - up * np.sin(tilt),
                 right * np.sin(tilt) + up * np.cos(tilt))
    basis = np.stack((right, -up, view), axis=1)
    positions = np.vstack([part["p"] for _, part in parts]) @ basis
    lo, hi = positions.min(axis=0), positions.max(axis=0)
    left, top, width, height = bounds
    scale = min(width / (hi[0]-lo[0]), height / (hi[1]-lo[1]))
    center = np.array([left + .5*width, top + .5*height])
    depth, kind, relief, lateral, light = field
    for name, part in parts:
        vertices = np.asarray(part["p"]) @ basis
        xy = (vertices[:, :2] - (hi[:2] + lo[:2])*.5)*scale + center
        normals = np.asarray(part["n"]) @ basis
        material = 2 if name.startswith("iron") else 1
        for ids in np.asarray(part["i"]).reshape(-1, 3):
            coords = xy[ids]
            p0 = np.maximum(np.floor(coords.min(axis=0)).astype(int), 0)
            p1 = np.minimum(np.ceil(coords.max(axis=0)).astype(int), [W - 1, H - 1])
            if np.any(p0 > p1):
                continue
            a, b = coords[1:] - coords[0]
            det = a[0]*b[1] - a[1]*b[0]
            if abs(det) < .003:
                continue
            y, x = np.mgrid[p0[1]:p1[1]+1, p0[0]:p1[0]+1]
            dx, dy = x + .5 - coords[0, 0], y + .5 - coords[0, 1]
            u, v = (b[1]*dx-b[0]*dy)/det, (a[0]*dy-a[1]*dx)/det
            weights = np.stack((1-u-v, u, v), axis=-1)
            z = weights @ vertices[ids, 2]
            hit = (weights.min(axis=-1) >= 0.) & (z >= depth[y, x])
            if not hit.any():
                continue
            y, x, w = y[hit], x[hit], weights[hit]
            n = unit(w @ normals[ids])
            depth[y, x] = z[hit]
            kind[y, x] = material
            relief[y, x] = n[:, 2]
            lateral[y, x] = n[:, 0]
            light[y, x] = n @ [-.45, -.56, .69]


def illustrate(parts):
    shape = (H, W)
    depth = np.full(shape, -np.inf, np.float32)
    kind, relief, lateral, light = (np.zeros(shape, np.float32) for _ in range(4))
    field = depth, kind, relief, lateral, light
    hand = [(k, v) for k, v in parts.items() if k not in ("gather", "fingertip") and len(v["p"])]
    draw(hand, (39, 70, 681, 620), [-.10, .94, -.32], .39, field)
    draw([("gather", parts["gather"])], (764, 75, 353, 345), [-.12, .62, -.78], .62, field)
    draw([("pad", parts["fingertip"]), ("nail", parts["nail"])],
         (789, 459, 285, 220), [-.36, .89, -.27], -.19, field)
    rng = np.random.default_rng(76949)
    cover = (kind > 0).astype(np.float32)
    iron = (kind == 2).astype(np.float32)
    # Dry-point hatching turns with the forms. The same graphite records the
    # iron lap and peened fastener; a separate oxide wash stays on the iron.
    shadow = np.clip(.37 - .43*light + .30*(1. - np.abs(relief)), 0., 1.)*cover
    xedge = np.abs(lateral - np.roll(lateral, 2, axis=1))
    yedge = np.abs(relief - np.roll(relief, 2, axis=0))
    creases = np.clip(.47*xedge + .65*yedge, 0., 1.)*cover
    edge = np.clip(cover - blur(cover, 2.2), 0., 1.)
    paper = coarse_noise(rng, 47)
    fiber = coarse_noise(rng, 3)
    grain = rng.normal(0., .70, shape)
    pencil = .18*shadow + .27*shadow**2 + .64*edge + .64*creases
    pencil += .55*hatching(rng, shadow, lateral, relief, kind > 0, False)
    pencil += .27*hatching(rng, shadow, lateral, relief, kind > 0, True)
    pencil *= 1. + .15*fiber + .065*grain
    rust = iron*(.35 + .12*paper + .11*grain)
    graphite = np.clip(pencil, 0., .98)[..., None]
    sheet = np.array([241., 232., 210.]) + (4.*paper + 3.*fiber + 1.8*grain)[..., None]
    pigment = sheet - graphite*[173., 163., 147.] - rust[..., None]*[54., 96., 112.]
    return Image.fromarray(np.uint8(np.clip(pigment, 0., 255.))).quantize(colors=112, dither=Image.Dither.NONE)


def main():
    with tempfile.TemporaryDirectory(prefix="ditch-ghoulkin-ink-") as directory:
        source = Path(directory) / "hand.json"
        subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
                        "--script", str(HERE / "read_study_hand.gd"), "--", str(source)], check=True)
        illustrate(json.loads(source.read_text())).save(OUTPUT, optimize=True)
        print("Drew the Broken Cart hand in two poses:", OUTPUT.name)


if __name__ == "__main__":
    main()
