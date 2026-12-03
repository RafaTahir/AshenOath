"""A clipped horseshoe around Tor's bare crown and the iron caught in his hair.

Use the Mint art Python, with Godot on PATH. The contact mesh is C04's genuine
private anatomy. Its existing silver beard, eyebrows and ear geometry stay on
their original surfaces. No finished character atlas is changed.
"""
import json
import math
from pathlib import Path
import struct
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageDraw

HERE=Path(__file__).resolve().parent
GAME=HERE.parents[1]/'outputs/AshenOathTheRoadBetweenCrowns'
DONOR=GAME/'assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb'
TAU=math.tau
FRONT_EDGE=1.018
BIN=.007


def unit(v):
    return v/max(float(np.linalg.norm(v)),1.e-12)


def ease(start,stop,x):
    f=np.clip((x-start)/(stop-start),0.,1.)
    return f*f*(3.-2.*f)


def hairline(angle):
    # +Z points out through the face. Recede above the ear, then drop down
    # behind it to the nape. The sides open upwards and never cross the crown.
    a=abs(angle)
    near_ear=ease(1.22,1.47,a)*(1-ease(1.88,2.25,a))
    behind=ease(1.83,2.63,a)
    sideburn=np.exp(-((a-1.15)/.104)**2)
    low=1.681+.047*near_ear-.056*behind-.016*sideburn
    high=1.725+.035*ease(1.04,1.60,a)-.022*ease(1.93,3.04,a)
    high+=.0023*math.sin(4.7*angle+.25)+.0012*math.sin(10*angle)
    low+=.0016*math.cos(6.1*angle+.75)
    return low,high


class Head:
    def __init__(self):
        blob=DONOR.read_bytes(); length=struct.unpack_from('<I',blob,12)[0]
        self.doc=json.loads(blob[20:20+length]); self.binary=blob[28+length:]
        skin=self.doc['skins'][0]
        self.names=[self.doc['nodes'][node]['name'] for node in skin['joints']]
        src=next(part for m in self.doc['meshes'] for part in m['primitives']
                 if self.doc['materials'][part['material']]['name']=='Blacksmith_Tor_C04_PrivateAnatomyAtlas')
        a=src['attributes'];tri=self.arr(src['indices']).reshape(-1,3);p=self.arr(a['POSITION'])
        p3=p[tri]
        keep=(p3[:,:,1].max(axis=1)>1.606)&(p3[:,:,1].min(axis=1)<1.781)&np.all(abs(p3[:,:,0])<.141,axis=1)
        tri=tri[keep];self.p=p[tri];self.n=self.arr(a['NORMAL'])[tri]
        self.j=self.arr(a['JOINTS_0'])[tri];self.w=self.arr(a['WEIGHTS_0'])[tri]
        self.ab=self.p[:,1]-self.p[:,0];self.ac=self.p[:,2]-self.p[:,0]
        self.bands={}
        for i in range(math.floor(1.60/BIN),math.ceil(1.79/BIN)+1):
            self.bands[i]=np.flatnonzero((self.p[:,:,1].max(axis=1)>=i*BIN)&(self.p[:,:,1].min(axis=1)<=(i+1)*BIN))
    def arr(self,key):
        a=self.doc['accessors'][key]; v=self.doc['bufferViews'][a['bufferView']]
        dt=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']])
        dim={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        return np.ndarray((a['count'],dim),dtype=dt,buffer=self.binary,
                          offset=v.get('byteOffset',0)+a.get('byteOffset',0),
                          strides=(v.get('byteStride',dim*dt.itemsize),dt.itemsize))
    def sample(self,angle,y):
        ids=self.bands[math.floor(y/BIN)]
        origin=np.array([0.,y,-.019]);rad=np.array([math.sin(angle),0.,math.cos(angle)])
        e1,e2=self.ab[ids],self.ac[ids]
        h=np.cross(rad,e2);det=(h*e1).sum(1)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1e-11)
        s=origin-self.p[ids,0];u=(s*h).sum(1)*inv;q=np.cross(s,e1);v=(q@rad)*inv
        along=(e2*q).sum(1)*inv
        ok=(u>=-.00005)&(v>=-.00005)&(u+v<=1.00005)&(along>.034)&(along<.155)
        if not ok.any(): raise ValueError(f'C04 skull has no support at {angle:.4f}, {y:.4f}')
        k=np.argmax(np.where(ok,along,-1.)); i=ids[k]
        bary=np.array([1.-u[k]-v[k],u[k],v[k]])
        normal=unit(bary@self.n[i])
        if normal@rad<0:normal=-normal
        bones=np.bincount(self.j[i].ravel(),(self.w[i]*bary[:,None]).ravel(),minlength=len(self.names))
        j=np.argsort(bones)[-4:][::-1];w=np.maximum(0,bones[j]);w/=w.sum()
        return bary@self.p[i],normal,j,w


class Surface:
    def __init__(self):
        self.p=[];self.n=[];self.j=[];self.w=[];self.col=[];self.uv=[];self.faces=[]
    def vert(self,point,normal,j,w,col,uv=(0,0)):
        i=len(self.p);self.p.append(point);self.n.append(normal);self.j.append(j);self.w.append(w)
        self.col.append(col);self.uv.append(uv);return i
    def tri(self,a,b,c,normal):
        if np.cross(self.p[b]-self.p[a],self.p[c]-self.p[a])@normal>0:b,c=c,b
        self.faces.append((a,b,c))
    def quad(self,a,b,c,d,normal):
        self.tri(a,b,c,normal);self.tri(a,c,d,normal)
    def data(self):
        return {key:np.round(np.array(values),7).ravel().tolist() for key,values in
                [('p',self.p),('n',self.n),('j',self.j),('w',self.w),('uv',self.uv),('color',self.col),('i',self.faces)]}


def chart(head):
    mesh=Surface();last=None
    for ix,u in enumerate(np.linspace(0.,1.,143)):
        theta=FRONT_EDGE+u*(TAU-2*FRONT_EDGE)
        a=theta if theta<=math.pi else theta-TAU
        lo,hi=hairline(a)
        # Narrow the emerging temple tip to a rounded point. The separating
        # ear flange lies BELOW lo along the wide central part of the chart.
        tip=ease(0.,.037,min(u,1.-u))
        mid=lo+(hi-lo)*.61
        lo=mid+(lo-mid)*(.32+.68*tip);hi=mid+(hi-mid)*(.32+.68*tip)
        row=[]
        for k,t in enumerate(np.linspace(0,1,21)):
            p,n,j,w=head.sample(a,lo*(1-t)+hi*t)
            row.append(mesh.vert(p+n*.00066,n,j,w,[1,1,1],[u,1.-t]))
            if last and k:mesh.quad(last[k-1],row[k-1],row[k],last[k],n)
        last=row
    return mesh


def coat_map(tmp):
    # Millimetre-long scissor strokes. Keep transparent scalp between roots
    # and fade the first and last rows, even when the renderer uses mipmaps.
    rng=np.random.default_rng(411273)
    width,height=832,144
    y,x=np.mgrid[:height,:width];u=(x+.5)/width;v=(y+.5)/height
    cloud=np.cos(u*TAU*3+v*.58)+.60*np.sin(u*TAU*9-v*3)
    edge=ease(.004,.08,np.minimum(u,1-u))*ease(0,.15,v)*ease(0,.14,1-v)
    shade=cloud*3+2.2*np.sin(v*7+u*21)
    mat=np.zeros((height,width,4),np.uint8)
    mat[:,:,:3]=np.clip(np.array([63,54,48])+shade[:,:,None],0,255)
    mat[:,:,3]=np.uint8(np.clip((89+18*cloud+12*rng.random(v.shape))*edge,0,255))
    im=Image.fromarray(mat);ink=ImageDraw.Draw(im)
    for i in range(8200):
        xx=rng.uniform(0,width); yy=rng.uniform(0,height)
        u=xx/width; v=yy/height; temple=abs(2*u-1)**1.6
        light=rng.random()<.14+.19*temple
        col=np.array([112,106,98] if light else [51,46,43])+rng.uniform(-14,15)
        alpha=ease(0,.07,min(u,1-u))*ease(0,.13,min(v,1-v))
        alpha*=rng.uniform(140,230) if light else rng.uniform(132,219)
        toward=math.tanh((.5-u)*8)
        dx=toward*rng.uniform(1.,7.)*(.35+.65*temple)+rng.normal(0,1.)
        dy=rng.uniform(3.,11.)*(.88+.3*temple)
        ink.line([(xx,yy),(xx+dx*.32-.6*toward,yy+dy*.55),(xx+dx,yy+dy)],
                 fill=tuple(np.uint8(np.clip(col,0,255)))+(int(alpha),),width=2 if rng.random()<.18 else 1)
    im.save(tmp/'roots.png')


def stems(head):
    mesh=Surface();rng=np.random.default_rng(51273)
    for col in range(132):
        for row in range(12):
            u=(col+rng.uniform(.1,.9))/132
            t=(row+rng.uniform(.1,.9))/12
            theta=FRONT_EDGE+(TAU-2*FRONT_EDGE)*u
            a=theta if theta<=math.pi else theta-TAU
            low,high=hairline(a)
            if rng.random()>ease(.0,.055,min(u,1-u))*(.33+.67*ease(.0,.13,min(t,1.-t))):continue
            yy=(1-t)*low+t*high
            dr=rng.uniform(.0021,.0054)
            da=math.copysign(rng.uniform(.011,.049)*(.48+.52*abs(2*u-1)),a)
            cfg=[head.sample(a,yy),head.sample(a+.43*da,yy-.46*dr),head.sample(a+da,yy-dr)]
            p0,n0,j0,w0=cfg[0];pm,nm,jm,wm=cfg[1];pt,nt,jt,wt=cfg[2]
            across=unit(np.cross(nm,pt-p0))
            if np.linalg.norm(pt-p0)>.011:continue
            width=rng.uniform(.00035,.00090)
            lift=rng.uniform(.00065,.00145)
            grey=rng.random()<.12+.24*abs(2*u-1)**1.8
            tint=(np.array([119,113,105]) if grey else np.array([57,51,47]))+rng.uniform(-18,21)
            tint=np.clip(tint/255.,0,1)
            idx=[]
            for p,n,b,w,wide,up,c in [(p0,n0,j0,w0,-.39,.29,.71),(p0,n0,j0,w0,.39,.29,.71),
                                        (pm,nm,jm,wm,-.55,.50,.85),(pm,nm,jm,wm,0,1.,1.),
                                        (pm,nm,jm,wm,.55,.48,.91),(pt,nt,jt,wt,0,.42,1.04)]:
                idx.append(mesh.vert(p+across*wide*width+n*(.00058+up*lift),unit(n+across*wide*.54),b,w,tint*c))
            for face in ((0,1,3),(0,3,2),(1,4,3),(2,3,5),(3,4,5)):mesh.tri(*[idx[k] for k in face],nm)
    return mesh


def filings(head):
    mesh=Surface()
    # Placement is sparse; the larger near-temple curl reads in a three-quarter
    # view. Each folded face has a different rake and catches existing light.
    specs=[(1.245,.67,.0067,.00135,-.34,.55), (1.36,.43,.0041,.00085,.80,-.21),
           (1.68,.71,.0046,.0011,.19,.43), (2.52,.53,.0044,.0011,-.75,.25),
           (-1.29,.55,.0054,.00120,.62,-.37), (-2.15,.63,.0038,.0010,-.49,.34)]
    anchor=None
    for which,(a,t,long,wide,angle,tilt) in enumerate(specs):
        lo,hi=hairline(a);p,n,j,w=head.sample(a,lo+(hi-lo)*t)
        h=unit(np.cross([0,1,0],n));v=unit(np.cross(n,h))
        shaft=h*math.cos(angle)+v*math.sin(angle); transverse=unit(np.cross(n,shaft))
        path=[]
        for s,width,arc in [(-.50,.39,-.16),(-.19,.53,.10),(.11,.47,.30),(.33,.37,.06),(.50,.13,-.19)]:
            center=p+n*(.00195+arc*.0013)+shaft*s*long+transverse*.00055*math.sin((s+.20)*4)
            left=center-transverse*width*wide-n*tilt*wide*.26
            crest=center+transverse*.1*width*wide+n*wide*(.39 if which!=2 else .22)
            right=center+transverse*width*wide+n*tilt*wide*.35
            path.append((left,crest,right))
        for i in range(4):
            for k in (0,1):
                pts=[path[i][k],path[i+1][k],path[i+1][k+1],path[i][k+1]]
                normal=unit(np.cross(pts[1]-pts[0],pts[2]-pts[0]))
                if normal@n<0:normal=-normal
                c=(np.array([114,113,107]) if k==0 else np.array([86,81,73]))+(which%3-1)*4
                inds=[mesh.vert(q,normal,j,w,c/255.) for q in pts]
                mesh.quad(*inds,normal)
        if which==0:anchor=(path[2][1],j,w)
    return mesh,anchor


def main():
    head=Head();root=chart(head);hair=stems(head);metal,(p,j,w)=filings(head)
    with tempfile.TemporaryDirectory(prefix='tor-work-crop-') as location:
        tmp=Path(location);coat_map(tmp)
        data={'names':head.names,'roots':root.data(),'hair':hair.data(),'iron':metal.data(),
              'point':p.tolist(),'mark_j':j.tolist(),'mark_w':w.tolist()}
        (tmp/'hair.json').write_text(json.dumps(data,separators=(',',':')))
        subprocess.run(['godot','--headless','--audio-driver','Dummy','--path',str(GAME),
                        '--script',str(HERE/'bake_hair.gd'),'--',str(tmp)],check=True)


if __name__=='__main__':
    main()
