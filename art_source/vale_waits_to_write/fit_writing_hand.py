"""Shape Vale's right hand around the working reed in her C09 archive roll."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT/"art_source/art_recovery_v2/tools"))
sys.path.insert(0, str(ROOT/"art_source/tor_weighs_the_wire"))
import living_world_gltf_transport as gl
from fit_pinch import unit, turn

CENTER = np.array([-.7330,1.3865,-.013])
AXIS = unit(np.array([.59,.73,-.35]))  # From the writing nib towards the butt.
RADIAL = unit(np.cross(AXIS,[1.,0.,0.]))
SIDE = np.cross(AXIS,RADIAL)


def fit():
    _,doc,raw = gl._read(GAME/"assets_external/design_pack_v1/humans/C09_Record_Keeper_Vale.glb")
    body = next(n for n in doc["nodes"] if n.get("name")=="C09_MotionFittedAssembly")
    skin = doc["skins"][body["skin"]]
    names = [doc["nodes"][i]["name"] for i in skin["joints"]]
    acc = doc["accessors"][skin["inverseBindMatrices"]]
    view = doc["bufferViews"][acc["bufferView"]]
    offset = acc.get("byteOffset",0)+view.get("byteOffset",0)
    inv = np.frombuffer(raw,"<f4",count=acc["count"]*16,offset=offset)
    rest = np.linalg.inv(inv.reshape(-1,4,4).transpose(0,2,1))
    fields = {key:[] for key in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0")}
    for part in doc["meshes"][body["mesh"]]["primitives"]:
        if "MI_Peasant" not in doc["materials"][part["material"]]["name"]:continue
        for key in fields:
            fields[key].extend(gl._accessor(doc,raw,part["attributes"][key]))
    vertices,normals,slots,weights = [np.asarray(values) for values in fields.values()]
    rotations = {}
    contacts = {}
    for digit,angle,along in [("thumb",-1.10,.0),("index",1.24,.003),("middle",3.06,-.003)]:
        chain = [names.index(f"{digit}_0{j}_r") for j in (1,2,3)]
        end = names.index(digit+"_04_leaf_r")
        points = rest[chain,:3,3]
        length = unit(rest[end,:3,3]-points[-1])
        covered = np.sum(np.where(np.isin(slots,[chain[-1],end]),weights,0),axis=1)>.999
        candidates = np.flatnonzero(covered)
        projecting = (vertices[candidates]-points[-1])@length
        candidates = candidates[projecting>=np.quantile(projecting,.25)]
        inside = unit(np.array([-.65,.11,-.75]) if digit=="thumb" else np.array([-.22,-1.,.14]))
        row = candidates[np.argmax(normals[candidates]@inside + .11*(vertices[candidates]-points[-1])@length/.025)]
        pad = vertices[row]
        pulp = normals[row]
        radial = RADIAL*np.cos(angle)+SIDE*np.sin(angle)
        target = CENTER + AXIS*along + radial*.00385
        seed = np.array([[0,0,-.02],[0,0,-.05],[0,0,-.02]]) if digit=="thumb" else np.array([[0,0,.48],[0,0,.80],[0,0,.46]])
        def endpoint(x):
            basis=np.eye(3)
            pos=points[0].copy()
            for j,rv in enumerate(x.reshape(3,3)):
                if j: pos+=basis@(points[j]-points[j-1])
                basis=basis@turn(rv)
            return pos+basis@(pad-points[-1]),basis@pulp
        def residual(x):
            pos,n=endpoint(x)
            return np.r_[pos-target,.007*(n+radial),.0006*(x-seed.ravel())]
        x=seed.ravel().copy()
        for _ in range(190):
            error=residual(x)
            jac=np.column_stack([(residual(x+h)-error)*1.e4 for h in np.eye(9)*.0001])
            step=np.linalg.solve(jac.T@jac+np.eye(9)*1.e-7,-jac.T@error)
            x+=step*min(1.,.18/max(np.linalg.norm(step),1.e-8))
            if np.linalg.norm(step)<1.e-8:break
        actual,_=endpoint(x)
        if np.linalg.norm(actual-target)>.0015:
            raise ValueError(f"C09 {digit} cannot reach the working reed at {target}: {actual}")
        contacts[digit]=actual.tolist()
        for joint,rv in zip(chain,x.reshape(3,3)):
            axes=rest[joint,:3,:3]
            axes=axes/np.linalg.norm(axes,axis=0)
            rotations[names[joint]]=(axes.T@rv).tolist()
    return dict(center=CENTER.tolist(),axis=AXIS.tolist(),turns=rotations,contacts=contacts)


if __name__=="__main__":
    with tempfile.TemporaryDirectory(prefix="vales-pen-hand-") as tmp:
        src=Path(tmp)/"grip.json"
        src.write_text(json.dumps(fit()))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_held_reed.gd"),"--",str(src)],check=True)
