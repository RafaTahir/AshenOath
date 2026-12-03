"""Sculpt twelve-year-old Oren on Greyfen's porch. Run with the Mint art Python.

The male village donor supplies continuous skin and eyelids. His body proportions,
face, cut shirt, short fringe, coat and pinch on the existing crow are authored
for this moment. No crow or cord is copied into the figure's mesh.
"""
from pathlib import Path
import json
import math
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / "outputs/AshenOathTheRoadBetweenCrowns"
sys.path.insert(0, str(ROOT/"art_source/narrative_props/prologue"))
from author_sella_gate import Source, Figure, Pose, SOURCE, SCALE, SIDE, UP, FRONT, turn, transfer, unit

V=np.asarray
TAU=math.tau
DIGITS=("thumb","index","middle","ring","pinky")
angles=np.linspace(0,TAU,65)
TARGET=V([-.145,1.047,.218])
CROW_ANCHOR=V([.0079,.089,.001])


def young(points):
    raw=np.asarray(points)
    p=np.atleast_2d(raw)
    x,y,z=p.T
    h=np.interp(y,[-.02,.0,.448,.949,1.072,1.311,1.455,1.53,1.60,1.65,1.70,1.81,1.86],
                  [-.016,0,.349,.736,.836,1.019,1.136,1.205,1.267,1.306,1.347,1.450,1.492])
    face=np.clip((y-1.505)/.072,0,1)*np.clip((.163-abs(x))/.038,0,1)
    front=np.clip((z-.018)/.058,0,1)
    cheek=np.exp(-((y-1.642)/.032)**2)
    chin=np.exp(-((y-1.599)/.023)**2)
    brow=np.exp(-((y-1.705)/.019)**2)
    cranium=np.clip((y-1.705)/.07,0,1)
    width=.755 + .007*np.clip((abs(x)-.41)/.23,0,1)
    width=width*(1-face)+(.897 +.041*cheek-.084*chin+.07*cranium)*face
    # A soft chin that gathers quickly under the mouth, a short upturned
    # bridge and a slightly lifted left brow. No adult jaw corners or stubble.
    bridge=np.exp(-(x/.018)**2-((y-1.666)/.030)**2)
    tip=np.exp(-(x/.018)**2-((y-1.648)/.012)**2)
    split=np.exp(-((x-.023)/.012)**2-((y-1.625)/.009)**2)
    width_x=x*width
    depth=(z+.022)*(.765*(1-face)+(.907+.075*cranium)*face)-.018
    depth+=face*front*(.004*cheek-.008*bridge+.003*tip-.004*chin-.003*brow)
    h+=face*front*(.0026*brow*np.exp(-((x-.029)/.032)**2)+.0022*split)
    # The small of the hand and the shorter terminal digits echo the basin
    # insert. Finger lengths shorten slightly more than the full forearm.
    hand=np.clip((abs(x)-.697)/.065,0,1)
    width_x-=np.sign(x)*hand*np.maximum(0.,abs(x)-.78)*.065
    h+=hand*(y-1.455)*(.805-.745)
    shaped=np.column_stack((width_x,h,depth))/SCALE
    return shaped if raw.ndim>1 else shaped[0]


class Bind:
    def __init__(self,source):
        self.parent=source.parent
        self.pivots={k:young(p) for k,p in source.pivots.items()}


class Porch(Pose):
    def __init__(self,base,pattern):
        self.base=Bind(base)
        self.p=self.base.pivots
        self.at={"pelvis":V([.0,.739,-.007])}
        self.r={"pelvis":turn(UP,-.065)@turn(FRONT,.019)}
        for bone,yaw,pitch,roll in (("spine_01",-.032,-.019,.012),("spine_02",.001,-.02,.012),
                                    ("spine_03",.044,-.043,.011),("neck_01",.040,-.13,-.018),
                                    ("Head",.059,-.235,-.028)):
            self.orient(bone,turn(UP,yaw)@turn(SIDE,pitch)@turn(FRONT,roll))
        feet=pattern.parts["Male_Peasant_Feet"]
        for side,sign in (("r",-1),("l",1)):
            target=np.array([sign*.080,.068,.045 if sign<0 else -.028])
            for count in range(3):
                for prefix in ("thigh","calf","foot"):
                    self.at.pop(prefix+"_"+side,None);self.r.pop(prefix+"_"+side,None)
                self.limb("thigh","calf","foot",side,target,[sign*.17,-.01,1])
                self.orient("foot_"+side,turn(UP,sign*.135))
                sole=self.skin(feet,young(feet["POSITION"]))[feet["POSITION"][:,0]*sign>0]
                if count<2:target[1]+=.00065-sole[:,1].min()
        self.limb("upperarm","lowerarm","hand","l",[.142,.763,-.005],[.56,-.22,-.64])
        free=transfer(SIDE,UP,[-.09,-.99,.10],[.97,-.13,.13])
        self.orient("hand_l",free)
        for f,bends in zip(DIGITS,[(.12,.13,.09),(.16,.22,.12),(.20,.29,.16),(.25,.36,.18),(.31,.40,.22)]):
            for i,bend in enumerate(bends,1):
                k=f"{f}_0{i}_l";self.orient(k,self.rotation(self.base.parent[k])@turn(FRONT,-bend))
        skin=base.parts["SuperHero_Male"]
        self.pads={}
        for f in DIGITS:
            key=f+"_03_r";axis=unit(self.p[f+"_04_leaf_r"]-self.p[key])
            amount=((skin["JOINTS_0"]==skin["skin"].index(key))*skin["WEIGHTS_0"]).sum(1)
            samples=young(skin["POSITION"][amount>.51])
            projection=(samples-self.p[key])@axis
            tip=samples[projection>=np.quantile(projection,.85)]
            self.pads[f]=tip.mean(0)
        palm=transfer(-SIDE,UP,[.31,.60,.737],[-.40,.75,-.018])
        centre=(self.pads["index"]+self.pads["thumb"])*.5
        goal=TARGET-SCALE*palm@(centre-self.p["hand_r"])
        self.limb("upperarm","lowerarm","hand","r",goal,[-.69,-.70,-.29])
        self.orient("hand_r",palm)
        for f,bends in zip(DIGITS,[(.13,.12,.045),(.19,.25,.13),(.40,.69,.36),(.47,.77,.43),(.54,.86,.46)]):
            for i,bend in enumerate(bends,1):
                k=f"{f}_0{i}_r";self.orient(k,self.rotation(self.base.parent[k])@turn(FRONT,bend))
        self.reach("index",TARGET+V([-.0011,.0004,-.0011]))
        self.reach("thumb",TARGET+V([.0014,-.0001,.0010]))

    def dressed(self,bone,p):
        return self.place(bone,young(p))


class SkinSurface:
    """Intersect input triangles, then keep the barycentrics on the final skin."""
    def __init__(self,part,final):
        self.raw=part["POSITION"]; self.final=final; self.uv=part["TEXCOORD_0"]
        tri=part["tri"]
        source=self.raw[tri]
        self.face=tri[np.all((abs(source[:,:,0])<.15)&(source[:,:,1]>1.50),axis=1)]
        self.a,self.b,self.c=self.raw[self.face].transpose(1,0,2)
        self.ab,self.ac=self.b-self.a,self.c-self.a

    def ray(self,origin,direction):
        direction=unit(direction)
        cross=np.cross(direction,self.ac);det=np.sum(self.ab*cross,axis=1)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1.e-10)
        offset=origin-self.a;q=np.cross(offset,self.ab)
        u=np.sum(offset*cross,axis=1)*inv;v=(q@direction)*inv
        distance=np.sum(self.ac*q,axis=1)*inv
        ok=(u>=-1.e-7)&(v>=-1.e-7)&(u+v<=1.0000001)&(abs(det)>1.e-10)&(distance>0.)
        if not ok.any(): raise ValueError("No face surface under authored contact "+str(origin))
        idx=np.argmin(np.where(ok,distance,np.inf))
        tri=self.face[idx];bary=np.array([1-u[idx]-v[idx],u[idx],v[idx]])
        pts=self.final[tri]
        n=unit(np.cross(pts[1]-pts[0],pts[2]-pts[0]))
        return bary@pts,n,bary@self.uv[tri]

    def chin(self,x,y):
        return self.ray(V([x,y,.22]),-FRONT)

def subjects(base,pose,surface):
    p,normal,_=surface.chin(.021,1.599)
    edge,edge_normal,_=surface.chin(.0319,1.604)
    eyes=base.parts["Eyes"]
    eyes_final=pose.skin(eyes,young(eyes["POSITION"]))
    return dict(chin_mark=p,chin_normal=normal,chin_edge=edge,chin_edge_normal=edge_normal,
                eyes=np.median(eyes_final,axis=0),forward=pose.rotation("Head")@FRONT,
                token_seat=TARGET-CROW_ANCHOR,cord_grip=TARGET)



def skin_and_nails(fig,base,pose,surface,final):
    part=base.parts["SuperHero_Male"];raw=part["POSITION"];tri=part["tri"]
    keep=(np.abs(raw[:,0])>.306) | ((np.abs(raw[:,0])<.163)&(raw[:,1]>1.491))
    tri=tri[np.all(keep[tri],axis=1)]
    fig.add("OrenSkin",final,tri,part["TEXCOORD_0"])
    used=np.unique(tri)
    x,y,z=raw[used].T
    front=np.clip((z-.013)/.05,0,1)
    lip=front*np.exp(-(x/.030)**4-((y-1.628)/.0095)**2)
    cheek=front*np.exp(-((abs(x)-.046)/.022)**2-((y-1.652)/.025)**2)
    pads=np.clip((abs(x)-.72)/.16,0,1)
    colors=np.column_stack((np.ones_like(x),1.-.16*lip-.036*cheek-.017*pads,
                            1.-.095*lip-.037*cheek+.020*pads))
    fig.surfaces["OrenSkin"]["color"]=colors.round(5).ravel().tolist()
    for source,finish in (("Eyes","WarmEyes"),("Eyebrows","Brows")):
        detail=base.parts[source]; points=detail["POSITION"].copy()
        if source=="Eyebrows":
            # Cut the brows finer through their lower edge.
            points[:,1]=1.708+(points[:,1]-1.708)*.72
        fig.add(finish,pose.skin(detail,young(points)),detail["tri"],detail["TEXCOORD_0"])
    def nail(side,digit):
        joint=f"{digit}_03_{side}"
        vector=unit(base.pivots[f"{digit}_04_leaf_{side}"]-base.pivots[joint])
        origin=base.pivots[joint]
        dorsal=np.array([0.,.59,.81]) if digit=="thumb" else np.array([0.,1.,.03])
        dorsal=unit(dorsal-vector*(dorsal@vector));across=unit(np.cross(vector,dorsal))
        weights=((part["JOINTS_0"]==part["skin"].index(joint))*part["WEIGHTS_0"]).sum(1)
        use=part["tri"][np.max(weights[part["tri"]],axis=1)>.33]
        samples=raw[weights>.44]
        max_along=np.max((samples-origin)@vector)
        xy=np.column_stack(((raw-origin)@vector,(raw-origin)@across))
        a,b,c=xy[use].transpose(1,0,2);ab=b-a;ac=c-a
        det=ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0];safe=np.where(abs(det)>1.e-11,det,1.)
        length={"thumb":.0132,"index":.0118,"middle":.0123,"ring":.0114,"pinky":.0090}[digit]
        width={"thumb":.0055,"index":.0046,"middle":.0047,"ring":.0043,"pinky":.0037}[digit]
        def bound(u,t,under):
            side_s=2*u-1
            width_at=width*(.72+.28*max(0.,math.sin(math.pi*(.08+.86*t)))**.7)
            s=max_along-.0019-length*(1-t)+.00175*(1-t)*side_s**2-.0015*t*side_s**2
            if under:s+=.00021
            d=V([s,side_s*width_at])-a
            v=(d[:,0]*ac[:,1]-d[:,1]*ac[:,0])/safe
            w=(ab[:,0]*d[:,1]-ab[:,1]*d[:,0])/safe
            bary=np.column_stack((1-v-w,v,w))
            allowed=(bary.min(1)>=-.0001)&(abs(det)>1.e-11)
            if not allowed.any():
                scores=np.maximum(0.,-bary).sum(1);scores[abs(det)<1.e-11]=np.inf
                selected=int(scores.argmin());bt=np.clip(bary[selected],0,1);bt/=bt.sum()
            else:
                height=np.sum((raw[use]@dorsal)*bary,axis=1)
                selected=int(np.argmax(np.where(allowed,height,-np.inf)));bt=bary[selected]
            face=final[use[selected]];n=unit(np.cross(face[1]-face[0],face[2]-face[0]))
            return bt@face + n*(.00014 if under else .00022+.00016*math.sin(math.pi*t)*(1.-side_s**2))
        fig.rings("Nails",[[bound(u,t,False) for u in np.linspace(0,1,13)] for t in np.linspace(0,1,12)])
        if side=="r" and digit=="thumb":
            fig.rings("BlackUnderThumbnail",[[bound(.10+.76*u,.976+.010*math.sin(u*5)+t*(.032+.039*math.sin(math.pi*u)),True)
                for u in np.linspace(0,1,20)] for t in (0.,.45,1.)])
    for side in ("l","r"):
        for digit in DIGITS:nail(side,digit)
    # Fit an irregular, very shallow wipe of fat to the real lower chin.
    # Its own UV feather and material let Sella's thumb wipe it away.
    rows=[]; uvs=[]
    for r in np.linspace(.001,1.,9):
        for a in np.linspace(0,TAU,39):
            k=1.+.10*math.sin(3*a+.4)+.05*math.sin(5*a)
            dx=r*k*math.cos(a);dy=r*k*math.sin(a)
            p,n,_=surface.chin(.021+.0051*dx,1.599+.0036*dy+.0006*dx)
            rows.append(p+n*(.00013+.000045*(1-r)))
            uvs.append([.5+.495*r*math.cos(a),.5+.495*r*math.sin(a)])
    faces=[]
    for y in range(8):
        for x in range(38):
            k=y*39+x;faces.extend(((k,k+39,k+40),(k,k+40,k+1)))
    fig.add("ChinGrease",rows,faces,uvs)


def hair(fig,pose,s):
    # Short irregular locks break a round crown. Roots follow Oren's own
    # reshaped cranium and the fringe has two different lengths at the eyes.
    pool={}
    origin=V([0.,1.713,-.020])
    def skull(a,t):
        key=(round(float(a),5),round(float(t),5))
        if key in pool:return pool[key]
        front=max(0.,math.cos(a));back=max(0.,-math.cos(a))
        length=1.59-.39*front+.58*back+.14*math.sin(a+.30)*front
        phi=.018+t*(length-.018)
        direction=unit(V([math.sin(phi)*math.sin(a),math.cos(phi),math.sin(phi)*math.cos(a)]))
        # Cast inward from outside to retain the actual authored hairline.
        try:seat,n,_=s.ray(origin+direction*.27,-direction)
        except ValueError:
            depth=1./np.linalg.norm(direction/V([.091,.095,.105]))
            seat=pose.dressed("Head",origin+direction*depth); n=pose.rotation("Head")@direction
        p=seat+n*(.0049+.0028*back+.0026*math.sin(7*a-2*t)**2+.004*(1-t))
        pool[key]=p
        return p
    fig.rings("ChestnutHair",[[skull(a,t) for a in np.linspace(-math.pi,math.pi,65)] for t in np.linspace(1,0,18)],4)
    for j in range(37):
        a=-math.pi+TAU*(j+.42)/37.
        fall=.010+.026*max(0.,math.cos(a))*(.48+.52*math.sin(2.4*a+.5)**2)+.013*abs(math.sin(a))
        t_values=np.linspace(.12,1.,13)
        path=[skull(a+.19*math.sin(math.pi*t+.34)*math.cos(a-.22),t) for t in t_values]
        axis=pose.rotation("Head")@V([.19*math.cos(a),-1.,-.11+.22*math.cos(a)])
        tail=path[-1].copy()
        for t in (.25,.54,.79,1.):
            path.append(tail+axis*fall*t+pose.rotation("Head")@SIDE*.0045*math.sin(math.pi*t)*math.cos(a))
        wid=[.0005+.0037*max(0.,math.sin(math.pi*(i+.40)/len(path)))**.72 for i in range(len(path))]
        wid[-1]=.00028
        fig.cord("CopperHair" if j%6 in (2,3) else "ChestnutHair",path,wid,.62,6)


class Tailor:
    def __init__(self,fig,base,pose):
        self.fig=fig;self.pose=pose;self.base=base
        self.raw=base.parts["SuperHero_Male"]["POSITION"]
        self.tris=base.parts["SuperHero_Male"]["tri"]
        self.cache={}

    def sleeve(self,side,s,a,extra=0.):
        sign=1 if side=="l" else -1
        x=(.272+.402*s)*sign
        key=(side,round(s,8))
        if key not in self.cache:
            tri=self.raw[self.tris]
            cut=tri[(tri[:,:,0].min(1)<=x)&(tri[:,:,0].max(1)>=x)]
            segments=[]
            for face in cut:
                hits=[]
                for p,q in zip(face,np.roll(face,-1,axis=0)):
                    if (p[0]<x)!=(q[0]<x):
                        hits.append(p+(q-p)*((x-p[0])/(q[0]-p[0])))
                if len(hits)==2:segments.append([hits[0][1:],hits[1][1:]])
            seg=np.array(segments)
            mid=(np.min(seg,axis=(0,1))+np.max(seg,axis=(0,1)))*.5
            self.cache[key]=(seg[:,0]-mid, seg[:,1]-seg[:,0],mid)
        starts,ab,mid=self.cache[key]
        ray=np.array([math.cos(a),math.sin(a)])
        det=ab[:,0]*ray[1]-ab[:,1]*ray[0]
        v=(starts[:,1]*ray[0]-starts[:,0]*ray[1])/np.where(abs(det)>1.e-9,det,1.)
        distance=(starts+v[:,None]*ab)@ray
        r=np.where((abs(det)>1.e-9)&(v>=0)&(v<=1),distance,-1.).max()
        if r<=0:r=.042
        fold=.0085+.0027*math.cos(7*a+3.8*s)+.0018*math.cos(4*a-6*s)
        p=V([x,*(mid+(r+fold+extra)*ray)])
        t=(abs(x)-.395)/.135;t=np.clip(t,0,1);t=t*t*(3.-2.*t)
        return (1-t)*self.pose.dressed("upperarm_"+side,p)+t*self.pose.dressed("lowerarm_"+side,p)

    def both(self):
        for side in ("r","l"):
            # Placket and cuff are cut on the elbow side of the wrist. At the
            # worn elbow remove actual fabric and bind the exposed skin edges.
            m=32;n=48
            elbow=(.463-.272)/.402
            centre=-1.72 if side=="r" else -1.36
            hole_width=.091 if side=="r" else .069
            hole_angle=.62 if side=="r" else .47
            verts=[];uv=[];tri=[]
            def missing(s,a):
                da=math.atan2(math.sin(a-centre),math.cos(a-centre))
                return ((s-elbow)/hole_width)**2+(da/hole_angle)**2 < 1.+.09*math.sin(6*da+8*s)
            for i in range(m+1):
                s=i/m
                for j in range(n+1):
                    a=TAU*j/n
                    verts.append(self.sleeve(side,s,a));uv.append([j/n*3,s*4])
            borders={}
            for i in range(m):
                for j in range(n):
                    if missing((i+.5)/m,TAU*(j+.5)/n):continue
                    k=i*(n+1)+j
                    tri.extend([(k,k+1,k+n+2),(k,k+n+2,k+n+1)])
                    for dy,dx,e1,e2 in ((-1,0,k,k+1),(1,0,k+n+1,k+n+2),(0,-1,k,k+n+1),(0,1,k+1,k+n+2)):
                        ii=i+dy;jj=(j+dx)%n
                        if 0<=ii<m and missing((ii+.5)/m,TAU*(jj+.5)/n):borders[(e1,e2)]=None
            self.fig.add("GoodShirt",verts,tri if side=="l" else np.asarray(tri)[:,::-1],uv)
            for j,(i,k) in enumerate(borders):
                p,q=verts[i],verts[k];mid=.5*(p+q)
                self.fig.cord("WornLinen",[p,mid,q],[.00048,.00066,.00046],.69,5)
                if j%3==0:
                    d=unit(q-p)
                    self.fig.cord("WornLinen",[p,p+d*.0018+V([.0002,-.0017,.0001]),p+d*.003+V([.0003,-.004,0.])],
                                  [.00051,.00042,.00020],.78,4)
            cuff_angles=np.linspace(0,TAU,47)
            profiles=[(.868,.0014),(.871,.0041),(.880,.0051),(.936,.0045),(.962,.006),(.971,.0047),(.978,.0011)]
            self.fig.rings("TurnedCuffs",[[self.sleeve(side,s+.005*math.cos(a+.5),a,lift) for a in cuff_angles]
                                          for s,lift in (profiles if side=="l" else profiles[::-1])],3)
            for j in range(26):
                a=TAU*j/26
                path=[self.sleeve(side,.883+.003*math.sin(aa),aa,.0053) for aa in np.linspace(a,a+.099,4)]
                self.fig.cord("CuffThread",path,[.00031,.00045,.00045,.00022],.70,4)



def coat(fig,pose):
    # Outside the shrine he still has his damp coat. It lies across both
    # shoulders, unfastened, and the empty sleeves fall behind the shirt.
    # The later mending, red repair stitches and replacement button are absent.
    sections=[(.637,.165,.114,-.024),(.650,.166,.116,-.024),(.705,.162,.118,-.024),
              (.783,.154,.116,-.021),(.895,.146,.113,-.021),(1.012,.151,.114,-.014),
              (1.092,.169,.120,-.020),(1.124,.180,.108,-.025),(1.147,.174,.097,-.030),
              (1.166,.131,.082,-.032),(1.180,.081,.067,-.035)]
    def shell(row,u):
        y,rx,rz,cz=row
        gap=.58+.13*math.sin(4.1*y)-.04*math.cos(1.3*y)
        a=gap+u*(TAU-2*gap)
        t=np.clip((1.17-y)/.53,0,1)
        fold=(.0020+.0045*t)*math.sin(8*a+1.4*t)+.0021*math.sin(5*a-2*t)
        # The edges lie open enough for the raised forearm. The left lapel
        # slides back a little further, exposing the turned shirt sleeve.
        front=max(0.,math.cos(a))
        return V([(rx+fold)*math.sin(a)-.005*t,
                  y+.008*math.sin(2*a+.2)*t-.013*front*t,
                  cz+(rz+fold)*math.cos(a)-.012*t*t])
    us=np.linspace(0,1,63)
    fig.rings("DampWool",[[shell(row,u) for u in us] for row in sections],5)
    for u in (.0,1.0):
        edge=[shell(row,u)+V([0,0,.001]) for row in sections]
        fig.cord("CoatFacing",edge,[.0036]*len(edge),.66,7)
    # The collar turns over the shoulders at the nape; leave his throat free.
    top=sections[-1];collar=[]
    for offset in (0.,.013,.025,.029):
        pts=[]
        for u in us:
            p=shell(top,u);out=unit(V([p[0],0,p[2]-top[3]]))
            pts.append(p+out*(.003+offset*.82)+V([0,.004-offset*.43,0]))
        collar.append(pts)
    fig.rings("CoatFacing",collar,4)
    for sign in (-1,1):
        shoulder=pose.origin("upperarm_"+("r" if sign<0 else "l"))
        # Soft flattened sleeves hung empty below the shoulder, separate
        # from his real arms. Both openings retain a dark, hollow lining.
        rows=[]
        coords=[(.0,.044,.028),(.052,.048,.029),(.105,.044,.024),(.188,.037,.019),
                (.262,.031,.016),(.339,.029,.014),(.354,.029,.014)]
        for d,rx,rz in coords:
            t=d/.354
            c=shoulder+V([sign*(.004+.014*math.sin(math.pi*t)),-d+.002,-.016-.052*t+.009*math.sin(4*t)])
            row=[]
            for a in np.linspace(0,TAU,39):
                cr=.0027*math.cos(5*a+3*t)*math.sin(math.pi*.88*t)
                row.append(c+V([(rx+cr)*math.cos(a),.0045*math.sin(a+1.3*t),(rz+.64*cr)*math.sin(a)]))
            rows.append(row)
        fig.rings("DampWool",rows,3)
        end=np.array(rows[-1]);c=end.mean(0)
        fig.rings("CoatFacing",[end,(end-c)*.87+c+V([0,-.0012,0]),(end-c)*.84+c+V([0,.023,0])],2)
    # Three plain old horn fasteners are part of the familiar bench coat.
    for i in (3,4,5):
        u=.017
        center=shell(sections[i],u)+V([.001,0,.0022])
        rim=[]
        for depth,r in [(.0,.0053),(.0016,.0064),(.0028,.0049),(.0034,.00035)]:
            rim.append([center+V([.84*r*math.cos(a),r*math.sin(a),depth-.36*r*math.cos(a)]) for a in np.linspace(0,TAU,13)])
        fig.rings("HornButtons",rim)


def clothing(fig,base,pose,pattern):
    for key,material in (("Body","GoodShirt"),("Legs","Breeches"),("Feet","Boots")):
        part=pattern.parts["Male_Peasant_"+key]
        p=part["POSITION"].copy();tri=part["tri"]
        if key=="Body":
            # The old cut now finishes a little above his hips. Let the shirt
            # balloon above the waistband instead of lengthening the pattern.
            low=np.clip((1.075-p[:,1])/.15,0,1)
            p[:,1]+=.058*low*low
            p[:,0]*=1.+.024*np.sin(low*math.pi)
        fig.add(material,pose.skin(part,young(p)),tri,part["TEXCOORD_0"])
    # Narrow neck band with a hand-sewn split and a loose upper loop.
    for sign in (-1,1):
        rows=[]
        for t in np.linspace(0,1,10):
            row=[]
            for w in np.linspace(0,1,4):
                p=[sign*(.010+.018*t+.0105*w),1.528-.095*t,.044+.066*t+.0010*w]
                row.append(pose.dressed("spine_03",p))
            rows.append(row)
        fig.rings("TurnedCuffs",rows if sign<0 else rows[::-1])
    Tailor(fig,base,pose).both()
    coat(fig,pose)


def images(folder):
    from PIL import ImageFilter
    # Plain colour from the existing hand, with the neutral model’s native lip,
    # eyelid and ear shading compressed into a younger, gentler value range.
    source=Image.open(SOURCE/"T_Superhero_Male_Dark_1K.png").convert("RGB")
    source.thumbnail((680,680),Image.Resampling.LANCZOS)
    lum=np.asarray(source.convert("L"),float)/255.
    blur=np.asarray(source.convert("L").filter(ImageFilter.GaussianBlur(3.3)),float)/255.
    low,high=np.quantile(lum,[.12,.91])
    shade=np.clip(.84+.17*(blur-low)/max(high-low,.10)+(lum-blur)*.26,.73,1.07)
    rgb=shade[:,:,None]*np.array([201.,151.,122.])
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(folder/"skin.png")
    source=Image.open(SOURCE/"T_Eye_Brown.png").convert("RGB")
    source.thumbnail((192,192),Image.Resampling.LANCZOS);source.save(folder/"eyes.png")
    original=Image.open(SOURCE/"T_Peasant_BaseColor_1K.png").convert("L").resize((384,384),Image.Resampling.LANCZOS)
    cloth=np.asarray(original,float)
    low,high=np.quantile(cloth,[.12,.95])
    Image.fromarray(np.uint8(np.clip(175+(cloth-low)*72/max(1,high-low),142,252))).save(folder/"pattern.png")
    y,x=np.mgrid[:128,:128];rng=np.random.default_rng(20825)
    yarn=np.where((x//4+y//4)%2,6*np.cos(TAU*x/4)+2*np.cos(TAU*y/4),2*np.cos(TAU*x/4)+6*np.cos(TAU*y/4))
    Image.fromarray(np.uint8(np.clip(235+yarn+rng.normal(0,1.6,x.shape),0,255))).save(folder/"flax.png")
    wool=231+4*np.cos(TAU*(x+2*y)/11)+4*np.sin(TAU*(x-y)/17)+rng.normal(0,4,x.shape)
    Image.fromarray(np.uint8(np.clip(wool,0,255))).save(folder/"wool.png")
    y,x=np.mgrid[:64,:64];dx=(x+0.5-32)/31.;dy=(y+.5-32)/31.
    rr=np.sqrt(dx*dx+dy*dy);aa=np.arctan2(dy,dx)
    feather=np.clip((1.-rr+.045*np.sin(3*aa+.7)*rr)/.45,0,1)
    gloss=np.zeros((64,64,4),dtype=np.uint8)
    gloss[:,:,:3]=[207,153,112]
    gloss[:,:,3]=np.uint8(85*feather*feather*(3.-2.*feather))
    Image.fromarray(gloss).save(folder/"pastry.png")


def finish_portraits():
    subprocess.run(["godot", "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
                    "--script", "res://tools/share_character_portrait_maps.gd", "--", "oren"], check=True)


def main():
    base=Source(SOURCE/"runtime/Universal_Male_FullBody_1K.gltf")
    pattern=Source(SOURCE/"Male_Peasant.gltf")
    pose=Porch(base,pattern);part=base.parts["SuperHero_Male"]
    final=pose.skin(part,young(part["POSITION"]))
    surface=SkinSurface(part,final)
    marks=subjects(base,pose,surface)
    fig=Figure()
    skin_and_nails(fig,base,pose,surface,final)
    hair(fig,pose,surface)
    clothing(fig,base,pose,pattern)
    payload={"parts":fig.surfaces,"marks":{k:v.round(7).tolist() for k,v in marks.items()}}
    with tempfile.TemporaryDirectory(prefix="oren-shrine-porch-") as temp:
        folder=Path(temp)
        (folder/"project.godot").write_text("config_version=5\n")
        (folder/"porch.json").write_text(json.dumps(payload,separators=(",",":")))
        images(folder)
        destination=GAME/"assets/narrative_props/prologue/oren_at_the_porch.res"
        subprocess.run(["godot","--headless","--audio-driver","Dummy","--path",str(folder),"--script",
                        str(HERE/"bake_porch.gd"),"--",str(destination)],check=True)
    finish_portraits()


if __name__=="__main__":
    main()
