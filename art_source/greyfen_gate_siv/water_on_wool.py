"""Siv's gate skirt, unwrapped once around her two pails, hem to waist."""

import numpy as np
from PIL import Image


def paint_skirt(weave, path):
    width, height = 480, 240
    y, x = np.mgrid[:height, :width]
    u, v = (x + .5) / width, (y + .5) / height
    # The original weave repeats six times around the skirt, once vertically.
    repeat = Image.fromarray(weave).resize((width // 6, height), Image.Resampling.LANCZOS)
    wool = np.tile(np.asarray(repeat, dtype=float), (1, 6))
    rng = np.random.default_rng(431)

    def grain(cols, rows):
        knots = rng.integers(0, 256, size=(rows, cols), dtype=np.uint8)
        tile = Image.fromarray(knots).resize((width, height), Image.Resampling.BICUBIC)
        return np.asarray(tile, dtype=float) / 255 - .5

    # Some yarns carry water farther than their neighbours. The cloth's outer
    # folds interrupt the edge of each splash, especially on its way down.
    edge = .19 * grain(48, 30) + .11 * grain(109, 43)
    warp = np.sin(2 * np.pi * (9 * u + .11 * v))

    def bloom(center_u, center_v, radius_u, radius_v, tilt=0):
        dv = (v - center_v) / radius_v
        du = (u - center_u - tilt * (v - center_v)) / radius_u
        distance = np.hypot(du, dv) + edge + .045 * warp
        wet = np.clip((1.10 - distance) / .30, 0, 1)
        return wet * wet * (3 - 2 * wet)

    # At grip height .78 m the two rim edges brush opposite panels near
    # v=.55. The fuller left pail sits forward; its spill wicks down a fold.
    wetness = np.zeros_like(u)
    for cx, cy, rx, ry, tilt, strength in (
        (.211, .505, .061, .083, -.068, .90),
        (.246, .455, .041, .106, .070, .76),
        (.222, .375, .015, .093, -.025, .73),
        (.181, .481, .019, .056, .065, .52),
        (.749, .518, .059, .055, .125, .74),
        (.777, .464, .028, .080, -.042, .62),
        (.730, .493, .018, .069, .026, .53),
    ):
        wetness = np.maximum(wetness, strength * bloom(cx, cy, rx, ry, tilt))
    for cx, cy, rx, ry in (
        (.155, .524, .006, .010), (.189, .588, .004, .007),
        (.249, .336, .005, .011), (.222, .262, .004, .009),
        (.694, .502, .005, .007), (.769, .359, .004, .009),
    ):
        wetness = np.maximum(wetness, .60 * bloom(cx, cy, rx, ry))
    wetness *= .95 + .05 * grain(53, 43) + .025 * warp
    transmittance = 1 - wetness[..., None] * np.array([.31, .295, .28])
    colour = np.clip(wool[..., None] * transmittance, 0, 255)
    # The native opaque cloth uses this alpha channel only for roughness.
    roughness = 255 * (1 - .195 * wetness)
    Image.fromarray(np.dstack((colour, roughness)).round().astype(np.uint8)).save(path)
