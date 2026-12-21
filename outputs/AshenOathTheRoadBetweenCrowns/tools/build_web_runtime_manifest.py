#!/usr/bin/env python3
"""Bind one Web export, runtime-pack graph, shell, and source revision."""

from __future__ import annotations

import argparse
import gzip
import hashlib
import io
import json
import os
import re
import subprocess
import struct
import sys
import tempfile
import zlib
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlsplit
from deployment_policy import POLICY, check_budget, check_file_size, size_summary
from runtime_pack_artifacts import copy_runtime_pack_artifacts, copy_shell_assets
from runtime_pack_validation import require_valid_pack_graph
from web_engine_owned_buffers import enable_owned_pack_buffers, enable_packed_resource_probes, limit_heap_slack, overlap_save_open
from web_program_cache import enable_opening_programs
from delivery_release import WebDecoder, resource_identity


RELEASE_MANIFEST = "release_manifest.json"
MAX_TOTAL_BYTES = POLICY["max_deployment_bytes"]


def engine_gzip_cache_path(decoded: bytes) -> Path:
    """Retain expensive lossless encoding across clean export directories."""
    root = Path(__file__).resolve().parents[3]
    return root / ".release-gate" / "transport-cache" / (hashlib.sha256(decoded).hexdigest() + ".wasm.gz")


def pck_gzip_cache_path(decoded: bytes) -> Path:
    """Reuse the same verified PCK transport across clean exports and names."""
    root = Path(__file__).resolve().parents[3]
    return root / ".release-gate" / "transport-cache" / (hashlib.sha256(decoded).hexdigest() + ".pck.gz")


def retained_gzip(decoded: bytes, relative: str) -> bytes | None:
    """Reuse proven transport only when its entire decoded content is unchanged."""
    published = Path(__file__).resolve().parents[3] / "web"
    if relative == "index.wasm":
        candidates = sorted(published.glob("engine/*/index.wasm"))
        candidates.append(engine_gzip_cache_path(decoded))
    else:
        candidates = [published / relative]
        if relative.endswith(".pck"):
            candidates.append(pck_gzip_cache_path(decoded))
    best = None
    for candidate in candidates:
        try:
            if not candidate.is_file():
                continue
            packed = candidate.read_bytes()
            if (packed.startswith(b"\x1f\x8b") and gzip.decompress(packed) == decoded
                    and (best is None or len(packed) < len(best))):
                best = packed
        except (OSError, EOFError, zlib.error):
            continue
    return best


def try_libdeflate_gzip(payload: bytes, incumbent: bytes) -> bytes:
    """Try Mint's optional gzip encoder with room only for a strictly smaller stream."""
    if not sys.platform.startswith("linux"):
        return incumbent
    try:
        import ctypes
        lib = ctypes.CDLL("libdeflate.so.0")
        allocate = lib.libdeflate_alloc_compressor
        encode = lib.libdeflate_gzip_compress
        release = lib.libdeflate_free_compressor
    except (ImportError, OSError, AttributeError):
        return incumbent
    allocate.argtypes, allocate.restype = [ctypes.c_int], ctypes.c_void_p
    encode.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t]
    encode.restype = ctypes.c_size_t
    release.argtypes, release.restype = [ctypes.c_void_p], None
    compressor = allocate(12)
    if not compressor:  # Includes older encoders that do not support this level.
        return incumbent
    try:
        capacity = len(incumbent) - 1
        buffer = ctypes.create_string_buffer(capacity)
        written = encode(compressor, payload, len(payload), buffer, capacity)
        if not 0 < written <= capacity:
            return incumbent
        candidate = ctypes.string_at(buffer, written)
    except (MemoryError, OverflowError):
        return incumbent
    finally:
        release(compressor)
    try:
        if candidate[4:8] == bytes(4) and gzip.decompress(candidate) == payload:
            return candidate
    except (OSError, EOFError, zlib.error):
        pass
    return incumbent


def lossless_gzip(payload: bytes, optimize_large: bool = False) -> bytes:
    """Select the shortest verified encoding of the original payload."""
    packed = gzip.compress(payload, compresslevel=9, mtime=0)
    packed = try_libdeflate_gzip(payload, packed)
    # Optional build dependency; runtime clients still receive standard gzip.
    # Large already-compressed art packs do not benefit from this slow pass.
    if optimize_large or len(payload) <= 8 * 1024 * 1024:
        try:
            import zopfli.gzip
        except ImportError:
            pass
        else:
            candidate = zopfli.gzip.compress(payload, numiterations=5)
            if len(candidate) < len(packed):
                packed = candidate
    if gzip.decompress(packed) != payload:
        raise ValueError("Lossless gzip packaging changed decoded content")
    return packed


def optimize_menu_png(export_dir: Path) -> None:
    """Recompress image data without changing pixels, colour metadata or format."""
    from PIL import Image

    path = export_dir / "menu-background.png"
    if not path.is_file():
        return
    original = path.read_bytes()

    def chunks(payload):
        position = 8
        while position < len(payload):
            length = struct.unpack_from(">I", payload, position)[0]
            kind = payload[position + 4:position + 8]
            data = payload[position + 8:position + 8 + length]
            yield kind, data
            position += length + 12

    with Image.open(io.BytesIO(original)) as source:
        if source.format != "PNG" or getattr(source, "is_animated", False):
            return
        source.load()
        buffer = io.BytesIO()
        source.save(buffer, format="PNG", optimize=True, compress_level=9)
        old_chunks = list(chunks(original))
        new_chunks = list(chunks(buffer.getvalue()))
        if old_chunks[0] != new_chunks[0]:
            return
        idat = b"".join(data for kind, data in new_chunks if kind == b"IDAT")
        # PNG uses zlib too. Recompress its unchanged filtered scanlines with
        # the same optional lossless encoder used for small code packs.
        try:
            import zopfli.zlib
        except ImportError:
            pass
        else:
            scanlines = zlib.decompress(idat)
            compact_idat = zopfli.zlib.compress(scanlines, numiterations=5)
            if len(compact_idat) < len(idat):
                if zlib.decompress(compact_idat) != scanlines:
                    raise ValueError("Lossless PNG packaging changed scanlines")
                idat = compact_idat
        packed = bytearray(original[:8])
        replaced = False
        for kind, data in old_chunks:
            if kind == b"IDAT":
                if replaced:
                    continue
                data = idat
                replaced = True
            packed.extend(struct.pack(">I", len(data)) + kind + data)
            packed.extend(struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff))
        if len(packed) >= len(original):
            return
        with Image.open(io.BytesIO(packed)) as decoded:
            if decoded.mode != source.mode or decoded.size != source.size or decoded.tobytes() != source.tobytes():
                raise ValueError("Lossless menu PNG packaging changed image pixels")
        path.write_bytes(packed)
        print(f"Lossless menu PNG: {len(original)} -> {len(packed)} bytes")


def bind_root_pack_size(sizes: dict, root: Path) -> None:
    """The engine's progress contract uses the final decoded pack length."""
    payload = root.read_bytes()
    sizes["index.pck"] = len(gzip.decompress(payload) if payload.startswith(b"\x1f\x8b") else payload)


def prepare_engine_transport(export_dir: Path, encoding: str = "gzip", root_size: int | None = None) -> dict:
    """Give unchanged engine bytes an immutable URL independent of game releases."""
    names = ("index.js", "index.wasm", "index.audio.worklet.js", "index.audio.position.worklet.js")
    paths = [export_dir / name for name in names if (export_dir / name).is_file()]
    if not all((export_dir / name).is_file() for name in names[:2]):
        raise ValueError("Engine export is incomplete")
    digest = hashlib.sha256()
    # A transport change gets a new immutable URL, even for identical JS code.
    if encoding not in ("br", "gzip"):
        raise ValueError("Unsupported engine transport")
    directory = "engine-br" if encoding == "br" else "engine"
    digest.update(f"ashen-oath-engine:{encoding}-js-v1\0".encode())
    for path in paths:
        digest.update(path.name.encode("utf-8"))
        digest.update(bytes.fromhex(sha256(path)))
    stem = f"{directory}/{digest.hexdigest()[:24]}/index"
    target_dir = (export_dir / stem).parent
    target_dir.mkdir(parents=True, exist_ok=True)
    for path in paths:
        # Repackaging the root can reuse an already-addressed identical engine.
        # Windows rename cannot replace an existing destination; replace is atomic.
        path.replace(target_dir / path.name)
    html = export_dir / "index.html"
    text = html.read_text(encoding="utf-8")
    match = re.search(r"const GODOT_CONFIG\s*=\s*(\{[^\n]+\});", text)
    if not match:
        raise ValueError("Export has no Godot engine configuration")
    config = json.loads(match.group(1))
    config["executable"] = stem
    config["mainPack"] = "index.pck"
    sizes = config.setdefault("fileSizes", {})
    if root_size is None:
        bind_root_pack_size(sizes, export_dir / "index.pck")
    else:
        sizes["index.pck"] = root_size
    if "index.wasm" in sizes:
        sizes[stem + ".wasm"] = sizes.pop("index.wasm")
    text = text[:match.start(1)] + json.dumps(config, separators=(",", ":")) + text[match.end(1):]
    text, count = re.subn(r'<script src="index\.js"', '<script src="' + stem + '.js"', text, count=1)
    if count != 1:
        raise ValueError("Export engine script entry is missing")
    text = text.replace('href="index.wasm"', 'href="' + stem + '.wasm"')
    # Start the authenticated root transfer before synchronous WebGL setup.
    # The browser sees the AOZ1 stream after HTTP gzip decoding. Match exactly
    # the URL readBootPack uses, including that stream's digest, not the .gz.
    root = export_dir / "index.pck"
    if root.is_file() and 'id="engine-wasm"' in text:
        wire = root.read_bytes()
        if wire.startswith(b"\x1f\x8b"):
            wire = gzip.decompress(wire)
        if wire.startswith(b"AOZ1"):
            root_url = f"index.pck?build={hashlib.sha256(wire).hexdigest()}"
            text = re.sub(r' *<link id="engine-root"[^>]*>\n?', "", text)
            tag = f'<link id="engine-root" rel="preload" href="{root_url}" as="fetch" crossorigin="anonymous" fetchpriority="high">'
            text = text.replace('<link id="engine-wasm"', tag + '\n  <link id="engine-wasm"', 1)
    html.write_text(text, encoding="utf-8")
    return {"executable": stem, "script": stem + ".js", "wasm": stem + ".wasm", "script_encoding": encoding}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def compress_wasm(path: Path) -> None:
    payload = path.read_bytes()
    encoded_input = payload if payload.startswith(b"\x1f\x8b") else None
    if payload.startswith(b"\x1f\x8b"):
        payload = gzip.decompress(payload)
    if not payload.startswith(b"\x00asm"):
        raise ValueError("Cannot package a non-WebAssembly engine")
    # Engine code benefits from the bounded encoder even above the small-pack
    # threshold. Its decoded bytes and the required gzip format stay identical.
    candidates = [item for item in (encoded_input, retained_gzip(payload, "index.wasm")) if item is not None]
    packed = min(candidates, key=len) if candidates else lossless_gzip(payload, optimize_large=True)
    if gzip.decompress(packed) != payload:
        raise ValueError("WebAssembly lossless transport round trip failed")
    # The cache is optional and never changes the engine's decoded identity.
    # Lock only the optional cache write. A stale encoder must not overwrite a
    # stronger stream saved by another isolated build after our first read.
    cached = engine_gzip_cache_path(payload)
    lock = cached.with_name(cached.name + ".lock")
    lock_fd = None
    temporary = None
    try:
        cached.parent.mkdir(parents=True, exist_ok=True)
        lock_fd = os.open(lock, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
        existing = cached.read_bytes() if cached.is_file() else None
        if existing is not None and len(existing) < len(packed):
            try:
                if gzip.decompress(existing) == payload:
                    packed = existing
            except (OSError, EOFError, zlib.error):
                pass
        if existing != packed:
            with tempfile.NamedTemporaryFile(dir=cached.parent, delete=False, suffix=".tmp") as stream:
                temporary = Path(stream.name)
                stream.write(packed)
            temporary.replace(cached)
    except OSError:
        pass  # A disposable cache must not make a valid export fail.
    finally:
        if temporary is not None:
            try:
                temporary.unlink(missing_ok=True)
            except OSError:
                pass
        if lock_fd is not None:
            os.close(lock_fd)
            try:
                lock.unlink(missing_ok=True)
            except OSError:
                pass
    path.write_bytes(packed)


def compress_engine_script(path: Path) -> None:
    payload = path.read_bytes()
    if payload.startswith(b"\x1f\x8b"):
        payload = gzip.decompress(payload)
    payload = enable_owned_pack_buffers(payload)
    payload = enable_opening_programs(overlap_save_open(limit_heap_slack(enable_packed_resource_probes(payload))))
    # Keep unchanged engine URLs/cache identity stable across story-only builds.
    packed = gzip.compress(payload, compresslevel=9, mtime=0)
    if gzip.decompress(packed) != payload:
        raise ValueError("Engine JavaScript lossless transport round trip failed")
    path.write_bytes(packed)


def retain_pck_gzip(decoded: bytes, packed: bytes) -> bytes:
    """Remember the smallest verified stream without waiting for another build."""
    if gzip.decompress(packed) != decoded:
        raise ValueError("PCK gzip cache input changed decoded content")
    cached = pck_gzip_cache_path(decoded)
    lock = cached.with_name(cached.name + ".lock")
    lock_fd = None
    temporary = None
    try:
        cached.parent.mkdir(parents=True, exist_ok=True)
        lock_fd = os.open(lock, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
        existing = cached.read_bytes() if cached.is_file() else None
        if existing is not None and existing != packed and len(existing) <= len(packed):
            try:
                if gzip.decompress(existing) == decoded:
                    packed = existing
            except (OSError, EOFError, zlib.error):
                pass
        if existing != packed:
            with tempfile.NamedTemporaryFile(dir=cached.parent, delete=False, suffix=".tmp") as stream:
                temporary = Path(stream.name)
                stream.write(packed)
            temporary.replace(cached)
    except OSError:
        pass  # A disposable cache must not make a valid export fail.
    finally:
        if temporary is not None:
            try:
                temporary.unlink(missing_ok=True)
            except OSError:
                pass
        if lock_fd is not None:
            os.close(lock_fd)
            try:
                lock.unlink(missing_ok=True)
            except OSError:
                pass
    return packed


def compress_pck_transport(export_dir: Path, *, fresh_pack_inputs: bool = False) -> None:
    pck_files = [export_dir / "index.pck"]
    packs_dir = export_dir / "packs"
    if packs_dir.is_dir():
        pck_files.extend(sorted(packs_dir.glob("*.pck")))
    for path in pck_files:
        if not path.is_file():
            raise ValueError(f"missing PCK transport artifact: {path.name}")
        payload = path.read_bytes()
        if payload.startswith(b"\x1f\x8b"):
            decoded = gzip.decompress(payload)
        else:
            decoded = payload
        if not decoded.startswith(b"GDPC"):
            raise ValueError(f"{path.name} is not a valid Godot PCK payload")
        retained = retained_gzip(decoded, path.relative_to(export_dir).as_posix())
        if payload.startswith(b"\x1f\x8b"):
            # --pack-dir also accepts precompressed candidate artifacts. An
            # uncached external pack gets the same comparison as a raw export.
            if retained is None and fresh_pack_inputs and path.parent == packs_dir:
                retained = lossless_gzip(decoded)
            packed = min((item for item in (payload, retained) if item is not None), key=len)
        else:
            packed = retained or lossless_gzip(decoded)
        packed = retain_pck_gzip(decoded, packed)
        if gzip.decompress(packed) != decoded:
            raise ValueError(f"{path.name} gzip transport failed its lossless round trip")
        if packed == payload:
            continue
        temporary = path.with_name(path.name + ".tmp")
        try:
            temporary.write_bytes(packed)
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)


def git_value(repo: Path, *args: str) -> str:
    try:
        return subprocess.check_output(
            ["git", "-C", str(repo), *args], text=True, stderr=subprocess.DEVNULL
        ).strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def artifact_encoding(record: dict, engine: dict) -> str:
    path = record["path"]
    if path.endswith(".pck") or path.startswith("packs/"):
        return "gzip"
    if path == engine["wasm"] or (path == engine["script"] and engine.get("script_encoding")):
        return "br" if path.startswith("engine-br/") else "gzip"
    return ""


def inspect_packaged_export(export_dir: Path) -> dict:
    """Check stored transport bytes and decoded pack identities before publishing."""
    manifest = json.loads((export_dir / RELEASE_MANIFEST).read_text(encoding="utf-8-sig"))
    records = manifest["artifacts"]
    by_path = {entry["path"]: entry for entry in records}
    if len(by_path) != len(records):
        raise ValueError("Duplicate artifact paths in release manifest")
    actual_paths = {p.relative_to(export_dir).as_posix() for p in export_dir.rglob("*") if p.is_file()}
    if actual_paths != set(by_path) | {RELEASE_MANIFEST}:
        raise ValueError("Web directory has missing or unlisted transport files")
    engine = manifest.get("engine", {"script": "index.js", "wasm": "index.wasm"})
    required = {"index.html", engine["script"], engine["wasm"], "index.pck", "runtime_pack_manifest.json"}
    if not required.issubset(by_path):
        raise ValueError("Required Web artifacts are missing")
    decoder = WebDecoder(export_dir, manifest["delivery"]) if "delivery" in manifest else None
    total = 0
    for relative, entry in by_path.items():
        path = (export_dir / relative).resolve()
        if not path.is_relative_to(export_dir) or path == export_dir:
            raise ValueError(f"Artifact escapes export directory: {relative}")
        total += path.stat().st_size
        check_file_size(relative, path.stat().st_size)
        if path.stat().st_size != entry["bytes"] or sha256(path) != entry["sha256"]:
            raise ValueError(f"Artifact size/hash mismatch: {relative}")
        encoding = artifact_encoding(entry, engine)
        if encoding:
            observed = {"path": relative}
            decoded = resource_identity(observed, path.read_bytes(), encoding, decoder)
            if relative == engine["script"]:
                decoded.decode("utf-8")
            if relative == engine["wasm"] and not decoded.startswith(b"\x00asm"):
                raise ValueError("Engine is not WebAssembly")
            for field in ("content_encoding", "decoded_bytes", "decoded_sha256", "wire_bytes", "wire_sha256", "delivery", "blocks"):
                if entry.get(field) != observed.get(field):
                    raise ValueError(f"Stale {field} in {relative}")
    if total != manifest["artifacts_total_bytes"]:
        raise ValueError("Manifest aggregate size does not match its artifacts")
    directory_bytes = total + (export_dir / RELEASE_MANIFEST).stat().st_size
    warnings = check_budget(directory_bytes)
    check_file_size(RELEASE_MANIFEST, (export_dir / RELEASE_MANIFEST).stat().st_size)
    if manifest.get("deployment_policy") != POLICY:
        raise ValueError("Release deployment policy is missing or stale")
    if manifest["root_pck"] != by_path["index.pck"] or manifest["runtime_pack_manifest"] != by_path["runtime_pack_manifest.json"]:
        raise ValueError("Release identity references do not match artifact records")
    runtime = json.loads((export_dir / "runtime_pack_manifest.json").read_text(encoding="utf-8-sig"))
    require_valid_pack_graph(runtime)
    if runtime["release_id"] != manifest["build_id"]:
        raise ValueError("Runtime and release build identities differ")
    if runtime.get("max_deployment_bytes") != POLICY["max_deployment_bytes"] or runtime.get("deployment_policy_id") != POLICY["id"]:
        raise ValueError("Runtime deployment policy is missing or stale")
    runtime_packs = runtime["packs"]
    declared_packs = {p["id"]: p for p in manifest["packs"]}
    if len(declared_packs) != len(manifest["packs"]) or set(runtime_packs) != set(declared_packs):
        raise ValueError("Runtime and release pack sets differ")
    for pack_id, pack in runtime_packs.items():
        declared = declared_packs[pack_id]
        if pack["version"] != manifest["build_id"]:
            raise ValueError(f"Pack version drift: {pack_id}")
        for key in ("url", "bytes", "sha256", "dependencies"):
            if pack.get(key) != declared.get(key):
                raise ValueError(f"Pack metadata drift: {pack_id}/{key}")
        if any(dep not in runtime_packs for dep in pack.get("dependencies", [])):
            raise ValueError(f"Unknown pack dependency: {pack_id}")
        if str(pack.get("status", "")).startswith("embedded"):
            continue
        url = urlsplit(pack["url"])
        entry = by_path.get(url.path)
        if url.scheme or url.netloc or entry is None:
            raise ValueError(f"Missing local pack: {pack_id}")
        if entry.get("decoded_bytes") != pack["bytes"] or entry.get("decoded_sha256") != pack["sha256"]:
            raise ValueError(f"Runtime pack does not match decoded delivery bytes: {pack_id}")
        if pack["sha256"] not in url.query:
            raise ValueError(f"Pack URL lacks content identity: {pack_id}")
    summary = size_summary(records, runtime)
    if manifest.get("size_summary") != summary:
        raise ValueError("Release size breakdown is stale")
    return {"build_id": manifest["build_id"], "artifacts": len(records), "directory_bytes": directory_bytes,
            "deployment_policy": POLICY, "warnings": warnings, "size_summary": summary}


def inject_shell_identity(html_path: Path, build_id: str) -> None:
    text = html_path.read_text(encoding="utf-8")
    replacement = json.dumps(build_id)
    text, shell_count = re.subn(
        r"const SHELL_BUILD_ID\s*=\s*['\"][^'\"]*['\"]\s*;",
        f"const SHELL_BUILD_ID = {replacement};",
        text,
        count=1,
    )
    text, pack_count = re.subn(
        r"const RUNTIME_PACK_CONTRACT\s*=\s*['\"][^'\"]*['\"]\s*;",
        f"const RUNTIME_PACK_CONTRACT = {replacement};",
        text,
        count=1,
    )
    if shell_count != 1 or pack_count != 1:
        raise ValueError("index.html does not contain injectable shell identity constants")
    html_path.write_text(text, encoding="utf-8")


def build_manifest(export_dir: Path, runtime_manifest_path: Path, source_commit: str = "", engine: dict | None = None, delivery: dict | None = None) -> dict:
    runtime = json.loads(runtime_manifest_path.read_text(encoding="utf-8-sig"))
    require_valid_pack_graph(runtime)
    build_id = str(runtime.get("release_id") or runtime.get("build_id") or "").strip()
    if not build_id:
        raise ValueError("runtime pack manifest has no release identity")
    declared_commit = str(runtime.get("generated_from_commit", "")).strip()
    if source_commit and declared_commit and source_commit != declared_commit:
        raise ValueError(f"source commit mismatch: runtime={declared_commit} requested={source_commit}")
    source_commit = source_commit or declared_commit
    if not source_commit:
        raise ValueError("runtime pack manifest has no source commit")

    sidecar = export_dir / "runtime_pack_manifest.json"
    if not sidecar.is_file():
        raise ValueError("export is missing runtime_pack_manifest.json")
    if sidecar.read_bytes() != runtime_manifest_path.read_bytes():
        raise ValueError("exported runtime pack manifest differs from the source manifest")
    html = export_dir / "index.html"
    if not html.is_file():
        raise ValueError("export is missing index.html")
    inject_shell_identity(html, build_id)

    files = sorted(
        path for path in export_dir.rglob("*")
        if path.is_file() and path.name != RELEASE_MANIFEST
    )
    engine = engine or {"executable": "index", "script": "index.js", "wasm": "index.wasm"}
    decoder = WebDecoder(export_dir, delivery) if delivery else None
    records = []
    for path in files:
        record = {
            "path": path.relative_to(export_dir).as_posix(),
            "bytes": path.stat().st_size,
            "sha256": sha256(path),
        }
        encoding = artifact_encoding(record, engine)
        if encoding:
            decoded = resource_identity(record, path.read_bytes(), encoding, decoder)
            if record["path"] == engine["wasm"] and not decoded.startswith(b"\x00asm"):
                raise ValueError("Compressed engine is not WebAssembly")
            if record["path"] == engine["script"]:
                decoded.decode("utf-8")
        records.append(record)
    by_path = {item["path"]: item for item in records}
    required = {"index.html", engine["script"], engine["wasm"], "index.pck", "runtime_pack_manifest.json"}
    missing = sorted(required - by_path.keys())
    if missing:
        raise ValueError("missing required Web artifacts: " + ", ".join(missing))

    pack_records = []
    for pack_id, pack in runtime.get("packs", {}).items():
        url = str(pack.get("url", ""))
        digest = str(pack.get("sha256", "")).lower()
        embedded = str(pack.get("status", "")).startswith("embedded")
        if not embedded and (not digest or digest not in url):
            raise ValueError(f"{pack_id}: URL is not keyed by its content hash")
        pack_records.append({
            "id": str(pack_id),
            "url": url,
            "bytes": int(pack.get("bytes", 0)),
            "sha256": digest,
            "dependencies": list(pack.get("dependencies", [])),
            "embedded": embedded,
        })

    compatibility_payload = json.dumps({
        "build_id": build_id,
        "source_commit": source_commit,
        "root_pck": by_path["index.pck"]["sha256"],
        "packs": [{"id": item["id"], "sha256": item["sha256"]} for item in pack_records],
    }, sort_keys=True, separators=(",", ":")).encode("utf-8")
    total_bytes = sum(int(item["bytes"]) for item in records)
    check_budget(total_bytes)
    return {
        "schema_version": 3 if delivery else 2,
        **({"delivery": delivery} if delivery else {}),
        "engine": engine,
        "project": "Ashen Oath",
        "build_id": build_id,
        "source": {
            "git_commit": source_commit,
            "dirty": bool(runtime.get("source_dirty", False)),
        },
        "generated_at_utc": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "compatibility_key": hashlib.sha256(compatibility_payload).hexdigest(),
        "runtime_pack_manifest": by_path["runtime_pack_manifest.json"],
        "root_pck": by_path["index.pck"],
        "artifacts_total_bytes": total_bytes,
        "deployment_policy": POLICY,
        "size_summary": size_summary(records, runtime),
        "artifacts": records,
        "packs": pack_records,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("export_dir", type=Path)
    parser.add_argument("--runtime-pack-manifest", type=Path)
    parser.add_argument("--source-commit", default="")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--compress-wasm", action="store_true")
    parser.add_argument("--index-voices", action="store_true", help="Index the complete voice catalog inside the Godot root pack")
    parser.add_argument("--pack-dir", type=Path, help="Copy and verify every external manifest pack and required shell assets before packaging")
    parser.add_argument("--check-existing", action="store_true", help="Read-only package identity/size inspection; no game execution")
    args = parser.parse_args()
    export_dir = args.export_dir.resolve()
    if not export_dir.is_dir():
        print(f"missing export directory: {export_dir}", file=sys.stderr)
        return 2
    if args.check_existing:
        try:
            print(json.dumps(inspect_packaged_export(export_dir)))
            return 0
        except (OSError, ValueError, TypeError, KeyError) as error:
            print(f"PACKAGE INTEGRITY: {error}", file=sys.stderr)
            return 1
    runtime_manifest = (args.runtime_pack_manifest or (export_dir / "runtime_pack_manifest.json")).resolve()
    if not runtime_manifest.is_file():
        print(f"missing runtime pack manifest: {runtime_manifest}", file=sys.stderr)
        return 2
    source_commit = args.source_commit
    if not source_commit:
        source_commit = git_value(Path(__file__).resolve().parents[3], "rev-parse", "HEAD")
    try:
        runtime = json.loads(runtime_manifest.read_text(encoding="utf-8-sig"))
        require_valid_pack_graph(runtime)
        if args.pack_dir:
            copy_runtime_pack_artifacts(export_dir, runtime, args.pack_dir)
            copy_shell_assets(export_dir, Path(__file__).resolve().parents[1])
        if args.index_voices:
            from index_web_voice_takes import index_exported_voices
            index_exported_voices(export_dir / 'index.pck')
        optimize_menu_png(export_dir)
        if args.compress_wasm:
            compress_wasm(export_dir / "index.wasm")
        compress_engine_script(export_dir / "index.js")
        compress_pck_transport(export_dir, fresh_pack_inputs=args.pack_dir is not None)
        engine = prepare_engine_transport(export_dir)
        manifest = build_manifest(export_dir, runtime_manifest, source_commit, engine)
    except (OSError, ValueError, TypeError, json.JSONDecodeError) as error:
        print(f"WEB RELEASE MANIFEST: FAIL - {error}", file=sys.stderr)
        return 1
    output = (args.output or (export_dir / RELEASE_MANIFEST)).resolve()
    # The manifest ships too. Compact metadata retains every field and hash.
    output.write_text(json.dumps(manifest, separators=(",", ":")) + "\n", encoding="utf-8")
    if output == export_dir / RELEASE_MANIFEST:
        try:
            inspection = inspect_packaged_export(export_dir)
            for warning in inspection["warnings"]:
                print(f"PACKAGE WARNING: {warning}", file=sys.stderr)
        except (OSError, ValueError, TypeError, KeyError) as error:
            print(f"PACKAGE INTEGRITY: {error}", file=sys.stderr)
            return 1
    print(
        f"WEB RELEASE MANIFEST: PASS ({len(manifest['artifacts'])} artifacts, "
        f"{manifest['artifacts_total_bytes'] / 1048576:.1f} MB, "
        f"PCK {manifest['root_pck']['sha256']})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
