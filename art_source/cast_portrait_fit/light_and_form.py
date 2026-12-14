"""Dressed character pass. Run from the game root on the e5796e7 cast.
Keep the profile fits, sculpt the cheek and orbital planes in bind space, and
transfer the revised head into existing gear and narrative poses.
"""

import json, hashlib, sys, struct, re
from pathlib import Path as P
import numpy as np
from fit import Surface, unpack, repack, carry_portrait

# Cheek setback, jaw inset, chin advance, eye exposure, complexion and hair loft.
# Distances in millimetres, measurements relative to each subject's eyelids.
DESIGN = {
    "P01": (4, 1, 2, 0.95, 0.67, 0),  # Kael
    "C02": (1, -1, 1, 1.1, 0.56, 1),  # Rook
    "C03": (4, 1, 1, 1.0, 0.64, 3),  # Mira
    "C04": (12, 5, 2, 1.1, 0.75, 0),  # Tor
    "C05": (0, -2, 2, 0.8, 0.55, 0),  # Elna
    "C06": (1, 0, 1, 1.0, 0.55, 2),  # Toma
    "C07": (10, 3, 3, 1.3, 0.95, 5),  # Senn
    "C08": (4, 1, 2, 0.95, 0.64, 4),  # Edric
    "C09": (4, 0, 1, 0.95, 0.58, 1),  # Vale
    "C10": (10, 6, 3, 0.95, 0.92, 4),  # Merrow
    "C11": (11, 7, 1, 1.2, 0.72, 1),  # Nessa
    "C12": (6, 2, 1, 1.05, 0.63, 0),  # Nera
}


def bell(p, w):
    return np.exp(-np.square(p / w))


def ramp(x):
    t = np.clip(x, 0, 1)
    return t * t * (3 - 2 * t)


def tint(s, rgb):
    s.tint[:, :3] = np.rint(
        np.clip(s.tint[:, :3].astype(float) * np.clip(rgb, 0.38, 1.38), 0, 255)
    )


def sculpt(d, c):
    face, hair = Surface(d, 0), Surface(d, 1)
    cheek, jaw, chin, lids, colour, loft = DESIGN[c]
    eyes = face.uv[:, 1] > 0.52
    eye = face.v[eyes & (face.v[:, 0] > 0)].mean(0) * 1000
    mouth = eye[1] - (77 if eye[1] > 1670 else 78)

    def move(s, beard=False):
        x, y, z = s.v.T.astype(float) * 1000
        X = np.abs(x)
        front = ramp((z - 6) / 43)
        cheek_map = (
            bell(X - 54, 24) * bell(y - mouth - 9, 33) * front * ramp((X - 23) / 25)
        )
        jaw_map = bell(X - 50, 28) * bell(y - mouth + 13, 30) * ramp((z + 16) / 44)
        chin_map = bell(X, 23) * bell(y - mouth + 30, 15) * front
        brow_map = bell(X - eye[0], 25) * bell(y - eye[1] - 16, 11) * front
        corner = bell(X - 22, 9) * bell(y - mouth, 10) * front
        shape = np.zeros_like(s.v)
        shape[:, 0] = -np.sign(x) * jaw * jaw_map
        shape[:, 2] = -cheek * cheek_map + chin * chin_map
        shape[:, 1] = (0.65 if c in ("C02", "C03", "C06", "C11") else -0.22) * corner
        if beard:
            # No changes to equipment or the temple/brow joints.
            shape[(y < mouth - 24) | (y > mouth + 35) | (z < 43)] = 0
        else:
            shape[eyes] = 0
            shape[:, 2] += brow_map * 0.8
            # Tuck the neck inside the collar and soften the lower neck seam.
            base = ramp((mouth - y - 45) / 26) * ramp((68 - X) / 18)
            shape[:, 0] -= 0.025 * base * x
            shape[:, 2] -= 0.025 * base * (z + 18)
            # Descend below the top edges of the shirts, including the high
            # back of the collar where the open neck used to be visible.
            shape[:, 1] -= base * (29 if eye[1] > 1670 else 20)
            shape[:, 2] += base * (5 if eye[1] > 1670 else 6)
            # A second, flared loop in the old nape projects past the
            # shoulders. Ease this ring back into the trapezius.
            width = (53 if eye[1] > 1670 else 49) + ramp((y - mouth + 31) / 67) * 25
            radius = np.sqrt(x * x + (z + 24) ** 2)
            band = ramp((mouth + 31 - y) / 30) * ramp((y - mouth + 73) / 12)
            taper = (
                ramp((22 - z) / 32)
                * band
                * np.clip(1 - width / np.maximum(radius, 1), 0, 0.58)
            )
            shape[:, 0] -= taper * x
            shape[:, 2] -= taper * (z + 24)
            shape[:, 1] -= taper * 4
        selected = np.abs(shape).max(1) > 0.045
        s.v[selected] += shape[selected] * 0.001
        if not beard:
            s.normals(selected)

    move(face)
    if c in ("P01", "C04", "C06", "C08", "C10"):
        move(hair, True)
    x, y, z = face.v.T * 1000
    x = abs(x)
    mask = ramp((z - 38) / 24) * (~eyes)
    socket = bell(x - eye[0], 19) * bell(y - eye[1] - 5, 10) * mask
    eyelid = bell(x - eye[0], 16) * bell(y - eye[1] + 6, 5) * mask
    cheekbone = bell(x - 49, 22) * bell(y - eye[1] + 28, 17) * mask
    lip = bell(x, 24) * bell(y - mouth, 6) * mask
    under = bell(x, 17) * bell(y - mouth + 13, 7) * mask
    nostril = bell(x - 9, 8) * bell(y - mouth - 23, 4) * mask
    ear = ramp((x - 65) / 13) * bell(y - eye[1] + 14, 29)
    neck = ramp((mouth - y - 32) / 31)
    pigment = np.outer((socket + 0.50 * eyelid) * lids, [0.18, 0.23, 0.21])
    pigment += np.outer(cheekbone * colour + ear * 0.85, [0.02, 0.12, 0.115])
    pigment += np.outer(lip, [0.065, 0.185, 0.145])
    pigment += np.outer(under + 0.90 * nostril, [0.14, 0.19, 0.18])
    pigment += np.outer(neck, [0.17, 0.215, 0.225])
    pigment[eyes] = 0
    tint(face, 1 - pigment)
    x, y, z = hair.v.T * 1000
    brow = np.isin(hair.skin[:, 0], [55, 56])
    hairline = ramp((y - eye[1] - 15) / 52) * (~brow)
    hair.v[:, 1] += loft * 0.001 * hairline * (1 + 0.32 * np.sin(x * 0.04))
    root = bell(y - eye[1] - 38, 32) * ramp((y - eye[1] + 10) / 25)
    light = 0.085 * np.sin(x * 0.38 + y * 0.093 + z * 0.19) + 0.055 * np.cos(
        x * 0.17 - z * 0.20
    )
    tone = 1.0 - 0.31 * root + hairline * light
    tone[brow] = 0.58 if c in ("C05", "C07", "C09") else 0.79
    tint(hair, np.outer(tone, [1.0, 0.99, 0.99]))
    if loft:
        hair.normals(hairline > 0.01)


def anwen(data):
    face = Surface(data, 2)
    x, y, z = face.v.T * 1000
    X = np.abs(x)
    front = ramp((z - 63) / 29)
    crease = bell(y - 1689, 4.5) * bell(X - 31, 21) * front
    lid = bell(y - 1670, 13) * bell(X - 31, 18) * front
    cheeks = bell(y - 1638, 24) * bell(X - 44, 19) * front
    under = bell(y - 1575, 14) * bell(X, 18) * front
    neck = ramp((1560 - y) / 34)
    # Fade the rear neck continuously into the roots.
    root = bell(y - 1624, 41) * ramp((-z - 14) / 24)
    tint(
        face,
        1
        - np.outer(root, [0.23, 0.25, 0.25])
        - np.outer(crease, [0.4, 0.43, 0.45])
        - np.outer(lid, [0.12, 0.19, 0.17])
        - np.outer(cheeks, [0.01, 0.10, 0.09])
        - np.outer(under, [0.14, 0.17, 0.16])
        - np.outer(neck, [0.2, 0.23, 0.23]),
    )
    # Bring the two fine brow strips clear of the forehead at their middle.
    start = list(re.finditer(b"vertex_data\0\x1f\0\0\0", data))[3].end()
    v = np.frombuffer(data, "<3f", 686, start + 4)
    v[:, 2] += 0.00115 * bell(abs(v[:, 0]) - 0.030, 0.022)
    v[:, 1] = 1.689 + (v[:, 1] - 1.689) * 1.17
    face.v[:, 0] *= 1 - 0.042 * ramp((1513 - y) / 35)
    face.v[:, 2] -= 0.0016 * cheeks
    # The atlas has a dark double piping detail across three neck islands.
    # Keep the face, scalp and ear islands fixed. Bring only the collar end
    # of each affected island into the adjacent clean skin on the same map.
    islands = np.arange(len(face.v))
    for _ in range(135):
        np.minimum.at(islands, face.tri, islands[face.tri].min(1)[:, None])
    for island, count, center, depth in [
        (225, 587, (205, 416), 1580),
        (31, 273, (312, 232), 1585),
        (124, 212, (24, 299), 1631),
    ]:
        chosen = islands == island
        assert chosen.sum() == count
        uv = face.uv[chosen] * 512
        clean = np.array(center) + np.column_stack(
            ((uv[:, 0] - center[0]) * 0.13, (uv[:, 1] - center[1]) * 0.15)
        )
        amount = ramp((depth + 17 - y[chosen]) / 24)[:, None]
        if island == 124:
            clean[:, 0] = 24 + 0.12 * (uv[:, 0] - 45)
            clean[:, 1] = 250 + 0.15 * (uv[:, 1] - 311)
        if island == 225:
            clean[:, 1] = 420 + 0.065 * (uv[:, 1] - 410)
        if island == 124:
            # Preserve the roots behind the ears and avoid triangular gaps in
            # the hair island when interpolating from the back of the neck.
            original = uv.copy()
            original[:, 0] = 46 + 0.42 * (uv[:, 0] - 46)
            uv += ((1 - ramp((y[chosen] - 1640) / 17))[:, None]) * (original - uv)
        face.uv[chosen] = (uv * (1 - amount) + clean * amount) / 512.0
    face.normals((cheeks > 0.02) | (y < 1513))


def comb(data, keeper):
    for i in range(2 if keeper else 1):
        s = Surface(data, i)
        x, y, z = s.v.T * 1000
        flow = (
            (x + 0.24 * z + 0.35 * (y - 1750))
            if keeper
            else (x - 0.42 * z - 0.32 * (y - 1750))
        )
        crest = ramp((y - (1720 if keeper else 1745)) / 54)
        roots = ramp((y - 1630) / 48) * (1 - crest)
        strand = (
            0.075 * np.cos(flow * 0.66)
            + 0.11 * np.sin(flow * 0.27)
            + 0.06 * np.cos(flow * 0.96)
        )
        if keeper:
            # Compose a swept crown with two raised planes, hugging the temple.
            shape = crest * (3.2 + 5 * bell(x - 26, 24) + 2 * bell(x + 28, 25))
            s.v[:, 1] += shape * 0.001
            s.v[:, 0] += crest * 0.0032
            s.v[:, 2] += crest * 0.0025
            tint(
                s, np.outer(1 - 0.165 * roots + strand + 0.08 * crest, [1, 0.98, 0.94])
            )
        else:
            s.v[:, 1] += crest * (0.002 + 0.004 * bell(x + 36, 40))
            s.v[:, 0] -= crest * 0.003
            tint(
                s,
                np.outer(
                    0.87 - 0.08 * roots + 0.03 * crest + 0.65 * strand,
                    [1.01, 1.0, 0.98],
                ),
            )
        if keeper:
            s.normals(crest > 0)


def main(dest):
    here = P(__file__).resolve().parent
    profiles = json.loads((here / "originals.json").read_bytes())
    catalog = P("data/prepared_actors.json")
    text = catalog.read_bytes()
    actors = json.loads(text)

    def output(path, previous, data):
        nonlocal text
        new = repack(previous, data)
        goal = dest / path
        goal.parent.mkdir(exist_ok=True, parents=True)
        goal.write_bytes(new)
        text = text.replace(
            hashlib.sha256(previous).hexdigest().encode(),
            hashlib.sha256(new).hexdigest().encode(),
        )

    for code, profile in profiles.items():
        row = next(
            r for r in actors.values() if P(r["source"]).name.startswith(code + "_")
        )
        path = P(row["path"][6:])
        old = path.read_bytes()
        assert hashlib.sha256(old).hexdigest() == row["compiled_sha256"]
        raw = unpack(old)[0]
        d = bytearray(raw)
        if code == "C01":
            anwen(d)
        else:
            sculpt(d, code)
        output(path, old, d)
        for name, record in profile.get("variants", {}).items():
            prior = P(name).read_bytes()
            outfit = bytearray(unpack(prior)[0])
            # Transfer colour differences relative to the previous portrait.
            posed = record["posed"]
            base = [Surface(outfit, i, posed).tint.copy() for i in range(2)]
            carry_portrait(outfit, raw, d, posed)
            for i in range(2):
                slot = Surface(outfit, i, posed)
                slot.tint[:] = base[i]
                tint(
                    slot,
                    Surface(d, i).tint[:, :3].astype(float)
                    / np.maximum(Surface(raw, i).tint[:, :3], 1),
                )
            output(P(name), prior, outfit)
    for groom in [
        "assets/characters/kael_hunter_hair.res",
        "assets_external/characters_prepared/opening/anwen_keeper_groom.res",
    ]:
        old = P(groom).read_bytes()
        data = bytearray(unpack(old)[0])
        comb(data, "anwen" in groom)
        output(P(groom), old, data)
    (dest / catalog).parent.mkdir(exist_ok=True, parents=True)
    (dest / catalog).write_bytes(text)


if __name__ == "__main__":
    main(P(sys.argv[1]))
