"""Compact an isolated, reviewed capture of the actual WebGL2 opening.

Use capture_web_programs.js before navigation in an isolated browser. Save
__ashenCapture() after New Game and its first playable frames. Never use
production player data for a capture. Regeneration is optional: changed
shaders always go through Godot's native linker.
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import json
from pathlib import Path


def pack_capture(capture, walk=None):
    # Optionally add the variants that enter view during the first walk.
    # The extra capture never changes the order of the original queue.
    sources = list(capture["sources"])
    links = list(capture["links"])
    if walk is not None:
        links = [link for link in links if not link.get("afterControl")]
        source_index = {source: i for i, source in enumerate(sources)}
        for link in walk["links"]:
            if not link.get("afterControl") or link["binds"] or len(link["sources"]) != 2:
                continue
            indices = []
            for i in link["sources"]:
                text = walk["sources"][i]
                if text not in source_index:
                    source_index[text] = len(sources)
                    sources.append(text)
                indices.append(source_index[text])
            links.append({**link, "sources": indices})
    source_ids, line_ids, lines, stages = {}, {}, [], []
    programs = []

    def encode(source_id):
        if source_id not in source_ids:
            code = sources[source_id]
            if not code.startswith("#version 300 es\n"):
                raise ValueError("Expected a Godot WebGL 2 shader")
            indices = []
            for line in code.split("\n"):
                if line not in line_ids:
                    line_ids[line] = len(lines)
                    lines.append(line)
                indices.append(line_ids[line])
            source_ids[source_id] = len(stages)
            stages.append(indices)
        return source_ids[source_id]

    for link in links:
        if link["binds"] or len(link["sources"]) != 2:
            continue
        fs, vs = (sources[index] for index in link["sources"])
        if not vs.startswith("#version 300 es\n") or "gl_Position" not in vs:
            continue
        first = link["phase"] in ("engine_starting", "engine_ready")
        if not first and link["phase"] not in ("opening_first_view", "menu_ready"):
            continue
        color = "#define MODE_RENDER_DEPTH" not in fs and "MAX_FORWARD_LIGHTS" in fs
        # Start expensive lighting programs before simpler depth-only pairs.
        priority = 0 if first else (1 if color and link["phase"] == "opening_first_view"
                                    else 2 if link["phase"] == "menu_ready" else 3)
        if link.get("afterControl"):
            priority = 4
        programs.append((priority, [encode(i) for i in link["sources"]]))
    if sum(k == 4 for k, _ in programs) > 8:
        raise ValueError("Use a short, reviewed first walk without later encounters")
    pairs = [p for _, p in sorted(programs, key=lambda pair: pair[0])]
    if not (32 <= len(pairs) <= 160):
        raise ValueError("Incomplete or oversized capture")
    return json.dumps([lines, stages, pairs], separators=(",", ":"), ensure_ascii=False).encode()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--walk", type=Path, help="Second capture through the first few steps")
    args = parser.parse_args()
    walk = json.loads(args.walk.read_bytes()) if args.walk else None
    payload = pack_capture(json.loads(args.capture.read_bytes()), walk)
    data = gzip.compress(payload, compresslevel=9, mtime=0)
    args.out.write_bytes(data)
    print("Dictionary bytes", len(data), "decoded SHA-256", hashlib.sha256(payload).hexdigest())


if __name__ == "__main__":
    main()
