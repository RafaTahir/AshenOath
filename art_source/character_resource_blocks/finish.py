"""Finish shipped character figures using independently seekable native Godot RSCC blocks.

The input and output both contain exactly one Zstandard frame per Godot block.
Only the envelope changes. The native resource records, packed mesh buffers,
mip chains, indices, blend targets, paths and UIDs remain the cooker's bytes.
"""
import argparse
import ctypes
import ctypes.util
import os
from pathlib import Path
import stat
import struct
import tempfile


ROOT = Path(__file__).resolve().parents[2]
ART = ROOT/"outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props"
GREYFEN = ("elna_tends_harls_herbs", "tor_sets_out_evins_plant", "tor_at_the_yew",
           "passenger_with_his_pot", "the_two_chair_bearers", "gate_carter",
           "bera_at_nessas", "bera_after_supper", "siv_water_pails", "bench_hen_children",
           "shrine_wrist_girl", "greyfen_square_hen", "siv_through_the_gate", "harl_warms_elnas_shoes")
PROLOGUE = ("oren_under_the_wagon", "bram_breakfast_figure", "oren_waves_from_the_wagon",
            "sella_gate_figure", "sella_at_the_porch", "oren_at_the_porch", "sella_asks_anwen",
            "sella_on_the_tailboard", "oren_under_anwens_shawl", "sella_holds_oren", "hands_at_the_shawl")
GREYFEN_CAST = ("pell_kitchen_pallet.scn", "toma_beside_pell.scn", "pell_fever_pallet.scn",
                "pell_feed_bill.res", "pell_shows_the_window.res", "harl_warms_elnas_shoes_left.res",
                "harl_warms_elnas_shoes_right.res", "harls_boot_laces.res", "carter_lifts_his_cap.res",
                "passengers_chair_and_pot.scn", "brams_cart_mare.scn", "fold_ewe.scn")
MAGIC = b"RSCC"
ZSTD = 2
BLOCK_BYTES = 65536
LEVEL = 19


class Frames:
    def __init__(self):
        name = ctypes.util.find_library("zstd")
        if not name:
            raise RuntimeError("Character finishing requires libzstd")
        lib = ctypes.CDLL(name)
        pointer, length, integer = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int
        for function, args, result in (
                ("ZSTD_compress", [pointer,length,pointer,length,integer], length),
                ("ZSTD_decompress", [pointer,length,pointer,length], length),
                ("ZSTD_compressBound", [length], length),
                ("ZSTD_isError", [length], ctypes.c_uint),
                ("ZSTD_getErrorName", [length], ctypes.c_char_p)):
            fn = getattr(lib,function)
            fn.argtypes, fn.restype = args,result
        self.lib = lib

    def length(self, result):
        if self.lib.ZSTD_isError(result):
            raise ValueError(self.lib.ZSTD_getErrorName(result).decode())
        return result

    def unpack(self, frame, amount):
        output = ctypes.create_string_buffer(max(1,amount))
        size = self.length(self.lib.ZSTD_decompress(output,amount,frame,len(frame)))
        if size != amount:
            raise ValueError("Incomplete native resource block")
        return output.raw[:size]

    def pack(self, data):
        capacity = self.lib.ZSTD_compressBound(len(data))
        output = ctypes.create_string_buffer(capacity)
        size = self.length(self.lib.ZSTD_compress(output,capacity,data,len(data),LEVEL))
        return output.raw[:size]


def finish(path, frames):
    path = Path(path)
    before = path.read_bytes()
    if before[:4] != MAGIC or before[-4:] != MAGIC:
        raise ValueError(f"{path} is not a native compressed Godot resource")
    mode, block, length = struct.unpack_from("<3I", before, 4)
    if mode != ZSTD or not block:
        raise ValueError(f"Unsupported native compression header: {path}")
    count = length//block + 1
    sizes = struct.unpack_from(f"<{count}I",before,16)
    offset = 16+4*count
    if offset+sum(sizes)+4 != len(before):
        raise ValueError(f"Incomplete native resource table: {path}")
    data = bytearray()
    for size in sizes:
        remaining = length-len(data)
        data.extend(frames.unpack(before[offset:offset+size], min(block,remaining)))
        offset += size
    # Godot's seek table includes a final empty frame for exact multiples.
    blocks = [frames.pack(bytes(data[i*BLOCK_BYTES:(i+1)*BLOCK_BYTES]))
              for i in range(length//BLOCK_BYTES+1)]
    head = MAGIC + struct.pack("<3I",mode,BLOCK_BYTES,length)
    table = struct.pack(f"<{len(blocks)}I", *(len(value) for value in blocks))
    output = head+table+b"".join(blocks)+MAGIC
    if len(output) >= len(before):
        print(f"{path.name}: kept {len(before):,} native bytes", flush=True)
        return 0
    # An interrupted cook shouldn't strand the source mesh or change its mode.
    fd, temp = tempfile.mkstemp(dir=path.parent, prefix="."+path.name+".")
    try:
        with os.fdopen(fd,"wb") as file:
            file.write(output)
        os.chmod(temp,stat.S_IMODE(path.stat().st_mode))
        os.replace(temp,path)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)
    saved = len(before)-len(output)
    print(f"{path.name}: {len(before):,} -> {len(output):,}, saved {saved:,}", flush=True)
    return saved


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("paths", nargs="*", type=Path)
    args = cli.parse_args()
    if args.paths:
        paths = args.paths
    else:
        paths = [ART/region/(name+".res") for region, names in
                 (("greyfen", GREYFEN), ("prologue", PROLOGUE)) for name in names]
        paths.extend(ART/"greyfen"/name for name in GREYFEN_CAST)
    frames = Frames()
    saved = sum(finish(path,frames) for path in paths)
    print(f"Character resource envelope savings: {saved:,} bytes")


if __name__ == "__main__":
    main()
