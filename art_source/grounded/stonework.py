"""Offline carpentry and stone dressing for the existing CollisionShape envelopes.

Dimensions are in metres, y up, Godot coordinates. No scene assembly at runtime.
Colour and occlusion samples live in the same vertex stream. Night, wetness,
and time of day are still lit by the zone rather than the bake.
"""
from pathlib import Path
from collections import defaultdict
from math import sin, cos, pi, tau, sqrt, atan2
from random import Random
import numpy as np
import json
import os
import struct
from functools import lru_cache

def v(x,y,z): return np.array([x,y,z],float)
X,Y,Z=np.eye(3)
def norm(x): return x/max(np.linalg.norm(x),1e-9)
@lru_cache(None)
def dye(s):
    return np.float64(list(bytes.fromhex(s)))
def pigment(c):return dye(c) if isinstance(c,str) else np.array(c)
def tone(c,a):return pigment(c)*a

class Yard:
    def __init__(self,seed=840):
        self.seed=seed
        self.rng=Random(seed)
        self.rand=self.rng.uniform
        self.plan=defaultdict(lambda:[[],[],[],[],[]])
        self.pos=v(0,0,0)
        self.basis=np.eye(3)
    def origin(self,point=(0,0,0),yaw=0):
        self.pos=np.array(point)
        t=yaw*pi/180
        self.basis=np.array([[cos(t),0,sin(t)],[0,1,0],[-sin(t),0,cos(t)]])
    def face(self,mat,points,out,color,ao=1.,uv=None,normals=None):
        pts=np.asarray(points)
        dp=pts[1:]-pts[0]
        n=norm(np.cross(dp[0],dp[1]))
        if n.dot(n)<.5:raise ValueError(points)
        if n.dot(out)<0:n=-n
        if uv is None:
            sx=norm(dp[0]); sy=norm(np.cross(n,sx))
            uv=(pts-pts[0])@np.array([sx,sy]).T
        a,b,c,t,idx=self.plan[mat]
        start=len(a)
        a.extend((pts@self.basis.T)+self.pos)
        b.extend(np.asarray(normals if normals is not None else [n]*len(pts))@self.basis.T)
        c.extend(np.broadcast_to(np.asarray(ao).reshape(-1,1)*pigment(color),(len(pts),3)))
        t.extend(uv)
        flip=np.cross(dp[0],dp[1]).dot(n)>0
        for i in range(1,len(pts)-1):
            idx.extend([start,start+i+1,start+i] if flip else [start,start+i,start+i+1])
    def beam(self,mat,start,end,width,depth,color,cut=.0,taper=1.,up=Y,endshade=(.86,1.),twist=0):
        """Mill a post, rafter, board or ashlar from a chamfered section."""
        a,b=np.array(start),np.array(end)
        d=norm(b-a)
        side=norm(np.cross(d,up if abs(up.dot(d))<.992 else Z))
        side=side*cos(twist)+np.cross(d,side)*sin(twist)
        top=norm(np.cross(side,d))
        w,h=width*.5,depth*.5
        q=min(cut,w*.75,h*.75)
        profile=[(-w+q,-h),(w-q,-h),(w,-h+q),(w,h-q),(w-q,h),(-w+q,h),(-w,h-q),(-w,-h+q)] if q else [(-w,-h),(w,-h),(w,h),(-w,h)]
        offsets=np.array([side*x+top*y for x,y in profile])
        for i,offset in enumerate(offsets):
            prev=offsets[i-1]
            mid=norm(offset+prev)
            ao=(.93+.07*mid[1])*np.array([*endshade,*reversed(endshade)])
            self.face(mat,(a+prev,b+prev*taper,b+offset*taper,a+offset),mid,color,ao)
        self.face(mat,a+offsets,-d,color,endshade[0]*.91)
        self.face(mat,b+offsets*taper,d,color,endshade[1]*.95)
    def box(self,mat,mid,size,color,cut=0.,fade=(1.,1.)):
        x,y,z=size
        a=np.array(mid)
        self.beam(mat,a-X*x*.5,a+X*x*.5,z,y,color,cut,endshade=fade)
    def spike(self,mat,a,b,r,tip,color,n=8,ao=(.73,1.),jitter=.0):
        a,b=np.array(a),np.array(b)
        d=norm(b-a)
        r0=norm(np.cross(d,Y if abs(d[1])<.995 else Z))
        r1=norm(np.cross(r0,d))
        spoke=[(r0*cos(t*tau/n)+r1*sin(t*tau/n))*(1+self.rand(-jitter,jitter) if jitter else 1) for t in range(n)]
        for i,p in enumerate(spoke):
            q=spoke[i-1]
            pts=[a+q*r,b+q*tip,b+p*tip,a+p*r]
            self.face(mat,pts,p+q,color,[ao[0],ao[1],ao[1],ao[0]])
        self.face(mat,[b+s*tip for s in spoke],d,color,ao[1])
        self.face(mat,[a+s*r for s in spoke],-d,color,ao[0])
    def pad(self,mid,width,depth,strength=.61,inner=.63):
        # Low, soft contact inscribed inside a support's footprint. Coloured
        # vertex alpha is used for this surface only. No extra per-pixel maps.
        for j in range(16):
            def pt(k,r):
                a=k*tau/16.
                return np.array(mid)+v(cos(a)*width*r,0,sin(a)*depth*r)
            self.face('contact',[mid,pt(j,inner),pt(j+1,inner)],Y,'ffffff',[strength,strength*.73,strength*.73])
            self.face('contact',[pt(j,inner),pt(j,1.),pt(j+1,1.),pt(j+1,inner)],Y,'ffffff',[strength*.73,0,0,strength*.73])
    def bake(self,tag,dest=None):
        dest=Path(dest or os.environ["AO_STUDIO"])/"join"
        dest.mkdir(parents=True,exist_ok=True)
        meta=[]
        with (dest/(tag+'.bin')).open('wb') as file:
            for material,(pos,norms,col,uv,tri) in self.plan.items():
                meta.append(dict(surface=material,count=len(pos),indices=len(tri)))
                for a in (pos,norms,uv):
                    assert np.isfinite(a).all()
                    file.write(np.round(a,5).astype('<f4').tobytes())
                colors=np.uint8(np.rint(np.clip(col,0,255)))
                if material=="contact":
                    colors=np.column_stack([np.tile([23,19,29],(len(col),1)),colors[:,0]])
                else:
                    colors=np.column_stack([colors,np.full(len(col),255)])
                file.write(colors.astype("u1").tobytes());file.write(np.asarray(tri,dtype='<i4').tobytes())
        (dest/(tag+'.json')).write_text(json.dumps(meta),"utf-8")
        print(tag, sum(x['indices'] for x in meta)//3,'triangles',len(meta),'surfaces')
