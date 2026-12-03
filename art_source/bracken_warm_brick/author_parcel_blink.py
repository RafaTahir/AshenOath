"""Bake a single blink over Bracken’s real strap-side M13 socket."""
import json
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


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="bracken-parcel-blink-") as temp:
        source = Path(temp) / "socket.json"
        source.write_text(json.dumps(StrapSideBlink().output(), separators=(",", ":")))
        subprocess.run([os.environ.get("GODOT", "godot"), "--headless", "--audio-driver", "Dummy",
                        "--path", str(GAME), "--script", str(HERE / "bake_parcel_blink.gd"),
                        "--", str(source)], check=True)
