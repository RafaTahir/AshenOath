"""Fit the raised right thumb and index on Nera's intact account sleeve.

The packet's back is at z=-.0095 and its folded flap at z=.0135.
Export source-contour pad locations and rest-relative phalanx rotations; the
same native C12 skin and live right hand carry that original packet in Godot.
"""
from pathlib import Path
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/tor_weighs_the_wire"))
from fit_pinch import gl, turn, unit

def fit():
    _, doc, buf = gl._read(GAME / "assets_external/design_pack_v1/humans/C12_Nera.glb")
    sk = doc["skins"][0]
    names = [doc["nodes"][i]["name"] for i in sk["joints"]]
    a = doc["accessors"][sk["inverseBindMatrices"]]
    bv = doc["bufferViews"][a["bufferView"]]
    bind = np.frombuffer(buf,"<f4",count=16*a["count"],offset=bv.get("byteOffset",0)+a.get("byteOffset",0))
    rest = np.linalg.inv(bind.reshape(-1,4,4).transpose(0,2,1))
    native = next(p for m in doc["meshes"] for p in m["primitives"]
                  if doc["materials"][p["material"]]["name"] == "Nera_MI_Peasant")
    points, normals, joints, weights = (np.asarray(gl._accessor(doc,buf,native["attributes"][k]))
                                       for k in ["POSITION","NORMAL","JOINTS_0","WEIGHTS_0"])
    centre = np.array([-.733,1.382,-.005])
    outside = unit(np.array([.78,-.38,.49]))
    result, pulp, contact = {}, {}, []
    for digit, side, direction, seed in [
        ("thumb",1,[-.70,.10,-.68], [[0.,.12,-.18],[0.,.08,-.20],[0.,.08,-.09]]),
        ("index",-1,[-.20,-1.,.13], [[0.,0.,.50],[0.,0.,.8],[0.,0.,.53]])
    ]:
        chain = [names.index(f"{digit}_0{i}_r") for i in (1,2,3)]
        pivots = rest[chain,:3,3]
        direction_of_tip = unit(rest[names.index(f"{digit}_04_leaf_r"),:3,3] - pivots[-1])
        skin = np.flatnonzero((weights*(joints==chain[-1])).sum(1) > .99999)
        length = (points[skin]-pivots[-1])@direction_of_tip
        skin = skin[length >= np.quantile(length,.45)]
        vertex = skin[np.argmax(normals[skin]@unit(np.array(direction))
                         + .17*((points[skin]-pivots[-1])@direction_of_tip)/.022)]
        pad, outward = points[vertex], normals[vertex]
        target = centre+side*.0115*outside
        regular = np.array(seed)
        def posed(x):
            rotation = np.eye(3)
            pivot = pivots[0].copy()
            for i, omega in enumerate(x.reshape(3,3)):
                if i: pivot += rotation@(pivots[i]-pivots[i-1])
                rotation = rotation@turn(omega)
            return pivot+rotation@(pad-pivots[-1]), rotation@outward
        def cost(x):
            point, normal = posed(x)
            return np.r_[point-target,.0054*(normal+side*outside),
                         .00052*(x-regular.ravel())]
        # The index bends more through its middle joint; abduction belongs
        # mainly at the knuckle. The thumb can oppose from the basal joint.
        low = np.ravel([[-.72,-1.20,-.43],[-.50,-.57,-.16],[-.64,-.70,-.25]]) if digit=="index" else np.ravel([[-1.0,-1.20,-1.4],[-.64,-.78,-1.1],[-.80,-.82,-1.1]])
        high = np.ravel([[.79,.72,1.48],[.36,.61,1.73],[.60,.74,1.50]]) if digit=="index" else np.ravel([[1.20,1.25,.99],[.9,.92,1.22],[.80,.85,1.04]])
        x=regular.ravel().copy()
        for _ in range(180):
            error=cost(x)
            jac=np.column_stack([(cost(x+v*.00005)-error)/.00005 for v in np.eye(9)])
            grad=jac.T@error
            free=~(((x<=low+1.e-7)&(grad>0))|((x>=high-1.e-7)&(grad<0)))
            if not np.any(free): break
            active=jac[:,free]
            step=np.zeros(9)
            step[free]=np.linalg.solve(active.T@active+np.eye(np.sum(free))*5.e-8,-active.T@error)
            step*=min(1.,.18/max(1.e-9,np.linalg.norm(step)))
            for fraction in (1.,.5,.25,.125,.0625):
                trial=np.clip(x+fraction*step,low,high)
                if np.linalg.norm(cost(trial))<np.linalg.norm(error):
                    x=trial
                    break
            else: break
        final, normal = posed(x)
        if np.linalg.norm(final-target)>.0017 or normal@(-side*outside)<.81:
            raise ValueError(f"{digit} cannot support folded cloth: {final}, alignment {normal@(-side*outside):.3f}")
        contact.append(final)
        for joint, omega in zip(chain,x.reshape(3,3)):
            axes=rest[joint,:3,:3]; axes=axes/np.linalg.norm(axes,axis=0)
            result[names[joint]]=axes.T@omega
        pulp[names[chain[-1]]]=pad
    centre = (contact[0]+contact[1])*.5
    outside = unit(contact[0]-contact[1])
    wrist = rest[names.index("hand_r"),:3,3]
    up = unit((wrist-centre)-outside*np.dot(wrist-centre,outside))
    # The wrist sits above and a little to the right of the corner.
    up = turn(-outside*.30)@up
    def vector(x):
        return "Vector3("+", ".join(f"{z:.8f}" for z in x)+")"
    with (GAME/"scripts/views/novel/neras_closed_sleeve_fit.gd").open("w") as f:
        f.write("extends RefCounted\n\n## Native C12 fit, exported by art_source/neras_closed_sleeve/fit_fingers.py.\n")
        for name,value in [("CENTRE",centre),("OUT",outside),("UP",up)]:
            f.write(f"const {name} := {vector(value)}\n")
        for name,table in [("TURNS",result),("PADS",pulp)]:
            f.write(f"const {name} := {{\n")
            for key,value in table.items(): f.write(f'\t&"{key}": {vector(value)},\n')
            f.write("}\n")
    print("Fitted C12 pads %.2f mm apart against the sleeve’s existing 23 mm folded corner." %
          (1000*np.linalg.norm(contact[0]-contact[1])))

if __name__=="__main__":
    fit()
