"""Fit a triangle of washed linen to Nessa's original C11 crown and braid.

The original narrow headband remains the keeper of the front fold. Only
the upper cloth, its rolled hem and the tied ends are added to the live head.
Run with the repository's Mint art Python.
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
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl

V=np.asarray
TAU=math.tau
UP=V([0.,1.,0.])
SIDE=V([1.,0.,0.])
FRONT=V([0.,0.,1.])


def unit(p):
    p=V(p,float)
    return p/max(np.linalg.norm(p),1e-10)


def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


class Crown:
    def __init__(self):
        docpath=GAME/"assets_external/design_pack_v1/humans/C11_Nessa.glb"
        _,doc,b=gl._read(docpath)
        mesh=next(node["mesh"] for node in doc["nodes"] if node["name"]=="C11_MotionFittedAssembly")
        triangles=[]
        for part in doc["meshes"][mesh]["primitives"]:
            name=doc["materials"][part["material"]]["name"]
            if name not in ("Nessa_C11_PrivateAnatomyAtlas","Nessa_C11_AuthoredClothesAtlas"):continue
            pts=V(gl._accessor(doc,b,part["attributes"]["POSITION"]))
            tri=V(gl._accessor(doc,b,part["indices"])).reshape(-1,3)
            inside=(np.abs(pts[:,0])<.135)&(pts[:,1]>1.553)
            triangles.extend(pts[tri[inside[tri].all(axis=1)]])
        self.center=V([0.,1.686,-.0135])
        faces=V(triangles)
        self.a=faces[:,0];self.e=faces[:,1]-self.a;self.f=faces[:,2]-self.a
        self.offset=self.center-self.a
        self.cross=np.cross(self.offset,self.e)
        self.cache={}

    def ray(self,angle,theta):
        cache=(round(float(angle%TAU),6),round(float(theta),6))
        if cache in self.cache:return self.cache[cache]
        ray=V([math.sin(theta)*math.sin(angle),math.cos(theta),math.sin(theta)*math.cos(angle)])
        h=np.cross(ray,self.f)
        det=np.sum(self.e*h,axis=1)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1e-10)
        u=np.sum(self.offset*h,axis=1)*inv
        v=np.sum(self.cross*ray,axis=1)*inv
        t=np.sum(self.cross*self.f,axis=1)*inv
        hits=t[(u>=-1e-7)&(v>=-1e-7)&(u+v<=1.0000001)&(t>0)&(np.abs(det)>1e-10)]
        if len(hits)==0:raise ValueError(f"Missing surface of Nessa's own head at {cache}")
        seat=self.center+ray*(float(hits.max())+.0015)
        self.cache[cache]=(seat,ray)
        return seat,ray


class Cloth:
    def __init__(self):
        self.p=[];self.uv=[];self.tint=[];self.faces=[]

    def panel(self,rows,uvs,colors,reverse=False):
        a=len(self.p);h=len(rows);w=len(rows[0])
        self.p.extend(V(rows).reshape(-1,3));self.uv.extend(V(uvs).reshape(-1,2));self.tint.extend(V(colors).reshape(-1,3))
        for i in range(h-1):
            for j in range(w-1):
                k=a+i*w+j
                # Crown panels and hand-sewn edges can turn back into view.
                t=[(k,k+w,k+w+1),(k,k+w+1,k+1)]
                self.faces.extend([v[::-1] for v in t] if reverse else t)

    def cord(self,path,radii,col,flatten=.68,sides=6):
        rows=[];tex=[];shade=[]
        for i,p in enumerate(path):
            along=unit(V(path[min(len(path)-1,i+1)])-V(path[max(0,i-1)]))
            a=unit(np.cross(along,FRONT if abs(along@FRONT)<.86 else UP));b=unit(np.cross(along,a))
            row=[];uv=[];c=[]
            for angle in np.linspace(0,TAU,sides+1):
                row.append(p+(a*math.cos(angle)+b*flatten*math.sin(angle))*radii[i])
                uv.append((angle/TAU*.19,i*.018));c.append(V(col)*(.91+.09*math.cos(angle)))
            rows.append(row);tex.append(uv);shade.append(c)
        self.panel(rows,tex,shade)

    def payload(self):
        pos=V(self.p);faces=V(self.faces);a,b,c=pos[faces].transpose(1,0,2)
        normals=np.zeros_like(pos);area=np.cross(b-a,c-a)
        for i in range(3):np.add.at(normals,faces[:,i],area)
        normals/=np.maximum(1e-12,np.linalg.norm(normals,axis=1))[:,None]
        return {"p":pos.round(7).tolist(),"n":normals.round(6).tolist(),"uv":V(self.uv).round(5).tolist(),
                "color":V(self.tint).round(5).tolist(),"tri":faces.tolist()}


def make(crown):
    textile=Cloth()
    # A rolled straight edge at the forehead gives way to the diagonal bias at
    # the temples. The triangular point descends at the back between the ties.
    def limit(a):
        front=max(0.,math.cos(a));back=max(0.,-math.cos(a))
        temple=math.sin(a)**2
        return .925+.48*temple+.94*back**1.40+.095*math.sin(a+.21)*temple-.035*front

    def drape(a,t):
        theta=.012+(limit(a)-.012)*t
        p,n=crown.ray(a,theta)
        back=(1.-math.cos(a))*.5
        # Broad shallow ridges compressed around the real crown braid, and
        # narrower tucks that fan from the single side of the tie.
        easing=math.sin(t*math.pi*.77)**1.4
        bias=a+.27*math.sin(theta)*math.cos(a+.12)
        fluted=.0037*back*math.cos(6*bias+1.9*t)+.0020*math.cos(4*bias-.7*t)
        ridge=.0025*max(0.,math.cos(9*a+4.3*t+.55))**5 * (.3+.7*back)
        ease=.0025+.0031*(1.-t)+easing*(fluted+ridge+.0017)+.0026*back*t
        p=p+n*ease+V([-.0018*math.sin(t*math.pi),.0025*(1.-t)**2,-.0018*back*t])
        warp=1.+.016*math.cos(4*bias-.7*t)+.038*back*math.cos(6*bias+1.9*t)
        return p,n,warp

    angles=np.linspace(-math.pi,math.pi,71)
    levels=np.r_[np.linspace(.0,.90,21),.93,.955,.978,.994,1.]
    rows=[];uv=[];color=[]
    for t in levels:
        pts=[];tex=[];cols=[]
        for a in angles:
            p,n,g=drape(a,t)
            pts.append(p)
            # A single unbleached square folded on its bias. The weave crosses
            # the ties at a different angle to the hand-rolled lower edge.
            tex.append([(p[0]+.62*p[2])*4.8 + .26,(p[2]-.42*p[0]-.32*p[1])*4.8+3.2])
            col=V([.95,.936,.872])*g*(1.-.048*smooth(.82,.977,t))
            cols.append(col)
        rows.append(pts);uv.append(tex);color.append(cols)
    textile.panel(rows,uv,color)
    # Roll the raw diagonal edge under. At the front this overlaps the top
    # of the existing cord-like narrow band without replacing or shading it.
    rows=[];uv=[];color=[]
    for pull,lift in ((-.023,.0),(-.017,.0013),(-.009,.0020),(.002,.0011),(.006,-.0006)):
        r=[];u=[];c=[]
        for a in angles:
            p,n,g=drape(a,1.+pull)
            r.append(p+n*lift);u.append([a*.33,2.+pull*3.])
            c.append(V([.887,.865,.780])*g*(1+.058*lift/.002))
        rows.append(r);uv.append(u);color.append(c)
    textile.panel(rows,uv,color)
    # The working knot rests against the actual rear hair below one ear.
    knot_angle=-2.46
    knot,normal,_=drape(knot_angle,.995)
    normal=unit(V([normal[0],-.035,normal[2]]))
    lateral=unit(np.cross(UP,normal))
    knot=knot+normal*.003
    for handed in (-1,1):
        path=[]
        for t in np.linspace(0,1,15):
            path.append(knot+lateral*((t-.5)*.037)+UP*(handed*(t-.5)*.018+.001*math.sin(t*math.pi))+
                        normal*(.003+.0077*math.sin(t*math.pi)))
        textile.cord(path,[.002+.0039*math.sin(t*math.pi)**.77 for t in np.linspace(0,1,15)],[.87,.83,.71],.64,8)
        # A tapered triangular tail doubles over once, with a thicker rolled
        # edge on one of its sides. Unequal lengths break the rear outline.
        ends=[];tex=[];shades=[];rolled=[]
        length=.052 if handed<0 else .074
        for t in np.linspace(0,1,15):
            base=knot+normal*(.001+.013*math.sin(t*math.pi*.82))+lateral*handed*(.005+.023*t+.011*math.sin(t*math.pi)) \
                    +UP*(.004-length*t+.006*math.sin(t*math.pi*1.4))
            width=.004+.010*math.sin(t*math.pi*.91)**.8
            if t>.69:width*=max(.066,(1.-t)/.31)
            r=[];u=[];c=[]
            for s in np.linspace(-1.,1.,7):
                r.append(base+lateral*(width*s)+normal*(.0026*math.cos(math.pi*s+.8*handed+2*t)*math.sin(t*math.pi)))
                u.append([t*.48+s*.07,s*.095-t*.2])
                c.append(V([.884,.85,.758])*(.94+.075*math.cos(math.pi*s+.8*handed+2*t)))
            rolled.append(r[0]);ends.append(r);tex.append(u);shades.append(c)
        textile.panel(ends,tex,shades)
        textile.cord(rolled,[.00045+.00027*math.sin(t*math.pi) for t in np.linspace(0,1,15)],[.81,.77,.67],.65,5)
    return textile


def weave(path):
    rng=np.random.default_rng(11236)
    n=192;y,x=np.mgrid[0:n,0:n]
    # Periodic plain weave, a few yarn slubs and a fine irregularity in the
    # spun flax. No symbol or decorative bake-shop branding.
    warp=2*np.pi*(x/n*26+.045*np.sin(2*np.pi*y/n*3))
    weft=2*np.pi*(y/n*23+.060*np.sin(2*np.pi*x/n*4))
    crossed=np.sin(warp/2)*np.sin(weft/2)>0
    cloth=np.where(crossed,.65*np.cos(warp)+.19*np.cos(weft),.18*np.cos(warp)+.66*np.cos(weft))
    slub=np.maximum(0,np.cos(2*np.pi*x/n*6+.3*np.sin(2*np.pi*y/n)))**26
    value=3.3*cloth+1.8*slub+1.2*rng.normal(0,1,(n,n))
    Image.fromarray(np.uint8(np.clip(V([225,218,196])[None,None,:]+value[:,:,None],0,255))).save(path)


def main():
    garment=make(Crown())
    with tempfile.TemporaryDirectory(prefix="nessas-working-linen-") as temp:
        folder=Path(temp)
        weave(folder/"linen.png")
        (folder/"cut.json").write_text(json.dumps(garment.payload(),separators=(",",":")))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_kerchief.gd"),"--",str(folder)],check=True)

if __name__=="__main__":main()
