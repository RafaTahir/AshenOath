"""Cut Vale's torn seam and turned-back cuff on the speaking C09 forearm."""

import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
SHARED = HERE.parent / "kael_mira_dressing"
sys.path.insert(0, str(SHARED))
from author_dressing import Cloth, GAME, Sleeve, weave

BODY = "C09_MotionFittedAssembly"
DONOR = "C09_Record_Keeper_Vale.glb"
OUTPUT = "res://assets/characters/vale_torn_cuff.res"
WOOL = np.array([77., 80., 93.])
FACING = np.array([102., 98., 97.])
YARN = np.array([129., 118., 105.])


def tailor(sleeve, rolled):
    cloth = Cloth(sleeve)
    # A diagonal side seam ends at the wrist. Lay each edge separately so
    # the donor's own dark sleeve can be seen through the split.
    def station(v):
        return (.637 + .143*v) if rolled else (.636 + .281*v)

    def split(v):
        start = max(0., (v - .14)/.86)
        return (1.02 - .25*v + .056*math.sin(v*5.8),
                (.025 + .145*start + .045*math.sin(start*math.pi)) if not rolled
                else .021 + .095*start)

    def shell(u, v):
        seam, gap = split(v)
        a = seam + gap + (math.tau - 2*gap)*u
        t = station(v) + .007*math.sin(3*a+v) + .003*math.cos(5*a-v)
        rib = .00065*(1.+math.cos(4*a+v*2.6))
        if rolled:
            lift = .0018 + rib + .0044*math.sin(v*math.pi)**.8 + .0012*math.sin(math.pi*v*2)**2
            color = FACING*(.86+.12*math.sin(math.pi*v))
        else:
            lift = .0014 + rib + .0017*math.exp(-((v-.90)/.05)**2)
            color = WOOL*(.86+.11*math.sin(math.pi*v)) + 3*math.sin(3*a+v)
        return t, a, lift, color, (a*.34, v*.67)

    cloth.panel(84, 12, shell)
    for side in (-1, 1):
        def lip(u, v, side=side):
            seam, gap = split(u)
            a = seam + side*(gap+v*.115)
            t = station(u) + .007*math.sin(3*a+u) + .003*math.cos(5*a-u)
            height = shell(0., u)[2] + .0008 + .0013*math.sin(math.pi*v)
            return t, a, height, FACING*(.78+.19*math.sin(math.pi*v)), (a*.34,u*.67)
        cloth.panel(24, 4, lip)
    # Ends of the warp on the longer lip. Each is caught at one end only.
    for i in range(6 if rolled else 11):
        source = .30 + .64*i/(5 if rolled else 10)
        side = -1 if i % 3 else 1
        def thread(u,v,start=source,side=side,i=i):
            seam,gap = split(start)
            a = seam + side*(gap+.028 - u*(.050+.040*math.sin(i*2.5)**2))
            t = station(start)+.007*math.sin(3*a+start)+.003*math.cos(5*a-start)
            t += u*.010*math.cos(i*1.3)+(v-.5)*.0033*(1.-.74*u)
            lift = shell(0.,start)[2]+.0011+.0009*math.sin(u*math.pi)
            return t,a,lift,YARN*(.81+.15*math.sin(i)),(u*.13,v*.07)
        cloth.panel(5,2,thread)
    # A folded return has a raised, pale inside edge. Two rows of thread
    # remain sewn into the unbroken section of the turn.
    if rolled:
        for back in (False,True):
            def ridge(u,v,back=back):
                along = .17+.78*u
                seam,gap = split(.6)
                a = seam+gap+(math.tau-2*gap)*along
                vv = (.26 if back else .68) + (v-.5)*.21
                t = station(vv)+.007*math.sin(3*a+vv)+.003*math.cos(5*a-vv)
                lift=shell(along,vv)[2]+.0004+.0029*math.sin(math.pi*v)
                return t,a,lift,FACING*(.93+.08*math.sin(math.pi*v)),(a*.34,vv*.67)
            cloth.panel(52,5,ridge)
    t,a,lift,_,_=shell(.0,.76)
    p,n,j,w,_=sleeve.at(t,a,lift+.0012)
    target={"point":p.tolist(),"normal":n.tolist(),
            "binds":[(sleeve.names[k],float(weight)) for k,weight in zip(j,w) if weight>1e-6]}
    return cloth,target


def main():
    original=Sleeve(DONOR,BODY,"Record_Keeper_Vale_MI_Peasant",(.145,.255))
    torn,split=tailor(original,False)
    rolled,fold=tailor(original,True)
    points=np.asarray(torn.p+rolled.p)
    pattern={"actor":"vargan_record_keeper|res://assets_external/design_pack_v1/humans/"+DONOR,
             "body":BODY,"output":OUTPUT,"title":"Vale’s split archive sleeve",
             "materials":{"SplitSeam":"Dark wool and snapped warp","TurnedCuff":"Folded wool reverse"},
             "surfaces":{"SplitSeam":torn.encode(),"TurnedCuff":rolled.encode()},
             "joints":original.names,"targets":{"split":split,"fold":fold},
             "size":np.ptp(points,axis=0).tolist()}
    with tempfile.TemporaryDirectory(prefix="vale-archive-sleeve-") as scratch:
        path=Path(scratch)
        weave(path)
        (path/"pattern.json").write_text(json.dumps(pattern,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(SHARED/"bake_dressing.gd"),"--",str(path)],check=True)


if __name__ == "__main__":
    main()
