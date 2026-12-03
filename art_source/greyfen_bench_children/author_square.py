"""Two children bargaining with Greyfen's hen, in the square bench's coordinates.

The CC0 village anatomies supply continuous lips, lids, fingers, and the shoe
and hose cuts. Each child has their own growing proportions, fitted clothes,
head covering or groom, floor support, and hand gesture. No named actor or
previously dressed child is baked here. Front of the bench is +Z.
"""
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "art_source/narrative_props/prologue"))
from author_sella_gate import Figure, Pose, Source, SOURCE, SCALE, SIDE, UP, FRONT, DIGITS, turn, transfer, unit
sys.path.insert(0, str(ROOT / "art_source/greyfen_shrine_girl"))
from author_girl import SkinRay

V = np.asarray
TAU = math.tau
ANG = np.linspace(0, TAU, 41)
OUT = GAME / "assets/narrative_props/greyfen/bench_hen_children.res"
ROOTS = {True: V([1.40, 0., .48]), False: V([-.93, 0., .75])}
BIRD = V([.48, .24, .11])
HEN_EYE = V([.521, .301, .248])
POSES = ("Waiting", "Bargaining", "Following")


def step(a, b, raw):
    t = np.clip((raw-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def form(points, older, lift=0., follow=0.):
    """Adult bind coordinates to the individual child's shortened bind."""
    p = np.atleast_2d(points)
    x, y, z = p.T
    if older:
        levels = [-.02,.0,.40,.73,.932,1.055,1.29,1.418,1.485,1.55,1.594,1.656,1.704,1.767,1.82]
        heights = [-.014,0,.297,.552,.709,.804,.978,1.077,1.123,1.167,1.203,1.258,1.30,1.366,1.401]
        low, eye, mouth, cheek, width, cranium = 1.48,1.67,1.588,1.622,.730,.88
    else:
        levels = [-.02,0,.448,.79,.949,1.072,1.311,1.455,1.53,1.60,1.65,1.70,1.76,1.81,1.86]
        heights = [-.013,0,.249,.448,.545,.616,.748,.844,.903,.954,.995,1.044,1.096,1.148,1.182]
        low, eye, mouth, cheek, width, cranium = 1.526,1.709,1.625,1.652,.583,.81
    h = np.interp(y, levels, heights)
    head = step(low, low+.073, y)*step(.17,.125,abs(x))
    front = step(.01,.065,z)*head
    jaw = np.exp(-((y-mouth+.018)/.025)**2)
    cheeks = np.exp(-((y-cheek)/.033)**2)
    crown = step(eye-.01, eye+.08,y)
    xx = x*(width*(1-head)+(cranium+(.025 if older else .109)*cheeks-.10*jaw+.077*crown)*head)
    depth = (z+.022)*(width*(1-head)+(cranium+.059*crown)*head)-.015
    bridge = np.exp(-(x/.021)**2-((y-cheek-.017)/.034)**2)
    lip = np.exp(-(x/.023)**4-((y-mouth)/.010)**2)
    brow = np.exp(-((abs(x)-.035)/.028)**2-((y-eye-.012)/.016)**2)
    tip = np.exp(-((abs(x)-.027)/.013)**2-((y-mouth)/.014)**2)
    depth += front*((.003 if older else .006)*cheeks-.004*jaw-(.005 if older else .011)*bridge+(.002 if older else .0038)*lip)
    h += front*(brow*((.0015 if older else .0034)+lift*.0026+follow*.001*(x>0)) +
                tip*((.002 if older else -.001)+.002*lift) + lip*.0008*follow)
    return (np.column_stack((xx,h,depth))/SCALE).reshape(np.shape(points))


class Bind:
    def __init__(self, donor, older):
        self.parent = donor.parent
        self.pivots = {k: form(p,older) for k,p in donor.pivots.items()}


class Bargainer(Pose):
    def __init__(self, body, clothes, older, frame):
        self.older = older
        self.base = Bind(body, older)
        self.p = self.base.pivots
        self.offer, self.follow = float(frame=="Bargaining"), float(frame=="Following")
        a,b = self.offer,self.follow
        self.root = ROOTS[older]
        toward = BIRD-(V([1.40,0.,.17]) if older else self.root)
        self.world_basis = turn(UP,math.atan2(toward[0],toward[2]))
        self.at = {"pelvis":V([0.,.302,-.077]) if older else V([.006,.240,-.035])}
        self.r = {"pelvis":turn(SIDE,.26 if older else .12)@turn(FRONT,.032 if older else -.028)}
        # A forward folded hip, with the neck lifted again to see the bird.
        # On the second look turn towards the opening in the front of the bench.
        gaze = V([.71,.30,.91])-self.root
        end_yaw = math.atan2(*(self.world_basis.T@gaze)[[0,2]])
        for bone, frac, angle in [("spine_01",.055,.53),("spine_02",.11,.66),
                                 ("spine_03",.17,.77),("neck_01",.48,.54),("Head",.83,.46 if older else .35)]:
            pitch = angle if older else angle*.67
            roll = (.045 if older else -.050) + a*(.035 if older else -.045)
            yaw = (end_yaw*b*.91)*frac + (-.02 if older else .065)*frac
            self.orient(bone,turn(UP,yaw)@turn(SIDE,pitch+a*.065-b*.058)@turn(FRONT,roll))
        self.legs(clothes)
        self.hands()
        self.marks = {}

    def world(self, local):
        return self.root+np.asarray(local)@self.world_basis.T

    def legs(self, clothes):
        feet = clothes.parts[("Female" if self.older else "Male")+"_Peasant_Feet"]
        for side,sgn in (("l",1),("r",-1)):
            if self.older:
                target=V([sgn*.122,.051,.046 if sgn>0 else -.118])
                for it in range(3):
                    for shaft in ("thigh_","calf_","foot_"):
                        self.r.pop(shaft+side,None);self.at.pop(shaft+side,None)
                    self.limb("thigh","calf","foot",side,target,[sgn*.34,-.13,.99])
                    self.orient("foot_"+side,turn(UP,sgn*.19))
                    sole=self.skin(feet,form(feet["POSITION"],True))[feet["POSITION"][:,0]*sgn>0]
                    if it<2: target[1]+=.001-sole[:,1].min()
            else:
                # The knees carry the weight; the shins lie back on the floor,
                # the old soft shoes turn sole-up behind them, toes touching.
                thigh,calf,foot = (f+"_"+side for f in ("thigh","calf","foot"))
                hip=self.origin(thigh)
                upper=self.p[calf]-self.p[thigh]; lower=self.p[foot]-self.p[calf]
                knee_drop=hip[1]-.049
                sideways=sgn*.041
                forward=math.sqrt(max(.0001,(SCALE*np.linalg.norm(upper))**2-knee_drop**2-sideways**2))
                knee=hip+V([sideways,-knee_drop,forward])
                self.orient(thigh,transfer(upper,FRONT,knee-hip,FRONT))
                shin=unit([sgn*.17,.084,-1.])
                self.orient(calf,transfer(lower,FRONT,shin,-UP))
                # Extend the dorsum, leaving the boot's toe cap on the ground.
                self.orient(foot,turn(UP,sgn*.29)@turn(SIDE,2.77))
        if not self.older:
            # Settle the posed knees and shoe tops onto the same bench floor.
            minimum=1.
            for suffix in ("Legs","Feet"):
                part=clothes.parts["Male_Peasant_"+suffix]
                minimum=min(minimum,self.skin(part,form(part["POSITION"],False))[:,1].min())
            for name in self.at:
                self.at[name]=self.at[name]+UP*(.001-minimum)

    def hands(self):
        a,b=self.offer,self.follow
        for side,sgn in (("l",1),("r",-1)):
            if self.older and side=="l":
                wrist=V([-.053,.302,.312])+a*V([.007,-.037,.097])+b*V([.012,-.019,.045])
                axis=unit([.10,.105,1.]); dors=unit([.12,-1.,.065])
                pole=V([1.,-.55,-.58]); bends=(.11,.16,.20,.27,.29)
            elif self.older:
                wrist=V([-.195,.278,.181])+a*V([.002,-.004,.003])
                axis=unit([.04,-.77,.59]); dors=unit([-.72,.29,.55]);pole=V([-.85,.05,-.57]);bends=(.25,.32,.40,.46,.39)
            elif side=="r":
                wrist=V([-.08,.334,.233])+a*V([-.010,-.020,.051])+b*V([.024,.008,.016])
                axis=unit([.14,.36,.924]);dors=unit([.15,-.97,.20])
                pole=V([-.85,-.64,-.39]);bends=(.18+.42*a,.24+.55*a,.35+.32*a,.43+.18*a,.28)
            else:
                wrist=V([.122,.232,.104])+b*V([.01,.014,0])
                axis=unit([.18,-.90,.39]);dors=unit([.86,.17,.35]);pole=V([.84,-.40,-.48]);bends=(.20,.24,.34,.38,.26)
            self.limb("upperarm","lowerarm","hand",side,wrist,pole)
            self.orient("hand_"+side,transfer(sgn*SIDE,UP,axis,dors))
            for finger,bend in zip(DIGITS,bends):
                for k,f in enumerate((.92,.91,.66),1):
                    bone=f"{finger}_0{k}_{side}"
                    self.orient(bone,self.rotation(self.base.parent[bone])@turn(FRONT,-sgn*bend*f))

    def cloth(self, bone, raw):
        return self.place(bone,form(raw,self.older))

def contact(surface, posed, raw_at):
    """Barycentric contact on the actual underside of the palm, along +Y."""
    p=surface["POSITION"]; tris=surface["tri"]; tri=p[tris]
    lo,hi=tri.min(1),tri.max(1)
    take=(lo[:,0]<=raw_at[0])&(hi[:,0]>=raw_at[0])&(lo[:,2]<=raw_at[2])&(hi[:,2]>=raw_at[2])
    faces=tris[take]
    a,b,c=p[faces][:,:,[0,2]].transpose(1,0,2)
    d,e=b-a,c-a; q=raw_at[[0,2]]-a
    det=d[:,0]*e[:,1]-d[:,1]*e[:,0];den=np.where(abs(det)>1.e-12,det,1.)
    u=(q[:,0]*e[:,1]-q[:,1]*e[:,0])/den;v=(d[:,0]*q[:,1]-d[:,1]*q[:,0])/den
    good=(u>=0)&(v>=0)&(u+v<=1)&(abs(det)>1.e-12)
    w=np.column_stack((1.-u-v,u,v))
    i=np.argmin(np.where(good,np.sum(w*p[faces][:,:,1],axis=1),np.inf))
    a,b,c=posed[faces[i]]
    normal=unit(np.cross(b-a,c-a))
    return w[i]@posed[faces[i]],normal


def complexion(fig, pose, body):
    older=pose.older
    part=body.parts["Superhero_Female" if older else "SuperHero_Male"]
    raw=part["POSITION"];tri=part["tri"]
    final=pose.skin(part,form(raw,older,pose.offer,pose.follow))
    keep=((abs(raw[:,0])<.139)&(raw[:,1]>(1.46 if older else 1.482))) | (abs(raw[:,0])>.405)
    fig.add("OlderSkin" if older else "YoungerSkin", final, tri[np.all(keep[tri],axis=1)],part["TEXCOORD_0"])
    for kind, material in (("Eyes","UmberEyes" if older else "HazelEyes"),("Eyebrows","BlackLocks" if older else "FlaxHair")):
        piece=body.parts[kind];p=piece["POSITION"].copy()
        if kind=="Eyebrows":
            y=1.67 if older else 1.71
            p[:,1]=y+(p[:,1]-y)*(.90 if older else .67)
        cp=form(p,older,pose.offer,pose.follow)
        if kind=="Eyes":
            watch = V([.71,.30,.91]) if pose.follow else HEN_EYE
            aim = pose.world_basis.T @ (watch-pose.root)
            eye = pose.skin(piece,cp).mean(0)
            gaze = pose.rotation("Head").T @ unit(aim-eye)
            yaw = np.clip(math.atan2(gaze[0],gaze[2]),-.31,.31)
            pitch = np.clip(math.atan2(-gaze[1],math.hypot(gaze[0],gaze[2])),-.24,.28)
            motion=turn(UP,yaw)@turn(SIDE,pitch)
            for sign in (-1,1):
                use=p[:,0]*sign>0
                centre=cp[use].mean(0)
                cp[use]=(cp[use]-centre)@motion.T+centre
        out=pose.skin(piece,cp)
        fig.add(material,out,piece["tri"],piece["TEXCOORD_0"])
        if kind=="Eyes": pose.marks["CrouchingEyes" if older else "KneelingEyes"]=out.mean(0)
    if older:
        wrist=body.pivots["hand_l"]
        middle=.68*body.pivots["middle_01_l"]+.32*body.pivots["index_01_l"]
        hand,n=contact(part,final,wrist+.70*(middle-wrist))
        upward=-pose.rotation("hand_l")@UP
        if n@upward<0: n=-n
        pose.marks["OfferedCrumb"]=hand+n*.0055
    digit= "index_03_l" if older else "index_03_r"
    end= "index_04_leaf_l" if older else "index_04_leaf_r"
    wt=((part["JOINTS_0"]==part["skin"].index(digit))*part["WEIGHTS_0"]).sum(1)
    d=(raw-body.pivots[digit])@unit(body.pivots[end]-body.pivots[digit])
    used=wt>.55;tip=used&(d>=np.quantile(d[used],.80))
    pose.marks["OfferingFingers" if older else "CoaxingFingers"]=final[tip].mean(0)
    return final


def fit_clothes(fig,pose,clothes):
    older=pose.older
    prefix="Female" if older else "Male"
    for piece,mtl in (("Body","SlateJerkin" if older else "OatShirt"),
                      ("Legs","ClayHose" if older else "UmberHose"),("Feet","ChestnutLeather" if older else "ScuffedBoots")):
        src=clothes.parts[prefix+"_Peasant_"+piece];raw=src["POSITION"].copy()
        if older and piece=="Body":
            # Take the mature darts out; cut down the neckline and finish the
            # sides of the shorter blue work tunic above the crouched thighs.
            chest=step(1.27,1.42,raw[:,1])*step(.13,.035,abs(raw[:,0]))*step(.025,.10,raw[:,2])
            raw[:,2]-=.024*chest
        fig.add(mtl,pose.skin(src,form(raw,older)),src["tri"],src["TEXCOORD_0"])
    y0=1.418 if older else 1.455
    z0=-.054 if older else -.055
    for side,sgn in (("l",1),("r",-1)):
        def points(x,ry,rz,angle):
            pleat=(.0021*math.sin(7.*angle+x*3.2)+.0019*math.sin(10.*angle-2.*x))
            q=V([sgn*x,y0+(ry+pleat)*math.cos(angle),z0+(rz+pleat)*math.sin(angle)])
            wrist=step(.34 if older else .38,.42 if older else .49,x)
            return ((1-wrist)*pose.cloth("upperarm_"+side,q)+wrist*pose.cloth("lowerarm_"+side,q))
        sections=[(.100,.065,.066),(.139,.079,.079),(.190,.070,.069),(.255,.060,.062),
                  (.32,.055,.059),(.382,.055,.054),(.425,.052,.053),(.46,.051,.052),
                  (.49,.050,.048),(.519,.045,.043),(.539,.042,.039),(.546,.040,.037)]
        if not older:
            sections=[(x*1.085,ry*1.03,rz*1.025) for x,ry,rz in sections]
        rows=[[points(x,ry,rz,k) for k in ANG] for x,ry,rz in sections]
        fig.rings("LichenLinen" if older else "OatShirt",rows if sgn==1 else rows[::-1],4)
        x,r,z=sections[-1]
        rim=[[points(x+u,r+offset,z+offset,k) for k in ANG] for u,offset in ((-.031,.006),(-.029,.008),(-.024,.007),(-.007,.005),(.000,.005),(.004,.002))]
        fig.rings("LinenEdge" if older else "OatCuffs",rim if sgn==1 else rim[::-1],3)
        if not older:
            # The younger child's elbow is still a little lost in the shirt.
            # Fine gathers run a short way up the inside of each rolled cuff.
            for a in np.linspace(.09,TAU-.09,13):
                ps=[points(x+u,r+.006,z+.006,a+.04*t) for t,u in enumerate((-.023,-.018,-.015))]
                fig.cord("OatThread",ps,[.00032,.00044,.00028],.7,5)
    # Fitted collar on the older child's little jerkin. The younger child's
    # short triangular kerchief sits above the rounded neckline of the shirt.
    def neck(a,t):
        r=(.079+.035*t if older else .087+.047*t)
        front=max(0.,math.cos(a))
        y=(1.49 if older else 1.526)-t*(.022+.017*front if older else .028+.081*front**5)
        z=(-.023 if older else -.029)+r*(.82 if older else .90)*math.cos(a)
        return pose.cloth("spine_03",[r*math.sin(a),y,z])
    top=[[neck(a,t) for a in ANG] for t in np.linspace(0,1,10)]
    fig.rings("JerkinEdge" if older else "RedKerchief",top,3)
    fig.cord("LinenEdge" if older else "KerchiefEdge",[neck(a,1.01) for a in ANG],[.0014]*len(ANG),.72,6)
    if older:
        for sign in (-1,1):
            path=[pose.cloth("spine_03",[sign*(.007+.011*t),1.44-.082*t,.071+.043*t]) for t in np.linspace(0,1,9)]
            fig.cord("JerkinEdge",path,[.0022]*len(path),.62,7)


def head_finish(fig,pose,ray,final):
    older=pose.older
    centre=V([.0,1.673 if older else 1.706,-.019])
    rotation=pose.rotation("Head")
    def scalp(a,t):
        front=max(0.,math.cos(a));back=max(0.,-math.cos(a))
        end=1.70-.47*front+.47*back+.085*front*math.sin(a+.4)
        p=.018+(end-.018)*t
        d=unit([math.sin(a)*math.sin(p),math.cos(p),math.cos(a)*math.sin(p)])
        q,n=ray.sample(centre+d*.28,-d,final)
        return q,n
    def head(a,t):
        q,n=scalp(a,t)
        r=.0038+.0022*math.sin(6*a+2.8*t)**2 if older else .0034
        return q+n*r
    fig.rings("BlackLocks" if older else "FlaxHair",[[head(a,t) for a in ANG] for t in np.linspace(1,0,15)],3)
    if older:
        # Short, heavy dark waves grow out from an off-centre part and turn
        # back at the cheeks. The soft broken outline is visible beyond the rim.
        for i in range(38):
            angle=TAU*i/38+.045
            tvals=np.linspace(.07,1.,15)
            strand=[head(angle+.20*math.sin(4.5*t+.36*math.cos(angle))+.12*t,t) for t in tvals]
            q,n=scalp(angle+.20*math.sin(4.5+.36*math.cos(angle))+.12,1.)
            drop=.008+.012*(1.-math.cos(angle))*.5+.003*math.sin(i*2.3)
            strand.extend([q+n*.007+rotation@V([.002,-drop*.60,.002]),
                           q+n*.004+rotation@V([-.002,-drop,.002])])
            radii=[.0006+.0043*math.sin(math.pi*(j+.45)/len(strand))**.65 for j in range(len(strand))]
            fig.cord("WarmLocks" if i%4==1 else "BlackLocks",strand,radii,.49,6)
        return
    def cap(a,t):
        p,n=scalp(a,.014+.83*t)
        extra=.011+.017*(1-t)+.0012*math.cos(6*a)*(t**.8)
        crown=rotation@V([-.026*(1-t)**2,.012*(1-t),-.009*(1-t)])
        return p+n*extra+crown
    for i in range(6):
        s=i*TAU/6; e=(i+1)*TAU/6
        rows=[[cap(a,t) for a in np.linspace(s,e,9)] for t in np.linspace(1,0,15)]
        fig.rings("RustCap",rows,1)
        path=[cap(s,t)+rotation@UP*.0008 for t in np.linspace(.05,1.,19)]
        fig.cord("CapSeam",path,[.0011]*len(path),.8,6)
    # Turned welt keeps the cloth on the brow; wisps are visible below it.
    fig.rings("CapWelt",[[cap(a,t)+nudge*(cap(a,t)-pose.origin("Head")) for a in ANG]
                          for t,nudge in ((.81,.018),(.83,.034),(.98,.035),(1.01,.007))],3)
    for i in range(22):
        a=TAU*(i+.25)/22
        ps=[head(a+.085*(1-t),t) for t in np.linspace(.72,1.,8)]
        ps.append(ps[-1]+rotation@V([.0025,-.009,.0015]))
        fig.cord("FlaxHair",ps,[.0033*(1-.9*t) for t in np.linspace(0,1,len(ps))],.53,6)


def finish_geo(fig,pose):
    # Seat the final weighted clothing, including the soles and kneeling
    # knees, instead of relying just on the joints' ideal positions.
    supports=("ClayHose","ChestnutLeather") if pose.older else ("UmberHose","ScuffedBoots")
    lowest=min(np.min(V(fig.surfaces[k]["p"]).reshape((-1,3))[:,1]) for k in supports)
    floor_offset=(.0004-lowest)*UP
    for part in fig.surfaces.values():
        p=V(part["p"]).reshape((-1,3));n=V(part["n"]).reshape((-1,3))
        part["p"]=pose.world(p+floor_offset).round(6).flatten().tolist()
        part["n"]=(n@pose.world_basis.T).round(6).flatten().tolist()
    marks={k:pose.world(v+floor_offset).round(6).tolist() for k,v in pose.marks.items()}
    marks["CrouchingGround" if pose.older else "KneelingGround"]=pose.root.tolist()
    return marks


def seat_clearance(folder, marks):
    """Plant one stance for the entire gesture in front of the real bench.

    Each slab support is full-depth. Take the forward extent of every triangle
    which can enter the seat or slab X/Y region throughout the two blends.
    Translating the entire solid figure once keeps both shoes stationary.
    """
    poses=[json.loads((folder/(key+".json")).read_text()) for key in POSES]
    travel=0.
    for name,part in poses[0].items():
        if not name.startswith("Crouching/"): continue
        tri=np.array(part["i"]).reshape((-1,3))
        frames=np.stack([V(p[name]["p"]).reshape((-1,3))[tri] for p in poses])
        lo=frames.min(axis=(0,2)); hi=frames.max(axis=(0,2))
        # Left/right support has .18 m width and .525 m front-to-back.
        # The full 2.40 x .70 top occupies the next .12 m of height.
        for x1,x2,y1,y2,front in ((.822,1.002,0.,.42,.35),(-1.2,1.2,.42,.54,.382)):
            across=(lo[:,0]<=x2+.008)&(hi[:,0]>=x1-.008)&(lo[:,1]<=y2+.007)&(hi[:,1]>=y1-.007)
            if across.any(): travel=max(travel,front-lo[across,2].min())
    if travel<=0: return
    for frame,data in zip(POSES,poses):
        for name,part in data.items():
            if name.startswith("Crouching/"):
                points=V(part["p"]).reshape((-1,3))
                points[:,2]+=travel
                part["p"]=points.round(6).ravel().tolist()
        for mark in ("CrouchingGround","CrouchingEyes","OfferedCrumb","OfferingFingers"):
            marks[frame][mark][2]+=travel
        (folder/(frame+".json")).write_text(json.dumps(data,separators=(",",":")))


def textures(folder):
    pair=[("T_Superhero_Female_Dark_BaseColor_1K.png",[166,119,94],"older"),
          ("T_Superhero_Male_Dark_1K.png",[207,165,135],"younger")]
    for name,colour,key in pair:
        source=Image.open(SOURCE/name).convert("RGB").resize((512,512),Image.Resampling.LANCZOS)
        lum=np.asarray(source.convert("L"),float)
        soft=np.asarray(source.convert("L").filter(ImageFilter.GaussianBlur(2.7)),float)
        lo,hi=np.quantile(lum,[.15,.94])
        broad=np.clip(.80+.23*(soft-lo)/max(hi-lo,5.),.66,1.09)
        hue=np.asarray(source,float);hue-=hue.mean(2,keepdims=True)
        rgb=broad[:,:,None]*V(colour)+hue*.085+(lum-soft)[:,:,None]*.34
        Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(folder/(key+".png"))
    eye=Image.open(SOURCE/"T_Eye_Brown.png").convert("RGB")
    eye.resize((192,192),Image.Resampling.LANCZOS).save(folder/"eyes.png")
    atlas=Image.open(SOURCE/"T_Peasant_BaseColor_1K.png").convert("L").resize((448,448),Image.Resampling.LANCZOS)
    v=np.asarray(atlas,float);lo,hi=np.quantile(v,[.12,.96])
    Image.fromarray(np.uint8(np.clip(181.+65.*(v-lo)/max(5,hi-lo),131,255))).save(folder/"seams.png")
    y,x=np.mgrid[:144,:144];rng=np.random.default_rng(42124)
    flax=np.where((x//4+y//6)%2,7*np.cos(x*TAU/4)+2*np.cos(y*TAU/6),
                  3*np.cos(x*TAU/4)+6*np.cos(y*TAU/6))
    wool=4*np.cos(TAU*(x+2*y)/12)+3*np.sin(TAU*(2*x-y)/9)+rng.normal(0,4,x.shape)
    crumb=rng.normal(0,4,x.shape)-(rng.random(x.shape)>.89)*rng.uniform(3,28,x.shape)
    for name,arr in (("linen",flax+rng.normal(0,1.35,x.shape)),("wool",wool),("bread",crumb)):
        Image.fromarray(np.uint8(np.clip(232+arr,0,255))).save(folder/(name+".png"))


def morsel():
    f=Figure();offset=V([.001,.0002,-.0008])
    def ring(t):
        points=[]
        for a in np.linspace(0,TAU,17):
            lumps=1.+.14*math.sin(3*a+.9*t)+.11*math.cos(5*a-1.6*t)+.065*math.sin(7*a+2*t)
            points.append(offset+V([.0092*math.sin(t)*lumps*math.cos(a),
                                     .0047*math.cos(t)*(1.+.10*math.sin(3*a)*math.sin(t))-.00045,
                                     .0067*math.sin(t)*lumps*math.sin(a)]))
        return points
    f.rings("TornCrumb",[ring(t) for t in np.linspace(.015,1.98,8)])
    f.rings("BakedCrust",[ring(t) for t in np.linspace(1.98,math.pi-.015,6)])
    return f.surfaces


def main():
    people=[]
    for older in (True,False):
        prefix="Female" if older else "Male"
        body=Source(SOURCE/("runtime/Universal_"+prefix+"_FullBody_1K.gltf"))
        clothes=Source(SOURCE/(prefix+"_Peasant.gltf"))
        skin=body.parts["Superhero_Female" if older else "SuperHero_Male"]
        people.append((older,body,clothes,SkinRay(skin,"head")))
    with tempfile.TemporaryDirectory(prefix="greyfen-bench-children-") as temp:
        path=Path(temp)
        (path/"project.godot").write_text("config_version=5\n")
        marks={}
        for frame in POSES:
            combined={};marks[frame]={}
            for older,body,clothes,ray in people:
                actor=Bargainer(body,clothes,older,frame)
                figure=Figure()
                final=complexion(figure,actor,body)
                fit_clothes(figure,actor,clothes)
                head_finish(figure,actor,ray,final)
                marks[frame].update(finish_geo(figure,actor))
                # Surface labels are unique per child, even for shared finishes.
                for material,data in figure.surfaces.items():
                    combined[("Crouching/" if older else "Kneeling/")+material] = (
                        data if frame=="Waiting" else {"p":data["p"],"n":data["n"]})
            (path/(frame+".json")).write_text(json.dumps(combined,separators=(",",":")))
        seat_clearance(path,marks)
        (path/"crumb.json").write_text(json.dumps(morsel(),separators=(",",":")))
        (path/"marks.json").write_text(json.dumps(marks,separators=(",",":")))
        textures(path)
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(path),
                        "--script",str(HERE/"bake_square.gd"),"--",str(OUT)],check=True)


if __name__=="__main__":
    main()
