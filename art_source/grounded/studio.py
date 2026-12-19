"""Offline, isolated review of an exact Web release with the native 4.6.3 editor."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
PROJECT = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(PROJECT / "tools"))


def digest(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def write_json(path: Path, info: dict) -> None:
    path.write_text(json.dumps(info, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def unpack(web: Path, work: Path, original: bool) -> None:
    from delivery_release import decoded_pck
    from compact_runtime_packs import parse_archive
    from assemble_web_delivery import normalized

    manifest = (web / "release_manifest.json").read_bytes()
    release = json.loads(manifest)
    baseline = json.loads((ART / "baseline.json").read_bytes())
    if original and not release["source"]["git_commit"].startswith("9045a6c"):
        raise ValueError("Original framing requires the 0da9a58 checkout's Web release")
    if work.exists() and any(work.iterdir()):
        raise ValueError("Use an empty directory for each release. Omit --web to reuse it.")
    for name in ("evidence", "out", "native", "scratch", "logs", "light", "atlases"):
        (work / name).mkdir(parents=True, exist_ok=True)
    (work / "scratch/project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Grounded isolated review"\n', encoding="ascii"
    )
    write_json(work / "catalog.json", baseline["actors"])
    for code, view in json.loads((ART / "viewpoints.json").read_bytes()).items():
        write_json(work / f"out/camera-{code}.json", view)

    # Transport hashes and decoded PCK hashes pin the delivered bytes.
    # Per-resource RSCC blocks are recompressed by the lossless Web codec.
    # Keep a separate inventory of complete Godot resources inside those blocks.
    packs, inventory, resources = {}, {}, {}
    fits = {} if original else json.loads((ART / "ownership.json").read_bytes())
    for spec in release["artifacts"]:
        name = spec["path"]
        if not name.endswith(".pck"):
            continue
        if not re.fullmatch(r"index\.pck|packs/[a-zA-Z0-9_-]+\.pck", name):
            raise ValueError(name)
        path = web / name
        if path.name in packs or digest(path.read_bytes()) != spec["sha256"]:
            raise ValueError("Duplicate or damaged delivery file " + name)
        raw = decoded_pck(path, release)
        if digest(raw) != spec["decoded_sha256"] or len(raw) != spec["decoded_bytes"]:
            raise ValueError("Damaged native stream " + name)
        packs[path.name] = spec["decoded_sha256"]
        (work / "native" / path.name).write_bytes(raw)
        for entry in parse_archive(raw).entries:
            inventory.setdefault(entry.path, []).append([path.stem, len(entry.payload), digest(entry.payload)])
            if entry.path in fits:
                body = normalized(entry.payload)
                resources.setdefault(entry.path, []).append([path.stem, len(body), digest(body)])

    if "index.pck" not in packs:
        raise ValueError("No root pack")
    write_json(work / "inventory.json", inventory)
    if not original:
        write_json(work / "fits.json", resources)
        for key, meta in fits.items():
            source = (PROJECT / key).resolve(strict=True)
            if not source.is_relative_to(PROJECT):
                raise ValueError("Fit outside project: " + key)
            data = source.read_bytes()
            if len(data) != meta["bytes"] or digest(data) != meta["sha256"]:
                raise ValueError("Source differs from ownership record: " + key)
            # Exactly one owner, correct pack, byte length and SHA-256 of
            # the entire decoded native resource (geometry, skin and materials).
            body = normalized(data)
            if resources.get(key) != [[meta["pack"], len(body), digest(body)]]:
                raise ValueError("Wrong or duplicate owner, missing or changed fit: " + key)
        print(len(fits), "exclusive ownership and decoded resource matches")
    write_json(work / "studio.json", dict(build=release["build_id"], manifest=digest(manifest),
                                           original=original, packs=packs))
    print(release["build_id"], len(packs), "packs,", len(inventory), "resource paths")


def isolate(work: Path) -> dict:
    values = dict(os.environ, AO_STUDIO=work.as_posix(), AO_PROJECT=PROJECT.as_posix(),
                  DOTNET_SKIP_FIRST_TIME_EXPERIENCE="1")
    for name, folder in {
        "HOME": "", "USERPROFILE": "", "APPDATA": "roaming", "LOCALAPPDATA": "local",
        "DOTNET_CLI_HOME": "dotnet", "TMP": "temp", "TEMP": "temp", "TMPDIR": "temp",
        "XDG_DATA_HOME": "data", "XDG_CONFIG_HOME": "settings", "XDG_CACHE_HOME": "cache",
    }.items():
        path = work / "profile" / folder
        path.mkdir(parents=True, exist_ok=True)
        values[name] = str(path)
    if os.name == "nt":
        values["HOMEDRIVE"], values["HOMEPATH"] = os.path.splitdrive(values["USERPROFILE"])
    return values


def run(opt: argparse.Namespace, work: Path, env: dict) -> None:
    stamp = json.loads((work / "studio.json").read_bytes())
    native = {p.name: digest(p.read_bytes()) for p in (work / "native").glob("*.pck")}
    if stamp["packs"] != native or any(work.glob("*.pck")):
        raise ValueError("Native files changed or an overlay exists. Unpack into a fresh directory.")
    args = opt.options
    scene = opt.scene
    headless = scene in ("inspect_cast", "atlases", "wardrobe", "weave")
    if scene in ("wardrobe", "weave"):
        ids = json.loads((work / "catalog.json").read_bytes())
        codes = args
        if scene == "wardrobe":
            if not args or args[0] not in ("capture", "return"):
                raise ValueError("Use wardrobe capture or wardrobe return, followed by body IDs")
            codes = args[1:]
        if not stamp["original"] or not codes or not set(codes).issubset(ids):
            raise ValueError("Fitting starts with canonical IDs and a clean baseline extraction")
    if not headless:
        if not args or any(not re.fullmatch("[A-Za-z0-9_-]+", arg) for arg in args):
            raise ValueError("Supply a frame label followed by viewer options")
        if "prior" in args or "without-joinery" in args or stamp["original"] != (args[0] == "original"):
            raise ValueError("The 'original' label is reserved for the baseline release")
        if scene == "review":
            ids = json.loads((work / "catalog.json").read_bytes())
            if len(args) < 2 or not set(args[1:]).issubset(ids):
                raise ValueError("Specify one or more canonical bodies after the review label")
        else:
            if stamp["original"]:
                raise ValueError("The stock district lacks the original staff remaps. See LEDGER.md.")
            args.append("delivered")
    flags = ["--headless"] if headless else [
        "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3",
        "--resolution", "960x540" if scene == "district" else "96x96",
        "--disable-vsync", "--audio-driver", "Dummy", "--max-fps", "30",
    ]
    if opt.verbose:
        flags.append("--verbose")
    log = work / "logs" / (scene + ("-" + args[0] if args else "") + ".log")
    command = [opt.godot, *flags, "--path", str(work / "scratch"), "--main-pack",
               str(work / "native/index.pck"), "--script", str(ART / (scene + ".gd")),
               "--log-file", str(log.with_suffix(".engine.log")), "--", *args]
    print("Reviewing", stamp["build"], "with", scene, *args, flush=True)
    start = None
    if os.name == "nt":
        start = subprocess.STARTUPINFO()
        start.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        start.wShowWindow = subprocess.SW_HIDE
    with log.open("wb") as output:
        status = subprocess.run(command, cwd=work / "scratch", env=env, stdout=output,
                                stderr=subprocess.STDOUT, startupinfo=start, timeout=1800,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    text = log.read_text(encoding="utf-8", errors="replace")
    if status.returncode or "ERROR:" in text or "Godot Engine v4.6.3" not in text:
        raise SystemExit(f"Review failed, see {log}")
    if scene == "district":
        record = work / "logs" / (args[0] + "-district.txt")
        if not record.read_text(encoding="utf-8").rstrip().endswith("Done"):
            raise SystemExit(f"District review incomplete, see {record}")
    print("Finished", log)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work", type=Path, required=True)
    parser.add_argument("--web", type=Path, help="Extract once, omit for subsequent reviews")
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--original", action="store_true", help="Only while extracting the baseline")
    parser.add_argument("--verbose", action="store_true")
    parser.add_argument("scene", choices=("inspect_cast", "atlases", "wardrobe", "weave", "review", "district", "unpack"))
    parser.add_argument("options", nargs="*")
    opt = parser.parse_args()
    work = opt.work.resolve()
    web = opt.web.resolve() if opt.web else None
    if work.is_relative_to(ROOT) or (web and work.is_relative_to(web)) or work == work.parent:
        parser.error("Choose a separate scratch folder outside the checkout and Web release")
    if os.name == "nt" and any(p.drive.upper() != "D:" for p in (work, ROOT, web) if p):
        parser.error("Keep the checkout, review and Web release on D")
    if not web and (opt.original or opt.scene == "unpack"):
        parser.error("Unpacking requires --web")
    if web:
        unpack(web, work, opt.original)
    if opt.scene != "unpack":
        run(opt, work, isolate(work))


if __name__ == "__main__":
    main()
