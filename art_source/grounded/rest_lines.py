"""Secondary facial planes for the two retained private-anatomy UV layouts.
Run in Blender's background interpreter. This is a tangent relief map, not
a facial decal. Every texel outside the two cheek/forehead charts is flat.
"""
import sys
import os
from pathlib import Path
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parent))
from bind_body import Body, hill, ramp, islands

work = Path(os.environ['AO_STUDIO'])
resolution = np.array([1024,512])


def project(p):
    # Interpolate the imported face itself. Eyeballs, sockets, tongue, scalp
    # and the backs of the ears do not participate in the cheek normal bake.
    group = islands(p)[0]
    tri = p.tri[np.isin(p.tri,group).all(axis=1)]
    bounds = p.uv[group]*resolution-.5
    low, high = np.floor(bounds.min(0)).astype(int)-1, np.ceil(bounds.max(0)).astype(int)+2
    uv = p.uv*resolution-.5-low
    image = np.zeros((*(high-low)[::-1],3),np.float64)
    for face in tri:
        t = uv[face]
        x0,y0 = np.ceil(t.min(0)).astype(int)
        x1,y1 = np.floor(t.max(0)).astype(int)+1
        if x0>=x1 or y0>=y1:continue
        change = t[1:]-t[0]
        if abs(np.linalg.det(change))<1.e-7:continue
        y,x = np.mgrid[y0:y1,x0:x1]
        duv = (np.stack((x,y),axis=-1)-t[0])@np.linalg.inv(change)
        weights = np.dstack([1.-duv.sum(2),duv])
        inside = (weights.min(2)>-1.e-6)
        image[y[inside],x[inside]] = weights[inside] @ p.orig[face] * 1000.
    return low, image


def surface(positions, eye):
    # All measurements are in mm relative to the imported eye centre.
    x,y,z = np.moveaxis(positions,2,0)
    a = abs(x)
    h = y-eye
    flank = ramp((z-12)/40.)
    # A broken brow, two low forehead planes and a shallow lower orbital rim.
    forehead = hill(a,21,34)*hill(h,39,18)
    brow = h - .65*np.sin(x*.2) + 4.2*(a/54.)**2
    shape = forehead*(-.63*hill(brow,39,2.3)-.43*hill(brow,49,2.1))
    shape += hill(h,25,15)*(-.68*hill(a,5+.06*(h-18),2.3)+.4*hill(a,12,4))
    orbital = h + 13.-7.*((a-34.)/19.)**2
    shape += hill(a,34,18)*(-.89*hill(orbital,0.,2.6)+.73*hill(orbital,4.,3.8))*hill(h,-11,9)
    corner = hill(a,56,8)
    shape -= corner*(.38*hill(h,-1.+.32*(a-55),2.4)+.48*hill(h,-7.-.41*(a-55),2.4))
    # Look for the change of plane beside the nose and above the lip.
    crease = a - (17.-.49*(h+51)-.006*(h+69)**2)
    shape += hill(h,-65,22)*(-1.03*hill(crease,0.,2.5)+.83*hill(crease,5.,4.5))
    shape += .53*hill(h,-59,6.5)*(hill(a,5.,2.9)-.71*hill(a,0.,3.8))
    shape -= .85*hill(h,-86,3.6)*hill(a,0.,17)
    shape += .86*hill(h,-27,8.5)*hill(a,42,19)
    shape += .44*hill(a,0,6.)*hill(h,-26,30.)
    # Slight irregularity below the planes. The mip chain rolls this away.
    grit = np.random.default_rng(246).normal(size=h.shape)
    return (shape+.09*grit)*flank


def bake():
    signal = np.zeros((*resolution[::-1],2))
    for code in ("P01","C03"):
        body = Body(work,code)
        origin,positions = project(body.parts[0])
        visible = positions[:,:,1]>0
        height = surface(positions,body.skeleton["Face_Eye_L"][1]*1000)
        grad = []
        for axis,sign in [(1,-1),(0,1)]:
            a = np.roll(positions,1,axis)
            b = np.roll(positions,-1,axis)
            stride = np.linalg.norm(a-b,axis=-1)
            slope = (np.roll(height,-1,axis)-np.roll(height,1,axis))/np.maximum(1.,stride)
            grad.append(sign*visible*slope*(stride<14.))
        normal = np.stack(grad,axis=2)
        x,y = origin
        h,w = height.shape
        signal[y:y+h,x:x+w] = normal / np.sqrt(1.+(normal**2).sum(2,keepdims=True))
        print(code, visible.sum(), np.abs(normal).max())
    packed = np.rint(np.clip(127.5+127.5*signal,0,255)).astype(np.uint8)
    packed.tofile(work/"bakes/rest_lines.rg")


bake()
