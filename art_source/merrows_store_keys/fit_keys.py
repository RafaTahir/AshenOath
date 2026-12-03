"""Fit Merrow's original three store keys and his own left finger pads.

The C10 atlas joins keys, buckles and cloth on one draw. Pick the original
connected metal islands in bind space and retain their geometry, bone and UV.
The slight added wards belong to the existing outer key. Run in Mint art Python.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
sys.path.insert(0,str(ROOT/"art_source/tor_weighs_the_wire"))
import living_world_gltf_transport as gl
from fit_pinch import turn, unit


def parts(doc, binary, prim):
    def attr(n):
        return np.array(gl._accessor(doc,binary,prim["attributes"][n]))
    p = attr("POSITION")
    tri = np.array(gl._accessor(doc,binary,prim["indices"])).reshape(-1,3)
    verts, ids = np.unique(p.round(5),axis=0,return_inverse=True)
    parent = list(range(len(verts)))
    def root(i):
        while i != parent[i]:
            parent[i] = i = parent[parent[i]]
        return i
    for a,b,c in ids[tri]:
        parent[root(a)] = parent[root(b)] = root(c)
    island = np.array([root(i) for i in ids])
    for key in np.unique(island):
        rows = tri[island[tri[:,0]]==key]
        used,indices = np.unique(rows,return_inverse=True)
        yield p[used],attr("NORMAL")[used],indices.reshape(-1,3),attr("TEXCOORD_0")[used],attr("JOINTS_0")[used],attr("WEIGHTS_0")[used]


def dress(doc,binary,pr,names):
    all_verts=[]; normals=[]; colors=[]; indices=[]
    ring=None
    for p,n,tri,uv,j,w in parts(doc,binary,pr):
        lo,hi=p.min(0),p.max(0)
        center=(lo+hi)*.5
        if not (.20<center[0]<.29 and .89<center[1]<1.04 and .19<center[2]<.22):
            continue
        if np.any(np.sum(w*(j==names.index("pelvis")),axis=1)<.999):
            raise ValueError("Store key is no longer bound rigidly to the pelvis")
        is_ring=center[1]>1.
        if is_ring:
            wanted=center+np.array([.012,.019,.005])
            choice=int(np.argmin(np.linalg.norm(p-wanted,axis=1)))
            ring=p[choice]+n[choice]*.00036
        # Blackened iron with a thin uneven edge rubbed to pewter. The broad
        # planes stay dull; constant wear polishes the underside of the loop.
        front=np.clip(n[:,2],0,1)
        corners=np.clip(1.-abs(n[:,2]),0,1)
        broad=np.sin(p[:,1]*155+p[:,0]*184)*np.sin(p[:,0]*322-p[:,2]*152)
        shine=.17*corners+.08*front+.04*broad
        if is_ring:
            shine+=.39*np.exp(-((p[:,1]-(lo[1]+.005))/.012)**2)*np.maximum(0.,n[:,2])
        else:
            shine+=.29*np.exp(-((p[:,0]-.265)/.019)**2-((p[:,1]-.921)/.009)**2)*front
        rgb=np.array([.068,.074,.072])+shine[:,None]*np.array([.47,.46,.398])
        markers=np.array([(np.sin(x*2600+y*1070)>.92) for x,y,z in p])
        rgb[markers]*=.87
        # Each high-contact face lies directly on its original closed metal
        # island. Leave ~0.35 mm for rolling edges and slight oxide texture.
        start=len(all_verts)
        all_verts.extend(p+n*.00036);normals.extend(n);colors.extend(rgb)
        indices.extend(tri+start)
        if .248<center[0] and center[1]<.93:
            bit=(p,n,tri)
    if ring is None:raise ValueError("Native C10 store ring missing")
    p,n,t=bit
    # Front is an original bit face. Choose a point several millimetres in
    # from one edge so a short rub can actually stay on the same flat metal.
    def seat(x,y):
        candidates=[]
        for face in t:
            a,b,c=p[face];ab=b[:2]-a[:2];ac=c[:2]-a[:2];mat=np.column_stack((ab,ac))
            if abs(np.linalg.det(mat))<1e-10:continue
            u,v=np.linalg.solve(mat,[x-a[0],y-a[1]])
            if min(1.-u-v,u,v)<-1.e-6:continue
            w=np.array([1-u-v,u,v])
            pos=w@p[face];out=unit(w@n[face])
            candidates.append((pos[2],pos+out*.00036,out))
        if len(candidates)<2:raise ValueError("Both sides of the actual bit are required.")
        candidates.sort(key=lambda row:row[0])
        return candidates[0],candidates[-1]
    lo,hi=seat(.2599,.9155)
    _,end=seat(.2643,.9180)
    outer=hi[1]
    # Two small, differently cut wards extend from the original bit's forge
    # edge. They do not cross the path between the opposing finger pads.
    edge_x = .2695
    for rise,width,depth in ((.9190,.0035,.0037),(.9140,.0024,.0028)):
        mid=np.array([edge_x,rise,.1983])
        hull=np.array([[-.0020,-.0014,-.0016],[width,-.0010,-.0016],
                       [width+.0004,.00065,-.0016],[-.0018,.00155,-.0016],
                       [-.0020,-.0014,depth],[width,-.0010,depth*.88],
                       [width+.0004,.00065,depth*.88],[-.0018,.00155,depth]])
        hull[:,0]+=.40*(rise-.919)
        for face in ((0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)):
            points=hull[list(face)]+mid
            normal=unit(np.cross(points[1]-points[0],points[2]-points[0]))
            start=len(all_verts);all_verts.extend(points);normals.extend([normal]*4)
            colors.extend([[.19,.20,.18] if normal[2]>.5 else [.115,.12,.113]]*4)
            indices.extend([[start,start+1,start+2],[start,start+2,start+3]])
    return dict(p=np.round(all_verts,7).tolist(),n=np.round(normals,6).tolist(),colors=np.round(colors,5).tolist(),
                tri=np.array(indices).tolist(),ring=ring.tolist(),edge=outer.tolist(),edge_end=end[1].tolist(),
                normal=hi[2].tolist(),support=lo[1].tolist(),support_normal=lo[2].tolist())


def fit_hand(doc,binary,pr,names,rest,metal):
    def attr(s):return np.asarray(gl._accessor(doc,binary,pr["attributes"][s]))
    p,n,j,w=attr("POSITION"),attr("NORMAL"),attr("JOINTS_0"),attr("WEIGHTS_0")
    # The canonical shank hangs vertically. In the fitted hand thumb faces
    # backwards onto the bit, index supports its rear, and wrist stays outside.
    basis_z=unit(np.array([-.66,-.54,.50]))
    run=unit(np.array([-.46,-.18,-.83])-basis_z*(np.array([-.46,-.18,-.83])@basis_z))
    binding=np.column_stack((unit(np.cross(run,basis_z)),run,basis_z))
    forward=unit(np.array(metal["normal"]))
    sideways=unit(np.cross([0,1,0],forward))
    up=unit(np.cross(forward,sideways))
    poseframe=np.column_stack((sideways,up,forward))
    wrist_to_key=poseframe@binding.T
    center=np.array([.798,1.3905,-.0128])
    result={}
    for finger in ("thumb","index"):
        chain=[names.index(f"{finger}_0{k}_l") for k in (1,2,3)]
        leaf=names.index(f"{finger}_04_leaf_l")
        pivots=rest[chain,:3,3]
        along=unit(rest[leaf,:3,3]-pivots[-1])
        covered=np.sum(np.where(np.isin(j,[chain[-1],leaf]),w,0.),axis=1)>.999
        options=np.where(covered)[0];extent=(p[options]-pivots[-1])@along
        options=options[extent>=np.quantile(extent,.45)]
        want=unit(np.array([.20,-1.,.12]) if finger=="index" else np.array([.70,.10,-.68]))
        idx=options[np.argmax(n[options]@want+.12*((p[options]-pivots[-1])@along)/.025)]
        source,direction=p[idx],n[idx]
        def bind_to(face):
            return center+wrist_to_key.T@(np.array(face)-np.array(metal["edge"]))
        leads=["edge","edge_end"] if finger=="thumb" else ["support"]
        poses=[]
        for lead in leads:
            target=bind_to(metal[lead]);needed=wrist_to_key.T@(-forward if finger=="thumb" else -np.array(metal["support_normal"]))
            seed=np.zeros((3,3));seed[:,2]=[-.33,-.71,-.42] if finger=="index" else [.05,.04,.02]
            def endpoints(v):
                R=np.eye(3);pt=pivots[0].copy()
                for k in range(3):
                    if k:pt+=R@(pivots[k]-pivots[k-1])
                    R=R@turn(v[k])
                return pt+R@(source-pivots[2]),R@direction
            def error(x):
                pos,norm=endpoints(x.reshape(3,3));return np.r_[pos-target,.009*(norm-needed),.00020*(x-seed.ravel())]
            x=seed.ravel().copy()
            for iteration in range(150):
                rv=error(x);jac=np.column_stack([(error(x+np.eye(9)[i]*.0001)-rv)/.0001 for i in range(9)])
                d=np.linalg.solve(jac.T@jac+np.eye(9)*1.3e-7,-jac.T@rv)
                x+=d*min(1.,.17/max(1e-12,np.linalg.norm(d)))
                if np.linalg.norm(d)<1e-7:break
            pos,_=endpoints(x.reshape(3,3))
            if np.linalg.norm(pos-target)>.00135:raise ValueError(f"{finger} cannot reach its measured face of the key: {pos-target}")
            local=[]
            for bone,rv in zip(chain,x.reshape(3,3)):
                r=rest[bone,:3,:3];r=r/np.linalg.norm(r,axis=0)
                local.append((r.T@rv).tolist())
            poses.append(local)
        result[finger]=dict(point=source.tolist(),binds=[[names[int(a)],float(b)] for a,b in zip(j[idx],w[idx]) if b>0],
                            rotations=poses,joints=[names[k] for k in chain])
    # A world-space skin frame supplies the rotation from native hand space at
    # rest to this key's real front surface. Store two directions for that fit.
    result["center"]=center.tolist();result["up"]=binding[:,1].tolist();result["front"]=binding[:,2].tolist()
    return result


def main():
    _,doc,b=gl._read(GAME/"assets_external/design_pack_v1/humans/C10_Steward_Merrow.glb")
    skin=doc["skins"][0];names=[doc["nodes"][n]["name"] for n in skin["joints"]]
    a=doc["accessors"][skin["inverseBindMatrices"]];v=doc["bufferViews"][a["bufferView"]]
    rest=np.linalg.inv(np.frombuffer(b,"<f4",count=a["count"]*16,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,4,4).transpose(0,2,1))
    bymat={doc["materials"][pr["material"]]["name"]:pr for mesh in doc["meshes"] for pr in mesh["primitives"]}
    model=dress(doc,b,bymat["Steward_Merrow_C10_AuthoredClothesAtlas"],names)
    model["hand"]=fit_hand(doc,b,bymat["Steward_Merrow_MI_Regular_Male"],names,rest,model)
    model["pelvis"]=names.index("pelvis")
    with tempfile.TemporaryDirectory(prefix="merrows-store-keys-") as tmp:
        f=Path(tmp)/"key.json";f.write_text(json.dumps(model,separators=(",",":")))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_keys.gd"),"--",str(f)],check=True)


if __name__=="__main__":main()
