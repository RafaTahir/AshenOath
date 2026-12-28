"""Build AOZ1 transport from canonical native Godot packs in staging.

No network or engine. The same WASM binary produces and reconstitutes RSCC.
The optional local cache is keyed on all inputs. Even a cache hit must
reconstruct the exact PCK from the current source before it is accepted.
"""

from __future__ import annotations
from dataclasses import replace
import gzip
import hashlib
import struct
from pathlib import Path
from compact_runtime_packs import encode_archive, parse_archive
from delivery_geometry import FRAME_LIMIT, Encoder, Record, geometry, pack_records, shared_ranges, token_record
from delivery_wasm import Wasm


def digest(b):
    return hashlib.sha256(b).hexdigest()


def stamp(data):
    return {"bytes": len(data), "sha256": digest(data)}


def native_model(archive):
    return {entry.path: rec for entry in archive.entries if (rec := geometry(entry))}


def gzip_transport(data):
    return gzip.compress(data, compresslevel=9, mtime=0)


def as_file(folder, kind, data):
    path = "packs/" + kind + "-" + digest(data)[:24] + ".bin"
    (folder / path).write_bytes(gzip_transport(data))
    return dict(path=path, **stamp(data))


# Greyfen is the largest transfer on the first visit. Multi-frame decoding
# shares one arena, so the largest interval determines how much memory every
# subsequent actor inherits until the delivery worker retires.
OPENING_FRAME_LIMIT = 4 * 1024**2
OPENING_REUSE_WORK = 6 * 1024**2


class Delivery:
    def __init__(self, decoder, cache=None, level=19):
        self.program = decoder.read_bytes()
        self.wasm = Wasm(self.program)
        self.cache = cache
        if cache:
            cache.mkdir(parents=True, exist_ok=True)
        self.encoder = Encoder(level)
        self.cache_id = hashlib.sha256(self.program)
        for filename in ("delivery_geometry.py", "encode_delivery.py"):
            self.cache_id.update(Path(__file__).with_name(filename).read_bytes())
        self.cache_id.update(str(level).encode())
        self.basis = b""
        self.offsets = {}
        self.metadata = {}

    def prepare(self, out, archives, license_path):
        # Do not retain all extracted assets simultaneously. An iterator
        # lets the previous pack go when advancing to the next one.
        self.offsets, record = shared_ranges((k, native_model(a)) for k, a in archives)
        self.basis = record.source
        if not self.basis:
            raise ValueError("No shared geometry in this export")
        self.cache_id.update(self.basis)
        wire = self.encoder.encode([record])
        if self.wasm.restore(wire) != self.basis:
            raise ValueError("Incorrect basis")
        (out / "packs").mkdir(parents=True, exist_ok=True)
        self.metadata = {
            "format": "AOZ1",
            "decoder": as_file(out, "decoder", self.program),
            "basis": dict(
                as_file(out, "basis", wire),
                decoded_bytes=len(self.basis),
                decoded_sha256=digest(self.basis),
            ),
        }
        (out / "zstd-license.txt").write_bytes(license_path.read_bytes())
        return self.metadata

    def encode(self, archive, previous=None, retained=None, *, opening=False):
        """Return deployed gzip bytes, native GDPC and wire receipt."""
        model = native_model(archive)
        native, records = pack_records(archive, model, self.wasm)
        self.encoder.cache.clear()
        frame_limit = OPENING_FRAME_LIMIT if opening else FRAME_LIMIT
        cached = None
        if self.cache:
            key = self.cache_id.copy()
            key.update(struct.pack("<I", frame_limit))
            key.update(native)
            cached = self.cache / (key.hexdigest() + ".gz")
        # A previous build can supply an interval stream only when the
        # current decoder and basis reconstruct the current native archive.
        reuse = None
        if retained and retained.startswith(b"\x1f\x8b"):
            wire = gzip.decompress(retained)
            # A matching native hash alone cannot retire a high-scratch stream.
            work_limit = OPENING_REUSE_WORK if opening else 16 * 1024**2
            if wire.startswith(b"AOZ1") and int.from_bytes(wire[8:12], "little") <= work_limit:
                try:
                    if self.wasm.restore(wire, self.basis) == native:
                        reuse = wire
                except ValueError:
                    pass
        if reuse is not None:
            return retained, native, stamp(reuse)
        if cached and cached.is_file():
            packed = cached.read_bytes()
            data = gzip.decompress(packed)
        else:
            data = self.encoder.encode(records, self.offsets, frame_limit=frame_limit)
            packed = gzip_transport(data)
        check = self.wasm.restore(data, self.basis)
        if check != native:
            raise ValueError("Transport changed GDPC contents")
        if cached and not cached.exists():
            cached.write_bytes(packed)
        # For already dense packs avoid worker cost for negligible savings.
        if not model or previous is not None:
            old = encode_archive(replace(archive, was_gzip=False))
            keep = gzip_transport(old)
            if previous and len(previous) < len(keep) and gzip.decompress(previous) == old:
                keep = previous
            if len(keep) <= len(packed) + 1024:
                return keep, old, None
        return packed, native, stamp(data)

    def root(self, archive, out):
        # The exact same lossless artwork is used by CSS and by the Godot
        # menu. Borrow its bytes once. Keep native directory & MD5 intact.
        model = native_model(archive)
        model.update({e.path: rec for e in archive.entries if (rec := token_record(e))})
        native, records = pack_records(archive, model, self.wasm)
        [poster] = [
            e
            for e in archive.entries
            if e.path.startswith(".godot/imported/greyfen_menu_stylized.png-")
            and e.path.endswith(".ctex")
        ]
        image = poster.payload[56:]
        if (
            not image.startswith(b"RIFF")
            or image[8:12] != b"WEBP"
            or len(image) != 8 + struct.unpack_from("<I", image, 4)[0]
        ):
            raise ValueError("The required poster is no longer a single WebP")
        offset = native.index(image)
        name = "menu-" + digest(image)[:24] + ".webp"
        (out / name).write_bytes(image)
        self.metadata["poster"] = dict(path=name, **stamp(image), offset=offset)
        # Keep root geometry and the embedded manifest byte-identical. The
        # root has no dictionary dependency and starts in parallel with it.
        blank = native[:offset] + bytes(len(image)) + native[offset + len(image) :]
        locations = [
            i for i, r in enumerate(records) if not r.level and not r.fields and image in r.source
        ]
        if len(locations) != 1:
            raise ValueError("Poster is not in a single literal interval")
        slot = locations[0]
        records[slot] = Record(records[slot].source.replace(image, bytes(len(image)), 1))
        self.encoder.cache.clear()
        # The root is decoded alongside the engine compiler. Keep its
        # temporary storage below one full copy of the boot pack. The
        # shared dictionary and all subsequent packs keep their existing
        # interval targets and byte identities.
        wire = self.encoder.encode(records, frame_limit=3 * 1024 * 1024)
        if self.wasm.restore(wire) != blank:
            raise ValueError("Root reconstruction failed")
        (out / "index.pck").write_bytes(gzip_transport(wire))
        return native
