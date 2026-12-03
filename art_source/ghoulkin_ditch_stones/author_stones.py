"""Fit trapped river stones and a small speech crease against the actual M01.

Run with the project art Python; Godot reads the retained native skin, UVs,
four tooth solids and mouth seam. The only persisted output is the new mesh.
"""
import json
import math
from pathlib import Path
import subprocess
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"


def unit(v):
    return v / max(np.linalg.norm(v), 1e-12)


class Part:
    def __init__(self):
        self.v, self.i = [], []

    def vertex(self, p, n, uv, future=None, future_normal=None):
        move = future - p if future is not None else np.zeros(3)
        turn = future_normal - n if future_normal is not None else np.zeros(3)
        self.v.append(np.r_[p, n, uv, move, turn].round(8).tolist())
        return len(self.v) - 1

    def triangle(self, a, b, c, out):
        p, q, r = (np.array(self.v[i][:3]) for i in (a, b, c))
        if np.dot(np.cross(q-p,r-p),out) > 0:
            b, c = c, b
        self.i.extend([a,b,c])

    def quad(self, a,b,c,d,out):
        self.triangle(a,b,c,out)
        self.triangle(a,c,d,out)

    def pack(self):
        return dict(v=self.v, i=self.i)


class Face:
    def __init__(self, donor):
        self.v = np.array(donor["v"])
        ids = np.array(donor["i"]).reshape(-1, 3)
        self.tri = self.v[ids]
        self.origins = self.tri[:, 0, :2]
        self.b = self.tri[:, 1, :2] - self.origins
        self.c = self.tri[:, 2, :2] - self.origins
        self.d = self.b[:,0]*self.c[:,1] - self.b[:,1]*self.c[:,0]
        self.d[np.abs(self.d)<1e-12] = np.nan

    def at(self, x, y):
        o = [x,y] - self.origins
        s = (o[:,0]*self.c[:,1] - o[:,1]*self.c[:,0]) / self.d
        t = (self.b[:,0]*o[:,1] - self.b[:,1]*o[:,0]) / self.d
        w = np.column_stack((1.-s-t, s, t))
        mask = np.flatnonzero(np.min(w,axis=1) >= -1e-6)
        if not len(mask):
            raise ValueError(f"No original facial skin at {(x,y)}")
        values = np.einsum("ij,ijk->ik",w[mask],self.tri[mask])
        nearest = values[values[:,2].argmax()]
        return nearest[:3], unit(nearest[3:6]), nearest[6:8]


def tooth_solids(donor):
    p = np.array(donor["v"])[:, :3]
    f = np.array(donor["i"]).reshape(-1, 3)
    _, weld = np.unique(p.round(6),axis=0,return_inverse=True)
    roots = list(range(max(weld)+1))
    def root(j):
        while roots[j] != j:
            roots[j] = roots[roots[j]]
            j = roots[j]
        return j
    for a,b,c in weld[f]:
        origin = root(a)
        roots[root(b)] = roots[root(c)] = origin
    labels = np.array([root(j) for j in weld[f[:,0]]])
    solids = [p[f[labels==j]] for j in np.unique(labels)]
    return sorted(solids,key=lambda solid:solid[:, :, 0].mean())


def tooth_section(solid, height):
    points = solid.reshape(-1,3)
    y = np.clip(height,points[:,1].min()+1e-7,points[:,1].max()-1e-7)
    out = []
    for tri in solid:
        for a,b in zip(tri,np.roll(tri,-1,axis=0)):
            if (a[1]-y)*(b[1]-y)<=0 and abs(a[1]-b[1])>1e-10:
                out.append(a[0] + (b[0]-a[0])*(y-a[1])/(b[1]-a[1]))
    return min(out), max(out)


class Seam:
    def __init__(self, donor):
        p = np.array(donor["v"])[:, :3]
        # Same ring can have hard normal/UV seams. Each x section describes a
        # real cross section of the existing dark line above the hanging teeth.
        self.stations = []
        for x in np.unique(p[:,0].round(5)):
            ring = p[np.abs(p[:,0]-x)<6e-6]
            self.stations.append([x,ring[:,1].min(),ring[:,1].max(),ring[:,2].max()])
        self.stations = np.array(self.stations)

    def __call__(self,x):
        return np.array([np.interp(x,self.stations[:,0],self.stations[:,j]) for j in (1,2,3)])


def lip_and_crease(face,seam):
    # The donor has a complete connected face and no moving jaw. The upper
    # wall of this tiny pocket seats inside its existing dark seam. The outer
    # border samples the actual peat-skin UVs and normals along the lower edge.
    gap, lip = Part(), Part()
    prior_gap, prior_lip = None, None
    for x in np.linspace(-.029,.0295,53):
        lo,hi,front = seam(x)
        fullness = max(0.,1.-((x-.00025)/.02925)**2)**1.4
        drop = .0045*fullness*(1.+.08*math.sin(x*115.))
        # At rest the crease occupies just the lower tangent of the donor seam.
        def surface(y, lift):
            point, normal, uv = face.at(x,y)
            point = point.copy()
            point[2] += lift
            return point, normal, uv
        root_y = lo+.00084
        border_y = lo-.00048*fullness
        source_front = face.at(x,root_y)[0][2]
        # The actual original seam arches over this skin, including a change
        # of depth at the two incisors. Overlap its lower tangent by 0.15mm.
        accent = max(.0004,front-source_front-.00048)
        gr=[]
        for t in (0.,.38,.76,1.):
            y = (1-t)*root_y + t*border_y
            end_y = y-drop*t
            lift = accent*(1.-.39*t)+.00016*math.sin(t*math.pi)
            p,n,uv = surface(y,lift); q,nn,_ = surface(end_y,lift)
            gr.append(gap.vertex(p,n,uv,q,nn))
        lr=[]
        for t in (0.,.22,.55,.81,1.):
            depth = .0028*fullness+.00012
            y=border_y-depth*t
            end_y=y-drop*(1.-.36*t)
            lift=accent*(1.-t)**2*.64+fullness*.00072*math.sin(t*math.pi)+.00006
            p,n,uv=surface(y,lift); q,nn,_=surface(end_y,lift)
            lr.append(lip.vertex(p,n,uv,q,nn))
        for part, row, prev in ((gap,gr,prior_gap),(lip,lr,prior_lip)):
            if prev:
                for i in range(len(row)-1):
                    part.quad(prev[i],row[i],row[i+1],prev[i+1],[0,0,1])
        prior_gap,prior_lip=gr,lr
    return gap,lip


def pebbles(face,seam,teeth):
    if len(teeth)!=4:
        raise ValueError("Expected the four retained M01 tooth solids")
    p = Part()
    centres, widths = [],[]
    for slot,(left,right) in enumerate(zip(teeth,teeth[1:])):
        lx=left[:,:,0].max(); rx=right[:,:,0].min()
        probe=(lx+rx)*.5
        y=seam(probe)[0]-(.0015,.0020,.0018)[slot]
        half_y=(.0027,.0041,.0036)[slot]
        depth=(.0026,.0035,.0031)[slot]
        # At each latitude, including the upper/lower shoulders of the stone,
        # the physical tooth faces bound its available interval. Their enamel
        # widens rapidly toward the gum. Leave a narrow dark contact line.
        def available(elevation):
            a=tooth_section(left,elevation)[1]+.00020
            b=tooth_section(right,elevation)[0]-.00020
            return (a+b)*.5,max(0.,(b-a)*.5)
        center_x,radius=available(y)
        rows=[]; actual=[]
        for iy in range(15):
            angle=-math.pi*.5+math.pi*iy/14
            height=y+half_y*math.sin(angle)
            cx,rx=available(height)
            section=max(.0005, math.cos(angle)**.78)
            row=[]
            for ix in range(29):
                theta=math.tau*ix/28.
                irregular=1.+.046*math.sin(3*theta+.73*slot)*section+.03*math.cos(5*theta+angle)
                dx=math.cos(theta)*rx*.92*section*min(1.065,irregular)
                x=cx+dx
                base,_,_=face.at(x,height)
                # The rear half settles into the real native mouth. The three
                # uneven crowns sit just proud of it. Never cover a tooth.
                h=seam(x)
                behind=face.at(x,(h[0]+h[1])*.5)[0][2]
                z=base[2]+(h[2]-behind)*.67-.0002+depth*math.sin(theta)*section*irregular
                point=np.array([x,height,z])
                uv=[(slot+.5+.45*(x-cx)/max(rx,.0005))/3.,.5-.46*(height-y)/half_y]
                row.append((point,uv))
                actual.append(point)
            rows.append(row)
        ids=[]
        for iy,row in enumerate(rows):
            out=[]
            for ix,(point,uv) in enumerate(row):
                j = ix%28
                tangent=rows[iy][(j+1)%28][0]-rows[iy][(j-1)%28][0]
                vertical=rows[min(14,iy+1)][j][0]-rows[max(0,iy-1)][j][0]
                normal=unit(np.cross(vertical,tangent))
                if iy==0:normal=np.array([0.,-1.,0.])
                if iy==14:normal=np.array([0.,1.,0.])
                out.append(p.vertex(point,normal,uv))
            ids.append(out)
        for iy in range(14):
            for ix in range(28):
                a,b=ids[iy][ix],ids[iy][ix+1]
                c,d=ids[iy+1][ix+1],ids[iy+1][ix]
                out=np.array(p.v[a][3:6])+p.v[c][3:6]
                p.quad(a,b,c,d,out)
        actual=np.array(actual)
        front=rows[7][7][0]
        centres.append(front.round(7).tolist())
        widths.append(round(float(np.ptp(actual[:,0]))*1000,2))
    return p,centres,widths


def finish_maps(directory):
    # One continuous stone veining pattern in each atlas cell. The quartz
    # seams have an interrupted, diffuse surface in contrast with damp shale.
    rng=np.random.default_rng(1846)
    size=112
    yy,xx=np.mgrid[0:size,0:size]/(size-1)
    colour=[]; rough=[]
    for i in range(3):
        seam=np.abs(yy-(.32+i*.12+(.23-i*.17)*xx+.056*np.sin(5*xx+i)+.012*np.sin(19*xx)))
        width=(.014,.020,.012)[i]
        vein=np.exp(-(seam/width)**2)*(.72+.22*np.sin(4*xx+1.2*i))
        dust=np.exp(-(np.abs(seam-.031)/.006)**2)*.17
        weight=np.clip(vein+dust,0,1)[:,:,None]
        base=np.array([(78,82,73),(111,100,83),(88,91,94)][i])
        chalk=np.array([(156,152,132),(188,176,147),(163,164,153)][i])
        sediment=(2.8*np.sin(22*yy+5*xx+i)+1.4*np.cos(47*yy+7*xx)+rng.normal(0,1.4,xx.shape))[:,:,None]
        colour.append(np.clip(base*(1-weight)+chalk*weight+sediment,0,255).astype(np.uint8))
        rough.append(np.clip((.32+.07*i+vein*.11+.018*np.sin(xx*17+yy*11))*255,0,255).astype(np.uint8))
    Image.fromarray(np.hstack(colour)).save(directory/'pebbles.png')
    Image.fromarray(np.hstack(rough)).save(directory/'roughness.png')


def main():
    with tempfile.TemporaryDirectory(prefix="ashen-ditch-mouth-") as temp:
        path=Path(temp)
        godot=["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
               "--script",str(HERE/"cook_stones.gd"),"--"]
        subprocess.run(godot+["source",temp],check=True)
        source=json.loads((path/"donor.json").read_text())
        face,seam=Face(source["skin"]),Seam(source["mouth"])
        throat,lip=lip_and_crease(face,seam)
        stones,centres,widths=pebbles(face,seam,tooth_solids(source["teeth"]))
        mark=centres[1]
        result=dict(throat=throat.pack(),lip=lip.pack(),stones=stones.pack(),
                    head=source["head_bind"],skin_surface=source["skin"]["surface"],
                    mouth_surface=source["mouth"]["surface"],pebble=mark,centres=centres,
                    outward=face.at(mark[0],mark[1])[1].round(7).tolist(),widths_mm=widths)
        (path/"fitted.json").write_text(json.dumps(result,separators=(",",":")))
        finish_maps(path)
        subprocess.run(godot+["cook",temp],check=True)


if __name__=="__main__":
    main()
