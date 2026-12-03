"""The little renegade in Greyfen square. Original geometry, in metres.

Run in the Mint art Python environment. The cooker needs Godot on PATH.
Every vertex belongs to the same bird in every pose. Axes: +Z toward the
children, origin midway between the feet. No texture or external donor.
"""
from pathlib import Path
import json
import math
import shutil
import subprocess
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns/assets/narrative_props/greyfen/greyfen_square_hen.res"
TAU = math.tau
V = np.asarray
POSES = ["Judge", "Reach", "Peck", "Snub", "LeftStep", "RightStep", "LeftLifts", "RightLifts", "BalanceAtTheTurn", "Swallow"]
EYE = V([.0357,.3012,.1368])
BILL = V([0,.280,.195])
GAPE = V([0,.286,.144])
GRIP = V([0,.2808,.189])
MOUTH = V([0,.285,.163])
SKULL = V([0,.294,.122])
BELLY = V([0,.167,-.008])
BLACK = (37,33,28)
CINNAMON = (137,76,43)
FLAX = (195,158,107)


def blend(a, b, t):
    return V(a)*(1-t) + V(b)*t


def unit(a):
    a = V(a)
    return a / max(1.e-12,np.linalg.norm(a))


def profile(rows, u):
    return V([np.interp(u,rows[:,0],rows[:,i]) for i in range(1,rows.shape[1])])


def soft(t):
    t = np.clip(t,0,1)
    return t*t*(3-2*t)


def rotation(y=0,x=0,z=0):
    sy,cy,sx,cx,sz,cz = math.sin(y),math.cos(y),math.sin(x),math.cos(x),math.sin(z),math.cos(z)
    return V([[cy,0,sy],[0,1,0],[-sy,0,cy]]) @ V([[1,0,0],[0,cx,-sx],[0,sx,cx]]) @ V([[cz,-sz,0],[sz,cz,0],[0,0,1]])


class Surface:
    def __init__(self,name,roughness):
        self.name,self.roughness=name,roughness
        self.p=[]; self.c=[]; self.kind=[]; self.tris=[]

    def vertex(self, position,color,kind):
        n=len(self.p)
        self.p.append(position)
        self.c.append(np.clip(np.round(color),0,255))
        self.kind.append(kind)
        return n

    def grid(self,rows,color,kind,normal,loop=False):
        # Faces ordered as true outward normals in authoring space. The final
        # stream reverses winding to Godot's clockwise front-face convention.
        ids=[]
        for r,row in enumerate(rows):
            ids.append([self.vertex(pos,color(r,j,pos) if callable(color) else color,
                                     kind(r,j,pos) if callable(kind) else kind) for j,pos in enumerate(row)])
        span=len(rows[0]); end=span if loop else span-1
        for i in range(len(rows)-1):
            for j in range(end):
                k=(j+1)%span
                a,b,c,d=ids[i][j],ids[i][k],ids[i+1][j],ids[i+1][k]
                expect=normal(i,j,V(rows[i][j])) if callable(normal) else normal
                forward=np.dot(np.cross(V(self.p[b])-self.p[a],V(self.p[c])-self.p[a]),expect)>0
                if forward: self.tris.extend([(a,b,c),(b,d,c)])
                else: self.tris.extend([(a,c,b),(b,c,d)])


plumes=Surface("Russet contour feathers, oatmeal edges and dark flight feathers",.91)
skin=Surface("Ochre scales, weathered horn and raspberry comb",.75)
eyes=Surface("Brown amber irises and dark round pupils",.26)


def ellipsoid(s,center,radii,color,kind,rings=11,around=20,frame=None):
    c=V(center); radii=V(radii); f=np.eye(3) if frame is None else frame
    rows=[]
    for theta in np.linspace(.001,math.pi-.001,rings+1):
        rows.append([c+f@(radii*V([math.sin(theta)*math.cos(a),math.cos(theta),math.sin(theta)*math.sin(a)]))
                     for a in np.arange(around)*TAU/around])
    s.grid(rows,color,kind,lambda i,j,p:f@((f.T@(p-c))/(radii**2)),True)


def tube(s,line,radii,color,kind,n=9,squash=1.):
    line=V(line); rows=[]
    for i,p in enumerate(line):
        axis=unit(line[min(i+1,len(line)-1)]-line[max(i-1,0)])
        ref=V([1.,0,0]) if abs(axis[0])<.86 else V([0,0,1.])
        side=unit(ref-axis*np.dot(axis,ref)); high=unit(np.cross(axis,side))
        rows.append([p+radii[i]*(math.cos(a)*side+math.sin(a)*squash*high) for a in np.arange(n)*TAU/n])
    s.grid(rows,color,kind,lambda i,j,p:p-line[i],True)


BODY=V([[-.154,.199,.003,.007],[-.135,.189,.045,.042],[-.100,.176,.073,.066],
        [-.056,.171,.091,.078],[-.01,.173,.098,.085],[.029,.181,.097,.091],
        [.058,.190,.089,.089],[.085,.200,.071,.076],[.107,.205,.049,.055],[.124,.207,.013,.025],[.125,.207,.001,.003]])
NECK=V([[.171,.059,.044,.045],[.185,.066,.067,.064],[.207,.074,.072,.068],[.225,.085,.062,.057],
        [.248,.097,.049,.045],[.267,.105,.041,.039],[.288,.116,.037,.039],[.309,.121,.032,.029],[.319,.122,.012,.016]])
WING=V([[-.160,.043,.153,.002,.003],[-.144,.056,.151,.008,.010],[-.120,.069,.153,.014,.021],
        [-.091,.078,.161,.020,.031],[-.052,.087,.174,.024,.040],[-.013,.091,.185,.025,.043],
        [.018,.087,.194,.023,.041],[.043,.079,.197,.017,.032],[.059,.068,.197,.006,.014],[.063,.063,.197,.001,.002]])


def torso(z,a,lift=0.):
    y,w,h=profile(BODY,z)
    norm=unit([math.sin(a)/max(w,.001),math.cos(a)/max(h,.001),0])
    return V([w*math.sin(a),y+h*math.cos(a),z])+norm*lift


def neck(y,a,lift=0.):
    z,w,h=profile(NECK,y)
    return V([(w+lift)*math.sin(a),y,z+(h+lift)*math.cos(a)])


def wing(z,v,side,lift=0.):
    x,y,w,h=profile(WING,z)
    a=math.asin(min(.998,max(-.998,v)))
    return V([side*(x+(w+lift)*math.cos(a)),y+(h+lift)*math.sin(a),z])


def vane(s,point,norm,kind,seed,base,edge,dark,rows=10,barred=False):
    # Narrow, vaulted vanes with an off-centre shaft. The shoulder end is
    # rounded, the outer vane is slightly shorter and a few tips are split.
    distance=np.linspace(.008,.998,max(6,rows-2))
    cross=[-1.,-.36,-.055,.018,.14,.51,1.]
    verts=[]
    for t in distance:
        width=max(.014,(math.sin(t*math.pi)**.57)*(1.06-.33*t))
        line=[]
        for h in cross:
            v=h*width*(1+.11*h)
            along=t+(.025*math.sin(seed+6*t)*abs(h)**2)*t*(1-t)
            if seed%4==0 and t>.91 and h>.75: along-=.042
            line.append(point(along,v,.0012*(1-h*h)*width))
        verts.append(line)
    def color(i,j,p):
        t=distance[i]; h=cross[j]
        tip=soft((t-.65)/.35)
        target=blend(base,edge,.13+.52*tip+.22*abs(h))
        shaft=math.exp(-((h-.018)/.046)**2)
        if barred:
            wave=.5+.5*math.cos(12.*t-2.8*abs(h)+seed*.63)
            target=blend(target,dark,soft((wave-.34)/.6)*(.26+.16*tip))
        else: target=blend(target,dark,(1-abs(h))*.22)
        # Fine shift of the two vanes catches the side light unlike a
        # uniformly painted triangle. Fraying at selected tips stays very quiet.
        shade=(1.+(.055 if h>0 else -.025)+.052*math.sin(seed*.8)+.020*math.cos(t*18-abs(h)*7))
        return blend(target*shade,blend(edge,dark,.38),shaft*.72)
    s.grid(verts,color,kind,norm)


def body_and_wings():
    around=32
    aa=np.arange(around)*TAU/around
    zz=np.unique(np.r_[BODY[:,0],np.linspace(-.154,.125,22)])
    def base_tint(i,j,p):
        q=(math.cos(aa[j])+1)*.5
        fleck=.07*math.sin(i*.81+j*1.53)+.045*math.cos(i*.37+j*.61)
        return blend((160,113,76),(117,62,38),q+fleck)
    plumes.grid([[torso(z,a) for a in aa] for z in zz],base_tint,"body",
                lambda i,j,p:V([p[0],p[1]-profile(BODY,p[2])[0],0]),True)
    yy=np.unique(np.r_[NECK[:,0],np.linspace(.171,.319,14)])
    def collar(i,j,p):
        f=(p[1]-.171)/.148
        return blend((124,74,44),(188,136,81),f+.055*math.cos(aa[j]*8))
    plumes.grid([[neck(y,a) for a in aa] for y in yy],collar,"neck",
                lambda i,j,p:V([p[0],0,p[2]-profile(NECK,p[1])[0]]),True)
    # Black-centred neck hackles with wheat edges across the crop.
    for row,(top,length,number) in enumerate([(.233,.049,18),(.255,.048,16),(.276,.048,15),(.289,.040,13)]):
        for j in range(number):
            a=TAU*(j+.47*(row%2))/number
            def spot(t,v,raised,a=a,row=row):
                y=top-length*t+.0015*math.sin(2*a+row)
                twist=a+ .070*math.sin(a)*t + .16*v*(1.15-.08*row)
                return neck(y,twist,.00065+.0010*t+raised)
            color=blend((151,94,51),(179,129,73),(.5+.5*math.cos(a))*.69)
            vane(plumes,spot,lambda i,j,p:V([p[0],0,p[2]-profile(NECK,p[1])[0]]),
                 "neck",j+row*27,color,blend(FLAX,(218,177,103),.25),(67,48,36),8)
    # Contour and scapular feathers lying along the actual rounded saddle.
    for row,(front,back) in enumerate([(-.055,-.137),(-.013,-.094),(.036,-.048),(.071,-.007)]):
        for j in range(12):
            a=(j-5.5)*.253+(.08 if row%2 else 0)
            def back_feather(t,v,raised,a=a):
                return torso(front+(back-front)*t,a+.153*v+.09*math.sin(a)*t,.0010+.0005*t+raised)
            vane(plumes,back_feather,lambda i,j,p:V([p[0],p[1]-profile(BODY,p[2])[0],0]),
                 "body",42+row*12+j,(137,74,40),(180,124,77),(77,51,38),7)
    for side in [-1,1]:
        ell=17; arc=np.arange(ell)*TAU/ell
        zz=np.unique(np.r_[WING[:,0],np.linspace(-.160,.063,14)])
        def circumference(z,a):
            x,y,w,h=profile(WING,z)
            return V([side*(x+w*math.cos(a)),y+h*math.sin(a),z])
        def wing_normal(i,j,p):
            x,y,_,_=profile(WING,p[2])
            return V([p[0]-side*x,p[1]-y,0])
        wing_side = "Left" if side < 0 else "Right"
        plumes.grid([[circumference(z,a) for a in arc] for z in zz],(103,65,48),"wing"+wing_side,wing_normal,True)
        # Primaries, secondaries, greater and lesser coverts overlap like
        # shingles. No repeating stripe wraps through from one wing to the other.
        for row,(front,back,number) in enumerate([(-.063,-.155,7),(-.016,-.113,8),(.017,-.079,8),(.044,-.042,7),(.055,-.013,6)]):
            for j in range(number):
                f=(j+.55)/number
                v0=-.96+1.86*f
                tip=max(-.965,min(.955,v0-.12))
                z1=back+.018*f+.004*math.sin(j*.9+side)
                def cover(t,v,raised,v0=v0,tip=tip,z1=z1):
                    z=front+(z1-front)*t
                    vv=(1-t)*v0+t*tip+.15*v
                    return wing(z,vv,side,.0008+.00042*row+.0012*t+raised)
                light=(j+row)%4==0
                color=blend((64,50,42),(152,85,45),min(1,.21*row+.08*f))
                edging=blend((145,112,83),FLAX,.15*row+.11*light)
                vane(plumes,cover,wing_normal,"wing"+wing_side,110+row*10+j+side,color,edging,(48,45,42),8,True)


def tail():
    # Hen tail: short fan of broad rectrices and chestnut saddle coverts,
    # with a modest uneven outer margin rather than a cock's sickles.
    for row,number in enumerate([11,9]):
        for j in range(number):
            k=(j-(number-1)/2)/((number-1)/2)
            start=V([.033*k,.194+.011*(1-k*k),-.096+.004*k*k])
            end=V([.070*k + .003*math.sin(j), .284-.058*abs(k)+.004*k, -.224+.037*abs(k)])
            if row:
                start+=V([.002*k,.008,.014])
                end=blend(start,end,.72)+V([.002*k,.007,0])
            side=unit([1,-.57*k,.41*k])
            out=unit([.27*k,.57,.82]); breadth=.019+.005*(1-abs(k))
            def tail_vane(t,v,r):
                p=blend(start,end,t)+V([.004*k*math.sin(t*math.pi),.011*math.sin(t*math.pi),.004*math.sin(t*math.pi)])
                return p+side*breadth*v+out*(r+.0031*(1-v*v)*math.sin(t*math.pi))
            vane(plumes,tail_vane,out,"tail",j+row*32,
                 (68,61,50) if not row else (124,75,45),(109,94,73) if not row else (182,116,67),
                 (42,45,40),11,True)


def head():
    def crown(i,j,p):
        top=soft((p[1]-.282)/.055)
        return blend((168,110,68),(154,90,45),top+.08*math.sin(j*2.+i*.80))
    ellipsoid(plumes,SKULL,[.039,.041,.046],crown,"head",13,24)
    for sign in [-1,1]:
        # A low, uneven ear patch and the red skin around the eye sit in
        # the cheek itself; the eye remains lateral and slightly forward.
        ellipsoid(skin,[sign*.0328,.294,.128],[.0064,.024,.026],(154,72,53),"head",7,13)
        ellipsoid(skin,[sign*.0349,.286,.115],[.0048,.013,.0088],(186,145,111),"head",6,12)
        ellipsoid(skin,[sign*.0354,.3002,.1357],[.0057,.0078,.0094],(149,81,57),"head",7,13)
        eye=V([sign*EYE[0],EYE[1],EYE[2]])
        ellipsoid(eyes,eye,[.0065,.0057,.0064],(40,32,25),"head",6,13)
        ellipsoid(eyes,eye+V([sign*.00455,.0001,.0011]),[.0025,.0047,.0049],(184,120,49),"head",6,13)
        ellipsoid(eyes,eye+V([sign*.0065,.0001,.0011]),[.00135,.00285,.00285],(25,24,22),"head",5,12)
        upper=[eye+V([sign*.004,.0044*math.sin(a),.00645*math.cos(a)]) for a in np.linspace(.02,math.pi-.05,11)]
        tube(skin,upper,np.linspace(.00042,.0010,len(upper)),(108,58,41),"lid",6)
        # Small hanging wattles begin on either side below the mandible.
        rr=[]
        for y,z,w,h in [(.255,.145,.0008,.001),(.257,.145,.0026,.0038),(.263,.146,.0041,.0070),
                        (.270,.148,.0048,.0087),(.279,.149,.0039,.0092),(.284,.153,.0015,.0050)]:
            rr.append([V([sign*.0098+w*math.cos(a),y,z+h*math.sin(a)]) for a in np.arange(12)*TAU/12])
        skin.grid(rr,lambda i,j,p:blend((133,62,55),(167,75,63),i/6),"wattle",
                  lambda i,j,p:V([p[0]-sign*.0098,0,p[2]-.147]),True)
    # Tapered, scalloped single comb. Thick at the rooted base and at
    # the fleshy roots of each point; uneven lobes, all one piece of skin.
    points=[(.087,.313,.004),(.090,.325,.004),(.094,.335,.005),(.101,.328,.0045),
            (.104,.334,.005),(.110,.344,.0045),(.115,.331,.005),(.122,.346,.005),
            (.127,.349,.0038),(.131,.333,.0045),(.139,.345,.0037),(.145,.332,.0041),
            (.151,.339,.0032),(.155,.331,.0028),(.158,.322,.0015),(.1588,.317,.0006)]
    comb=[]
    for z,top,w in points:
        low=.317+.004*math.sin((z-.087)/.071*math.pi)
        if low>top-.001: low=top-.001
        ring=[]
        for a in np.arange(12)*TAU/12:
            h=(.5+.5*math.sin(a))
            x=w*math.cos(a)*(1.2-.62*h)+.0025*h*math.sin(z*93)
            ring.append(V([x,low+(top-low)*h,z]))
        comb.append(ring)
    skin.grid(comb,lambda i,j,p:blend((147,62,52),(186,85,71),soft((p[1]-.314)/.035)),"head",
              lambda i,j,p:V([p[0],p[1]-(points[i][1]+.316)/2,0]),True)
    for upper in [True,False]:
        zsections=[(.148,.0135,.0086),(.158,.0142,.0094),(.171,.0103,.0070),(.182,.0069,.0042),
                   (.190,.0038,.0021),(.194 if upper else .191,.00065,.0008)]
        rr=[]
        for z,w,h in zsections:
            t=(z-.148)/.047; mid=.291-.011*t
            ring=[]
            for a in np.arange(14)*TAU/14:
                up=math.sin(a)
                if upper:
                    y=mid+.00075+h*(max(up,0.)+.065*min(up,0.))
                else:
                    y=mid-.00035+h*(min(up,0.)*.67+max(up,0.)*.045)
                ring.append(V([w*math.cos(a),y,z]))
            rr.append(ring)
        def horn(i,j,p):
            tone=blend((161,124,75),(205,167,106),.2+.8*i/5)
            if (upper and j>7) or (not upper and j<7): tone*=.60
            return tone
        skin.grid(rr,horn,"head" if upper else "mandible",lambda i,j,p:V([p[0],(p[1]-(.291-(p[2]-.148)/.047*.011))*1.6,0]),True)
    for sign in [-1,1]:
        ellipsoid(skin,[sign*.0120,.2935,.1607],[.00125,.00175,.00325],(86,62,42),"head",6,12)


def feet():
    for sign,foot in [(-1,"left"),(1,"right")]:
        x=.035*sign; front=.009 if sign<0 else -.012
        thigh_kind="thigh_"+foot; foot_kind="foot_"+foot; leg_kind="leg_"+foot
        ellipsoid(plumes,[x*1.07,.107,front-.020],[.026,.043,.032],(135,92,66),thigh_kind,7,12)
        shaft=[]
        for i in range(15):
            t=i/14
            shaft.append(V([x-.003*sign*math.sin(t*math.pi),.014+.097*t,front-.027*t-.003*math.sin(t*math.pi)]))
        radii=[.0054+.0020*(.5+.5*math.cos(t/14*math.pi*16))+.0025*math.exp(-((t-1)/2)**2) for t in range(15)]
        tube(skin,shaft,radii,lambda i,j,p:blend((132,104,68),(178,146,91),(.5+.5*math.cos(i*2.8))*.63),
             leg_kind,11,.88)
        ellipsoid(skin,[x,.013,front],[.012,.008,.014],(161,128,77),foot_kind,6,11)
        for k,(dx,dz) in enumerate([(-.030,.041),(.001,.052),(.026,.039),(.004,-.031)]):
            dx*=sign
            toe=[]; radius=[]
            for i in range(13):
                t=i/12; bow=math.sin(t*math.pi)
                toe.append(V([x+dx*t+.0035*sign*bow*(k-1),.0082-.0047*t+.0012*math.cos(t*math.pi*5),
                              front+dz*t]))
                radius.append((.0054-.0026*t)*(.87+.13*math.cos(t*math.pi*7)))
            tube(skin,toe,radius,lambda i,j,p:blend((133,102,63),(176,140,84),.5+.32*math.cos(i*2.8)),foot_kind,7,.81)
            d=unit([dx,0,dz])
            claw=[toe[-1],toe[-1]+d*.0022+V([0,.0008,0]),toe[-1]+d*.0055,
                  toe[-1]+d*.009+V([0,-.0022,0])]
            tube(skin,claw,[.0031,.0028,.00185,.00032],(172,150,113),foot_kind,6,.80)


def normals(points,tri):
    weighted=np.cross(points[tri[:,1]]-points[tri[:,0]],points[tri[:,2]]-points[tri[:,0]])
    n=np.zeros_like(points)
    for j in range(3): np.add.at(n,tri[:,j],weighted)
    sz=np.linalg.norm(n,axis=1); good=sz>1.e-12
    n[good]/=sz[good,None]
    n[~good]=[0,1,0]
    return n


def transform(p,kinds,pose):
    if pose=="Stand": return p.copy()
    q=p.copy()
    if pose=="BalanceAtTheTurn":
        # She turns to her right after the crumb. The outer wing opens
        # wider. The roots stay under the mantle and the long, low vanes
        # unfurl farther than the shorter coverts above them.
        for label,side,sweep in [("wingLeft",-1,.65),("wingRight",1,.24)]:
            mask=kinds==label
            v=p[mask]
            shoulder=V([side*.070,.202,.045])
            hinge=soft((.061-v[:,2])/.048)[:,None]
            outer=soft((-.008-v[:,2])/.146)
            arc=sweep*(.66+.34*outer)
            rel=v-shoulder
            x=rel[:,0]*np.cos(arc)-side*rel[:,2]*np.sin(arc)
            z=side*rel[:,0]*np.sin(arc)+rel[:,2]*np.cos(arc)
            lift=(side*(x-rel[:,0]))*(.38+.18*outer)
            opened=np.column_stack([x,rel[:,1]+lift,z])+shoulder
            q[mask]=v+(opened-v)*hinge
        mask=kinds=="tail"
        v=p[mask]
        tips=soft((-.095-v[:,2])/.126)
        q[mask,0]+=tips*(v[:,0]*.19+.012)
        q[mask,1]+=.007*tips
        return q
    yaw,pitch,cock,shift,body_pitch,body_down={
        "Judge":(.46,.005,-.145,[.004,.004,.005],.018,.000),
        "Reach":(.19,.48,-.045,[.020,-.046,.045],.115,-.014),
        "Peck":(.16,1.23,0,[0,0,0],.28,-.042),
        "Snub":(-.87,-.12,.080,[-.009,-.008,-.023],-.026,-.003),
        "Swallow":(-.28,-.52,.055,[-.004,.007,-.008],-.035,0),
        "LeftStep":(0,.112,.018,[.002,-.012,.018],.082,-.002),
        "RightStep":(0,.112,-.018,[-.002,-.012,.018],.082,-.002),
        "LeftLifts":(0,0,0,[0,0,0],0,0),
        "RightLifts":(0,0,0,[0,0,0],0,0)
    }[pose]
    headrot=rotation(yaw,pitch,cock)
    if pose=="Peck": shift=V([.045,.005,.202])-SKULL-headrot@(BILL-SKULL)
    head=(p-SKULL)@headrot.T+SKULL+shift
    # Rotate the lower bill at its own hinge before the skull pitches down.
    # The crumb is held between its tip and the hooked upper bill.
    gape={"Reach":.22, "Peck":.105, "Snub":.008, "Swallow":.16}.get(pose,0.)
    body=(p-BELLY)@rotation(x=body_pitch).T+BELLY+[0,body_down,0]
    for kind in np.unique(kinds):
        ix=kinds==kind; src=p[ix]
        if kind in ("head","lid"):
            q[ix]=head[ix]
            if kind=="lid" and pose=="Snub": q[ix,1]-=.0011
        elif kind in ("mandible","wattle","grip"):
            opened=(src-GAPE)@rotation(x=gape).T+GAPE
            if kind=="wattle":
                free=soft((.284-src[:,1])/.029)[:,None]
                opened=src+(opened-src)*(.38+.62*free)
                if pose=="Swallow":
                    opened[:,2]+=.006*free[:,0]
                    opened[:,1]+=.002*free[:,0]
            elif kind=="grip":
                opened=blend(src,opened,.5)
            q[ix]=(opened-SKULL)@headrot.T+SKULL+shift
        elif kind=="neck":
            # Neck shortens in an S between the crouching breast and skull.
            f=soft((src[:,1]-.195)/.082)[:,None]
            q[ix]=(1-f)*body[ix]+f*head[ix]
            if pose=="Peck":
                q[ix,2]+=.039*4*f[:,0]*(1-f[:,0])
        elif kind=="body" or kind=="tail" or kind.startswith("wing"):
            q[ix]=body[ix]
            if kind=="tail":
                t=soft((-.095-src[:,2])/.125)
                q[ix,1]+=t*(.010 if pose in ("Judge","Snub") else .004)
                q[ix,0]+=.003*t*np.sin(src[:,2]*13)
        elif kind.startswith("thigh"):
            t=soft((src[:,1]-.064)/.077)[:,None]
            q[ix]=src+t*(body[ix]-src)
        elif kind.startswith("leg"):
            t=soft((src[:,1]-.018)/.090)[:,None]
            q[ix]=src+t*(body[ix]-src)*.70
        if pose in ("LeftStep","RightStep","LeftLifts","RightLifts") and "_" in kind:
            left=kind.endswith("left")
            t=np.ones(len(src)) if kind.startswith("foot") else 1-soft((src[:,1]-.018)/.116)
            if pose.endswith("Step"):
                advance = (pose=="LeftStep")==left
                q[ix,2]+=(.040 if advance else -.040)*t
            elif (pose=="LeftLifts")==left:
                q[ix,1]+=.023*t
                if kind.startswith("foot"):
                    q[ix,1]+=np.maximum(src[:,2]-(.009 if left else -.012),0)*.075
    return q


def main():
    body_and_wings(); tail(); head(); feet()
    surfaces=[plumes,skin,eyes]
    spec={"parts":[],"poses":POSES,"marks":{},"total":0}
    for label,point,kind in [("eye",EYE+V([.0055,0,.0011]),"head"),("beak",BILL,"head"),
                             ("crumb_grip",GRIP,"grip"),("mouth",MOUTH,"head")]:
        spec["marks"][label]=[transform(point[None,:],V([kind]),p)[0].tolist() for p in ["Stand"]+POSES]
    buffers=[]
    low=np.full(3,np.inf)
    high=np.full(3,-np.inf)
    for surf in surfaces:
        pos=V(surf.p,dtype=float)
        faces=V(surf.tris,dtype=np.int32)
        kinds=V(surf.kind)
        normal=normals(pos,faces)
        buf=[pos.astype("<f4").tobytes(),normal.astype("<f4").tobytes(),
             V(surf.c,dtype="u1").tobytes(),faces[:,[0,2,1]].astype("<i4").tobytes()]
        low=np.minimum(low,pos.min(0))
        high=np.maximum(high,pos.max(0))
        gait={}
        for pose in POSES:
            moved=transform(pos,kinds,pose)
            low=np.minimum(low,moved.min(0))
            high=np.maximum(high,moved.max(0))
            if pose in POSES[4:]: gait[pose]=moved-pos
            new_n=normals(moved,faces)
            buf.extend([(np.round((moved-pos)*32768).astype("<f4")/32768).tobytes(),
                        (np.round((new_n-normal)*512).astype("<f4")/512).tobytes()])
        buffers.extend(buf)
        spec["parts"].append({"name":surf.name,"roughness":surf.roughness,"vertices":len(pos),"indices":faces.size})
        spec["total"]+=len(faces)
        # Side-to-side steps interpolate, while one foot can also lift and
        # the wing can open. Bound those additive extremes in actual space.
        step_min=np.minimum(0,np.minimum(gait["LeftStep"],gait["RightStep"]))
        step_max=np.maximum(0,np.maximum(gait["LeftStep"],gait["RightStep"]))
        lift_min=np.minimum(0,np.minimum(gait["LeftLifts"],gait["RightLifts"]))
        lift_max=np.maximum(0,np.maximum(gait["LeftLifts"],gait["RightLifts"]))
        low=np.minimum(low,(pos+step_min+lift_min+np.minimum(0,gait["BalanceAtTheTurn"])).min(0))
        high=np.maximum(high,(pos+step_max+lift_max+np.maximum(0,gait["BalanceAtTheTurn"])).max(0))
    spec["bounds"]=[(low-.002).tolist(),(high+.002).tolist()]
    with tempfile.TemporaryDirectory(prefix="greyfen-square-hen-") as run:
        tmp=Path(run)
        with (tmp/"hen.bin").open("wb") as dest:
            dest.write((json.dumps(spec,separators=(",",":"))+"\n").encode())
            for data in buffers: dest.write(data)
        (tmp/"project.godot").write_text("config_version=5\n")
        shutil.copy2(HERE/"bake_hen.gd",tmp/"bake_hen.gd")
        subprocess.run(["godot","--headless","--path",str(tmp),"--script","res://bake_hen.gd",
                        "--",str(tmp/"hen.bin"),str(OUT)],check=True)
        print(f"{OUT.name}: {OUT.stat().st_size:,} bytes")


if __name__=="__main__":
    main()
