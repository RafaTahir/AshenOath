"""Fit the repurposed wool to C05's left sleeve, not to an elbow cylinder."""
import json
import math
from pathlib import Path
import struct
import subprocess
import tempfile

import numpy as np
from PIL import Image

SRC = Path(__file__).resolve().parent
GAME = SRC.parents[1] / 'outputs/AshenOathTheRoadBetweenCrowns'
DONOR = GAME/'assets_external/design_pack_v1/humans/C05_Widow_Elna.glb'
TAU = math.tau


def unit(v):
    return v/max(np.linalg.norm(v),1e-10)


class Sleeve:
    def __init__(self):
        raw=DONOR.read_bytes()
        n=struct.unpack_from('<I',raw,12)[0]
        self.doc=json.loads(raw[20:20+n]); self.binary=raw[28+n:]
        sk=self.doc['skins'][0]
        self.names=[self.doc['nodes'][node]['name'] for node in sk['joints']]
        inv=self.arr(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
        self.elbow=np.linalg.inv(inv[self.names.index('lowerarm_l')])[:3,3]
        # The plum sleeve and pale hands share a material. Its elbow chart
        # occupies the plum block at U=.84–.91; restrict sampling to the garment.
        p=next(p for m in self.doc['meshes'] for p in m['primitives']
               if self.doc['materials'][p['material']]['name']=='Widow_Elna_MI_Peasant')
        a=p['attributes']; vi=self.arr(p['indices']).reshape(-1,3)
        positions=self.arr(a['POSITION']); uv=self.arr(a['TEXCOORD_0'])
        tri=positions[vi]
        good=(tri[:,:,0].min(axis=1)<self.elbow[0]+.079)&(tri[:,:,0].max(axis=1)>self.elbow[0]-.079)
        centeruv=uv[vi].mean(axis=1)
        good&=(centeruv[:,0]>.74)&(centeruv[:,0]<.97)&(centeruv[:,1]>.13)&(centeruv[:,1]<.34)
        vi=vi[good]
        self.p=positions[vi]; self.n=self.arr(a['NORMAL'])[vi]
        self.j=self.arr(a['JOINTS_0'])[vi]; self.w=self.arr(a['WEIGHTS_0'])[vi]
        self.e1=self.p[:,1]-self.p[:,0];self.e2=self.p[:,2]-self.p[:,0]
        self.gn=np.cross(self.e1,self.e2)

    def arr(self,k):
        a=self.doc['accessors'][k];v=self.doc['bufferViews'][a['bufferView']]
        d=np.dtype({5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']])
        size={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
        return np.ndarray((a['count'],size),d,self.binary,v.get('byteOffset',0)+a.get('byteOffset',0),
                          (v.get('byteStride',size*d.itemsize),d.itemsize))

    def hit(self,q):
        # Pattern coordinates follow the length and circumference of the arm.
        u,v=q
        twist=-.15
        xx=u*math.cos(twist)-v*math.sin(twist); vv=u*math.sin(twist)+v*math.cos(twist)
        angle=.21+vv/.047
        out=np.array([0.,math.sin(angle),-math.cos(angle)])
        origin=self.elbow.copy(); origin[0]+=-.003+xx
        h=np.cross(out,self.e2);det=np.sum(self.e1*h,axis=1)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1e-10)
        s=origin-self.p[:,0]; b=inv*np.sum(s*h,axis=1); k=np.cross(s,self.e1)
        c=inv*(k@out); t=inv*np.sum(self.e2*k,axis=1)
        ids=np.flatnonzero((b>=-.00005)&(c>=-.00005)&(b+c<=1.00005)&(t>.005)&(t<.092))
        if not len(ids):raise ValueError(f'Left sleeve chart ended at {q} (x {origin[0]}, angle {angle})')
        i=ids[t[ids].argmax()]; bary=np.array([1-b[i]-c[i],b[i],c[i]])
        point=bary@self.p[i]; normal=unit(bary@self.n[i])
        if normal@out<.20:normal=out
        w=np.bincount(self.j[i].ravel(),(self.w[i]*bary[:,None]).ravel(),minlength=len(self.names))
        j=np.argsort(w)[-4:][::-1]; weight=w[j]/w[j].sum()
        return point,normal,j,weight


class Surface:
    def __init__(self):
        self.p=[];self.n=[];self.j=[];self.w=[];self.uv=[];self.col=[];self.faces=[]
    def vert(self,p,n,j,w,uv,tint):
        self.p.append(p);self.n.append(n);self.j.append(j);self.w.append(w);self.uv.append(uv);self.col.append(tint)
        return len(self.p)-1
    def tri(self,a,b,c):
        normal=np.array(self.n[a])+self.n[b]+self.n[c]
        geom=np.cross(np.array(self.p[b])-self.p[a],np.array(self.p[c])-self.p[a])
        self.faces.append((a,c,b) if geom@normal>0 else (a,b,c))
    def quad(self,a,b,c,d):
        self.tri(a,b,c);self.tri(a,c,d)
    def data(self):
        return {k:np.round(np.asarray(v),7).reshape(-1).tolist() for k,v in
                [('p',self.p),('n',self.n),('j',self.j),('w',self.w),('uv',self.uv),('col',self.col),('i',self.faces)]}


def edge(a):
    # A hand-cut oval with one flatter squared shoulder and a slightly rubbed
    # rag edge. It spans the elbow crease, but ends before the dress cuff.
    c,s=math.cos(a),math.sin(a)
    radius=1+.045*math.sin(3*a+.50)+.021*math.cos(5*a-.74)+.014*math.sin(9*a+.29)+.008*math.sin(19*a)
    return np.array([.052*math.copysign(abs(c)**.83,c),.037*math.copysign(abs(s)**.88,s)])*radius


def wool(sleeve):
    patch=Surface(); thread=Surface()
    def garment(q,depth):
        p,n,j,w=sleeve.hit(q)
        return p+depth*n,n,j,w
    def make(q,t):
        squash=.00028*math.sin(110*q[0]+80*q[1])
        depth=.00115+.00055*math.sin(math.pi*t)+squash+(.00064*math.exp(-((t-.953)/.034)**2))
        if t>.98:depth-=.00055*((t-.98)/.02)
        p,n,j,w=garment(q,depth)
        worn=1+.10*math.exp(-((t-.94)/.08)**2)-.085*max(0,(t-.98)/.02)
        return patch.vert(p,n,j,w,q/[.125,.090]+.5,[worn]*3)
    center=make(np.array([0.,0.]),0)
    previous=[center]*88
    for t in [.10,.23,.36,.49,.62,.74,.84,.90,.94,.965,.986,1.]:
        ring=[make(edge(i*TAU/88)*t,t) for i in range(88)]
        for k in range(88):
            kk=(k+1)%88
            if previous[k]==center:patch.tri(center,ring[k],ring[kk])
            else:patch.quad(previous[k],ring[k],ring[kk],previous[kk])
        previous=ring

    # Separate subdued strands enter one side of the edge and emerge from the
    # parent sleeve. Each end is sampled on the same wool/skeleton as the pad.
    def stitch(a,b,width,rise,tint):
        rows=[]
        for i in range(6):
            t=i/5; q=(1-t)*a+t*b
            p,n,j,w=garment(q,.0004+.0005*min(t,1-t)*2+rise*math.sin(math.pi*t))
            d=unit(garment(q+(b-a)*.008,.001)[0]-p+n*(.0004+.0005*min(t,1-t)*2+rise*math.sin(math.pi*t)-.001))
            across=unit(np.cross(n,d)); row=[];rad=width*(.42+.58*math.sin(math.pi*t))
            for s in range(5):
                ph=s*TAU/5;norm=unit(across*math.cos(ph)+n*.72*math.sin(ph))
                row.append(thread.vert(p+norm*rad,norm,j,w,[t,s/5.],np.asarray(tint)*(.95+.06*math.sin(t*12+.4))))
            if rows:
                for k in range(5):thread.quad(rows[-1][k],rows[-1][(k+1)%5],row[(k+1)%5],row[k])
            rows.append(row)
    rng=np.random.default_rng(1006)
    for k in range(49):
        a=TAU*(k+rng.uniform(-.15,.13))/49
        streak=np.array([.559,.469,.413])*(.89+rng.random()*.16)
        stitch(edge(a-.023)*rng.uniform(.927,.954),edge(a+.018)*rng.uniform(1.01,1.033),
               rng.uniform(.00044,.00062),rng.uniform(.00165,.00245),streak)
    for k in (7,8,9,29):
        a=TAU*k/49+.021
        stitch(edge(a-.02)*.91,edge(a+.025)*1.018,.00049,.0020,[.41,.32,.292])
    for a in (.42,.51,1.84,2.96,3.05,3.11,4.62,5.54):
        stitch(edge(a)*.985,edge(a+.020)*1.043,.00029,.00135,[.43,.345,.31])
    p,n,j,w=garment(np.array([0,0]),.0022)
    return patch,thread,p,j,w


def weave(directory):
    rng=np.random.default_rng(431)
    y,x=np.mgrid[:192,:256]
    # The remnant is cut on a slight bias so the old twill crosses Elna's sleeve.
    u=x+y*.28;v=y-x*.24
    warp=.5+.5*np.cos(u*TAU/3.8);weft=.5+.5*np.sin(v*TAU/4.5)
    over=np.cos((np.floor(u/3.8)-np.floor(v/4.5))*TAU/3)
    thread=np.where(over>0,warp*.8+weft*.2,weft*.77+warp*.23)
    wash=2.9*np.sin((x+.36*y)/19)+2*np.sin((y-.18*x)/12)+1.7*np.cos(y/24)
    nap=np.maximum(0,rng.normal(.0,1.,(192,256))-1.1)*4.
    shade=(thread-.49)*15+wash+rng.normal(0,2.,(192,256))+nap
    im=np.clip(np.array([109,83,81])+shade[...,None],0,255).astype('uint8')
    Image.fromarray(im).save(directory/'wool.png')
    gy,gx=np.gradient(thread);nn=np.stack([-gx*.40,-gy*.40,np.ones_like(gy)],axis=-1)
    nn/=np.linalg.norm(nn,axis=-1,keepdims=True)
    Image.fromarray(np.uint8((nn*.5+.5)*255)).save(directory/'nap.png')


def main():
    sleeve=Sleeve(); patch,thread,p,j,w=wool(sleeve)
    with tempfile.TemporaryDirectory(prefix='elna-mended-sleeve-') as tmp:
        directory=Path(tmp);weave(directory)
        data={'patch':patch.data(),'thread':thread.data(),'names':sleeve.names,'center':p.tolist(),'binds':j.tolist(),'weights':w.tolist()}
        (directory/'patch.json').write_text(json.dumps(data,separators=(',',':')))
        subprocess.run(['godot','--headless','--audio-driver','Dummy','--path',str(GAME),
                        '--script',str(SRC/'bake_patch.gd'),'--',str(directory)],check=True)


if __name__=='__main__':
    main()
