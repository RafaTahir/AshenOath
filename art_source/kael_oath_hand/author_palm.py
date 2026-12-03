"""Fit Kael's healed and recent marks to the uncovered hand used at examination.

The ranger's two leather islands cover his entire palm. His exposed native
fingers and the matching full Regular_Male hand share joint placements, UVs
and anatomy. This bake uses that same right hand down to the shirt opening.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
EXTERNAL = GAME / "assets_external"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf


def unit(a):
    return a / np.maximum(1e-12, np.linalg.norm(a, axis=-1, keepdims=True))


def packed(a):
    return np.asarray(a).round(7).tolist()


class BareHand:
    def __init__(self):
        donor = EXTERNAL / "characters_universal/Male_Peasant.gltf"
        doc = json.loads(donor.read_text())
        data = (donor.parent / doc["buffers"][0]["uri"]).read_bytes()
        node = next(n for n in doc["nodes"] if n.get("name") == "Male_Peasant_Arms")
        primitive = next(p for p in doc["meshes"][node["mesh"]]["primitives"]
                         if doc["materials"][p["material"]]["name"] == "MI_Regular_Male")
        self.names = [doc["nodes"][i]["name"] for i in doc["skins"][node["skin"]]["joints"]]
        def read(key):
            return np.asarray(gltf._accessor(doc, data, primitive["attributes"][key]))
        all_p = read("POSITION")
        triangles = np.asarray(gltf._accessor(doc, data, primitive["indices"])).reshape(-1,3)
        # The cut sits inside the cuff; keep only the short forearm needed
        # for the seam as the player bends his wrist.
        triangles = triangles[np.min(all_p[triangles,0],axis=1) < -.659]
        keep, indices = np.unique(triangles, return_inverse=True)
        self.tri = indices.reshape(-1,3)
        self.p, self.n, self.uv = all_p[keep], read("NORMAL")[keep], read("TEXCOORD_0")[keep]
        self.j = read("JOINTS_0")[keep].astype(int)
        self.w = read("WEIGHTS_0")[keep]
        self.w /= self.w.sum(axis=1)[:,None]
        self.a,self.b,self.c = self.p[self.tri].transpose(1,0,2)
        self.ab,self.ac = self.b-self.a,self.c-self.a
        det = self.ab[:,0]*self.ac[:,2] - self.ab[:,2]*self.ac[:,0]
        self.inv = np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1e-12)

        source = EXTERNAL / "design_pack_v1/humans/P01_Kael.glb"
        _, actor, _ = gltf._read(source)
        mat = next(m for m in actor["materials"] if m["name"]=="Kael_MI_Regular_Male")
        tex = actor["textures"][mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
        with Image.open(source.parent / actor["images"][tex["source"]]["uri"]) as image:
            self.skin = np.asarray(image.convert("RGB"), dtype=float)/255.

    def contact(self, xy):
        x,z = xy
        dx,dz = x-self.a[:,0],z-self.a[:,2]
        v = (dx*self.ac[:,2]-dz*self.ac[:,0])*self.inv
        w = (self.ab[:,0]*dz-self.ab[:,2]*dx)*self.inv
        ok = (self.inv!=0)&(v>=-1e-7)&(w>=-1e-7)&(v+w<1.0000001)
        if not ok.any():
            raise ValueError(f"Pattern extends beyond the right palm at {x}, {z}")
        y = self.a[:,1] + self.ab[:,1]*v + self.ac[:,1]*w
        face = np.argmin(np.where(ok,y,np.inf))
        tri = self.tri[face]
        bary = np.array([1-v[face]-w[face],v[face],w[face]])
        p = bary @ self.p[tri]
        n = unit(bary @ self.n[tri])
        uv = bary @ self.uv[tri]
        influence = np.bincount(self.j[tri].ravel(),(self.w[tri]*bary[:,None]).ravel(),minlength=len(self.names))
        joints = np.argsort(-influence)[:4]
        weights = influence[joints].clip(0,1)
        pixel = np.rint(uv*(np.array(self.skin.shape[:2][::-1])-1)).astype(int)
        return p,n,uv,joints,weights/weights.sum(),self.skin[pixel[1],pixel[0]]

    def mesh(self):
        return dict(p=packed(self.p),n=packed(self.n),uv=packed(self.uv),j=packed(self.j),
                    w=packed(self.w),i=packed(self.tri[:,[0,2,1]].ravel()))


class Mark:
    def __init__(self, hand):
        self.hand = hand
        self.p,self.n,self.uv,self.j,self.w,self.c,self.i = [],[],[],[],[],[],[]

    def vertex(self, at, lift, color, mix, alpha):
        p,n,uv,j,w,base = self.hand.contact(at)
        self.p.append(p+n*lift)
        self.n.append(n)
        self.uv.append(uv)
        self.j.append(j)
        self.w.append(w)
        self.c.append([*(base*(1-mix)+color*mix),alpha])
        return len(self.p)-1

    def tri(self, a,b,c):
        p,q,r = self.p[a],self.p[b],self.p[c]
        if np.dot(np.cross(q-p,r-p),self.n[a])>0:
            b,c = c,b
        self.i.extend([a,b,c])

    def quad(self, a,b,c,d):
        self.tri(a,b,c)
        self.tri(a,c,d)

    def mesh(self):
        p = np.asarray(self.p)
        # The swell bends the normals gently around the new blister and the
        # pinched edges. The unraised edges retain the native skin normals.
        ix = np.asarray(self.i).reshape(-1,3)
        a,b,c = p[ix].transpose(1,0,2)
        geometric = np.zeros_like(p)
        for i in range(3):
            np.add.at(geometric,ix[:,i],np.cross(c-a,b-a))
        blend = np.asarray(self.c)[:,3:4]*.75
        normal = unit(unit(geometric)*blend+np.asarray(self.n)*(1-blend))
        return dict(p=packed(p),n=packed(normal),uv=packed(self.uv),j=packed(self.j),
                    w=packed(self.w),c=packed(self.c),i=self.i)


def scar(mark, controls, widths, pinch):
    guide = np.asarray(controls)
    size = np.asarray(widths)
    pts = []
    for i in range(len(guide)-1):
        start,end = guide[i],guide[i+1]
        # Interpolate the hand-drawn irregular path between each turn.
        m0 = (end-guide[max(0,i-1)])*.47
        m1 = (guide[min(i+2,len(guide)-1)]-start)*.47
        for t in np.linspace(0,1,4,endpoint=False):
            pt = (1+2*t)*(1-t)**2*start+t*(1-t)**2*m0+t*t*(3-2*t)*end+t*t*(t-1)*m1
            pts.append((pt, (1-t)*size[i]+t*size[i+1]))
    pts.append((guide[-1],size[-1]))
    last = []
    for i,(p,width) in enumerate(pts):
        along = unit(pts[min(i+1,len(pts)-1)][0]-pts[max(i-1,0)][0])
        side = np.array([-along[1],along[0]])
        profile = []
        for q,tint,alpha,h in [(-1.,.10,.0,.00028),(-.64,.31,.79,.00036),(-.17,.56,.89,.00049),
                               (.11,.65,.91,.00057),(.45,.47,.76,.00046),(1.,.12,.0,.00029)]:
            # Healed skin has lost pigment and catches light along the fold.
            # There is no straight outline around it or luminous material.
            fleck = .035*math.sin(i*.61+q*4.2)+.02*math.sin(i*1.7)
            strength = (.67+.33*min(1.,width/.0011))
            profile.append(mark.vertex(p+q*width*side, h*pinch, np.array([.83,.722,.62]),
                                       np.clip(tint+fleck,0,1), alpha*strength))
        for j in range(len(last)-1): mark.quad(last[j],last[j+1],profile[j+1],profile[j])
        last=profile


def blister(mark):
    # The two modest, closed swellings share a small warm area well below
    # the principal old line. The outer edge disappears into the real pad.
    origin = np.array([-.741,-.066])
    previous=[]
    for level in range(12):
        rho=(level+.035)/11.035
        ring=[]
        for i in range(52):
            a = math.tau*i/52
            border=1+.082*math.sin(3*a+.21)+.052*math.sin(5*a-.9)+.022*math.cos(8*a)
            u,v=rho*border*math.cos(a),rho*border*math.sin(a)
            at=origin+np.array([.0122*u+.0021*v,.0087*v-.0019*u])
            first=math.exp(-((u+.21)/.38)**2-((v-.06)/.51)**2)
            next_lobe=math.exp(-((u-.39)/.22)**2-((v+.17)/.37)**2)
            h=.00034+.00117*first+.00054*next_lobe
            raised=max(first,next_lobe)
            tint=np.array([.62,.349,.257])*(1-raised)+np.array([.84,.650,.488])*raised
            alpha=min(1.,(1-rho)*4.15)*(.70+.15*raised)
            ring.append(mark.vertex(at,h,tint,.52+.23*raised,alpha))
        if previous:
            for j in range(len(ring)): mark.quad(previous[j],previous[(j+1)%52],ring[(j+1)%52],ring[j])
        else:
            for j in range(1,len(ring)-1): mark.tri(ring[0],ring[j],ring[j+1])
        previous=ring


def main():
    hand=BareHand()
    healed=Mark(hand)
    scar(healed,[[-.773,-.091],[-.770,-.086],[-.7694,-.078],[-.7672,-.072],
                 [-.7658,-.0655],[-.7631,-.059],[-.7635,-.0534],[-.7612,-.0467],[-.7602,-.0435]],
         [.00016,.00100,.00185,.00121,.00170,.00110,.00071,.00059,.00009],1.)
    scar(healed,[[-.714,-.080],[-.7165,-.079],[-.7185,-.074],[-.7214,-.0709],
                 [-.724,-.0683],[-.727,-.0627],[-.7271,-.0608]],
         [.00013,.00102,.00166,.00111,.00145,.00064,.00011],.90)
    scar(healed,[[-.7477,-.0879],[-.7467,-.0835],[-.747,-.0819],[-.7458,-.0776]],
         [.00010,.00088,.00069,.00010],.81)
    heat=Mark(hand)
    blister(heat)
    center,normal,*_=hand.contact(np.array([-.741,-.066]))
    result=dict(hand=hand.mesh(),scars=healed.mesh(),heat=heat.mesh(),bind=hand.names,
                center=packed(center),normal=packed(normal))
    with tempfile.TemporaryDirectory(prefix="kael-palm-") as folder:
        source=Path(folder)/"hand.json"
        source.write_text(json.dumps(result,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(Path(__file__).with_name("bake_palm.gd")),"--",str(source)],check=True)


if __name__=="__main__":
    main()
