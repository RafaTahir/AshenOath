"""Curl Anwen's C01 right hand over the existing shrine basin's rolled rim."""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/anwens_four_silver"))
from author_hand import CountingHand, GAME, hand_frame

OUT = GAME / "assets/narrative_props/prologue/anwen_braces_the_basin.res"


def rim(a, radius=.208, h=.157):
    # The handworked lip in author_shrine_porch.gd, in the basin's own frame.
    hand = 1 + .0051*math.sin(a*5+.5) + .0031*math.sin(a*9-1.13)
    return np.array([radius*1.04*hand*math.cos(a), h+.0018*math.sin(a*3+.42),
                     radius*.95*hand*math.sin(a)])


def main():
    hand = CountingHand()
    hand.pose = {bone: np.eye(4) for bone in hand.skin}
    # The loose sleeve exits to the keeper's right. The back stays up as the
    # fingertips curl round the outside roll and the thumb bears inside.
    hand.frame = hand_frame([.91, .27, .34], -.22)
    for digit, angles in (("index", (.50,.66,.27)), ("middle", (.58,.83,.39)),
                          ("ring", (.58,.80,.42)), ("pinky", (.51,.71,.41))):
        for joint, bend in zip(hand.fingers[digit]["chain"], angles):
            hand.bend(joint, [0.,0.,1.], bend)
    a = .68
    # Positive thumb-side z places the thumb towards the nearer end of the roll.
    sites = {"thumb":rim(a+.055,.192,.146), "index":rim(a-.013,.203,.150),
             "middle":rim(a-.107,.204,.151), "ring":rim(a-.185,.203,.150),
             "pinky":rim(a-.256,.201,.147)}
    hand.rest = sites["index"] - hand.frame @ np.array([-.110,-.049,.023])
    for _ in range(3):
        for digit, target in sites.items():
            hand.pose_pad(hand.fingers[digit], target)
    bones = np.array([hand.pose[node] for node in hand.skin])
    blend = np.sum(bones[hand.bones]*hand.weights[:,:,None,None],axis=1)
    p = np.einsum("nij,nj->ni",blend[:,:3,:3],hand.pos) + blend[:,:3,3]
    n = np.einsum("nij,nj->ni",np.linalg.inv(blend[:,:3,:3]).transpose(0,2,1),hand.nor)
    n = n / np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1.e-12)
    arrays = {"p":p @ hand.frame.T+hand.rest, "n":n @ hand.frame.T,
              "uv":hand.uv, "i":hand.tris[:,::-1]}
    data = {name:np.asarray(arr).flatten().round(7).tolist() for name,arr in arrays.items()}
    with tempfile.TemporaryDirectory(prefix="anwen-porch-rim-") as tmp:
        work=Path(tmp)
        (work/"project.godot").write_text("config_version=5\n")
        (work/"hand.json").write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(work),
                        "--script",str(HERE/"bake_grip.gd"),"--",str(OUT)],check=True)
    subprocess.run([sys.executable,str(ROOT/"art_source/character_resource_blocks/finish.py"),str(OUT)],check=True)


if __name__ == "__main__":
    main()
