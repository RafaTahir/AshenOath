"""Draw two observations of the named M02 on one sheet, using its native arrested step."""
import json
import math
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "stalker_field_sketch"))
import make_study as pencil

OUT = pencil.GAME / "assets/characters/wychwood_hunters/stalker_foreleg_study.png"
W, H = pencil.W, pencil.H


class Frame:
    def __init__(self, view, points, rect):
        self.view = pencil.unit(np.array(view))
        self.across = pencil.unit(np.cross([0.,1.,0.], self.view))
        self.up = pencil.unit(np.cross(self.view, self.across))
        planar = np.column_stack((points @ self.across, -points @ self.up))
        low, high = planar.min(axis=0), planar.max(axis=0)
        x, y, right, bottom = rect
        self.scale = min((right-x)/(high-low)[0], (bottom-y)/(high-low)[1])
        self.offset = (np.array([x+right,y+bottom]) - self.scale*(high+low))/2

    def project(self, points):
        return np.column_stack((self.offset[0] + self.scale*(points @ self.across),
                                self.offset[1] - self.scale*(points @ self.up), points @ self.view))


def draw_geometry(frame, sections, textures, detail=False):
    pencil.project = frame.project
    drawing = pencil.Study()
    for part in sections:
        triangles = part["tri"]
        if detail:
            # Keep the lower half of the raised ridge, elbow, wrist and each
            # original pendent finger. The marginal thorax trails off on paper.
            triangles = triangles[part["arm"][triangles].max(axis=1) > .045]
        if not len(triangles):
            continue
        if part["kind"] == "body":
            drawing.lay(part["p"],part["n"],triangles,1,uv=part["uv"],**textures)
        else:
            tag = 2 if part["surface"] == "ClosedSocketFolds" else 4
            drawing.lay(part["p"],part["n"],triangles,tag,colors=part["color"])
    return drawing


def shadows(study, frame, rng, detail=False, wheel=False):
    skin = study.part != 0
    shape = skin.astype(np.float32)
    normal_x, normal_y = study.normal @ frame.across, study.normal @ frame.up
    front = study.normal @ frame.view
    # Both studies share the same raking light, even though the second is
    # viewed from a little farther forward to separate the descending fingers.
    light = pencil.unit(np.array([-.43,.82,.41]))
    lambert = np.clip(study.normal @ light, -.43,1.)
    pigment = study.value[skin]
    lo, hi = np.percentile(pigment, [6,95])
    native = np.clip((study.value-lo)/max(hi-lo,.15),0,1)
    tone = np.clip(.17+.40*(1.-lambert)+.31*(1.-native),.055,.91)
    softness = 1.35 if detail else .93
    smooth = pencil.blur(tone,softness)
    normal_fold = np.maximum((pencil.blur((normal_y+1.)*.5,2.1)-(normal_y+1.)*.5),0)
    dark_edge = np.maximum(pencil.blur(tone,2.5)-pencil.blur(tone,.4),0.)
    depth = np.zeros_like(study.depth)
    lows, highs = np.percentile(study.depth[skin],[1,99])
    depth[skin] = np.clip((study.depth[skin]-lows)/max(highs-lows,.02),0.,1.)
    occlusion = np.maximum(pencil.blur(depth,2.3)-depth,0.)
    edge = np.maximum(pencil.blur(shape,1.35)-shape,0.)*1.17
    edge += np.maximum(shape-pencil.blur(shape,1.65),0.)*1.6
    broad = pencil.coarse_noise(rng,61)
    dry = pencil.coarse_noise(rng,4)
    rub = (.72+.19*broad+.13*dry)
    dark = rub * (.75*(.77*tone+.23*smooth)**1.72 + normal_fold*.92 + dark_edge*1.10 + .74*occlusion)
    dark *= 1.-.63*study.closed_crease
    if not wheel:
        dark += .52*pencil.hatching(rng,tone,normal_x,normal_y,skin,False)
        dark += .29*pencil.hatching(rng,tone,normal_x,normal_y,skin,True)
        # Short pale catches on the crest are left as paper between strokes.
        dark -= .056*np.maximum(lambert-.44,0.)*np.maximum(front,0.)
    x_material = (study.depth-frame.view[1]*study.y-frame.view[2]*study.z)/frame.view[0]
    fade = np.ones_like(tone)
    if detail:
        # The shoulder's chestward attachment dissolves before the next rib or
        # the head can appear. The wrist and fingers remain completely distinct.
        fade = pencil.ramp(.12,1.02,-x_material+.12*broad+.055*dry)
    if wheel:
        yy, xx = np.mgrid[:H,:W]
        fade = .20+.64*pencil.ramp(50,228,xx+.17*(yy-490)+42*broad)
    dark = dark*shape*fade
    dark += edge * pencil.blur(shape*fade,1.6) * (.53+.35*dry+.20*broad)
    return np.clip(dark,0.,.97), shape


def ground(sheet, frame, body, rng):
    points = body[body[:,1] < body[:,1].min()+.18]
    paper = Image.new("L",(W,H))
    draw = ImageDraw.Draw(paper)
    for x,y,_ in frame.project(points)[::max(1,len(points)//34)]:
        for _ in range(8):
            offset = rng.normal(0.,[8.5,1.65])
            where = np.array([x,y])+offset
            size = rng.uniform(3.5,18.)
            draw.line([tuple(where-size*np.array([.8,-.025])),
                       tuple(where+size*np.array([1.,.042]))],fill=int(rng.uniform(11,42)),width=1)
    sheet += np.asarray(paper.filter(ImageFilter.GaussianBlur(.24)),np.float32)/255.


def page(data):
    rng = np.random.default_rng(722073)
    sections = data["surfaces"]
    for part in sections:
        for key in ["p","n","uv","arm","color"]:
            part[key] = np.asarray(part[key],dtype=np.float32)
        part["tri"] = np.asarray(part["tri"],dtype=int).reshape(-1,3)
    whole = [part for part in sections if part["kind"] != "wheel"]
    wagon = [part for part in sections if part["kind"] == "wheel"]
    body = next(part["p"] for part in whole if part["kind"]=="body")
    all_points = np.concatenate([part["p"] for part in whole])
    arm = np.concatenate([part["p"][part["arm"]>.33] for part in whole])
    native = pencil.body_source()
    maps = {key:native[key] for key in ["diffuse","normal_map","normal_strength"]}
    maps["normal_strength"] = min(maps["normal_strength"],.50)
    # A quiet whole figure and a second, larger right-hand-side observation.
    # Both are drawn with the same anatomical handedness; neither is mirrored.
    full = Frame([-.90,.074,.53],all_points,(106,157,530,664))
    close = Frame([-.78,.096,.69],arm,(593,65,1094,706))
    figure = draw_geometry(full,whole,maps)
    ink, coverage = shadows(figure,full,rng)
    ground(ink,full,body,rng)
    del figure

    # A faint partial tracing of Bram's actual spokes. Same scale on paper as
    # the full creature, set behind its silhouette, as an aid to recollection.
    wheel_points = np.concatenate([p["p"] for p in wagon])
    context = Frame([-.94,.078,.33],wheel_points,(40,420,255,650))
    context.scale = full.scale/float(data["metres_per_rig_unit"])
    # The lower rim sits on the same local ground line as the creature.
    floor = full.project(body[body[:,1] < body[:,1].min()+.08])[:,1].mean()
    context.offset = np.array([135.,floor+context.scale*np.min(wheel_points@context.up)])
    rim = draw_geometry(context,wagon,{})
    spare,_ = shadows(rim,context,rng,wheel=True)
    ink += .46*spare*(1.-coverage)
    del rim

    near = draw_geometry(close,whole,maps,detail=True)
    study,_ = shadows(near,close,rng,detail=True)
    ink += study
    del near
    paper = pencil.coarse_noise(rng,31)
    grit = pencil.coarse_noise(rng,3)
    grain = rng.normal(0.,1.,(H,W))
    ink += .017+.017*paper+.014*grit+.0040*grain+.035*ink*grain
    # Indexed paper keeps the optional sheet inexpensive on the Web. Dither is
    # supplied by real directional strokes and dry grain, not a screen pattern.
    levels = 64
    index = np.uint8(np.clip(ink,0.,1.)*(levels-1)+.5)
    image = Image.frombytes("P",(W,H),index.tobytes())
    palette = []
    for i in range(levels):
        t=i/(levels-1)
        for paper, soft, dark in [(241,139,36),(231,124,33),(209,101,30)]:
            palette.append(round(paper*(1-t)**2+2*soft*t*(1-t)+dark*t*t))
    image.putpalette(palette)
    return image


def main():
    with tempfile.TemporaryDirectory(prefix="stalker-foreleg-") as folder:
        source = Path(folder)/"native.json"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(pencil.GAME),
                        "--script",str(HERE/"read_step.gd"),"--",str(source)],check=True)
        sheet = page(json.loads(source.read_text()))
        sheet.save(OUT,optimize=True,bits=8)
        print(f"Drew {OUT.name} ({OUT.stat().st_size:,} bytes).")


if __name__ == "__main__":
    main()
