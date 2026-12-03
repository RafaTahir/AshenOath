"""Fit the Broken Cart Stalker's closed left eye to its original painted socket.

Run with the project's art Python and Godot on PATH. No model or texture is
duplicated: the native bake retains the original skin's actual four bind slots.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
SOURCE = GAME/"assets_external/design_pack_v1/creatures/M02_Wychwood_Stalker.glb"
sys.path.insert(0, str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl


def unit(a):
    return a/max(1e-12,float(np.linalg.norm(a)))


def eased(t):
    t=np.clip(t,0.,1.)
    return t*t*(3.-2.*t)


class Socket:
    def __init__(self):
        _,g,b=gl._read(SOURCE)
        p=g['meshes'][0]['primitives'][0]
        read=lambda name: np.asarray(gl._accessor(g,b,p['attributes'][name]))
        self.v,self.n,self.uv=read('POSITION'),read('NORMAL'),read('TEXCOORD_0')
        self.j,self.w=read('JOINTS_0').astype(int),read('WEIGHTS_0')
        self.names=[g['nodes'][i]['name'] for i in g['skins'][0]['joints']]
        tri=np.asarray(gl._accessor(g,b,p['indices'])).astype(int).reshape(-1,3)
        pts=self.v[tri]
        self.tri=tri[(pts[:,:,1].max(1)>1.345)&(pts[:,:,1].min(1)<1.458)
                     &(pts[:,:,2].max(1)>.488)&(pts[:,:,2].min(1)<.622)]
        a,b,c=self.v[self.tri].transpose(1,0,2)
        self.a,self.ab,self.ac=a,b-a,c-a
        self.det=self.ab[:,1]*self.ac[:,2]-self.ab[:,2]*self.ac[:,1]
        self.det[abs(self.det)<1e-12]=np.nan
        mat=g['materials'][p['material']]['pbrMetallicRoughness']
        texture=g['textures'][mat['baseColorTexture']['index']]['source']
        self.atlas=np.asarray(Image.open(SOURCE.parent/g['images'][texture]['uri']).convert('RGB'))/255.
        self.points=[];self.faces=[];self.colors=[];self.joints=[];self.weights=[]
        self.cap_end=0
        self.trace_z=np.linspace(.529,.582,27)
        path=[]
        for z in self.trace_z:
            guide=1.402+.90*(z-.552)
            choices=np.linspace(guide-.004,guide+.004,19)
            # Track the low dark line actually painted below the raised cheek
            # plate. Favour continuous changes; single dark pores aren't a lid.
            scores=[self.hit(y,z)[2].mean()+.014*((y-guide)/.004)**2 for y in choices]
            path.append(choices[np.argmin(scores)])
        self.trace=np.asarray(path)
        self.trace[1:-1]=(self.trace[:-2]+2*self.trace[1:-1]+self.trace[2:])*.25

    def hit(self,y,z,sign=1):
        u=((y-self.a[:,1])*self.ac[:,2]-(z-self.a[:,2])*self.ac[:,1])/self.det
        v=(self.ab[:,1]*(z-self.a[:,2])-self.ab[:,2]*(y-self.a[:,1]))/self.det
        valid=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
        if not valid.any():raise ValueError(f"No body under the eyelid at {y:.5f}, {z:.5f}")
        depth=sign*(self.a[:,0]+u*self.ab[:,0]+v*self.ac[:,0])
        i=np.argmax(np.where(valid,depth,-1e7))
        vert=self.tri[i];mix=np.array([1.-u[i]-v[i],u[i],v[i]])
        pos=mix@self.v[vert];normal=unit(mix@self.n[vert])
        if normal[0]*sign<0:normal=-normal
        tex=mix@self.uv[vert]
        rgb=self.atlas[int((tex[1]%1)*self.atlas.shape[0]),int((tex[0]%1)*self.atlas.shape[1])]
        binds={}
        for a,idx in zip(mix,vert):
            for b,w in zip(self.j[idx],self.w[idx]):
                if a*w>1e-8:binds[int(b)]=binds.get(int(b),0.)+a*w
        slots=sorted(binds,key=binds.get,reverse=True)[:4]
        total=sum(binds[j] for j in slots)
        return pos,normal,rgb,slots,[binds[j]/total for j in slots]

    def sample(self,t):
        z=.529+.053*t
        return z,float(np.interp(z,self.trace_z,self.trace))

    def point(self,hit,offset,rgb,alpha):
        p,n,_,j,w=hit
        self.points.append(p+offset*n);self.colors.append([*np.clip(rgb,0.,1.),float(alpha)])
        self.joints.append(j+[0]*(4-len(j)));self.weights.append(w+[0.]*(4-len(w)))
        return len(self.points)-1

    def sheet(self,rows):
        for old,new in zip(rows[:-1],rows[1:]):
            for i in range(len(old)-1):
                self.faces.extend([(old[i],new[i],new[i+1]),(old[i],new[i+1],old[i+1])])

    def close(self):
        # A narrow rounded upper fold settles into a shallower lower fold.
        # The asymmetric middle 'bite' belongs to the healed seam itself;
        # the living yoke and the matching dark socket on the right are untouched.
        rows=[];self.mark=None
        for col in range(53):
            t=col/52.;z,y=self.sample(t)
            taper=.055+.945*math.sin(t*math.pi)**.69
            extent=.0157*taper
            row=[]
            for band in range(21):
                k=(band-10)/10.;side=1. if k>0 else -1.
                y0=y+k*extent*(1.10 if k>0 else .87)
                hit=self.hit(y0,z)
                uvshade=hit[2]
                adjacent=self.hit(y+side*(extent+.0025),z)[2]
                line=k+.066*math.sin(12*t)+.039*math.sin(28*t)
                across=math.exp(-(abs(line)/.255)**1.8)
                gathered=math.exp(-((line-.255)/.24)**2)+.75*math.exp(-((line+.26)/.28)**2)
                crest=.0021+.00044*math.sin(16.7*t)
                lift=.00032+taper*(crest*across+.0019*gathered)
                alpha=eased((1-abs(k))/.30)*eased(min(t,1-t)/.09)
                blend=.63*eased((1-abs(k))/.8)
                base=(1-blend)*uvshade+blend*adjacent
                base*=1.+.11*gathered
                healed=np.array([.79,.775,.698])*(.95+.045*math.sin(t*19.))
                tone=(.91*across+.17*math.exp(-((line+.18)/.37)**2))*taper
                rgb=(1.-min(.92,tone))*base+min(.92,tone)*healed
                row.append(self.point(hit,lift,rgb,alpha))
                if col==26 and band==10:self.mark=self.contact(hit,lift)
            rows.append(row)
        self.sheet(rows)
        self.cap_end=len(self.faces)

    def nap(self):
        # Short, low strands lie away from the closed corner. Their roots
        # enter the hide and their thin ends feather into the old hair field.
        for h in range(10):
            t=.09+.075*h; z,y=self.sample(t);direction=-1. if h%3 else 1.
            y+=direction*(.009+.0025*math.sin(h*.7));rows=[]
            for j in range(8):
                u=j/7.; run=.007+.002*(h%3)
                zz=z-run*u
                yy=y+direction*(.001+.004*u)*u-.003*u
                breadth=(.0001+.00087*math.sin(math.pi*u)**.76)
                ring=[]
                for edge in [-1.,0.,1.]:
                    hit=self.hit(yy+edge*breadth,zz)
                    shade=hit[2]*np.array([.70,.74,.68])+(1.-abs(edge))*.048
                    ring.append(self.point(hit,.00055+(1-abs(edge))*.0011*math.sin(math.pi*u),shade,
                                           .76*math.sin(math.pi*u)**.52*(1.-.72*abs(edge))))
                rows.append(ring)
            self.sheet(rows)

    def contact(self,hit,lift):
        p,n,_,j,w=hit
        return dict(point=(p+lift*n).round(8).tolist(),normal=n.round(8).tolist(),
                    binds=[[self.names[s],round(float(v),8)] for s,v in zip(j,w)])

    def save(self,out):
        self.close();self.nap()
        p=np.array(self.points);f=np.array(self.faces)
        # Direct the native clockwise faces towards the exposed +X cheek.
        normal=np.cross(p[f[:,2]]-p[f[:,0]],p[f[:,1]]-p[f[:,0]])
        wrong=normal[:,0]<0;f[wrong]=f[wrong][:,[0,2,1]]
        normal=np.cross(p[f[:,2]]-p[f[:,0]],p[f[:,1]]-p[f[:,0]])
        norms=np.zeros_like(p)
        for i in range(3):np.add.at(norms,f[:,i],normal)
        norms/=np.maximum(1e-12,np.linalg.norm(norms,axis=1)[:,None])
        z,y=self.sample(.5)
        marks={'seam':self.mark,'good_eye':self.contact(self.hit(y,z,-1),0.)}
        raw=dict(points=p.round(8).tolist(),normals=norms.round(7).tolist(),colors=self.colors,
                 slots=self.joints,weights=self.weights,names=self.names,folds=f[:self.cap_end].tolist(),
                 hairs=f[self.cap_end:].tolist(),marks=marks)
        out.write_text(json.dumps(raw,separators=(',',':')))


if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix="cart-stalker-socket-") as folder:
        fields=Path(folder)/"socket.json";Socket().save(fields)
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_socket.gd"),
                        "--",str(fields)],check=True)
