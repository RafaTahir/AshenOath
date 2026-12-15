"""Build the self-contained Web pack decoder with Zig 0.13 and the BSD Zstd source.

Pass an unpacked Zig executable and the *unmodified* PyPI zstandard 0.23.0
source tarball. This tool does not install packages or use a network.
"""

import argparse
import hashlib
from pathlib import Path
import subprocess
import tarfile
import tempfile


ARCHIVE_HASH = "b2d8c62d08e7255f68f7a740bae85b3c9b8e5466baa9cbf7f57f1cde0ac6bc09"
CC = "cc -target wasm32-freestanding -mcpu=generic+bulk_memory -O3 -ffunction-sections -fdata-sections -fno-stack-protector -ffp-contract=off -nostdlib -D__EMSCRIPTEN__ -DZSTD_LIB_DEPRECATED=0 -Ishim -Ilib/zstd -DZSTD_EXCLUDE_GREEDY_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_LAZY_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_LAZY2_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTLAZY2_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTOPT_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTULTRA_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTULTRA2_BLOCK_COMPRESSOR -DZSTD_STRIP_ERROR_STRINGS ".split()
LINK = "wasm-ld --no-entry --export-memory --export=heap --export=native --export=unpack -z stack-size=262144 --strip-all --max-memory=167772160 --export=restore".split()
SHIM = """#include <stddef.h>
#ifndef AO_LIB
#define AO_LIB
#define assert(x) ((void)0)
void *memcpy(void * restrict, const void * restrict, size_t);
void *memmove(void *, const void *, size_t);
void *memset(void *, int, size_t);
int memcmp(const void *, const void *, size_t);
void *malloc(size_t);
void *calloc(size_t, size_t);
void free(void *);
void abort(void);
#endif
"""


def build(zig, tarball, out):
    zig = str(zig.resolve())
    if subprocess.check_output([zig, "version"], text=True).strip() != "0.13.0":
        raise ValueError("The decoder is pinned to Zig 0.13.0")
    if hashlib.sha256(tarball.read_bytes()).hexdigest() != ARCHIVE_HASH:
        raise ValueError("Incorrect source archive")
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        root = Path(tmp)
        lib = root / "lib" / "zstd"
        lib.mkdir(parents=True)
        with tarfile.open(tarball) as tar:
            for name in ("LICENSE", "zstd.c", "zstd.h", "zstd_errors.h"):
                data = tar.extractfile("zstandard-0.23.0/zstd/" + name).read()
                (lib / name).write_bytes(data)
        # The compressor and decoder use preallocated memory only. Exclude the
        # unused dictionary trainer, legacy and file APIs from this build.
        source = (lib / "zstd.c").read_bytes()
        end = source.index(b"/**** start inlining dictBuilder/cover.c")
        (root / "zcore.c").write_bytes(source[:end])
        (root / "stream.c").write_bytes(Path(__file__).with_name("delivery_stream.c").read_bytes())
        (root / "shim").mkdir()
        for name in "stdlib string assert stdio errno time inttypes".split():
            (root / "shim" / (name + ".h")).write_bytes(SHIM.encode("ascii"))
        for name in ("zcore", "stream"):
            subprocess.run([zig, *CC, "-c", name + ".c", "-o", name + ".o"], cwd=root, check=True)
        subprocess.run([zig, *LINK, "stream.o", "zcore.o", "-o", "stream.wasm"], cwd=root, check=True)
        (out / "stream.wasm").write_bytes((root / "stream.wasm").read_bytes())
        (out / "zstd-license.txt").write_bytes((lib / "LICENSE").read_bytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zig", type=Path)
    parser.add_argument("tarball", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    build(args.zig, args.tarball, args.out)
