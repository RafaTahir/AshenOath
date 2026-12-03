"""Paint Senn's existing, mirrored C07 globe UVs; cook one Godot material.

Run using the project's art Python with godot on PATH. The source pupil,
catchlight, limbus and baked corneal shading stay registered to the same eye.
"""
from pathlib import Path
import math
import os
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
SOURCE = GAME / "assets_external/design_pack_v1/humans/textures/color_ccf31ac294eb1dd1d34c67db3f23656ab231a11c1e8683216f7c61cc6b706c91.png"
SCALE = 3
SIZE = 256
CENTER = np.array([126.7, 128.1])


def smooth(low, high, x):
    x = np.clip((x-low)/(high-low), 0., 1.)
    return x*x*(3.-2.*x)


def cubic(control, count=50):
    t = np.linspace(0., 1., count)
    p, a, b, q = np.asarray(control)
    return (p[:,None]*(1-t)**3+3*a[:,None]*t*(1-t)**2+
            3*b[:,None]*t*t*(1-t)+q[:,None]*t**3).T


def capillaries(side, xx, yy):
    # Each globe has its own small marginal circulation. Daughter branches
    # taper before the clear cornea; the one lateral fork is more distinct.
    rng = np.random.default_rng(613 if side == 0 else 661)
    image = Image.new("L", (SIZE*SCALE, SIZE*SCALE))
    pen = ImageDraw.Draw(image)
    def stroke(path, width, strength):
        for j, (a, b) in enumerate(zip(path, path[1:])):
            u = j/(len(path)-1)
            w = max(1, round(SCALE*width*(1.-.67*u)))
            pen.line([tuple(a*SCALE),tuple(b*SCALE)],fill=int(strength*(1.-.63*u)),width=w)
    nasal = .34 if side == 0 else -.18
    for i in range(12 if side == 0 else 10):
        at = (i+.30+rng.uniform(-.20,.20))*2*math.pi/(12 if side == 0 else 10)+nasal
        radial = np.array([math.cos(at), math.sin(at)])
        lateral = np.array([-radial[1],radial[0]])
        start = CENTER + rng.uniform(74.,94.)*radial
        end = CENTER + rng.uniform(31.4,54.)*radial + rng.uniform(-3.,3.)*lateral
        reach = end-start
        bend = rng.uniform(-9.,9.)
        curve = cubic([start,start+.27*reach+bend*lateral,end-.37*reach-.7*bend*lateral,end])
        u = np.linspace(0.,math.pi,len(curve))[:,None]
        curve += (.64*np.sin(u*6.+at)+.28*np.sin(u*11.))*np.sin(u)*lateral
        scale = rng.uniform(.68,1.25)
        contrast = rng.uniform(111.,184.) if i%3 else rng.uniform(161.,203.)
        stroke(curve,scale,contrast)
        for k in range(1 if i%3 else 2):
            j = int(rng.uniform(.20,.61)*len(curve))
            p = curve[j]
            drift = (-1 if (i+k)%2 else 1)*rng.uniform(5.8,12.)*lateral
            stop = p + rng.uniform(.12,.31)*reach + drift
            daughter = cubic([p,p+.08*reach,p+.15*reach+.48*drift,stop],24)
            stroke(daughter,scale*.57,contrast*.71)
    softened = image.filter(ImageFilter.GaussianBlur(.48*SCALE))
    detail=np.asarray(image.resize((SIZE,SIZE),Image.Resampling.LANCZOS),float)/255
    spread=np.asarray(softened.resize((SIZE,SIZE),Image.Resampling.LANCZOS),float)/255
    return .63*detail+.37*spread


def eye(base, side, tired):
    y,x=np.mgrid[:SIZE,:SIZE]; dx=x+.5-CENTER[0];dy=y+.5-CENTER[1]
    radius = np.hypot(dx,dy)
    theta = np.arctan2(dy,dx)
    noise = np.random.default_rng(821+side).normal(size=(SIZE,SIZE))
    luminance = np.einsum("...i,i->...",base,[.2627,.678,.0593])
    iris_color = 1.-smooth(23.9,28.45,radius)
    # Preserve the source's slightly uneven dark iris rim, original pupil
    # and elevated corneal gleam, including its highlight over the pupil.
    gleam = smooth(91.,184.,luminance)*(1.-smooth(12.,22.,radius))
    pupil = (1.-smooth(8.6,11.5,radius))*(1.-gleam)
    rim = smooth(19.8,25.5,radius)
    strands = (.45*np.sin(29*theta+.12*radius+2.*np.sin(theta*4+side))+
               .34*np.sin(61*theta-.17*radius+side)+.21*np.sin(103*theta+.34*radius))
    trabeculae = smooth(9.,13.,radius)*(1.-smooth(20.,25.,radius))
    stone = 81.+.68*luminance + 12.4*trabeculae*strands+3.*np.sin(5*theta+side)+2.*noise
    stone *= (1.-.48*rim)
    iris = np.stack([stone*.94+1.,stone*.99+1.,stone*1.025+1.],axis=-1)
    flecks = np.maximum(0.,np.sin(8.*theta-.37*radius+side)-.86)*trabeculae
    iris += flecks[...,None]*np.array([27.,19.,3.])
    iris = iris*(1.-pupil[...,None])+base*pupil[...,None]
    iris = iris*(1.-gleam[...,None])+base*gleam[...,None]
    # These are the original curved whites, already shaded at their margins.
    sclera = np.stack([.79*luminance+48.,.81*luminance+40.,.81*luminance+34.],axis=-1)
    if tired:
        sign = 1. if side==0 else -1.
        nasal = np.exp(-((dx-57.*sign)/23.)**2-((dy+2.)/25.)**2)
        temporal = np.exp(-((dx+63.*sign)/26.)**2-((dy-7.)/17.)**2)
        redness = (.57*nasal+.30*temporal+.10)*smooth(27.,49.,radius)
        sclera += redness[...,None]*np.array([10.,-18.,-21.])
        veins = capillaries(side,x,y)*smooth(28.,32.,radius)
        sclera += veins[...,None]*np.array([2.,-46.,-45.])
    painted = sclera*(1.-iris_color[...,None])+iris*iris_color[...,None]
    return Image.fromarray(np.uint8(np.clip(painted,0,255)))


def main():
    base=np.asarray(Image.open(SOURCE).convert("RGB").crop((512,256,768,512)),float)
    atlas=Image.new("RGB",(SIZE*2,SIZE*2))
    for side in range(2):
        for tired in range(2):
            atlas.paste(eye(base,side,tired),(side*SIZE,tired*SIZE))
    with tempfile.TemporaryDirectory(prefix="senn-native-eyes-") as tmp:
        image=Path(tmp)/"optical.png"
        atlas.save(image)
        subprocess.run([os.environ.get("GODOT","godot"),"--headless","--audio-driver","Dummy",
            "--path",str(GAME),"--script",str(HERE/"bake_eyes.gd"),"--",str(image)],check=True)


if __name__ == "__main__":
    main()
