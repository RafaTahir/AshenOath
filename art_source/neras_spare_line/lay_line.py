"""Lay one continuous hank of good hemp on Nera's real shoulder and work coat.

The diagonal sections include the separate authored rust scarf. Coat weights
follow the underlying triangle; the lower bights retain a little hanging slack.
"""
from pathlib import Path
import json
import math
import os
import subprocess
import sys
import tempfile

import numpy as np
def smooth(values,sigma):
    radius=int(math.ceil(sigma*3))
    kernel=np.exp(-.5*(np.arange(-radius,radius+1)/sigma)**2)
    kernel/=kernel.sum()
    pad=[(radius,radius)]+[(0,0)]*(values.ndim-1)
    window=np.lib.stride_tricks.sliding_window_view(np.pad(values,pad,mode='edge'),len(kernel),axis=0)
    return window@kernel

def envelope(values):
    return np.lib.stride_tricks.sliding_window_view(np.pad(values,2,mode='edge'),5).max(axis=-1)

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/'outputs/AshenOathTheRoadBetweenCrowns'
sys.path.insert(0,str(ROOT/'art_source/art_recovery_v2/tools'))
import living_world_gltf_transport as gl

TAU=math.tau
DARK=np.array([.431,.358,.249])
HEMP=np.array([.687,.599,.422])
WORN=np.array([.735,.668,.506])

def unit(p):
    return p/max(np.linalg.norm(p),1.e-12)

def ease(x):
    x=np.clip(x,0.,1.);return x*x*(3.-2.*x)

class CrossSection:
    def __init__(self,scarf):
        _,d,b=gl._read(GAME/'assets_external/design_pack_v1/humans/C12_Nera.glb')
        self.names=[d['nodes'][j]['name'] for j in d['skins'][0]['joints']]
        pos=[];indices=[];weights=[]
        for mesh in d['meshes']:
            for src in mesh['primitives']:
                name=d['materials'][src['material']]['name']
                if not any(s in name for s in ('MI_Peasant','AuthoredClothesAtlas','C12_TailoredPalette')):continue
                a=src['attributes'];get=lambda k:np.asarray(gl._accessor(d,b,a[k]))
                f=np.asarray(gl._accessor(d,b,src['indices'])).astype(int).reshape(-1,3)
                pos.extend(get('POSITION')[f]);indices.extend(get('JOINTS_0').astype(int)[f]);weights.extend(get('WEIGHTS_0')[f])
        f=np.array(scarf['faces'],dtype=int)
        vp=[];ji=[];wt=[]
        for xyz,skin,*_ in scarf['vertices']:
            vp.append(xyz);ii=np.zeros(4,dtype=int);ww=np.zeros(4)
            for k,(j,w) in enumerate(skin[:4]):
                ii[k]=self.names.index(scarf['joints'][j]);ww[k]=w
            ji.append(ii);wt.append(ww)
        pos.extend(np.array(vp)[f]);indices.extend(np.array(ji)[f]);weights.extend(np.array(wt)[f])
        pos=np.array(pos);bounds=(pos[:,:,1].min(1)<1.552)&(pos[:,:,1].max(1)>1.115)&(pos[:,:,0].min(1)<.245)&(pos[:,:,0].max(1)>-.245)
        self.pos=pos[bounds];self.j=np.array(indices)[bounds];self.w=np.array(weights)[bounds]
        self.ab=self.pos[:,1]-self.pos[:,0];self.ac=self.pos[:,2]-self.pos[:,0]
        self.ns=np.cross(self.ab,self.ac)
        self.ns/=np.maximum(np.linalg.norm(self.ns,axis=1,keepdims=True),1e-12)
        self.lo=self.pos.min(1);self.hi=self.pos.max(1)

    def fit(self,o,direction):
        end=o+direction*.46
        use=np.all((np.maximum(o,end)>=self.lo)&(np.minimum(o,end)<=self.hi),axis=1)
        ids=np.flatnonzero(use)
        h=np.cross(direction,self.ac[use]);det=(self.ab[use]*h).sum(1)
        inv=np.divide(1,det,out=np.zeros_like(det),where=abs(det)>1e-9)
        s=o-self.pos[ids,0];u=inv*(s*h).sum(1);q=np.cross(s,self.ab[use])
        v=inv*(q*direction).sum(1);dist=inv*(self.ac[use]*q).sum(1)
        dist[(abs(det)<1e-9)|(u<-.00001)|(v<-.00001)|(u+v>1.00001)|(dist<=0.)]=-np.inf
        k=int(np.argmax(dist));idx=ids[k]
        if not np.isfinite(dist[k]):raise ValueError("Lost the native C12 coat around the shoulder loop")
        bary=np.maximum([1-u[k]-v[k],u[k],v[k]],0);bary/=bary.sum()
        skin=np.bincount(self.j[idx].ravel(),weights=(self.w[idx]*bary[:,None]).ravel(),minlength=len(self.names))
        cosine=abs(np.dot(direction,self.ns[idx]))
        return dist[k],cosine,skin

class Yarn:
    def __init__(self):
        self.p=[];self.n=[];self.uv=[];self.c=[];self.j=[];self.w=[];self.faces=[];self.far=[];self.pins={}
    def add(self,p,n,uv,c,j,w):
        self.p.append(p);self.n.append(n);self.uv.append(uv);self.c.append(c);self.j.append(j);self.w.append(w);return len(self.p)-1
    def wind(self,spine,skin,thick,base,label,lay=True,mark=-1,closed=False):
        spine=np.asarray(spine);skin=np.asarray(skin)
        dist=np.r_[0,np.cumsum(np.linalg.norm(np.diff(spine,axis=0),axis=1))]
        first=len(self.p);rows=len(spine);sides=12 if lay else 6
        axes=[];last=None
        contacts={}
        if mark>=0:
            contacts={mark:'coil_face',int(np.argmin(abs(dist-(dist[mark]+.032)))):'coil_next'}
        for k,p in enumerate(spine):
            tangent=unit(spine[min(rows-1,k+1)]-spine[max(0,k-1)])
            if last is None:
                last=unit(np.cross(tangent,np.array([0.,0.,1.]) if abs(tangent[2])<.88 else np.array([0.,1.,0.])))
            x=unit(last-tangent*np.dot(last,tangent));y=unit(np.cross(tangent,x));last=x
            axes.append((tangent,x,y))
            idx=np.argsort(-skin[k])[:4];w=np.maximum(skin[k][idx],0.);w/=w.sum()
            radius=thick[k] if np.ndim(thick) else thick
            for m in range(sides+1):
                phi=TAU*m/sides
                phase=3.*phi-TAU*dist[k]/.0227
                amp=.053 if lay else .016
                r=radius*(1.+amp*math.cos(phase))
                radial=x*math.cos(phi)+y*math.sin(phi)
                spin=y*math.cos(phi)-x*math.sin(phi)
                n=unit(radial+spin*(3.*amp*math.sin(phase)) -tangent*(amp*radius*TAU/.0227*math.sin(phase)))
                tone=(base[k] if np.ndim(base)==2 else base)*(.973+.027*math.cos(phase))
                vertex=p+radial*r
                self.add(vertex,n,[m/sides,dist[k]/(.0227 if lay else .012)],tone,idx,w)
                key=contacts.get(k)
                if key:
                    score=float(np.dot(n,[.12,.10,1.]))
                    if key not in self.pins or score>self.pins[key]['score']:
                        self.pins[key]={'point':vertex,'normal':n,'along':tangent,'j':idx,'w':w,'score':score}
        for step,facets,tris in [(1,1,self.faces),(3,2,self.far)]:
            kr=list(range(0,rows-1,step))+[rows-1]
            for k,l in zip(kr,kr[1:]):
                for m in range(0,sides,facets):
                    a=first+k*(sides+1)+m;b=first+l*(sides+1)+m
                    tris.extend([(a,b,a+facets),(a+facets,b,b+facets)])
        if not closed:
            for k in (0,rows-1):
                base_id=first+k*(sides+1);tangent=axes[k][0]*(1 if k else -1)
                ids=self.j[base_id];ws=self.w[base_id]
                cap=self.add(spine[k],tangent,[.5,.5],np.asarray(self.c[base_id])*.82,ids,ws)
                for m in range(sides):
                    a=base_id+m;b=a+1
                    tri=(cap,b,a) if k else (cap,a,b)
                    self.faces.append(tri);self.far.append(tri)
        return axes,dist
    def document(self):
        flat=lambda a:np.asarray(a).round(7).ravel().tolist()
        return {'p':flat(self.p),'n':flat(self.n),'c':flat(self.c),'uv':flat(self.uv),'j':flat(self.j),'w':flat(self.w),
                'ix':flat(self.faces),'far':flat(self.far),'pins':{key:{k:flat(pin[k]) for k in ('point','normal','along','j','w')} for key,pin in self.pins.items()}}

def project(guide):
    # Clockwise, over the right shoulder and under the opposite arm. Each
    # turn is part of the same length, bottom bights slightly less even.
    start=-.59;turns=5.08
    a=np.linspace(start,start+TAU*turns,1121);progress=np.linspace(-.5,.5,len(a))
    rays=[];inside=[];depth=[];clearance=[];skin=[];pads=[]
    for theta,t in zip(a,progress):
        side=math.sin(theta)
        sag=max(side,0.)**1.55
        y=1.326 + .064*t + .031*sag - .004*(1.-t)*math.sin(2*theta+.4)
        pitch=1.07+.042*t+.024*math.sin(theta*2.0+.65)
        o=np.array([0.,y,-.032+.005*math.sin(theta+.59)+.004*t])
        ray=unit(np.array([side,-pitch*side,math.cos(theta)]))
        d,cos,w=guide.fit(o,ray)
        clearance.append(.0070/max(.39,cos))
        # The shoulder supports the weight; the bights hang more freely
        # over the lower ribs than the top turns do over the shoulder.
        pads.append(.0015+.0165*sag*(.87+.19*math.sin(theta+TAU*t)))
        rays.append(ray);inside.append(o);depth.append(d);skin.append(w)
    depth=np.array(depth);rays=np.array(rays);inside=np.array(inside)
    core=depth+np.array(clearance)
    # Bridge seams and the end of the rust scarf with the rope's natural
    # stiffness while keeping the innermost fibres on the outside of it.
    fitted=np.maximum(core,smooth(envelope(core),2.35))+pads
    center=inside+rays*fitted[:,None]
    skin=smooth(np.array(skin),1.85)
    return a,center,skin

def end_dressing(yarn,p,axis,skin,direction):
    # A fine flax whipping stops the end opening. The genuine cut end extends
    # past the whipping; a few tow fibres fan from the three actual strands.
    t,x,y=axis;t*=direction
    def ring(s,angle,r):return p-t*s + r*(x*math.cos(angle)+y*math.sin(angle))
    angles=np.linspace(0,TAU*5.7,77)
    wrap=[ring(.004+.00098*a/TAU,a,.00596) for a in angles]
    yarn.wind(wrap,[skin]*len(wrap),.00058,np.array([.396,.328,.214]),"whipping",False)
    for k in range(8):
        theta=k*2.39996
        rr=.0032*(.68+.3*math.sin(4*theta))
        foot=p+rr*(x*math.cos(theta)+y*math.sin(theta))
        tangent=unit(t*.9+x*.32*math.cos(theta)+y*.32*math.sin(theta))
        length=.0025+.0019*(1.+math.sin(theta+.7))
        tiny=[foot-t*.0005,foot+tangent*length*.43,foot+tangent*length+(x*math.sin(theta)-y*math.cos(theta))*.0005]
        yarn.wind(tiny,[skin]*3,[.00065,.00052,.00014],WORN,"cut tow",False)

def build(guide):
    a,center,skin=project(guide)
    yarn=Yarn()
    # A short free end folds down the front, rather than terminating as a
    # ring around the torso. Shallow bow leaves room to pull it from the hank.
    tangent=unit(center[-1]-center[-2]);p=center[-1]
    count=26
    s=np.linspace(0,1,count+1)[1:]
    tail=np.array([p+tangent*(.055*t)-np.array([0.,.063*t*t,0.])+np.array([.014*t*t,0.,.010*math.sin(math.pi*t)]) for t in s])
    reverse=unit(center[0]-center[1]);short=np.linspace(.041,0,13)[:-1]
    other=[center[0]+reverse*v+np.array([-.004,-.014,.012])*(v/.041)**2 for v in short]
    points=np.vstack([other,center,tail])
    binds=np.vstack([[skin[0]]*len(other),skin,[skin[-1]]*len(tail)])
    pigments=[]
    for i,p in enumerate(points):
        wear=.22*math.sin(4*p[1]+1.1)+.30*math.sin(i*.021)+.11*math.cos(i*.051)
        warmth=.47+.16*wear
        shade=DARK*(1.-warmth)+HEMP*warmth
        polish=.12*float(ease((p[1]-1.40)/.09))
        pigments.append(shade*(1.-polish)+WORN*polish)
    mark=len(other)+int(np.argmin(abs(a-(TAU*2+.025))))
    axes,dist=yarn.wind(points,binds,.00575,np.array(pigments),"Three-laid hemp",True,mark)
    end_dressing(yarn,points[0],axes[0],binds[0],-1.)
    end_dressing(yarn,points[-1],axes[-1],binds[-1],1.)
    print(f"Laid {dist[-1]:.3f} m around the actual C12 coat; {len(a)} shoulder/bight stations.",flush=True)
    out=yarn.document();out['names']=guide.names
    return out

def main():
    with tempfile.TemporaryDirectory(prefix='neras-shoulder-hemp-') as folder:
        scarf=Path(folder)/'existing-scarf.json'
        subprocess.run([sys.executable,str(ROOT/'art_source/nera_crossing_scarf/cut_crossing_scarf.py'),str(scarf)],check=True)
        pattern=build(CrossSection(json.loads(scarf.read_text())))
        path=Path(folder)/'shoulder-line.json';path.write_text(json.dumps(pattern,separators=(',',':')))
        subprocess.run([os.environ.get('GODOT','godot'),'--headless','--audio-driver','Dummy','--path',str(GAME),
                        '--script',str(HERE/'bake_line.gd'),'--',str(path)],check=True)

if __name__=='__main__':main()
