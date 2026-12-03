"""Fit Greyfen road clay to Kael's native right boot and take its heel impression.

Run with the Mint art Python and Godot on PATH. The contact on the leather
and the print both use the same sole relief, clay field and iron-ochre palette.
"""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
DONOR = GAME / "assets_external/design_pack_v1/humans/P01_Kael.glb"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl

# Original last coordinate frame, X follows the axle of the heel, +Z the toes.
LOW_X, HIGH_X = -.148, -.031
LOW_Z, HIGH_Z = -.171, -.027
CENTER = np.array([-.090, -.0035, -.090])
FOCUS = np.array([-.118,.016,-.117])


def smooth(a,b,x):
    v=np.clip((x-a)/(b-a),0.,1.)
    return v*v*(3.-2*v)


def grain(x,z):
    q=np.sin(x*127.1+z*311.7)*43758.5453
    return q-np.floor(q)


def noise(x,z):
    a,b=np.floor(x),np.floor(z)
    u,v=smooth(0.,1.,x-a),smooth(0.,1.,z-b)
    return ((1-u)*grain(a,b)+u*grain(a+1,b))*(1-v)+((1-u)*grain(a,b+1)+u*grain(a+1,b+1))*v


def mud(p):
    x,y,z=p.T
    # On the outer quarter the soft clay has squeezed up over the welt,
    # then broken into two thinner smudges toward the heel breast.
    clay=noise(x*115.+y*58.,z*113.-y*23.)
    sand=noise(x*513.+y*314.,z*498.+y*287.)
    fines=noise(x*1010.-y*682.,z*951.+y*645.)
    outer=1.-smooth(-.132,-.072,x)
    back=1.-smooth(-.125,-.041,z)
    height=.008+.013*outer+.014*back+.0085*outer*noise(x*39,z*43)+.0065*(clay-.5)
    # An irregular drying line leaves two gaps in the wet rim. The leather
    # and the ridge between the stacked heel and quarter remain visible.
    tide=1.-smooth(height-.0047,height+.0009,y)
    rim=.16*np.exp(-((y-.026)/.0024)**2)*outer
    crescent=smooth(.15,.48,.61*outer+.57*back+.16*(clay-.5))
    toward_arch=1.-smooth(-.059,-.030,z+.005*(clay-.5))
    broken=np.clip(.70+.30*clay+.12*(sand-.5)-rim-.63*np.maximum(0.,.45-clay)*1.6,0.,1.)
    alpha=np.clip(tide*crescent*toward_arch*broken,0.,.96)
    dried=smooth(-.007,.0025,y-height)
    clumps=smooth(.55,.84,clay)*smooth(.38,.68,sand)*alpha
    color=np.array([76.,61.,46.])+np.stack([18*clay+9*dried,15*clay+9*dried,12*clay+7*dried],axis=-1)
    color+=(10*(sand-.5)+9*(fines-.5))[:,None]
    color+=np.array([8.,7.,5.])*clumps[:,None]
    return np.clip(color/255,0,1), alpha, .00014+.00118*clumps


class Boot:
    def __init__(self):
        _,doc,b=gl._read(DONOR)
        self.names=[doc["nodes"][v]["name"] for v in doc["skins"][0]["joints"]]
        p=next(p for p in doc["meshes"][0]["primitives"] if doc["materials"][p["material"]]["name"]=="Kael_MI_Peasant")
        def a(k):
            return np.asarray(gl._accessor(doc,b,p["attributes"][k]))
        self.v,self.n,self.j,self.w=a("POSITION"),a("NORMAL"),a("JOINTS_0").astype(int),a("WEIGHTS_0")
        self.w=self.w/np.maximum(self.w.sum(1,keepdims=True),1e-12)
        tri=np.asarray(gl._accessor(doc,b,p["indices"])).astype(int).reshape(-1,3)
        s=self.v[tri]
        self.heel=tri[(s[:,:,0].max(1)<-.024)&(s[:,:,1].min(1)<.049)&(s[:,:,2].min(1)<-.027)&(s[:,:,1].max(1)<.16)]

    def influence(self,tri,mix):
        out=np.zeros((len(mix),len(self.names)))
        for k in range(3):
            for source,weight in zip(self.j[tri[k]],self.w[tri[k]]):
                out[:,source]+=mix[:,k]*weight
        best=np.argsort(-out,axis=1)[:,:4]
        ws=np.take_along_axis(out,best,axis=1)
        return best,ws/np.maximum(ws.sum(1,keepdims=True),1e-9)

    def mount(self):
        vertices=[];directions=[];pigment=[];binds=[];weights=[];faces=[]
        nearest=(np.inf,None)
        for tri in self.heel:
            source=self.v[tri]
            lengths=np.linalg.norm(source-np.roll(source,1,axis=0),axis=1)
            count=min(41,max(2,math.ceil(lengths.max()/.0026)))
            uv=[]; rows=[]
            for row in range(count+1):
                rows.append([])
                for col in range(count-row+1):
                    rows[-1].append(len(uv))
                    uv.append([1-(row+col)/count,row/count,col/count])
            uv=np.asarray(uv); p=uv@source; ns=uv@self.n[tri]
            ns=ns/np.maximum(np.linalg.norm(ns,axis=1,keepdims=True),1.e-9)
            rgb,alpha,lift=mud(p)
            if alpha.max()<.018: continue
            inside=np.abs(np.sum(ns*np.array([-.72,.03,-.69]),axis=1)-1.)<.33
            distance=np.linalg.norm(p-FOCUS,axis=1)
            best=np.argmin(np.where(inside&(alpha>.32),distance,np.inf))
            if inside[best] and alpha[best]>.32 and distance[best]<nearest[0]:
                nearest=(distance[best],{"point":p[best].tolist(),"normal":ns[best].tolist(),
                    "samples":[[self.names[k],float(weight*uv[best,i]),self.v[v].tolist(),self.n[v].tolist()]
                    for i,v in enumerate(tri) for k,weight in zip(self.j[v],self.w[v]) if weight*uv[best,i]>.000001]})
            base=len(vertices); js,ws=self.influence(tri,uv)
            vertices.extend(p+ns*lift[:,None]);directions.extend(ns);binds.extend(js);weights.extend(ws);pigment.extend(np.c_[rgb,alpha])
            def face(a,b,c):
                if max(alpha[[a,b,c]])<.010: return
                if np.cross(p[b]-p[a],p[c]-p[a])@ns[a]>0.: b,c=c,b
                faces.extend((base+a,base+b,base+c))
            for i in range(count):
                for k in range(len(rows[i+1])):
                    face(rows[i][k],rows[i+1][k],rows[i][k+1])
                    if k+1<len(rows[i+1]): face(rows[i+1][k],rows[i+1][k+1],rows[i][k+1])
        used,ret=np.unique(np.asarray(faces),return_inverse=True)
        out={key:np.round(np.asarray(arr)[used],7).ravel().tolist() for key,arr in
             [("p",vertices),("n",directions),("c",pigment),("bind",binds),("w",weights)]}
        out["i"]=ret.tolist();out["names"]=self.names
        out["mark"]=nearest[1]
        if out["mark"] is None: raise RuntimeError("No mud contact on the native quarter.")
        return out

    def tread(self,width,height):
        x,z=np.meshgrid(LOW_X+(np.arange(width)+.5)/width*(HIGH_X-LOW_X),
                        HIGH_Z-(np.arange(height)+.5)/height*(HIGH_Z-LOW_Z))
        # Stamp the underside geometry at its actual pressure height. The
        # arch and the clean inner half never become a generic full bootprint.
        y=np.full(x.shape,np.inf)
        for idx in self.heel:
            a,b,c=self.v[idx]
            ab,ac=b-a,c-a
            det=ab[0]*ac[2]-ab[2]*ac[0]
            if abs(det)<1.e-10: continue
            v=((x-a[0])*ac[2]-(z-a[2])*ac[0])/det
            w=(ab[0]*(z-a[2])-ab[2]*(x-a[0]))/det
            at=a[1]+v*ab[1]+w*ac[1]
            valid=(v>=0)&(w>=0)&(v+w<=1)&(at<y)
            y[valid]=at[valid]
        p=np.stack((x,np.where(np.isfinite(y),y,.08),z),axis=-1).reshape(-1,3)
        rgb,paint,_=mud(p)
        floor=1-smooth(-.0028,.007,np.clip(y,-.01,.10))
        transfer=noise(x*212+z*50,z*248)*.60+noise(x*773,z*843)*.40
        pressed=paint.reshape(x.shape)*floor*smooth(.22,.60,transfer)*.83
        output=pressed.copy()
        # Only the edge rolls backward: a small broken swipe is visible past
        # the planted shoe. The broad part remains under the true heel.
        for distance in np.linspace(.001,.023,14):
            rows=round(distance/(HIGH_Z-LOW_Z)*height); cols=round(distance/(HIGH_X-LOW_X)*width*.15)
            if not rows: continue
            dragged=np.roll(pressed,(rows,-cols),axis=(0,1))
            dragged[:rows]=0.
            if cols: dragged[:,-cols:]=0.
            strands=smooth(.32,.76,noise((x+z*.12)*341,z*48)+.23*(transfer-.5))
            reach=1.-smooth(.001,.025,distance)
            output=np.maximum(output,dragged*strands*reach*.91)
        shade=rgb.reshape((*x.shape,3))*255-7+np.maximum(0.,transfer[...,None]-.55)*30
        image=np.dstack((shade,output*255))
        return Image.fromarray(np.uint8(np.clip(image,0,255)),"RGBA")


def main():
    boot=Boot()
    with tempfile.TemporaryDirectory(prefix="kael-bakery-mud-") as folder:
        path=Path(folder)
        art=boot.mount()
        print("Heel focus",art["mark"]["point"],"outward",art["mark"]["normal"],flush=True)
        art["foot"]=CENTER.tolist()
        art["print_rect"]=[LOW_X,HIGH_X,LOW_Z,HIGH_Z]
        # A point on the exposed outer, trailing contact rather than the
        # hidden middle of the footprint under Kael's still-planted sole.
        image=boot.tread(428,512)
        alpha=np.asarray(image)[:,:,3]; yy,xx=np.where(alpha>29)
        mm_z=HIGH_Z-(yy+.5)/512*(HIGH_Z-LOW_Z)
        mm_x=LOW_X+(xx+.5)/428*(HIGH_X-LOW_X)
        aim=np.argmin((mm_x+.105)**2+(mm_z+.146)**2)
        art["print_mark"]=[float(mm_x[aim]),0.,float(mm_z[aim])]
        image.save(path/"stamp.png")
        (path/"boot.json").write_text(json.dumps(art,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_boot.gd"),"--",str(path)],check=True)

if __name__=="__main__":
    main()
