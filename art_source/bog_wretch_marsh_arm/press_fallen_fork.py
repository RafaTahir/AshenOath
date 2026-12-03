"""Make Kael's field plate from the same indexed cuts that bake the fallen weed.

Use the project art Python. Pigment follows the height, vertex colour, and rib
UVs of the actual two surfaces. The enlarged study is the very same torn tip.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from fit_marsh_arm import Arm, GAME, reeds, silt


WIDTH, HEIGHT = 1080, 610
OUT = GAME / "assets/characters/bog_wretch/fallen_fork_study.png"


def unit_interval(x):
    return np.clip(x, 0., 1.)


def soft_image(field, radius):
    source = Image.fromarray(np.uint8(unit_interval(field) * 255. + .5))
    return np.asarray(source.filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32) / 255.


def field_noise(rng, cell):
    knobs = rng.integers(0, 256, (HEIGHT // cell + 2, WIDTH // cell + 2), dtype=np.uint8)
    return np.asarray(Image.fromarray(knobs).resize((WIDTH, HEIGHT), Image.Resampling.BICUBIC),
                      dtype=np.float32) / 255. - .5


def imprint(cuts, pigment, center, scale, page_center, tip):
    # Oblique pressure leaves the fork legible above the broad print of mud.
    cs, sn = np.cos(.32), np.sin(.32)
    axis = np.array([[cs, sn], [-sn, cs]])
    for kind, cut in enumerate(cuts, start=1):
        points = np.asarray(cut["p"]).reshape(-1, 3)
        normal = np.asarray(cut["n"]).reshape(-1, 3)
        colors = np.asarray(cut["c"]).reshape(-1, 3)
        uv = np.asarray(cut["uv"]).reshape(-1, 2)
        screen = ((points[:, [0, 2]] - center) @ axis.T) * scale + page_center
        depth, material, height, ridge, grain, tint = pigment
        for triangle in np.asarray(cut["i"]).reshape(-1, 3):
            xy = screen[triangle]
            low = np.maximum(np.floor(xy.min(axis=0)).astype(int), [0, 0])
            high = np.minimum(np.ceil(xy.max(axis=0)).astype(int), [WIDTH - 1, HEIGHT - 1])
            if (low > high).any():
                continue
            first, second = xy[1:] - xy[0]
            det = first[0] * second[1] - first[1] * second[0]
            if abs(det) < .001:
                continue
            yy, xx = np.mgrid[low[1]:high[1] + 1, low[0]:high[0] + 1]
            dx, dy = xx + .5 - xy[0, 0], yy + .5 - xy[0, 1]
            a = (dx * second[1] - dy * second[0]) / det
            b = (dy * first[0] - dx * first[1]) / det
            weights = np.stack([1. - a - b, a, b], axis=-1)
            level = weights @ points[triangle, 1]
            accept = (weights.min(axis=-1) >= 0.) & (level >= depth[yy, xx])
            if tip:
                # Lift just the two unequal ends and their shared midrib, with
                # room between this detail and the complete impression.
                accept &= (kind == 2) & ((weights @ uv[triangle, 1]) >= .56)
                accept &= xx > 742
            else:
                accept &= xx < 714
            if not accept.any():
                continue
            y, x = yy[accept], xx[accept]
            mix = weights[accept]
            texel = mix @ uv[triangle]
            n = mix @ normal[triangle]
            depth[y, x] = level[accept]
            material[y, x] = kind
            height[y, x] = level[accept]
            ridge[y, x] = n @ [-.59, .62, -.50]
            if kind == 2:
                across = 2. * texel[:, 0] - 1.
                rib = np.exp(-(across / .09)**2)
                veins = np.cos(np.pi * (14 * across + .23 * abs(across) +
                                         .25 * np.sin(10 * np.pi * texel[:, 1])))
                grain[y, x] = .58 * rib + .42 * veins
            tint[y, x] = (mix @ colors[triangle]) @ [.24, .59, .17]


def main():
    source = Arm()
    soil, _ = silt(source).fork_drop(True)
    ribbons, fork = reeds(source)
    blade, points = ribbons.fork_drop(False)
    silt_cut, blade_cut = soil.data(False), blade.data(False)
    arrays = [np.full((HEIGHT, WIDTH), -1., np.float32)] + [
        np.zeros((HEIGHT, WIDTH), np.float32) for _ in range(5)]
    xy = np.vstack((soil.points, blade.points))[:, [0, 2]]
    center = (xy.min(axis=0) + xy.max(axis=0)) * .5
    cuts = (silt_cut, blade_cut)
    imprint(cuts, arrays, center, 3350., np.array([361., 310.]), False)
    tail = np.asarray(blade.points)[points[fork], [0, 2]]
    # Center the second drawing on the actual surviving split and two ends.
    ends = np.asarray(blade_cut["p"]).reshape(-1, 3)[np.asarray(blade_cut["uv"]).reshape(-1, 2)[:, 1] > .96]
    detail = tail * .36 + ends[:, [0, 2]].mean(axis=0) * .64
    imprint((silt_cut, blade_cut), arrays, detail, 4750., np.array([873., 276.]), True)
    _, material, height, ridge, grain, tint = arrays
    mud = (material == 1).astype(np.float32)
    reed = (material == 2).astype(np.float32)
    ink = mud + reed
    rng = np.random.default_rng(81201)
    grain_paper, wash = field_noise(rng, 3), field_noise(rng, 26)
    broad = field_noise(rng, 74)
    fiber = rng.normal(0., 1., ink.shape).astype(np.float32)
    tooth = .94 + .17 * grain_paper + .08 * wash + .065 * fiber
    # Washed silt has a pale centre and a granular edge where water dried.
    mud_tone = mud * (.19 + .16 * (1. - ridge) + .09 * (1. - unit_interval(height / .021))
                      + .085 * wash + .10 * (fiber > 1.11))
    mud_tone += np.maximum(soft_image(mud, 2.2) - .2, 0.) * (1. - ink) * .26
    mud_tone += mud * (1. - soft_image(mud, 2.9)) * .34
    # The fork has a pale continuous midrib. Each outside edge picks up wet
    # pigment. Preserve the two bare-paper gaps at the asymmetrical tear.
    blade_tone = reed * (.79 - .40 * (tint - .17) + .12 * (1. - ridge) - .16 * grain)
    blade_tone += reed * (1. - soft_image(reed, 1.7)) * .16
    blade_tone += (1. - reed) * soft_image(reed, 1.05) * .13
    mud_tone, blade_tone = unit_interval(mud_tone * tooth), unit_interval(blade_tone * tooth)
    paper = np.array([240., 232., 210.]) + (4.5 * broad + 3.1 * wash + 2.5 * grain_paper + 1.1 * fiber)[..., None]
    result = paper - mud_tone[..., None] * [125., 131., 119.] - blade_tone[..., None] * [148., 130., 142.]
    plate = Image.fromarray(np.uint8(np.clip(result, 0., 255.))).quantize(colors=112, dither=Image.Dither.NONE)
    plate.save(OUT, optimize=True)
    print("Made field plate", Path(OUT).name)


if __name__ == "__main__":
    main()
