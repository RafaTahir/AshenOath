"""Paint Nessa's two working-skin layers on the actual C11 head triangle UVs.

Call this file through the project's art Python. Godot bakes one private native
material. The face remains on its original geometry, including the crooked
nose, sockets, mouth and dialogue shapes.
"""
from pathlib import Path
import json
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0,str(ROOT/"art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gl


def ease(a, b, x):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3.-2.*t)


def face_atlas():
    f = GAME/"assets_external/design_pack_v1/humans/C11_Nessa.glb"
    _,doc,raw = gl._read(f)
    actor = next(n for n in doc["nodes"] if n.get("name")=="C11_MotionFittedAssembly")
    prim = next(p for p in doc["meshes"][actor["mesh"]]["primitives"]
                if doc["materials"][p["material"]]["name"]=="Nessa_C11_PrivateAnatomyAtlas")
    mat = doc["materials"][prim["material"]]["pbrMetallicRoughness"]
    tex = doc["textures"][mat["baseColorTexture"]["index"]]["source"]
    image = Image.open(f.parent/doc["images"][tex]["uri"]).convert("RGB")
    read = lambda key: np.array(gl._accessor(doc,raw,prim["attributes"][key]))
    vertices, uv = read("POSITION"), read("TEXCOORD_0")
    triangles = np.array(gl._accessor(doc,raw,prim["indices"])).reshape(-1,3)
    # Use the measured footprint of the entire material. It also contains the
    # two eyeballs on a second UV island, whose original painting is retained.
    size = np.asarray(image.size)
    lo = np.maximum(np.floor(uv.min(0)*size).astype(int)-5,0)
    hi = np.minimum(np.ceil(uv.max(0)*size).astype(int)+5,size)
    crop = np.asarray([*lo,*hi])
    resolution = tuple(np.round((hi-lo)*1.65).astype(int))
    base = image.crop(tuple(crop)).resize(resolution,Image.Resampling.LANCZOS)
    texels = (uv*size-lo)*np.asarray(resolution)/(hi-lo)
    mask = (uv[triangles,1].max(1)<.4) & (vertices[triangles,2].max(1)>.012)
    triangles = triangles[mask]
    surface = np.full((resolution[1],resolution[0],3),np.nan)
    for tri in triangles:
        a,b,c = texels[tri]
        u,v = b-a,c-a
        det = u[0]*v[1]-u[1]*v[0]
        if abs(det) < 1.e-8:
            continue
        low = np.maximum(np.floor(texels[tri].min(0)).astype(int),0)
        high = np.minimum(np.ceil(texels[tri].max(0)).astype(int),np.asarray(resolution)-1)
        y,x = np.mgrid[low[1]:high[1]+1,low[0]:high[0]+1]
        dx,dy = x+.5-a[0],y+.5-a[1]
        s,t = (v[1]*dx-v[0]*dy)/det,(u[0]*dy-u[1]*dx)/det
        inside = (s>=-1.e-6)&(t>=-1.e-6)&(s+t<=1.000001)
        surface[y[inside],x[inside]] = (vertices[tri[0]]
            +s[inside,None]*(vertices[tri[1]]-vertices[tri[0]])
            +t[inside,None]*(vertices[tri[2]]-vertices[tri[0]]))
    return np.asarray(base).copy(),surface,lo/size,(hi-lo)/size


def scattered_marks(x,y):
    rng = np.random.default_rng(110329)
    dots = np.zeros_like(x)
    # The main scatter crosses her tilted nasal bridge and loosens towards
    # the temples. Opposite cheeks have different clusters, not mirrored dots.
    for cx,cy,sx,sy,count in [
            (-.046,1.631,.0155,.008,42),(.046,1.635,.015,.0077,35),
            (.001,1.632,.013,.0046,15),(-.067,1.640,.0074,.010,12),
            (.066,1.636,.006,.006,9)]:
        for _ in range(count):
            px,py = rng.normal((cx,cy),(sx,sy))
            a = rng.uniform(.00070,.00182)
            b = a*rng.uniform(.63,1.07)
            tilt = rng.uniform(-.85,.85)
            dx,dy = x-px,y-py
            hit = (abs(dx)<a*2.4)&(abs(dy)<a*2.4)
            if not hit.any(): continue
            along = np.cos(tilt)*dx[hit]+np.sin(tilt)*dy[hit]
            across = np.cos(tilt)*dy[hit]-np.sin(tilt)*dx[hit]
            distance = (along/a)**2+(across/b)**2
            strength = rng.uniform(.22,.69)
            dots[hit] = np.maximum(dots[hit],strength*np.exp(-1.25*distance))
    return dots


def paint(base,surface):
    mask = np.isfinite(surface[:,:,0])
    x,y,z = surface[mask].T
    lateral = abs(x)
    front = ease(.025,.062,z)
    # Retain the lid rim, nostril and vermilion as painted on the source.
    eye = ((lateral-.037)/.026)**2+((y-1.656)/.0155)**2
    muzzle = ease(1.592,1.609,y)
    edge = front*ease(.85,1.30,eye)*muzzle
    p = scattered_marks(x,y)*edge
    actual = base[mask]/255.
    # Melanin sits under the highlights instead of replacing patches of skin
    # with a single brown. Contrast survives a normal conversation crop.
    freckled = np.clip(actual*(1.-p[:,None]*[.30,.47,.56]),0,1)
    base[mask] = np.uint8(np.round(freckled*255.))
    # A small uneven spread of local heat under her natural colouring. It
    # lifts the outer cheeks and temples and fades before the chin and lips.
    cx = np.where(x<0,.054,.049)
    cy = np.where(x<0,1.626,1.630)
    cheek = np.exp(-((lateral-cx)/.032)**2
                   -((y-cy-.16*(lateral-cx))/.027)**2)
    temple = .31*np.exp(-((lateral-.071)/.016)**2-((y-1.657)/.032)**2)
    nose = .28*np.exp(-((x-.0015)/.016)**2-((y-1.626)/.020)**2)
    mottling = (.90+.06*np.cos(201*x+119*y)*np.sin(174*y-85*z)
                +.04*np.cos(392*x+133*y))
    warmth = np.clip((cheek+temple+nose)*mottling*edge,0,1)
    heated = np.clip(freckled*[1.065,.865,.835]+[.006,0,0],0,1)
    overlay = np.zeros((*base.shape[:2],4),dtype=np.uint8)
    overlay[mask,:3] = np.uint8(np.round(255.*heated))
    overlay[mask,3] = np.uint8(np.round(255.*warmth))
    overlay[overlay[:,:,3]==0] = 0
    return base,overlay


def main():
    base,points,uv_start,uv_span = face_atlas()
    skin,heat = paint(base,points)
    with tempfile.TemporaryDirectory(prefix="nessa-bakery-complexion-") as tmp:
        temp=Path(tmp)
        Image.fromarray(skin).save(temp/"skin.png")
        Image.fromarray(heat).save(temp/"warmth.png")
        (temp/"uv.json").write_text(json.dumps({"start":uv_start.tolist(),"span":uv_span.tolist()}))
        subprocess.run(["godot","--headless","--path",str(GAME),"--script",str(HERE/"bake_face.gd"),
                        "--",str(temp)],check=True)


if __name__ == "__main__":
    main()
