"""Take the chair and the small lidded pot from the same Greyfen prop library."""
from pathlib import Path
import json
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(HERE.parent / "art_recovery_v2/tools"))
from living_world_gltf_transport import _accessor


def piece(filename):
    source = GAME / "assets_external/environment/props"
    doc = json.loads((source / (filename + ".gltf")).read_text())
    data = (source / doc["buffers"][0]["uri"]).read_bytes()
    geometry = []
    for prim in doc["meshes"][0]["primitives"]:
        attrs = prim["attributes"]
        positions, normals, uv = [np.asarray(_accessor(doc, data, attrs[k])) for k in
                                  ("POSITION", "NORMAL", "TEXCOORD_0")]
        triangles = np.asarray(_accessor(doc, data, prim["indices"]), dtype=int).reshape(-1, 3)
        name = doc["materials"][prim["material"]]["name"]
        geometry.append({"p":positions.round(7).ravel().tolist(), "n":normals.round(7).ravel().tolist(),
                         "uv":uv.round(7).ravel().tolist(), "i":triangles[:, ::-1].ravel().tolist(),
                         "metal": name.endswith("Metal")})
    return geometry


def main():
    with tempfile.TemporaryDirectory(prefix="greyfen-passenger-chair-") as directory:
        work = Path(directory) / "native.json"
        work.write_text(json.dumps({"Chair":piece("Chair_1"), "CookingPot":piece("Pot_1_Lid")},
                                   separators=(",", ":")))
        subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
                        "--script", str(HERE/"bake_furniture.gd"), "--", str(work)],check=True)


if __name__ == "__main__":
    main()
