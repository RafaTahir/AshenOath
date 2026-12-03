"""Draw the swollen mill drake's profile and the ash on its upper bill."""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "raider_field_study"))
import draw_bound_foot as paper

pencil = paper.pencil
OUT = pencil.GAME / "assets/characters/ashwing/ash_at_the_bill.png"


def read(folder):
    subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(pencil.GAME),
                    "--script", str(HERE / "read_drake.gd"), "--", str(folder)], check=True)
    parts = json.loads((folder / "drake.json").read_text())
    atlas = np.asarray(Image.open(folder / "hide.png").convert("RGB")) if (folder/"hide.png").exists() else None
    with (folder / "drake.bin").open("rb") as src:
        def array(count, width, dtype="<f4"):
            return np.frombuffer(src.read(4 * count * width), dtype).reshape(count,width)
        for part in parts:
            n = part["vertices"]
            pos, normal = array(n,3), array(n,3)
            uv, chart = array(n,2), array(n,2)
            faces = array(part["faces"],3,"<i4")
            if part["kind"] == "head":
                in_head = (abs(pos[:,0]) < .43) & (pos[:,1] > 3.03) & (pos[:,2] > .66)
                faces = faces[in_head[faces].all(axis=1)]
            part.update(p=pos, n=normal, tri=faces)
            if part["kind"] != "head":
                part["full"],part["full_n"] = array(n,3), array(n,3)
            rgb = pencil.sample(atlas,uv) if atlas is not None else np.full((n,3),.39)
            if part["kind"] == "ash":
                # Sample the same milled-ash shelf and dark nares as the
                # fitted upper bill. Leave the brightest grain as bare paper.
                x,y = ((chart-.5)*2).T
                r = np.hypot(x,y)
                theta = np.arctan2(y,x)
                shelf = r + np.sin(5*theta+.6)*.034 + np.sin(11*theta-.2)*.029
                hole = 1.-pencil.ramp(.35,.55,shelf)
                light = pencil.ramp(.43,.57,shelf)*(1.-pencil.ramp(.69,.92,shelf))
                light *= .34+.66*pencil.ramp(-.43,.37,y+.20*x+.27*np.sin(theta*3.+.67))
                rgb = rgb*(1-.86*hole[:,None])
                rgb = rgb*(1-light[:,None])+np.array([.77,.75,.70])*light[:,None]
            part["color"] = np.column_stack([rgb,np.ones(n)])
    return parts


def study(parts, close, rng):
    points = []
    surfaces = []
    for part in parts:
        kind = part["kind"]
        # The wide study catches the held breath. In the close view the
        # throat rests again as the nostrils open after the plume leaves.
        expanded = (kind == "throat" and not close) or (kind == "ash" and close)
        pos = part["full"] if expanded else part["p"]
        normal = part["full_n"] if expanded else part["n"]
        tri = part["tri"]
        if close:
            tri = tri[(part["p"][tri,2].min(axis=1)>1.15) & (part["p"][tri,1].min(axis=1)>3.55)]
        if not len(tri):
            continue
        points.append(pos[np.unique(tri)])
        surfaces.append((pos,normal,tri,part["color"],kind))
    rect = (537,142,1105,596) if close else (55,95,562,665)
    view = [.44,.26,1.] if close else [.98,.11,.38]
    frame = paper.graphite.Frame(view,np.concatenate(points),rect)
    pencil.project = frame.project
    sheet = pencil.Study()
    for pos,normal,tri,color,kind in surfaces:
        sheet.lay(pos,normal,tri,paper.FOOT if kind=="ash" else paper.HIDE,colors=color)
    marks, mineral = paper.pressure(sheet,frame,rng)
    # Dissolve the cut across the back of the neck and the back of the bill.
    keep = pencil.ramp(1.15,1.26,sheet.z) if close else pencil.ramp(.66,.77,sheet.z)
    return marks*keep, mineral*keep


def draw(parts):
    rng = np.random.default_rng(130713)
    body,ash = study(parts,False,rng)
    close,near_ash = study(parts,True,rng)
    pressure = np.maximum(body,close)
    activity = pencil.blur(np.minimum(pressure*3,1),4)
    pressure += activity*(.014*pencil.coarse_noise(rng,21) + .012*pencil.coarse_noise(rng,4))
    size = (832,554)
    def reduce(layer, levels):
        source = Image.fromarray(np.float32(layer.clip(0,1)))
        return np.rint(np.asarray(source.resize(size,Image.Resampling.LANCZOS)).clip(0,1)*levels).astype(np.uint8)
    sheet = Image.frombytes("P",size,(reduce(pressure,39)+40*reduce(np.maximum(ash,near_ash),3)).tobytes())
    palette = []
    for stain in np.arange(4)/3:
        for t in np.arange(40)/39:
            light = np.array([242.,234.,214.])+stain*np.array([0,1,5])
            mid = np.array([140.,129.,111.])+stain*np.array([-9,-2,8])
            dark = np.array([42.,37.,34.])+stain*np.array([-6,-1,3])
            palette.extend(np.rint((1-t)**2*light+2*t*(1-t)*mid+t*t*dark).astype(np.uint8).tolist())
    sheet.putpalette(palette)
    OUT.parent.mkdir(parents=True,exist_ok=True)
    sheet.save(OUT,optimize=True)
    print(f"Drew the native throat and ash-rimmed bill ({OUT.stat().st_size:,} bytes).")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="ashwing-field-study-") as folder:
        draw(read(Path(folder)))
