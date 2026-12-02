"""Bake the White Hart's winter coat into the ivory islands on its native atlas.

The Stag and Stag_Horns nodes share a material. Only the two fur tiles on the
body are painted. An overlapping UV receives the mean grain of its users and
the weakest ash stain; the healed seam requires a single point on one flank.
Run with the project's art Python (NumPy and Pillow).
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ART / "wychwood_road"))
from author_forest_hides import noise, smooth

CREATURES = ART.parent / "outputs/AshenOathTheRoadBetweenCrowns/assets_external/design_pack_v1/creatures"
SOURCE = CREATURES / "M08_White_Hart_Avatar.glb"
OUTPUT = CREATURES / "textures/M08_white_hart_coat_albedo.png"


def coat_geometry():
    raw = SOURCE.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + length])
    binary = raw[28 + length:]

    def stream(index):
        item = doc["accessors"][index]
        view = doc["bufferViews"][item["bufferView"]]
        channels = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[item["type"]]
        dtype = np.dtype({5123: "<u2", 5125: "<u4", 5126: "<f4"}[item["componentType"]])
        return np.ndarray((item["count"], channels), dtype, buffer=binary,
                          offset=view.get("byteOffset", 0) + item.get("byteOffset", 0),
                          strides=(view.get("byteStride", channels * dtype.itemsize), dtype.itemsize))

    node = next(node for node in doc["nodes"] if node["name"] == "Stag")
    body, = doc["meshes"][node["mesh"]]["primitives"]
    material = doc["materials"][body["material"]]
    texture = doc["textures"][material["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
    atlas = CREATURES / doc["images"][texture["source"]]["uri"]
    attrs = body["attributes"]
    samples = np.concatenate((stream(attrs["POSITION"]), stream(attrs["NORMAL"])), axis=1)
    return atlas, samples, stream(attrs["TEXCOORD_0"]), stream(body["indices"]).reshape(-1, 3)


def fur_samples(samples, uv, faces, width, height):
    addresses, surface = [], []
    for face in faces:
        midpoint = uv[face].mean(axis=0)
        tile = tuple(np.floor(midpoint * (4, 2)).astype(int))
        if tile not in {(0, 1), (2, 0)}:
            continue
        corners = uv[face] * (width, height) - 0.5
        a, edge, other = corners[0], corners[1] - corners[0], corners[2] - corners[0]
        determinant = edge[0] * other[1] - edge[1] * other[0]
        if abs(determinant) < 1e-7:
            continue
        left, top = np.ceil(corners.min(axis=0)).astype(int)
        right, bottom = np.floor(corners.max(axis=0)).astype(int)
        y, x = np.mgrid[top:bottom + 1, left:right + 1]
        dx, dy = x - a[0], y - a[1]
        b = (dx * other[1] - dy * other[0]) / determinant
        c = (edge[0] * dy - edge[1] * dx) / determinant
        inside = (b >= 0) & (c >= 0) & (b + c <= 1)
        addresses.append(y[inside] * width + x[inside])
        b, c = b[inside, None], c[inside, None]
        surface.append(samples[face[0]] * (1 - b - c) + samples[face[1]] * b + samples[face[2]] * c)
    return np.concatenate(addresses), np.concatenate(surface)


def comb_and_ash(surface):
    x, y, z, nx, ny, nz = surface.T
    # The head faces +Z. Nap slopes back along the ribcage, turns down the
    # forward neck, and runs vertically over the knees and hocks.
    neck = smooth(0.36, 0.90, z) * smooth(1.68, 2.25, y)
    leg = 1.0 - smooth(1.35, 1.63, y)
    cross = y + z * (0.10 + 0.09 * np.cos(z * 3.5)) + 0.05 * np.sin(x * 5)
    rib = noise(x * 70.0, cross * 106.0, z * 22.0)
    throat = noise(x * 82, y * 23, (z - 0.32 * y) * 101)
    stocking = noise((x + 0.014 * np.sin(y * 12)) * 100, y * 18, z * 91)
    grain = (rib * (1 - neck) + throat * neck) * (1 - leg) + stocking * leg
    tuft = noise(x * 26, cross * 39, z * 9)
    body = 2.1 * np.clip(ny + 0.30, 0, 1) - 2.5 * np.clip(-ny, 0, 1)
    nap = body + 12.0 * (tuft - 0.5) + 17.0 * (grain - 0.5)

    # All four hoof soles lie at .561 in this bind pose. The hind feet rise
    # slightly higher above them; the upper edge feathers into the ivory leg.
    edge = 1.13 + 0.07 * (z < -0.6) + 0.10 * (tuft - 0.5) + 0.045 * nx
    feet = (1 - smooth(0.71, edge, y)) * (0.83 + 0.17 * grain)
    belly = np.exp(-((y - 1.49) / 0.16) ** 2 - ((z + 0.49) / 0.53) ** 2)
    ash = np.maximum(feet, belly * (0.10 + 0.09 * tuft))

    # One old, tapered interruption in the left rear flank. The paler lip
    # catches light along the hair on its upper side, without a red incision.
    along = np.clip((z + 0.83) / 0.24, 0, 1)
    line_y = 1.57 + 0.13 * along + 0.022 * np.sin(np.pi * along) + 0.006 * np.sin(10 * along)
    taper = np.sin(np.pi * along) ** 0.8
    flank = smooth(0.16, 0.24, -x) * smooth(0.2, 0.75, -nx)
    core = flank * taper * np.exp(-((y - line_y) / (0.006 + 0.006 * taper)) ** 2)
    lip = flank * taper * np.exp(-((y - line_y - 0.013) / 0.012) ** 2)
    return nap, ash, lip * 13.0 - core * 46.0


def pad_edges(delta, mask, ivory):
    # Carry only the change to color out over the tiny island gutters.
    # The original atlas and all non-ivory tiles keep their own pixels.
    for _ in range(4):
        sums = np.zeros_like(delta)
        neighbors = np.zeros(mask.shape, dtype=np.uint8)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            occupied = np.roll(mask, (dy, dx), axis=(0, 1))
            sums += np.roll(delta, (dy, dx), axis=(0, 1)) * occupied[:, :, None]
            neighbors += occupied
        grow = ivory & ~mask & (neighbors > 0)
        delta[grow] = sums[grow] / neighbors[grow, None]
        mask |= grow


def main():
    source, mesh, uv, faces = coat_geometry()
    image = np.array(Image.open(source).convert("RGBA"))
    h, w = image.shape[:2]
    addresses, surface = fur_samples(mesh, uv, faces, w, h)
    nap, ash, seam = comb_and_ash(surface)
    count = np.bincount(addresses, minlength=w * h)
    unique = count[addresses] == 1
    grain = np.bincount(addresses, weights=nap + unique * seam, minlength=w * h) / np.maximum(count, 1)
    ash_depth = np.ones(w * h)
    np.minimum.at(ash_depth, addresses, ash)
    source_rgb = image[:, :, :3].reshape(-1, 3).astype(np.float32)
    delta = np.zeros_like(source_rgb)
    covered = count > 0
    base = source_rgb[covered]
    # Fade toward soft charcoal-grey around the fetlocks, retaining the donor
    # atlas's broader modeling and the narrow light streaks in the winter coat.
    stocking = (base - 196.0) * 0.53 + np.array((128, 130, 125))
    delta[covered] = (stocking - base) * ash_depth[covered, None] + grain[covered, None]
    delta = delta.reshape(h, w, 3)
    rows, cols = np.ogrid[:h, :w]
    ivory = ((cols < w // 4) & (rows >= h // 2)) | ((cols >= w // 2) & (cols < w * 3 // 4) & (rows < h // 2))
    pad_edges(delta, covered.reshape(h, w), ivory)
    image[:, :, :3] = np.clip(np.rint(source_rgb.reshape(h, w, 3) + delta), 0, 255).astype(np.uint8)
    Image.fromarray(image).save(OUTPUT, optimize=True)
    print(f"Built {OUTPUT}")


if __name__ == "__main__":
    main()
