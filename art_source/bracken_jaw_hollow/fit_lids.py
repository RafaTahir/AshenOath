"""Tailor the resting folds to the two original M13 FittedEyelid rims.

Build the sparse poses from the retained eye, pupil and socket triangles. The
companion baker places these folds on their true Head bind; the enemy never
loads them. The exposed ink-dark pupil remains the camera's principal contact.
"""
import json
import math
from pathlib import Path
import os
import subprocess
import sys
import tempfile

import numpy as np
from hearth_voice import sound

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl

def unit(x):
    return x/max(np.linalg.norm(x),1e-10)


def islands(v,t):
    _,group=np.unique(np.round(v,6),axis=0,return_inverse=True)
    parent=list(range(int(group.max())+1))
    def find(i):
        while i!=parent[i]:
            parent[i]=parent[parent[i]];i=parent[i]
        return i
    for a,b,c in group[t]:
        r=find(a);parent[find(b)]=r;parent[find(c)]=r
    ids=np.array([find(i) for i in group])
    return ids,{k:np.where(ids==k)[0] for k in np.unique(ids)}


def sections(a,station):
    # Intersect the actual triangles with this vertical column on the eye.
    values=[]
    for a0,a1 in [(a[:,0],a[:,1]),(a[:,1],a[:,2]),(a[:,2],a[:,0])]:
        dx=a1[:,0]-a0[:,0]
        valid=((a0[:,0]-station)*(a1[:,0]-station)<=0.)&(abs(dx)>1e-8)
        if valid.any():
            t=(station-a0[valid,0])/dx[valid]
            values.extend(a0[valid,1]+t*(a1[valid,1]-a0[valid,1]))
    return min(values),max(values)


class Pair:
    def __init__(self):
        _,d,b=gl._read(GAME/"assets_external/design_pack_v1/creatures/M13_Hearthscale.glb")
        p=d["meshes"][0]["primitives"][0];a=p["attributes"]
        get=lambda name:np.asarray(gl._accessor(d,b,a[name]))
        self.v,self.n,self.uv=get("POSITION"),get("NORMAL"),get("TEXCOORD_0")
        self.t=np.asarray(gl._accessor(d,b,p["indices"])).reshape(-1,3).astype(int)
        j,w=get("JOINTS_0").astype(int),get("WEIGHTS_0")
        names=np.asarray([d["nodes"][i]["name"] for i in d["skins"][0]["joints"]])
        self.head=np.where(names[j]=="Head",w,0.).sum(1)
        self.groups,self.members=islands(self.v,self.t)
        coords=np.floor(self.uv*np.array([4.,2.])).astype(int)
        self.tile=coords[:,0]+4*coords[:,1]
        self.phase=[[] for _ in range(5)];self.uv_out=[];self.indices=[];self.eye=None

    def make(self,sign, close_one=False):
        components={}
        for key,points in self.members.items():
            v=self.v[points];center=v.mean(0);span=v.max(0)-v.min(0)
            if not (.19<center[0]*sign<.37 and .54<center[1]<.64 and .47<center[2]<.55):continue
            tile=self.tile[points[0]]
            if np.any(self.head[points]<.999):continue
            if tile==6:components["iris"]=key
            elif tile==7:components["pupil" if span[0]<.075 else "socket"]=key
            elif tile==4 and .11<span[0]<.16 and center[1]>.58:components["rim"]=key
        ids={key:self.members[i] for key,i in components.items()}
        if set(ids)!={"iris","pupil","socket","rim"}:
            raise RuntimeError("The retained native iris, pupil, socket and upper fitted lid are required.")
        n=unit(np.array([sign*.321,.129,.938]));x=unit(np.array([1.,0.,0.])-n*n[0]);y=unit(np.cross(n,x))
        basis=np.stack([x,y,n]);origin=self.v[ids["pupil"]].mean(0)
        coord=(self.v-origin)@basis.T
        tris={key:self.t[self.groups[self.t[:,0]]==i] for key,i in components.items()}
        iris=coord[tris["iris"]];pupil=self.v[tris["pupil"]]
        if sign>0:
            centers=pupil.mean(1);nc=self.n[tris["pupil"]].mean(1)
            scores=(centers-origin)@n-.75*np.linalg.norm((centers-origin)@basis[:2].T,axis=1)
            scores[nc@n<.42]=-100
            winner=int(np.argmax(scores))
            self.eye={"point":centers[winner].tolist(),"normal":unit(nc[winner]).tolist()}
        faces=np.concatenate(list(tris.values()));q=coord[faces]
        ab=q[:,1]-q[:,0];ac=q[:,2]-q[:,0];det=ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0]
        def front(s,h):
            u=np.divide((s-q[:,0,0])*ac[:,1]-(h-q[:,0,1])*ac[:,0],det,out=np.zeros_like(det),where=abs(det)>1e-12)
            v=np.divide(ab[:,0]*(h-q[:,0,1])-ab[:,1]*(s-q[:,0,0]),det,out=np.zeros_like(det),where=abs(det)>1e-12)
            inside=(u>=-.00002)&(v>=-.00002)&(u+v<=1.00002)&(abs(det)>1e-12)
            if not inside.any(): return -.003
            z=q[:,0,2]+u*ab[:,2]+v*ac[:,2]
            return float(z[inside].max())
        cols,rows=38,8
        first=len(self.uv_out); shape=coord[ids["iris"]];lo,hi=shape[:,0].min(),shape[:,0].max()
        for c in range(cols+1):
            along=c/cols
            s=lo+(hi-lo)*(.035+.93*along)
            bot,top=sections(iris,s)
            # Anchor the inner face of the fold at the upper socket margin and
            # the native upper lid's lateral ends. Those ends remain stationary.
            taper=math.sin(math.pi*along)**.83
            top+=.00145*taper
            reach=(top-bot)*(.41 if sign>0 else .38)*taper
            if close_one:
                # The iris narrows naturally at either corner. Bring this lid
                # to the lower margin, maintaining the two outer corner pins.
                reach=(top-bot)*1.018*min(1.,taper*8.0)
            nearest=ids["rim"][np.argmin((coord[ids["rim"],0]-s)**2+.28*(coord[ids["rim"],1]-top)**2)]
            source_uv=self.uv[nearest]
            for r in range(rows+1):
                across=r/rows;self.uv_out.append([.004+.242*(.07+.86*along),float(np.clip(source_uv[1]+.072*across,.514,.988))])
                for i in range(5):
                    amount=i/4.; h=top-reach*across*amount
                    # Fit to the convex cornea and pupil. Samples either side
                    # retain a smooth outer surface over native triangle seams.
                    depth=max(front(s,h),.5*(front(s-.0014,h)+front(s+.0014,h)),
                              .5*(front(s,h-.0011)+front(s,h+.0011)))
                    cushion=(.0006+.0007*math.sin(math.pi*across)+.00045*math.exp(-((across-.89)/.1)**2))*taper
                    self.phase[i].append(origin+basis.T@np.array([s,h,depth+cushion]))
                if c<cols and r<rows:
                    a=first+c*(rows+1)+r;b=a+rows+1
                    self.indices.extend([(a,b,b+1),(a,b+1,a+1)])
        # Godot expects clockwise triangles, normal to the front. With +X
        # columns and descending rows, the above triangles already face out.

    def output(self):
        self.make(1);self.make(-1)
        poses=[np.asarray(p) for p in self.phase]
        t=np.asarray(self.indices)
        def normals(p):
            a,b,c=p[t].transpose(1,0,2);norm=np.cross(c-a,b-a);out=np.zeros_like(p)
            for k in range(3): np.add.at(out,t[:,k],norm)
            lengths=np.linalg.norm(out,axis=1)
            valid=lengths>1e-12
            out[valid]/=lengths[valid,None]
            return out
        n=[normals(p) for p in poses]
        # The neutral flap is folded into the margin (zero exposed area).
        # Its first open normals provide a well-defined start for interpolation.
        n[0]=n[1].copy()
        return {"p":[x.round(7).flatten().tolist() for x in poses],"n":[x.round(6).flatten().tolist() for x in n],
                "uv":np.array(self.uv_out).round(6).flatten().tolist(),"tri":t.flatten().tolist(),"eye":self.eye}


if __name__=="__main__":
    with tempfile.TemporaryDirectory(prefix="bracken-native-lids-") as folder:
        path=Path(folder)/"lids.json";path.write_text(json.dumps(Pair().output(),separators=(",",":")))
        voice = Path(folder)/"bracken.pcm"
        voice.write_bytes(sound())
        subprocess.run([os.environ.get("GODOT","godot"),"--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_hollow.gd"),"--",str(path),str(voice)],check=True)
