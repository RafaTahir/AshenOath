"""Build-side execution of the exact Web decoder, without a game process."""

import struct
from optimize_web_resources import read_blocks


class Wasm:
    def __init__(self, path):
        import wasmtime as wt

        self.store = wt.Store()
        module = (
            wt.Module(self.store.engine, path)
            if isinstance(path, bytes)
            else wt.Module.from_file(self.store.engine, str(path))
        )
        self.api = wt.Instance(self.store, module, []).exports(self.store)
        self.memory = self.api["memory"]
        self.base = self.api["heap"](self.store)

    def ensure(self, bytes):
        need = bytes - self.memory.data_len(self.store)
        if need > 0:
            self.memory.grow(self.store, (need + 65535) // 65536)

    def write(self, ptr, data):
        self.memory.write(self.store, data, ptr)

    def read(self, ptr, n):
        return bytes(self.memory.read(self.store, ptr, ptr + n))

    def native(self, s, level=2):
        m = self.base
        out = m + len(s)
        room = len(s) * 2 + 8192
        self.ensure(out + room)
        self.write(m, s)
        n = self.api["native"](self.store, out, room, m, len(s), level)
        if not n:
            raise ValueError("Native compression failed")
        b = self.read(out, n)
        if level == 4:
            import zstandard as zstd

            if (
                b[:12] != s[:12]
                or zstd.ZstdDecompressor().decompress(b[12:], max_output_size=len(s) - 12) != s[12:]
            ):
                raise ValueError("GDSC tokenizer bytes changed")
        elif read_blocks(b) != s[4:]:
            raise ValueError("Compressed resource identity mismatch")
        return b

    def restore(self, payload, dictionary=b""):
        if payload[:4] != b"AOZ1" or len(payload) < 16:
            raise ValueError("Expected an AOZ1 frame")
        size, work = struct.unpack_from("<II", payload, 4)
        if not size or size > 64 * 1024**2 or work > 48 * 1024**2:
            raise ValueError("Invalid decoder bounds")
        dic = self.base
        inp = dic + len(dictionary)
        dst = inp + len(payload)
        scratch = dst + size
        self.ensure(scratch + work)
        if dictionary:
            self.write(dic, dictionary)
        self.write(inp, payload)
        ok = self.api["restore"](
            self.store, dst, size, inp, len(payload), dic, len(dictionary), scratch, work
        )
        if not ok:
            raise ValueError("Asset decoder rejected the frame")
        return self.read(dst, size)
