"""Pose Siv and her two full wooden pails for the blocked Greyfen lane.

The neutral CC0 rig and work patterns are the village human art sources.
Run with Ashen Oath's art Python and Godot on PATH to cook the native mesh.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image
from water_on_wool import paint_skirt

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "art_source/narrative_props/prologue"))
from author_sella_gate import DIGITS, FRONT, SIDE, UP, SCALE, SOURCE, Figure, Pose, Source, transfer, turn, unit

V = np.asarray
TAU = math.tau
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
DEST = GAME / "assets/narrative_props/greyfen/siv_water_pails.res"


class Carrier(Pose):
    def __init__(self, base, checking=False, after=None):
        self.base, self.p = base, base.pivots
        self.at, self.r, self.grips = {}, {}, {}
        self.checking = checking
        self.after = after
        self.gate_marks = {}
        self.at["pelvis"] = V([-.022, .863, -.008])
        self.r["pelvis"] = turn(UP, .10) @ turn(FRONT, -.023)
        for bone, twist, incline in [("spine_01", .045, -.012), ("spine_02", -.014, .014),
                                     ("spine_03", -.073, .033), ("neck_01", -.18, .032),
                                     ("Head", -.27, .043)]:
            if checking:
                twist, incline = {"spine_01": (.048,.015), "spine_02": (.073,.042),
                                  "spine_03": (.083,.087), "neck_01": (.17,.38),
                                  "Head": (.25,.68)}[bone]
            if after=="turned":
                twist,incline={"spine_01":(.048,.015),"spine_02":(.073,.042),"spine_03":(.083,.087),
                               "neck_01":(.165,.405),"Head":(.212,.69)}[bone]
            elif after=="rook":
                # The real Rook stands west along the lane. Neck and eyes lead
                # the turn while the settled pails stay beside the wheel.
                twist,incline={"spine_01":(.036,.015),"spine_02":(-.047,.035),"spine_03":(-.16,.059),
                               "neck_01":(-.42,.110),"Head":(-.66,.055)}[bone]
            self.orient(bone, turn(UP, twist) @ turn(SIDE, incline) @ turn(FRONT, .023))
        for side, sign in (("l", 1), ("r", -1)):
            foot = [sign * .132, .071, -.057 if sign == 1 else .069]
            self.limb("thigh", "calf", "foot", side, foot, [sign*.11, 0, 1])
            self.orient("foot_" + side, turn(UP, sign*.16))
            if checking:
                self.inspect(side, sign)
            else:
                self.hold(side, sign)

    def inspect(self, side, sign):
        if side == "l":
            # A raised index lies just below her eyes, with the nail facing
            # back toward them. The other fingers fold loosely out of the way.
            wrist = [.070, 1.240, .165]
            palm = transfer(SIDE, UP, [.24,.46,.854], [-.050,.85,-.52])
            flex = {"index":(.035,.045,.045), "middle":(.36,.44,.22),
                    "ring":(.45,.56,.27), "pinky":(.56,.62,.29), "thumb":(.08,.12,.08)}
            pole = [.91,-.56,-.24]
            if self.after:
                wrist = [.077,1.247,.168] if self.after=="turned" else [.082,1.227,.160]
                flex = dict(flex,index=(.022,.024,.026),middle=(.37,.49,.27),thumb=(.065,.090,.065))
        else:
            wrist = [-.178,.867,.091]
            palm = transfer(-SIDE, UP, [.12,-.974,.18], [-.94,-.19,-.27])
            flex = {name:(.17,.26,.15) for name in DIGITS}
            pole = [-.59,-.12,-.67]
        self.limb("upperarm","lowerarm","hand",side,wrist,pole)
        if side=="l" and self.after:
            along=unit(self.origin("hand_l")-self.origin("lowerarm_l"))
            roll=.50 if self.after=="turned" else .36
            self.orient("lowerarm_l",turn(along,.56*roll)@self.rotation("lowerarm_l"))
            palm=turn(along,roll)@palm
        self.orient("hand_"+side,palm)
        for digit, bends in flex.items():
            for i, bend in enumerate(bends):
                bone = f"{digit}_0{i+1}_{side}"
                self.orient(bone,self.rotation(self.base.parent[bone]) @ turn(FRONT,-sign*bend))

    def hold(self, side, sign, requested=None):
        # Both pail rails run front to back. The closed fingers hang over
        # the grip, the opposing thumb stays higher on the near side.
        wrist = "hand_" + side
        knuckle = "middle_01_" + side
        palm = transfer(sign * SIDE, UP, [sign*.14, -.987, .048], [sign*.98, .14, .025])
        intended = V([.307*sign - .016, .783 + (.012 if sign == 1 else 0),
                      .041 if sign == 1 else -.018])
        if requested is not None: intended=requested
        offsets = V([sign * .015, .024, 0])
        wrist_target = intended + offsets - SCALE * (palm @ (self.p[knuckle] - self.p[wrist]))
        self.limb("upperarm", "lowerarm", "hand", side, wrist_target, [sign*.18, -.13, -.88])
        self.orient(wrist, palm)
        rail = self.origin(knuckle) - offsets
        self.grips[side] = rail
        skin = self.base.parts["Superhero_Female"]
        for digit in DIGITS:
            chain = [f"{digit}_0{i}_{side}" for i in (1, 2, 3)]
            root = self.origin(chain[0]).copy()
            direction = unit(self.p[digit + "_04_leaf_" + side] - self.p[chain[-1]])
            bone = skin["skin"].index(chain[-1])
            weight = ((skin["JOINTS_0"] == bone) * skin["WEIGHTS_0"]).sum(axis=1)
            end = skin["POSITION"][weight > .60]
            tip_dist = (end - self.p[chain[-1]]) @ direction
            pad = np.median(end[tip_dist > np.quantile(tip_dist, .83)], axis=0)
            if digit == "thumb":
                target = rail + V([-sign*.0095, .009, np.clip(root[2] - rail[2], -.025, .025)])
            else:
                for b, bend in zip(chain, (.60, .94, .65)):
                    self.orient(b, self.rotation(self.base.parent[b]) @ turn(FRONT, -sign*bend))
                target = V([rail[0] - sign*.010, rail[1] - .005, root[2] - .001])
            for _ in range(26):
                for i in (2, 1, 0):
                    b = chain[i]
                    pivot = self.origin(b)
                    current = unit(self.place(chain[-1], pad) - pivot)
                    wanted = unit(target - pivot)
                    axis = np.cross(current, wanted)
                    if np.linalg.norm(axis) < 1e-8:
                        continue
                    rot = turn(axis, min(.19, math.acos(np.clip(current @ wanted, -1, 1))))
                    directions = [self.rotation(k).copy() for k in chain[i:]]
                    for k, old in zip(chain[i:], directions):
                        self.r[k] = rot @ old
                        self.at.pop(k, None)


def grounded_grip(grip,left):
    rail=grip.copy()
    rail[0]+=.075 if left else -.066
    rail[1]=.002+(.264+.137 if left else .251+.131)
    rail[2]+=.097 if left else .111
    return rail


class Lowering(Carrier):
    def __init__(self,base,waiting,release=False):
        self.base,self.p=base,base.pivots
        self.at,self.r,self.grips={},{},{}
        self.gate_marks={};self.after=None;self.checking=False
        self.at["pelvis"]=V([-.018,.432,-.067])
        self.r["pelvis"]=turn(UP,.065)@turn(SIDE,.25)
        for name,yaw,pitch in (("spine_01",.04,.29),("spine_02",.046,.37),("spine_03",.043,.45),
                               ("neck_01",.08,.54),("Head",.10,.62)):
            self.orient(name,turn(UP,yaw)@turn(SIDE,pitch))
        for side,sign in (("l",1),("r",-1)):
            self.limb("thigh","calf","foot",side,[sign*.132,.071,-.057 if sign==1 else .069],[sign*.22,.025,1.])
            self.orient("foot_"+side,turn(UP,sign*.16))
            rail=grounded_grip(waiting.grips[side],side=="l")
            offset=V([sign*.001,.033,-.014]) if release else np.zeros(3)
            self.hold(side,sign,rail+offset)
            distance=np.linalg.norm(self.grips[side]-rail-offset)
            if distance>.001:
                raise ValueError(f"Lowering requires both original pail grips: {side}, {distance:.4f} m short")
            if release:
                for digit in DIGITS:
                    for k,flex in enumerate((.17,.23,.12)):
                        bone=f"{digit}_0{k+1}_{side}"
                        self.orient(bone,self.rotation(self.base.parent[bone])@turn(FRONT,-sign*flex))
            height=.264 if side=="l" else .251
            hinge=rail.copy()
            hinge[1]=.002+height*.82+.011
            self.gate_marks["bail_"+side]=hinge+turn(FRONT,(-1 if side=="l" else 1)*(.70 if release else 0.))@(rail-hinge)
            self.gate_marks["hand_"+side]=self.grips[side].copy()
            self.gate_marks["pail_base_"+side]=rail-V([0.,(.264+.137 if side=="l" else .251+.131),0.])


def sculpt(points):
    p = points.copy()
    x, y, z = points.T
    face = (np.abs(x) < .13) & (y > 1.48)
    front = np.clip((z - .009) / .06, 0, 1)
    jaw = np.exp(-((y - 1.574) / .031)**2)
    cheek = np.exp(-((y - 1.622) / .030)**2)
    p[:, 0] += face * x * (.072*jaw + .037*cheek)
    bridge = np.exp(-(x/.016)**2 - ((y-1.642)/.034)**2)
    chin = np.exp(-(x/.030)**2 - ((y-1.564)/.022)**2)
    p[:, 2] += face * front * (.0058*bridge + .0038*chin - .0015*cheek)
    # Slightly levelled working brow and a quiet, closed mouth.
    p[:, 1] -= face * front * .0019 * np.exp(-((y-1.676)/.011)**2 - ((x+.022)/.031)**2)
    return p


def index_nail(fig, pose, skin):
    # Rest the small plate on the dorsal skin of the actual left distal
    # phalanx. Its clipped outer corner is visible when Siv turns it upward.
    joint = "index_03_l"
    p = skin["POSITION"]
    axis = unit(pose.p["index_04_leaf_l"] - pose.p[joint])
    bind = skin["skin"].index(joint)
    amount = ((skin["JOINTS_0"] == bind)*skin["WEIGHTS_0"]).sum(axis=1)
    tip_vertices = p[amount > .45]
    advance = (tip_vertices-pose.p[joint])@axis
    end = advance.max()
    width = unit(np.cross(axis, UP))
    root = np.median(tip_vertices[advance >= np.quantile(advance,.62)],axis=0)
    root += axis*((end-.006)-(root-pose.p[joint])@axis)
    tri = skin["tri"][np.any(amount[skin["tri"]] > .35,axis=1)]
    a,b,c = p[tri].transpose(1,0,2)
    ab,ac=b-a,c-a
    det=ab[:,0]*ac[:,2]-ab[:,2]*ac[:,0]
    safe=np.where(abs(det)>1.e-10,det,np.nan)
    def seat(length,side):
        pick = root + axis*length + width*side
        dx,dz=pick[0]-a[:,0],pick[2]-a[:,2]
        v=(dx*ac[:,2]-dz*ac[:,0])/safe
        w=(ab[:,0]*dz-ab[:,2]*dx)/safe
        keep=(v>=0)&(w>=0)&(v+w<=1)
        if keep.any():
            pick[1]=(a[:,1]+v*ab[:,1]+w*ac[:,1])[keep].max()+.00022
        else:
            nearest=np.argmin(np.sum((tip_vertices[:,[0,2]]-pick[[0,2]])**2,axis=1))
            pick=tip_vertices[nearest]+V([0,.00020,0])
        return pose.place(joint,pick)
    edge=[(-.0035,-.0008),(-.003,-.0023),(.0003,-.0029),(.0033,-.0023),
          (.0041,-.0012),(.0042,.0001),(.0041,.0010),(.0036,.0021),
          (.0014,.0027),(-.0023,.0024),(-.0036,.0012)]
    if pose.checking:
        edge[6]=(.0020,.0009)
        edge[7]=(.0026,.0019)
    points=[seat(0,0)]+[seat(*offset) for offset in edge]
    fig.add("nail",points,[(0,i+1,(i+1)%len(edge)+1) for i in range(len(edge))],
            np.zeros((len(points),2)))
    # The gate and departure use the same foundation. Only the gate figure
    # has this magnified, lifted free edge and the named optical landmarks.
    if not hasattr(pose,"gate_marks"):return
    normal=unit(np.cross(seat(.00065,0)-seat(-.00065,0),seat(0,.00065)-seat(0,-.00065)))
    if normal@pose.rotation(joint)@UP<0:normal=-normal
    lip=[];faces=[]
    rim=[V(edge[i]) for i in [3,4,5,6,7,8]]
    for j in range(len(rim)-1):
        for k in range(4 if j==len(rim)-2 else 3):
            t=k/3;end=(1-t)*rim[j]+t*rim[j+1];length,side=end
            arch=.00012+.00037*math.exp(-((side-.0010)/.0011)**2) if pose.checking else .00012
            # Remove material at the chipped corner, retain a sliver of pale
            # keratin against the original intact flesh of the fingertip.
            inside=end*.82
            lip.extend([seat(*inside)+.000035*normal,
                        seat(length,side)+arch*normal,
                        seat(length+.00009,side)+.00008*normal])
    for i in range(len(lip)//3-1):
        for j in [0,1]:
            vertex=i*3+j;faces.extend([(vertex,vertex+3,vertex+4),(vertex,vertex+4,vertex+1)])
    fig.add("nail_edge",lip,faces,np.zeros((len(lip),2)))
    pose.gate_marks.update(nail_center=points[0],nail_normal=normal,
                           chipped_edge=lip[9*3+1],finger_pad=seat(.0034,-.0011)-normal*.0024)


def attention(part,pose,name):
    points=pose.skin(part,sculpt(part["POSITION"]))
    if not hasattr(pose,"gate_marks"):return points
    rest=part["POSITION"];head=pose.rotation("Head")
    if name=="brows":
        if not pose.after:return points
        for sign in [1,-1]:
            side=rest[:,0]*sign>0
            inner=np.clip((.067-abs(rest[side,0]))/.052,0.,1.)
            if pose.after=="turned":
                lift=(-.0014-.0011*inner) if sign>0 else (-.00040-.0006*inner)
                squeeze=sign*(-.0007)*inner
            else:
                lift=(.0017 if sign>0 else .0023)*(.52+.48*inner)
                squeeze=sign*.00035*inner
            delta=np.stack([squeeze,lift,np.zeros_like(lift)],axis=1)
            points[side]+=delta@head.T
        return points
    directions=[];contacts=[]
    for sign in [1,-1]:
        side=rest[:,0]*sign>0
        old=points[side]
        # Use the actual curved eye, with its baked pupil and catchlight.
        low,hi=old.min(axis=0),old.max(axis=0)
        center=(low+hi)*.5
        axis=head@FRONT
        front=np.argmax((old-center)@axis)
        if pose.after:
            target=(unit(pose.gate_marks["nail_center"]-center) if pose.after=="turned"
                    else unit(V([-.80,.01,.60])))
            h=head.T@target
            yaw=np.clip(math.atan2(h[0],h[2]),-.30,.30)
            pitch=np.clip(-math.atan2(h[1],math.hypot(h[0],h[2])),-.18,.24)
            shift=head@turn(UP,yaw)@turn(SIDE,pitch)@head.T
            points[side]=(old-center)@shift.T+center
            axis=shift@axis
        directions.append(axis);contacts.append(points[side][front])
    pose.gate_marks["eyes"]=np.mean(contacts,axis=0)
    pose.gate_marks["look_direction"]=unit(np.mean(directions,axis=0))
    return points



def dress(fig, pose, base, peasant):
    skin = base.parts["Superhero_Female"]
    p = skin["POSITION"]
    tri = skin["tri"]
    visible = ((abs(p[:, 0]) < .13) & (p[:, 1] > 1.465)) | (abs(p[:, 0]) > .488)
    fig.add("skin", pose.skin(skin, sculpt(p)), tri[np.all(visible[tri], axis=1)], skin["TEXCOORD_0"])
    index_nail(fig,pose,skin)
    for part_name, material in (("Eyebrows", "brows"), ("Eyes", "eyes")):
        part = base.parts[part_name]
        fig.add(material, attention(part,pose,material), part["tri"], part["TEXCOORD_0"])
    for part_name, material in (("Body", "shift"), ("Arms", "sleeves"), ("Feet", "boots")):
        part = peasant.parts["Female_Peasant_" + part_name]
        p, tri = part["POSITION"], part["tri"]
        if part_name == "Arms":
            tri = tri[np.all(abs(p[tri, 0]) < .535, axis=1)]
        fig.add(material, pose.skin(part, p), tri, part["TEXCOORD_0"])
    for side, sign in (("l", 1), ("r", -1)):
        # Doubled, pushed-up sleeve that meets the actual forearm.
        rings = []
        for x, ry, rz in [(.492, .040, .043), (.502, .045, .048), (.512, .043, .046),
                           (.522, .044, .047), (.532, .039, .043), (.535, .036, .040)]:
            row = [pose.place("lowerarm_" + side, [sign*x, 1.418 + ry*math.sin(a), -.053 + rz*math.cos(a)])
                   for a in np.linspace(0, TAU, 33)]
            rings.append(row)
        fig.rings("turnback", rings if side == "r" else rings[::-1], 2)
    hem_mid = V([-.014, .16, .004])
    angles = np.linspace(0, TAU, 73)

    def skirt(a, t):
        folds = .009*math.sin(9*a + t*.72) + .0055*math.cos(14*a - t*1.22)
        bottom = hem_mid + V([(.212+folds)*math.sin(a), .011*math.sin(3*a)+.006*math.sin(7*a),
                              (.190+folds)*math.cos(a)])
        waist = pose.place("spine_01", [.168*math.sin(a), 1.051, -.018+.143*math.cos(a)])
        panel=bottom*(1-t) + waist*t + V([.011*math.sin(a), 0, .014*math.cos(a)])*math.sin(math.pi*t)
        if isinstance(pose,Lowering):
            # The skirt breaks over the two raised knees in the squat.
            for side,sign in [("l",1),("r",-1)]:
                knee=pose.origin("calf_"+side)
                direction=unit(V([knee[0]-.5*(bottom[0]+waist[0]),0.,knee[2]-.5*(bottom[2]+waist[2])]))
                radial=V([math.sin(a),0.,math.cos(a)])
                fullness=max(0.,float(direction@radial))**4*math.sin(math.pi*t)**.8
                needed=max(0.,float((knee-panel)@radial)+.052)
                panel+=radial*needed*fullness
        return panel
    fig.rings("skirt", [[skirt(a,t) for a in angles] for t in np.linspace(0,1,26)], 6)
    fig.rings("skirt_edge", [[skirt(a,t)+V([.0013*math.sin(a),0,.0013*math.cos(a)]) for a in angles]
                             for t in [.008,.019,.030,.034]], 6)
    for lower, upper, name, lift in [(1.035, 1.087, "waist", .011), (1.046, 1.054, "waist_edge", .013)]:
        fig.rings(name, [[pose.place("spine_01", [(.171+lift)*math.sin(a), y,
                            -.018+(.142+lift)*math.cos(a)]) for a in angles]
                         for y in np.linspace(lower, upper, 4)], 4)
    # The shift has a short unbuttoned split at the throat and a folded facing.
    for sign in (-1,1):
        strips = []
        for t in np.linspace(0,1,12):
            row=[]
            for w in np.linspace(0,1,4):
                pt = [sign*(.013+.022*t+.012*w),1.491-.116*t,.026+.084*t+.002*w]
                row.append(pose.place("spine_03",pt))
            strips.append(row)
        fig.rings("turnback",strips if sign>0 else strips[::-1])
    return skin


def hair(fig, pose, skin):
    p = sculpt(skin["POSITION"])
    tri = skin["tri"]
    mask = (abs(p[:,0]) < .135) & (p[:,1] > 1.50)
    a,b,c = p[tri[np.all(mask[tri],axis=1)]].transpose(1,0,2)
    ab,ac = b-a,c-a
    origin = V([0,1.675,-.015])
    diff = origin-a
    other = np.cross(diff,ab)
    numer = (other*ac).sum(1)
    def support(ray):
        cross = np.cross(ray,ac)
        det = (ab*cross).sum(1)
        inv = np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-10)
        u = (diff*cross).sum(1)*inv
        v = (other@ray)*inv
        depth = numer*inv
        ok=(u>=0)&(v>=0)&(u+v<=1)&(depth>0)
        return float(depth[ok].max()) if ok.any() else 0.
    def surface(theta, t):
        front, back = max(0,math.cos(theta)), max(0,-math.cos(theta))
        part = .095*math.exp(-((theta+.27)/.32)**2)
        end = 1.83 - .50*front + .59*back + part
        phi = .009+t*(end-.009)
        ray = V([math.sin(phi)*math.sin(theta), math.cos(phi), math.sin(phi)*math.cos(theta)])
        depth = support(ray)
        if not depth:
            tangent = V([math.cos(theta), 0, -math.sin(theta)])
            cross = np.cross(ray,tangent)
            # Hair continues across the tiny openings at welded scalp seams.
            for gap in (.015,.04,.08):
                near=[support(unit(ray+gap*v)) for v in (tangent,-tangent,cross,-cross)]
                hits=[d for d in near if d>0]
                if len(hits)>=2:
                    depth=float(np.median(hits))
                    break
        if not depth: raise ValueError(f"No native hairline at {theta:.3f}, {t:.3f}")
        return origin+ray*(depth+.0034+.005*back+.0019*math.cos(theta*7-t*3.3)**2)
    fig.rings("hair",[[pose.place("Head",surface(a,t)) for a in np.linspace(-math.pi,math.pi,57)]
                      for t in np.linspace(1,0,17)],5)
    for i in range(26):
        a=-math.pi+TAU*(i+.15)/26
        path=[]
        for t in np.linspace(.1,.996,17):
            pt=surface(a+.25*math.sin(t*math.pi)*math.sin(a+.35),t)
            path.append(pose.place("Head",pt+.0008*unit(pt-origin)))
        fig.cord("hair_warm" if i%4==2 else "hair",path,
                 [.0004+.0015*math.sin(math.pi*j/16) for j in range(17)],.69,6)
    # A short work braid falls along the back of the right shoulder.
    for twist in range(3):
        path=[]
        for t in np.linspace(0,1,31):
            coil=TAU*(twist/3 + 2.20*t)
            spine=V([-.019-.057*t, 1.625-.136*t, -.113-.015*math.sin(t*math.pi)])
            width=.0125*(1-.52*t)
            path.append(pose.place("Head",spine+width*V([math.cos(coil),0,math.sin(coil)])))
        fig.cord("hair_warm" if twist==2 else "hair",path,np.linspace(.009,.0048,31),.88,8)
    rings=[]
    for t in (.93,.95,.975):
        spine=V([-.019-.057*t,1.625-.136*t,-.113-.015*math.sin(t*math.pi)])
        rings.append([pose.place("Head",spine+.011*V([math.sin(a),0,math.cos(a)]))
                      for a in np.linspace(0,TAU,17)])
    fig.rings("waist_edge",rings[::-1])


def pail(fig, grip, left, down, release_angle=0.):
    # The staves remain vertical and the nearly full water surface level.
    # The bail hangs from the real hand contact, with two forged hinge ears.
    h = .264 if left else .251
    radius = .131 if left else .125
    if down:
        grip=grounded_grip(grip,left)
    rim_y = grip[1] - (.137 if left else .131)
    center = V([grip[0], rim_y-h, grip[2]])
    angle0 = .13 if left else .31
    def ring(theta, y, r):
        return center+V([r*math.sin(theta),y,r*math.cos(theta)])
    count=14
    for i in range(count):
        a0=angle0+TAU*i/count
        a1=angle0+TAU*(i+1)/count
        top=h+.0014*math.sin(2.1*i)
        staves=[]
        for y,r in [(0,radius*.80),(.010,radius*.82),(h*.60,radius*.94),
                    (top-.004,radius),(top,radius*.991),(top,radius*.927),(top-.017,radius*.91)]:
            staves.append([ring(a,y,r) for a in np.linspace(a0+.002,a1-.002,4)])
        fig.rings(("ash_stave","oak_stave","oak_stave","pale_stave","oak_stave")[i%5],staves,1)
    angles=np.linspace(0,TAU,49)
    for level,rad in [(.107,.854),(.785,.98)]:
        centre_y=h*level
        yoke=[[ring(a,centre_y+dy,radius*rr+.0014) for a in angles]
              for dy,rr in [(-.009,rad),(-.007,rad+.012),(.007,rad+.012),(.009,rad)]]
        fig.rings("iron",yoke,4)
    y=h-.014
    fig.rings("water",[[ring(a,y,rr) for a in angles] for rr in [radius*.916,radius*.74,radius*.36,.00015]],2)
    for start,stop,rr in [(-1.45,-.14,.84),(.08,.91,.79),(2.09,2.84,.88)]:
        line=[ring(a,y+.0006,rr*radius) for a in np.linspace(start,stop,18)]
        fig.cord("meniscus",line,[.00045+.00075*math.sin(math.pi*i/17) for i in range(18)],.40,5)
    hinge = center + V([0,h*.82+.011,0])
    dropped = turn(FRONT,(-1 if left else 1)*(2.38 if down else release_angle))
    def swing(p):
        return hinge + dropped @ (p-hinge)
    for sign in (-1,1):
        lug=center+V([0,h*.82,sign*(radius+.0025)])
        path=[lug+V([.016*math.cos(a),.020*math.sin(a),0]) for a in np.linspace(0,TAU,19)]
        fig.cord("iron",path,[.0032]*len(path),.8,6)
        bail=[]
        for t in np.linspace(0,1,15):
            s=1-(1-t)**1.42
            roll=np.clip((t-.22)/.78,0,1)
            roll=roll*roll*(3-2*roll)
            z=lug[2]+sign*.0028*math.sin(t*math.pi)+(grip[2]+sign*.040-lug[2])*roll
            bail.append(swing(V([grip[0]+.0033*math.sin(t*math.pi),
                                 lug[1]+.011+(grip[1]-lug[1]-.011)*s,z])))
        fig.cord("bail",bail,[.0030]*len(bail),1,8)
    fig.cord("grip",[swing(grip+V([0,0,z])) for z in [-.045,-.042,-.034,.031,.042,.045]],
             [.0062,.011,.0122,.0122,.0106,.0055],1,13)
    # Bottom is closed even from the lower side of Greyfen's approach.
    fig.rings("oak_stave",[[ring(a,.0017,rr) for a in angles] for rr in [.00015,radius*.8]])


def images(folder):
    for name,filename,size in [("skin","T_Superhero_Female_Dark_BaseColor_1K.png",512),
                               ("eyes","T_Eye_Brown.png",128)]:
        with Image.open(SOURCE/filename) as original:
            img=original.convert("RGB")
            img.thumbnail((size,size),Image.Resampling.LANCZOS)
            img.save(folder/(name+".png"))
    with Image.open(SOURCE/"T_Peasant_BaseColor_Female.png") as original:
        luminance=np.asarray(original.convert("L").resize((384,384),Image.Resampling.LANCZOS),dtype=float)
        lo,hi=np.quantile(luminance,[.1,.93])
        Image.fromarray(np.uint8(np.clip(158+(luminance-lo)*91/max(hi-lo,1),113,251))).save(folder/"cloth.png")
    y,x=np.mgrid[:96,:96]
    rng=np.random.default_rng(635)
    weave=234+2.4*np.cos(TAU*(x+y)/6)+2.8*np.cos(TAU*y/4)+rng.normal(0,1.4,x.shape)
    weave = np.uint8(np.clip(weave, 0, 255))
    Image.fromarray(weave).save(folder/"weave.png")
    paint_skirt(weave, folder/"pail_wool.png")
    grain=224+9*np.cos(TAU*(4*x/96+.095*np.sin(TAU*y/96)))+4*np.cos(TAU*(13*x/96+.16*np.cos(TAU*y/96)))+rng.normal(0,2,x.shape)
    Image.fromarray(np.uint8(np.clip(grain,0,255))).save(folder/"staves.png")


def finish_portraits():
    subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
                    "--script", "res://tools/share_character_portrait_maps.gd", "--", "siv"], check=True)


def main():
    neutral=Source(SOURCE/"runtime/Universal_Female_FullBody_1K.gltf")
    peasant=Source(SOURCE/"Female_Peasant.gltf")
    waiting=Carrier(neutral)
    with tempfile.TemporaryDirectory(prefix="greyfen-siv-") as directory:
        folder=Path(directory)
        (folder/"project.godot").write_text("config_version=5\n")
        marks={}
        for title,key,pose in (("Waiting","waiting",waiting),("CheckingNail","checked",Carrier(neutral,True)),
                               ("TurnNailToLight","turned",Carrier(neutral,True,"turned")),
                               ("RegardRook","rook",Carrier(neutral,True,"rook")),
                               ("SetPailsDown","ground",Lowering(neutral,waiting)),
                               ("ReleaseBails","released",Lowering(neutral,waiting,True))):
            fig=Figure()
            skin=dress(fig,pose,neutral,peasant)
            hair(fig,pose,skin)
            for side in ("l","r"):
                if key in ("ground","released"):
                    pail(fig,grounded_grip(waiting.grips[side],side=="l"),side=="l",False,
                         .70 if key=="released" else 0.)
                else:
                    pail(fig,waiting.grips[side],side=="l",pose.checking)
            parts=fig.surfaces if key=="waiting" else {
                key:{"p":surface["p"],"n":surface["n"]} for key,surface in fig.surfaces.items()}
            (folder/(title+".json")).write_text(json.dumps(parts,separators=(",",":")))
            marks[key]={name:value.round(7).tolist() for name,value in pose.gate_marks.items()}
        (folder/"SivPoseMarks.json").write_text(json.dumps(marks,separators=(",",":")))
        images(folder)
        DEST.parent.mkdir(exist_ok=True,parents=True)
        subprocess.run(["godot","--headless","--path",str(folder),"--script",str(HERE/"bake_water_carrier.gd"),
                        "--",str(DEST)],check=True)
    finish_portraits()


if __name__=="__main__":
    main()
