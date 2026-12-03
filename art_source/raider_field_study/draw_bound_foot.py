"""Draw the accepted Broken Cart passage in graphite and a thin leather wash.

Read the native M19, its actual three strips, freight boards and road-call
pose as geometry; the larger study isolates the very same left foot.
"""
from pathlib import Path
import json
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "stalker_foreleg_study"))
import draw_foreleg as graphite

pencil = graphite.pencil
OUT = pencil.GAME / "assets/characters/wychwood_hunters/raider_bound_foot_study.png"
W, H = pencil.W, pencil.H
FOOT, HIDE, TIMBER, GEAR = 5, 1, 4, 3
FLAT = np.array([[[128,128,255]]], dtype=np.uint8)


def read(directory):
    subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(pencil.GAME),
                    "--script", str(HERE / "read_passage.gd"), "--", str(directory)], check=True)
    data = json.loads((directory / "passage.json").read_text())
    for part in data["surfaces"]:
        for key in ("p", "n", "uv", "pigment", "left"):
            part[key] = np.asarray(part[key], np.float32)
        part["tri"] = np.asarray(part["tri"], int).reshape(-1, 3)
        part["texture"] = np.asarray(Image.open(directory / part["map"]).convert("RGB")) if part["map"] else None
    return data


def layer(frame, parts, cutoff=None):
    pencil.project = frame.project
    ink = pencil.Study()
    for part in parts:
        kind, tri = part["group"], part["tri"]
        if cutoff is not None:
            if kind not in ("body","bound_foot"):
                continue
            if kind == "body":
                tri = tri[(part["left"][tri].min(1) > .24) &
                          (part["p"][tri, 1].min(1) < cutoff)]
        if not len(tri):
            continue
        tag = {"body":HIDE, "freight_boards":TIMBER, "bound_foot":FOOT}.get(kind, GEAR)
        colors = part["pigment"]
        texture = part["texture"]
        if texture is not None and np.ptp(colors[:, :3],axis=0).max() < .003:
            tinted = np.uint8(np.clip(texture * colors[0,:3],0,255))
            ink.lay(part["p"], part["n"], tri, tag, uv=part["uv"], diffuse=tinted,
                    normal_map=FLAT, normal_strength=0.)
        else:
            if texture is not None:
                colors = colors.copy()
                colors[:,:3] *= pencil.sample(texture, part["uv"])
            ink.lay(part["p"], part["n"], tri, tag, colors=colors)
    return ink


def pressure(ink, frame, rng, height=None):
    drawn = ink.part > 0
    shape = drawn.astype(np.float32)
    leather = (ink.part == FOOT).astype(np.float32)
    lamp = pencil.unit(np.array([.42,.83,.48]))
    light = np.clip(ink.normal @ lamp,-.35,1.)
    native = ink.value
    lo, hi = np.percentile(native[drawn],[4,96])
    pigment = np.clip((native-lo)/max(.15,hi-lo),0,1)
    tone = np.clip(.26 + .37*(1-light) + .27*(1-pigment),.09,.91)
    # The light outer cuts show as lifted-paper strokes; just below them the
    # overlaps catch graphite. They are taken from the original leather map.
    edging = np.maximum(0.,pencil.blur(native,1.8)-native)
    bright = np.maximum(0.,native-pencil.blur(native,1.7))
    plane_x, plane_y = ink.normal @ frame.across, ink.normal @ frame.up
    b, d = pencil.coarse_noise(rng,49), pencil.coarse_noise(rng,4)
    depth = np.zeros_like(ink.depth)
    near, far = np.percentile(ink.depth[drawn],[2,98])
    depth[drawn] = np.clip((ink.depth[drawn]-near)/max(.012,far-near),0,1)
    relief = np.maximum(0.,pencil.blur(depth,2.4)-depth)
    rim = np.maximum(0.,shape-pencil.blur(shape,1.48))
    lit = np.maximum(0.,pencil.blur((plane_y+1)*.5,1.7)-(plane_y+1)*.5)
    marks = (.69+.15*b+.13*d)*(.72*tone**1.56 + .80*relief + 1.19*lit)
    marks += .55*pencil.hatching(rng,tone,plane_x,plane_y,drawn,False)
    marks += .31*pencil.hatching(rng,tone,plane_x,plane_y,drawn,True)
    marks += .45*edging - .31*bright
    marks += leather*(.11 + .46*edging - .63*bright)
    marks += rim * (.82 + .13*d)
    fade = .98
    if height is not None:
        bottom, top = height
        fade = 1. - pencil.ramp(bottom, top, ink.y + .038*(top-bottom)*b)
    return np.clip(marks*shape*fade,0,.98), leather*fade


def ground(frame, feet, ink, rng):
    line = Image.new("L",(W,H))
    brush = ImageDraw.Draw(line)
    project = frame.project(feet)
    for i in rng.choice(len(project), min(110,len(project)), replace=False):
        x,y,_ = project[i]
        for _ in range(2):
            start = np.array([x,y])+rng.normal([0,1.5],[8.2,.92])
            span = rng.uniform(4.,20.)
            brush.line([tuple(start-[span,.6]),tuple(start+[span*.67,-.25])],
                       fill=int(rng.uniform(16,39)),width=1)
    ink += np.asarray(line.filter(ImageFilter.GaussianBlur(.34)),np.float32)/255.


def draw(data):
    rng = np.random.default_rng(160713)
    parts = data["surfaces"]
    bind = np.concatenate([p["p"] for p in parts if p["group"] == "bound_foot"])
    span = max(.01, np.ptp(bind[:,1]))
    top = bind[:,1].max()
    trim = top + .61*span
    foot = np.concatenate([p["p"][(p["left"]>.50) & (p["p"][:,1]<trim)] for p in parts if p["group"]=="body"]+[bind])
    whole = np.concatenate([p["p"] for p in parts])
    direction = np.asarray(data["chest_front"])*.90 + np.asarray(data["chest_side"])*.40
    direction[1] = .10
    full = graphite.Frame(direction, whole, (68,82,518,674))
    shoe_view = np.asarray(data["foot_side"])*.87 + np.asarray(data["foot_front"])*.70
    shoe_view[1] = .32
    detail = graphite.Frame(shoe_view, foot, (537,107,1103,625))
    survey = layer(full,parts)
    impression, warm = pressure(survey,full,rng)
    ground(full, whole[whole[:,1]<whole[:,1].min()+.026], impression,rng)
    del survey
    near = layer(detail,parts,trim)
    marks, leather = pressure(near,detail,rng,(top+.11*span,trim))
    ground(detail,foot[foot[:,1]<foot[:,1].min()+.018],marks,rng)
    impression += marks
    warm = np.maximum(warm,leather)
    # Restrict coarse paper grain to the stroked area. Broad margins stay
    # clean when the journal fits the plate to a narrow display.
    activity = pencil.blur(np.minimum(impression*3.,1.),4.)
    rng_noise = rng.normal(0.,1.,(H,W))
    impression += .008 + activity*(.014*pencil.coarse_noise(rng,27) +
                                   .014*pencil.coarse_noise(rng,4)+.024*impression*rng_noise)
    # Keep the muted iron-grey of the anatomical figure and a restrained
    # warm wash confined to the three physical rawhide strips.
    amount = np.clip(impression,0.,1.)
    wash = np.clip(warm*.83,0.,1.)
    # Downsample marks on paper before indexing, so single-hair hatch lines
    # retain a fractional pressure at the final journal size.
    def reduce(a):
        return np.asarray(Image.fromarray(np.uint8(a*255.)).resize((928,618),Image.Resampling.LANCZOS),np.float32)/255.
    tone = np.rint(reduce(amount)*39).astype(np.uint8)
    dye = np.rint(reduce(wash)*3).astype(np.uint8)
    result = Image.frombytes("P",(928,618),(tone+dye*40).tobytes())
    colors = []
    for pigment in range(4):
        mix = pigment/3.
        for i in range(40):
            t=i/39.
            base=np.array([241.,232.,210.]) + mix*np.array([0.,-8.,-21.])
            mid=np.array([132.,124.,108.])+mix*np.array([14.,-5.,-19.])
            dark=np.array([36.,34.,32.])+mix*np.array([18.,6.,-3.])
            colors.extend(np.uint8(np.rint(base*(1-t)**2+2*mid*t*(1-t)+dark*t*t)).tolist())
    result.putpalette(colors)
    return result


if __name__=="__main__":
    with tempfile.TemporaryDirectory(prefix="raider-field-plate-") as directory:
        plate = draw(read(Path(directory)))
        plate.save(OUT,optimize=True,bits=8)
        print(f"Drew {OUT.name} from the road-call pose and bound native left foot ({OUT.stat().st_size:,} bytes).")
