"""Fit the played ranger's two bare fingertips to the upper side of Bram's neck.

Run with the art Python from the project launcher. The fit uses the original
Villager UVs and triangles as correspondences with his native roadside pose.
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/kael_wire_grip"))
from fit_pinch import Ranger, Finger, gltf, unit

SOURCE = GAME / "assets_external/design_pack_v1/humans/P01_Kael.glb"


def fit_fingers(hand):
    # Index and middle fingers stay long. The small fingers turn back into
    # the glove. These use P01's own weighted phalanges and exposed pads.
    rolls = {"index": [0,.19,.18,.08], "middle": [-.028,.22,.23,.10],
             "ring": [.04,.64,.91,.51], "pinky": [.09,.77,1.03,.65],
             "thumb": [-.11,.20,-.31,-.17,.12,-.11,.14]}
    rotations = np.repeat(np.eye(3)[None],len(hand.names),axis=0)
    offsets = np.zeros((len(hand.names),3))
    pads, normals = [], []
    for name, angles in rolls.items():
        finger = Finger(hand,name)
        sequence = finger.rolls(angles)
        face, outward = finger.posed(angles)
        if name in ("index","middle"):
            pads.append(face[finger.pad])
            normals.append(outward)
        rot, origin = np.eye(3), finger.bones[0]
        for i, joint in enumerate(finger.names):
            if i:
                origin = origin + rot @ (finger.bones[i]-finger.bones[i-1])
            if i < 3:
                rot = rot @ sequence[i]
            bone = hand.names.index(joint)
            rotations[bone] = rot
            offsets[bone] = origin - rot @ finger.bones[i]
    return np.array(pads),unit(np.sum(normals,axis=0)),rotations,offsets


def orthogonal(edge, normal):
    u = unit(edge)
    v = unit(normal - u * (normal@u))
    return np.column_stack([u,v,np.cross(u,v)])


def neck_samples(patch):
    rest, posed, normals, rgb = patch.transpose(2,0,1,3)
    a,b,c = rest.transpose(1,0,2)
    e,f = b-a,c-a
    samples = []
    for side in (-1,1):
        for angle in np.linspace(.56,1.38,17)*side:
            direction = np.array([np.sin(angle),0,np.cos(angle)])
            h = np.cross(direction,f)
            det = np.einsum("ij,ij->i",e,h)
            inv = np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1.e-10)
            for y in np.linspace(1.537,1.585,21):
                s = np.array([0,y,-.027])-a
                u = np.einsum("ij,ij->i",s,h)*inv
                q = np.cross(s,e)
                v = (q@direction)*inv
                t = np.einsum("ij,ij->i",f,q)*inv
                matches = np.flatnonzero((u>=0)&(v>=0)&(u+v<=1)&(t>.020)&(t<.12))
                if not len(matches):
                    continue
                i = matches[np.argmax(t[matches])]
                bary = np.array([1-u[i]-v[i],u[i],v[i]])
                point, n, colour = bary@posed[i],unit(bary@normals[i]),bary@rgb[i]
                # Exclude collar cloth and the side against the soil.
                if colour[0]<colour[1]*1.08 or colour[0]<.27 or point[1]<.081 or n[1]<-.35:
                    continue
                samples.append((point,n,y,side))
    if not samples:
        raise ValueError("No exposed neck on the upper side of Bram's original atlas")
    return samples


def fit_to_neck(patch, pads, pad_normal, wrist, probe):
    samples = neck_samples(patch)
    points = np.array([s[0] for s in samples])
    normals = np.array([s[1] for s in samples])
    heights = np.array([s[2] for s in samples])
    sides = np.array([s[3] for s in samples])
    separation = np.linalg.norm(pads[1]-pads[0])
    source_frame = orthogonal(pads[1]-pads[0],pad_normal)
    # Sample the actual neighbouring head, beard line, neck and shoulders.
    # Reject poses where the folded fingers or glove would enter the body.
    posed = patch[:,:,1]
    centres = posed.mean(1)
    body_normals = patch[:,:,2].mean(1)
    best = None
    for i,(index,n,y,side) in enumerate(samples):
        dist = np.linalg.norm(points-index,axis=1)
        candidates = np.flatnonzero((abs(dist-separation)<.0025)&(sides==side)&
                                    (normals@n>.71)&(abs(heights-y)>.008))
        for j in candidates:
            out = unit(normals[j]+n)
            rotation = orthogonal(points[j]-index,-out) @ source_frame.T
            center = (index+points[j])/2
            origin = center - rotation@pads.mean(0)
            wrist_at = rotation@wrist+origin
            # The wrist should approach from clear air, above the collar,
            # rather than bringing the hand up through Bram's shoulder.
            if wrist_at[1] < center[1]+.012 or (wrist_at-center)@out < .006:
                continue
            roll_score = (abs(dist[j]-separation)*2 + abs(y-1.569)*.13 +
                          max(0.,.35-out[1])*.014 + abs(heights[j]-y)*.025)
            if best is not None and roll_score >= best[0]:
                continue
            near = np.linalg.norm(centres-center,axis=1)<.34
            shell, shell_n = centres[near],body_normals[near]
            pp = probe@rotation.T + origin
            delta = pp[:,None,:]-shell[None,:,:]
            nearest = np.argmin(np.einsum("ijk,ijk->ij",delta,delta),axis=1)
            depth = np.sum((pp-shell[nearest])*shell_n[nearest],axis=1)
            penalty = np.maximum(-.002-depth,0.)
            score = roll_score + penalty.max()*2 + penalty.mean()*5
            if best is None or score<best[0]:
                best = score,rotation,origin,center,out,wrist_at
    if best is None:
        raise ValueError("The two fingertips could not reach the same exposed side of Bram's neck")
    return best[1:]


def author(work, patch):
    hand = Ranger()
    pads,normal,rot,off = fit_fingers(hand)
    _,doc,raw = gltf._read(SOURCE)
    wrist = hand.rest[hand.names.index("hand_r"),:3,3]
    parts = []
    probe = []
    for part in doc["meshes"][0]["primitives"]:
        material = doc["materials"][part["material"]]
        def read(k):
            return np.asarray(gltf._accessor(doc,raw,part["attributes"][k]))
        p,n,j,w,uv = [read(k) for k in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0","TEXCOORD_0")]
        tris = np.asarray(gltf._accessor(doc,raw,part["indices"])).reshape(-1,3)
        allowed = np.array([name.endswith("_r") and any(key in name for key in
                    ("lowerarm","hand","thumb","index","middle","ring","pinky")) for name in hand.names])
        weight = (allowed[j]*w).sum(1)/np.maximum(w.sum(1),1e-9)
        tris = tris[(weight[tris].min(1)>.91)&(p[tris,0].max(1)<-.43)]
        if not len(tris):
            continue
        chosen,ind = np.unique(tris,return_inverse=True)
        p,n,j,w,uv = (arr[chosen] for arr in (p,n,j,w,uv))
        w = w / w.sum(1)[:,None]
        pos = np.sum((np.einsum("nkij,nj->nki",rot[j],p)+off[j])*w[:,:,None],axis=1)
        nor = np.sum(np.einsum("nkij,nj->nki",rot[j],n)*w[:,:,None],axis=1)
        nor /= np.maximum(np.linalg.norm(nor,axis=1)[:,None],1e-9)
        probe.extend(pos[::max(1,len(pos)//32)])
        tex_desc = material["pbrMetallicRoughness"]
        image_id=doc["textures"][tex_desc["baseColorTexture"]["index"]]["source"]
        with Image.open(SOURCE.parent / doc["images"][image_id]["uri"]) as image:
            wh = np.array(image.size)
            xy = uv*wh
            lo, hi = np.maximum(0,np.floor(xy.min(0))-2), np.minimum(wh,np.ceil(xy.max(0))+2)
            tile = image.crop((*lo.astype(int),*hi.astype(int))).convert("RGB")
            tile.thumbnail((512,512),Image.Resampling.LANCZOS)
            name = f"material_{len(parts)}.png"
            tile.save(work/name)
            crop_uv = (xy-lo)/(hi-lo)
        parts.append(dict(material=material["name"],image=name,roughness=tex_desc.get("roughnessFactor",.84),
                          p=pos,n=nor,uv=crop_uv.round(7).tolist(),i=ind.reshape(-1,3)[:,::-1].ravel().tolist()))
    rotation,origin,center,out,wrist_at = fit_to_neck(patch,pads,normal,wrist,np.array(probe))
    for part in parts:
        part["p"]=(part["p"]@rotation.T+origin).round(7).tolist()
        part["n"]=(part["n"]@rotation.T).round(7).tolist()
    along = unit(wrist_at-center)
    side = unit(np.cross(out,along))
    if side[1]<0: side=-side
    # Look across the knuckles toward his jaw, with enough height to see
    # both fingertip contacts without looking down the sleeve.
    lens = unit(out*.75+side*.55-along*.19+np.array([0,.34,0]))
    data = dict(parts=parts,neck=center.tolist(),outward=out.tolist(),wrist=wrist_at.tolist(),
                lens=lens.tolist(),retreat=(out*.060+along*.079+np.array([0,.035,0])).tolist())
    (work/"posed.json").write_text(json.dumps(data))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="bram-neck-") as folder:
        work=Path(folder)
        godot=["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
               "--script",str(HERE/"bake_hand.gd"),"--"]
        subprocess.run(godot+["neck",str(work/"neck.json")],check=True)
        author(work,np.array(json.loads((work/"neck.json").read_text())))
        subprocess.run(godot+["hand",folder],check=True)
