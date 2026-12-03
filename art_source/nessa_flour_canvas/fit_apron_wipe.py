"""Locate Nessa's palm and the short handprint on the actual skinned apron."""
from pathlib import Path
import math
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl


def vec(v):
    return "Vector3(" + ", ".join(f"{x:.7f}" for x in v) + ")"


def main():
    _, doc, binary = gl._read(GAME / "assets_external/design_pack_v1/humans/C11_Nessa.glb")
    node = next(n for n in doc["nodes"] if n.get("name") == "C11_MotionFittedAssembly")
    skin = doc["skins"][node["skin"]]
    names = [doc["nodes"][j]["name"] for j in skin["joints"]]
    inverse = doc["accessors"][skin["inverseBindMatrices"]]
    view = doc["bufferViews"][inverse["bufferView"]]
    bind = np.ndarray((inverse["count"], 16), "<f4", binary,
                      view.get("byteOffset", 0) + inverse.get("byteOffset", 0),
                      (view.get("byteStride", 64), 4)).reshape(-1, 4, 4).transpose(0, 2, 1)
    aprons = []
    palms = []
    for part in doc["meshes"][node["mesh"]]["primitives"]:
        def read(k):
            return np.asarray(gl._accessor(doc, binary, part["attributes"][k]))
        material = doc["materials"][part["material"]]["name"]
        p, n, j, w = [read(k) for k in ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0")]
        if material == "Nessa_C11_AuthoredClothesAtlas":
            indices = np.asarray(gl._accessor(doc, binary, part["indices"])).reshape(-1, 3).astype(int)
            aprons.append((read("TEXCOORD_0")[indices], p[indices], n[indices], j[indices], w[indices]))
        if material == "Nessa_MI_Peasant":
            weights = np.sum(w * (j == names.index("hand_l")), axis=1)
            keep = (weights > .97) & (n[:, 1] < -.79) & (p[:,0] > .652) & (p[:,0] < .72)
            for i in np.flatnonzero(keep):
                palms.append((np.linalg.norm(p[i]-[.684,1.406,-.060]), p[i], n[i]))
    _, palm, normal = min(palms, key=lambda row:row[0])
    wrist = bind[names.index("hand_l")]
    out = ["extends RefCounted", "## Generated from C11 skin and the two-dimensional flour pattern by fit_apron_wipe.py.",
           "const PALM := "+vec(wrist[:3,:3] @ palm + wrist[:3,3]),
           "const PALM_OUT := "+vec(np.linalg.inv(wrist[:3,:3]).T @ normal)]
    uvs, pos, normals, joints, weights = [np.concatenate(c) for c in zip(*aprons)]
    for key, distance in (("HEEL", -.012), ("FINGERS", .118)):
        # Invert the short painted hand's size and angle in paint_flour_canvas.gd.
        v = (.319 + .72*distance*math.cos(.50))/1.09
        blend = min(1.,v/.42); span = .270+.140*blend*blend*(3.-2.*blend)
        u = .5 + (.109+.72*distance*math.sin(.50))/span
        at = np.array([.255+.240*u,.510+.480*v])
        a = uvs[:,1]-uvs[:,0]; b = uvs[:,2]-uvs[:,0]; d = at-uvs[:,0]
        def cross(x,y): return x[...,0]*y[...,1]-x[...,1]*y[...,0]
        area = cross(a,b)
        good = abs(area)>1e-12
        s = cross(d,b)/np.where(good,area,1); t = cross(a,d)/np.where(good,area,1)
        bary = np.column_stack((1.-s-t,s,t))
        hits = np.flatnonzero(good & (bary.min(axis=1)>-1e-7) & (normals[:,:,2].mean(axis=1)>.5))
        f = max(hits, key=lambda k: pos[k,:,2]@bary[k])
        parts = {}
        for i, alpha in enumerate(bary[f]):
            for joint, weight in zip(joints[f,i].astype(int), weights[f,i]):
                amount = float(weight*alpha)
                if amount < 1e-7: continue
                m = bind[joint]; pt = m[:3,:3]@pos[f,i]+m[:3,3]
                n = np.linalg.inv(m[:3,:3]).T@normals[f,i]
                parts[joint] = parts.get(joint, np.zeros(7)) + amount*np.r_[pt,n,1.]
        out.append("const "+key+" := [")
        for joint,vectors in parts.items():
            p,n,w=vectors[:3],vectors[3:6],vectors[-1]
            out.append(f'\t[&"{names[joint]}", {vec(p/w)}, {vec(n/w)}, {w:.8f}],')
        out.append("]")
    (GAME / "scripts/models/nessa_apron_wipe_contacts.gd").write_text("\n".join(out)+"\n")


if __name__ == "__main__":
    main()
