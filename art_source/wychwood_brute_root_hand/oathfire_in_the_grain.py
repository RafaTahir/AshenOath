"""Cut a fine forked track along the bark that already grips the clearing stone."""
import json
from pathlib import Path
import subprocess
import tempfile

import numpy as np

from author_root_hand import GAME, SourceArm, Surface, roots, unit

HERE = Path(__file__).resolve().parent


class Bark:
    def __init__(self):
        arm = SourceArm()
        mesh = Surface()
        self.rings = {name: np.asarray(grid) for name, grid in roots(mesh, arm).items()}
        self.p, self.n = np.asarray(mesh.p), np.asarray(mesh.n)
        self.names = arm.names
        self.binds = np.zeros((len(mesh.p),len(self.names)))
        np.add.at(self.binds,(np.arange(len(mesh.p))[:,None],np.asarray(mesh.j)),mesh.w)

    def sample(self, root, t, angle):
        # Use the same diagonal between the two rings as Surface.bridge.
        grid = self.rings[root]
        row = t*(len(grid)-1)
        col = (angle%1)*grid.shape[1]
        i,j = int(row),int(col)
        u,v = row-i,col-j
        nxt = (j+1)%grid.shape[1]
        if u >= v:
            ids = grid[[i,i+1,i+1],[j,j,nxt]]
            mix = np.array([1-u,u-v,v])
        else:
            ids = grid[[i,i,i+1],[j,nxt,nxt]]
            mix = np.array([1-v,v-u,u])
        return mix@self.p[ids],unit(mix@self.n[ids]),mix@self.binds[ids]


def grain(t, seed):
    return .048*np.sin(t*9.4+seed)+.016*np.sin(t*28.+seed)+.007*np.cos(79.*t)


def split(surface, bark, name, bounds, times, seed, width, fork=False):
    first,last = bounds
    leading,trailing = times
    previous = []
    for i in range(64):
        f = i/63.
        t = first + (last-first)*f
        angle = grain(t,seed)
        if fork:
            angle += .23*np.sin(f*np.pi*.66)**1.1
        point = bark.sample(name,t,angle)[0]
        span = np.linalg.norm(bark.sample(name,t,angle+.035)[0]-point)/.035
        half = width*(.18+.82*np.sin(np.pi*f)**.40)*(.90+.10*np.sin(40*t+seed))
        around = min(.115,half/max(span,.005))
        row = []
        for k in range(3):
            lateral = k-1
            p,n,weights = bark.sample(name,t,angle+lateral*around)
            # The central woody splinter stands proud of the dark margins.
            p += n*(.00070 if lateral else .00112)
            row.append(surface.point(p,n,[1.,1.,1.],[leading+(trailing-leading)*f,k*.5],weights))
        if previous: surface.bridge(previous,row,close=False)
        previous = row


def main():
    bark = Bark()
    surface = Surface()
    split(surface,bark,"front",(.12,.97),(0.,1.),.72,.0045)
    split(surface,bark,"front",(.46,.78),(.39,.83),.72,.0025,True)
    split(surface,bark,"upper",(.09,.91),(.03,.88),2.8,.0044)
    split(surface,bark,"upper",(.35,.73),(.30,.71),2.8,.0022,True)
    split(surface,bark,"back",(.15,.90),(.06,.95),1.1,.0036)
    with tempfile.TemporaryDirectory(prefix="brute-root-grain-") as tmp:
        pattern = Path(tmp)/"grain.json"
        pattern.write_text(json.dumps(dict(names=bark.names,**surface.pack()),separators=(",",":")))
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_oathfire.gd"),"--",str(pattern)],check=True)


if __name__ == "__main__":
    main()
