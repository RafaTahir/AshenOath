"""Fit two native hands around one small loaf on the road out of Greyfen.

The supporting side of C02 is bare. P01's actual palm has a leather glove
with uncovered pads. Keep both materials and use those skins for contact.
"""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
GAME=ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
HUMANS=GAME/"assets_external/design_pack_v1/humans"
sys.path.insert(0,str(HERE.parent/"tor_weighs_the_wire"))
from fit_pinch import gl, turn, unit

X,Y,Z=np.eye(3)
A,B=.106,.083

def pack(a):
    return np.asarray(a).round(7).flatten().tolist()

def underside(r):
    return .005 + .006*np.minimum(r,1.)**3 + .011*np.clip((r-.81)/.19,0.,1.)**1.6

def frames(person,sign,suffix,angle):
    _,g,buf=gl._read(HUMANS/(person+".glb")); sk=g["skins"][0]
    names=[g["nodes"][n]["name"] for n in sk["joints"]]
    m=g["accessors"][sk["inverseBindMatrices"]];view=g["bufferViews"][m["bufferView"]]
    arr=np.frombuffer(buf,"<f4",count=m["count"]*16,offset=m.get("byteOffset",0)+view.get("byteOffset",0))
    rest=np.linalg.inv(arr.reshape(-1,4,4).transpose(0,2,1))[:,:3,3]
    parts=[]
    for mesh in g["meshes"]:
        for p in mesh["primitives"]:
            def attr(k): return np.asarray(gl._accessor(g,buf,p["attributes"][k]))
            pos=attr("POSITION")
            tri=np.asarray(gl._accessor(g,buf,p["indices"])).astype(int).reshape(-1,3)
            mask=(sign*pos[:,0]>.403)&(pos[:,1]>1.20)&(pos[:,1]<1.60)
            tri=tri[mask[tri].all(1)]
            if not len(tri):continue
            ids,inv=np.unique(tri,return_inverse=True)
            parts.append(dict(mat=g["materials"][p["material"]],p=pos[ids],n=attr("NORMAL")[ids],
                              j=attr("JOINTS_0")[ids].astype(int),w=attr("WEIGHTS_0")[ids],
                              uv=attr("TEXCOORD_0")[ids],tri=inv.reshape(-1,3)))
    basis=turn(Y*angle)@turn(X*math.pi)
    wrist=rest[names.index("hand_"+suffix)]
    center=wrist+np.array([sign*.076,-.020,0.])
    # The hands share the broad flat of the underside for a moment, but the
    # giver's fingers work on its far side and the hunter's on the near.
    at=np.array([-.040 if sign>0 else .039,0.,-.073 if sign>0 else .084])
    stages=[]
    for grip in (1.,.05):
        rot=np.repeat(np.eye(3)[None,:,:],len(names),axis=0);off=np.zeros((len(names),3))
        for finger,bend in (("thumb",.115),("index",.128),("middle",.178),("ring",.207),("pinky",.236)):
            r=np.eye(3);t=np.zeros(3)
            for i,share in enumerate((.74,1.,.71),1):
                slot=names.index(f"{finger}_0{i}_{suffix}")
                anchor=rest[slot]
                new=turn(-sign*Z*bend*share*grip)
                t=t+r@(anchor-new@anchor);r=r@new
                rot[slot],off[slot]=r,t
            leaf=names.index(f"{finger}_04_leaf_{suffix}"); rot[leaf],off[leaf]=r,t
        stage=[]; top=-np.inf;contact=None
        for part in parts:
            j,w=part["j"],part["w"]
            r=(rot[j]*w[:,:,None,None]).sum(1);t=(off[j]*w[:,:,None]).sum(1)
            v=(np.einsum("nij,nj->ni",r,part["p"])+t-center)@basis.T+at
            n=np.einsum("nij,nj->ni",r,part["n"])@basis.T
            n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1.e-9)
            rad=np.hypot(v[:,0]/A,v[:,2]/B)
            candidates=np.flatnonzero(rad<=.995)
            if len(candidates):
                gaps=v[candidates,1]-underside(rad[candidates])
                pick=np.argmax(gaps)
                if gaps[pick]>top:top=gaps[pick];contact=v[candidates[pick]].copy()
            stage.append([v,n])
        if not np.isfinite(top): raise RuntimeError(person+" hand misses the loaf")
        # Origin is the actual lowest bread envelope at the palms, not a
        # wrist-bone centre. The open pose can be held just clear on approach.
        lift=top
        if grip==1.: support_offset=lift
        for row in stage: row[0][:,1]-=support_offset
        contact[1]-=support_offset
        stages.append((stage,contact))
    return g,parts,stages

def texture(g,mat,key,uv,folder,name):
    info=mat.get("pbrMetallicRoughness",{}).get(key,{}) if key!="normalTexture" else mat.get(key,{})
    if "index" not in info:return ""
    uri=g["images"][g["textures"][info["index"]]["source"]]["uri"]
    with Image.open(HUMANS/uri) as raw:
        im=raw.convert("RGB")
        # Keep the original glove/skin atlas mapping, shrinking only texels
        # outside this arm's retained UV rectangle.
        lo,hi=uv
        x0=int(np.floor(lo[0]*im.width));y0=int(np.floor(lo[1]*im.height))
        x1=int(np.ceil(hi[0]*im.width));y1=int(np.ceil(hi[1]*im.height))
        im=im.crop((x0,y0,max(x1,x0+1),max(y1,y0+1)))
        im.thumbnail((640,640) if key=="baseColorTexture" else (384,384),Image.Resampling.LANCZOS)
        dest=name+'_'+key+'.png';im.save(folder/dest)
    return dest

def tangents(v,n,uv,tri):
    a,b,c=v[tri].transpose(1,0,2)
    a2,b2,c2=uv[tri].transpose(1,0,2)
    e,f=b-a,c-a;u,w=b2-a2,c2-a2
    det=u[:,0]*w[:,1]-u[:,1]*w[:,0]; inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-10)
    tx=(e*w[:,1,None]-f*u[:,1,None])*inv[:,None]
    ty=(f*u[:,0,None]-e*w[:,0,None])*inv[:,None]
    t=np.zeros_like(v);bt=np.zeros_like(v)
    for i in range(3):np.add.at(t,tri[:,i],tx);np.add.at(bt,tri[:,i],ty)
    t-=n*(t*n).sum(1)[:,None]
    t/=np.maximum(np.linalg.norm(t,axis=1,keepdims=True),1.e-9)
    handed=np.where((np.cross(n,t)*bt).sum(1)<0.,-1.,1.)
    return np.column_stack([t,handed])

def hand(folder,actor,sign,side,angle):
    g,parts,states=frames(actor,sign,side,angle);rows=[]
    for i,part in enumerate(parts):
        uv=part["uv"];lo=np.floor((uv.min(0)-.003)*512)/512;hi=np.ceil((uv.max(0)+.003)*512)/512
        lo=np.clip(lo,0.,1.);hi=np.clip(hi,0.,1.)
        if (uv.min(0)<-.001).any() or (uv.max(0)>1.001).any():lo,hi=np.zeros(2),np.ones(2)
        final_uv=(uv-lo)/np.maximum(hi-lo,1e-8)
        name=part["mat"]["name"]
        row={"name":name,"uv":pack(final_uv),"tri":part["tri"][:,[0,2,1]].ravel().tolist()}
        for key in ("baseColorTexture","normalTexture","metallicRoughnessTexture"):
            row[key]=texture(g,part["mat"],key,(lo,hi),folder,name)
        for k,(st,_) in enumerate(states):
            v,n=st[i];row["p"+str(k)]=pack(v);row["n"+str(k)]=pack(n)
            row["t"+str(k)]=pack(tangents(v,n,final_uv,part["tri"]))
        rows.append(row)
    return {"surfaces":rows,"support":pack(states[0][1])}

def dough():
    # A dense brown hearth crust, flattened on its baking stone, split by
    # two imperfect scores which open into paler flour-dusted lips.
    cols=96;rows=34
    rings=[]; colors=[]
    for side in range(2):
        steps=15 if side==0 else rows
        for j in range(0 if side==0 else 1,steps+1):
            u=j/steps
            r=.003+.997*u if side==0 else max(.003,math.cos(u*math.pi*.5))
            shell=[];tints=[]
            for k in range(cols):
                a=2*math.pi*k/cols;x=A*r*math.cos(a);z=B*r*math.sin(a)
                if side==0: h=underside(r)
                else: h=underside(1.)+.066*math.sin(u*math.pi*.5)**.73
                grain=.38*math.sin(x*970+z*281)+.36*math.sin(z*813+x*137)+.26*math.sin(x*1937-z*1051)
                scar=0.;lip=0.
                if side==1:
                    for lx,skew in ((-.038,.47),(.028,.55)):
                        cut=(x-lx-skew*z+.002*math.sin(z*81+lx*60))
                        ends=max(0.,1.-((z+(lx*.12))/.060)**4)
                        scar=max(scar,math.exp(-(cut/.0054)**2)*ends)
                        lip=max(lip,math.exp(-((cut+.0061)/.0031)**2)*ends)
                    h+=r*(1.-r)*.0034*math.cos(a*5+.78)+(.0007*grain+.0044*lip-.0046*scar)*min(1.,u*5.)
                    h+=.0026*x/A*(1-r*r)
                earth=np.array([.52,.309,.147]) if side else np.array([.39,.24,.127])
                blush=(.16*np.clip(1.-(r-.54)**2*3.,0,1)+.048*math.sin(2*a+.35))*side
                earth-=blush*np.array([.48,.61,.40])
                earth=earth*(1.-.77*scar)+np.array([.84,.67,.43])*.77*scar
                earth+=np.array([.13,.119,.095])*lip+np.array([.034,.030,.021])*grain
                shell.append((x,h,z));tints.append(earth.clip(.025,.98))
            rings.append(shell);colors.extend(tints)
    v=np.array(rings).reshape(-1,3); t=[]
    for j in range(len(rings)-1):
        for k in range(cols):
            a=j*cols+k;b=j*cols+(k+1)%cols;c=b+cols;d=a+cols
            t.extend([(a,d,b),(b,d,c)])
    # The lower rings progress outward and the upper rings inward. Their
    # right-handed face order points down and out, as on the baked crust.
    bottom,top=len(v),len(v)+1
    v=np.vstack([v,[0.,underside(0.),0.],[0.,.088,0.]])
    colors+= [colors[0],colors[-1]]
    last=(len(rings)-1)*cols
    for k in range(cols):
        j=(k+1)%cols;t.extend([(bottom,k,j),(top,last+j,last+k)])
    t=np.array(t);a,b,c=v[t].transpose(1,0,2);fn=np.cross(b-a,c-a)
    n=np.zeros_like(v)
    for i in range(3):np.add.at(n,t[:,i],fn)
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
    return {"p":pack(v),"n":pack(n),"color":pack(np.array(colors)),"tri":t[:,[0,2,1]].ravel().tolist()}

def main():
    with tempfile.TemporaryDirectory(prefix="greyfen-road-loaf-") as temp:
        folder=Path(temp)
        doc={"rook":hand(folder,"C02_Rook",1,"l",-.085),
             "kael":hand(folder,"P01_Kael",-1,"r",.075),"loaf":dough()}
        (folder/"loaf.json").write_text(json.dumps(doc,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_handoff.gd"),"--",str(folder)],check=True)
if __name__=="__main__":main()
