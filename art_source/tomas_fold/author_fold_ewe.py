"""Author Toma's two hill ewes from one untextured, jointed wool-and-horn figure.

Run with the art Python in the checkout, then cook the emitted mesh using bake_fold_ewe.gd.
Metres, +Z toward muzzle. Hooves carry weight at y=0; head and ears have real pivots.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

rng = np.random.default_rng(1717)
TAU = math.tau
UP = np.array([0., 1., 0.])
HEAD = np.array([0., .746, .340])
JAW = np.array([0., .754, .522])
parts = {}


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


class Part:
    def __init__(self, name, origin):
        self.name = name
        self.origin = np.array(origin)
        self.p, self.c, self.tris = [], [], []
        parts[name] = self

    def rings(self, points, colors, across):
        points = np.array(points)
        rows, cols = points.shape[:2]
        start = len(self.p)
        self.p.extend((points - self.origin).reshape(-1, 3))
        self.c.extend(np.broadcast_to(colors, points.shape).reshape(-1, 3))
        for j in range(rows-1):
            for i in range(cols):
                a = j*cols+i
                b = j*cols+(i+1)%cols
                c, d = b+cols, a+cols
                for tri in [(a,b,c),(a,c,d)]:
                    v = points.reshape(-1,3)[list(tri)]
                    out = np.cross(v[1]-v[0], v[2]-v[0])
                    if np.linalg.norm(out) < 1e-10:
                        continue
                    order = tri if np.dot(out, across(j,i,v.mean(axis=0)))>0 else tri[::-1]
                    self.tris.append(tuple(start+t for t in order))

    def data(self):
        p, tri = np.array(self.p), np.array(self.tris)
        normals = np.zeros_like(p)
        area = np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]])
        for i in range(3):
            np.add.at(normals, tri[:,i], area)
        normals /= np.maximum(np.linalg.norm(normals, axis=1)[:,None], 1e-12)
        return dict(origin=self.origin.tolist(), points=p.round(6).reshape(-1).tolist(),
                    normals=normals.round(5).reshape(-1).tolist(),
                    colors=np.array(self.c).clip(0,1).round(4).reshape(-1).tolist(),
                    indices=tri[:,::-1].reshape(-1).tolist())  # Godot uses clockwise fronts.


def tube(part, centers, radii, color, sides=10, axis=(1,0,0), twist=0):
    c = np.array(centers)
    angles = np.arange(sides)*TAU/sides+twist
    rings = []
    for j,(a,b) in enumerate(radii):
        direction = unit(c[min(j+1,len(c)-1)]-c[max(j-1,0)])
        u = unit(np.array(axis)-direction*np.dot(direction,axis))
        v = unit(np.cross(direction,u))
        rings.append(c[j] + np.cos(angles)[:,None]*u*a + np.sin(angles)[:,None]*v*b)
    part.rings(rings, color, lambda j,i,p: p-(c[j]+c[j+1])*.5)


def egg(part, center, axes, color, rows=8, cols=14):
    # Columns of axes are radius vectors. The poles retain a narrow cap.
    basis = np.array(axes).T
    phi = np.linspace(-math.pi/2+.006, math.pi/2-.006, rows)
    theta = np.arange(cols)*TAU/cols
    sphere = np.array([np.array([np.cos(theta)*math.cos(p),
                      np.full(cols, math.sin(p)), np.sin(theta)*math.cos(p)]).T for p in phi])
    part.rings(np.array(center)+sphere@basis.T, color, lambda j,i,p: p-center)


def blob(part, c, size, col, rows=8, cols=14):
    egg(part, np.array(c), np.diag(size), col, rows, cols)


def leg(body, side, fore):
    x=side*(.135 if fore else .159)
    stagger=(.035 if side==1 else -.018)
    if fore:
        path=[(x,.60,.27),(x*1.10,.47,.29),(x*1.05,.32,.28),
              (x,.23,.306),(x,.115,.294),(x,.062,.315)]
        widths=[(.112,.125),(.085,.084),(.048,.053),(.047,.040),(.034,.029),(.041,.045)]
    else:
        path=[(x,.62,-.29),(x*1.05,.49,-.323),(x*1.10,.37,-.245),
              (x*1.06,.227,-.354),(x,.107,-.331),(x,.059,-.30)]
        widths=[(.134,.165),(.112,.130),(.068,.071),(.053,.059),(.036,.032),(.043,.045)]
    path=np.array(path)+[0,0,stagger]
    leg_colors=np.array([[.62,.57,.47],[.59,.53,.43],[.47,.405,.315],
                         [.46,.40,.32],[.34,.30,.245],[.30,.265,.225]])[:,None,:]
    tube(body,path,widths,leg_colors,12)
    hx,_,hz=path[-1]
    for toe in (-1,1):
        # Each claw has a relatively tall heel, a flat sole and a forward bevel.
        centers=[(hx+toe*.020,.002,hz+.019),(hx+toe*.020,.009,hz+.020),
                 (hx+toe*.019,.034,hz+.025),(hx+toe*.016,.061,hz+.001),
                 (hx+toe*.013,.074,hz-.008)]
        tube(body,centers,[(.016,.043),(.020,.047),(.021,.046),(.017,.032),(.011,.015)],
             np.array([.24,.215,.193])+toe*.014,10)
        blob(body,(hx+toe*.025,.094,hz-.031),(.008,.016,.009),(.31,.274,.225),5,8)


def fleece(body):
    # Broad pelvis, comparatively narrow shoulders, deep rib basket and a tucked neck.
    knots=np.array([[-.55,.596,.014,.032],[-.51,.616,.155,.171],
                    [-.40,.622,.219,.241],[-.22,.630,.251,.266],
                    [.0,.631,.252,.255],[.18,.650,.227,.250],
                    [.32,.671,.206,.238],[.43,.696,.156,.181],[.49,.707,.064,.087]])
    z_values=np.linspace(knots[0,0],knots[-1,0],39)
    thetas=np.arange(64)*TAU/64
    # Locks share one continuous fleece. Uneven centers make curled tips and shadow channels
    # across the back, while the belly ends in dirtier and less springy hanging locks.
    seeds=[]
    for ring in range(15):
        for t in range(22):
            seeds.append([-.53+(ring+rng.uniform(-.35,.35))*.071,
                (t+(ring%2)*.43+rng.uniform(-.30,.30))*TAU/22,
                rng.uniform(.008,.023),rng.uniform(.033,.052),rng.uniform(.11,.17)])
    seeds=np.array(seeds)
    points,colors=[],[]
    for z in z_values:
        y,rx,ry=[np.interp(z,knots[:,0],knots[:,i]) for i in (1,2,3)]
        ring,tints=[],[]
        for t in thetas:
            st,ct=math.sin(t),math.cos(t)
            da=(t-seeds[:,1]+math.pi)%TAU-math.pi
            d=((z-seeds[:,0])/seeds[:,3])**2+(da/seeds[:,4])**2
            best=np.argpartition(d,1)[:2]
            high=max(seeds[k,2]*math.exp(-.63*d[k]) for k in best)
            high *= min(1,(z+.55)*24+.1,(.49-z)*28+.1)
            hangs=max(0,-st-.19)
            ring.append([ct*(rx+high),y+st*(ry+high)-hangs*high*.9,z])
            mott=.018*math.sin(13*z+2*t)+.013*math.sin(29*z-7*t)
            dust=hangs*.16+max(0,-z-.29)*.12
            col=np.array([.738,.685,.569])+(high-.008)*1.6+mott
            col-=dust*np.array([1.,1.02,.97])
            tints.append(col)
        points.append(ring)
        colors.append(tints)
    body.rings(points,colors,lambda j,i,p:p-np.array([0.,.635,(z_values[j]+z_values[j+1])*.5]))
    # Occasional pointed staples at the throat and belly break the stuffed-toy outline.
    for j in range(36):
        s=(-1,1)[j%2]
        z=rng.uniform(-.46,.35)
        y,rx,ry=[np.interp(z,knots[:,0],knots[:,i]) for i in (1,2,3)]
        t=rng.uniform(.46,1.08)
        base=np.array([s*rx*math.cos(t),y-ry*math.sin(t),z])
        tube(body,[base+[0,.013,0],base+[s*.004,-.008,-.005],
                   base+[s*.007,-rng.uniform(.026,.043),-.012]],
             [(.010,.023),(.012,.021),(.001,.001)],(.615,.558,.457),7)
    tube(body,[(0,.72,-.49),(0,.674,-.548),(.005,.577,-.567),(.009,.528,-.575)],
         [(.064,.06),(.075,.061),(.047,.042),(.014,.012)],(.64,.584,.474),12)


def face(head):
    # Long, gently convex nasal bridge, dark flattened muzzle; cheek is broad under the eye.
    profile=np.array([[.302,.783,.072,.078],[.360,.823,.105,.118],[.414,.854,.119,.124],
                      [.472,.854,.118,.117],[.528,.823,.096,.098],[.594,.793,.080,.078],
                      [.643,.758,.066,.063],[.677,.739,.059,.045],[.695,.739,.046,.032]])
    theta=np.arange(28)*TAU/28
    points=[]; colors=[]
    for z,y,rx,ry in profile:
        ring=np.array([rx*np.cos(theta),y+ry*np.sin(theta),np.full(len(theta),z)]).T
        points.append(ring)
        forehead=max(0,1-abs(z-.414)*8)
        shades=[]
        for t in theta:
            crown=forehead*max(0,math.sin(t))*.22
            mid=(z-.30)/.40
            shades.append(np.array([.465,.413,.331])+crown-mid*.095+
                          .012*math.sin(t*7+z*37))
        colors.append(shades)
    head.rings(points,colors,lambda j,i,p:p-np.array([0.,(profile[j,1]+profile[j+1,1])*.5,p[2]]))
    # The divided upper lip stays on the muzzle when the near ewe calls.
    jaw=Part("LowerJaw", JAW)
    blob(jaw,(0.,.720,.614),(.060,.041,.085),(.385,.331,.265),9,18)
    blob(jaw,(0.,.743,.639),(.043,.012,.050),(.316,.177,.151),8,16)
    blob(jaw,(0.,.750,.651),(.030,.006,.037),(.467,.280,.255),7,16)
    blob(head,(0.,.712,.656),(.042,.010,.039),(.226,.146,.132),8,16)
    blob(head,(0.,.741,.685),(.058,.028,.025),(.225,.205,.185),8,18)
    for s in (-1,1):
        blob(head,(s*.030,.748,.703),(.014,.006,.005),(.095,.088,.078),5,10)
        tube(head,[(0,.730,.706),(s*.013,.721,.700),(s*.032,.714,.684),(s*.052,.712,.662)],
             [(.002,.002),(.0025,.002),(.0022,.002),(.001,.001)],(.18,.151,.132),6,axis=(0,1,0))
        # A sheep eye has a wide, horizontal pupil and a raised orbital rim.
        n=unit(np.array([s*.96,.07,.24])); h=unit(np.cross(UP,n)); v=unit(np.cross(n,h))
        c=np.array([s*.103,.877,.501])
        for depth,width,height,col in [(0.,.039,.029,(.364,.306,.227)),
                (.007,.029,.018,(.19,.163,.119)),(.012,.023,.013,(.51,.393,.211)),
                (.016,.016,.0038,(.08,.075,.061))]:
            egg(head,c+n*depth,[h*width,v*height,n*(.010 if depth==0 else .0045)],col,6,14)
        blob(head,c+n*.019+h*.005+v*.005,(.0021,.0022,.0021),(.76,.73,.65),5,6)
    tube(head,[(0,.787,.362),(0,.822,.409),(0,.889,.448),(0,.920,.466)],
         [(.106,.117),(.116,.125),(.105,.096),(.074,.048)],(.65,.583,.467),16)


def ear(side):
    root=np.array([side*.083,.904,.401])
    p=Part("EarLeft" if side==1 else "EarRight",root)
    # Pointed pinna folds round the darker inner boat, open toward the lane.
    rows=[]; colors=[]
    theta=np.arange(14)*TAU/14
    for t,width,depth in [(0,.026,.021),(.19,.042,.026),(.50,.052,.017),
                           (.76,.042,.013),(.92,.023,.008),(1,.002,.002)]:
        c=root+[side*(.193*t),.019*math.sin(t*math.pi)-.045*t,-.031*t]
        ring=[]; shades=[]
        for a in theta:
            y=math.cos(a); z=math.sin(a)
            ring.append(c+[0,y*width,z*depth-max(0,z)**3*depth*.76])
            inward=max(0,z)*math.sin(t*math.pi)
            shades.append(np.array([.545,.475,.381])*(1-inward)+np.array([.541,.389,.338])*inward)
        rows.append(ring);colors.append(shades)
    p.rings(rows,colors,lambda j,i,pos: np.array([0.,pos[1]-np.mean(np.array(rows[j])[:,1]),pos[2]-np.mean(np.array(rows[j])[:,2])]))


body=Part("FleeceAndFeet",[0.,0.,0.])
for side in (-1,1):
    for fore in (False,True):
        leg(body,side,fore)
fleece(body)
head=Part("ListeningHead",HEAD)
face(head)
for sign in (-1,1): ear(sign)
def bleat():
    # One short nasal call. The throat catches twice on the sustained vowel.
    rate=22050
    t=np.arange(int(rate*.88))/rate
    pitch=np.interp(t,[0.,.10,.27,.54,.74,.88],[153.,185.,198.,183.,158.,144.])
    pitch+=4.1*np.sin(TAU*(7.0*t+.35*t*t))+1.7*np.sin(TAU*3.2*t)
    cycle=np.cumsum(pitch)/rate
    formant=np.interp(t,[0.,.24,.56,.88],[424.,613.,571.,432.])
    voice=np.zeros_like(t)
    for k in range(1,22):
        hz=k*pitch
        nasal=.95*np.exp(-.5*((hz-formant)/126.)**2)
        upper=.67*np.exp(-.5*((hz-1290.)/175.)**2)+.37*np.exp(-.5*((hz-2460.)/290.)**2)
        voice+=(.18+nasal+upper)*np.sin(TAU*k*cycle+.17*k)/k**.86
    envelope=np.interp(t,[0.,.045,.13,.29,.54,.73,.88],[0.,.10,.79,1.,.83,.51,0.])
    breaks=1.-.21*np.exp(-((t-.38)/.040)**2)-.24*np.exp(-((t-.59)/.035)**2)
    breath=np.random.default_rng(1773).normal(0.,.011,len(t))
    signal=(voice*breaks+breath)*envelope
    return np.int16(signal*(21800./np.max(np.abs(signal)))).astype("<i2").tobytes()


def export(folder):
    pattern=folder/"ashenoath_fold_ewe.json"
    with pattern.open("w") as out:
        json.dump({name:p.data() for name,p in parts.items()},out,separators=(",",":"))
    pattern.with_suffix(".pcm").write_bytes(bleat())
    return pattern


if __name__ == "__main__":
    if "--cook" in sys.argv:
        here=Path(__file__).resolve().parent
        game=here.parents[1]/"outputs/AshenOathTheRoadBetweenCrowns"
        with tempfile.TemporaryDirectory(prefix="tomas-fold-") as tmp:
            pattern=export(Path(tmp))
            subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(game),
                            "--script",str(here/"bake_fold_ewe.gd"),"--",str(pattern)],check=True)
        subprocess.run([sys.executable,str(here.parent/"character_resource_blocks/finish.py"),
                        str(game/"assets/narrative_props/greyfen/fold_ewe.scn")],check=True)
    else:
        export(Path("/tmp"))
