"""Sweep only Halvern's upper lids over the baked, curved M04-space eyeballs.

At rest the narrow cut sits immediately inside the existing upper lid edge.
Both corners stay at the canthi. Half and closed poses follow the actual iris
surface so a linear engine blend cannot cut a long chord through the eye.
"""
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
import numpy as np

from author_halvern import Art,GAME,HERE,OUTPUT,Z,unit


class Frontal:
    def __init__(self,src):
        self.src=src
        self.indices=src['tri']
        pos=src['p'][self.indices]
        self.a=pos[:,0]
        self.b=pos[:,1]-self.a
        self.c=pos[:,2]-self.a
        det=self.b[:,0]*self.c[:,1]-self.c[:,0]*self.b[:,1]
        self.inv=np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1e-13)

    def hit(self,x,y):
        dx=x-self.a[:,0];dy=y-self.a[:,1]
        v=(dx*self.c[:,1]-dy*self.c[:,0])*self.inv
        w=(self.b[:,0]*dy-self.b[:,1]*dx)*self.inv
        yes=(self.inv!=0.)&(v>=-1e-8)&(w>=-1e-8)&(v+w<1.00000001)
        if not yes.any():return None
        z=self.a[:,2]+v*self.b[:,2]+w*self.c[:,2]
        face=np.argmax(np.where(yes,z,-np.inf));bary=np.array([1.-v[face]-w[face],v[face],w[face]])
        ids=self.indices[face]
        return z[face],unit(bary@self.src['n'][ids]),bary@self.src['uv'][ids]


def make(work):
    art=Art(); face=Frontal(art.face); eye=art.human_part(art.human.parts['Eyes']); globe=Frontal(eye)
    shapes=[{'p':[],'n':[]} for _ in range(3)];uv=[];tri=[]
    def exposed(x,y):
        f=face.hit(x,y);e=globe.hit(x,y)
        return e is not None and (f is None or e[0]>f[0])
    def crossing(x,a,b,upper):
        for _ in range(12):
            mid=.5*(a+b)
            if exposed(x,mid)==upper: a=mid
            else:b=mid
        return .5*(a+b)
    for side in (-1,1):
        p=eye['p'][eye['p'][:,0]*side>0.]
        x0,y0,_=p.min(0);x1,y1,_=p.max(0)
        cols=[];ys=np.linspace(y0,y1,78)
        for x in np.linspace(x0+.00009,x1-.00009,50):
            flags=np.flatnonzero([exposed(x,y) for y in ys])
            if not len(flags) or flags[0]==0 or flags[-1]==len(ys)-1:continue
            lo=crossing(x,ys[flags[0]-1],ys[flags[0]],False)
            hi=crossing(x,ys[flags[-1]],ys[flags[-1]+1],True)
            cols.append((x,lo,hi))
        # The last half-millimetre of both corners is immobile. Extend there
        # along the actual surface so the closed margin reaches the canthus.
        for end,sign in [(0,-1),(-1,1)]:
            x,lo,hi=cols[end]; target=.5*(lo+hi)
            point=(x+.00048*sign,target,target)
            if end==0:cols.insert(0,point)
            else:cols.append(point)
        start=len(uv);steps=9
        for i,(x,lo,hi) in enumerate(cols):
            span=hi-lo;soft=np.clip(span/.004,0.,1.)
            anchor=hi+.0022*soft; resting=hi-.00014*soft
            for k,t in enumerate(np.linspace(0.,1.,steps)):
                # UVs remain in the native skin island immediately above the
                # upper lash. Move the surface, never the iris or entire head.
                texture_y=hi+.00017+(.0022+.0012*(1.-t))*(1.-t)
                native=face.hit(x,texture_y)
                if native is None: native=face.hit(x,hi+.003)
                if native is None: native=face.hit(x,hi+.006)
                uv.append(native[2])
                for phase,s in enumerate((0.,.5,1.)):
                    end=resting-s*(span+.00032*soft)
                    y=(1.-t)*anchor+t*end; f=face.hit(x,y); e=globe.hit(x,y)
                    surface=f if e is None or (f is not None and f[0]>=e[0]) else e
                    # A little flesh stands proud of the eye, tapering at
                    # the lash. This covers the small curvature between keys.
                    thickness=(.00012+.00046*s+.00023*s*np.sin(np.pi*t))*soft
                    nz=max(.0001,surface[1][2]); z=surface[0]+thickness/max(.51,nz)
                    shapes[phase]['p'].append([x,y,z]);shapes[phase]['n'].append(surface[1])
                if i and k:
                    n=start+i*steps+k
                    # Clockwise for Godot as seen from the +Z side.
                    tri.extend([[n-steps-1,n-1,n],[n-steps-1,n,n-steps]])
    for sh in shapes:
        for key in ('p','n'):sh[key]=np.array(sh[key]).round(7).ravel().tolist()
    (work/'lid.json').write_text(json.dumps({'poses':shapes,'uv':np.array(uv).round(7).ravel().tolist(),'tri':np.array(tri).ravel().tolist()}))
    out=OUTPUT.with_name('halverns_eyelids.res')
    cmd=['godot','--headless','--audio-driver','Dummy','--path',str(GAME),'--script',str(HERE/'bake_eyelids.gd'),'--',str(work/'lid.json'),str(work/out.name)]
    subprocess.run(cmd,check=True,timeout=180)
    shutil.copyfile(work/out.name,out)

if __name__=='__main__':
    with TemporaryDirectory(prefix='halvern-eyelids-') as work: make(Path(work))
