"""Assemble a new lossless Web release away from web/.

Inputs are an immutable, complete native export (or its last packaged
equivalent), exact Godot script overlays, and compiler-checked texture
replacements. The first migration may change ownership, never logical IDs.
The staging directory is also suitable for a follow-up script-only build.
"""

from __future__ import annotations
import argparse
from collections import Counter
from dataclasses import replace
from datetime import datetime, timezone
import json
from pathlib import Path
import re
import shutil
import subprocess
from urllib.parse import urlsplit

from compact_runtime_packs import encode_archive, parse_archive
from build_web_runtime_manifest import build_manifest, inspect_packaged_export, prepare_engine_transport
from delivery_layout import Layout, CLOSEUPS, VisitDetails, geometry_groups
from delivery_release import decoded_pck, digest, http_body
from encode_delivery import Delivery
from optimize_web_resources import read_blocks
from runtime_pack_validation import require_valid_pack_graph

PROJECT = Path(__file__).resolve().parents[1]
MIB = 1024**2


def read(path):
    return json.loads(path.read_bytes())


def write(path, data):
    path.write_bytes((json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n").encode())


def git(*args):
    return subprocess.check_output(["git", *args], cwd=PROJECT, text=True, encoding="utf-8").strip()


def normalized(data):
    # Compare the whole native object or tokenizer stream, not merely its name.
    if data[:8] == b"RSCC\2\0\0\0":
        return b"RSRC" + read_blocks(data)
    if data[:4] == b"GDSC" and data[12:16] == b"\x28\xb5\x2f\xfd":
        import zstandard as zs

        length = int.from_bytes(data[8:12], "little")
        tokens = zs.ZstdDecompressor().decompress(data[12:], max_output_size=length)
        if len(tokens) != length:
            raise ValueError("Invalid tokenizer")
        return data[:12] + tokens
    return data


def inventory(archive):
    return Counter((e.path, digest(normalized(e.payload))) for e in archive.entries)


def audit(before, after):
    if before != after:
        missing = [p for p, _ in (before - after).keys()]
        added = [p for p, _ in (after - before).keys()]
        raise ValueError(
            f"Output changed resources. Missing/different: {missing[:5]}, new/different: {added[:5]}"
        )


def scripts(overlay, files):
    if not files:
        return {}
    if not overlay:
        raise ValueError("Missing Godot script export")
    by_path = {e.path: e for e in parse_archive(overlay.read_bytes()).entries}
    result = {}
    for name in sorted(files):
        if not (name.startswith("scripts/") and name.endswith(".gd") and (PROJECT / name).is_file()):
            raise ValueError(f"Unsupported overlay source: {name}")
        compiled = by_path[name + "c"]
        remap = by_path[name + ".remap"]
        if (
            not compiled.payload.startswith(b"GDSC")
            or ("res://" + compiled.path).encode() not in remap.payload
        ):
            raise ValueError("Missing code or stale script remap: " + name)
        result.update({compiled.path: compiled, remap.path: remap})
    return result


def compress_engine(original, stage, release, cache, root_bytes):
    import brotli
    from web_engine_owned_buffers import enable_packed_resource_probes, limit_heap_slack, overlap_save_open
    from web_program_cache import enable_opening_programs

    engine = release["engine"]
    parent = (original / engine["script"]).parent
    for suffix in (".js", ".wasm", ".audio.worklet.js", ".audio.position.worklet.js"):
        name = "index" + suffix
        data = (parent / name).read_bytes()
        if suffix in (".js", ".wasm"):
            raw = http_body(data, engine.get("script_encoding", "gzip"))
            if suffix == ".js":
                raw = enable_opening_programs(overlap_save_open(limit_heap_slack(enable_packed_resource_probes(raw))))
            path = cache / (digest(raw) + ".br")
            if not path.exists():
                path.write_bytes(brotli.compress(raw, quality=11, lgwin=24))
            data = path.read_bytes()
            if brotli.decompress(data) != raw:
                raise ValueError("Brotli engine identity mismatch: " + name)
        (stage / name).write_bytes(data)
    return prepare_engine_transport(stage, encoding="br", root_size=root_bytes)


def render_shell(original, stage, release, poster):
    template = (PROJECT / "web_boot_shell.html").read_text(encoding="utf8")
    previous = (original / "index.html").read_text(encoding="utf-8")
    config = json.loads(re.search(r"const GODOT_CONFIG\s*=\s*(\{[^\n]+\});", previous)[1])
    config["executable"] = "index"
    wasm = release["engine"]["wasm"]
    config["fileSizes"]["index.wasm"] = config["fileSizes"].pop(wasm)
    page = template.replace("$GODOT_PROJECT_NAME", re.search(r"<title>([^<]+)</title>", previous)[1])
    page = page.replace("$GODOT_HEAD_INCLUDE", "").replace("$GODOT_URL", "index.js")
    page = page.replace("$GODOT_CONFIG", json.dumps(config, separators=(",", ":")))
    page = page.replace("menu-background.png", poster)
    if "$GODOT_" in page or poster not in page:
        raise ValueError("Unresolved Web shell")
    (stage / "index.html").write_bytes(page.encode())


def output_pack(stage, codec, key, archive, source, retained, runtime, rows):
    name = "packs/" + key + ".pck"
    prior = source / name
    reuse = retained.get(key)
    packed, native, wire = codec.encode(
        archive, prior.read_bytes() if prior.is_file() else None, reuse.read_bytes() if reuse else None,
        opening=key == "opening",
    )
    (stage / name).write_bytes(packed)
    sha = digest(native)
    url = name + "?sha256=" + sha
    if wire:
        url += "&wire=" + wire["sha256"]
    runtime["packs"][key].update(
        url=url,
        bytes=len(native),
        sha256=sha,
        cache_key=sha,
        candidate_bytes=len(native),
        candidate_sha256=sha,
    )
    rows[key].update(
        bytes=len(native), sha256=sha, log="Native pack reconstructed from exact release transport."
    )
    return len(packed)


def assemble(
    original, staging, build, cache, script_pack=None, replacements=None, wardrobe=(), retained=None,
    grounded_godot=None,
):
    """Build beside web/. Any failure leaves both source and live bundle intact."""
    original = original.resolve()
    staging = staging.resolve()
    stage = staging / "web"
    if stage.is_relative_to(PROJECT.parents[1]) or stage.is_relative_to(original):
        raise ValueError("Use an isolated output outside the checkout and prior release")
    stage.mkdir(parents=True, exist_ok=True)
    if any(stage.iterdir()):
        raise ValueError("Use a fresh staging folder")
    cache.mkdir(parents=True, exist_ok=True)
    if git("status", "--porcelain"):
        raise ValueError("Commit source work before packaging")
    source = git("rev-parse", "HEAD")
    version = "web-stream-" + source[:12]
    now = datetime.now(timezone.utc).isoformat()
    release = read(original / "release_manifest.json")
    inspect_packaged_export(original)
    runtime = read(original / "runtime_pack_manifest.json")
    candidates = read(PROJECT / "runtime_pack_candidates.json")
    if candidates["build_id"] != runtime["build_id"]:
        raise ValueError("Use the candidate inventory from the same revision")
    rows = {r["id"]: r for r in candidates["packs"]}
    if set(rows) != set(runtime["packs"]):
        raise ValueError("Stale candidate list")
    prior_source = release["source"]["git_commit"]
    changes = git(
        "diff",
        "--relative",
        "--name-only",
        prior_source,
        source,
        "--",
        "scripts",
        "assets",
        "assets_external",
        "shaders",
        "data",
        "scenes",
        "project.godot",
    ).splitlines()
    tokens = scripts(script_pack, changes) if not grounded_godot else {}
    written_scripts = set()
    replacements = replacements or {}
    consumed = set()
    owners = Layout(wardrobe)
    original_ids = sorted(k for k in runtime["packs"] if k != "base")
    first_migration = CLOSEUPS not in original_ids
    if not first_migration and replacements:
        raise ValueError("Use a full fresh native export to replace textures")

    delta = None
    if grounded_godot:
        from grounded_delivery import GroundedDelta

        if first_migration or replacements or script_pack:
            raise ValueError("Use the grounded overlay on an existing lossless release only")
        added = set(git(
            "diff", "--relative", "--no-renames", "--diff-filter=A", "--name-only",
            prior_source, source, "--", "scripts", "assets", "assets_external", "shaders", "data", "scenes",
        ).splitlines())
        delta = GroundedDelta(
            PROJECT, staging / "compiler", grounded_godot.resolve(strict=True),
            changes, added, runtime, scripts,
        )

    def archive(name):
        if name == "joinery" and delta and delta.joinery is not None:
            return delta.joinery
        pack = (
            original / urlsplit(runtime["packs"][name]["url"]).path
            if name != "base"
            else original / "index.pck"
        )
        data = decoded_pck(pack, release)
        if name != "base" and digest(data) != runtime["packs"][name]["sha256"]:
            raise ValueError("Prior native identity: " + name)
        return parse_archive(data)

    if delta and "joinery" not in original_ids:
        delta.split(archive("opening"), rows, candidates)
        original_ids = sorted(original_ids + ["joinery"])

    def revised(key, a):
        if delta:
            return delta.apply(key, a)
        entries = []
        for e in a.entries:
            if e.path in replacements:
                if e.path in consumed:
                    raise ValueError("Ambiguous source texture: " + e.path)
                consumed.add(e.path)
                e = replacements[e.path]
            if e.path in tokens:
                written_scripts.add(e.path)
                e = tokens[e.path]
            entries.append(e)
        return replace(a, entries=tuple(entries), was_gzip=False)

    codec = Delivery(build / "stream.wasm", cache, level=19)
    visits = None
    if not first_migration:
        visits = VisitDetails(runtime, revised("opening", archive("opening")), archive)

    def inputs():
        for key in original_ids:
            native = archive(key)
            record = delta.apply(key, native) if delta else native
            yield key, record

    delivery = codec.prepare(stage, geometry_groups(inputs()), build / "zstd-license.txt")
    retained = retained or {}
    expected = Counter()
    reports = {}

    # Keep staging bounded to one pack, its transferred records and the
    # two small pending shared groups. Headers are opaque except the directory.
    def emit(k, a):
        n = output_pack(stage, codec, k, a, original, retained, runtime, rows)
        reports[k] = n
        if n > MIB * 5:
            print("packed", k, n, flush=True)

    for key in original_ids:
        record = revised(key, archive(key))
        # Audit the original inventory independently of both transfer passes.
        expected.update(inventory(record))
        if visits:
            record = visits.apply(key, record)
        if first_migration:
            record = owners.take(key, record)
            if key == "actor_shared":
                shared = record
                continue
            if key == "opening":
                template = replace(record, entries=())
        emit(key, record)
        del record
    if first_migration:
        owners.publish(runtime)
        rows[CLOSEUPS] = dict(
            id=CLOSEUPS,
            preset=runtime["pack_presets"][CLOSEUPS],
            artifact=CLOSEUPS + ".pck",
            status="candidate_external",
        )
        candidates["packs"].append(rows[CLOSEUPS])
        for key, part in owners.emit(template, shared).items():
            emit(key, part)
    base = revised("base", archive("base"))
    if delta:
        delta.finish(staging)
    if set(replacements) != consumed:
        raise ValueError("Unused texture replacements")
    extras = tuple(entry for name, entry in tokens.items() if name not in written_scripts)
    base = replace(base, entries=base.entries + extras)
    baseline = encode_archive(base)
    base_sha = digest(baseline)
    runtime["packs"]["base"].update(
        candidate_bytes=len(baseline),
        candidate_sha256=base_sha,
        embedded_source_bytes=len(baseline),
        embedded_source_sha256=base_sha,
    )
    rows["base"].update(
        bytes=len(baseline), sha256=base_sha, log="Root inputs prior to embedding the release manifest."
    )
    del baseline
    for row in runtime["packs"].values():
        row["version"] = version
    runtime.update(
        build_id=version,
        release_id=version,
        generated_from_commit=source,
        generated_at_utc=now,
        source_dirty=False,
        total_bytes=sum(r["bytes"] for r in runtime["packs"].values()),
    )
    require_valid_pack_graph(runtime)
    sidecar = stage / "runtime_pack_manifest.json"
    write(sidecar, runtime)
    code = sidecar.read_bytes()
    base = replace(
        base, entries=tuple(e.with_payload(code) if e.path == sidecar.name else e for e in base.entries)
    )
    expected.update(inventory(base))
    root = codec.root(base, stage)
    render_shell(original, stage, release, delivery["poster"]["path"])
    engine = compress_engine(original, stage, release, cache, len(root))
    shutil.copyfile(original / "index.png", stage / "index.png")
    del base, root, codec
    new = build_manifest(stage, sidecar, source, engine, delivery)
    write(stage / "release_manifest.json", new)
    result = inspect_packaged_export(stage)
    actual = Counter()
    for path in sorted(stage.rglob("*.pck")):
        pack = parse_archive(decoded_pck(path, new))
        actual.update(inventory(pack))
    audit(expected, actual)
    for row in rows.values():
        row["version"] = version
    candidates.update(
        build_id=version,
        generated_from_commit=source,
        generated_at_utc=now,
        source_dirty=False,
        total_bytes=sum(r["bytes"] for r in rows.values()),
    )
    candidates["selected_web_export"] = dict(
        build_id=version,
        artifact_directory="web",
        generated_from_commit=source,
        artifacts_total_bytes=new["artifacts_total_bytes"],
        root_pck_sha256=new["root_pck"]["sha256"],
        note="Lossless Web delivery. Browser and gameplay acceptance pending.",
    )
    write(staging / "runtime_pack_candidates.json", candidates)
    overhead = (stage / "release_manifest.json").stat().st_size
    sizes = {
        mode: new["size_summary"]["opening_required_" + mode]["transport_bytes"] + overhead
        for mode in ("balanced_potato", "quality")
    }
    total = result["directory_bytes"]
    receipt = dict(
        build_id=version,
        source_commit=source,
        previous_build=release["build_id"],
        directory_bytes=total,
        initial_with_manifest=sizes,
        resources=sum(actual.values()),
        release_manifest_sha256=digest((stage / "release_manifest.json").read_bytes()),
        root_sha256=new["root_pck"]["sha256"],
        native_root_sha256=new["root_pck"]["decoded_sha256"],
    )
    write(staging / "receipt.json", receipt)
    print(json.dumps(receipt, indent=2), flush=True)
    if total >= 180 * MIB or max(sizes.values()) >= 60 * MIB:
        raise ValueError("Delivery exceeds the requested budget")
    if git("rev-parse", "HEAD") != source or git("status", "--porcelain"):
        raise ValueError("Source changed during packaging")
    return receipt


def migrate_surfaces(original, godot, cache):
    """Compile eligible maps once for a legacy native input. Newer exports
    already contain the verified sources and retain their original owners."""
    from pack_surface_sources import compile_surfaces, compile_wardrobe

    release = read(original / "release_manifest.json")
    maps = []
    clothes = []
    for file in sorted((original / "packs").glob("*.pck")):
        entries = parse_archive(decoded_pck(file, release)).entries
        maps.extend(
            e
            for e in entries
            if e.path.endswith(".jpg.import") or (e.path.endswith(".ctex") and ".jpg-" in e.path)
        )
        if file.stem.startswith(("actor_c", "actor_p", "actor_shared")):
            clothes.extend(e for e in entries if e.path.endswith((".png.import", ".ctex")))
    terrain, proof = compile_surfaces(maps, PROJECT, godot, cache)
    wardrobe, receipt = compile_wardrobe(clothes, PROJECT, godot, cache)
    write(cache / "imported-surfaces.json", proof)
    write(cache / "wardrobe.json", receipt)
    return terrain | wardrobe, {path for row in receipt.values() for path in row["source"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path, help="Previous aligned web/ or fresh native release")
    parser.add_argument("staging", type=Path, help="Output parent, outside Git")
    parser.add_argument("build", type=Path, help="Directory produced by build_delivery_decoder.py")
    parser.add_argument("--cache", type=Path, required=True)
    parser.add_argument(
        "--script-pack", type=Path, help="Godot export of every changed GDScript and remap"
    )
    parser.add_argument("--godot", type=Path, help="Required for surface migration or --grounded")
    parser.add_argument("--grounded", action="store_true", help="Compile changed scripts, registered models and maps")
    parser.add_argument("--retained", type=Path, help="Existing packs folder. Reuse only after exact WASM decode.")
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    replacements = {}
    references = set()
    if CLOSEUPS not in read(args.original / "runtime_pack_manifest.json")["packs"]:
        if not args.godot:
            parser.error("Supply Godot for the surface migration")
        replacements, references = migrate_surfaces(args.original, args.godot, args.cache)
    if args.grounded and not args.godot:
        parser.error("Provide --godot to build the reviewed delta")
    retained = {p.stem: p for p in args.retained.glob("*.pck")} if args.retained else {}
    assemble(
        args.original, args.staging, args.build, args.cache, args.script_pack, replacements, references,
        retained, grounded_godot=args.godot if args.grounded else None,
    )


if __name__ == "__main__":
    main()
