"""Lossless byte-plane filters for Godot arrays. Byte offsets are relative to RSRC.

The parser only proposes compression ranges. A missed range stays literal.
No new topology, float maths, skin edits, clip retiming or normal changes.
The decoder reconstructs every original byte and the build compares them.
"""

from __future__ import annotations
import hashlib
import re
import struct
from collections import Counter, defaultdict
from dataclasses import dataclass, replace

import numpy as np
import zstandard as zstd

from compact_runtime_packs import HEADER_BYTES, encode_archive
from optimize_web_resources import read_blocks


def u32(b, p):
    return struct.unpack_from("<I", b, p)[0]


bb = re.compile(
    rb"\x05\x00\x00\x00(.)\x00\x00\x00(vertex_data|index_data|attribute_data|skin_data|blend_shapes)\x00\x1f\x00\x00\x00",
    re.S,
)


def info(b):
    out = []
    pos = 0
    v = 0
    num = 0
    stride = 0
    for m in bb.finditer(b):
        p = m.end() + 4
        size = u32(b, m.end())
        k = m[2].decode()
        if p < pos or size > len(b) - p or not size:
            continue
        pos = p + size
        if k == "vertex_data":
            t = b.find(b"vertex_count\0", pos, pos + 100)
            num = u32(b, t + 17) if t >= 0 else 0
            stride = size // num if num and size % num == 0 else 0
            v = size
        out.append((p, size, k, num, stride, v))
    return out


def track_info(b):
    # Binary Animation track type followed by a PackedFloat32Array of keys.
    kinds = rb"(position_3d|rotation_3d|scale_3d)\x00"
    values = rb"\x21\x00\x00\x00"
    for m in re.finditer(kinds, b):
        stride = 6 if m[1] == b"rotation_3d" else 5
        p = m.end()
        if m.start() < 4 or u32(b, p - 4 - len(m[0])) != len(m[0]):
            continue
        for hit in re.finditer(values, b[p : p + 166]):
            pos = p + hit.end()
            if pos + 4 > len(b):
                continue
            n = u32(b, pos)
            if n % stride or n < stride * 2 or 4 * (n + 1) > len(b) - pos:
                continue
            data = pos + 4
            if b[data + 4 : data + 8] != b"\0\0\x80?":
                continue
            if b[data + 4 * (stride + 1) : data + 4 * (stride + 2)] != b"\0\0\x80?":
                continue
            yield data, 4 * n, stride
            break


def tangent(nt):
    x, y = nt[:, :2].astype("<i8").T * 2 - 65534
    z = 65535 - np.abs(x) - np.abs(y)
    w = np.minimum(z, 0)
    x += np.where(x < 0, -w, w)
    y += np.where(y < 0, -w, w)
    a = -x * z - y * y
    b = y * x - z * z
    c = z * y + x * x
    den = np.maximum(1, np.abs(a) + np.abs(b) + np.abs(c))
    a = np.where(c < 0, np.where(a < 0, -1, 1) * (den - np.abs(b)), a)
    b = np.where(c < 0, np.where(b < 0, -1, 1) * (den - np.abs(-x * z - y * y)), b)
    return np.column_stack(
        ((den + a) * 65535 // (den * 2), ((den + b) * 65535 + 2 * den * 65535) // (den * 4))
    ).astype("<u2")


def lod_ranges(b):
    for m in re.finditer(rb"lods\x00\x1e\x00\x00\x00", b):
        i = m.end()
        if i + 4 > len(b):
            continue
        l = u32(b, i)
        if l % 2 or l > 512:
            continue
        i += 4
        for _ in range(l // 2):
            if i + 16 > len(b) or u32(b, i) != 4 or u32(b, i + 8) != 31:
                break
            n = u32(b, i + 12)
            i += 16
            if i + n > len(b):
                break
            if n % 6 == 0 and n >= 96:
                yield (i, n, "lod", 2, 1, 0)
            i += (n + 3) & ~3


def image_ranges(blob):
    # Only uncompressed R8, RGB8, and RGBA8 in a Godot Image dictionary.
    # Keep every mip and every byte, including invisible RGB. Compressed
    # texture streams must never be treated as a component array.
    for m in re.finditer(rb"format\0\x05\0\0\0[\x05\x06]\0\0\0(Red8|RGB8|RGBA8)\0"
                         rb"\x05\0\0\0\x08\0\0\0mipmaps\0\x02\0\0\0[\0\x01]\0\0\0"
                         rb"\x05\0\0\0\x05\0\0\0data\0\x1f\0\0\0", blob):
        if m.end() + 4 > len(blob):
            continue
        depth = {b"Red8": 1, b"RGB8": 3, b"RGBA8": 4}[m[1]]
        size = u32(blob, m.end())
        offset = m.end() + 4
        if size >= 768 and size % depth == 0 and size <= len(blob) - offset:
            yield offset, size, "channel", 1, depth, 0


def webp_ranges(b):
    for m in re.finditer(rb"RIFF....WEBPVP8", b, flags=re.S):
        n = u32(b, m.start() + 4) + 8
        if n >= 200 and m.start() + n <= len(b):
            yield (m.start(), n, "webp", 1, 1, 0)


def zig(a):
    """Map two's complement to increasing unsigned magnitudes mod bit width."""
    return (a << 1) ^ -(a >> (a.itemsize * 8 - 1))


def diff1(a):
    out = np.empty_like(a)
    out[:1] = a[:1]
    out[1:] = a[1:] - a[:-1]
    return out


def unpack_planes(a):
    return np.ascontiguousarray(a).view("u1").T.tobytes()


def encoded(k, b, width=1, stride=1, base=None):
    # Always include plain bytes. All predictors use modulo integers.
    yield 0, b
    if len(b) < 192 or len(b) % (stride * width):
        return
    t = np.dtype("<u%d" % width)
    a = np.frombuffer(b, t).reshape(-1, stride)
    if k == "idx" or k == "lod":
        if len(a) % 3 == 0:
            yield 1, unpack_planes(zig(diff1(a.reshape(-1, 3))))
        yield 2, unpack_planes(zig(diff1(a)))
        # The running-maximum opcode uses 16-bit state in the shipped
        # decoder. Wider archive indices use triplets or ordinary deltas.
        if width == 2:
            m = np.maximum.accumulate(a.ravel())
            g = a.ravel().copy()
            g[1:] -= m[:-1] + 1
            yield 13, unpack_planes(zig(g.reshape(-1, 1)))
        if len(a) % 3 == 0:
            r = a.reshape(-1, 3)
            g = diff1(r)
            g[:, 1:] = r[:, 1:] - r[:, :1]
            yield 14, unpack_planes(zig(g))
            g[:, 2] = r[:, 2] - r[:, 1]
            yield 15, unpack_planes(zig(g))
        return
    if k == "webp":
        return
    if width * stride > 1:
        yield 3, unpack_planes(a)
    if k == "token":
        mixed = a.copy()
        mixed[:, 1] = zig(diff1(a[:, 1]))
        yield 17, unpack_planes(mixed)
    yield 4, unpack_planes(zig(diff1(a)))
    if k in ["v", "mv", "track"]:
        yield 5, unpack_planes(zig(diff1(diff1(a))))
    if k == "track":
        yield 6, unpack_planes(zig(diff1(diff1(diff1(a)))))
    if base is not None:
        u = np.frombuffer(base, t).reshape(-1, stride)
        yield 7, unpack_planes(zig(a - u))
        yield 8, unpack_planes(zig(diff1(a - u)))
        yield 9, unpack_planes(a ^ u)
    if k in ["nt", "mnt"]:
        pr = tangent(a)
        g = a.copy()
        g[:, 2:] = zig(a[:, 2:] - pr)
        yield 10, unpack_planes(g)
        g[:, :2] = zig(diff1(a[:, :2]))
        yield 11, unpack_planes(g)
        if base is not None:
            g[:, :2] = zig(a[:, :2] - u[:, :2])
            yield 12, unpack_planes(g)


def fields(s):
    ranges = []
    for p, n, k, num, stride, v in info(s):
        if k == "vertex_data":
            vert = p
        if n < 192:
            continue
        if k in ("vertex_data", "blend_shapes") and stride == 20 and n % v == 0:
            m = "m" if k == "blend_shapes" else ""
            for a in range(p, p + n, v):
                ranges.append((a, num * 12, m + "v", 4, 3, vert if m else 0))
                ranges.append((a + num * 12, num * 8, m + "nt", 2, 4, vert + num * 12 if m else 0))
        elif k == "vertex_data" and stride == 12 and n == num * 12:
            # Lossless split of Godot's native compressed-attribute streams.
            ranges.append((p, num * 8, "position", 2, 4, 0))
            ranges.append((p + num * 8, num * 4, "rotation", 2, 2, 0))
        elif k == "index_data" and n % 12 == 0 and num >= 65536:
            ranges.append((p, n, "idx", 4, 1, 0))
        elif k == "index_data" and n % 6 == 0 and 0 < num < 65536:
            ranges.append((p, n, "idx", 2, 1, 0))
        elif k == "skin_data" and n % 16 == 0:
            ranges.append((p, n, "skin", 2, 8, 0))
        elif k == "attribute_data" and num and n % num == 0 and n // num <= 64:
            ranges.append((p, n, "attr", 1, n // num, 0))
    ranges.extend(image_ranges(s))
    for p, n, stride in track_info(s):
        if n >= 192:
            ranges.append((p, n, "track", 4, stride, 0))
    end = 0
    for item in sorted(ranges + list(lod_ranges(s)) + list(webp_ranges(s))):
        p, n, _, _, _, ref = item
        if end <= p and (ref == 0 or 0 < ref <= p - n):
            yield item
            end = p + n


DICTIONARY = 16
REPEATS = 128
FRAME_LIMIT = 12 * 1024 * 1024
MAX_WORKSPACE = 48 * 1024 * 1024
MAX_OUTPUT = 64 * 1024 * 1024


@dataclass(frozen=True)
class Record:
    source: bytes
    fields: tuple = ()
    size: int = 0  # Zero means no native recompression.
    level: int = 0


def token_record(entry):
    """Keep GDSC version and token contents unchanged, including source maps.
    Detect the all-wide 4.6 token layout. Anything else stays opaque.
    https://github.com/godotengine/godot/blob/4.6.3-stable/modules/gdscript/gdscript_tokenizer_buffer.cpp
    """
    b = entry.payload
    if not (
        entry.path.endswith(".gdc") and b[:8] == b"GDSC\x65\0\0\0" and b[12:16] == b"\x28\xb5\x2f\xfd"
    ):
        return None
    size = u32(b, 8)
    if size < 16 or size > 1048576:
        return None
    data = zstd.ZstdDecompressor().decompress(b[12:], max_output_size=size)
    if size != len(data):
        raise ValueError("Invalid GDSC size")
    lines, words = struct.unpack_from("<II", data, 8)
    parts = []
    start = len(data) - words * 8
    maps = start - lines * 16
    if words and maps >= 16 and min(data[start::8]) >= 128:
        for origin in (maps, maps + 8 * lines):
            if lines:
                parts.append((12 + origin, 8 * lines, "map", 4, 2, 0))
        parts.append((12 + start, 8 * words, "token", 4, 2, 0))
    return Record(b[:12] + data, tuple(parts), level=4)


def geometry(entry):
    """Only decode supported native resources, never an arbitrary blob."""
    b = entry.payload
    if len(b) < 3200 or not entry.path.endswith((".res", ".scn", ".mesh")):
        return None
    if b[:8] == b"RSCC\2\0\0\0":
        s = b"RSRC" + read_blocks(b)
    elif b[:4] == b"RSRC":
        s = b
    else:
        return None
    if not (b"vertex_data\0" in s or b"AnimationLibrary\0" in s or b"Image\0" in s and next(image_ranges(s), None)):
        return None
    return Record(s, tuple(fields(s)))


def shared_ranges(packs):
    """Consume an iterator of (owner, geometry) one pack at a time.

    Only repeated arrays are retained. Order of incoming owners is stable.
    """
    shared = Counter()
    exemplars = {}
    for name, records in packs:
        seen = set()
        for rec in records.values():
            for p, n, k, w, t, _ in rec.fields:
                if n < 192:
                    continue
                b = rec.source[p : p + n]
                token = hashlib.sha256(b).digest()
                if token in seen:
                    continue
                seen.add(token)
                if token in shared and token not in exemplars:
                    exemplars[token] = (b, k, w, t)
        shared.update(seen)
    offsets = {}
    blocks = []
    src = bytearray()
    for token in sorted(sha for sha, n in shared.items() if n > 1):
        b, k, w, t = exemplars[token]
        offsets[token] = len(src)
        blocks.append((len(src), len(b), k, w, t, 0))
        src.extend(b)
    return offsets, Record(bytes(src), tuple(blocks))


class Encoder:
    def __init__(self, level=19):
        self.cache = {}
        self.probe = zstd.ZstdCompressor(level=2)
        self.final = zstd.ZstdCompressor(level=level)
        self.stats = Counter()

    def choose(self, key, b, w, stride, base):
        token = (
            key,
            w,
            stride,
            hashlib.sha256(b).digest(),
            hashlib.sha256(base).digest() if base else 0,
        )
        if token in self.cache:
            return self.cache[token]
        size, op, pred = min(
            (len(self.probe.compress(x)), op, x) for op, x in encoded(key, b, w, stride, base)
        )
        if key in ("v", "nt", "mv", "mnt", "attr") and len(b) >= 600 and size > 160:
            alt = self.unique(b, key, w, stride, base)
            if alt is not None and alt[0] < size:
                size, op, pred = alt
        if len(b) < 500000:
            self.cache[token] = (size, op, pred)
        return size, op, pred

    def unique(self, b, key, w, t, base):
        # Coincident vertices at seams are still separate vertices. Store a
        # mask and the exact backwards distances, retaining their original order.
        dtype = "V%d" % (w * t)
        a = np.frombuffer(b, dtype)
        if len(a) > 65535:
            return
        _, first, inverse = np.unique(a, return_index=True, return_inverse=True)
        n = len(first)
        if n < 2 or n > len(a) * 0.96:
            return
        distance = (np.arange(len(a)) - first[inverse.ravel()]).astype("<u2")
        mask = distance != 0
        first.sort()
        header = (
            struct.pack("<I", n)
            + np.packbits(mask, bitorder="little").tobytes()
            + unpack_planes(zig(diff1(distance[mask])).reshape(-1, 1))
        )
        subbase = np.frombuffer(base, dtype)[first].tobytes() if base else None
        _, op, pred = min(
            (len(self.probe.compress(x)), op, x)
            for op, x in encoded(key, a[first].tobytes(), w, t, subbase)
        )
        buf = header + pred
        return len(self.probe.compress(buf)), op | REPEATS, buf

    def frame(self, records, offsets):
        """Index predictors independently, then group their planes by kind."""
        header = bytearray(struct.pack("<I", len(records)))
        gaps = bytearray()
        pieces = defaultdict(bytearray)
        positions = {}
        pointers = []
        for rec in records:
            s = rec.source
            header.extend(
                struct.pack("<5I", rec.size or len(s), len(s), rec.level, len(rec.fields), len(gaps))
            )
            cur = 0
            for p, n, k, w, t, ref in rec.fields:
                b = s[p : p + n]
                token = hashlib.sha256(b).digest()
                gaps.extend(s[cur:p])
                if token in offsets:
                    op = DICTIONARY
                    start = offsets[token]
                    ref = 0
                    self.stats["shared"] += n
                else:
                    base = s[ref : ref + n] if ref else None
                    size, op, pred = self.choose(k, b, w, t, base)
                    if k == "attr" and t % 4 == 0 and n > 1536:
                        # Attribute blocks can be colours, half UVs, full UVs,
                        # or a mix. Only the grouping of bytes changes.
                        for width in (2, 4):
                            score, opcode, stream = self.choose(k, b, width, t * w // width, base)
                            if score < size:
                                t, w = t * w // width, width
                                size, op, pred = score, opcode, stream
                    if op & REPEATS:
                        self.stats["seams"] += n - len(pred)
                    if (op & ~REPEATS) not in (7, 8, 9, 12):
                        ref = 0
                    identity = k, hashlib.sha256(pred).digest()
                    if identity not in positions:
                        positions[identity] = len(pieces[k])
                        pieces[k].extend(pred)
                    else:
                        self.stats["local"] += len(pred)
                    start = positions[identity]
                    pointers.append((len(header) + 8, k))
                header.extend(struct.pack("<5I", p - cur, n, start, ref, op | (w << 8) | (t << 16)))
                cur = p + n
            gaps.extend(s[cur:])
        lanes = {}
        pos = len(header) + len(gaps)
        for k, v in sorted(pieces.items()):
            lanes[k] = pos
            pos += len(v)
        for p, k in pointers:
            struct.pack_into("<I", header, p, lanes[k] + u32(header, p))
        return bytes(header) + gaps + b"".join(v for k, v in sorted(pieces.items()))

    def encode(self, records, offsets=None, *, frame_limit=FRAME_LIMIT):
        if not 2 <= frame_limit <= FRAME_LIMIT:
            raise ValueError("Invalid AOZ1 interval target")
        # Each frame generalises independently of the previous one. No
        # per-document dependency chains or references into the last world.
        if not records:
            raise ValueError("Empty pack")
        offsets = offsets or {}
        parts = []
        frames = []
        occupied = 0
        out_size = 0
        max_work = 0

        def flush():
            nonlocal occupied, max_work
            raw = self.frame(parts, offsets)
            peak = max((len(r.source) for r in parts if r.level), default=0)
            max_work = max(max_work, len(raw) + peak)
            z = self.final.compress(raw)
            frames.append(struct.pack("<II", len(z), len(raw)) + z)
            parts.clear()
            occupied = 0

        def limited():
            for item in records:
                if not item.fields and not item.level and len(item.source) > frame_limit:
                    for first in range(0, len(item.source), frame_limit // 2):
                        yield Record(item.source[first : first + frame_limit // 2])
                else:
                    yield item

        for rec in limited():
            if not len(rec.source):
                continue
            if parts and occupied + len(rec.source) > frame_limit:
                flush()
            parts.append(rec)
            occupied += len(rec.source)
            out_size += rec.size or len(rec.source)
        if parts:
            flush()
        if out_size > MAX_OUTPUT or max_work > MAX_WORKSPACE:
            raise ValueError("Pack exceeds the Web decoder limit")
        return struct.pack("<4sIII", b"AOZ1", out_size, max_work, len(frames)) + b"".join(frames)


def pack_records(archive, model, wasm):
    """Emit native archive and reversible transport records. All directory
    entries, offsets, padding and digests come from the canonical PCK writer."""
    entries = []
    spans = []
    pos = HEADER_BYTES
    for entry in archive.entries:
        pos += -pos % 16
        rec = model.get(entry.path)
        if rec:
            level = rec.level or (2 if entry.payload.startswith(b"RSCC") else 0)
            if level:
                native = wasm.native(rec.source, level)
                entry = entry.with_payload(native)
            spans.append((pos, replace(rec, size=len(entry.payload), level=level)))
        entries.append(entry)
        pos += len(entry.payload)
    decoded = encode_archive(replace(archive, entries=tuple(entries), was_gzip=False))
    cur = 0
    records = []
    for p, rec in spans:
        if p > cur:
            records.append(Record(decoded[cur:p]))
        records.append(rec)
        cur = p + rec.size
    if cur < len(decoded):
        records.append(Record(decoded[cur:]))
    return decoded, records
