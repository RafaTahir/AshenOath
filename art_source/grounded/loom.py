"""Small surface and curve operations used by the Ashen Oath Blender masters.
Input millimetres in Godot's bind basis. Colours are specified as sRGB.
"""
from math import pi,sin,cos,exp,sqrt
import numpy as np
from bind_body import unit,ramp
tau=2*pi

def srgb(value):
    if isinstance(value,str):
        return np.array(list(bytes.fromhex(value)),float)/255
    return np.array(value,float)

def cubic(points,steps):
    row=np.array(points,float)
    if steps<2:return row
    p=np.concatenate([row[0:1],row,row[-1:]],axis=0)
    parts=[]
    for i in range(1,len(p)-2):
        a,b,c,d=p[i-1:i+3]
        for t in np.arange(steps)/steps:
            parts.append(b+0.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
    return np.array([*parts,p[-2]])

def tint(color,strength):
    return np.clip(srgb(color)*strength,0,1)

class Layer:
    def __init__(self,name,kind='cloth'):
        self.name=name
        self.kind=kind
        self.v=[]
        self.t=[]
        self.c=[]
        self.bind=[]
        self.uv=[]
    def vertex(self,v,c,weight):
        n=len(self.v)
        self.v.append(v)
        self.c.append(srgb(c))
        self.uv.append([(v[0]+v[2]*.32)/81.,(v[1]-v[2]*.4)/81.])
        self.bind.append(weight)
        return n
    def rows(self,grid,closed=True,reverse=False):
        for a,b in zip(grid,grid[1:]):
            for j in range(0 if closed else 1,len(a)):
                f=(a[j-1],b[j-1],b[j])
                g=(b[j],a[j],a[j-1])
                self.t.extend([f[::-1],g[::-1]] if reverse else [f,g])
    def line(self,p,r,c,bind,steps=2,n=6,squash=1,ref=None,rough=0.,close=True):
        # Rotation-minimising frame. The first elliptical radius points to ref.
        pts=np.array(p,float)
        rad=np.broadcast_to(r,(len(pts),))
        mat=cubic(np.column_stack([pts,rad]),steps)
        pts=mat[:,:3]
        rad=np.maximum(0.055,mat[:,3])
        direction=unit(np.gradient(pts,axis=0))
        if ref is None:
            choices=np.eye(3)
            ref=choices[np.argmin(abs(choices@direction[0]))]
        x=np.array(ref,float)
        rows=[]
        cc=srgb(c)
        travel=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]
        for i,pos in enumerate(pts):
            z=direction[i]
            y=unit(np.cross(z,x))
            if np.linalg.norm(y)<.1:
                y=unit(np.cross(z,np.eye(3)[np.argmin(np.abs(z))]))
            x=unit(np.cross(y,z))
            ring=[]
            w=bind(pos,i/(len(pts)-1)) if callable(bind) else bind
            for j in range(n):
                a=tau*j/n
                offset=(x*cos(a)+y*sin(a)*squash)*rad[i]*(1+rough*.32*cos(a*3+.8*i))
                ring.append(self.vertex(pos+offset,cc*(1+rough*cos(a*3+.4*i)),w))
                if self.kind=='hair':self.uv[-1]=(j/n,travel[i]/70.)
            rows.append(ring)
        self.rows(rows,True,True)
        if close:
            for row in (rows[0][::-1],rows[-1]):
                for j in range(2,n):self.t.append([row[0],row[j-1],row[j]])
    def oval(self,p,r,c,bind,n=10,m=6,rotate=None,variation=.09):
        origin=np.array(p,float)
        size=np.array(r,float)
        rows=[]
        for j in range(m+1):
            lat=pi*((j+.02)/(m+.04)-.5)
            row=[]
            for i in range(n):
                u=tau*i/n
                offset=size*np.array([cos(lat)*sin(u),sin(lat),cos(lat)*cos(u)])
                v=origin+(offset if rotate is None else rotate@offset)
                row.append(self.vertex(v,tint(c,1+variation*sin(lat)),bind))
            rows.append(row)
        self.rows(rows,True,True)
    def band(self,levels,c,bind,n=24,shade=None,contour=None):
        # Each level gives y, radii x and z, then centre z and centre x.
        rows=[]
        for j,row in enumerate(levels):
            y,rx,rz,cz,cx=list(row)+[0]*(5-len(row))
            w=j/(len(levels)-1)
            ring=[]
            for i in range(n):
                a=tau*i/n
                pos=np.array([cx+rx*sin(a),y,cz+rz*cos(a)])
                if contour:pos=contour(pos,a,w)
                color=shade(a,w,c) if shade else c
                weight=bind(pos,w) if callable(bind) else bind
                ring.append(self.vertex(pos,color,weight))
            rows.append(ring)
        self.rows(rows,True,levels[-1][0]>levels[0][0])
    def array(self):return np.array(self.v,dtype='<f4')*.001

class Fitting:
    def __init__(self,body):
        self.actor=body
        self.layers=[]
    def add(self,*args):
        piece=Layer(*args)
        self.layers.append(piece)
        return piece
    def bone(self,fragment):
        for name in self.actor.bind:
            if fragment.lower()==name.lower():return name
        raise KeyError((self.actor.id,fragment))

class Foreground:
    """Project a trim or a hair root onto the actual deformed skin, in mm."""
    def __init__(self,p):
        faces=p.v[p.tri].astype(float)*1000
        a,b,c=faces[:,0,:],faces[:,1,:],faces[:,2,:]
        self.a=a
        self.e=b-a
        self.f=c-a
        self.area=(self.e[:,0]*self.f[:,1]-self.f[:,0]*self.e[:,1])
        self.area[abs(self.area)<.0001]=np.nan
    def __call__(self,x,y,default=-1000):
        u,v=x-self.a[:,0],y-self.a[:,1]
        s=(self.f[:,1]*u-self.f[:,0]*v)/self.area
        t=(self.e[:,0]*v-self.e[:,1]*u)/self.area
        ids=(s>=-1e-4)&(t>=-1e-4)&(s+t<=1.0001)
        if not ids.any():return default
        return float((self.a[ids,2]+self.e[ids,2]*s[ids]+self.f[ids,2]*t[ids]).max())
