"""Sella's actual seated likeness. Fit one arm around the child's borrowed wool.

Run in the Mint art environment with Godot on PATH. Every contact below is
in metres, relative to Sella's existing place .42m left of Oren on the cart.
The shared child's source supplies its final physical shoulder corner.
"""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ART = HERE.parent
sys.path.insert(0, str(ART / "sella_on_the_tailboard"))
import author_sella as seat

sella = seat.sella
V, X, Y, Z = seat.V, seat.X, seat.Y, seat.Z
unit, turn, transfer = seat.unit, seat.turn, seat.transfer
OFFSET = seat.OFFSET


class WeightedSkin:
    """One point inside an actual triangle. Its three corners keep their weights."""
    def __init__(self, part, indices, bary):
        self.points = part["POSITION"][indices]
        self.part = {k:part[k][indices] for k in ["JOINTS_0","WEIGHTS_0"]}
        self.part["skin"] = part["skin"]
        self.bary = V(bary)

    def point(self, pose):
        return self.bary @ pose.skin(self.part, self.points)

    @classmethod
    def palm(cls, part, pivots):
        centre = .42*pivots["hand_r"]+.33*pivots["middle_01_r"]+.25*pivots["ring_01_r"]
        origin = centre - Y*.094
        tris = part["tri"]
        a,b,c = part["POSITION"][tris].transpose(1,0,2)
        ab,ac = b-a,c-a
        n = np.cross(Y,ac)
        det = np.sum(ab*n,axis=1)
        inv = np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-10)
        d = origin-a
        u = np.sum(d*n,axis=1)*inv
        q = np.cross(d,ab)
        v = q[:,1]*inv
        t = np.sum(ac*q,axis=1)*inv
        inside = (abs(det)>1e-10)&(u>=0)&(v>=0)&(u+v<=1)&(t>0)
        if not np.any(inside): raise ValueError("No palmar triangle in the original right hand")
        k = int(np.argmin(np.where(inside,t,np.inf)))
        return cls(part,tris[k],[1.-u[k]-v[k],u[k],v[k]])


class Cloth:
    """Closest point on the real far-shoulder cloth, in the mother's frame."""
    def __init__(self, triangles, crown):
        self.centre = V(crown)-OFFSET
        self.faces = V(triangles)-OFFSET
        self.faces = self.faces[np.linalg.norm(self.faces.mean(axis=1)-self.centre,axis=1)<.23]
        a,b,c = self.faces.transpose(1,0,2)
        raw = np.cross(b-a,c-a)
        self.normals = raw/np.maximum(1e-9,np.linalg.norm(raw,axis=1))[:,None]
        # Cloth is two-sided. Orient the small outer shoulder patch away
        # from the boy rather than depending on the exporter’s face winding.
        inside = self.centre + V([.072,-.081,-.013])
        self.normals *= np.where(np.sum(self.normals*(self.faces.mean(1)-inside),axis=1)>=0,1.,-1.)[:,None]

    def sample(self, p, normal):
        a,b,c = self.faces.transpose(1,0,2)
        ab,ac = b-a,c-a
        ap = p-a
        dot = lambda l,r: np.sum(l*r,axis=1)
        aa,bb,cc = dot(ab,ab),dot(ab,ac),dot(ac,ac)
        denom = aa*cc-bb*bb
        u = (cc*dot(ap,ab)-bb*dot(ap,ac))/np.maximum(denom,1e-18)
        v = (aa*dot(ap,ac)-bb*dot(ap,ab))/np.maximum(denom,1e-18)
        interior = a+ab*u[:,None]+ac*v[:,None]
        candidates=[interior]
        valid = [(denom>1e-13)&(u>=0)&(v>=0)&(u+v<=1)]
        for x,y in ((a,b),(b,c),(c,a)):
            side = y-x
            t = np.clip(dot(p-x,side)/np.maximum(dot(side,side),1e-18),0.,1.)
            candidates.append(x+side*t[:,None])
            valid.append(np.ones(len(t),dtype=bool))
        pts = np.asarray(candidates)
        weight = .00003*(1.-np.clip(self.normals@normal,-1,1))
        cost=np.where(np.asarray(valid),np.sum((pts-p)**2,axis=2)+weight,np.inf)
        i,j = np.unravel_index(np.argmin(cost),cost.shape)
        return pts[i,j],self.normals[j]


def child_cloth():
    sys.path.insert(0,str(ART/"oren_under_anwens_shawl"))
    import borrowed_wool as shawl
    # Reuse the exact sampled grid, diagonals and shoulder vertex baked on
    # the boy rather than fitting to an imagined ellipsoid under the wool.
    class Panel:
        def add(self, name, points, triangles, uv):
            if name == "ShawlWool":
                self.faces = shawl.pose(V(points),"held")[V(triangles,dtype=int)]
        def cord(self,*args): pass
    surface = Panel()
    shawl.cloth(surface)
    return Cloth(surface.faces,shawl.outer(*shawl.SHOULDER,"held"))


class Mother(seat.Seated):
    def __init__(self, female, phase, cloth):
        held = phase == "HoldClose"
        self.base,self.p = female,female.pivots
        self.at={"pelvis":V([-.004,.079,-.051])}
        self.r={"pelvis":turn(Y,-.075)@turn(X,-.105)}
        for bone, yaw, pitch, roll in [
            ("spine_01",-.060,.012,.072),("spine_02",-.091,.062,.123),
            ("spine_03",-.130,.075,.165),("neck_01",-.315,.18,.113),
            ("Head",-.445,.14,.082)]:
            h = {"Rest":0., "AroundHisBack":.48, "HoldClose":1.}[phase]
            self.orient(bone,turn(Y,yaw*(1.+.34*h))@turn(X,pitch+.095*h)@turn(Z,roll+.055*h))
        self.leg("r",[-.062,-.309,.325],-.065,.22)
        self.leg("l",[.103,-.332,.315],.112,.14)
        body = female.parts["Superhero_Female"]
        self.lap=seat.SeatedSkirt(self).top()
        self.rest_hand(body,"l",V([.100,.171,.171]))
        self.soft = {key:seat.Pad(self,body,key) for key in sella.DIGITS}
        self.pads = {k:v.point for k,v in self.soft.items()}
        self.palm = WeightedSkin.palm(body,self.p)
        if phase == "Rest":
            # A real hand at rest on her own upper skirt. Its fingertips stay
            # up on the fabric until she lifts her elbow to go around him.
            self.rest_hand(body,"r",V([-.069,.172,.145]))
            return
        crown, normal = cloth.sample(cloth.centre,unit(V([-.38,.90,.20])))
        # Start with her hand behind his far side. The forearm passes behind
        # his back, outside his neck, as he leans into her upper sleeve.
        self.crown = crown
        # At the intermediate key clear his near (+X) shoulder as well as
        # the back of his coat, with the fingers carried away from his hair.
        goal = crown + .0012*normal if held else V([.153,.503,-.267])-OFFSET
        distal = unit(V([-.20,-.47,.86]) if held else V([-.90,.29,-.32]))
        dorsal = unit(V([-.62,.74,.28]) if held else V([.22,.92,.32]))
        wrist = goal - distal*.065
        for _ in range(9):
            for joint in list(self.r):
                if joint.endswith("_r") and not joint.startswith(("thigh","calf","foot")):
                    self.r.pop(joint)
                    self.at.pop(joint,None)
            self.limb("upperarm","lowerarm","hand","r",wrist,[-.32,-.18,-.94])
            self.orient("hand_r",transfer(-X,Y,distal,dorsal))
            for f,angle,spread in [("index",.105,.048),("middle",.165,.018),
                                    ("ring",.225,-.025),("pinky",.295,-.085),("thumb",-.12,.28)]:
                for j,ratio in enumerate((1.,.88,.62),1):
                    name=f"{f}_0{j}_r"
                    self.orient(name,self.rotation(self.base.parent[name]) @
                                (turn(Y,spread) if j==1 else np.eye(3)) @ turn(Z,angle*ratio))
            delta = goal-self.palm.point(self)
            if np.linalg.norm(delta)<.0002: break
            wrist += delta
        if held:
            for key in ("index","middle","ring","pinky"):
                pad = self.soft[key]
                before = pad.locate(self)
                surface, n = cloth.sample(before,unit(V([-.53,.28,.78])))
                # Let fingers drape naturally: an unsupported tip stays free
                # rather than being stretched to a fold outside finger reach.
                if np.linalg.norm(surface-before)>.035: continue
                aim = surface+n*.0008
                for _ in range(8):
                    delta = aim-pad.locate(self)
                    if np.linalg.norm(delta)<.00035: break
                    self.reach(key,self.place(key+"_03_r",pad.point)+delta)


def appearance(female, peasant, cloth, phase):
    pose=Mother(female,phase,cloth)
    fig=sella.Figure()
    body=sella.body_parts(fig,pose,female,peasant)
    clothes=sella.Figure()
    sella.clothes(clothes,pose)
    for k,part in clothes.surfaces.items():
        if k not in ("skirt","hem"): fig.surfaces[k]=part
    seat.SeatedSkirt(pose).add(fig)
    sella.gathered_hair(fig,pose,body)
    eye=female.parts["Eyes"]
    points=pose.skin(eye,sella.sculpt_head(eye["POSITION"]))
    sides=eye["POSITION"][:,0]>0.
    centres=[.5*(points[s].max(0)+points[s].min(0)) for s in (sides,~sides)]
    forward=pose.rotation("Head")@Z
    if phase != "Rest":
        target=cloth.centre + V([.120,.075,.054])
        axis=np.cross(forward,unit(target-np.mean(centres,axis=0)))
        angle=np.arccos(np.clip(forward@unit(target-np.mean(centres,axis=0)),-1,1))
        rotation=turn(unit(axis),min(.25 if phase == "HoldClose" else .13,angle))
    else:
        rotation=turn(Y,.075)
    points=points.copy()
    for s,centre in zip((sides,~sides),centres): points[s]=(points[s]-centre)@rotation.T+centre
    fig.surfaces.pop("eyes")
    fig.add("eyes",points,eye["tri"],eye["TEXCOORD_0"])
    front=rotation@forward
    eyes=np.mean([points[s][(points[s]@front)>=np.quantile(points[s]@front,.84)].mean(0)
                  for s in (sides,~sides)],axis=0)
    marks={"eyes":eyes,"palm":pose.palm.point(pose),"index":pose.soft["index"].locate(pose),
           "middle":pose.soft["middle"].locate(pose),"elbow":pose.origin("lowerarm_r"),
           "thumb":pose.soft["thumb"].locate(pose),"gaze":unit(front)}
    return fig.surfaces,marks


def main():
    female=sella.Source(sella.SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    peasant=sella.Source(sella.SOURCE/"Female_Peasant.gltf")
    cloth=child_cloth()
    rest,marks=appearance(female,peasant,cloth,"Rest")
    deltas={}
    for phase, suffix in (("AroundHisBack","around"),("HoldClose","held")):
        shaped,points=appearance(female,peasant,cloth,phase)
        marks.update({k+"_"+suffix:value for k,value in points.items()})
        deltas[phase]={k:{a:np.round(V(s[a])-V(rest[k][a]),6).tolist() for a in ("p","n")} for k,s in shaped.items()}
    marks.update({"child_offset":OFFSET,"shawl_contact":cloth.sample(cloth.centre,Y)[0]})
    with tempfile.TemporaryDirectory(prefix="sella-draws-oren-close-") as folder:
        work=Path(folder)
        (work/"project.godot").write_text("config_version=5\n")
        shutil.copyfile(ART/"narrative_props/prologue/cook_sella_gate.gd",work/"palette.gd")
        shutil.copyfile(HERE/"bake.gd",work/"cook.gd")
        (work/"sella.json").write_text(json.dumps({"rest":rest,"shapes":deltas,
            "marks":{k:v.round(7).tolist() for k,v in marks.items()}},separators=(",",":")))
        dest=sella.GAME/"assets/narrative_props/prologue/sella_holds_oren.res"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(work),
                        "--script","res://cook.gd","--",str(dest)],check=True)


if __name__=="__main__":
    main()
