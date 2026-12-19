"""Blend the mud crust and wet grain from Ashen Oath's own surface library.
Blender --background --factory-startup --python hide_bake.py
The packed tile holds two tangent slopes, cracked pigment and damp sediment.
No RGB from the photograph, direct light or cast shadows enter the game.
"""
from pathlib import Path
import bpy
import os
import numpy as np

n = 192
output = Path(os.environ["AO_STUDIO"])
library = Path(os.environ["AO_PROJECT"]) / "assets_external/textures/runtime"


def read(name):
    path = library / (name + ".jpg")
    if not path.is_file():
        path = output / "inputs" / path.name
    tex = bpy.data.images.load(str(path))
    tex.colorspace_settings.name = "Non-Color"
    tex.scale(n, n)
    p = np.empty(n*n*4, np.float32)
    tex.pixels.foreach_get(p)
    return p.reshape(n,n,4)[::-1,:,:3].astype(float)


def norm(v):
    return np.clip((v-v.mean())/max(.0001, v.std()),-2.7,2.7)


def blur(v, r):
    w = np.fft.fftfreq(n) * 2*np.pi
    g = np.exp(-(w[:,None]**2+w[None,:]**2)*.5*r*r)
    return np.fft.ifft2(np.fft.fft2(v)*g).real


def rind(x,y):
    # Broken edges of neighbouring scales. Both ends of the pattern coincide.
    rng = np.random.default_rng(11254)
    cells = 21
    anchors = rng.uniform(.12,.88,(cells,cells,2))
    x,y = x*cells/n,y*cells/n
    i,j = np.floor(x).astype(int),np.floor(y).astype(int)
    first,second = 14., 14.
    for dx in range(-1,2):
        for dy in range(-1,2):
            px,py = i+dx,j+dy
            b = anchors[py%cells,px%cells]
            d = (px+b[:,:,0]-x)**2+(py+b[:,:,1]-y)**2
            second = np.minimum(second,np.maximum(first,d))
            first = np.minimum(first,d)
    return np.tanh(4.5*(np.sqrt(second)-np.sqrt(first)))


def bake():
    mud = norm(read("wet_mud_albedo").mean(2))
    soil = norm(read("forest_ground_albedo").mean(2))
    grit = norm(read("wet_mud_normal")[:,:,:2]-.5)
    potch = norm(blur(mud,5.7))
    seams = norm(blur(soil,4.8))
    y,x = np.indices((n,n))
    scale = rind(x+1.84*potch+.22*soil,y+2.54*seams+.25*mud)
    horn = scale*(.55+.24*seams)+.165*mud+.128*soil
    # Coarse cuts carry a rough grain. A slight polish remains on the crown.
    relief = .59*horn+.19*norm(blur(mud,1.14))
    slope = np.stack([np.roll(relief,1,1)-np.roll(relief,-1,1),
                      np.roll(relief,-1,0)-np.roll(relief,1,0)],axis=2)
    slope = .55*slope+.06*grit
    slope /= np.sqrt(1.+(slope*slope).sum(2,keepdims=True))
    pigment = norm(.48*norm(horn)+.24*norm(blur(soil,1.6))+.24*soil+.2*mud)
    fleck = norm(.39*seams+.34*potch+.17*soil-.18*mud-.26*(1.-scale))
    # Preserve subpixel rolloff by baking the slopes before downsampling.
    channels = np.dstack([slope*.5+.5,pigment*.183+.5,fleck*.197+.5])
    packed = np.rint(np.clip(channels,0.,1.)*255).astype(np.uint8)
    dest = output / "bakes/dermis.rgba"
    dest.parent.mkdir(parents=True,exist_ok=True)
    dest.write_bytes(packed.tobytes())
    print("Packed",dest,packed.mean(axis=(0,1)),packed.std(axis=(0,1)))


bake()
