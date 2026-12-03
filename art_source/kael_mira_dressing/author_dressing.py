"""Fit Mira's two folded squares and later clean strip to Kael's left arm.

Run with Mint's art Python and Godot on PATH. The cut follows the native P01
ranger shirt between elbow and hunter bracer. The right hand is never sampled.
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
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf

TAU = math.tau
LINEN = np.array([189., 179., 150.])
UNDERFOLD = np.array([147., 138., 116.])
CLEAN = np.array([217., 207., 180.])


def unit(vector):
    return vector / np.maximum(1e-12, np.linalg.norm(vector, axis=-1, keepdims=True))


class Sleeve:
    def __init__(self, actor_file="P01_Kael.glb", body_name="P01_MotionFittedAssembly",
                 fabric_name="Kael_MI_Ranger", forearm_range=(0., .115)):
        path = GAME / "assets_external/design_pack_v1/humans" / actor_file
        _, doc, data = gltf._read(path)
        body = next(node for node in doc["nodes"] if node.get("name") == body_name)
        skin = doc["skins"][body["skin"]]
        self.names = [doc["nodes"][i]["name"] for i in skin["joints"]]
        matrices = doc["accessors"][skin["inverseBindMatrices"]]
        view = doc["bufferViews"][matrices["bufferView"]]
        inverse = np.ndarray((matrices["count"], 4, 4), np.dtype("<f4"), data,
                             matrices.get("byteOffset",0)+view.get("byteOffset",0),
                             (view.get("byteStride",64),16,4)).transpose(0,2,1)
        self.elbow, self.wrist = [np.linalg.inv(inverse[self.names.index(j)])[:3,3]
                                  for j in ("lowerarm_l","hand_l")]
        material = next(m for m in doc["materials"] if m["name"] == fabric_name)
        src = next(p for p in doc["meshes"][body["mesh"]]["primitives"]
                   if doc["materials"][p["material"]] is material)
        def attr(key):
            return np.asarray(gltf._accessor(doc,data,src["attributes"][key]))
        p = attr("POSITION")
        tri = np.asarray(gltf._accessor(doc,data,src["indices"])).reshape(-1,3)
        bounds = p[tri]
        tri = tri[(bounds[:,:,0].max(1)>self.elbow[0]+forearm_range[0]) &
                  (bounds[:,:,0].min(1)<self.elbow[0]+forearm_range[1]) &
                  (bounds[:,:,1].min(1)<self.elbow[1]+.1) &
                  (bounds[:,:,1].max(1)>self.elbow[1]-.1)]
        self.p, self.n, self.uv = p[tri], attr("NORMAL")[tri], attr("TEXCOORD_0")[tri]
        self.j = attr("JOINTS_0")[tri].astype(int)
        self.w = attr("WEIGHTS_0")[tri]
        self.ab, self.ac = self.p[:,1]-self.p[:,0], self.p[:,2]-self.p[:,0]
        tex = doc["textures"][material["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
        with Image.open(path.parent/doc["images"][tex["source"]]["uri"]) as atlas:
            self.atlas = np.asarray(atlas.convert("RGB"),dtype=float)

    def at(self,t,a,lift):
        centre = (1-t)*self.elbow+t*self.wrist
        radial = np.array([0.,math.cos(a),math.sin(a)])
        h = np.cross(radial,self.ac)
        det = np.einsum("ij,ij->i",h,self.ab)
        inv = np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-11)
        o = centre-self.p[:,0]
        u = np.einsum("ij,ij->i",o,h)*inv
        q = np.cross(o,self.ab)
        v = (q@radial)*inv
        along = np.einsum("ij,ij->i",self.ac,q)*inv
        good = (abs(det)>1e-11)&(u>=-2e-6)&(v>=-2e-6)&(u+v<=1.000002)&(along>0.)&(along<.15)
        if not good.any():
            raise ValueError(f"No left sleeve surface at {t}, {a}")
        i = np.argmax(np.where(good,along,-1.))
        bary = np.array([1-u[i]-v[i],u[i],v[i]])
        weights = np.bincount(self.j[i].ravel(),(self.w[i]*bary[:,None]).ravel(),
                              minlength=len(self.names))
        joint = np.argsort(weights)[-4:][::-1]
        weights = np.maximum(0.,weights[joint])
        n = unit(bary@self.n[i])
        if n@radial<0:
            n=-n
        tex = bary@self.uv[i]%1.
        h,w = self.atlas.shape[:2]
        dye = self.atlas[int(tex[1]*h)%h,int(tex[0]*w)%w]
        return bary@self.p[i]+radial*lift,n,joint,weights/weights.sum(),dye


class Cloth:
    def __init__(self,sleeve):
        self.sleeve = sleeve
        self.p,self.n,self.j,self.w,self.uv,self.col,self.tri = [],[],[],[],[],[],[]

    def panel(self,nx,ny,pattern):
        first=len(self.p)
        for j,v in enumerate(np.linspace(0.,1.,ny+1)):
            for i,u in enumerate(np.linspace(0.,1.,nx+1)):
                t,a,lift,color,uv = pattern(u,v)
                p,n,b,w,dye = self.sleeve.at(t,a,lift)
                self.p.append(p); self.n.append(n); self.j.append(b); self.w.append(w)
                self.col.append(np.clip(color(dye) if callable(color) else color,0,255)/255.)
                self.uv.append(uv)
                if i and j:
                    d=first+j*(nx+1)+i
                    for tri in [(d-nx-2,d-nx-1,d),(d-nx-2,d,d-1)]:
                        i0,i1,i2=tri
                        cross=np.cross(self.p[i1]-self.p[i0],self.p[i2]-self.p[i0])
                        if cross@cross > 1e-19:
                            self.tri.append((i0,i2,i1) if cross@n>0 else tri)

    def encode(self):
        p, tri = np.asarray(self.p), np.asarray(self.tri,dtype=int)
        a,b,c = p[tri].transpose(1,0,2)
        normal = np.zeros_like(p)
        face = np.cross(c-a,b-a)
        for k in range(3):
            np.add.at(normal,tri[:,k],face)
        normal=unit(normal)
        fallback=np.linalg.norm(normal,axis=1)<.001
        normal[fallback]=np.asarray(self.n)[fallback]
        return {key:np.asarray(data).round(7).ravel().tolist() for key,data in
                [("p",self.p),("n",normal),("j",self.j),("w",self.w),("uv",self.uv),
                 ("col",self.col),("tri",tri)]}


def rim(t, side):
    # The sleeve closes again at the elbow. It opens into a broad working
    # slit above the bracer and the lifted lips double back over abraded cloth.
    s = np.clip((t-.037)/.331,0.,1.)
    spread = .44+.56*np.sin(math.pi*s)**.62
    return 1.12 + .065*np.sin(3.7*s) + side*spread*(1.03 if side<0 else .96)


def dressing(sleeve):
    base, strip = Cloth(sleeve), Cloth(sleeve)
    def bed(u,v):
        t=.045+.318*u
        inner=rim(t,-1)-.11
        outer=rim(t,1)+.11
        a=inner+(outer-inner)*v
        rolled=.0012*math.sin(math.pi*v)**.6
        return t,a,.0013+rolled,UNDERFOLD+7*np.sin(u*3+v*2),(t*4.8,a*.92)
    base.panel(26,32,bed)

    # Two squared-off linen leaves, tucked beneath the slit. They overlap at
    # an oblique fold rather than forming a white cylinder around the bracer.
    for end in (False,True):
        def square(u,v,end=end):
            b=.209+.046*(v-.5)+.006*math.sin(5*v)
            t=(.056+(b-.056)*u if not end else b-.023+(.355-b+.023)*u)
            inner=rim(t,-1)-.062
            outer=rim(t,1)+.062
            a=inner+v*(outer-inner)
            fold=math.exp(-((u-.038)/.050)**2) if end else math.exp(-((u-.95)/.047)**2)
            lift=.0027+.0007*end+.0018*fold+.00043*math.sin(v*8.5+u*2)**2
            color=LINEN+(6 if end else -3)+4*math.sin(v*4+u*.8)-fold*5
            return t,a,lift,color,(t*4.6,a*.92 + end*.17)
        base.panel(20,32,square)

    for side in (-1,1):
        def flap(u,v,side=side):
            t=.028+.351*u
            start=rim(t,side)
            spread=(.24+.28*math.sin(math.pi*u)**.8)*(.92 if side<0 else 1.)
            a=start+side*((v-.035)*spread)
            # Raised double turn with a shallow hollow behind its roll and an
            # exterior margin which fades flush into the original sleeve.
            roll=math.exp(-((v-.18)/.17)**2)
            live=math.sin(math.pi*u)**.38
            lift=.00051+live*(.0011*(1-v)+.0039*roll+.00055*math.sin(6*u+v*1.8)**2*(1-v))
            if v<.08: lift+=.0046*live*(1-v/.08)
            def color(dye):
                edge=math.exp(-((v-.065)/.10)**2)
                return dye*(.91+.09*v)+edge*np.array([26.,23.,17.])
            return t,a,lift,color,(t*4.4,a*.90)
        base.panel(32,13,flap)
        # Short broken warp ends on the raw inside lip, still the colour of
        # Kael's own shirt and turned away from the healer's clean surface.
        for k in (2,7,13,16,23):
            def fibre(u,v,k=k,side=side):
                t=.041+.0129*k+.008*u+.0018*v
                a=rim(t,side)-side*(.044+.033*u)+.008*v
                return t,a,.0044-.0017*u,lambda dye:.67*dye+np.array([54.,49.,39.]),(u,v)
            base.panel(3,1,fibre)

    # A narrow, flat keeper holds the first pad. Its ends return beneath the
    # knot on the outer forearm. Leave a useful length of the folded squares visible.
    def tie(u,v):
        t=.212+.029*math.sin(2.8*u-.2)+(v-.5)*.042
        a=(rim(t,-1)-.08)*(1-u)+(rim(t,1)+.08)*u
        seating=min(1.,min(u,1.-u)*9.)
        rolled=.0010*math.sin(math.pi*v)+.0006*math.exp(-((v-.14)/.15)**2)
        return t,a,.0019+(.0031+rolled)*seating,LINEN+6+v*2,(u*1.8,v*.28)
    base.panel(24,7,tie)

    def tail(mesh, controls, width, color):
        # Each little folded end tapers to its cut tip. Crosswise height
        # makes an actual flattened ribbon, even in the still composition.
        pts=np.asarray(controls)
        def shape(u,v):
            q=u*(len(pts)-1)
            i=min(int(q),len(pts)-2)
            t,a,h=(1-(q-i))*pts[i]+(q-i)*pts[i+1]
            direction=pts[i+1]-pts[i]
            dx,da=direction[0]*.2403,direction[1]*.060
            norm=math.hypot(dx,da)
            wide=width*(.47+.53*math.sin(math.pi*min(1,u+.09))**.65)
            t+=(v-.5)*wide*(-da/norm)/.2403
            a+=(v-.5)*wide*(dx/norm)/.060
            h+=.0016*math.sin(math.pi*v)*(1-.45*u)
            return t,a,h,color+5*math.sin(math.pi*v),(u*.75,v*.22)
        mesh.panel(22,6,shape)

    tail(base,[(.245,1.14,.0060),(.235,1.24,.0082),(.220,1.31,.0087),
               (.216,1.42,.0065),(.208,1.51,.0044)],.011,LINEN+5)
    original_tuck=len(base.p)+3*23+11
    tail(base,[(.206,1.15,.0055),(.222,1.23,.0093),(.241,1.30,.0100),
               (.255,1.32,.0076),(.270,1.26,.0048)],.010,LINEN+9)

    # The second receipt lays one clean narrow strip over the still-present
    # dressing. It runs across the first wrap, with a compact tucked end.
    def fresh(u,v):
        center=.282-.056*u+.010*math.sin(4.5*u)
        t=center+(v-.5)*(.045+.009*math.sin(math.pi*u))
        a=(rim(t,-1)-.075)*(1-u)+(rim(t,1)+.08)*u
        # Pass above the old tied end only at their actual intersection.
        knot_clear=.0063*math.exp(-((a-1.28)/.23)**2-((t-.244)/.055)**2)
        h=.0022+(.0038+.0012*math.sin(math.pi*v)+knot_clear)*min(1.,min(u,1-u)*9.)
        return t,a,h,CLEAN+v*4,(u*1.56,v*.32)
    strip.panel(32,8,fresh)
    fresh_tuck=len(strip.p)+3*23+11
    tail(strip,[(.266,1.15,.0089),(.258,1.22,.0132),(.256,1.32,.0135),
                (.259,1.40,.0103),(.276,1.47,.0074)],.0087,CLEAN+3)
    return base,strip,original_tuck,fresh_tuck


def weave(path):
    rng=np.random.default_rng(7821)
    y,x=np.mgrid[0:128,0:128]
    warp=np.cos(TAU*x/4.0)
    weft=np.cos(TAU*y/4.0)
    top=(x//4+y//4)%2
    slub=.22*np.cos(TAU*x/32+.3)*np.cos(TAU*y/64)
    height=np.where(top,warp*.55+weft*.23,weft*.55+warp*.23)+slub
    value=np.uint8(np.clip(238+height*12+rng.normal(0,2,height.shape),0,255))
    Image.fromarray(value).convert("RGB").save(path/"weave.png")
    dx=(np.roll(height,-1,1)-np.roll(height,1,1))*.13
    dy=(np.roll(height,-1,0)-np.roll(height,1,0))*.13
    normal=unit(np.stack([-dx,dy,np.ones_like(dx)],axis=-1))
    Image.fromarray(np.uint8(np.clip((normal*.5+.5)*255.,0,255))).save(path/"weave_normal.png")


def main():
    sleeve=Sleeve()
    base,clean,original,fresh=dressing(sleeve)
    surfaces={"MiraDressing":base.encode(),"CleanStrip":clean.encode()}
    targets={}
    for name,cloth,surface,vertex in (("original",base,"MiraDressing",original),
                                      ("fresh",clean,"CleanStrip",fresh)):
        p,j,w=cloth.p[vertex],cloth.j[vertex],cloth.w[vertex]
        n=np.array(surfaces[surface]["n"][3*vertex:3*vertex+3])
        targets[name]={"point":p.tolist(),"normal":n.tolist(),
                       "binds":[(sleeve.names[k],float(weight)) for k,weight in zip(j,w) if weight>1e-6]}
    bounds=np.asarray(base.p+clean.p)
    dimensions=bounds.max(0)-bounds.min(0)
    print("P01 fitted dressing dimensions (X,Y,Z metres)",dimensions,flush=True)
    with tempfile.TemporaryDirectory(prefix="kael-mira-linen-") as name:
        path=Path(name);weave(path)
        pattern={"joints":sleeve.names,"targets":targets,"size":dimensions.tolist(),
                 "surfaces":surfaces}
        (path/"pattern.json").write_text(json.dumps(pattern,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_dressing.gd"),"--",str(path)],check=True)


if __name__=="__main__":
    main()
