"""Paint the captain's last pass of the razor on his own C07 skin and cook it.

Uses the original private anatomy's visible front triangles and UVs for the
colour registration. The captain's existing iron-grey scalp mesh is untouched.
Run with the project art environment on PATH.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
SOURCE = GAME / "assets_external/design_pack_v1/humans/C07_Captain_Senn.glb"
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl

# Metres in the private C07 bind mesh. +Z is forward, -X is his right.
W, H = 896, 384
ORIGIN = np.array([-.0060,1.5976])
SIZE = np.array([.094,.039])
NICK = np.array([-.0140,1.5979])


def ease(a,b,v):
    f=np.clip((v-a)/(b-a),0.,1.)
    return f*f*(3.-2.*f)


def source():
    _, doc, data = gl._read(SOURCE)
    skin=doc["skins"][0]
    names=[doc["nodes"][i]["name"] for i in skin["joints"]]
    def part(name):
        return next(p for p in doc["meshes"][0]["primitives"] if doc["materials"][p["material"]]["name"]==name)
    def field(p,k):
        return np.asarray(gl._accessor(doc,data,p["attributes"][k]))
    head=part("Captain_Senn_C07_PrivateAnatomyAtlas")
    pts=field(head,"POSITION")
    tex=field(head,"TEXCOORD_0")
    triangles=np.asarray(gl._accessor(doc,data,head["indices"])).astype(int).reshape(-1,3)
    m=doc["materials"][head["material"]]
    number=m["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    atlas=np.asarray(Image.open(SOURCE.parent / doc["images"][doc["textures"][number]["source"]]["uri"]).convert("RGB"))
    def pixel(p):
        return np.stack(((p[...,0]-ORIGIN[0])/SIZE[0]*W+W/2,
                         (ORIGIN[1]-p[...,1])/SIZE[1]*H+H/2),axis=-1)
    projection=pixel(pts)
    depth=np.full((H,W),-.5)
    base=np.full((H,W,3),[194.,158.,129.])
    for ids in triangles:
        poly=projection[ids]
        if pts[ids,2].max()<.05: continue
        lo=np.maximum(np.floor(poly.min(axis=0)).astype(int),(0,0))
        hi=np.minimum(np.ceil(poly.max(axis=0)).astype(int),(W-1,H-1))
        if np.any(hi<lo): continue
        yy,xx=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
        ab,ac=poly[1]-poly[0],poly[2]-poly[0]
        det=ab[0]*ac[1]-ab[1]*ac[0]
        if abs(det)<1.e-8: continue
        gx,gy=xx+.5-poly[0,0],yy+.5-poly[0,1]
        b=(gx*ac[1]-gy*ac[0])/det
        c=(ab[0]*gy-ab[1]*gx)/det
        mix=np.stack((1-b-c,b,c),axis=-1)
        z=mix@pts[ids,2]
        show=(mix.min(axis=-1)>=0)&(z>depth[yy,xx])
        y,x=yy[show],xx[show]
        uv=(mix[show]@tex[ids])%1.
        ij=(uv*np.array([atlas.shape[1],atlas.shape[0]])).astype(int)
        base[y,x]=atlas[ij[:,1],ij[:,0]]
        depth[y,x]=z[show]
    # A real point on the regular-male distal pad. Ignore the fingernail and
    # the edge at the fingertip. The normal faces the face when he touches it.
    hand=part("Captain_Senn_MI_Regular_Male")
    fv=field(hand,"POSITION"); fn=field(hand,"NORMAL")
    joints=field(hand,"JOINTS_0").astype(int);weights=field(hand,"WEIGHTS_0")
    weights=weights/np.maximum(weights.sum(axis=1,keepdims=True),1.e-8)
    bind3=names.index("index_03_r"); bind4=names.index("index_04_leaf_r")
    coverage=(weights*((joints==bind3)|(joints==bind4))).sum(axis=1)
    candidates=(coverage>.90)&(fn[:,1]<-.64)&(fv[:,0]<-.878)&(fv[:,0]>-.889)
    near=np.flatnonzero(candidates)
    # Seat toward the middle of the soft distal pad where a brief touch lands.
    vertex=near[np.argmin(np.linalg.norm(fv[near]-[-.8847,1.4362,-.0340],axis=1))]
    print("C07 right index source pad",fv[vertex],fn[vertex],flush=True)
    return base, fv[vertex].tolist()


def paint(base, directory):
    rng=np.random.default_rng(4632)
    y,x=np.mgrid[:H,:W]
    mx=(x+.5-W/2)*SIZE[0]/W+ORIGIN[0]
    my=(H/2-y-.5)*SIZE[1]/H+ORIGIN[1]
    dx=(mx-NICK[0])*1000; dy=(my-NICK[1])*1000
    def fibers(size):
        patch=rng.integers(0,255,(max(3,H//size),max(3,W//size)),dtype=np.uint8)
        return np.asarray(Image.fromarray(patch).resize((W,H),Image.Resampling.BICUBIC),float)/255.-.5
    fine=fibers(4); soft=fibers(58)
    # A clean, thumb-width area escapes the very short, silvery evening grain
    # near the jaw return. The edge of shaving wanders with the rounded chin.
    boundary=((dx-1.4+.21*dy)/14.0)**2+((dy-.3)/7.6)**2
    unshaven=ease(.58,1.23,boundary+.16*soft)
    oval=((mx-ORIGIN[0])/(SIZE[0]*.50))**2+((my-ORIGIN[1])/(SIZE[1]*.49))**2
    field=(1-ease(.62,1.,oval))*ease(-.5,.5,(dy+19.)/4+soft)
    alpha=field*((.081+.054*(soft+.5))*unshaven + .11*(1-unshaven))
    hue=base+np.where(unshaven[...,None]>.5,np.array([-39.,-30.,-23.]),np.array([9.,0.,-4.]))
    premul=hue*alpha[...,None]
    def over(rgb,a):
        nonlocal premul,alpha
        a=np.clip(a,0.,1.)
        premul=premul*(1.-a[...,None])+np.asarray(rgb)*a[...,None]
        alpha=alpha*(1-a)+a

    # Scattered roots and split salt-grey whisker ends. Millimetres determine
    # the lengths so that the stubble reads as a recent shave, not a beard.
    roots=Image.new("RGBA",(W,H))
    ink=ImageDraw.Draw(roots)
    for i in range(2400):
        ix,iy=rng.integers((1,1),(W-2,H-2))
        rim=unshaven[iy,ix]*field[iy,ix]
        if rng.random()>rim*.79: continue
        length=rng.uniform(.10,.57)*W/(1000*SIZE[0])
        angle=math.pi/2-.57*np.tanh((mx[iy,ix]+.005)*29.) + rng.normal(0.,.27)
        u,v=math.cos(angle)*length,math.sin(angle)*length
        silver=rng.random()<.39
        rgb=(146,139,126) if silver else (83,72,66)
        opacity=int(rng.uniform(45.,128.)*rim)
        ink.line([(ix,iy),(ix+.53*u-.2,iy+.48*v),(ix+u,iy+v)],fill=rgb+(opacity,),width=1 if length<2.6 else 2)
        if silver and length>2.2: ink.point((ix+u,iy+v),fill=(200,185,160,opacity//2))
    pixels=np.asarray(roots,dtype=float)
    over(pixels[:,:,:3],pixels[:,:,3]/255.)
    # A short, oblique shaving fault just off the chin boss. The unbroken ends
    # stay settled even after Senn rubs the middle of it.
    along=dx*.886+dy*.464
    cross=-dx*.464+dy*.886
    line=cross-.20*np.sin(along*1.14)-.10*np.sin(along*2.61)
    ends=(1-ease(1.54,3.02,abs(along+.19)))
    broad=np.exp(-(line/1.12)**2)*ends
    over(base+[18.,-22.,-17.],.19*broad*(.90+.16*soft))
    lower=np.exp(-((line+.24)/.26)**2)*ends
    over(base+[-38.,-42.,-35.],lower*.56)
    lip=np.exp(-((line-.18)/.30)**2)*ends
    over(base+[22.,12.,6.],lip*.78)
    close=np.exp(-(line/.16)**2)*ends
    over([147.,104.,88.],close*.54)
    def plate():
        image=np.dstack((premul/np.maximum(alpha[...,None],1.e-8),alpha*255))
        return Image.fromarray(np.uint8(np.clip(image,0,255)),"RGBA")
    settled=plate()
    d=np.sqrt(((along+.19)/1.56)**2+(line/.42)**2)
    over(base+[1.,-36.,-30.],np.exp(-.94*d*d)*.55)
    # A pin of darker wine at the reopening. No run down his face.
    wet=(1-ease(.41,1.25,d+.16*fine))*(.87+.10*fine)
    over([116.,57.,52.],wet)
    bead=np.exp(-((along+.58)/.34)**2-((line-.08)/.14)**2)
    over([177.,105.,89.],.59*bead)
    reopened=plate()
    atlas=Image.new("RGBA",(W,H*2))
    atlas.paste(settled,(0,0));atlas.paste(reopened,(0,H))
    atlas.save(directory/"chin.png")


def main():
    with tempfile.TemporaryDirectory(prefix="senn-chin-") as temporary:
        directory=Path(temporary)
        base,index=source()
        paint(base,directory)
        coords={"origin":ORIGIN.tolist(),"size":SIZE.tolist(),"chin":NICK.tolist(),"index":index}
        (directory/"contact.json").write_text(json.dumps(coords))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_nick.gd"),"--",str(directory)],check=True)

if __name__=="__main__":
    main()
