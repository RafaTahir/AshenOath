"""Draw the journal plate from the original skinned Stalker and fitted closed lid.

Run through launch-ashenoath.sh with the art environment's Python. Godot reads
the finished socket ArrayMesh as data. The drawing itself is made with NumPy
and Pillow, in orthographic bind-space on paper, without a game or render pass.
"""
import json
import math
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
M02 = GAME / "assets_external/design_pack_v1/creatures/M02_Wychwood_Stalker.glb"
OUT = GAME / "assets/characters/wychwood_hunters/stalker_field_sketch.png"
W, H = 1160, 772
SCALE = W / .836
SEED = 735193
HEAD_JOINTS = {"Neck", "Head", "Jaw1", "Jaw2", "Tongue"}


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# +X is the closed side. Looking in from here puts the real muzzle on the
# left of the paper. A little nose and forehead remain in view.
VIEW = unit(np.array([1., .057, .142]))
ACROSS = unit(np.cross([0., 1., 0.], VIEW))
UP = unit(np.cross(VIEW, ACROSS))
CENTER = np.array([.01, 1.375, .377])


def project(points):
    offsets = points - CENTER
    return np.column_stack((W / 2 + offsets @ ACROSS * SCALE,
                            H / 2 - offsets @ UP * SCALE,
                            offsets @ VIEW))


def body_source():
    data = M02.read_bytes()
    length, = struct.unpack_from("<I", data, 12)
    document = json.loads(data[20:20 + length])
    binary = data[28 + length:]

    def accessor(index):
        a = document["accessors"][index]
        buf = document["bufferViews"][a["bufferView"]]
        dtype = np.dtype({5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]])
        columns = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        offset = buf.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = buf.get("byteStride", dtype.itemsize * columns)
        return np.ndarray((a["count"], columns), buffer=binary, offset=offset,
                          strides=(stride, dtype.itemsize), dtype=dtype)

    body = next(n for n in document["nodes"] if n.get("name") == "Body_lod0")
    surface, = document["meshes"][body["mesh"]]["primitives"]
    material = document["materials"][surface["material"]]
    attrs = surface["attributes"]
    p, n, uv, joints, weights = [accessor(attrs[k]) for k in (
        "POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")]
    names = [document["nodes"][idx]["name"] for idx in document["skins"][body["skin"]]["joints"]]
    head_amount = (np.isin(joints, [i for i, name in enumerate(names) if name in HEAD_JOINTS]) * weights).sum(axis=1)
    triangles = accessor(surface["indices"]).reshape(-1, 3)
    # Retain the full lower jaw. Only the neck studies trail off at the right;
    # the creature's outer shoulder plate and its forearms are out of this study.
    triangles = triangles[head_amount[triangles].max(axis=1) > .16]

    def texture(reference):
        image = document["textures"][reference["index"]]["source"]
        path = M02.parent / document["images"][image]["uri"]
        return np.asarray(Image.open(path).convert("RGB"))

    return dict(p=p, n=n, uv=uv, tri=triangles,
                diffuse=texture(material["pbrMetallicRoughness"]["baseColorTexture"]),
                normal_map=texture(material["normalTexture"]),
                normal_strength=material["normalTexture"]["scale"])


def socket_source(directory):
    out = directory / "socket.json"
    subprocess.run([shutil.which("godot") or "godot", "--headless", "--audio-driver", "Dummy",
                    "--path", str(GAME), "--script", str(HERE / "read_fitted_socket.gd"),
                    "--", str(out)], check=True)
    return json.loads(out.read_text())


def sample(picture, uv):
    h, w = picture.shape[:2]
    xy = (uv % 1.) * (w, h) - .5
    col, row = np.floor(xy).astype(int).T
    a, b = (xy - np.floor(xy)).T[:, :, None]
    p00, p10 = picture[row % h, col % w], picture[row % h, (col + 1) % w]
    p01, p11 = picture[(row + 1) % h, col % w], picture[(row + 1) % h, (col + 1) % w]
    return ((p00 * (1 - a) + p10 * a) * (1 - b) + (p01 * (1 - a) + p11 * a) * b) / 255.


class Study:
    def __init__(self):
        self.depth = np.full((H, W), -1.e3, dtype=np.float32)
        self.normal = np.zeros((H, W, 3), dtype=np.float32)
        self.value = np.zeros((H, W), dtype=np.float32)
        self.z = np.zeros((H, W), dtype=np.float32)
        self.y = np.zeros((H, W), dtype=np.float32)
        self.part = np.zeros((H, W), np.uint8)
        self.closed_crease = np.zeros((H, W), np.float32)
        self.nap = np.zeros((H, W), np.float32)

    def lay(self, p, n, tri, tag, colors=None, uv=None, diffuse=None, normal_map=None, normal_strength=0.):
        projected = project(p)
        luma = np.array([.262, .567, .171])
        for indices in tri:
            xy = projected[indices, :2]
            low = np.maximum(np.floor(xy.min(axis=0)).astype(int), (0, 0))
            high = np.minimum(np.ceil(xy.max(axis=0)).astype(int), (W - 1, H - 1))
            if np.any(high < low):
                continue
            e1, e2 = xy[1] - xy[0], xy[2] - xy[0]
            determinant = e1[0] * e2[1] - e1[1] * e2[0]
            if abs(determinant) < .0001:
                continue
            yy, xx = np.mgrid[low[1]:high[1] + 1, low[0]:high[0] + 1]
            dx, dy = xx + .5 - xy[0, 0], yy + .5 - xy[0, 1]
            b = (dx * e2[1] - dy * e2[0]) / determinant
            c = (e1[0] * dy - e1[1] * dx) / determinant
            weights = np.stack((1. - b - c, b, c), axis=-1)
            depth = weights @ projected[indices, 2]
            # Submillimetre allowance for the fitted folds bedded into the hide.
            visible = (weights.min(axis=-1) >= -.00001) & (depth + (.00008 if tag > 1 else 0) >= self.depth[yy, xx])
            if not visible.any():
                continue
            x, y, mix = xx[visible], yy[visible], weights[visible]
            normal = unit(mix @ n[indices])
            if diffuse is not None:
                texels = mix @ uv[indices]
                rgb = sample(diffuse, texels)
                dp1, dp2 = p[indices[1]] - p[indices[0]], p[indices[2]] - p[indices[0]]
                du1, du2 = uv[indices[1]] - uv[indices[0]], uv[indices[2]] - uv[indices[0]]
                det = du1[0] * du2[1] - du1[1] * du2[0]
                if abs(det) > 1.e-8:
                    tangent = unit((dp1 * du2[1] - dp2 * du1[1]) / det)
                    bitangent = unit((dp2 * du1[0] - dp1 * du2[0]) / det)
                    bump = sample(normal_map, texels) * 2 - 1
                    normal = unit(normal + normal_strength * (bump[:, :1] * tangent + bump[:, 1:2] * bitangent))
            elif colors is not None:
                rgb = mix @ colors[indices, :3]
            else:
                rgb = np.full((len(x), 3), .42)
            light = rgb @ luma
            if colors is not None:
                alpha = (mix @ colors[indices, 3]).clip(0., 1.)
                if tag == 2:
                    # Only the healed keratin in ClosedSocketFolds is pale.
                    # Most of that same native surface is ordinary hide.
                    self.closed_crease[y, x] = alpha * ramp(.38, .67, light)
                else:
                    self.nap[y, x] = alpha
                self.value[y, x] = self.value[y, x] * (1. - alpha) + light * alpha
                self.normal[y, x] = unit(self.normal[y, x] * (1. - alpha[:, None]) + normal * alpha[:, None])
            else:
                self.value[y, x] = light
                self.normal[y, x] = normal
            self.depth[y, x] = depth[visible]
            self.z[y, x] = mix @ p[indices, 2]
            self.y[y, x] = mix @ p[indices, 1]
            self.part[y, x] = tag


def ramp(a, b, value):
    v = np.clip((value - a) / (b - a), 0, 1)
    return v * v * (3. - 2. * v)


def gray(values):
    return Image.fromarray(np.uint8(np.clip(values, 0., 1.) * 255 + .5), "L")


def blur(values, r):
    return np.asarray(gray(values).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255.


def coarse_noise(rng, interval, width=W, height=H):
    noise = rng.uniform(0, 255, (height // interval + 2, width // interval + 2)).astype(np.uint8)
    return np.asarray(Image.fromarray(noise).resize((width, height), Image.Resampling.BICUBIC),
                      dtype=np.float32) / 255. - .5


def hatching(rng, shade, nx, ny, skin, cross):
    # A sparse second pass changes direction in the deep returns. Each actual
    # stroke has a short dry end, two pressure changes and a slightly bowed shaft.
    sheet = Image.new("L", (W, H))
    pencil = ImageDraw.Draw(sheet)
    for _ in range(16800 if not cross else 9400):
        x, y = rng.integers((1, 1), (W - 1, H - 1))
        tone = shade[y, x]
        strength = ramp(.16 if not cross else .51, .80 if not cross else .90, tone)
        if not skin[y, x] or rng.random() > strength * (.76 if not cross else .70):
            continue
        angle = -.30 + .47 * nx[y, x] - .28 * ny[y, x] + rng.normal(0., .085)
        if cross:
            angle += 1.12
        length = rng.uniform(7., 27. if not cross else 17.) * (.8 + .54 * strength)
        dx, dy = math.cos(angle) * length, math.sin(angle) * length
        jitter = rng.normal(0., .58)
        pt = [(x + dx * t, y + dy * t + math.sin(t * math.pi) * jitter) for t in (0., .18, .48, .79, 1.)]
        pressure = int(rng.uniform(81., 175.) * (.41 + .59 * strength))
        pencil.line(pt[:2], fill=int(pressure * .54), width=1)
        pencil.line(pt[1:4], fill=pressure, width=2 if length > 22 and not cross else 1)
        pencil.line(pt[3:], fill=int(pressure * .46), width=1)
    return np.asarray(sheet, dtype=np.float32) / 255.


def charcoal(s):
    rng = np.random.default_rng(SEED)
    skin = s.part != 0
    xnormal, ynormal = s.normal @ ACROSS, s.normal @ UP
    cover = skin.astype(np.float32)
    broad = coarse_noise(rng, 59)
    paper = coarse_noise(rng, 23)
    crumb = coarse_noise(rng, 3)
    grain = rng.normal(0., .17, (H, W))
    # Let the shoulder and back of the neck dissolve rather than cutting a
    # straight specimen boundary. Keep every edge of the muzzle and brow.
    tail = ramp(.015, .252, s.z + (s.y - 1.42) * .18 + .029 * broad + .010 * paper)
    fade = cover * tail
    lambert = np.clip(s.normal @ unit(np.array([.50, .80, .42])), -.35, 1.)
    native = s.value[skin & (s.part == 1)]
    low, high = np.percentile(native, [3, 96])
    coat = np.clip((s.value - low) / max(high - low, .1), 0., 1.)
    shade = np.clip(.21 + .43 * (1. - lambert) + .36 * (1. - coat), .06, .92)
    shade = shade * .78 + blur(shade, 1.45) * .22
    # Recesses and turns of the real hide determine the interior contour.
    edge = np.maximum(blur(shade, 3.1) - blur(shade, .65), 0.)
    n_edge = np.maximum(blur((ynormal + 1.) * .5, 2.7) - (ynormal + 1.) * .5, 0.)
    d = np.where(skin, (s.depth + .42) / .90, 0.)
    depth_edge = np.maximum(blur(d, 3.0) - d, 0.)
    rim = np.clip((blur(cover, 2.05) - .03) * 3.0, 0., 1.) * (1. - cover)
    rim += np.clip((1. - blur(cover, 2.05)) * 1.68, 0., 1.) * cover
    laid = np.clip(.81 * shade ** 1.55 + 1.3 * edge + .95 * n_edge + 1.04 * depth_edge, .0, .92)
    rub = (.82 + .24 * broad + .17 * crumb + .15 * grain)
    graphite = laid * rub
    graphite += .51 * hatching(rng, shade, xnormal, ynormal, skin, False)
    graphite += .34 * hatching(rng, shade, xnormal, ynormal, skin, True)
    graphite += .11 * np.maximum(.0, paper - .09) * shade
    # The fitted seam/hair/folds receive their own pencils, still under the
    # native depth test. The narrow pale break remains paper; no eye is drawn.
    pale = s.closed_crease
    hair = s.nap
    graphite = graphite * (1. - .86 * pale) + .02 * pale
    graphite += hair * (.12 + .11 * shade)
    edge_catch = np.maximum(blur(pale, 1.2) - pale, 0.) * (s.part > 1)
    graphite += edge_catch * .42
    graphite = np.clip(graphite, .0, .94) * fade
    graphite += rim * np.minimum(1., blur(fade, 2.) + .18 * cover * tail) * (.36 + .17 * paper + .26 * grain)
    # Bare fibers, rubbed areas, and very low-pressure soft drag outside the line.
    graphite += .033 * blur(fade * shade, 5.9) * (1 - cover)
    graphite += .019 + .020 * paper + .018 * grain + .019 * crumb + .009 * broad
    page = gray(graphite).convert("P")
    # One continuous paper-to-charcoal ramp keeps the portable page compact.
    palette = []
    for i in range(256):
        t = i / 255
        for base, dry, dark in ((241, 139, 36), (231, 124, 33), (209, 101, 30)):
            pigment = base * (1 - t) ** 2 + 2 * dry * t * (1 - t) + dark * t * t
            palette.append(round(pigment))
    page.putpalette(palette)
    return page


def main():
    with tempfile.TemporaryDirectory(prefix="stalker-charcoal-") as directory:
        fitted = socket_source(Path(directory))
        study = Study()
        study.lay(**body_source(), tag=1)
        for section in fitted:
            tag = {"ClosedSocketFolds": 2, "SweptCheekNap": 4}[section["name"]]
            colors = np.asarray(section["colors"])
            study.lay(np.asarray(section["points"]), np.asarray(section["normals"]),
                      np.asarray(section["indices"]).reshape(-1, 3), tag, colors if colors.size else None)
        OUT.parent.mkdir(parents=True, exist_ok=True)
        charcoal(study).save(OUT, optimize=True)
        print("Drew the bound M02 Stalker in charcoal at", OUT)


if __name__ == "__main__":
    main()
