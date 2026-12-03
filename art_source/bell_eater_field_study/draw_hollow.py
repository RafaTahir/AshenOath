"""Draw the two states of the Bell-Eater's native chest over the same fixed harness."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "raider_field_study"))
import draw_bound_foot as paper

pencil = paper.pencil
OUT = pencil.GAME / "assets/characters/bell_eater/chest_hollow_study.png"


def read_native(folder):
    subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(pencil.GAME),
                    "--script", str(HERE / "read_hollow.gd"), "--", str(folder)], check=True)
    parts = json.loads((folder / "clay.json").read_text())
    with (folder / "clay.bin").open("rb") as stream:
        def array(n, width, dtype="<f4"):
            return np.frombuffer(stream.read(n * width * 4), dtype=dtype).reshape(n, width)
        for part in parts:
            n = part["vertices"]
            faces = array(part["indices"] // 3, 3, "<i4")
            raw = array(n, 3)
            uv = array(n, 2)
            part["poses"] = [(array(n, 3), array(n, 3)) for _ in range(2)]
            # Keep the paired sections in native dimensions. The plates of the
            # bronze crown frame the lower boundary; no cut runs through the face.
            width = np.abs(raw[:, 0])
            keep = (raw[faces, 1].min(axis=1) > 2.40) & (width[faces].max(axis=1) < .67)
            part["faces"] = faces[keep]
            part["register"] = (raw[:, 1] > 2.63) & (width < .52)
            tint = np.broadcast_to(part["rgb"], (n,3)).copy()
            source = pencil.GAME / part["map"].removeprefix("res://")
            if source.is_file():
                native = np.asarray(Image.open(source).convert("RGB"))
                tint *= pencil.sample(native, uv)
            part["color"] = np.column_stack([tint, np.ones(n)])
    return parts


def draw(parts):
    rng = np.random.default_rng(17505)
    points = np.concatenate([part["poses"][0][0][part["register"]] for part in parts])
    axes = [.34,.18,1.]
    image = np.zeros((pencil.H,pencil.W),dtype=np.float32)
    wash = np.zeros_like(image)
    for side,rect in enumerate([(50,83,557,691), (603,83,1110,691)]):
        frame = paper.graphite.Frame(axes,points,rect)
        pencil.project = frame.project
        study = pencil.Study()
        for part in parts:
            if not len(part["faces"]): continue
            vertices,normals = part["poses"][side]
            tag = paper.FOOT if "bronze" in part["kind"] else paper.HIDE
            study.lay(vertices,normals,part["faces"],tag,colors=part["color"])
        ink,metal = paper.pressure(study,frame,rng)
        # Taper the bottom of each vignette at the same cut across the bronze.
        y,x = np.ogrid[:pencil.H,:pencil.W]
        cx = (rect[0]+rect[2])*.5
        fade = 1.-pencil.ramp(610.,720.,y+.0011*(x-cx)**2)
        image = np.maximum(image,ink*fade)
        wash = np.maximum(wash,metal*fade)
    image += .018*pencil.coarse_noise(rng,4) + .006*rng.random(image.shape)
    size = (800,532)
    tone = np.rint(np.asarray(Image.fromarray(np.float32(np.clip(image,0,1))).resize(size,Image.Resampling.LANCZOS)).clip(0,1)*39).astype(np.uint8)
    metal = np.rint(np.asarray(Image.fromarray(np.float32(wash)).resize(size,Image.Resampling.LANCZOS)).clip(0,1)*3).astype(np.uint8)
    sheet = Image.fromarray(tone+40*metal, "P")
    palette = []
    for bronze in range(4):
        stain = bronze/3.
        for pressure in range(40):
            t = pressure/39.
            light = np.array([242,234,213]) + stain*np.array([-6,-3,-10])
            mid = np.array([140,134,120]) + stain*np.array([-9,6,-8])
            deep = np.array([38,35,32]) + stain*np.array([-7,7,3])
            palette.extend(np.uint8(np.rint(light*(1-t)**2+2*mid*t*(1-t)+deep*t*t)).tolist())
    sheet.putpalette(palette)
    return sheet


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="bell-eater-field-plate-") as work:
        sheet = draw(read_native(Path(work)))
        OUT.parent.mkdir(parents=True, exist_ok=True)
        sheet.save(OUT,optimize=True)
        print(f"Drew the chest and bronze in two states: {OUT.stat().st_size:,} bytes.")
