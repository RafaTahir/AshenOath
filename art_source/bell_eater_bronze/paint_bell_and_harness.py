"""Paint the retained Bell Eater's struck bronze and load-bearing leather.

The open shell, striker ball and shank use the same bronze tile. Read the lip
from the shell's actual vertices and the two harness seats from the leather.
Only the two GD material recipes change at runtime. The skinned fight clips
and all of the native normal and metallic-roughness maps remain authoritative.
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
SOURCE = CREATURES / "M05_Bell_Eater.glb"


def materials():
    raw = SOURCE.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + length])
    binary = raw[28 + length:]

    def read(index):
        attr = doc["accessors"][index]
        view = doc["bufferViews"][attr["bufferView"]]
        channels = {"VEC2": 2, "VEC3": 3}[attr["type"]]
        return np.ndarray((attr["count"], channels), "<f4", buffer=binary,
                          offset=view.get("byteOffset", 0) + attr.get("byteOffset", 0),
                          strides=(view.get("byteStride", channels * 4), 4))

    result = {}
    node = next(n for n in doc["nodes"] if n.get("name") == "M05_Connected_Anatomy_SkinnedAssembly")
    for part in doc["meshes"][node["mesh"]]["primitives"]:
        material = doc["materials"][part["material"]]
        if material["name"] not in ("M05_Bronze", "M05_Harness"):
            continue
        texture = doc["textures"][material["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
        source = CREATURES / doc["images"][texture["source"]]["uri"]
        result[material["name"]] = (read(part["attributes"]["POSITION"]),
                                    read(part["attributes"]["TEXCOORD_0"]), source)
    return result


def bell_pattern(part, harness):
    pos, texcoords, source = part
    lo = texcoords.min(axis=0)
    span = texcoords.max(axis=0) - lo
    uv = (texcoords - lo) / span
    center = (pos.min(axis=0) + pos.max(axis=0)) * 0.5
    radius = np.hypot(pos[:, 0] - center[0], pos[:, 2] - center[2])
    rim = (uv[:, 1] > 0.999) & (radius > radius.max() * 0.75)
    knots, lookup = np.unique(uv[rim, 0].round(5), return_inverse=True)
    lip = np.full(len(knots), np.inf)
    np.minimum.at(lip, lookup, pos[rim, 1])
    bites = lip - lip.min()

    # The end of each actual breast strap fixes a runoff channel on the bell.
    strap, strap_uv, _ = harness
    ends = strap[strap_uv[:, 1] > 0.99]
    seats = []
    for side in (-1, 1):
        seat = ends[(ends[:, 0] - center[0]) * side > 0].mean(axis=0) - center
        seats.append((-np.arctan2(seat[2], seat[0]) / (2 * np.pi)) % 1.0)

    source_image = Image.open(source).convert("RGB").resize((1024, 512), Image.Resampling.BICUBIC)
    image = np.full((512, 1024, 3), (107, 81, 51), dtype=np.uint8)
    # The original triangle UVs occupy only this cell. Extend the edge colors
    # into its gutter to avoid seams under normal mipmapping.
    width = int(np.ceil((lo[0] + span[0]) * image.shape[1])) + 7
    height = int(np.ceil((lo[1] + span[1]) * image.shape[0])) + 7
    y, x = np.mgrid[:height, :width]
    u = np.clip(((x + 0.5) / image.shape[1] - lo[0]) / span[0], 0.0, 1.0)
    v = np.clip(((y + 0.5) / image.shape[0] - lo[1]) / span[1], 0.0, 1.0)
    theta = 2 * np.pi * u
    c, s = np.cos(theta), np.sin(theta)
    cast = noise(10 * c, 10 * s, 12 * v)
    grain = noise(70 * c + 3, 70 * s, 98 * v)
    run = noise(15 * c, 15 * s, 3 * v + 9)
    chips = np.interp(u, knots, bites) / max(0.001, bites.max())

    def blend(a, b, amount):
        return a + (b - a) * np.clip(amount, 0, 1)[..., None]

    # Receding, green-black waist and warm, broad sound bow above the mouth.
    shoulder = np.array((107, 81, 51))
    bronze = np.array((128, 91, 53))
    color = blend(shoulder, bronze, smooth(0.43, 0.75, v))
    copper_salts = np.array((54, 79, 66))
    waist = np.exp(-((v - 0.43) / 0.21) ** 2)
    runoff = np.zeros_like(u)
    for mount in seats:
        centerline = mount + 0.011 * np.sin(4.0 * v) + 0.007 * (run - 0.5)
        distance = np.abs((u - centerline + 0.5) % 1.0 - 0.5)
        runoff += np.exp(-(distance / (0.034 + 0.022 * v)) ** 2) * (1 - smooth(0.63, 0.85, v))
    oxide = np.clip(0.21 + 0.44 * waist + 0.54 * runoff + 0.24 * (run - 0.5), 0, 0.93)
    color = blend(color, copper_salts, oxide)
    # Two unequal strikes in the existing profile: the narrow shoulder collar
    # and the heavy sound bow. Sparing the dull strip between them lets the
    # lower ring read as one mass as its angle changes with the pelvis.
    collar = np.exp(-((v - 0.205) / 0.021) ** 2)
    color = blend(color, np.array((155, 117, 70)), collar * (0.55 + 0.22 * cast))
    sound_bow = smooth(0.69 + 0.026 * (run - 0.5), 0.79, v) * (1 - smooth(0.87, 0.925, v))
    color = blend(color, np.array((172, 128, 76)), sound_bow * (0.80 + 0.15 * cast))
    # The mouth is worn most at the front-facing bites that already interrupt
    # the mesh. The shared striker tile also takes a bright contact at its toe.
    edge = smooth(0.928 - 0.060 * chips, 0.989 - 0.033 * chips, v)
    toe = (1 - smooth(0.0, 0.055, v)) * (0.50 + 0.22 * cast)
    color = blend(color, np.array((189, 147, 93)), np.maximum(toe, edge * (0.64 + 0.34 * chips)))
    pits = smooth(0.73, 0.93, grain) * (0.35 + oxide) * (1.0 - 0.65 * edge)
    retained = np.asarray(source_image.crop((0, 0, width, height))).mean(axis=2)
    color += (9.5 * (cast - 0.5) + 5.5 * (grain - 0.5) - 16 * pits
              + 0.18 * (retained - retained.mean()))[..., None]
    image[:height, :width] = np.clip(np.rint(color), 0, 255).astype(np.uint8)
    return Image.fromarray(image)


def strap_pattern(part):
    _, _, source = part
    original = np.asarray(Image.open(source).convert("L").resize((128, 512), Image.Resampling.BICUBIC))
    y, x = np.mgrid[:512, :128]
    across, along = (x + 0.5) / 128, (y + 0.5) / 512
    edge = np.minimum(across, 1.0 - across)
    hide = noise(across * 13.0 + 5, along * 115.0, along * 4.2)
    stains = noise(across * 3.0, along * 17.0, along * 4.0)
    # The lighter leather is exposed on the folded sides and over the actual
    # shoulder bend. The belt's flats against the clay body stay dark enough
    # to separate the load line from its hardware.
    grain = 7.5 * (hide - 0.5) + 9.0 * (stains - 0.5) + 0.32 * (original.astype(float) - original.mean())
    turn = np.exp(-((along - 0.51) / 0.115) ** 2)
    flex = np.cos(2 * np.pi * along * 35 + np.sin(across * 7) + 0.8 * stains)
    color = np.array((67, 47, 32)) + (grain - 3.8 * turn * flex)[..., None]
    folded = (1 - smooth(0.045, 0.15, edge)) * (0.60 + 0.24 * turn + 0.13 * hide)
    color += (np.array((126, 99, 66)) - color) * folded[..., None]
    crease = np.exp(-((edge - 0.18) / 0.020) ** 2)
    color *= (1 - 0.20 * crease)[..., None]
    return Image.fromarray(np.clip(np.rint(color), 0, 255).astype(np.uint8))


if __name__ == "__main__":
    pieces = materials()
    leather = pieces["M05_Harness"]
    for name, finish in (
        ("M05_bell_struck_bronze_albedo.png", bell_pattern(pieces["M05_Bronze"], leather)),
        ("M05_bell_load_straps_albedo.png", strap_pattern(leather)),
    ):
        output = CREATURES / "textures" / name
        finish.save(output, optimize=True)
        print(f"Built {output}")
