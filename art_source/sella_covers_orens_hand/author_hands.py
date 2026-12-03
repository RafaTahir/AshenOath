"""Cut the stopped-wagon insert from Oren's seated body and Sella's original sleeves.

Use the Mint art Python through the project launcher. Coordinates are metres in
Oren's board frame. His right hand, the parcel and the wagon remain at rest.
"""
import copy
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "oren_under_anwens_shawl"))
import author_ride as ride
sys.path.insert(0, str(HERE.parent / "sella_holds_oren"))
import author as mother

oren, wool, sella = ride.oren, ride.wool, mother.sella
V, X, Y, Z = ride.V, ride.X, ride.Y, ride.Z
PHASES = ("rest", "LiftCorner", "TakeCorner", "KeepCovered")
SEAT_HEIGHT = .02956116008
PANEL = wool.panel
smooth = wool.ease


def selvedge(u, t, phase):
    """The near corner doubles back over the hand; the back and far fall stay put."""
    p = wool.pose(PANEL(u, t), "held")
    reach = (1. - smooth(.071, .27, u)) * smooth(.34, .67, t)
    if reach <= 0.:
        return p
    rim = wool.pose(PANEL(0., t), "held")
    s = np.clip((t-.50)/.50, 0., 1.)
    lifting = phase in ("LiftCorner", "TakeCorner")
    x = (.081+.012*s if lifting else -.016-.013*s)
    y = (.417+.024*s if lifting else .390+.004*s)
    z = .082 + .133*s
    # Retain a shallow diagonal trough where the wool turns across the wrist.
    guide = V([x, y+.004*np.sin(18*u+6*s), z])
    return p + reach*(guide-rim)


def add_shawl(fig, phase):
    # Use the borrowed shawl's actual original cut, threads and broken fringe.
    # Its finite-difference normal and each thread follow the very same panel.
    wool.panel = lambda u, t: selvedge(u, t, phase)
    try:
        wool.cloth(fig)
    finally:
        wool.panel = PANEL


def unlean(p):
    # Transform contact marks back into the child rig's seated rest space.
    rest = np.array(p)
    for _ in range(8):
        rest += p-wool.pose(rest, "held")
    return rest + Y*SEAT_HEIGHT


class ChildPad:
    def __init__(self, donor, digit):
        body = donor.parts["SuperHero_Male"]
        pts = body["POSITION"]
        k = digit+"_03_l"
        amount = ((body["JOINTS_0"] == body["skin"].index(k))*body["WEIGHTS_0"]).sum(1)
        candidates = np.flatnonzero(amount > .65)
        axis = oren.unit(donor.pivots[digit+"_04_leaf_l"]-donor.pivots[k])
        d = (pts[candidates]-donor.pivots[k]) @ axis
        candidates = candidates[d >= np.quantile(d,.68)]
        near = np.median(pts[candidates], axis=0)
        near[1] = np.quantile(pts[candidates,1], .16)
        i = candidates[np.argmin(np.linalg.norm(pts[candidates]-near, axis=1))]
        self.p = oren.young(pts[i])
        self.binds = [(body["skin"][int(j)],w) for j,w in zip(body["JOINTS_0"][i],body["WEIGHTS_0"][i]) if w>0]

    def sample(self, pose):
        return sum(w*pose.place(k,self.p) for k,w in self.binds)/sum(w for _,w in self.binds)


def fit_child(pose, donor, phase):
    thumb, index = (ChildPad(donor,d) for d in ("thumb","index"))
    if phase=="KeepCovered":
        centre = V([.119,.329,.184])
    else:
        centre = selvedge(.006,.907,phase)
    goals = [unlean(centre + V([-.0029,.0012,-.0008])),
             unlean(centre + V([.0029,-.0004,.0010]))]
    def apply(v):
        for k in list(pose.r):
            if k.endswith("_l") and not k.startswith(("thigh","calf","foot")):
                pose.r.pop(k); pose.at.pop(k,None)
        wrist = unlean(centre) + V([.046,-.032,-.027]) + .045*v[:3]
        pose.limb("upperarm","lowerarm","hand","l",wrist,[.74,-.67,-.04])
        aim = oren.transfer(X,Y,[-.70,.48,.47],[.58,.80,.06])
        pose.orient("hand_l",oren.turn(Y,v[3])@oren.turn(X,v[4])@aim)
        pose.fingers("l",(.16+v[5],.26+v[6],.34,.43,.49),
                     (-.32+v[7],.075+v[8],.026,-.030,-.055))
        return np.r_[thumb.sample(pose)-goals[0], index.sample(pose)-goals[1]]

    v=np.zeros(9)
    for _ in range(23):
        residual=apply(v)
        if np.linalg.norm(residual)<.00045: break
        deriv=np.column_stack([(apply(v+np.eye(9)[i]*.0005)-residual)/.0005 for i in range(9)])
        step=np.linalg.solve(deriv.T@deriv + np.diag([.000015]*5+[.000004]*4), -deriv.T@residual)
        v=np.clip(v+np.clip(step,-.28,.28),[-2.5]*3+[-.9]*6,[2.5]*3+[.9]*6)
    apply(v)
    return wool.pose(index.sample(pose)-Y*SEAT_HEIGHT,"held")


def apply_held(part):
    p=V(part["p"]).reshape(-1,3)
    n=V(part["n"]).reshape(-1,3)
    part["n"]=ride.direction(p,n,"held").round(6).ravel().tolist()
    part["p"]=wool.pose(p,"held").round(6).ravel().tolist()


def children(donor, pattern, phase):
    pose=ride.WoodRide(donor)
    contact=fit_child(pose,donor,phase)
    body=donor.parts["SuperHero_Male"]
    pts=pose.skin(body,oren.young(body["POSITION"]))
    fig=oren.Figure()
    oren.skin_and_nails(fig,donor,pose,oren.SkinSurface(body,pts),pts)
    oren.clothing(fig,donor,pose,pattern)
    take=("OrenSkin","Nails","GoodShirt","TurnedCuffs","WornLinen","CuffThread")
    fig.surfaces={k:v for k,v in fig.surfaces.items() if k in take}
    ride.wagon.seat_contact(fig,SEAT_HEIGHT)
    for part in fig.surfaces.values():
        apply_held(part)
    add_shawl(fig,phase)
    return {"boy_"+k:v for k,v in fig.surfaces.items()}, contact


def adult(female, peasant, held, phase):
    # Borrow the same seated torso, left hand, and working shoulder frames.
    pose=copy.copy(held)
    pose.at=held.at.copy()
    pose.r=held.r.copy()
    u,t=.009,.775
    centre=selvedge(u,t,phase)
    offset={"rest":V([.143,.051,.039]),"LiftCorner":V([.072,.052,.033]),
            "TakeCorner":V([0.,0.,0.]),"KeepCovered":V([0.,0.,0.])}[phase]
    toward=oren.unit(selvedge(u,t+.009,phase)-selvedge(u,t-.009,phase))
    centre+=offset-mother.OFFSET
    pose.grip(centre-.0038*toward+.0012*Y,centre+.0038*toward-.0008*Y,toward,Y,phase=="KeepCovered")
    fig=sella.Figure()
    sella.body_parts(fig,pose,female,peasant)
    sella.clothes(fig,pose)
    parts={"mother_"+k:v for k,v in fig.surfaces.items() if k in ("hands","sleeves","cuffs")}
    for part in parts.values():
        part["p"]=(V(part["p"]).reshape(-1,3)+mother.OFFSET).round(6).ravel().tolist()
    return parts, pose.soft["index"].locate(pose)+mother.OFFSET


def main():
    donor=oren.Source(oren.SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    pattern=oren.Source(oren.SOURCE/"Male_Peasant.gltf")
    female=sella.Source(sella.SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    peasant=sella.Source(sella.SOURCE/"Female_Peasant.gltf")
    held=mother.Mother(female,"HoldClose",mother.child_cloth())
    data={"parts":{},"targets":{},"marks":{}}
    for phase in PHASES:
        pieces, kid=children(donor,pattern,phase)
        other, woman=adult(female,peasant,held,phase)
        pieces.update(other)
        data["marks"]["oren_"+phase]=kid.round(7).tolist()
        data["marks"]["sella_"+phase]=woman.round(7).tolist()
        if phase=="rest":
            data["parts"]=pieces
        else:
            data["targets"][phase]={k:{f:np.round(V(v[f])-V(data["parts"][k][f]),6).tolist()
                                    for f in ("p","n")} for k,v in pieces.items()}
    with tempfile.TemporaryDirectory(prefix="crow-covered-") as tmp:
        path=Path(tmp)/"hands.json"
        path.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(oren.GAME),
                        "--script",str(HERE/"bake_hands.gd"),"--",str(path)],check=True)
        subprocess.run([sys.executable, str(HERE.parent/"character_resource_blocks"/"finish.py"),
                        str(oren.GAME/"assets/narrative_props/prologue/hands_at_the_shawl.res")], check=True)


if __name__=="__main__":
    main()
