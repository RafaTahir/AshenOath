"""Rebuild a populated native release from a reviewed Godot source delta.

No loose files from the editor's import cache are copied into the release.
Pack paths and both script owners come from the preceding native inventories.
New fitted meshes and imports are pinned to the records in art_source/grounded.
"""
from __future__ import annotations

import hashlib
import json
import re
import shutil
import struct
import subprocess
from collections import defaultdict
from dataclasses import replace
from pathlib import Path
from tempfile import TemporaryDirectory

from grounded_layout import FINISHES, MODULES, PRESET, declare, registry
from pack_surface_sources import _renamed


TEMPLATE = """config_version=5
[application]
config/name="Ashen Oath Web startup compiler"
[rendering]
renderer/rendering_method="gl_compatibility"
"""
PRESET_CFG = """[preset.0]
name="Changed Web Scripts"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray({files})
include_filter=""
exclude_filter=""
script_export_mode=2
[preset.0.options]
variant/extensions_support=false
variant/thread_support=false
"""


def digest(data):
    return hashlib.sha256(data).hexdigest()


def _run(godot, folder, log, *args):
    command = [str(godot), "--headless", "--path", str(folder), "--log-file", str(log), *args]
    proc = subprocess.run(command, cwd=folder, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    log.with_suffix(".out").write_bytes(proc.stdout)
    if proc.returncode or b"ERROR:" in proc.stdout or b"Godot Engine v4.6.3." not in proc.stdout:
        raise ValueError(f"Godot 4.6.3 compilation failed. Inspect {log.with_suffix('.out')}")


def _copy(project, folder, paths):
    (folder / "project.godot").write_bytes(TEMPLATE.encode())
    for rel in sorted(paths):
        source = project / rel
        if not source.is_file() or not source.resolve().is_relative_to(project):
            raise ValueError("Missing source or invalid path " + rel)
        (folder / rel).parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(source, folder / rel)


WEB_SCENE = "scenes/boot.tscn"
WEB_SETTING = "application/run/main_scene.web"


def _settings(payload):
    # Compare opaque Godot variants, including the complete input map.
    if payload[:4] != b"ECFG":
        raise ValueError("Invalid Godot project configuration")
    count, = struct.unpack_from("<I", payload, 4)
    offset = 8
    result = {}
    for _ in range(count):
        length, = struct.unpack_from("<I", payload, offset)
        offset += 4
        key = payload[offset:offset + length].decode()
        offset += length
        length, = struct.unpack_from("<I", payload, offset)
        offset += 4
        result[key] = payload[offset:offset + length]
        offset += length
    if offset != len(payload) or len(result) != count:
        raise ValueError("Malformed Godot project settings")
    return result


def _check_web_entry(original, candidate):
    before, after = _settings(original), _settings(candidate)
    before.pop(WEB_SETTING, None)
    target = ("res://" + WEB_SCENE).encode()
    scene = struct.pack("<II", 4, len(target)) + target + b"\0" * (-len(target) % 4)
    if after.pop(WEB_SETTING, None) != scene or before != after:
        raise ValueError("Web startup must preserve every other project setting")


def _compiled_entry(package):
    from compact_runtime_packs import parse_archive

    files = {e.path: e.payload for e in parse_archive(package.read_bytes()).entries}
    remap = WEB_SCENE + ".remap"
    match = re.search(r'^path="res://(\.godot/exported/\d+/export-[a-f0-9]+-boot\.scn)"$', files[remap].decode(), re.M)
    if not match or match[1] not in files:
        raise ValueError("Missing compiled Web startup scene or remap")
    return {k: files[k] for k in ("project.binary", remap, match[1])}


def export_scripts(project, commit_files, godot, work):
    """Use Godot's tokenizer. Importing the whole game is unnecessary here."""
    with TemporaryDirectory(prefix="source-", dir=work) as temp:
        folder = Path(temp)
        sources = set(commit_files)
        if WEB_SCENE in sources:
            sources.update({"project.godot", "assets/icons/icon.svg", "scenes/main.tscn"})
        _copy(project, folder, sources)
        names = ", ".join(json.dumps("res://" + f) for f in sorted(commit_files))
        (folder / "export_presets.cfg").write_bytes(PRESET_CFG.format(files=names).encode())
        pack = work / "changed.pck"
        _run(godot, folder, work / "source.log", "--export-pack", "Changed Web Scripts", str(pack))
        return pack


def compile_imports(project, godot, work):
    """Restore the four retained staff maps omitted from earlier exports."""
    source = project.parents[1] / "art_source/grounded/imports.json"
    catalog = json.loads(source.read_bytes())
    result = {}
    with TemporaryDirectory(prefix="maps-", dir=work) as temp:
        folder = Path(temp)
        _copy(project, folder, catalog)
        _run(godot, folder, work / "maps.log", "--import")
        for path, row in catalog.items():
            if not path.endswith(".png") or digest((folder / path).read_bytes()) != row["source_sha256"]:
                raise ValueError("Unreviewed import source " + path)
            remap = path + ".import"
            metadata = (folder / remap).read_text(encoding="utf8").split("[deps]")[0].strip()
            # Keep the same uid between clean one-shot Godot import runs.
            metadata, count = re.subn(r'^uid="uid://[^"]+"$', 'uid="' + row["uid"] + '"', metadata, flags=re.M)
            match = re.search(r'^path="res://(\.godot/imported/[^"/]+\.ctex)"$', metadata, re.M)
            if count != 1 or not match:
                raise ValueError("Invalid texture remap " + remap)
            imported = match[1]
            data = (folder / imported).read_bytes()
            if digest(data) != row["import_sha256"]:
                raise ValueError("Godot import differs from reviewed texture " + imported)
            result[remap] = (row["pack"], (metadata + "\n").encode())
            result[imported] = (row["pack"], data)
    return result


def _joinery(opening):
    """Transfer each selected module and the native target of its import."""
    entries = {entry.path: entry for entry in opening.entries}
    selected = set()
    for source in sorted(MODULES | FINISHES):
        path = source[6:] + ".import"
        mapped = re.search(rb'^path="res://([^"]+)"', entries[path].payload, re.M)
        if not mapped or mapped[1].decode() not in entries:
            raise ValueError("Missing timber dependency in opening " + path)
        selected.update([path, mapped[1].decode()])
    return replace(opening, entries=tuple(e for e in opening.entries if e.path in selected), was_gzip=False)


def _changed_resources(project, changes, additions):
    registered = registry(project)
    for name in sorted(changes):
        if name not in registered:
            raise ValueError("Missing asset registration " + name)
        row = registered[name]
        source = (project / name).read_bytes()
        if digest(source) != row["sha256"] or len(source) != row["bytes"]:
            raise ValueError("Unreviewed revision of " + name)
        yield name, row["pack"], source, name in additions


class GroundedDelta:
    """Apply the same immutable delta for both shared geometry and encoding."""

    def __init__(self, project, work, godot, changes, additions, runtime, script_reader):
        self.replace = {}
        self.insert = defaultdict(dict)
        self.seen = set()
        self.transferred = frozenset()
        self.joinery = None
        self.runtime = runtime
        self.owner = {}
        self.code = {}
        work = work.resolve()
        if work.is_relative_to(project.parents[1]):
            raise ValueError("Use an isolated compiler outside the checkout")
        work.mkdir(exist_ok=True, parents=True)
        scripts = {p for p in changes if p.startswith("scripts/") and p.endswith(".gd")}
        assets = {p for p in changes if p.startswith(("assets/", "assets_external/")) and p.endswith((".scn", ".res"))}
        data = {p for p in changes if p.startswith("data/") and p.endswith(".json")}
        shaders = {p for p in changes if p.startswith("shaders/") and p.endswith((".gdshaderinc", ".gdshader"))}
        startup = {WEB_SCENE} if WEB_SCENE in changes else set()
        invalid = set(changes) - (scripts | assets | data | shaders | startup)
        if startup:
            invalid.discard("project.godot")  # Checked against the prior binary below.
        if invalid:
            raise ValueError("Require a fresh native export for " + str(sorted(invalid)))
        for rel in data:
            json.loads((project / rel).read_bytes())
        if scripts or startup:
            package = export_scripts(project, scripts | shaders | startup, godot, work)
            if startup:
                for name, payload in _compiled_entry(package).items():
                    new = WEB_SCENE in additions and name != "project.binary"
                    self.add(name, "base", payload, new)
            compiled = script_reader(package, scripts)
            for source in sorted(scripts):
                for name in (source + "c", source + ".remap"):
                    self.add(name, "base" if source in additions else None, compiled[name].payload, source in additions)
        for name in sorted(data | shaders):
            self.add(name, "base" if name in additions else None, (project / name).read_bytes(), name in additions)
        for name, owner, payload, new in _changed_resources(project, assets, additions):
            self.add(name, owner, payload, new)
        if "joinery" not in runtime["packs"]:
            declare(runtime)
            for name, (key, payload) in compile_imports(project, godot, work).items():
                self.add(name, key, payload, True)

    def add(self, path, owner, data, new):
        if owner and owner not in self.runtime["packs"]:
            raise ValueError("Missing runtime owner for " + path)
        if path in self.owner:
            raise ValueError("Reused delta path " + path)
        self.owner[path] = owner
        if not new:
            # Do not pop after the first match. A regional pack may own
            # an additional copy of an embedded section or its remap.
            self.replace[path] = data
            return
        self.insert[owner][path] = data
        if not path.startswith(".godot/") and not path.endswith((".gdc", ".gd.remap")):
            contents = self.runtime["packs"][owner]["contents"]
            public = "res://" + path.removesuffix(".import").removesuffix(".remap")
            if public not in contents:
                contents.append(public)

    def split(self, opening, rows, candidates):
        self.joinery = _joinery(opening)
        self.transferred = frozenset(e.path for e in self.joinery.entries)
        rows["joinery"] = dict(id="joinery", preset=PRESET, artifact="joinery.pck", status="candidate_external")
        candidates["packs"].append(rows["joinery"])
        self.runtime["packs"]["joinery"].update(
            status="streamed_web_candidate", candidate_artifact="joinery.pck"
        )

    def apply(self, key, archive):
        entries = []
        for entry in archive.entries:
            name = entry.path
            if key == "opening" and name in self.transferred:
                continue
            # A Godot partial export can carry its own project.binary.
            # Only index.pck owns the boot settings. Preserve all satellite
            # copies byte for byte, regardless of which pack we process first.
            if name in self.owner and (name != "project.binary" or key == "base"):
                if name not in self.replace:
                    raise ValueError("New path already present in " + key + ": " + name)
                if self.owner[name] not in (None, key):
                    raise ValueError(f"Resource {name} must remain in {key}")
                if name == "project.binary":
                    _check_web_entry(entry.payload, self.replace[name])
                entry = entry.with_payload(self.replace[name])
                self.seen.add(name)
                if name.endswith((".gdc", ".gd.remap")):
                    self.code.setdefault(name, set()).add(key)
            entries.append(entry)
        for name, data in self.insert.get(key, {}).items():
            entries.append(_renamed(archive.entries[0], name, data))
            self.seen.add(name)
        return replace(archive, entries=tuple(entries), was_gzip=False)

    def finish(self, work):
        absent = set(self.owner) - self.seen
        if absent:
            raise ValueError("No native destination for " + str(sorted(absent)))
        for name, ids in self.code.items():
            if name.endswith(".gdc") and ids != self.code.get(name[:-1] + ".remap"):
                raise ValueError("Tokenizer and remap owners disagree for " + name)
        summary = {
            "replaced": len(self.replace),
            "added": {k: sorted(v) for k, v in self.insert.items()},
            "joinery_transfers": sorted(self.transferred),
            "repeated_code": {k: sorted(v) for k, v in self.code.items() if len(v) > 1},
        }
        (work / "grounded_inputs.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf8")
