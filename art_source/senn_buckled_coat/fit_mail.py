"""Cut a narrow V of old mail into Captain Senn's existing buckled coat.

The two turned front edges reuse the actual C07 Ranger material and UVs at run time.
All mesh vertices take their weights from the underlying shipped coat triangles.
"""
from pathlib import Path
import math
import json
import subprocess
import sys
import tempfile
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT/"outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl


def unit(v):
    return v/max(float(np.linalg.norm(v)),1e-12)


class Coat:
    def __init__(self):
        _,doc,raw=gl._read(GAME/"assets_external/design_pack_v1/humans/C07_Captain_Senn.glb")
        node=next(n for n in doc["nodes"] if n.get("name")=="C07_MotionFittedAssembly")
        skin=doc["skins"][node["skin"]]
        self.names=[doc["nodes"][n]["name"] for n in skin["joints"]]
        part=next(m for m in doc["meshes"][node["mesh"]]["primitives"]
                  if doc["materials"][m["material"]]["name"]=="Captain_Senn_MI_Ranger")
        read=lambda k:np.asarray(gl._accessor(doc,raw,part["attributes"][k]))
        self.p,self.uv,self.j,self.w=[read(k) for k in ("POSITION","TEXCOORD_0","JOINTS_0","WEIGHTS_0")]
        faces=np.array(gl._accessor(doc,raw,part["indices"])).reshape(-1,3)
        # Keep the coat's actual outer cloth (the clasp and shoulder wraps
        # are independent islands of the same broad Ranger material).
        points,ids=np.unique(self.p.round(5),axis=0,return_inverse=True)
        parent=list(range(len(points)))
        def root(i):
            while i!=parent[i]:
                parent[i]=parent[parent[i]];i=parent[i]
            return i
        for a,b,c in ids[faces]:
            parent[root(a)]=root(b);parent[root(c)]=root(b)
        island=np.array([root(i) for i in ids])
        main=max(np.unique(island),key=lambda k:np.count_nonzero(island==k))
        faces=faces[island[faces[:,0]]==main]
        tri=self.p[faces]
        focus=(tri[:,:,1].max(1)>1.32)&(tri[:,:,1].min(1)<1.56)&(tri[:,:,2].max(1)>.003)
        self.tri=faces[focus]
        self.xyz=self.p[self.tri]
        self.a,b,c=self.xyz.transpose(1,0,2)
        self.u,self.v=b-self.a,c-self.a
        self.det=self.u[:,0]*self.v[:,1]-self.u[:,1]*self.v[:,0]
        self.safe=np.where(abs(self.det)>1e-12,self.det,1.)

    def surface(self,x,y):
        dx=x-self.a[:,0];dy=y-self.a[:,1]
        b=(dx*self.v[:,1]-dy*self.v[:,0])/self.safe
        c=(self.u[:,0]*dy-self.u[:,1]*dx)/self.safe
        valid=(b>=-.000001)&(c>=-.000001)&(b+c<=1.000001)&(abs(self.det)>1e-12)
        z=self.a[:,2]+b*self.u[:,2]+c*self.v[:,2]
        if not valid.any(): raise ValueError(f"No C07 coat at {x:.4f}, {y:.4f}")
        i=int(np.argmax(np.where(valid,z,-10)))
        bary=np.array([1.-b[i]-c[i],b[i],c[i]])
        face=self.tri[i]; normal=unit(np.cross(self.u[i],self.v[i]))
        if normal[2]<0: normal=-normal
        weights=np.bincount(self.j[face].astype(int).ravel(),
            (self.w[face]*bary[:,None]).ravel(),minlength=len(self.names))
        order=np.argsort(-weights)[:4]
        chosen=weights[order];chosen=np.maximum(0.,chosen);chosen/=chosen.sum()
        return np.array([x,y,z[i]]),normal,bary@self.uv[face],order.tolist(),chosen.tolist()


class Cut:
    def __init__(self):
        self.p=[];self.uv=[];self.j=[];self.w=[];self.i=[]

    def vertex(self,sample,offset,uv=None):
        p,n,original_uv,j,w=sample
        self.p.append(p+n*offset);self.uv.append(original_uv if uv is None else uv)
        self.j.extend(j);self.w.extend(w)
        return len(self.p)-1

    def grid(self,rows):
        for a,b in zip(rows,rows[1:]):
            for k in range(len(a)-1):
                self.i.extend(((a[k],a[k+1],b[k+1]),(a[k],b[k+1],b[k])))

    def out(self):
        p=np.asarray(self.p);tri=np.array(self.i)
        n=np.zeros_like(p);a,b,c=p[tri].transpose(1,0,2)
        crosses=np.cross(b-a,c-a)
        for j in range(3): np.add.at(n,tri[:,j],crosses)
        n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
        uv=np.asarray(self.uv);ua,ub,uc=uv[tri].transpose(1,0,2)
        du,dv=ub-ua,uc-ua
        det=du[:,0]*dv[:,1]-du[:,1]*dv[:,0]
        inv=np.where(np.abs(det)>1e-10,1./np.where(np.abs(det)>1e-10,det,1.),0.)
        t=((b-a)*dv[:,1,None]-(c-a)*du[:,1,None])*inv[:,None]
        bt=((c-a)*du[:,0,None]-(b-a)*dv[:,0,None])*inv[:,None]
        tangent=np.zeros_like(p);bitangent=np.zeros_like(p)
        for j in range(3):
            np.add.at(tangent,tri[:,j],t);np.add.at(bitangent,tri[:,j],bt)
        tangent-=n*(n*tangent).sum(1)[:,None]
        tangent/=np.maximum(np.linalg.norm(tangent,axis=1,keepdims=True),1e-12)
        flip=np.where((np.cross(n,tangent)*bitangent).sum(1)<0,-1.,1.)
        return dict(p=p.round(7).ravel().tolist(),n=n.round(7).ravel().tolist(),
            tan=np.column_stack((tangent,flip)).round(7).ravel().tolist(),
            uv=np.array(self.uv).round(7).ravel().tolist(),j=self.j,w=np.array(self.w).round(8).tolist(),
            i=tri[:,[0,2,1]].ravel().tolist())


def contour(v,u):
    # The existing short breast fastening is below this V and the cut oath
    # ribbon lies outside its right edge. Light grazes the raised coat faces.
    width=.010+.064*v**.84
    x=-.023*(1-v)+u*width
    y=1.351+.174*v+.009*abs(u)**1.8*v
    return x,y


def make_cut(coat):
    mail,cloth,iron=Cut(),Cut(),Cut()
    rows=[]
    for v in np.linspace(0,1,27):
        row=[]
        for u in np.linspace(-1,1,15):
            x,y=contour(v,u)
            sample=coat.surface(x,y)
            row.append(mail.vertex(sample,.00165+math.sin(math.pi*v)*.0009,
                (x/.033, (1.535-y)/.034)))
        rows.append(row)
    mail.grid(rows)
    # A rolled cut edge, a shallow concavity behind it, then the original
    # wool lies flat again. Map every row back to that row of the donor UV.
    for side in (-1,1):
        rows=[]
        for v in np.linspace(0,1,32):
            x,y=contour(v,side)
            row=[]
            for outward,depth in ((-.0024,.0044),(-.0006,.0065),(.0027,.0083),(.006,.0066),
                                  (.011,.0040),(.017,.0019),(.022,.00045)):
                taper=.55+.45*math.sin(math.pi*v)**.6
                xx=x+side*outward*taper
                row.append(cloth.vertex(coat.surface(xx,y),depth*taper))
            rows.append(row if side==1 else row[::-1])
        cloth.grid(rows)
    # A real turned row of mail rings follows the dipped neckline. These
    # loops have open centers and a shaded underside even in profile.
    for i,x in enumerate(np.linspace(-.065,.065,19)):
        y=1.525+.009*(abs(x)/.074)**1.8
        major=[]
        tilt=.55 if i%2 else -.55
        for a in np.linspace(0,math.tau,11):
            vx=.0038*math.cos(a)
            vy=.00185*math.sin(a)
            depth=.0017+.00083*math.sin(a)*math.sin(tilt)
            ring=[]
            for b in np.linspace(0,math.tau,6):
                wire=.00065
                xx=x+vx+wire*math.cos(b)*math.cos(a)
                yy=y+vy+wire*math.cos(b)*math.sin(a)
                ring.append(iron.vertex(coat.surface(xx,yy),depth+wire*math.sin(b),
                    (a/math.tau,b/math.tau)))
            major.append(ring)
        iron.grid(major[::-1])
    return [mail,cloth,iron]


def chain_tile(folder):
    # A four-in-one swatch. Alternating tilted rows pass over and under
    # one another. The same ring heights supply the albedo and normal maps.
    size=384
    grid=np.arange(size,dtype=float)+.5
    x,y=np.meshgrid(grid/(size/4),grid/(size/6))
    height=np.zeros_like(x);steel=np.zeros_like(x)
    tone=np.zeros_like(x)
    for row in range(-2,9):
        side=1 if row%2 else -1
        for col in range(-2,7):
            dx=x-(col+.5*(row%2))
            dy=y-row
            qx=(dx+.17*side*dy)/.576
            qy=dy/.706
            radial=np.hypot(qx,qy)
            rim=np.clip(1.-((radial-1.)/.172)**2,0,1)
            top=np.sqrt(rim)*.60+.56+.30*side*qx-.13*qy
            update=(rim>0)&(top>height)
            height[update]=top[update]
            steel[update]=1
            tone[update]=(.46+.32*np.sqrt(rim)+.13*side*qx-.11*qy
                +.045*math.sin((row%6)*2.3+(col%4)*1.7))[update]
    backing=.52+.05*np.cos(math.tau*x*5)*np.cos(math.tau*y*4)
    RGB=np.where(steel[:,:,None]>0,
        np.clip(tone[:,:,None]*np.array([136.,139.,138.])+[10,10,9],0,255),
        backing[:,:,None]*np.array([73.,72.,64.]))
    dx=(np.roll(height,1,1)-np.roll(height,-1,1))*4.0
    dy=(np.roll(height,-1,0)-np.roll(height,1,0))*3.2
    vec=np.dstack((dx,dy,np.ones_like(dx)));vec/=np.linalg.norm(vec,axis=2,keepdims=True)
    for name,values in [('iron',RGB),('relief',(vec*.5+.5)*255),
                        ('orm',np.dstack((np.full_like(steel,255.),220.-78.*steel,steel*174.)))]:
        im=Image.fromarray(np.uint8(np.clip(values,0,255)))
        im.resize((128,128),Image.Resampling.LANCZOS).save(folder/(name+'.png'))


def main():
    coat=Coat()
    parts=[cut.out() for cut in make_cut(coat)]
    occupied=sorted({j for part in parts for j,w in zip(part['j'],part['w']) if w>0})
    slots={n:i for i,n in enumerate(occupied)}
    for part in parts: part['j']=[slots.get(j,0) for j in part['j']]
    with tempfile.TemporaryDirectory(prefix="senn-coat-mail-") as temp:
        folder=Path(temp)
        (folder/'project.godot').write_text("config_version=5\n")
        (folder/'cook.gd').write_bytes((HERE/'bake_mail.gd').read_bytes())
        (folder/'garment.json').write_text(json.dumps(dict(parts=parts,bones=[coat.names[j] for j in occupied])))
        chain_tile(folder)
        out=GAME/'assets/characters/senn_mail_under_coat.res'
        subprocess.run(['godot','--headless','--audio-driver','Dummy','--path',temp,
            '--script','res://cook.gd','--',str(out)],check=True)


if __name__=="__main__":
    main()
