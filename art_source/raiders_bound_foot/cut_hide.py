"""Cut strips of rawhide around the cart Raider's left ankle and instep."""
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
sys.path.insert(0, str(ROOT / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as gltf


def unit(v):
    return v / max(1e-10, np.linalg.norm(v))


class Foot:
    def __init__(self):
        path = GAME / "assets_external/design_pack_v1/creatures/M19_Wychwood_Raider.glb"
        _, doc, data = gltf._read(path)
        body = next(n for n in doc["nodes"] if n.get("name") == "M19_Connected_Anatomy_SkinnedAssembly")
        self.joints = [doc["nodes"][i]["name"] for i in doc["skins"][body["skin"]]["joints"]]
        skin = next(s for s in doc["meshes"][body["mesh"]]["primitives"]
                    if doc["materials"][s["material"]]["name"] == "M19_OliveGreyHide")
        def read(key):
            return np.asarray(gltf._accessor(doc, data, skin["attributes"][key]))
        ids = np.asarray(gltf._accessor(doc, data, skin["indices"])).reshape(-1, 3)
        points = read("POSITION")
        tris = points[ids]
        ids = ids[(tris[:, :, 1].min(1) < .34) & (tris[:, :, 0].min(1) > .008)]
        self.faces = points[ids]
        self.normals = read("NORMAL")[ids]
        self.bones = read("JOINTS_0")[ids].astype(int)
        self.weights = read("WEIGHTS_0")[ids]

    def touch(self, center, outward):
        a, b, c = self.faces.transpose(1, 0, 2)
        ab, ac = b-a, c-a
        ray = -unit(outward)
        start = center - ray*.40
        h = np.cross(ray, ac)
        det = (ab*h).sum(1)
        inv = np.divide(1., det, out=np.zeros_like(det), where=abs(det)>1e-10)
        rel = start-a
        u = (rel*h).sum(1)*inv
        q = np.cross(rel, ab)
        v = (q@ray)*inv
        d = (ac*q).sum(1)*inv
        valid = (abs(det)>1e-10) & (u>=-1e-7) & (v>=-1e-7) & (u+v<=1.0000001) & (d>0.) & (d<.62)
        if not valid.any(): raise ValueError(f"No M19 hide at {center}, {outward}")
        k = np.argmin(np.where(valid,d,np.inf))
        bary = np.array([1-u[k]-v[k], u[k], v[k]])
        weights = np.bincount(self.bones[k].ravel(), (self.weights[k]*bary[:, None]).ravel(),
                              minlength=len(self.joints))
        slots = np.argsort(weights)[-4:][::-1]
        normal = unit(bary@self.normals[k])
        if normal.dot(outward)<0: normal = -normal
        return bary@self.faces[k], normal, slots.tolist(), (weights[slots]/weights[slots].sum()).tolist()


def cut(foot, mesh, ankle, turns, start_angle, base, travel, width):
    # Two separate strips overlap on the ankle; a third crosses the instep.
    # The full widths and selvedges inherit the joints of their own contacts.
    last = []
    cross = np.array([-1.,-.90,-.72,-.36,.02,.41,.77,.91,1.])
    steps = math.ceil(abs(turns)*72)
    for i in range(steps+1):
        t = i/steps
        angle = start_angle+math.tau*turns*t
        taper = .55+.45*min(1.,t*13,(1.-t)*13)
        fray = (.0009*math.sin(17*angle+.4)+.0006*math.sin(41*angle))
        row = []
        for k,u in enumerate(cross):
            level = base+travel*t + width*taper*u + fray*abs(u)**2
            if ankle:
                center = np.array([.117,level,-.087+(level-.10)*.13])
                outward = np.array([math.cos(angle),0.,math.sin(angle)])
            else:
                center = np.array([.117,.035-.10*level,level])
                outward = np.array([math.cos(angle),math.sin(angle),0.])
            pos, normal, joints, weights = foot.touch(center,outward)
            edge = abs(u)**4
            ridge = math.sin(2.2*angle+.9*u)
            rise = (.0019+.0015*(1.-edge)+.0015*t + .0007*ridge +
                    (.0014 if ankle and turns<0 else 0.) + .0015*edge*max(0.,math.sin(9*angle))**2)
            pos += normal*rise
            # The uncovered ends show the tawny cut edge, while the contact-side
            # of the foot picks up dark ground dirt. All colours are sRGB.
            tone = np.array([.48,.335,.216]) if turns>0 else np.array([.411,.282,.191])
            tone *= (.92+.13*ridge+.05*math.cos(8.*angle+u))*(1.0-.30*max(0.,1.-pos[1]/.052))
            tone += edge*np.array([.115,.088,.054])
            row.append(len(mesh["p"]))
            mesh["p"].append(pos.round(7).tolist())
            mesh["n"].append(normal.round(6).tolist())
            mesh["uv"].append([t*abs(turns)*5.,.5+.49*u])
            mesh["c"].append(tone.round(4).tolist())
            mesh["j"].append(joints)
            mesh["w"].append(weights)
        if last:
            for k in range(len(row)-1):
                for a,b,c in ((last[k],row[k],row[k+1]),(last[k],row[k+1],last[k+1])):
                    pa,pb,pc = np.array([mesh["p"][j] for j in (a,b,c)])
                    outward = np.sum([mesh["n"][j] for j in (a,b,c)],axis=0)
                    if np.dot(np.cross(pb-pa,pc-pa),outward)>0: b,c = c,b
                    mesh["indices"].extend([a,b,c])
        last = row


def grain(path):
    rng = np.random.default_rng(819)
    y,x = np.mgrid[:64,:192]
    phase = math.tau*x/192
    grain = 226.+5*np.sin(3*phase+.4*np.sin(y*.17))+rng.normal(0,3.4,x.shape)
    grain -= 12.*np.maximum(0.,np.cos(y*.64+np.sin(2*phase)+.7*np.cos(phase)))**9
    pores = (rng.random(x.shape)<.019)
    grain -= 21.*pores+6.*np.roll(pores,1,axis=1)
    Image.fromarray(np.uint8(np.clip(grain,0,255))).save(path)


def main():
    foot = Foot()
    mesh = {k:[] for k in ("p","n","uv","c","j","w","indices")}
    mesh["joints"] = foot.joints
    cut(foot,mesh,True, 2.12, .9,.095,.105,.014)
    cut(foot,mesh,True,-1.12,2.0,.108,.043,.0105)
    cut(foot,mesh,False,1.40,1.20,-.012,.09,.015)
    with tempfile.TemporaryDirectory(prefix="raider-hide-") as tmp:
        folder = Path(tmp)
        (folder/"pattern.json").write_text(json.dumps(mesh,separators=(",",":")))
        grain(folder/"hide.png")
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(GAME),
                        "--script",str(HERE/"bake_wrapping.gd"),"--",str(folder)],check=True)


if __name__ == "__main__":
    main()
