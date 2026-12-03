"""Open the narrow right sleeve/glove seam only for Nera's recognition.

The normal P01 has only fingers in its skin slot at the right hand. Recover
its matching native Regular Male arm between the existing glove and the raised
hem, preserving the actual skin UVs, joint weights and albedo at both marks.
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
ART = GAME / "assets_external"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf


def unit(v):
    return v / max(np.linalg.norm(v), 1e-12)


def pack(rows):
    return np.asarray(rows).round(7).tolist()


class Wrist:
    def __init__(self):
        path = ART / "characters_universal/Male_Peasant.gltf"
        doc = json.loads(path.read_text())
        buffer = (path.parent / doc["buffers"][0]["uri"]).read_bytes()
        actor = next(n for n in doc["nodes"] if n.get("name") == "Male_Peasant_Arms")
        part = next(p for p in doc["meshes"][actor["mesh"]]["primitives"]
                    if doc["materials"][p["material"]]["name"] == "MI_Regular_Male")
        self.names = [doc["nodes"][n]["name"] for n in doc["skins"][actor["skin"]]["joints"]]
        def data(key):
            return np.array(gltf._accessor(doc,buffer,part["attributes"][key]))
        self.p, self.n, self.j, self.w, self.uv = [data(k) for k in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0","TEXCOORD_0")]
        faces = np.array(gltf._accessor(doc,buffer,part["indices"])).reshape(-1,3)
        self.faces = faces[(self.p[faces,0].min(1) < -.616) & (self.p[faces,0].max(1) > -.687)]
        a,b,c = self.p[self.faces].transpose(1,0,2)
        self.a,self.e,self.f = a,b-a,c-a
        actor_path = ART / "design_pack_v1/humans/P01_Kael.glb"
        _,model,_ = gltf._read(actor_path)
        mat = next(m for m in model["materials"] if m["name"] == "Kael_MI_Regular_Male")
        image = model["textures"][mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]
        with Image.open(actor_path.parent/model["images"][image]["uri"]) as im:
            self.albedo = np.asarray(im.convert("RGB"),dtype=float)/255.

    def vertex(self, tri, bary):
        bones = np.bincount(self.j[tri].ravel(),(self.w[tri]*bary[:,None]).ravel(),minlength=len(self.names))
        j = np.argsort(-bones)[:4]
        w = bones[j].clip(0,1)
        return [bary@self.p[tri],unit(bary@self.n[tri]),bary@self.uv[tri],j,w/w.sum()]

    def contact(self, x, angle):
        center = np.array([x,1.4507,-.0651])
        ray = np.array([0,math.cos(angle),math.sin(angle)])
        h = np.cross(ray,self.f)
        det = (self.e*h).sum(1)
        inv = np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1e-12)
        s = center-self.a
        u = (s*h).sum(1)*inv
        q = np.cross(s,self.e)
        v = (q@ray)*inv
        r = (self.f*q).sum(1)*inv
        good = (u >= -.000001) & (v >= -.000001) & (u+v <= 1.000001) & (r>.005) & (r<.06)
        if not good.any(): raise ValueError(f"No native wrist skin at {x}, {angle}")
        k = np.argmax(np.where(good,r,-1))
        return self.vertex(self.faces[k],np.array([1-u[k]-v[k],u[k],v[k]]))


def clip(poly,x,plane,keep_greater):
    result = []
    for i,p in enumerate(poly):
        q=poly[(i+1)%len(poly)]
        a,b=p@x,q@x
        if (a>=plane)==keep_greater: result.append(p)
        if (a<plane)!=(b<plane): result.append(p+(q-p)*((plane-a)/(b-a)))
    return result


def band(wrist):
    rows=[]; indices=[]
    for tri in wrist.faces:
        x=wrist.p[tri,0]
        poly=clip(clip(list(np.eye(3)),x,-.687,True),x,-.616,False)
        if len(poly)<3: continue
        start=len(rows)
        for b in poly:
            row=wrist.vertex(tri,b)
            # The last few millimetres go under the leather and under the
            # sleeve. Their UV seam and shaded edge stay inside both openings.
            px=row[0][0]
            tuck=max(np.clip((-.679-px)/.008,0.,1.),np.clip((px+.634)/.018,0.,1.))
            row[0]=row[0]-row[1]*.0025*tuck
            rows.append(row)
        for k in range(1,len(poly)-1): indices.extend((start,start+k+1,start+k))
    return output(rows,indices)


def output(rows,indices):
    return {**{k:pack(v) for k,v in zip(("p","n","uv","j","w","col"),zip(*rows))},"i":indices}


def marks(wrist):
    rows=[]; indices=[]
    # The coordinates run around the outside of the wrist, then slightly
    # back toward the sleeve. The interrupted second line falls away at a
    # different angle rather than forming a pattern with the first.
    curves=[
        ([(-.6681,.07),(-.6656,.23),(-.6658,.40),(-.6622,.66),(-.6629,.78),(-.6591,.98),(-.6579,1.14)],
         [.00012,.0011,.00158,.00121,.00167,.00085,.00012]),
        ([(-.6549,.04),(-.6557,.14),(-.6533,.29),(-.6540,.43),(-.6520,.51)],
         [.0001,.00072,.00115,.0008,.00009])]
    for controls,widths in curves:
        # Local arc length on this P01 wrist is ~28 mm per radian.
        c=np.array(controls)*[1,.028]
        path=[]
        for i in range(len(c)-1):
            v0=(c[i+1]-c[max(0,i-1)])*.44
            v1=(c[min(len(c)-1,i+2)]-c[i])*.44
            for t in np.linspace(0,1,5,endpoint=False):
                p=(1+2*t)*(1-t)**2*c[i] + t*(1-t)**2*v0 + t*t*(3-2*t)*c[i+1] + t*t*(t-1)*v1
                path.append((p,(1-t)*widths[i]+t*widths[i+1]))
        path.append((c[-1],widths[-1]))
        for i,(mid,width) in enumerate(path):
            tangent=unit(path[min(i+1,len(path)-1)][0]-path[max(0,i-1)][0])
            cross=np.array([-tangent[1],tangent[0]])
            start=len(rows)
            for s,relief,tint,alpha in [(-1,.00027,.10,0.),(-.67,.00035,.33,.84),(-.20,.00053,.65,.97),(.13,.00058,.74,.98),(.51,.00040,.42,.89),(1,.00027,.10,0.)]:
                x,arc=mid+cross*(s*width)
                row=wrist.contact(x,arc/.028)
                row[0]+=row[1]*relief
                px=np.rint(row[2]*(np.array(wrist.albedo.shape[:2][::-1])-1)).astype(int)
                skin=wrist.albedo[px[1],px[0]]
                gain=np.clip(tint+.025*math.sin(i*.77),0,1)
                light=skin*(1.-gain)+np.array([.81,.675,.54])*gain
                row.append([*light,alpha])
                rows.append(row)
            if i:
                for j in range(5):
                    a,b,d,e=start-6+j,start-5+j,start+j,start+j+1
                    for tri in ([a,b,d],[b,e,d]):
                        p,q,r=(rows[k][0] for k in tri)
                        indices.extend(tri[::-1] if np.cross(q-p,r-p)@rows[a][1]>0 else tri)
    return output(rows,indices)


if __name__=="__main__":
    wrist=Wrist()
    position,normal,_,binds,weights=wrist.contact(-.6622,.66)
    data=dict(names=wrist.names,band=band(wrist),marks=marks(wrist),
              point=pack(position+normal*.00055),outward=pack(normal),binds=binds.tolist(),weights=pack(weights))
    with tempfile.TemporaryDirectory(prefix="eastern-crossing-wrist-") as folder:
        pattern=Path(folder)/"wrist.json"
        pattern.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_wrist.gd"),"--",str(pattern)],check=True)
