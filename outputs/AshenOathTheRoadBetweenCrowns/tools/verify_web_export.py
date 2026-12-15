import argparse
import gzip
import hashlib
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path
from urllib.parse import unquote, urlsplit

from deployment_policy import POLICY
from delivery_release import decoded_pck, http_body
from runtime_pack_validation import validate_pack_graph

MAX_TOTAL_MB = POLICY["max_deployment_bytes"] / (1024 * 1024)
MAX_PCK_MB = 60.0
EXPECTED_FILES = {
    "index.html",
    "index.js",
    "index.wasm",
    "index.pck",
    "index.png",
    "index.audio.worklet.js",
    "index.audio.position.worklet.js",
    "runtime_pack_manifest.json",
    "release_manifest.json",
}
FORBIDDEN_SUFFIXES = {".map", ".debug", ".zip", ".blend"}
ALLOWED_RUNTIME_SUBDIRECTORIES = {"packs", "engine", "engine-br"}
ENGINE_FILES = ("index.js", "index.wasm", "index.audio.worklet.js", "index.audio.position.worklet.js")


def engine_paths(release: dict) -> dict[str, str]:
    engine = release.get("engine", {"executable": "index", "script": "index.js", "wasm": "index.wasm"})
    if not isinstance(engine, dict):
        raise ValueError("engine identity must be an object")
    stem = str(engine.get("executable", ""))
    if not re.fullmatch(r"(?:engine(?:-br)?/[a-f0-9]{24}/)?index", stem) \
            or engine.get("script") != stem + ".js" or engine.get("wasm") != stem + ".wasm":
        raise ValueError("engine paths are inconsistent or outside the supported layout")
    return {name: stem + name.removeprefix("index") for name in ENGINE_FILES}


def mb(size: int) -> float:
    return size / (1024 * 1024)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def verify_pack_files(export_dir: Path, manifest: dict) -> list[str]:
    failures = validate_pack_graph(manifest)
    if not isinstance(manifest, dict):
        return ["runtime manifest must be an object"]
    packs = manifest.get("packs")
    if not isinstance(packs, dict) or not packs:
        return ["runtime manifest has no pack definitions"]
    root = export_dir.resolve()
    for pack_id, pack in packs.items():
        if not isinstance(pack, dict):
            failures.append(f"{pack_id}: invalid pack definition")
            continue
        url = str(pack.get("url", ""))
        embedded = str(pack.get("status", "")).startswith("embedded")
        if not url:
            if not embedded:
                failures.append(f"{pack_id}: missing URL without embedded ownership")
            continue
        if embedded:
            failures.append(f"{pack_id}: embedded ownership conflicts with external URL")
            continue
        digest = str(pack.get("sha256", "")).lower()
        if not digest or digest not in url or str(pack.get("cache_key", "")).lower() != digest:
            failures.append(f"{pack_id}: URL/cache key is not content-addressed by SHA-256")
        parsed = urlsplit(url)
        path = (root / unquote(parsed.path).lstrip("/")).resolve()
        if parsed.scheme or parsed.netloc or not path.is_relative_to(root / "packs"):
            failures.append(f"{pack_id}: pack URL must resolve inside exported packs/")
            continue
        if not path.is_file():
            failures.append(f"{pack_id}: missing required pack {path.relative_to(root)}")
            continue
        try:
            payload = decoded_pck(path)
        except (OSError, ValueError, EOFError):
            failures.append(f"{pack_id}: compressed pack is corrupt")
            continue
        if not payload.startswith(b"GDPC"):
            failures.append(f"{pack_id}: payload is not a Godot PCK")
        if len(payload) != pack.get("bytes"):
            failures.append(f"{pack_id}: pack byte count differs from runtime manifest")
        if hashlib.sha256(payload).hexdigest() != str(pack.get("sha256", "")).lower():
            failures.append(f"{pack_id}: pack SHA-256 differs from runtime manifest")
    return failures


def verify_release_identity(export_dir: Path, runtime: dict, release: dict) -> list[str]:
    failures: list[str] = []
    if not isinstance(release, dict) or int(release.get("schema_version", 0)) < 2:
        return ["release_manifest.json is missing the PACK-002 schema"]
    build_id = str(release.get("build_id", ""))
    if not build_id or build_id not in {str(runtime.get("release_id", "")), str(runtime.get("build_id", ""))}:
        failures.append("release build ID differs from runtime pack identity")
    source = release.get("source", {})
    if not isinstance(source, dict) or str(source.get("git_commit", "")) != str(runtime.get("generated_from_commit", "")):
        failures.append("release source commit differs from runtime pack source")

    actual = {
        path.relative_to(export_dir).as_posix(): path
        for path in export_dir.rglob("*")
        if path.is_file() and path.name != "release_manifest.json"
    }
    engines = engine_paths(release)
    if engines["index.js"].startswith(("engine/", "engine-br/")) and all(relative in actual for relative in engines.values()):
        directory = engines["index.js"].split("/")[0]
        codec = "br" if directory == "engine-br" else "gzip"
        digest = hashlib.sha256(f"ashen-oath-engine:{codec}-js-v1\0".encode())
        for name, relative in engines.items():
            digest.update(name.encode("utf-8"))
            digest.update(bytes.fromhex(sha256(actual[relative])))
        if engines["index.js"] != f"{directory}/{digest.hexdigest()[:24]}/index.js":
            failures.append("engine directory identity differs from its actual bytes")
    recorded = release.get("artifacts", [])
    recorded_by_path = {
        str(item.get("path", "")): item
        for item in recorded if isinstance(item, dict) and item.get("path")
    }
    if set(actual) != set(recorded_by_path):
        failures.append("release artifact inventory differs from files on disk")
    for relative, path in actual.items():
        item = recorded_by_path.get(relative)
        if item is None:
            continue
        if int(item.get("bytes", -1)) != path.stat().st_size or str(item.get("sha256", "")).lower() != sha256(path):
            failures.append(f"release artifact identity differs: {relative}")
        if relative.endswith(".pck"):
            try:
                decoded = decoded_pck(path)
                if not path.read_bytes().startswith(b"\x1f\x8b") \
                        or item.get("content_encoding") != "gzip" \
                        or item.get("decoded_bytes") != len(decoded) \
                        or item.get("decoded_sha256") != hashlib.sha256(decoded).hexdigest() \
                        or not decoded.startswith(b"GDPC"):
                    failures.append(f"compressed PCK identity is stale or invalid: {relative}")
            except (OSError, ValueError, EOFError):
                failures.append(f"compressed PCK is corrupt: {relative}")
        if relative in (engines["index.wasm"], engines["index.js"]) and (relative.startswith("engine-br/") or path.read_bytes().startswith(b"\x1f\x8b")):
            try:
                encoding = "br" if relative.startswith("engine-br/") else "gzip"
                decoded = http_body(path.read_bytes(), encoding)
                if item.get("content_encoding") != encoding or (relative == engines["index.wasm"] and not decoded.startswith(b"\x00asm")) \
                        or item.get("decoded_bytes") != len(decoded) \
                        or item.get("decoded_sha256") != hashlib.sha256(decoded).hexdigest():
                    failures.append(f"compressed engine decoded identity is stale or invalid: {relative}")
            except (OSError, ValueError, EOFError):
                failures.append(f"compressed engine is corrupt: {relative}")
    expected_total = sum(path.stat().st_size for path in actual.values())
    if int(release.get("artifacts_total_bytes", -1)) != expected_total:
        failures.append("release artifact total is stale")

    for key, relative in (("runtime_pack_manifest", "runtime_pack_manifest.json"), ("root_pck", "index.pck")):
        record = release.get(key, {})
        path = actual.get(relative)
        if not isinstance(record, dict) or path is None \
                or str(record.get("path", "")) != relative \
                or int(record.get("bytes", -1)) != path.stat().st_size \
                or str(record.get("sha256", "")).lower() != sha256(path):
            failures.append(f"release {key} identity is stale")

    release_packs = {str(item.get("id", "")): item for item in release.get("packs", []) if isinstance(item, dict)}
    runtime_packs = runtime.get("packs", {})
    if set(release_packs) != set(runtime_packs):
        failures.append("release pack graph differs from runtime pack graph")
    for pack_id, pack in runtime_packs.items():
        item = release_packs.get(str(pack_id), {})
        for field in ("url", "sha256", "bytes", "dependencies"):
            if item.get(field) != pack.get(field):
                failures.append(f"{pack_id}: release pack {field} differs from runtime manifest")
                break

    html = actual.get("index.html")
    if html is not None:
        text = html.read_text(encoding="utf-8", errors="ignore")
        if f'const SHELL_BUILD_ID = {json.dumps(build_id)};' not in text \
                or f'const RUNTIME_PACK_CONTRACT = {json.dumps(build_id)};' not in text:
            failures.append("index.html shell identity differs from release build ID")
    compatibility_key = str(release.get("compatibility_key", ""))
    if len(compatibility_key) != 64 or any(character not in "0123456789abcdef" for character in compatibility_key.lower()):
        failures.append("release compatibility key is not SHA-256")
    return failures


def compile_packed_scripts(export_dir: Path, godot: Path) -> int:
    """Compile the shipped bytecode, including services only reached late in the story."""
    from compact_runtime_packs import parse_archive

    compiler = Path(__file__).resolve().with_name("compile_runtime_services.gd")
    godot = godot.resolve(strict=True)
    # Keep the temporary project outside the candidate, on the same volume.
    with tempfile.TemporaryDirectory(prefix=".ao-compiler-", dir=export_dir.parent) as temp:
        scratch = Path(temp)
        (scratch / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="Ashen Oath packed compiler"\n',
            encoding="utf-8",
        )
        packs = []
        scripts = set()
        remaps = set()
        embedded_manifest = None
        for index, source in enumerate([export_dir / "index.pck", *sorted((export_dir / "packs").rglob("*.pck"))]):
            decoded = decoded_pck(source)
            pack = scratch / f"{index:03d}.pck"
            pack.write_bytes(decoded)
            packs.append(pack.as_posix())
            for entry in parse_archive(decoded).entries:
                path = entry.path
                if path.startswith("scripts/"):
                    if path.endswith(".gdc"):
                        scripts.add("res://" + path[:-1])
                    elif path.endswith(".gd"):
                        scripts.add("res://" + path)
                    elif path.endswith(".gd.remap"):
                        remaps.add("res://" + path.removesuffix(".remap"))
                if index == 0 and path == "runtime_pack_manifest.json":
                    embedded_manifest = entry.payload
            del decoded
        if embedded_manifest != (export_dir / "runtime_pack_manifest.json").read_bytes():
            raise ValueError("Embedded runtime pack manifest missing or different from its sidecar")
        if not scripts:
            raise ValueError("No packaged gameplay scripts found")
        if remaps - scripts:
            raise ValueError("Script remap lacks packed code: " + ", ".join(sorted(remaps - scripts)))
        catalog = scratch / "compile.json"
        catalog.write_text(json.dumps({"mounts": packs[1:], "scripts": sorted(scripts)}), encoding="utf-8")
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "TMPDIR", "XDG_CACHE_HOME",
                    "XDG_CONFIG_HOME", "XDG_DATA_HOME", "DOTNET_CLI_HOME"):
            location = scratch / key.lower()
            location.mkdir()
            env[key] = str(location)
        result = subprocess.run(
            [str(godot), "--headless", "--path", str(scratch), "--main-pack", packs[0],
             "--log-file", str(scratch / "compile.log"), "--script", str(compiler),
             "--", "--packed-catalog", str(catalog)],
            cwd=scratch, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            encoding="utf-8", errors="replace",
        )
        receipt = f"Compiled {len(scripts)} packaged scripts."
        if result.returncode or "ERROR:" in result.stdout or receipt not in result.stdout:
            raise ValueError("Packed script compilation failed\n" + result.stdout.strip())
        print("WEB EXPORT: " + receipt)
        return len(scripts)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("export_dir", type=Path)
    parser.add_argument("--compile-with-godot", type=Path, metavar="EXECUTABLE",
                        help="Compile boot roots and all deferred scripts from this trusted local export")
    parser.add_argument("--json-report", type=Path)
    parser.add_argument("--runtime-manifest", type=Path,
                        help="Manifest embedded by this export; defaults to its sidecar or current project manifest")
    args = parser.parse_args()

    export_dir = args.export_dir.resolve()
    failures = []
    if not export_dir.is_dir():
        print(f"WEB EXPORT: FAIL - missing export directory: {export_dir}")
        return 1

    manifest_path = export_dir / "runtime_pack_manifest.json"
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8-sig"))
        failures.extend(verify_pack_files(export_dir, manifest))
    except (OSError, ValueError, TypeError) as exc:
        manifest = {}
        failures.append(f"invalid runtime pack manifest: {exc}")
    if args.runtime_manifest is not None:
        try:
            if args.runtime_manifest.resolve().read_bytes() != manifest_path.read_bytes():
                failures.append("exported runtime pack manifest differs from requested source manifest")
        except OSError as exc:
            failures.append(f"unable to compare runtime pack manifest: {exc}")

    root_paths = {path.name: path for path in export_dir.iterdir() if path.is_file()}
    release = {}
    try:
        release = json.loads((export_dir / "release_manifest.json").read_text(encoding="utf-8-sig"))
        engines = engine_paths(release)
    except (OSError, ValueError, TypeError) as exc:
        failures.append(f"invalid release engine layout: {exc}")
        engines = {name: name for name in ENGINE_FILES}
    nested_paths = {}
    for directory in export_dir.iterdir():
        if not directory.is_dir():
            continue
        if directory.name not in ALLOWED_RUNTIME_SUBDIRECTORIES:
            failures.append(f"unexpected export subdirectory: {directory.name}")
            continue
        for path in directory.rglob("*"):
            if path.is_file():
                nested_paths[path.relative_to(export_dir).as_posix()] = path
    paths = {**root_paths, **nested_paths}
    expected = (EXPECTED_FILES - set(ENGINE_FILES)) | set(engines.values())
    missing = sorted(expected - paths.keys())
    extras = sorted(root_paths.keys() - EXPECTED_FILES)
    if missing:
        failures.append("missing files: " + ", ".join(missing))
    release_path = paths.get("release_manifest.json")
    if release_path is not None:
        try:
            release = json.loads(release_path.read_text(encoding="utf-8-sig"))
            failures.extend(verify_release_identity(export_dir, manifest, release))
        except (OSError, ValueError, TypeError) as exc:
            failures.append(f"invalid release manifest: {exc}")
    forbidden = [name for name in extras if Path(name).suffix.lower() in FORBIDDEN_SUFFIXES]
    if forbidden:
        failures.append("forbidden development files: " + ", ".join(forbidden))

    html = paths.get("index.html")
    if html:
        html_text = html.read_text(encoding="utf-8", errors="ignore")
        if "menu-background.png" in html_text and not (export_dir / "menu-background.png").is_file():
            failures.append("index.html references a missing menu-background.png")
        for runtime_name in (engines["index.js"], engines["index.wasm"], "index.pck"):
            if runtime_name not in html_text:
                failures.append(f"index.html does not reference {runtime_name}")
        # Godot injects the runtime byte sizes into the custom shell. A stale
        # size makes the visible progress bar claim readiness before the PCK is
        # actually available, so treat the shell/artifact pair as one contract.
        config_match = re.search(r"const GODOT_CONFIG\s*=\s*(\{[^\n]+\});", html_text)
        try:
            config = json.loads(config_match.group(1)) if config_match else {}
            declared_sizes = config.get("fileSizes", {})
            if not declared_sizes:
                failures.append("index.html is missing the generated Engine fileSizes contract")
            expected_stem = engines["index.js"].removesuffix(".js")
            if config.get("executable") != expected_stem or config.get("mainPack", "index.pck") != "index.pck":
                failures.append("index.html executable/mainPack differs from the exported engine layout")
            for runtime_name in (engines["index.wasm"], "index.pck"):
                actual_path = paths.get(runtime_name)
                declared = declared_sizes.get(runtime_name)
                if actual_path is None or declared is None:
                    failures.append(f"index.html fileSizes is missing {runtime_name}")
                elif declared != (len(decoded_pck(actual_path)) if runtime_name == "index.pck"
                                  else len(http_body(actual_path.read_bytes(), "br" if runtime_name.startswith("engine-br/")
                                                     else "gzip" if actual_path.read_bytes().startswith(b"\x1f\x8b") else ""))):
                    failures.append(
                        f"index.html fileSizes.{runtime_name}={declared} does not match "
                        f"artifact bytes {actual_path.stat().st_size}"
                    )
        except (ValueError, TypeError, AttributeError):
            failures.append("index.html generated Engine configuration is invalid")

    total_bytes = sum(path.stat().st_size for path in paths.values())
    if mb(total_bytes) >= MAX_TOTAL_MB:
        failures.append(f"payload {mb(total_bytes):.1f} MB exceeds {MAX_TOTAL_MB:.0f} MB")
    pck = paths.get("index.pck")
    if pck and mb(pck.stat().st_size) >= MAX_PCK_MB:
        failures.append(f"index.pck {mb(pck.stat().st_size):.1f} MB exceeds {MAX_PCK_MB:.0f} MB")
    empty = [name for name, path in paths.items() if path.stat().st_size == 0]
    if empty:
        failures.append("empty runtime files: " + ", ".join(sorted(empty)))

    for name, path in nested_paths.items():
        if name.startswith(("engine/", "engine-br/")) and name not in engines.values():
            failures.append(f"unexpected engine file: {name}")
        if Path(name).suffix.lower() in FORBIDDEN_SUFFIXES:
            failures.append(f"forbidden development file: {name}")
        if Path(name).suffix.lower() == ".pck":
            try:
                if not decoded_pck(path).startswith(b"GDPC"):
                    failures.append(f"invalid Godot PCK: {name}")
            except (OSError, ValueError, EOFError):
                failures.append(f"corrupt compressed Godot PCK: {name}")

    compiled = None
    if args.compile_with_godot and not failures:
        try:
            compiled = compile_packed_scripts(export_dir, args.compile_with_godot)
        except (OSError, ValueError, EOFError) as exc:
            failures.append(str(exc))

    file_report = {
        name: {
            "bytes": path.stat().st_size,
            "megabytes": round(mb(path.stat().st_size), 3),
            "sha256": sha256(path),
        }
        for name, path in sorted(paths.items())
    }
    report = {
        "schema_version": 1,
        "status": "fail" if failures else "pass",
        "export_dir": str(export_dir),
        "runtime_manifest": str(manifest_path.resolve()),
        "file_count": len(paths),
        "total_bytes": total_bytes,
        "total_megabytes": round(mb(total_bytes), 3),
        "limits": {"total_megabytes": MAX_TOTAL_MB, "pck_megabytes": MAX_PCK_MB},
        "extras": extras,
        "nested_files": sorted(nested_paths),
        "failures": failures,
        "files": file_report,
    }
    if compiled is not None:
        report["compiled_game_scripts"] = compiled
    if args.json_report:
        args.json_report.parent.mkdir(parents=True, exist_ok=True)
        args.json_report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    if failures:
        for failure in failures:
            print(f"WEB EXPORT: FAIL - {failure}")
        return 1
    print(
        f"WEB EXPORT: PASS - {len(paths)} files, {mb(total_bytes):.1f} MB, "
        f"PCK {mb(pck.stat().st_size):.1f} MB"
    )
    print(f"WEB EXPORT PCK SHA256: {file_report['index.pck']['sha256']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
