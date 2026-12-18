"""Assign the retained outdoor material graph and offline grounded meshes once."""
import hashlib
import json

PRESET = "Runtime Pack Joinery"
WOOD = "assets_external/environment/village/"
FINISHES = {"res://" + WOOD + "T_WoodTrim_" + name + ".png"
            for name in ("BaseColor", "Normal", "Roughness")}
MODULES = {"res://" + WOOD + name + ".obj" for name in (
    "Wall_Arch", "Balcony_Cross_Straight", "Door_1_Flat", "Prop_WoodenFence_Single")}
# Bandit Road has an existing predictive arch prewarm. Assembly and the
# interiors can also use the original material, independently of zone order.
ZONES = ("bandit_road", "long_road", "ruins", "vargan_approach", "vargan_court",
         "record_hall", "undercroft", "assembly", "hart_glade")


def declare(manifest):
    manifest["pack_presets"]["joinery"] = PRESET
    pack = manifest["packs"].setdefault("joinery", {
        "id": "joinery", "filename": "joinery.pck", "url": "packs/joinery.pck",
        "version": "pending-build", "sha256": "", "bytes": 0, "entry_scene": "",
        "required_at_startup": False, "preload_priority": 20,
        "status": "awaiting_source_aligned_build", "dependencies": ["base", "opening"],
    })
    pack["contents"] = sorted(FINISHES | MODULES)
    opening = manifest["packs"]["opening"]
    opening["contents"] = [s for s in opening["contents"] if s not in pack["contents"]]
    for zone in ZONES:
        requirements = manifest["zone_dependencies"][zone]
        if "joinery" not in requirements:
            index = requirements.index("masonry") if "masonry" in requirements else len(requirements)
            requirements.insert(index, "joinery")
    masonry = manifest["packs"]["masonry"]["dependencies"]
    if "joinery" not in masonry:
        masonry.append("joinery")


def registry(project):
    table = project.parents[1] / "art_source/grounded/ownership.json"
    if not table.is_file():
        raise ValueError("Missing grounded production records")
    return json.loads(table.read_text(encoding="utf8"))


def details(project, catalog):
    for path, record in catalog.items():
        if not path.startswith("assets/grounded/") or record.get("actor"):
            continue
        if hashlib.sha256((project / path).read_bytes()).hexdigest() != record["sha256"]:
            raise ValueError("Stale architectural asset: " + path)
        yield "res://" + path, record["pack"]


def partition(project, config, sections, manifest, environment):
    """Run last. The full editor export and the sparse release share ownership."""
    declare(manifest)
    paths = dict(details(project, registry(project)))
    for name in FINISHES:
        if environment and environment.get(name, {}).get("owner") != "joinery":
            raise ValueError("Missing timber dependencies: " + name)
    paths.update({name: "joinery" for name in MODULES | FINISHES})
    for path, owner in paths.items():
        if owner == "joinery":
            continue
        contents = manifest["packs"][owner]["contents"]
        if path not in contents:
            contents.append(path)
    for name, section in sections.items():
        current = config[section]
        selected = current["export_files"].removeprefix("PackedStringArray(").removesuffix(")")
        files = set(json.loads("[" + selected + "]"))
        includes = set(json.loads(current["include_filter"]).split(",")) - {""}
        excludes = set(json.loads(current["exclude_filter"]).split(",")) - {""}
        if name == PRESET:
            files.clear()
            includes.clear()
            excludes.update(n[6:] for n in environment.keys() - FINISHES)
        for path, owner in paths.items():
            rel = path.removeprefix("res://")
            includes.discard(rel)
            if name == manifest["pack_presets"][owner]:
                files.add(path)
                excludes.discard(rel)
            else:
                files.discard(path)
                excludes.add(rel)
        current["export_files"] = "PackedStringArray(" + ", ".join(map(json.dumps, sorted(files))) + ")"
        current["include_filter"] = json.dumps(",".join(sorted(includes)))
        current["exclude_filter"] = json.dumps(",".join(sorted(excludes)))
