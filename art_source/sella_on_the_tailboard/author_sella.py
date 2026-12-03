"""Build the named Sella, seated beside the original wagon Oren.

Use the Mint art Python with Godot on PATH. Each figure's local origin is at
the height of the board. Mount this one .420 m to Oren's left (+X). Her right
finger and thumb take the existing folded lip; its loose underside comes away
from the rest of his cuff by less than a centimetre.
"""
from pathlib import Path
import json
import math
import shutil
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ART = HERE.parent
sys.path.insert(0, str(ART / "oren_wagon_wave"))
import author_wave as child

sys.path.insert(0, str(ART / "narrative_props/prologue"))
import author_sella_gate as sella

V = np.asarray
X, Y, Z = sella.SIDE, sella.UP, sella.FRONT
SCALE, turn, unit, transfer = sella.SCALE, sella.turn, sella.unit, sella.transfer
OFFSET = V([.42, 0., 0.])
TAU = math.tau


def smooth(t):
    t = np.clip(t, 0., 1.)
    return t*t*(3.-2.*t)


class Fold:
    """Read the actual boy's left cuff, including the original triangle cuts."""
    def __init__(self):
        oren = child.oren
        male = oren.Source(oren.SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
        pattern = oren.Source(oren.SOURCE/"Male_Peasant.gltf")
        pose = child.WagonPose(male, "rest")
        legs = pattern.parts["Male_Peasant_Legs"]
        pants = pose.skin(legs, oren.young(legs["POSITION"]))[np.unique(legs["tri"])]
        back = pants[(abs(pants[:,0])<.125)&(pants[:,2]<.135)]
        offset = OFFSET + np.quantile(back[:,1], .08)*Y
        cut = oren.Tailor(oren.Figure(), male, pose)
        bands = [(.868,.0014),(.871,.0041),(.880,.0051),(.936,.0045),
                 (.962,.006),(.971,.0047),(.978,.0011)]
        angles = np.linspace(0, TAU, 47)
        self.grid = V([[cut.sleeve("l", st+.005*math.cos(a+.5), a, out)-offset
                        for a in angles] for st,out in bands])
        self.centre = self.grid[4,:-1].mean(axis=0)
        # The visible arc faces Sella and the aft camera. Each rail runs along
        # the original cuff azimuth, never around the back of his arm.
        self.first, self.last = 2.25, 3.14

    def original(self, u, v):
        a = self.first+(self.last-self.first)*u
        x = a/TAU*46; j = int(math.floor(x)); du=x-j
        # Start sewn into the fourth row; end at the real rolled lip.
        y=3.+2.4*v; i=min(int(math.floor(y)),5); dv=y-i
        p,q,r,t=self.grid[i,j],self.grid[i,j+1],self.grid[i+1,j],self.grid[i+1,j+1]
        if du>=dv:
            return (1.-du)*p+(du-dv)*q+dv*t
        return (1.-dv)*p+(dv-du)*r+du*t

    def point(self, u, v, turned):
        base=self.original(u,v)
        radial = unit(base-self.centre)
        across=unit(self.original(u, .98)-self.original(u, .05))
        local=math.sin(math.pi*u)**.85
        # In rest and approach this underside is tucked under the original
        # rolled hem. On the turn only its loose 2 cm arc comes clear.
        lift = local*smooth(v)*turned
        return base + radial*(-.0014 + .0082*lift) - across*(.0044*lift*v)

    def contacts(self, phase):
        amount=1. if phase=="TurnCuff" else 0.
        edge=self.point(.55,.94,amount)
        tangent=unit(self.point(.60,.94,amount)-self.point(.50,.94,amount))
        normal=unit(edge-self.centre)
        # Two real pads straddle the rolled corner along its circumference.
        index=self.point(.77,.91,amount) + .0015*normal
        thumb=self.point(.32,.94,amount) + .0015*normal
        return index,thumb,tangent,normal

    def add_underturn(self, fig, amount):
        grid=[]
        for t in np.linspace(0.,1.,8):
            grid.append([self.point(u,t,amount) for u in np.linspace(0.,1.,21)])
        fig.rings("cuff_reverse",grid,2)
        # This short line is the same binding edge viewed from its reverse.
        # Entirely underneath the lip in the resting and reaching poses.
        path = [self.point(u,.985,amount)-.00008*Y for u in np.linspace(.04,.96,22)]
        widths = [.00026+.00018*math.sin(math.pi*i/(len(path)-1)) for i in range(len(path))]
        fig.cord("cuff_edge",path,widths,.69,5)


class Pad:
    def __init__(self, pose, body, digit):
        bind = pose.pad(body,digit)
        self.index = int(np.argmin(np.linalg.norm(body["POSITION"]-bind,axis=1)))
        self.point = body["POSITION"][self.index]
        sampled = np.linalg.norm(body["POSITION"]-self.point,axis=1)<.00001
        ring = body["tri"][np.any(sampled[body["tri"]],axis=1)]
        a,b,c=body["POSITION"][ring].transpose(1,0,2)
        self.normal = unit(np.cross(b-a,c-a).sum(0))
        self.binds = [(body["skin"][int(i)],w) for i,w in zip(body["JOINTS_0"][self.index],
                      body["WEIGHTS_0"][self.index]) if w>.00001]
        weights=sum(w for _,w in self.binds)
        self.binds=[(k,w/weights) for k,w in self.binds]

    def locate(self,pose):
        return sum(w*pose.place(k,self.point) for k,w in self.binds)

    def outward(self,pose):
        return unit(sum(w*pose.rotation(k)@self.normal for k,w in self.binds))


class Seated(sella.Pose):
    # Bending angles describe the pad grip, not separate hand props. Index,
    # thumb and arm solve against the same weighted skin used by the mesh.
    def __init__(self, female, fold, phase):
        self.base, self.p = female, female.pivots
        self.at, self.r={"pelvis":V([-.004,.079,-.051])},{"pelvis":turn(Y,-.075)@turn(X,-.105)}
        reach = 0. if phase=="Rest" else 1.
        for joint,yaw,pitch,roll in [
            ("spine_01",-.09,.015,.046),("spine_02",-.165,.112,.092),
            ("spine_03",-.25,.184,.124),("neck_01",-.51,.46,.085),("Head",-1.055,.91,.036)
        ]:
            self.orient(joint,turn(Y,yaw+.045*(1.-reach))@turn(X,pitch+.024*reach)@turn(Z,roll))
        self.leg("r",[-.062,-.309,.325],-.065,.22)
        self.leg("l",[ .103,-.332,.315], .112,.14)
        body=female.parts["Superhero_Female"]
        self.soft={key:Pad(self,body,key) for key in ("index","thumb")}
        self.lap=SeatedSkirt(self).top()
        self.rest_hand(body,"l",V([.100,.171,.171]))
        index, thumb, tangent, normal=fold.contacts(phase)
        if phase=="Rest":
            self.rest_hand(body,"r",V([-.084,.190,.125]))
        else:
            self.grip(index,thumb,tangent,normal,phase=="TurnCuff")

    def rest_hand(self,body,side,wrist):
        shell, x0, z0, ab, ac, denom, top=self.lap
        sign=1 if side=="l" else -1
        raw=body["POSITION"]
        hand=(sign*raw[:,0]>.706)
        points=raw[hand]
        subset={"skin":body["skin"],"JOINTS_0":body["JOINTS_0"][hand],
                "WEIGHTS_0":body["WEIGHTS_0"][hand]}
        for _ in range(5):
            if side=="r":
                self.arm(wrist,V([.018,-.21,.978]),V([.12,.97,.218]),
                         [0.,.16,.215,.15,.0,.05,.12,.08])
            else:
                for k in list(self.r):
                    if k.endswith("_l") and not k.startswith(("thigh","calf","foot")):
                        self.r.pop(k);self.at.pop(k,None)
                self.limb("upperarm","lowerarm","hand","l",wrist,[.41,-.28,-.77])
                self.orient("hand_l",transfer(X,Y,[-.12,-.22,.969],[.16,.953,.256]))
                for digit,depth in zip(sella.DIGITS,(.15,.17,.23,.27,.13)):
                    for i, ratio in enumerate((1.,.78,.55),1):
                        j=f"{digit}_0{i}_l"
                        self.orient(j,self.rotation(self.base.parent[j])@turn(Z,-depth*ratio))
            skin=self.skin(subset,points)
            # Seat the actual finger pads on her own upper skirt. A loose
            # contact leaves the knuckle arch up, with no buried fingertips.
            clearances=[]
            for pt in skin[::2]:
                dx,dz=pt[0]-x0,pt[2]-z0
                u=(dx*ac[:,2]-dz*ac[:,0])/denom
                v=(ab[:,0]*dz-ab[:,2]*dx)/denom
                inside=(u>=0.)&(v>=0.)&(u+v<=1.)&top
                if np.any(inside):
                    heights=shell[:,0,1]+u*ab[:,1]+v*ac[:,1]
                    clearances.append(pt[1]-heights[inside].max())
            if not clearances: break
            correction=.0009-min(clearances)
            if abs(correction)<.0006: break
            wrist[1]+=np.clip(correction,-.045,.060)

    def leg(self, side, ankle, yaw, drop):
        thigh,calf,foot=(b+"_"+side for b in ("thigh","calf","foot"))
        hip=self.origin(thigh); d=V(ankle)-hip
        first,second=self.p[calf]-self.p[thigh],self.p[foot]-self.p[calf]
        length=np.linalg.norm(d);a,b=SCALE*np.linalg.norm(first),SCALE*np.linalg.norm(second)
        axis=unit(d); forward=unit(Z-axis*(Z@axis))
        along=(a*a-b*b+length*length)/(2.*length)
        knee=hip+axis*along+forward*math.sqrt(max(0.,a*a-along*along))
        guide=turn(Y,yaw*.5)@X
        self.orient(thigh,transfer(first,X,knee-hip,guide))
        self.orient(calf,transfer(second,X,V(ankle)-knee,guide))
        self.orient(foot,turn(Y,yaw)@turn(X,drop))

    def arm(self,wrist,direction,dorsal,angles,thumb_opposition=0.):
        for k in list(self.r):
            if k.endswith("_r") and not k.startswith(("thigh","calf","foot")):
                self.r.pop(k)
                self.at.pop(k,None)
        self.limb("upperarm","lowerarm","hand","r",wrist,[-.16,-.72,.88])
        self.orient("hand_r",transfer(-X,Y,direction,dorsal))
        for digit in sella.DIGITS:
            if digit=="index": spread,bends=angles[0],angles[1:4]
            elif digit=="thumb": spread,bends=angles[4],angles[5:8]
            else:
                depth={"middle":.44,"ring":.53,"pinky":.64}[digit]
                spread={"middle":.02,"ring":-.05,"pinky":-.09}[digit]
                bends=[depth,depth*1.11,depth*.67]
            for i,bend in enumerate(bends,1):
                k=f"{digit}_0{i}_r"
                self.orient(k,self.rotation(self.base.parent[k]) @
                            (turn(X,thumb_opposition) if i==1 and digit=="thumb" else np.eye(3))@
                            (turn(Y,spread) if i==1 else np.eye(3))@turn(Z,bend))

    def grip(self,index,thumb,tangent,normal,turned):
        # Begin with a relaxed pinch, and retain the same wrist/elbow family
        # on either side of the turn. Fit both weighted pad vertices together.
        aim=unit(V([-.65,-.725,-.20 if turned else -.14]))
        dorsal=unit(V([-.36,.42,.84]))
        initial=np.array([0.,.53,.86,.49,-.40,-.36,-.24,-.12])
        wrist0=(index+thumb)*.5+.102*(-aim)+.014*dorsal
        # Work in dimensionless parameters so a wrist translation and a
        # multi-joint change have comparable leverage in the fit.
        seed=np.r_[np.zeros(3),initial,0.,0.,0.,0.]
        lo=np.r_[[-1.50]*3,[-.63,-.38,-.03,-.03,-1.35,-1.15,-.84,-.65],[-1.12,-.94,-.94,-.94]]
        hi=np.r_[[1.50]*3,[.63,1.72,2.05,1.38,1.28,1.10,1.03,.92],[1.12,.94,.94,.94]]
        priority=np.diag([.000012]*3+[.000013]*8+[.000026]*4)
        def targets(v):
            rel=turn(Y,v[12])@turn(X,v[13])@turn(Z,v[14])
            self.arm(wrist0+.076*v[:3],rel@aim,rel@dorsal,v[3:11],v[11])
            return np.r_[self.soft["index"].locate(self)-index,self.soft["thumb"].locate(self)-thumb]
        def evaluate(v):
            return np.r_[targets(v),priority@(v-seed)]
        x=seed.copy();reg=.0012
        for _ in range(75):
            r=evaluate(x)
            if max(abs(r[:6]))<.000075: break
            h=.00012
            jac=np.column_stack([(evaluate(x+np.eye(len(x))[i]*h)-r)/h for i in range(len(x))])
            grad=jac.T@r
            # Pin an active joint limit only while the descent points out of
            # range, freeing the remaining phalanges to turn around it.
            free=~(((x<=lo+.00001)&(grad>0.))|((x>=hi-.00001)&(grad<0.)))
            j=jac[:,free]
            step=np.zeros_like(x)
            step[free]=np.linalg.lstsq(np.vstack((j,reg*np.eye(j.shape[1]))),
                                       np.r_[-r,np.zeros(j.shape[1])],rcond=None)[0]
            step*=min(1., .39/max(1.e-6,max(abs(step))))
            loss=r@r
            for level in (1.,.55,.25,.09,.03):
                next_x=np.clip(x+level*step,lo,hi)
                cost=evaluate(next_x)
                if cost@cost<loss:
                    x=next_x;reg=max(.00009,reg*.87)
                    break
            else:
                reg*=2.2
        targets(x)
        for key,target in (("index",index),("thumb",thumb)):
            if np.linalg.norm(self.soft[key].locate(self)-target)>.0018:
                raise ValueError(f"Cannot seat {key} on the cuff: {self.soft[key].locate(self)-target}")


class SeatedSkirt:
    def __init__(self,pose):
        self.pose=pose

    def row(self,a,k):
        side=math.sin(a); fr=math.cos(a)
        fold=(.0049*math.cos(12.*a+.36*k)+.0029*math.cos(7.*a-.47*k))
        # Front travels out over both real knees. Rear gathers take weight on
        # the board before the lower hem hangs ahead of its aft timber edge.
        if k==0:
            return self.pose.place("spine_01",[.165*side,1.057,-.018+.138*fr])
        widths=(0,.161,.182,.183,.171,.164,.162,.154)
        zs=(0,.009,.119,.174,.300,.325,.322,.308)
        depth=(0,.143,.255,.236,.106,.102,.100,.107)
        h=(0,.123,.051,.036,.009,-.051,-.198,-.309)
        y=h[k]
        if k==1: y+=.049*fr
        elif k==2: y=max(0.,y+.066*fr)
        elif k==3: y=max(0.,y+.087*fr)
        elif k==4: y=max(.0005,y+.072*fr)
        elif k==5: y+=.04*fr
        elif k>=6: y+=.012*math.cos(4*a+.22*k)+.011*side
        # A fraction more fabric clears her near knee. There is no cloth
        # spread across the place where the child is sitting.
        x=(widths[k]+fold)*side-.003+.005*fr
        z=zs[k]+(depth[k]+fold)*fr+.006*side
        if y<0: z=max(z,child.BOARD_EDGE+.012)
        return V([x,y,z])

    def point(self,a,course):
        i=min(6,int(math.floor(course)));t=course-i
        p0,p1,p2,p3=[self.row(a,max(0,min(k,7))) for k in (i-1,i,i+1,i+2)]
        p=.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t**3)
        if p[2]<child.BOARD_EDGE+.006: p[1]=max(p[1],0.)
        return p

    def top(self):
        angles=np.linspace(0.,TAU,81)
        points=np.asarray([[self.point(a,t) for a in angles] for t in np.linspace(7.,0.,43)])
        f=np.stack((points[:-1,:-1],points[:-1,1:],points[1:,1:]),axis=2).reshape(-1,3,3)
        g=np.stack((points[:-1,:-1],points[1:,1:],points[1:,:-1]),axis=2).reshape(-1,3,3)
        shell=np.concatenate((f,g))
        a,b,c=shell.transpose(1,0,2)
        ab,ac=b-a,c-a
        det=ab[:,0]*ac[:,2]-ab[:,2]*ac[:,0]
        return shell,a[:,0],a[:,2],ab,ac,np.where(abs(det)>1e-10,det,1.),abs(det)>1e-10

    def add(self,fig):
        angles=np.linspace(0.,TAU,81)
        rows=[[self.point(a,t) for a in angles] for t in np.linspace(7.,0.,43)]
        fig.rings("skirt",rows,5)
        edge=[]
        for course in (6.91,6.93,6.97,6.99):
            edge.append([self.point(a,course)+.0012*V([math.sin(a),0.,math.cos(a)]) for a in angles])
        fig.rings("hem",edge[::-1],5)


def build(female,peasant,fold,phase):
    pose=Seated(female,fold,phase)
    fig=sella.Figure()
    body=sella.body_parts(fig,pose,female,peasant)
    clothes=sella.Figure()
    sella.clothes(clothes,pose)
    for k,p in clothes.surfaces.items():
        if k not in ("skirt","hem"): fig.surfaces[k]=p
    skirt=SeatedSkirt(pose)
    skirt.add(fig)
    sella.gathered_hair(fig,pose,body)
    fold.add_underturn(fig,1. if phase=="TurnCuff" else 0.)
    eye=female.parts["Eyes"]
    ev=pose.skin(eye,sella.sculpt_head(eye["POSITION"]))
    sides=eye["POSITION"][:,0]>0
    forward=pose.rotation("Head")@Z
    centres=[.5*(ev[side].min(0)+ev[side].max(0)) for side in (sides,~sides)]
    gaze=unit(fold.point(.55,.94,0.)-np.mean(centres,axis=0))
    axis=np.cross(forward,gaze)
    angle=math.acos(np.clip(forward@gaze,-1.,1.))
    eye_turn=turn(axis,min(.35,angle)) if np.linalg.norm(axis)>.00002 else np.eye(3)
    eyes_mesh=ev.copy()
    for side,centre in zip((sides,~sides),centres):
        eyes_mesh[side]=(ev[side]-centre)@eye_turn.T+centre
    # Only the actual eyeballs rotate at their centers; the eyelid, brow and
    # dry corner of the mouth remain on the same originally shaped face.
    fig.surfaces.pop("eyes")
    fig.add("eyes",eyes_mesh,eye["tri"],eye["TEXCOORD_0"])
    forward=eye_turn@forward
    eyes=np.mean([eyes_mesh[side][(eyes_mesh[side]@forward)>=np.quantile(eyes_mesh[side]@forward,.84)].mean(0)
                  for side in (sides,~sides)],axis=0)
    marks={"eyes":eyes, "gaze":unit(forward),
           "index":pose.soft["index"].locate(pose),"thumb":pose.soft["thumb"].locate(pose),
           "elbow":pose.origin("lowerarm_r"),"seat":skirt.point(math.pi,2.9)}
    if phase=="Rest":
        boots=V(fig.surfaces["boots"]["p"]).reshape(-1,3)
        marks["boots_min"]=boots.min(0);marks["boots_max"]=boots.max(0)
        marks["child_offset"]=OFFSET
    return fig.surfaces,marks


def main():
    female=sella.Source(sella.SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    peasant=sella.Source(sella.SOURCE/"Female_Peasant.gltf")
    cuff=Fold()
    data={};marks={}
    for name in ("Rest","Reach","TurnCuff"):
        figure,points=build(female,peasant,cuff,name)
        data[name]=figure if name=="Rest" else {k:{"p":s["p"],"n":s["n"]} for k,s in figure.items()}
        for k,v in points.items():
            if k in ("seat","child_offset","boots_min","boots_max"):
                if name=="Rest":marks[k]=v
            else:
                marks[k+"_"+{"Rest":"rest","Reach":"reach","TurnCuff":"turn"}[name]]=v
    marks["cuff_on_child"]=cuff.point(.55,.94,0.)+OFFSET
    marks["cuff_turned_on_child"]=cuff.point(.55,.94,1.)+OFFSET
    with tempfile.TemporaryDirectory(prefix="sella-and-the-turned-cuff-") as temp:
        tmp=Path(temp)
        (tmp/"project.godot").write_text("config_version=5\n")
        shutil.copyfile(ART/"narrative_props/prologue/cook_sella_gate.gd",tmp/"palette.gd")
        shutil.copyfile(HERE/"bake.gd",tmp/"cook.gd")
        sella.materials(tmp)
        # A single small swatch taken from the child's exact original flax.
        tex=tmp/"boy"
        tex.mkdir()
        child.oren.images(tex)
        shutil.copyfile(tex/"flax.png",tmp/"flax.png")
        (tmp/"poses.json").write_text(json.dumps({"poses":data,"marks":{k:v.round(7).tolist() for k,v in marks.items()}},
                                                 separators=(",",":")))
        destination=sella.GAME/"assets/narrative_props/prologue/sella_on_the_tailboard.res"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(tmp),"--script","res://cook.gd",
                        "--",str(destination)],check=True)
    sella.finish_portraits()


if __name__=="__main__":
    main()
