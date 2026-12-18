"""Keep all of RecordArchive's original binary detail outside two cabinet x coordinates.

Run after passage.gd. The Godot export checks triangles and supplies the
revised walls. This step avoids re-quantizing the unrelated vertex normals.
"""
from pathlib import Path
import sys
import struct
import numpy as np
import zstandard as zstd
from native_fit import base, original, unpack, save
sys.path.insert(0, str(Path.cwd() / 'tools'))
from delivery_geometry import info

path = Path('assets_external/environment/props/RecordArchive_Authored.res')


def retrofit():
    source = unpack(original(path))[0]
    patch = bytearray(source)
    checked = unpack((base / 'patch' / path).read_bytes())[0]
    assert len(source) == len(checked)
    moved = np.zeros(2, dtype=np.int64)
    for offset, _, key, count, stride, _ in info(source):
        if key != 'vertex_data':
            continue
        assert stride == 20
        vertices = np.frombuffer(patch, '<f4', count=count * 3, offset=offset).reshape(-1, 3)
        left = (vertices[:, 2] < -15.10) & (vertices[:, 0] > 3.70) & (vertices[:, 0] < 6.6)
        right = (vertices[:, 2] < -15.10) & (vertices[:, 0] >= 6.6)
        moved += [left.sum(),right.sum()]
        vertices[left, 0] -= .88
        vertices[right, 0] += .36
        candidate = np.frombuffer(checked, '<f4', count=count * 3, offset=offset)
        assert np.max(np.abs(candidate - vertices.reshape(-1))) < .000002
    assert list(moved) == [3850, 3848]
    data = bytes(patch)
    size = 1 << 20
    codec = zstd.ZstdCompressor(level=18)
    chunks = [codec.compress(data[p:p+size]) for p in range(0, len(data)+1, size)]
    head = struct.pack('<4sIII', b'RSCC', 2, size, len(data))
    result = head + struct.pack('<%dI' % len(chunks), *map(len, chunks)) + b''.join(chunks) + b'RSCC'
    assert unpack(result)[0] == data
    save(base / 'patch' / path, result)
    print('RecordArchive fitted', list(moved), len(result))


if __name__ == '__main__':
    retrofit()
