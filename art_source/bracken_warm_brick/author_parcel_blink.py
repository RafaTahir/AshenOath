"""Bake a single blink over Bracken’s real strap-side M13 socket."""
import json
import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "bracken_jaw_hollow"))
from fit_lids import Pair, GAME


class StrapSideBlink(Pair):
    def make(self, sign):
        if sign > 0:
            super().make(sign, close_one=True)

class SleepingLids(Pair):
    def make(self, sign):
        super().make(sign, close_one=True)

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sleep", action="store_true", help="Fit full closure on both eyes for camp rest")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="bracken-parcel-blink-") as temp:
        source = Path(temp) / "socket.json"
        lids = SleepingLids() if args.sleep else StrapSideBlink()
        source.write_text(json.dumps(lids.output(), separators=(",", ":")))
        subprocess.run([os.environ.get("GODOT", "godot"), "--headless", "--audio-driver", "Dummy",
                        "--path", str(GAME), "--script", str(HERE / "bake_parcel_blink.gd"),
                        "--", str(source), *(["sleep"] if args.sleep else [])], check=True)
