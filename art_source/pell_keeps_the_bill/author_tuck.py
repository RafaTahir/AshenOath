"""Small arm poses for the original Pell, on her actual two stacked cushions."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/greyfen_pell"))
from author_pell import (BedsidePose, ChildRig, Figure, SCALE, SIDE, SOURCE, Source,
                         UP, V, anatomy, furnishings, transfer, turn, unit)

OUT = ROOT / "outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props/greyfen/pell_under_pillow.res"
NAMES = ("AtTheEdge", "SlidUnder", "LetGo")


def cushion_surfaces():
    f = Figure()
    furnishings(f)
    row = f.surfaces["Pillow"]
    points = V(row["p"]).reshape(-1, 3)
    triangles = V(row["i"]).reshape(-1, 3)
    # The original baker places the lower back pillow first, the near prop
    # pillow second. They have the same woven topology.
    return np.array_split(points[triangles], 2)


def heights(triangles, x, z):
    a, b, c = triangles.transpose(1, 0, 2)
    ba, ca = b - a, c - a
    dx, dz = x - a[:, 0], z - a[:, 2]
    det = ba[:, 0]*ca[:, 2] - ca[:, 0]*ba[:, 2]
    inv = np.divide(1., det, out=np.zeros_like(det), where=abs(det)>1.e-12)
    u = (dx*ca[:, 2] - dz*ca[:, 0])*inv
    v = (dz*ba[:, 0] - dx*ba[:, 2])*inv
    hit = (inv != 0) & (u >= 0) & (v >= 0) & (u+v <= 1)
    return (a[:, 1] + u*ba[:, 1] + v*ca[:, 1])[hit]


def paper_poses():
    bottom, top = cushion_surfaces()
    # Slide in laterally along the lower ticking, under the near pillow.
    # Its actual side is sampled at the contact Z instead of treating
    # either soft cushion as a box. Leave its front corner out to lift.
    z = -.384
    edge = max(x for x in np.arange(.13,.225,.0005) if len(heights(top,x,z)))
    shelf = lambda x,z_: max(heights(bottom,x,z_))
    y = shelf(edge,z) + .0022
    dz = (shelf(edge,z+.012)-shelf(edge,z-.012))/.024
    across = unit([-.975,-.020,-.20])
    page_up = unit([-.20,dz, .975])
    face = unit(np.cross(across,page_up))
    basis = np.column_stack((across,unit(np.cross(face,across)),face))
    tucked = V([edge-.079, y, z])
    edge_pos = tucked + V([.100,.026,.030])
    return basis, edge_pos, tucked


class Tuck(BedsidePose):
    def __init__(self, donor, rig, basis, paper, release=False):
        super().__init__(donor, rig, False)
        # Re-solve her existing arm joints from their original proximal
        # origins. Her torso, right arm, head, and other clothing stay put.
        for bone in list(self.at):
            if bone.endswith("_l"):
                self.at.pop(bone, None)
                self.r.pop(bone, None)
        self.sheet_basis, self.sheet = basis, paper.copy()
        grip = self.sheet + basis @ V([-.088,.022,0])
        if release: grip += V([.045,.055,.034])
        palm = transfer(SIDE, UP, [-.66,-.63,-.38], [.27,.31,-.91])
        grasp = .5*(self.pads["index"]+self.pads["thumb"])
        wrist = grip-SCALE*palm@(grasp-self.p["hand_l"])
        # Bring the shorter opposing thumb down onto the visible paper face;
        # the more mobile index curls beneath the blank margin.
        wrist += V([-.009,-.018,-.003])
        self.limb("upperarm","lowerarm","hand","l",wrist,[.90,-.39,.20])
        self.orient("hand_l",palm)
        for name,edge in (("thumb",[-.088,.016,.0021]), ("index",[-.086,.026,-.0018]),
                          ("middle",[-.091,.020,-.0045]), ("ring",[-.100,.011,-.007]),
                          ("pinky",[-.109,.001,-.013])):
            joints=[name+"_0"+str(i)+"_l" for i in (1,2,3)]
            for j,bone in enumerate(joints):
                self.orient(bone,self.rotation(self.base.parent[bone])@turn([0,0,1],-.18-.05*j))
            offset = V(edge)-V([-.088,.022,0])
            if release: offset[2] += (.011 if name=="thumb" else -.006)
            self.fit_pad(joints,self.pads[name],grip+basis@offset)


def main():
    source=Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    rig=ChildRig(source)
    basis, initial, tucked=paper_poses()
    base=Figure()
    rest=BedsidePose(source,rig,False)
    anatomy(base,rest,source)
    states=[Tuck(source,rig,basis,p,release) for p,release in
            [(initial,False),(tucked,False),(tucked,True)]]
    moves=[]
    for pose in states:
        frame=Figure()
        anatomy(frame,pose,source)
        moves.append(frame)
    # Only vertices changed on this one arm travel. Displacements are kept
    # to a tenth of a millimeter and normals to 1/127, against the original
    # pallet's indexed skin and garment cuts.
    patches={}
    for name in ("Skin","Shift","LinenFacing"):
        p=V(base.surfaces[name]["p"]).reshape(-1,3)
        n=V(base.surfaces[name]["n"]).reshape(-1,3)
        pos=np.stack([np.rint((V(f.surfaces[name]["p"]).reshape(-1,3)-p)*10000).astype(int) for f in moves])
        normal=np.stack([np.rint((V(f.surfaces[name]["n"]).reshape(-1,3)-n)*127).astype(int) for f in moves])
        ids=np.flatnonzero(np.any(pos!=0,axis=(0,2)) | np.any(normal!=0,axis=(0,2)))
        patches[name]={"vertices":len(p),"indices":ids.tolist(),
                       "positions":pos[:,ids].reshape(-1).tolist(),
                       "normals":normal[:,ids].reshape(-1).tolist()}
    info={"patches":patches,"basis":basis.T.tolist(),"edge":initial.tolist(),
          "tucked":tucked.tolist(),"poses":NAMES,"neck":rest.origin("neck_01").tolist()}
    for name,pose in zip(NAMES,states):
        index=pose.place("index_03_l",pose.pads["index"])
        thumb=pose.place("thumb_03_l",pose.pads["thumb"])
        print(name,"index",index.round(4),"thumb",thumb.round(4),
              "page margin", (pose.sheet+basis@V([-.088,.022,0.])).round(4), flush=True)
    with tempfile.TemporaryDirectory(prefix="pell-under-pillow-") as folder:
        tmp=Path(folder)
        (tmp/"project.godot").write_text("config_version=5\n")
        (tmp/"tuck.json").write_text(json.dumps(info,separators=(",",":")))
        subprocess.run(["godot","--headless","--path",str(tmp),"--script",
                        str(HERE/"bake_tuck.gd"),"--",str(OUT)],check=True)


if __name__=="__main__":
    main()
