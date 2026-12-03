"""Pressed bay coat on the near foreleg formerly dressed in linen at Toma's fold."""
import json
import math
from pathlib import Path
import random
import subprocess
import tempfile

import numpy as np

from author_mare import Horse, PROJECT, V, colour, dump_surface, unit

HERE = Path(__file__).resolve().parent
OUT = PROJECT/"assets/narrative_props/greyfen/brams_mare_parted_foreleg.res"


class Cannon:
    def __init__(self, horse):
        self.horse = horse
        # Leg_section measures the axis of the very same cannon used for the
        # linen. Project onto the finished, rounded detailed skin at every tip.
        _, points, normals, weights = next(p for p in horse.coat() if p[0] == "Main")
        use = ((points[:,:,0].min(axis=1) > .03) & (points[:,:,2].min(axis=1) > .28)
               & (points[:,:,1].max(axis=1) > .23) & (points[:,:,1].min(axis=1) < .43))
        self.p, self.n, self.w = points[use], normals[use], weights[use]
        self.e1, self.e2 = self.p[:,1]-self.p[:,0], self.p[:,2]-self.p[:,0]
        self.axis = {}

    def surface(self, angle, y):
        key = round(y/.004)
        if key not in self.axis:
            ring = self.horse.leg_section(key*.004)
            self.axis[key] = (ring[0][0] + ring[24][0])*.5
        radial = V([math.cos(angle),0.,math.sin(angle)])
        origin = V([self.axis[key][0],y,self.axis[key][1]]) + radial*.24
        direction = -radial
        h = np.cross(direction,self.e2)
        den = (self.e1*h).sum(1)
        inverse = np.divide(1.,den,out=np.zeros_like(den),where=abs(den)>1e-9)
        s = origin-self.p[:,0]
        u = (s*h).sum(1)*inverse
        q = np.cross(s,self.e1)
        v = (q@direction)*inverse
        dist = (self.e2*q).sum(1)*inverse
        hits = np.where((abs(den)>1e-9)&(u>=-1e-7)&(v>=-1e-7)&(u+v<=1.0000001)&(dist>0))[0]
        if not len(hits):
            raise ValueError(f"Unable to seat real hair on the near foreleg at {angle}, {y}")
        i = hits[np.argmin(dist[hits])]
        bary = V([1-u[i]-v[i],u[i],v[i]])
        return bary@self.p[i], unit(bary@self.n[i]), bary@self.w[i]


def part_angle(y):
    # A slightly wandering, predominantly lengthwise part below the old tuck.
    return .48 + 2.75*(y-.33) + .043*math.sin((y-.325)*70.)


class Locks:
    def __init__(self, cannon):
        self.cannon = cannon
        self.p, self.n, self.w, self.i, self.color, self.tint = [],[],[],[],[],[]

    def lock(self, path, angle_width, value, lift):
        """Flattened tapered blade with a soft raised midrib and a broken tip."""
        previous = None
        for k in range(8):
            t = k/7.
            a,y = path(t)
            envelope = .045 + .955*math.sin(math.pi*t)**.71
            row = []
            outward = np.zeros(3)
            for side in (-1.,0.,1.):
                p,n,w = self.cannon.surface(a+side*angle_width*envelope, y)
                mound = (1.-abs(side))*lift*envelope
                point = p+n*(.00028+mound)
                # Most fibers lie against the leg. Only the middle catches
                # a narrow warm reflection, stronger toward the exposed tips.
                shift = .20+.80*envelope
                self.color.append(p)
                self.tint.append(value*shift + (1.-abs(side))*5.5*shift)
                row.append(len(self.p))
                self.p.append(point)
                self.n.append(n)
                self.w.append(w)
                outward += n
            if previous is not None:
                for l,r in ((0,1),(1,2)):
                    for j in ((previous[l],previous[r],row[l]),(row[l],previous[r],row[r])):
                        a0,b0,c0 = [self.p[index] for index in j]
                        self.i.append((j[0],j[2],j[1]) if np.cross(b0-a0,c0-a0)@outward>0 else j)
            previous = row

    def encode(self):
        p = V(self.p)
        # Sample the original mare maker's bay cannon pigment at the same
        # points as her actual coat atlas; differences arise from nap direction.
        base = colour("Main",V(self.color)[:,None,:])[:,0,:].astype(float)
        pigments = np.clip(base+V(self.tint)[:,None]*V([1.0,.85,.65]),0,255)/255.
        result = dump_surface(p,V(self.n),V(self.w),np.zeros((len(p),2)),V(self.i))
        result["color"]=pigments.round(5).reshape(-1).tolist()
        return result


def main():
    horse = Horse()
    cannon = Cannon(horse)
    locks = Locks(cannon)
    rng = random.Random(7613)
    for sign,count in ((-1,20),(1,24)):
        for j in range(count):
            y = .317 + j/(count-1)*.062 + rng.uniform(-.002,.002)
            offset = rng.uniform(.006,.092)
            width = rng.uniform(.020,.040)
            length = rng.uniform(.023,.039)
            fan = rng.uniform(.27,.55) * (.84+.16*math.sin(j*.39))
            bend = rng.uniform(-.022,.046)
            def path(t):
                height = y-t*length
                angle = part_angle(y)+sign*(offset+fan*(.35*t+.65*t*t))+bend*math.sin(math.pi*t)
                return angle,height
            locks.lock(path,width,rng.uniform(-10.,10.)+(3. if sign==1 else -1.),rng.uniform(.00023,.00064))
    # Interrupted dark roots and several wisps, rather than an outlined scar
    # or a full turn of differently coloured hair around the cannon.
    for j in range(10):
        y=.319+j*.0057+rng.uniform(-.001,.001)
        length=rng.uniform(.004,.009)
        lean=rng.uniform(-.016,.019)
        locks.lock(lambda t:(part_angle(y-length*t)+lean*t,y-length*t),rng.uniform(.010,.021),rng.uniform(-17.,-11.),.00014)
    skin, normal, weights = cannon.surface(part_angle(.335),.335)
    focusbone = int(weights.argmax())
    data = {"surface":locks.encode(),"point":skin.tolist(),"normal":normal.tolist(),
            "bone":horse.names[focusbone],"bone_weight":float(weights[focusbone])}
    with tempfile.TemporaryDirectory(prefix="bram-mare-foreleg-") as temp:
        path=Path(temp)/"coat.json"
        path.write_text(json.dumps(data,separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(PROJECT),
                        "--script",str(HERE/"bake_parted_foreleg.gd"),"--",str(path)],check=True)
    print(f"{OUT.name}: {OUT.stat().st_size:,} bytes; skin {skin.round(5)}, {horse.names[focusbone]} {weights[focusbone]:.4f}",flush=True)


if __name__ == "__main__":
    main()
