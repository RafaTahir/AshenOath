"""Repack native Godot resources without editing their decoded content."""
import argparse
from dataclasses import replace
from pathlib import Path
import gzip
import io
import struct
import zstandard as zstd

from compact_runtime_packs import encode_archive, parse_archive


def read_blocks(data):
    if data[:4] != b"RSCC" or data[-4:] != b"RSCC":
        raise ValueError("Invalid compressed Godot resource")
    codec, size, length = struct.unpack_from("<III", data, 4)
    if codec != 2 or not size:
        raise ValueError("Expected Zstandard blocks")
    count = length // size + 1
    sizes = struct.unpack_from("<%dI" % count, data, 16)
    offset = 16 + 4 * count
    decoder = zstd.ZstdDecompressor()
    output = bytearray()
    for n in sizes:
        output.extend(decoder.decompress(data[offset:offset + n], max_output_size=size))
        offset += n
    if len(output) != length or offset + 4 != len(data):
        raise ValueError("Godot resource length mismatch")
    return bytes(output)


def native(data, level, block_limit):
    if len(data) < 8192 or data[:8] != b'RSCC\2\0\0\0':
        return data
    raw = read_blocks(data)
    # Keep random seeks bounded. Godot expects an extra last block even at
    # exact multiples, including the empty trailing frame.
    size = min(block_limit, len(raw) + 1)
    encoder = zstd.ZstdCompressor(level=level)
    chunks = [encoder.compress(raw[i:i + size]) for i in range(0, len(raw) + 1, size)]
    header = struct.pack('<4sIII', b'RSCC', 2, size, len(raw))
    sizes = struct.pack('<%dI' % len(chunks), *map(len, chunks))
    candidate = header + sizes + b''.join(chunks) + b'RSCC'
    if len(candidate) >= len(data):
        return data
    if read_blocks(candidate) != raw:
        raise ValueError("Repacking changed resource bytes")
    return candidate


def layers(data):
    """Yield length-prefixed images only for complete, lossless WebP chains."""
    if data[:4] != b"GST2" or len(data) < 72:
        return []
    count = struct.unpack_from("<I", data, 44)[0] + 1
    if count > 32:
        return []
    offset = 52
    result = []
    for _ in range(count):
        if data[offset+4:offset+8] != b"RIFF" or data[offset+16:offset+20] != b"VP8L":
            return []
        length = struct.unpack_from("<I", data, offset)[0]
        end = offset + 4 + length
        if end > len(data) or length < 16:
            return []
        result.append(data[offset:end])
        offset = end
    return result if offset == len(data) else []


def webp(data):
    if len(data) < 32768:
        return data
    images = layers(data)
    if not images:
        return data
    return data[:52] + b"".join(encode_image(image) for image in images)


def encode_image(image):
    if len(image) + 52 < 32768:
        return image
    from PIL import Image
    with Image.open(io.BytesIO(image[4:])) as src:
        if src.mode not in ("RGB", "RGBA") or getattr(src, "is_animated", False):
            return image
        output = io.BytesIO()
        src.save(output, format="WEBP", lossless=True, exact=True, quality=100, method=6)
        alt = output.getvalue()
        if len(alt) >= len(image) - 4 or alt[12:16] != b"VP8L":
            return image
        with Image.open(io.BytesIO(alt)) as dst:
            if src.size != dst.size or src.mode != dst.mode or src.tobytes() != dst.tobytes():
                return image
    return struct.pack("<I", len(alt)) + alt


def optimize(path, data):
    if path.endswith(".ctex"):
        return webp(data)
    if not path.endswith((".res", ".scn")):
        return data
    best = native(data, 16, 512 * 1024)
    if len(best) > 260000 and best[:8] == b"RSCC\2\0\0\0" and struct.unpack_from("<I", best, 12)[0] > 524288:
        best = native(best, 18, 4 * 1024 * 1024)
    if len(best) > 128000:
        best = native(best, 21, 4 * 1024 * 1024)
    return best


def pixels(data):
    from PIL import Image
    images = layers(data)
    if not images:
        raise ValueError("Unsupported texture layout")
    result = []
    for layer in images:
        with Image.open(io.BytesIO(layer[4:])) as image:
            if getattr(image, "is_animated", False):
                raise ValueError("Animated texture")
            result.append((image.size, image.mode, image.tobytes()))
    return data[:52], result


def verify_replacement(path, original, candidate):
    """Also check cached results. Only the encoding of an entry may change."""
    if original == candidate:
        return
    same = False
    if path.endswith((".res", ".scn")):
        same = read_blocks(original) == read_blocks(candidate)
    elif path.endswith(".ctex"):
        same = pixels(original) == pixels(candidate)
    if not same or len(candidate) >= len(original):
        raise ValueError(f"Invalid lossless replacement for {path}")


def optimized_archive(source, cache=()):
    """Read-only input. Optionally combine worker PCKs for different resource types."""
    archive = parse_archive(source)
    workers = [{entry.path: entry.payload for entry in parse_archive(p.read_bytes()).entries}
               for p in cache if p.is_file()]
    entries = []
    for entry in archive.entries:
        if cache:
            best = min([entry.payload] + [worker[entry.path] for worker in workers], key=len)
        else:
            best = optimize(entry.path, entry.payload)
        verify_replacement(entry.path, entry.payload, best)
        entries.append(entry if best == entry.payload else entry.with_payload(best))
    return replace(archive, entries=tuple(entries), was_gzip=False)


def main():
    parser = argparse.ArgumentParser(description="Losslessly optimize a staged Godot PCK before manifest hashing.")
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    if args.destination.exists():
        parser.error("Specify a new staging path. Do not overwrite a release.")
    original = args.source.read_bytes()
    raw = encode_archive(optimized_archive(original))
    candidate = gzip.compress(raw, compresslevel=9, mtime=0) if original.startswith(b"\x1f\x8b") else raw
    result = min((original, candidate), key=len)
    with args.destination.open("xb") as output:
        output.write(result)
    print(f"{args.source.name}: {len(original)} -> {len(result)} bytes")


if __name__ == "__main__":
    main()
