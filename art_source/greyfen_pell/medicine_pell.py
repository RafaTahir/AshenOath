"""The felt rim, two real fingers and half a dose in Pell's own pallet."""
import json
import math

import numpy as np

from author_pell import (BedsidePose, Figure, SCALE, SIDE, UP, FRONT, TAU, V,
                         anatomy, child, hair, quilt, transfer, turn, unit)

# The board and camera use normalized time; all dimensions below are metres.
INSIDE = .0294
FLOOR = .006
RIM = .059
FULL = .0405  # depth of the original serving above the cup floor
NEAR = V([0.,RIM,-.0323])
ACT = [
    ("MedicineReady", -.06, -.085, .00, .00, .0, .0, .01, 1.),
    ("SmellMedicine", -.13,  .105, .08, .06, .0, .0, .03, 1.),
    ("AtTheSmell", -.22, -.145, .84, .55, .0, .0, .07, 1.),
    ("RimAtLip", -.11,  .050, .48, .27, .30, .0, .23, 1.),
    ("DrinkHalf", -.12, -.060, .88, .50, .60, .0, .96, .5),
    ("FromHerLip", -.19, -.105, .68, .40, .25, .1, .50, .5),
    ("LowerMedicine", -.27, -.030, .56, .43, .05, .36, .14, .5),
    ("TomasLook", -.53, -.025, .69, .67, .0, 1., .035, .5),
]


def packet(p,basis=None):
    return {"position":V(p).tolist(),"axes":(np.eye(3) if basis is None else basis).T.tolist()}


def facial(pose, points, kind):
    raw=V(points); x,y,z=raw.T
    q=child(raw)
    f=np.clip((z-.034)/.043,0.,1.)*np.clip((.12-abs(x))/.038,0.,1.)
    if kind=="Eyes":
        for sign in (-1,1):
            m=x*sign>0; center=q[m].mean(0)
            target=turn(UP,-.07-.21*pose.watch)@turn(SIDE,.22*(1-pose.watch)-.027*pose.watch)
            q[m]=(q[m]-center)@target.T+center
        return q
    arch=np.exp(-((abs(x)-.032)/.027)**2-((y-1.677)/.018)**2)*f
    inner=np.exp(-((abs(x)-.017)/.018)**2)
    eyes=np.exp(-((abs(x)-.033)/.019)**2-((y-1.648)/.0095)**2)*f
    lip=np.exp(-(x/.032)**2-((y-1.585)/.012)**2)*f
    lower=np.exp(-(x/.022)**2-((y-1.581)/.007)**2)*f
    corner=np.exp(-((abs(x)-.023)/.008)**2-((y-1.586)/.010)**2)*f
    nose=np.exp(-(x/.019)**2-((y-1.611)/.018)**2)*f
    # Draw the existing brows together, then allow just one to lift in her
    # reproach. Existing lips purse over the rim and flatten once it leaves.
    q[:,0]-=np.sign(x)*(.0018*pose.knit*inner*arch+.0011*pose.sip*lip)/SCALE
    q[:,1]+=((- .0028*inner+.0012*(1-inner))*pose.knit*arch+
              .0021*pose.watch*arch*(x<0)+.00155*pose.pinch*(eyes+nose)-
              .0017*pose.sip*lower-.00155*pose.pinch*corner)/SCALE
    q[:,2]+=(.0025*pose.sip*lip+.0011*pose.pinch*nose-.00065*pose.watch*lip)/SCALE
    return q


def facial_contact(pose, donor, x,y):
    body=donor.parts["Superhero_Female"]; tri=body["tri"]; raw=body["POSITION"]
    pts=raw[tri]
    tri=tri[(pts[:,:,0].min(1)<=x)&(pts[:,:,0].max(1)>=x)&(pts[:,:,1].min(1)<=y)&
            (pts[:,:,1].max(1)>=y)&(pts[:,:,2].min(1)>.028)]
    a,b,c=raw[tri].transpose(1,0,2); ab,ac=b-a,c-a
    det=ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0]
    inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-12)
    u=((x-a[:,0])*ac[:,1]-(y-a[:,1])*ac[:,0])*inv
    v=(ab[:,0]*(y-a[:,1])-ab[:,1]*(x-a[:,0]))*inv
    ok=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
    if not ok.any(): raise ValueError("Lost Pell's native facial surface")
    k=np.argmax(np.where(ok,a[:,2]+u*ab[:,2]+v*ac[:,2],-np.inf))
    point=V([1-u[k]-v[k],u[k],v[k]])@facial(pose,raw[tri[k]],"Skin")
    return pose.place("Head",point)


def radius(y):
    return float(np.interp(y,[0,.004,.012,.034,.052,.058,.061],
                            [.020,.0235,.026,.030,.0313,.0325,.0318]))


def half_tilt():
    z=np.linspace(-INSIDE,INSIDE,241)
    widths=np.sqrt(np.maximum(0.,INSIDE*INSIDE-z*z))
    low,high=.35,1.14
    for _ in range(36):
        angle=(low+high)*.5
        depth=RIM-.0007-FLOOR-(INSIDE+z)*math.tan(angle)
        if np.average(np.clip(depth,0.,RIM-FLOOR),weights=widths)>FULL*.5: low=angle
        else: high=angle
    return (low+high)*.5


class TakingMedicine(BedsidePose):
    def __init__(self, donor, rig, row):
        name,yaw,pitch,self.pinch,self.knit,self.sip,self.watch,tilt,volume=row
        self.base,self.p,self.at,self.r=rig,rig.pivots,{},{}
        self.aside=False
        self.at["pelvis"]=V([-.040,.364,-.165]); self.r["pelvis"]=turn(SIDE,-.36)
        for label,lean,look in [("spine_01",-.42,.005),("spine_02",-.45,.025),
                                ("spine_03",-.35+.10*pitch,.04+.06*yaw),
                                ("neck_01",-.12+.45*pitch,.38*yaw),("Head",.05+pitch,yaw)]:
            self.orient(label,turn(UP,look)@turn(FRONT,.025*self.pinch)@turn(SIDE,lean))
        self.face_points=lambda data,kind:facial(self,data,kind)
        self.lip=facial_contact(self,donor,-.004,1.5843)
        self.nose=facial_contact(self,donor,-.006,1.6230)
        eyes=donor.parts["Eyes"]; self.eyes=self.skin(eyes,facial(self,eyes["POSITION"],"Eyes")).mean(0)
        eye_frame=self.rotation("Head")@turn(UP,-.07-.21*self.watch)@turn(SIDE,.22*(1-self.watch)-.027*self.watch)
        if name=="DrinkHalf": tilt=half_tilt()
        self.cup_axes=turn(UP,-.15)@turn(SIDE,-tilt)
        if name=="MedicineReady": near=V([-.142,.600,-.029])
        elif name=="SmellMedicine": near=self.nose+self.rotation("Head")@V([-.004,-.017,.012])
        elif name=="AtTheSmell": near=self.lip+V([-.039,-.048,.070])
        elif name in ("RimAtLip","DrinkHalf"): near=self.lip+self.rotation("Head")@V([0,.0003,.00075])
        elif name=="FromHerLip": near=self.lip+V([-.017,-.022,.030])
        else: near=V([-.144,.632,-.049]) if name=="LowerMedicine" else V([-.152,.618,-.034])
        self.cup=near-self.cup_axes@NEAR
        self._right_grip(donor)
        # Her free hand settles over the coverlet's upper fold. No medicine
        # pose holds a second sheet, and the drawing pose keeps its own grip.
        self.limb("upperarm","lowerarm","hand","l",[.092,.550,-.022],[.73,-.43,-.51])
        self.orient("hand_l",transfer(SIDE,UP,[.12,-.65,.74],[.25,.74,.59]))
        for digit in ("thumb","index","middle","ring","pinky"):
            for i,theta in enumerate((.23,.37,.27)):
                b=f"{digit}_0{i+1}_l"
                self.orient(b,self.rotation(self.base.parent[b])@turn(FRONT,-theta))
        # The dose lives inside the rigid cup. Its local top changes slope
        # against gravity while the vessel tilts.
        self.liquid=fluid(self.cup,self.cup_axes,volume)
        rim=self.cup+self.cup_axes@NEAR
        self.marks={"PellMedicineEyes":packet(self.eyes,eye_frame),
                    "PellMedicineLip":packet(self.lip,self.rotation("Head")),
                    "PellMedicineRim":packet(rim,self.cup_axes),
                    "PellMedicineGrip":packet(self.actual_grip,self.cup_axes),
                    "Cup":packet(self.cup,self.cup_axes)}

    def _right_grip(self,donor):
        body=donor.parts["Superhero_Female"]
        self.pads={}
        self.pad_wall={}
        for dig in ("thumb","index","middle","ring","pinky"):
            n=f"{dig}_03_r"; idx=body["skin"].index(n)
            m=((body["JOINTS_0"]==idx)*body["WEIGHTS_0"]).sum(1)>.59
            verts=child(body["POSITION"][m])
            direction=unit(self.p[f"{dig}_04_leaf_r"]-self.p[n])
            dist=(verts-self.p[n])@direction
            end=verts[dist>=np.quantile(dist,.69)]
            mid=np.median(end,axis=0); mid[1]=np.quantile(end[:,1],.24)
            self.pads[dig]=end[np.argmin(np.linalg.norm(end-mid,axis=1))]
        wristrot=self.cup_axes@transfer(-SIDE,UP,[.22,.13,.966],[-.94,.19,.09])
        knuckle=self.p["middle_01_r"]
        hand=self.cup+self.cup_axes@V([-.030,.030,.003])-SCALE*wristrot@(knuckle-self.p["hand_r"])
        self.limb("upperarm","lowerarm","hand","r",hand,[-.80,-.45,.17])
        self.orient("hand_r",wristrot)
        # The back of her hand stays on the outside. Each pad is fitted to
        # its own level on the thrown wall, including the opposable thumb.
        for dig,a,y in [("thumb",1.74,.031),("index",.34,.042),("middle",.22,.033),
                        ("ring",.03,.025),("pinky",-.18,.017)]:
            r=radius(y)+.00040
            hit=self.cup+self.cup_axes@V([r*math.sin(a),y,r*math.cos(a)])
            chain=[f"{dig}_0{i}_r" for i in (1,2,3)]
            for k,b in enumerate(chain):
                self.orient(b,self.rotation(self.base.parent[b])@turn(FRONT,(.33,.46,.38)[k]))
            if dig=="thumb":
                # Her thumb is shorter than the three fingers visible across
                # the bowl. Rest it on the opposing quarter that her actual
                # phalanges can reach without flattening the joint.
                root=self.origin(chain[0])
                reach=SCALE*(np.linalg.norm(self.p[chain[1]]-self.p[chain[0]])+
                             np.linalg.norm(self.p[chain[2]]-self.p[chain[1]])+
                             np.linalg.norm(self.pads[dig]-self.p[chain[2]]))
                choices=[]
                for height in np.linspace(.023,.039,9):
                    for angle in np.linspace(.95,3.03,31):
                        r=radius(height)+.00040
                        candidate=self.cup+self.cup_axes@V([r*math.sin(angle),height,r*math.cos(angle)])
                        overshoot=max(0.,np.linalg.norm(root-candidate)-reach*.93)
                        choices.append((np.linalg.norm(candidate-hit)+overshoot*45.,candidate))
                hit=min(choices,key=lambda entry:entry[0])[1]
            self.fit_pad(chain,self.pads[dig],hit)
            fitted=self.cup_axes.T@(self.place(chain[-1],self.pads[dig])-self.cup)
            self.pad_wall[dig]=abs(math.hypot(fitted[0],fitted[2])-radius(fitted[1]))
        self.actual_grip=self.place("middle_03_r",self.pads["middle"])


def cup():
    vessel=Figure()
    angles=np.linspace(0,TAU,49)
    def ring(r,y):
        return [[r*(1+.009*math.sin(3*a+.6))*math.sin(a),y+.00027*math.cos(3*a),
                 r*(1+.009*math.sin(3*a+.6))*math.cos(a)] for a in angles]
    profile=[(.001,.001),(.019,.001),(.0225,.003),(.0241,.007),(.0261,.013),
             (.0282,.023),(.0300,.034),(.0309,.046),(.0314,.052),(.0327,.057),
             (.0328,.059),(.0317,.060),(.0303,.0595),(INSIDE,.057)]
    vessel.rings("MedicineClay",[ring(r,y) for r,y in profile],2)
    vessel.rings("InsideClay",[ring(r,y) for r,y in [(INSIDE,.057),(INSIDE,FLOOR+.004),
                                                        (INSIDE-.002,FLOOR),(.0001,FLOOR)]],2)
    vessel.rings("ClayFoot",[ring(.022,.0015),ring(.0225,.0023),ring(.023,.0033)],2)
    return vessel


def fluid(at,axes,volume):
    # Clip the top of the dose to its round interior. Gravity fixes the level
    # across the rim even while the cup is tipped. At peak tilt the near
    # meniscus touches Pell's lip and the upright return contains half a dose.
    up=axes.T@UP
    horizontal=V([up[0],up[2]])
    magnitude=np.linalg.norm(horizontal)
    along=horizontal/max(magnitude,1e-12)
    other=V([along[1],-along[0]])
    if magnitude<1e-6: along,other=V([0.,1.]),V([1.,0.])
    xs=np.linspace(-INSIDE,INSIDE,161)
    spans=np.sqrt(np.maximum(0,INSIDE**2-xs**2))
    def retained(h):
        y=(h-xs*magnitude)/up[1]
        return np.average(np.clip(y-FLOOR,0.,RIM-FLOOR),weights=spans)
    lo,hi=-.06,.11
    for _ in range(40):
        level=(lo+hi)*.5
        if retained(level)>FULL*volume: hi=level
        else: lo=level
    level=min((lo+hi)*.5,(RIM-.0007)*up[1]-INSIDE*magnitude)
    limit=np.clip((level-FLOOR*up[1])/max(1e-7,magnitude),-INSIDE,INSIDE)
    center=along*(limit-INSIDE)*.5
    def point(xz):
        y=max(FLOOR+.00025,(level-horizontal@xz)/up[1])
        return V([xz[0],y,xz[1]])
    ring=[]
    for angle in np.linspace(0,TAU,49):
        direction=other*math.sin(angle)+along*math.cos(angle)
        dot=center@direction
        reach=-dot+math.sqrt(max(0,dot*dot+INSIDE**2-center@center))
        plane=direction@along
        if plane>1e-6: reach=min(reach,(limit-center@along)/plane)
        ring.append(point(center+direction*reach))
    fig=Figure()
    pts=[point(center),*ring]
    fig.add("Medicine",pts,[(0,i+1,i+2) for i in range(48)],
            [[.5,.5],*[[.5+.5*math.sin(a),.5+.5*math.cos(a)] for a in np.linspace(0,TAU,49)]])
    return fig


def write_medicine(path,donor,rig):
    def save(key,value):
        (path/(key+".json")).write_text(json.dumps(value,separators=(",",":")))
    save("Cup",cup().surfaces)
    marks={}
    for row in ACT:
        pose=TakingMedicine(donor,rig,row)
        fig=Figure();anatomy(fig,pose,donor);hair(fig,pose,donor);quilt(fig,pose)
        save(row[0],{key:{"p":s["p"],"n":s["n"]} for key,s in fig.surfaces.items()})
        save("Dose"+row[0],pose.liquid.surfaces)
        marks[row[0]]=pose.marks
        if row[0]=="DrinkHalf": print("Pell cup pad distances from thrown clay wall (mm):", {k:round(v*1000,2) for k,v in pose.pad_wall.items()},flush=True)
    save("MedicineMarks",marks)
    print("Pell medicine, pallet-local contacts:",flush=True)
    for name in ("MedicineReady","SmellMedicine","DrinkHalf","TomasLook"):
        print(name, {k:np.round(v["position"],4).tolist() for k,v in marks[name].items() if k!="Cup"},flush=True)
