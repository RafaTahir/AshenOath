"""Read canonical native bytes from a staged or published Web release.

The transport can have three identities: on disk, after HTTP decoding and
after the reversible AOZ1 filter. The runtime and Godot only accept the last.
This reader is also used to unpack a release before a subsequent rebuild.
"""

from __future__ import annotations
from functools import lru_cache
import gzip
import hashlib
import json
from pathlib import Path


def digest(blob):
    return hashlib.sha256(blob).hexdigest()


def http_body(payload, encoding):
    if encoding == "gzip":
        return gzip.decompress(payload)
    if encoding == "br":
        import brotli

        return brotli.decompress(payload)
    if encoding and encoding != "identity":
        raise ValueError(f"Unsupported HTTP encoding: {encoding}")
    return payload


def checked_attachment(directory, spec, encoded):
    relative = Path(spec["path"])
    path = (directory / relative).resolve()
    if relative.is_absolute() or not path.is_relative_to(directory.resolve()):
        raise ValueError("Attachment is outside the release")
    b = http_body(path.read_bytes(), "gzip" if encoded else "")
    if len(b) != spec["bytes"] or digest(b) != spec["sha256"]:
        raise ValueError(f"Incorrect delivery attachment: {relative}")
    return b


def chunks(body):
    """Yield the same independently bounded frames the worker reconstructs."""
    import struct
    import zstandard as zstd

    magic, size, work, count = struct.unpack_from("<4sIII", body)
    if (
        magic != b"AOZ1"
        or len(body) < 24
        or size > 64 * 1024**2
        or not 1 <= count <= 4096
        or work > 48 * 1024**2
    ):
        raise ValueError("Invalid asset envelope")
    if count == 1:
        yield size, body
        return
    pos = 16
    total = 0
    for _ in range(count):
        stored, raw = struct.unpack_from("<II", body, pos)
        end = pos + 8 + stored
        if end > len(body) or raw > work:
            raise ValueError("Invalid Zstandard interval")
        source = body[pos + 8 : end]
        if zstd.frame_content_size(source) != raw:
            raise ValueError("Invalid frame size")
        table = zstd.ZstdDecompressor().decompress(source, max_output_size=raw)
        (records,) = struct.unpack_from("<I", table)
        head = 4
        block = 0
        for _ in range(records):
            length, _, _, ops, _ = struct.unpack_from("<5I", table, head)
            head += 20 * (1 + ops)
            block += length
        total += block
        if head > len(table) or not block or total > size:
            raise ValueError("Invalid frame layout")
        yield block, struct.pack("<4sIII", magic, block, work, 1) + body[pos:end]
        pos = end
    if total != size or pos != len(body):
        raise ValueError("Incomplete asset transfer")


class WebDecoder:
    def __init__(self, directory, descriptor):
        from delivery_wasm import Wasm

        if descriptor["format"] != "AOZ1":
            raise ValueError("Unrecognized Web delivery format")
        self.descriptor = descriptor
        self.directory = directory
        decoder = checked_attachment(directory, descriptor["decoder"], True)
        self.engine = Wasm(decoder)
        basis = descriptor["basis"]
        self.shared = self.engine.restore(checked_attachment(directory, basis, True))
        if len(self.shared) != basis["decoded_bytes"] or digest(self.shared) != basis["decoded_sha256"]:
            raise ValueError("Incorrect shared array identity")

    def materialize(self, body, root=False, blocks=None):
        if not body.startswith(b"AOZ1"):
            return body

        def restore():
            for n, frame in chunks(body):
                if blocks is not None:
                    blocks.append(n)
                yield self.engine.restore(frame, b"" if root else self.shared)

        payload = b"".join(restore())
        if root:
            poster = self.descriptor["poster"]
            pic = checked_attachment(self.directory, poster, False)
            pos = poster["offset"]
            if pos < 0 or payload[pos : pos + len(pic)] != bytes(len(pic)):
                raise ValueError("Invalid poster span")
            payload = payload[:pos] + pic + payload[pos + len(pic) :]
        return payload


@lru_cache(maxsize=1)
def reader(directory, descriptor):
    return WebDecoder(directory, json.loads(descriptor))


def decoded_pck(path, release=None):
    data = path.read_bytes()
    raw = http_body(data, "gzip") if data.startswith(b"\x1f\x8b") else data
    if raw.startswith(b"AOZ1"):
        root = path.name == "index.pck"
        folder = path.parent if root else path.parent.parent
        if release is None:
            release = json.loads((folder / "release_manifest.json").read_bytes())
        desc = release["delivery"]
        raw = reader(folder, json.dumps(desc, sort_keys=True)).materialize(raw, root)
    if not raw.startswith(b"GDPC"):
        raise ValueError(f"Expected Godot pack: {path}")
    return raw


def resource_identity(record, payload, encoding, decoder=None):
    """Bind the wire and native byte lengths without assuming they coincide."""
    body = http_body(payload, encoding)
    native = body
    if record["path"].endswith(".pck"):
        if body.startswith(b"AOZ1"):
            if decoder is None:
                raise ValueError("Missing Web decoder")
            blocks = []
            native = decoder.materialize(body, record["path"] == "index.pck", blocks)
            if len(blocks) > 1:
                record["blocks"] = blocks
            record.update(delivery="AOZ1", wire_bytes=len(body), wire_sha256=digest(body))
        if not native.startswith(b"GDPC"):
            raise ValueError("Invalid GDPC: " + record["path"])
    record.update(content_encoding=encoding, decoded_bytes=len(native), decoded_sha256=digest(native))
    return native
