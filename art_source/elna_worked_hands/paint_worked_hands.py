"""Paint C05's existing hand UVs from the skinned finger joints, in metres.

Run with the AshenOath art Python and a temporary PNG destination.
Two packed charts preserve small left/right differences on the mirrored UVs.
Unrelated garment texels on the same native surface keep a neutral multiplier.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

GAME = Path(__file__).resolve().parents[2] / "outputs/AshenOathTheRoadBetweenCrowns"
MODEL = GAME / "assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
SIZE = np.array([768, 320])
LOW = np.array([.435, .070])
SPAN = np.array([.345, .140])
blob = MODEL.read_bytes()
length = struct.unpack_from("<I", blob, 12)[0]
gltf = json.loads(blob[20:20+length])
buffer = blob[28+length:]


def arrays(index):
    a = gltf["accessors"][index]
    view = gltf["bufferViews"][a["bufferView"]]
    dtype = {5121:"<u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]]
    dims = {"VEC2":2,"VEC3":3,"VEC4":4,"SCALAR":1,"MAT4":16}[a["type"]]
    stride = view.get("byteStride",dims*np.dtype(dtype).itemsize)
    return np.ndarray((a["count"],dims),dtype,buffer,
                      a.get("byteOffset",0)+view.get("byteOffset",0),(stride,np.dtype(dtype).itemsize))


def ease(a,b,x):
    t = np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


skin=gltf["skins"][0]
inverse=arrays(skin["inverseBindMatrices"])
rest={gltf["nodes"][bone]["name"]:np.linalg.inv(m.reshape(4,4).T)[:3,3]
      for bone,m in zip(skin["joints"],inverse)}
joints={}
tendons={}
for side in ("l","r"):
    joints[side]=[]
    tendons[side]=[]
    for digit,half_span in (("index",.009),("middle",.0097),("ring",.0082),("pinky",.0068),("thumb",.009)):
        chain=[]
        for j in range(1,5):
            name=f"{digit}_{j:02}"+("_leaf" if j==4 else "")+"_"+side
            p=rest[name][[0,2]].copy()
            p[0]=abs(p[0])
            chain.append(p.astype(float))
        for j in range(3):
            axis=chain[j+1]-chain[j]
            axis/=np.linalg.norm(axis)
            joints[side].append((chain[j],axis,half_span*(1.-j*.13),j,digit))
        if digit!="thumb":
            start=chain[0].copy()
            start[0]=.642
            start[1]=-.054+(chain[0][1]+.054)*.34
            tendons[side].append((start,chain[0]))
# Millimetre-scale, separate patches of warm pigment. No ring mark is painted.
spots={
    "l":[(.664,-.037,.0023),(.674,-.055,.0017),(.679,-.058,.0010),
         (.691,-.077,.0020),(.701,-.051,.0011),(.713,-.030,.0013),(.691,-.028,.0009)],
    "r":[(.655,-.058,.0014),(.671,-.032,.0020),(.683,-.037,.0012),
         (.687,-.069,.0025),(.684,-.073,.0009),(.701,-.052,.0011),(.706,-.023,.0015)]
}


def pigment(p,n,side):
    x=np.abs(p[:,0])
    z=p[:,2]
    face=ease(.13,.76,n[:,1])*ease(.639,.654,x)
    crease=np.zeros_like(x)
    tendon=np.zeros_like(x)
    for origin,axis,half,j,digit in joints[side]:
        dx=x-origin[0]; dz=z-origin[1]
        along=dx*axis[0]+dz*axis[1]
        across=(-dx*axis[1]+dz*axis[0])/half
        arc=.00155*across**2 + .00045*np.sin(across*3.5+(j+.3)*(1 if side=="l" else -1))
        peak=1.-ease(.60,1.12,np.abs(across))
        width=.00087 if j==0 else .00071
        main=np.exp(-((along-arc)/width)**2) * peak
        # Fine, shorter second crease is offset differently from digit to digit.
        offset=-.0028 if digit in ("index","ring") else .0025
        catch=(1.-ease(.39,.85,np.abs(across+.13))) * np.exp(-((along-arc-offset)/(.00069+.00009*j))**2)
        crease=np.maximum(crease,(.86*main+.45*catch)*(1. if j!=2 else .72))
    for a,b in tendons[side]:
        t=np.clip((x-a[0])/(b[0]-a[0]),0.,1.)
        path=a[1]+t*(b[1]-a[1])+.0025*np.sin(t*np.pi)
        envelope=ease(0.,.20,t)*(1.-ease(.72,1.,t))
        tendon=np.maximum(tendon,np.exp(-((z-path+.0027)/.0026)**2)*envelope)
    freckles=np.zeros_like(x)
    for cx,cz,r in spots[side]:
        dist=np.sqrt(((x-cx)/(r*1.18))**2+((z-cz)/r)**2)
        freckles=np.maximum(freckles,(1.-ease(.24,1.5,dist))*(.89+.11*np.cos((z-cz)*1600)))
    # The original albedo, normals and specular response remain underneath the
    # multiplication. A tendon reads from one soft edge, rather than a white line.
    factor=1.-face[:,None]*(crease[:,None]*[.14,.18,.20]+tendon[:,None]*[.070,.051,.045]+
                            freckles[:,None]*[.091,.157,.191])
    return np.clip(np.rint(factor*255.),0,255).astype(np.uint8)


material_id=next(i for i,m in enumerate(gltf["materials"]) if m["name"]=="Widow_Elna_MI_Peasant")
part=next(p for p in gltf["meshes"][0]["primitives"] if p["material"]==material_id)
a=part["attributes"]
pos=arrays(a["POSITION"]); normals=arrays(a["NORMAL"]); uv=arrays(a["TEXCOORD_0"])
pixels=(uv-LOW)*SIZE
indices=arrays(part["indices"]).reshape(-1,3)
page=np.full((2,SIZE[1],SIZE[0],3),255,dtype=np.uint8)
reserved=np.zeros((SIZE[1],SIZE[0]),dtype=bool)
for tri in indices:
    pts=pixels[tri]
    lo=np.maximum(np.floor(pts.min(axis=0)).astype(int),0)
    hi=np.minimum(np.ceil(pts.max(axis=0)).astype(int),SIZE-1)
    if np.any(lo>hi):
        continue
    ab,ac=pts[1:]-pts[0]
    det=ab[0]*ac[1]-ab[1]*ac[0]
    if abs(det)<1e-7:
        continue
    yy,xx=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
    sx=xx+.5-pts[0,0];sy=yy+.5-pts[0,1]
    v=(sx*ac[1]-sy*ac[0])/det
    w=(ab[0]*sy-ab[1]*sx)/det
    inside=(v>=-1e-6)&(w>=-1e-6)&(v+w<=1.000001)
    if not np.any(inside):
        continue
    xx=xx[inside];yy=yy[inside]
    corners=pos[tri]
    if np.max(np.abs(corners[:,0]))<.620 or np.min(np.abs(corners[:,0]))<.58:
        reserved[yy,xx]=True
        continue
    weights=np.stack((1.-v[inside]-w[inside],v[inside],w[inside]),axis=1)
    n=weights@normals[tri]
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-8)
    if np.max(n[:,1]) < .13:
        continue
    world=weights@corners
    # The mirrored source chart produces opposite tangent handedness on each
    # side. Skinning preserves this sign when the hands cross or turn over.
    winding=np.dot(np.cross(corners[1]-corners[0],corners[2]-corners[0]),normals[tri].sum(axis=0))
    chart=int(winding*det>0.)
    tone=pigment(world,n,"l" if corners[0,0]>0 else "r")
    page[chart,yy,xx]=np.minimum(page[chart,yy,xx],tone)
page[:,reserved]=255
Image.fromarray(np.concatenate((page[0],page[1]),axis=1)).save(sys.argv[1])
