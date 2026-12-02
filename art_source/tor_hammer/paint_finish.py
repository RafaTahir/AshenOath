"""Bake the four finishes on Tor's carried forge hammer. Alpha stores roughness."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ART / "wychwood_road"))
from author_forest_hides import noise, smooth


def tint(first, second, amount):
    amount = np.clip(amount, 0, 1)[..., None]
    return np.asarray(first) * (1.0 - amount) + np.asarray(second) * amount


def swatch(rgb, roughness):
    pixels = np.dstack((rgb, np.clip(roughness, 0, 1) * 255))
    return np.clip(np.rint(pixels), 0, 255).astype(np.uint8)


def finishes():
    y, x = np.mgrid[:248, :248]
    u, v = (x + 0.5) / 248, (y + 0.5) / 248
    angle = 2 * np.pi * u
    c, s = np.cos(angle), np.sin(angle)

    # Ash haft: the hard growth rings swing around one shoulder of the shaft.
    # Thumb pressure lightens the neck just beyond the leather.
    growth = noise(3 * c, 3 * s, 3 * v)
    fibre = noise(30 * c, 30 * s, 8 * v)
    wave = np.cos(8 * angle + 4 * (growth - 0.5) + 1.3 * np.sin(v * 4))
    latewood = smooth(0.60, 0.97, wave)
    wood = tint((128, 92, 59), (93, 63, 42), 0.37 * latewood + 0.25 * (1 - fibre))
    thumb = np.exp(-((v - 0.46) / 0.15) ** 2) * (0.55 + 0.40 * c)
    wood = tint(wood, (157, 117, 76), 0.58 * thumb)
    ferrule = smooth(0.77, 0.88, v)
    wood = tint(wood, (77, 60, 46), ferrule * 0.55)

    # Four leather turns meet at one continuous, slightly raised seam.
    grain = noise(74 * c, 74 * s, 65 * v)
    winding = (4 * v + u + 0.045 * (growth - 0.5)) % 1.0
    seam = np.minimum(winding, 1 - winding)
    folded = 1 - smooth(0.012, 0.066, seam)
    edge = np.exp(-((winding - 0.094) / 0.039) ** 2)
    palm = np.exp(-((v - 0.53) / 0.36) ** 4) * (0.65 + 0.24 * c)
    leather = tint((76, 53, 42), (114, 77, 53), palm + edge * 0.24)
    leather = tint(leather, (50, 37, 31), 0.69 * folded)
    leather += (7.0 * (grain - 0.5))[..., None]

    # The face is polished by use. Scale remains at its corners and across the
    # sides; wear follows the native head's chamfers when it turns in the light.
    a, h = 2 * u - 1, 2 * v - 1
    oxide = noise(u * 5, v * 5, 7 + v * 1.1)
    scatter = noise(u * 38, v * 38, u + v)
    pits = smooth(0.75, 0.91, scatter)
    pad = np.hypot((a + 0.07) * 0.89, (h - 0.065) * 1.04) + (oxide - 0.5) * 0.17
    polished = 1 - smooth(0.64, 1.19, pad)
    impact = tint((91, 91, 88), (175, 176, 168), polished * 0.92)
    impact += (7 * (oxide - 0.5) + 3.6 * (scatter - 0.5) - 16 * pits * (1 - polished))[..., None]
    rim = smooth(0.79, 0.99, np.maximum(np.abs(a), np.abs(h)))
    side = tint((80, 75, 71), (107, 108, 105), 0.48 * oxide + 0.47 * rim)
    side += (8.5 * (scatter - 0.5) - 13 * pits)[..., None]
    return [[swatch(wood, 0.78 - 0.18 * thumb), swatch(leather, 0.87 - 0.27 * palm + 0.04 * folded)],
            [swatch(impact, 0.63 - 0.34 * polished + 0.12 * pits * (1 - polished)),
             swatch(side, 0.71 - 0.15 * rim + 0.10 * pits)]]


if __name__ == "__main__":
    rows = [np.concatenate([np.pad(tile, ((4, 4), (4, 4), (0, 0)), mode="edge")
                            for tile in row], axis=1) for row in finishes()]
    target = ART.parent / "outputs/AshenOathTheRoadBetweenCrowns/assets/characters/tor_hammer_finishes.png"
    Image.fromarray(np.concatenate(rows)).save(target, optimize=True)
