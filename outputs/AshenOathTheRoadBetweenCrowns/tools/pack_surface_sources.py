"""Compile previously imported terrain maps from the original JPEGs.

The native importer remains the authority. Compare the RGB8 pixels of the
entire mip chain and retain the existing import on any unsupported image.
"""
from dataclasses import replace
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import io
import json
import re
import shutil
import subprocess

from optimize_web_resources import layers

ROOT = "assets_external/textures/runtime/"
LOADER = "scripts/core/surface_texture_loader.gd"


def _renamed(entry, path, data):
    name = path.encode("utf-8")
    name += bytes(-len(name) % 4)
    return replace(entry.with_payload(data), path=path, encoded_path=name)


def compile_surfaces(entries, project, godot, workspace):
    """Return replacements keyed by original PCK entry and a pixel receipt."""
    from PIL import Image

    selected = {}
    entries = {e.path: e for e in entries}
    with TemporaryDirectory(prefix="ao-surfaces-", dir=workspace) as name:
        stage = Path(name)
        (stage / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="Ashen Oath surface compiler"\n',
            encoding="utf-8")
        (stage / LOADER).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(project / LOADER, stage / LOADER)
        shutil.copyfile(Path(__file__).with_name("build_surfaces.gd"), stage / "build_surfaces.gd")
        for logical, imp in entries.items():
            if not logical.startswith(ROOT) or not logical.endswith(".jpg.import"):
                continue
            path = logical.removesuffix(".import")
            if not path.endswith(("_normal.jpg", "_orm.jpg", "_albedo.jpg")):
                continue
            match = re.search(rb'(?m)^path="res://([^"]+\.ctex)"', imp.payload)
            if not match:
                continue
            imported = match[1].decode()
            if imported not in entries:
                continue
            source = project / path
            native = entries[imported].payload
            chain = layers(native)
            if len(chain) not in (10, 11) or source.stat().st_size + 8 >= len(native):
                continue
            side = 1 << (len(chain) - 1)
            digest = hashlib.sha256()
            for i, layer in enumerate(chain):
                with Image.open(io.BytesIO(layer[4:])) as image:
                    if image.mode != "RGB" or image.size != (side >> i, side >> i):
                        break
                    digest.update(image.tobytes())
            else:
                filename = source.name
                new_path = filename + ".aosurface"
                mapped = imp.payload.replace(match[1], new_path.encode()).replace(
                    b'type="CompressedTexture2D"', b'type="ImageTexture"')
                (stage / (filename + ".import")).write_bytes(mapped)
                shutil.copyfile(source, stage / filename)
                selected[filename] = dict(output=new_path, side=side, sha=digest.hexdigest(),
                                          p=imported, imp=logical, bytes=len(native))
        if not selected:
            return {}, {}
        (stage / "input.json").write_text(json.dumps(selected), encoding="utf-8")
        subprocess.run([str(godot), "--headless", "--path", str(stage),
                        "--log-file", str(stage / "surfaces.log"),
                        "--script", "res://build_surfaces.gd"], check=True)
        accepted = json.loads((stage / "accepted.json").read_bytes())
        replacements = {}
        for file, proof in accepted.items():
            row = selected[file]
            binary = (stage / row["output"]).read_bytes()
            if proof["sha"] != row["sha"] or binary[8:] != (project / ROOT / file).read_bytes():
                raise ValueError("Terrain identity mismatch for " + file)
            new_path = row["p"].removesuffix(".ctex") + ".aosurface"
            if new_path in entries:
                raise ValueError("Terrain path collision for " + new_path)
            mapped = (stage / (file + ".import")).read_bytes().replace(
                ("res://" + row["output"]).encode(), ("res://" + new_path).encode())
            replacements[row["imp"]] = entries[row["imp"]].with_payload(mapped)
            replacements[row["p"]] = _renamed(entries[row["p"]], new_path, binary)
        return replacements, accepted

# Base atlases are declared by their stable imported source identities.
# Only these two shared wardrobe families have substantial common regions.
WARDROBE = (
    ("color_beabbca278430acdec492e5a49954c055eddd5706941551a4afc3515ca0d8c37.png",
     ("color_b0880", "color_bf70f", "color_43087", "color_76527", "color_be8c0",
      "color_99650", "color_dea81", "color_56164", "color_15aca", "color_10e8b", "color_2b58b")),
    ("color_7191aebc55d2667f70a8cf81b21b982a5c434831ea75db2659214a1c4a6c0b09.png",
     ("color_4e333",)),
)
HUMAN_ROOT = "assets_external/design_pack_v1/humans/textures/"


def _wardrobe_atlas(texture):
    from PIL import Image
    chain = layers(texture.payload)
    if len(chain) != 1:
        return None
    with Image.open(io.BytesIO(chain[0][4:])) as im:
        if im.mode != "RGB" or im.size != (1024, 1024):
            return None
        return im.copy()


def _replacement(base, image, path):
    from PIL import Image, ImageChops
    # Preserve texels exactly, including black. Alpha is only a selector.
    r, g, b = ImageChops.difference(image, base).split()
    mask = ImageChops.lighter(ImageChops.lighter(r, g), b).point([0] + [255] * 255)
    atlas = image.copy()
    atlas.putalpha(mask)
    out = io.BytesIO()
    atlas.save(out, format="WEBP", lossless=True, method=6, quality=100)
    image_bytes = out.getvalue()
    if image_bytes[12:16] != b"VP8L":
        raise ValueError("Non-lossless patch")
    decoded = Image.open(io.BytesIO(image_bytes))
    recovered = base.copy()
    recovered.paste(decoded.convert("RGB"), mask=decoded.getchannel("A"))
    if recovered.tobytes() != image.tobytes():
        raise ValueError("Wardrobe reconstruction changed a pixel")
    ref = ("res://" + path).encode("utf-8")
    return b"AOP1" + len(ref).to_bytes(4, "little") + ref + image_bytes


def wardrobe_candidates(entries):
    """Yield verified single-hop replacements. Callers move the reference
    import and payload to actor_shared, present before each wardrobe pack."""
    entries = {e.path: e for e in entries}
    textures = {}
    for path, imp in entries.items():
        if not path.startswith(HUMAN_ROOT) or not path.endswith(".png.import"):
            continue
        match = re.search(rb'(?m)^path="res://([^"]+\.ctex)"', imp.payload)
        if match and match[1].decode() in entries:
            textures[Path(path).stem] = imp, entries[match[1].decode()]
    for reference, prefixes in WARDROBE:
        if reference not in textures:
            continue
        source_import, source = textures[reference]
        base = _wardrobe_atlas(source)
        if base is None:
            continue
        for filename, (imp, texture) in textures.items():
            if not filename.startswith(prefixes):
                continue
            image = _wardrobe_atlas(texture)
            if image is None:
                continue
            body = _replacement(base, image, source.path)
            if len(body) >= len(texture.payload):
                continue
            new_path = texture.path.removesuffix(".ctex") + ".aosurface"
            mapped = imp.payload.replace(texture.path.encode(), new_path.encode()).replace(
                b'type="CompressedTexture2D"', b'type="ImageTexture"')
            yield (source_import.path, source.path), {
                imp.path: imp.with_payload(mapped), texture.path: _renamed(texture, new_path, body)
            }, hashlib.sha256(image.tobytes()).hexdigest()


def compile_wardrobe(entries, project, godot, workspace):
    """Validate the native remaps and all RGB bytes with Godot before release."""
    entries = {e.path: e for e in entries}
    with TemporaryDirectory(prefix="ao-cloth-", dir=workspace) as name:
        stage = Path(name)
        (stage / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="Ashen Oath atlas compiler"\n',
            encoding="utf-8")
        (stage / LOADER).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(project / LOADER, stage / LOADER)
        shutil.copyfile(Path(__file__).with_name("build_wardrobe.gd"), stage / "build_wardrobe.gd")
        replacements, receipt = {}, {}
        for refs, changed, pixels in wardrobe_candidates(entries.values()):
            for path in refs:
                target = stage / path
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(entries[path].payload)
            for key, entry in changed.items():
                target = stage / entry.path
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(entry.payload)
                receipt[key] = dict(path=entry.path, sha=hashlib.sha256(entry.payload).hexdigest(),
                                    source=refs, pixels=pixels)
            replacements.update(changed)
        if receipt:
            (stage / "patch.json").write_text(json.dumps(receipt), encoding="utf-8")
            subprocess.run([str(godot), "--headless", "--path", str(stage),
                            "--log-file", str(stage / "wardrobe.log"),
                            "--script", "res://build_wardrobe.gd"], check=True)
            if json.loads((stage / "wardrobe.json").read_bytes()) != {k: v["sha"] for k, v in receipt.items()}:
                raise ValueError("Wardrobe receipt mismatch")
        return replacements, receipt
