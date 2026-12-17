"""Godot 4.6 bind surfaces in original import order. Local +Y is up and +Z is forward.
The desktop adapters leave clip tracks, bind matrices and actor identity alone.
"""
from pathlib import Path
import json
import numpy as np

def unit(x):
    return x / np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-10)

def ramp(x):
    t=np.clip(x,0,1)
    return t*t*(3-2*t)

def hill(x,c,w):
    return np.exp(-((x-c)/w)**2)

class Part:
    def __init__(self,rig,source,src):
        self.info=source
        self.name=source['node']
        self.bind=rig["skin_bind_order"][self.name]
        self.idx=source['surface']
        self.n=n=source["vertices"]
        def read(k,f='<f4',width=None):
            offsets=source['arrays'][k]
            if not offsets:return None
            start,l=offsets
            return np.frombuffer(src,f,count=l//4,offset=start).copy().reshape(-1,width) if width else np.frombuffer(src,f,count=l//4,offset=start).copy().reshape(n,-1)
        self.orig=read(0)
        self.v=self.orig.copy()
        self.norm=read(1)
        self.uv=read(2)
        self.orig_uv=self.uv.copy() if self.uv is not None else None
        self.color=read(3)
        self.bones=read(4,'<i4')
        self.weights=read(5)
        self.tri=read(6,'<i4',3)
        self.orig_color=self.color.copy() if self.color is not None else None

    def influence(self,*names):
        indices=[i for i,k in enumerate(self.bind) if k.lower() in set(t.lower() for t in names)]
        return np.sum(self.weights*np.isin(self.bones,indices),axis=1)

    def tint(self, factor):
        if self.color is None:return
        self.color[:,:3]=np.clip(self.color[:,:3]*factor,0,1)

class Body:
    def __init__(self,path,identity):
        self.id=identity
        self.path=Path(path)
        self.rig=json.loads((self.path/"out/rigs.json").read_text(encoding="utf8"))[identity]
        src=(self.path/"out"/(identity+".bin")).read_bytes()
        self.parts=[Part(self.rig,s,src) for s in self.rig["surfaces"]]
        self.nodes=list(dict.fromkeys(p.name for p in self.parts))
        self.bind=self.parts[0].bind
        self.skeleton={k:np.array(v[2:]) for k,v in self.rig["bones"].items()}

    def summary(self):
        for i,p in enumerate(self.parts):
            print(i,p.name,p.idx,p.n,np.round(p.v.min(0),3),np.round(p.v.max(0),3),p.info.get('color'),p.info.get('use_color'),p.info.get('atlas'),p.info.get('material'))

def islands(part):
    groups=np.arange(part.n)
    tri=part.tri
    edges=np.array([tri[:,0],tri[:,1],tri[:,2]]).T
    for _ in range(128):
        prev=groups.copy()
        low=groups[edges].min(1)
        for col in edges.T:
            np.minimum.at(groups,col,low)
        groups=groups[groups]
        if np.all(groups==prev):break
    _,n=np.unique(groups,return_counts=True)
    return [np.where(groups==k)[0] for k in np.unique(groups)[np.argsort(-n)]]
def explore(b,idx,depth=12):
    p=b.parts[idx]
    print(b.id,idx,p.name,p.info['transform'],p.info.get('texture','')[:67])
    for m in islands(p)[:depth]:
        v=p.v[m]*1000
        print(len(m),v.min(0).round().astype(int),v.max(0).round().astype(int),np.median(p.uv[m],axis=0).round(3) if p.uv is not None else None, p.bind[p.bones[m[0],0]] if p.bind else None)
