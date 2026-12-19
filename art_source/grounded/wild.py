"""Creature workbench. Use existing bind topology and the corresponding skin.
All measurements below are in millimetres on the mesh surface, before rig
and root scale. Changes to these meshes do not touch collision or timelines.
"""
from court import *
from types import SimpleNamespace
from math import sqrt,atan2

def stock(f):
    m=SimpleNamespace()
    m.body=f.actor.parts[0]
    m.skin=f.add("Sutures, folds and mineral deposits","hide")
    m.fur=f.add("Guard hair and mane","hair")
    m.eye=f.add("Wet rim and eyes","eye")
    m.teeth=f.add("Ivory and talon","horn")
    return m

def tone(p,shade,rgb=(1.,1.,1.)):
    if p.color is not None:
        p.tint(np.asarray(shade)[:,None]*np.array(rgb)[None,:])

def ridge(layer,points,widths,c,bind="near",ratio=.7,grain=.13,n=7,steps=2):
    layer.line(points,widths,c,bind,steps,n,ratio,rough=grain)

def ribs(layer,points,scale,base,binding="near"):
    for j,(x,y,z) in enumerate(points):
        for s in (-1,1):
            ridge(layer,[(s*6,y-15,z-9),(s*x*.36,y,z),(s*x*.76,y+23,z*.74),(s*x,y+38,z*.27)],
                 [1.4,scale,scale*.9,1.5],tint(base,.91+.08*cos(j)),binding,.57,n=5)

def pores(x,y,z):
    return (np.sin(.087*x+.113*y+.023*z)*np.cos(.105*z-.049*x)+
            .74*np.cos(.217*x-.253*y+.089*z)+.61*np.sin(.164*y+.072*x))*0.046

def eye_pair(m,eye_x,eye_y,eye_z,r,skin,orb,iris,*,lid=.78,bone="Head",slit=False,angle=.0):
    # Seat the globe below two independent lids with a darker wet lower rim.
    for s in (-1,1):
        x=s*eye_x
        y=eye_y
        z=eye_z
        m.skin.oval([x,y,z-r*.42],[1.43*r,1.17*r,1.18*r],tint(skin,.61),bone,12,6)
        m.eye.oval([x,y,z],[r,r*lid,.817*r],orb,bone,15,7)
        m.eye.oval([x-s*.07*r,y+.03*r,z+.70*r],[.49*r,.58*r,.16*r],iris,bone,11,5)
        m.eye.oval([x-s*.092*r,y+.04*r,z+.849*r],[r*(.081 if slit else .211),r*(.44 if slit else .276),.065*r],"180f0c",bone,9,5)
        m.eye.oval([x-.16*r,y+.23*r,z+.903*r],[.103*r,.095*r,.048*r],"e1d6b1",bone,7,3)
        for flip in (-1,1):
            arc=[]
            for a in np.linspace(-1.19,1.19,7):
                h=lid*sqrt(max(.0,1-a*a))
                arc.append((x+s*r*a,y+r*((h-.07)*flip+angle*a),z+r*(.61-.68*a*a)))
            ridge(m.skin,arc,[1,r*.26,r*.34,r*.31,r*.29,r*.24,1],
                  tint(skin,.86 if flip<0 else 1.),bone,.82,n=6)
        ridge(m.skin,[(x-s*1.5*r,y+1.1*r,z-.4*r),(x-s*.47*r,y+.94*r,z+.17*r),
                      (x+s*.9*r,y+1.28*r,z-.38*r),(x+s*1.79*r,y+.63*r,z-1.6*r)],
                    [1,1.09*r,r*.83,2],skin,bone,.52,n=8)

def cord(m,center,axis,rx,rz,t,c,bind,laps=3,pitch=11,count=39):
    basis=np.eye(3)
    direction=basis[axis]
    b=basis[(axis+1)%3]
    e=basis[(axis+2)%3]
    for k in range(laps):
        arc=[]
        for a in np.linspace(0,tau,count):
            depth=cos(a*8+k)*1.61
            coord=center+b*(rx+depth)*sin(a)+e*(rz+depth)*cos(a)+direction*(pitch*k+3.*sin(3*a+.5*k))
            arc.append(coord)
        ridge(m,arc,t,tint(c,1.+.08*cos(4*k)),bind,.94,n=5,steps=1)

def blend_surface(p,mask,steps=3,pressure=.45):
    """Fair a region across UV seams in bind space. Preserve false seams and
    authored hard-edged islands by grouping only coincident source vertices.
    """
    _,key=np.unique(np.round(p.orig,6),axis=0,return_inverse=True)
    key=key.reshape(-1)
    n=1+int(key.max())
    def bygroup(a):
        result=np.zeros((n,a.shape[1]))
        np.add.at(result,key,a)
        return result/np.maximum(np.bincount(key),1)[:,None]
    ref=bygroup(p.v)
    share=bygroup(mask[:,None])*pressure
    triangles=key[p.tri]
    i,j=triangles.ravel(),triangles[:,[1,2,0]].ravel()
    count=np.maximum(np.bincount(i,minlength=n)+np.bincount(j,minlength=n),1)
    for _ in range(steps):
        q=np.zeros((n,3))
        np.add.at(q,i,ref[j])
        np.add.at(q,j,ref[i])
        ref+=share*(q/count[:,None]-ref)
    p.v[mask>0]=ref[key[mask>0]]

def anatomy(f,eye,face,snout,thorax,girth,weight,reach,hand,leg,fore,thigh,crook,back,sole,dye):
    """Preserve elbows, wrists, hips and ankles by using a different
    enclosing sweep at each landmark. Claws are fitted after this pass.
    """
    b=f.actor
    cx,sy,sz=face
    a0,a1,a2,my,mz=reach
    y0,y1=thorax
    brow,lean,push=snout
    for i,p in enumerate(b.parts):
        x,y,z=p.orig.T*1e3
        a=abs(x)
        s=np.sign(x)
        head=ramp((y-eye+145)/111)*ramp((197-a)/76.)
        if i and ('PaleEyes' in p.info["material"] or 'mouth' in p.info["material"] or 'teeth' in p.info["material"]):
            head=np.ones(len(y))
        front=ramp((z+6)/68)
        muzzle=hill(y,eye-38,41)*hill(a,0,61)*head*front
        arch=hill(y,eye+16,15)*hill(a,39,44)*head*front
        sock=hill(y,eye-3,14)*hill(a,34,20)*head*front
        skull=hill(y,eye+32,52)*ramp((-z+32)/119.)
        stem=ramp((y-y0+16)/(y1-y0+1))*ramp((a0-a)/63.)
        chest=hill(y,y1,198)*ramp((a0+87-a)/160)
        belly=hill(y,y0,196)*ramp((a0+41-a)/133.)
        arm=ramp((a-a0+71)/129.)*ramp((y-my+278)/170)
        wrist=ramp((a-a2+25)/124.)
        ff=hill(a,a1+(a2-a1)*.42,(a2-a1)*.38)*(1.-wrist)
        meat=hill(a,(a0+a1)*.53,(a1-a0)*.51)
        build=arm*(meat*weight+ff*fore+wrist*hand[0])
        knuckle=wrist*(a-a2)
        foot=ramp((174.-y)/92)
        high=hill(y,leg*.72,leg*.183)
        shank=hill(y,leg*.337,leg*.153)
        axis=leg*.124
        scallop=1.-.023*np.sin(y*.079+z*.025)*chest
        skin=pores(x,y,z)
        relief=skin*2.4 if not i else 0
        p.v[:,0]+=.001*(x*(cx*head+chest*girth+belly*crook)+s*(knuckle*hand[1]+
                (a-axis)*(high*thigh+shank*.16+sole*foot)+axis*high*.051))
        p.v[:,1]+=.001*((y-eye)*head*sy+head*lean+arch*2.+(y-my)*build+chest*24+belly*4.)
        p.v[:,2]+=.001*((z+8)*sz*head+push*muzzle+arch*brow-5.42*sock+stem*back[0]+
                       head*back[1]+(z-mz)*build+(z+33)*(high*thigh+shank*.18+sole*foot)
                       +chest*(z+19)*girth*1.155+belly*(z+31)*crook+relief)
        if not i:
            field=scallop*(1.-.085*hill(y,y0+135,81)-.07*high-.138*foot-.15*arm*ff-.165*wrist
                  -.16*hill(y,my,103)*hill(a,a1,86)-.211*sock-.081*muzzle-.11*stem+.13*head+.065*arch)
            tone(p,np.maximum(.37,field+skin),dye)
    return stock(f)

def talons(m,length,spread,bone_tint,claw=True,web=False):
    p=m.body
    for s in (-1,1):
        side='l' if s>0 else 'r'
        roots=[]
        ends=[]
        for j,name in enumerate(['index','middle','ring','pinky','thumb']):
            bone=name+'_03_'+side
            mask=p.influence(bone)>.18
            if mask.sum()<3:continue
            xyz=p.v[mask]*1000
            start=xyz.mean(0)
            q=xyz[:,0]*s if j<4 else -xyz[:,1]
            tip=xyz[q>np.percentile(q,79)].mean(0)
            n=unit(tip-start)
            point=np.array([.73*s,-.92,-.19]) if j<4 else np.array([s*.5,-.42,-.93])
            a=start+n*4.
            b=tip+n*length*.23
            c=b+point*.49*length
            d=c+(point-[s*1.08,0.,.13])*length*.53
            t=spread*(1-.14*(j==3))
            ridge(m.teeth,[a,b,c,d],[t,t*.97,t*.69,.54],bone_tint,bone,.77,n=7)
            if j==4:continue
            roots.append((p.v[p.influence(name+'_01_'+side)>.25]*1000).mean(0))
            ends.append(a)
        if web:
            for a,b,ta,tb in zip(roots,roots[1:],ends,ends[1:]):
                grid=[]
                for j in range(4):
                    strip=[]
                    for u in np.linspace(0,1,6):
                        w=j/3
                        v0=a*(1-u)+b*u
                        v1=ta*(1-u)+tb*u
                        v=v0+(v1-v0)*w*(.94-.23*sin(u*pi))
                        v[1]-=4*sin(u*pi)
                        strip.append(m.skin.vertex(v,tint("6a6043",.91+.09*cos(u*5)),"near"))
                    grid.append(strip)
                m.skin.rows(grid,False,s<0)
        foot=p.v[(p.influence('foot_'+side)>.12)&(p.v[:,1]<.056)]*1e3
        if not len(foot): continue
        edge=p.v[(p.v[:,0]*s>0)&(p.v[:,1]<.052)]*1000
        far=edge[edge[:,2]>edge[:,2].max()-74]
        cx=far[:,0].mean()
        cz=far[:,2].max()
        for j in range(-2,3):
            x=cx+j*spread*2.03
            z=cz-8-abs(j)*7
            ridge(m.teeth,[(x,30,z-33),(x,19,z-9),(x,9,z+13),(x,6,z+19)],
                  [spread*.79,spread*.84,spread*.56,.71],tint(bone_tint,.95+.1*cos(j)),"near",.77,n=6)

def snarl(m,b,eye,y,x,z,tone,lip,tip=(0,0)):
    # Re-seat the separately animated eyes, mouth and tooth islands.
    # The one-sided upper eye group sits behind the new paired corneas.
    p=m.body
    depth=Foreground(p)
    for a in b.parts[1:]:
        name=a.info['material']
        if 'PaleEyes' in name:
            a.v[:,2]-=.027
            continue
        if 'teeth' not in name and 'mouth' not in name:continue
        xx,yy,zz=a.v.T.copy()*1e3
        tooth='teeth' in name
        xx=xx/max(abs(xx))*x*(.81 if tooth else 1.)
        yy=(yy-yy.mean())*(.55 if tooth else .92)+y+(-.5 if tooth else 0.)
        base=np.array([depth(i,j,z) for i,j in zip(xx,yy)])
        yy+=tip[0]*np.square(xx/x)
        zz=base+(zz-zz.mean())*.12+(7.1 if tooth else 3.)
        a.v[:]=np.column_stack([xx,yy,zz])*.001
    for top in (-1,1):
        pts=[]
        for u in np.linspace(-1.17,1.17,13):
            xx=x*u
            yy=y+tip[0]*u*u+top*7.8*(1-.59*u*u)+sin(11*u)*.81
            pts.append((xx,yy,depth(xx,yy,z)+5.1))
        ridge(m.skin,pts,[max(.5,7.8-5.6*u*u) for u in np.linspace(-1.17,1.17,13)],
              lip if top==1 else tone,"Head",.83,n=7)
    for s in (-1,1):
        for j in (0,1):
            path=[]
            for u in np.linspace(0.,1.,7):
                xx=s*x*(.55+.68*u+j*.13)
                yy=y+(eye-y)*(.81-.99*u)+j*5.
                path.append((xx,yy,depth(xx,yy,z)+.24))
            ridge(m.skin,path,[1,2.3,3.1,3.5,2.6,2,1],tint(tone,.83+j*.079),"Head",.6,n=5)
    return depth

def roach(m,stem,edge,count,color,rough=.34,bind="near"):
    # Strands grow over the measured back profile. Mirrored clumps are
    # staggered in length, width and colour to avoid a repeated procession.
    for j in range(count):
        u=(j+.5)/count
        a=(u-.5)*2.
        k=sin(j*3.91)
        path=[]
        for i,(y,z,rx,fall) in enumerate(stem):
            x=a*rx+cos(i*.75+j*3.2)*rx*.09
            path.append([x,y+fall*a*a+k*8,z+edge*a*a+cos(j*5+i)*8])
        widths=[(1.-.179*abs(a))*r*(1+.13*sin(j*1.92)) for r in edge_widths(stem)]
        ridge(m.fur,path,widths,tint(color,1.+.21*cos(j*3.76)),bind,.76,rough,n=6)
def edge_widths(profile):
    return [2.4]+[23+5*sin(i*1.97) for i in range(len(profile)-2)]+[.6]

def ghoul(f):
    b=f.actor
    m=anatomy(f,1553,(.25,.26,.22),(7.,-29.,19.),(1049,1344),.136,.13,
          (235,458,708,1333,-63),(.36,.053),947,-.04,-.28,-.064,(16,51),.19,(.85,.91,.96))
    p=m.body
    x,y,z=p.v.T*1e3
    # Rounded scapulae and high rib cage. Keep the lumbar waist pinched.
    back=hill(y,1419,119)*hill(x,0,166)*ramp((-z-15)/86)
    waist=hill(y,1097,117)
    p.v[:,2]-=.001*back*95
    p.v[:,0]-=.001*x*waist*.11
    tone(p,1.-.15*back-.14*waist)
    # Re-seat the muzzle under the brow and bring the nape up to the
    # occipital ridge. The shipped muzzle UVs extend almost to the eyes.
    fore=hill(y,1497,33)*ramp((z-211)/65)
    p.v[:,2]-=.001*fore*37
    skin=hill(y,1485,78)*ramp((51.-z)/93)*hill(x,0,93)
    p.v[:,2]-=.001*skin*31
    m.skin.band([(1360,99,105,-104),(1420,127,118,-82),(1483,101,129,-54),
            (1553,97,89,-23),(1596,71,63,10),(1617,47,44,45)],"584733",
            "near",21,shade=lambda a,w,c:tint(c,.84+.09*sin(11*a+4*w)))
    mouth=snarl(m,b,1538,1477,51,221,"86664b","573729",(-4.,0.))
    eye_pair(m,41,1539,mouth(41,1539,209)-3.7,12.9,"816149","928273","657073",lid=.55,angle=.11)
    for s in (-1,1):
        ridge(m.skin,[(s*2,1555,227),(s*23,1555,225),(s*49,1561,215),(s*69,1562,195),(s*86,1554,157)],
              [2,11,14,13,1],"71553e","Head",.74)
        m.skin.oval((s*13,1502,mouth(s*13,1502,235)+1),[6.5,4,4.2],"37251d","Head",9,5)
        for k in range(3):
            path=[(s*x,y,mouth(s*x,y,174)+2.1) for x,y in [(54,1535-6*k),(65,1533-6*k),(74,1526-5*k),(84,1512-6*k)]]
            ridge(m.skin,path,[.4,2.1,1.9,.8],"84694b","Head",.63,n=5)
    roach(m,[(1601,113,57,-39),(1625,61,76,-37),(1600,-47,87,-35),
               (1517,-137,105,-12),(1423,-216,137,-17),(1337,-236,142,-33),
               (1240,-170,129,-47)],64,13,"3a2c21")
    for s in (-1,1):
        for j in range(6):
            x=528+j*18
            ridge(m.fur,[(s*x,1341,-69),(s*(x+11),1370,-93),
                    (s*(x+41),1389,-115),(s*(x+95),1377+20*cos(j*4),-143)],
                    [2.,15,10,.21],tint("49362a",.84+.18*cos(j*2)),"near",.67,.28,6)
    talons(m,24,11,"4e3a29")
    f.frame=((0,1.437,.008),.799)


def stalker(f):
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1e3
    a=abs(x)
    face=ramp((z-362)/156)*ramp((y-1096)/93.)*ramp((257.-a)/108)
    cranium=ramp((y-1333)/182.)*hill(a,0,235)
    jaw=hill(y,1257,91)*face
    teeth=ramp((z-606)/112)*hill(y,1379,85)
    eye=hill(y,1461,33)*hill(a,79,32)*face
    elbow=hill(y,1080,116)*ramp((a-338)/140)
    thin=hill(y,817,151)*hill(a,131,98)
    shoal=hill(y,1199,149)*hill(a,231,90)
    p.v[:,0]-=.001*x*(.179*cranium+.094*face+.122*thin)+.001*np.sign(x)*(19.*shoal+13.*elbow)
    p.v[:,1]+=.001*(47*jaw-47*cranium+16*elbow+11*teeth)
    p.v[:,2]+=.001*(36*jaw-26*eye-.21*(z-139)*thin-37*teeth-37*cranium)
    front=Foreground(p)
    # Sharply set sockets under the shaggy forelock, a long sloping black
    # nose and two genuine jaw hinges already present on this skeleton.
    eye_pair(m,54,1453,front(54,1453,521)+7,23.3,"453c2c","7d6446","573622",bone="Head",lid=.68,angle=.2,slit=True)
    for s in (-1,1):
        ridge(m.skin,[(s*6,1471,512),(s*29,1478,510),(s*51,1483,488),
               (s*77,1476,461),(s*104,1442,412)],
             [6,17,18,21,2],"66513c","Head",.73)
        ridge(m.skin,[(s*24,1441,542),(s*36,1420,572),(s*37,1402,623),(s*28,1394,658)],
            [4,11,13,8],"826d4d","Jaw1",.64)
    m.skin.oval((0,1391,657),(45,29,30),"2c241c","Jaw1",14,7)
    for s in (-1,1):
        m.eye.oval([s*21,1395,677],[10,14,7],"120f0e","Jaw1",9,6)
        ear=[(s*94,1458,391),(s*153,1506,332),(s*198,1548,249),(s*224,1562,192)]
        ridge(m.skin,ear,[34,59,31,1],"423728","Head",.49,.23,9)
        ridge(m.skin,[(s*117,1476,413),(s*166,1514,348),(s*191,1545,268),(s*214,1558,225)],
              [13,31,21,.5],"836b52","Head",.34,.18,7)
        for j in range(7):
            u=j/6.
            pts=[(s*86,1411+11*u,451-11*j),(s*(111+12*u),1434-21*j,462-14*j),
                  (s*(152+7*cos(j)),1411-24*j,357-16*j),
                  (s*(178+16*sin(j)),1356-26*j,229-8*j),
                  (s*(187+14*sin(j)),1289-24*j,178-12*j)]
            ridge(m.fur,pts,[7,23,36,26,.8],tint("423c2e",.93+.23*sin(2.36*j)),"near",.74,.35,n=7)
        # Thick, shaggy dorsal edge on each elbow tapering towards the wrist.
        for j in range(8):
            u=j/7.
            pts=[(s*(473+144*u),1011-184*u,134+131*u),(s*(531+118*u),979-177*u,129+126*u),
                 (s*(557+127*u),933-196*u,78+148*u),(s*(596+104*u),832-229*u,41+164*u)]
            ridge(m.fur,pts,[7,41,37,1],tint("3f382b",.85+.13*sin(j*2.85)),"near",.78,.31,6)
        # Retain the original digit lengths and joint rotations through
        # contact. Horn tips wrap under each distal phalanx.
        for name in ["FindA2.","FingB3.","FingC3.","FingD2."]:
            tip=name+("L" if s>0 else "R")
            q=p.v[p.influence(tip)>.30]*1e3
            a=q.mean(0)
            end=q[q[:,1]<np.percentile(q[:,1],24)].mean(0)
            r=22. if name.startswith('Fing') else 16.
            pts=[a,end,end+[-16*s,-35,9],end+[-39*s,-57,25],end+[-77*s,-66,33]]
            ridge(m.teeth,pts,[r*.89,r,r*.8,r*.45,.7],"66513b",tip,.78,.14,n=7)
    roach(m,[(1483,439,73,-27),(1518,389,90,-26),(1587,257,161,-61),
             (1581,112,192,-66),(1544,9,209,-61),(1457,-128,213,-94),
             (1322,-169,162,-129),(1163,-188,159,-160)],73,13,"322c21")
    for j in range(11):
        a=j/5.-1
        ridge(m.fur,[(a*61,1491,438),(a*85,1525-39*a*a,404),
                     (a*128,1586-36*a*a,332),(a*134,1624-41*a*a,244),
                     (a*151,1621-78*a*a,166)],
              [2,18,24,14,.8],tint("332d24",.9+.24*cos(j*3)),"Head",.73,.43,6)
    f.frame=((0,1.232,.316),1.259)


def raider(f):
    b=f.actor
    m=anatomy(f,1751,(.34,.064,.23),(12.,-53.,86.),(1095,1490),.099,.164,
              (240,523,768,1496,-69),(.49,.072),1055,.16,-.047,-.046,(12,78),.16,(.85,.835,.819))
    p=m.body
    x,y,z=p.v.T*1e3
    # Sloping hyena muzzle, neck and gluteals pulled into the back line.
    crown=hill(y,1748,106)*ramp((a:=abs(x))/87)*ramp((209-a)/74)
    forward=ramp((z-101)/123)*hill(y,1675,67)
    p.v[:,0]-=.001*x*(.142*forward+.025*crown)
    p.v[:,1]-=.001*(forward*15+hill(y,1814,65)*24)
    p.v[:,2]+=.001*(8*forward-.093*hill(y,1605,95)*(z-10))
    bristle=hill(y,1562,136)*ramp((-z-40)/72)*ramp((338-a)/100)
    p.v[:,2]-=.109*bristle
    tone(p,1.-.27*bristle-.13*hill(y,962,198)-.144*hill(y,634,149))
    blend_surface(p,ramp((y-1303)/108)*ramp((a-247)/143)*ramp((804-a)/99),4)
    b.parts[1].v[:,2]-=.046
    m.skin.band([(1596,15,31,155),(1611,49,82,165),(1629,67,116,186),
                (1653,83,121,188),(1684,75,100,173)],"5d3d26","Head",25,
            shade=lambda a,w,c:tint(c,.8+.22*w+.057*sin(7*a+2*w)))
    mouth=snarl(m,b,1711,1654,59,285,"60432c","3d281e",(-1.,0.))
    eye_pair(m,53,1709,mouth(53,1709,221)-3,13.1,"523522","483123","91622a",lid=.54,angle=.27)
    muzzle=mouth(0,1676,306)
    m.skin.oval([0,1677,muzzle-1],[27,17,22],"2c1e16","Head",15,8)
    for s in (-1,1):
        ridge(m.skin,[(s*10,1730,228),(s*16,1721,239),(s*15,1701,257),(s*10,1688,272),(s*7,1673,300)],
                    [5,12,11,16,14],"563526","Head",.72,.24)
        ridge(m.fur,[(s*16,1704,249),(s*34,1717,248),(s*56,1729,221),(s*75,1746,193),(s*99,1747,123)],
                    [1,8,13,12,1],"50301f","Head",.71,.29)
        for j in range(4):
            ridge(m.fur,[(s*(49+5*j),1678,236-8*j),(s*(63+6*j),1661,218-8*j),
                  (s*(76+5*j),1645,187-8*j),(s*(70+4*j),1622+j*2,151-6*j)],[6,11,16,.31],
                  tint("68432d",.97+.12*cos(4*j)),"Head",.66,.26,6)
        m.eye.oval([s*12,1675,muzzle+15],[7,7,7],"231812","Head",9,4)
        ridge(m.skin,[(s*69,1707,105),(s*118,1724,87),(s*147,1736,71),(s*159,1711,50)],
                     [24,31,24,3],"5d4130","Head",.72,.24)
        ridge(m.skin,[(s*83,1717,120),(s*116,1729,109),(s*134,1735,93),(s*157,1714,62)],
                     [13,21,14,1],"966448","Head",.53)
        for j in range(6):
            x0=55+j*5
            h=1696-6*j
            ridge(m.fur,[(s*x0,h,mouth(s*x0,h,183)-7),(s*(x0+20),h-4,161),
                        (s*(123-4*j),h-32,101),(s*(139-3*j),h-39,31)],
                        [2,12,19,1],tint("573824",.78+.13*cos(j*2.73)),"Head",.73,.32,5)
        for j in range(8):
            x0=554+j*16
            ridge(m.fur,[(s*x0,1514,-81),(s*(x0+41),1541+8*sin(j),-118),
                          (s*(x0+52),1564,-133),(s*(x0+97),1548+23*cos(j*4),-166)],
                        [4,17,14,.22],tint("65412a",.91+.16*cos(j*3.77)),"near",.71,.28,5)
        for j in range(6):
            ridge(m.fur,[(s*(121+j*14),656,-3),(s*(125+j*16),592,24-4*j),
                     (s*(142+j*16),551,19-8*j),(s*(146+j*13),459+31*cos(j),-20-9*j)],
                    [4,19,17,1],tint("4e3525",.79+.22*cos(j*2.6)),"near",.8,.26,5)
    # The existing captive cord lives at the left wrist only.
    cord(m.fur,np.array([727,1492,-69]),0,59,54,7.4,"916f46","lowerarm_l",3,13,27)
    ridge(m.fur,[(747,1452,-39),(760,1424,-10),(744,1391,-19),(751,1354,-4)],
           [7,8,6,3],"8c603a","lowerarm_l",.97)
    roach(m,[(1766,138,67,-17),(1793,67,86,-24),(1799,-14,102,-39),
            (1737,-103,119,-47),(1621,-178,175,-39),(1521,-246,201,-76),
            (1410,-224,183,-124),(1318,-186,107,-85)],65,17,"65432a",.4)
    m.fur.band([(1426,122,111,-66),(1511,166,112,-82),(1610,152,139,-41),(1708,97,131,13),
              (1773,76,77,54)],"49301e","near",24,shade=lambda a,w,c:tint(c,.79+.17*sin(17*a+w*.86)))
    talons(m,54,13.3,"4b3020")
    f.frame=((0,1.541,.002),.935)

def brute(f):
    b=f.actor
    m=anatomy(f,1855,(.31,.119,.218),(18.,-62.,38.),(1229,1588),.094,.45,
             (297,559,823,1627,-101),(.76,.125),1172,.45,-.023,.26,(3,86),.5,(.78,.72,.6))
    p=m.body
    x,y,z=p.v.T*1000
    a=abs(x)
    # Deep keg torso under the scar, and an overhanging brow.
    shoulder=hill(y,1670,151)*ramp((410-a)/168)
    gut=hill(y,1198,218)*ramp((348-a)/147)
    trapezius=hill(y,1730,171)*ramp((-z+13)/79)*ramp((371-a)/83)
    p.v[:,0]+=.001*x*(.105*shoulder+.12*gut)
    p.v[:,1]+=.001*(trapezius*132-24*gut)
    p.v[:,2]+=.001*(z*.145*shoulder+(z+44)*.22*gut-97*trapezius)
    tone(p,1.-.155*trapezius-.13*hill(y,904,151)-.17*hill(y,504,126))
    # Fill the wrist valley and fair the biceps through the elbow.
    x,y,z=p.v.T*1e3
    wrist=hill(abs(x),826,114)*hill(y,1628,159)
    p.v[:,1]+=.001*(y-1629)*wrist*.38
    p.v[:,2]+=.001*(z+89)*wrist*.41
    blend_surface(p,ramp((y-635)/132)*ramp((1782-y)/95)*ramp((932-abs(x))/76),6,.39)
    m.skin.band([(1660,56,89,131),(1684,104,131,167),(1718,127,157,178),
                 (1753,129,159,168),(1785,109,107,146)],"695338","Head",23,
                 shade=lambda a,w,c:tint(c,.73+.17*w+.082*sin(6*a-3*w)))
    mouth=snarl(m,b,1802,1752,82,302,"594333","341f16",(-3.,0))
    eye_pair(m,66,1803,mouth(66,1803,254)-3.4,18.2,"58432e","76482a","b57627",lid=.55,angle=.14)
    old=b.parts[2]
    # Keep his native tusk pigment and damage notch at the base.
    old.v[:,0]*=.827
    old.v[:,1]-=.009
    old.v[:,2]+=.008
    for s in (-1,1):
        x0=s*94
        ridge(m.teeth,[(s*88,1716,253),(x0,1726,292),(s*98,1766,311),(s*97,1804,312),(s*88,1820,297)],
                    [12,23,19,9,1],"b79463","Head",.8,n=9)
        ridge(m.skin,[(s*8,1823,253),(s*33,1827,268),(s*76,1838,251),(s*128,1830,191),(s*154,1802,145)],
                   [10,19,22,21,.5],"5c4835","Head",.72,.16)
        nose=mouth(s*15,1781,280)
        m.eye.oval([s*18,1781,nose],[8,8,7],"33211a","Head",9,5)
        for j in range(4):
            pts=[]
            for q in range(6):
                a=13+20*q
                h=1851+j*8-4*cos(q)
                pts.append([s*a,h,mouth(s*a,h,172)-1])
            ridge(m.skin,pts,[1.,4,5,4,3,1],tint("64513f",.8+j*.06),"Head",.64,n=6)
        # Repeated overlapping bent plates follow scapular and elbow motion.
        for j in range(7):
            x=87+j*40
            y0=1819-19*j
            pts=[(s*x,y0-13,-49),(s*x,y0+29,-101),
                 (s*(x+26),y0+16,-184),(s*(x+58),y0-59,-254),
                 (s*(x+56),y0-123,-283)]
            ridge(m.skin,pts,[21,48,45,38,2],tint("5c4a34",.85+.15*sin(j*1.4)),"near",.63,.31,7)
        for j in range(8):
            x=572+j*25
            ridge(m.skin,[(s*x,1662,-179),(s*(x+21),1703,-184),
                      (s*(x+45),1748,-122),(s*(x+47),1727,-39)],
                   [5,23,28,6],tint("685139",.93+.12*cos(j*3)),"near",.7,.29,6)
        # Cumulative calluses at the wrist and the upper shin.
        for j in range(6):
            q=j*.41
            m.skin.oval([s*(651+59*cos(q)),1729+14*cos(q),-181+78*sin(q)],
                      [31,27,32],tint("684e32",1.+.14*cos(j)),"near",8,4)
    m.skin.band([(1596,201,172,-63),(1670,219,202,-36),(1765,202,197,-2),
            (1827,165,166,9),(1871,99,142,22)],"4f4431","near",23,
             shade=lambda a,w,c:tint(c,.92+.08*sin(a*13+3*w)))
    talons(m,22,17.1,"755538")
    f.frame=((0,1.488,0),1.37)


def wretch(f):
    b=f.actor
    m=anatomy(f,1618,(.57,-.17,.33),(8.,-54.,30.),(1051,1351),.309,.31,
             (235,465,729,1358,-63),(.57,.126),986,.29,.09,.423,(7,146),.26,(.92,.879,.805))
    p=m.body
    x,y,z=p.v.T*1e3
    a=abs(x)
    skull=ramp((y-1491)/57)*ramp((213-a)/83)
    muzzle=hill(y,1532,61)*ramp((z-135)/104.)
    p.v[:,0]+=.001*(x*(.37*skull+.29*muzzle))
    p.v[:,1]-=.001*(29*skull+23*muzzle)
    p.v[:,2]+=.001*(muzzle*38+47*skull)
    back=hill(y,1418,205)*ramp((42-z)/156)*ramp((278-a)/138)
    lump=hill(y,1121,198)*ramp((247-a)/109)
    p.v[:,2]-=.001*(back*68-lump*57)
    p.v[:,1]+=.001*(72*back-23*lump)
    tone(p,1.-.18*lump-.095*hill(y,1224,54)-.10*skull)
    # Fair the underlying angular belly and fit it beneath the ribcage.
    x,y,z=p.v.T*1000
    a=abs(x)
    under=hill(y,991,123)*ramp((342.-a)/72.)
    mass=hill(y,1165,197)*ramp((297.-a)/73)
    p.v[:,2]-=.001*(under*(z+20)*.29+mass*(z-221)*.66)
    p.v[:,0]-=.001*x*(under*.13-mass*.11)
    face=ramp((y-1459)/33.)*ramp((250.-a)/75.)
    p.v[:,2]-=.001*face*np.maximum(z-274,0.)*.9
    blend_surface(p,ramp((y-584)/199)*ramp((1445-y)/54)*ramp((714-a)/136),7,.43)
    # Large head and pendulous throat. Each fold overlaps the one above.
    m.skin.band([(1193,155,128,27),(1282,205,186,51),(1398,235,209,55),(1478,212,226,68),(1547,191,197,74),
              (1601,173,169,101),(1631,148,132,122),(1657,64,69,123),(1665,3,5,122)],
             "60573c","near",23,shade=lambda a,t,c:tint(c,.87+.068*sin(a*6+5*t)+.064*cos(12*a+.77*t)),
             contour=lambda p,a,t:p+[4*cos(a*5.),8*cos(a*4+4*t),6*sin(a*7+t)])
    # Bring the original game-controlled amber out through the reed cage,
    # intact, on the left upper chest where its changing state stays visible.
    depth=Foreground(p)
    for i in (2,3):
        a=b.parts[i]
        xx,yy,zz=a.orig.T.copy()*1e3
        x1=xx+101
        y1=yy+176
        a.v[:,0]=.001*x1
        a.v[:,1]=.001*y1
        a.v[:,2]=.001*(277+(zz-169)*.92-66*(x1/212.)**2)
    # Project the mouth to the front of his face and wrap it back to the jowls.
    for i,a in enumerate(b.parts[-2:]):
        xx,yy,zz=a.orig.T.copy()*1e3
        q=xx/max(abs(xx))
        a.v[:,0]=.001*q*(98 if i else 133)
        a.v[:,1]=.001*(1493-13*q*q+(yy-yy.mean())*(.86 if i else 1.03))
        a.v[:,2]=.001*((353 if i else 347)-(36 if i else 52)*q*q+(zz-zz.mean())*.25)
    m.skin.oval((0,1471,214),(176,96,123),"726448","Head",23,11)
    for j in range(5):
        yy=1502-j*28
        arc=[]
        for u in np.linspace(-1,1,13):
            arc.append((158*u,yy-17*u*u+4*sin(6*u),346-7*j*j-86*u*u))
        ridge(m.skin,arc,[max(4,18-10*u*u) for u in np.linspace(-1,1,13)],tint("887251",.84+.11*cos(5*j)),"Head",.68,n=7)
    ridge(m.skin,[(151*u,1490-12*u*u,347-74*u*u) for u in np.linspace(-1,1,15)],
         [7]+[10]*13+[7],"2d1a0e","Head",.89,n=6)
    ridge(m.skin,[(173*u,1522-11*u*u,329-73*u*u) for u in np.linspace(-1,1,17)],17,
             "736348","Head",.59,n=7)
    eye_pair(m,131,1548,268,11.6,"5b4d32","362719","413321",lid=.49,angle=-.06)
    for j in range(-8,9):
        t=j/8.
        de=354-67*t*t
        x0=129*t
        base=1501-17*t*t+3*sin(j*11)
        ridge(m.teeth,[(x0,base+6,de-14),(x0,base-5,de-1),(x0-4,base-14-3*sin(j*4),de)],
              [5,4.5,1.],"918168","Head",.86,.24,5)
    for k in range(3):
        section=np.linspace(-1,1,19)
        ridge(m.skin,[(u*165,1532+14*k+16*(1-u*u)+5*sin(11*u+.8*k),337-11*k-91*u*u) for u in section],
             [max(2,16+5*cos(8*u+3*k)) for u in section],tint("6a573a",.88+.08*k),"Head",.71,.28,7)
    for j in range(31):
        t=5.15*j
        k=.75+.23*sin(7.32*j)
        x0=142*sin(t)
        y0=1566+34*cos(1.7*t)
        m.skin.oval((x0,y0,321-91*(x0/160)**2-6*cos(1.7*t)),(11*k,12*k,10*k),
                   tint("77623e",.94+.15*sin(5.3*j)),"Head",7,4)
    b.parts[1].v[:,2]-=.092
    m.skin.oval((0,1544,230),(139,70,108),"746345","Head",17,8)
    for s in (-1,1):
        ridge(m.skin,[(s*50,1588,318),(s*106,1579,293),(s*142,1576,263),(s*162,1546,224),(s*164,1491,187)],
              [9,32,33,26,9],"695237","Head",.83,.21,8)
        m.eye.oval((s*45,1557,345),(8,6,10),"392710","Head",8,4)
        for k in range(3):
            ridge(m.skin,[(s*27,1528-k*5,313),(s*83,1549-8*k,296),
                    (s*97,1589-7*k,256),(s*156,1591-k*8,168),(s*177,1563-k*8,111)],
                    [5,12,14,13,3],tint("67533e",1.-.08*k),"Head",.69,.23)
    # Reeds settle into a broad, waterlogged belly and mossy shoulders.
    m.skin.band([(855,147,147,18),(903,199,209,21),(981,243,245,17),
            (1088,265,266,22),(1189,239,233,16),(1278,191,178,26),(1359,174,153,23)],
           "645638","near",27,shade=lambda a,w,c:tint(c,.84+.14*cos(5*a+w*2)+.068*cos(19*a+2*w)),
           contour=lambda p,a,w:p+[6*sin(9*a),3*cos(7*a+w*3),5*sin(a*7+w*6)])
    # Turf and the stripped reeds follow the upper shoulder joints, with
    # a different crest, length and bend for each stalk.
    fibre=f.add("Rotting reed ligatures","bark")
    for j in range(31):
        t=(j-15)/15
        root=1418+93*sin(j*1.37)
        dx=281*t
        pts=[(dx*.58,root,5),(dx*.81,1512+64*cos(j*1.7),-69),
             (dx,1457+57*sin(3.81*j),-176+43*t*t),
             (dx*1.14,1345,-253+121*t*t),(dx*1.15,1210,-221+119*t*t),
             (dx*1.11+23*sin(j),1036-122*cos(j*4),-176+114*t*t)]
        ridge(fibre,pts,[4.,20,18,16,11,1.1],tint("61442b",.94+.23*cos(j*1.49)),"near",.76,.39,n=5)
    for j in range(7):
        h=1032+j*14
        sign=1 if j%2 else -1
        pts=[(-sign*219,1441-j*9,76),(-sign*101,1363-j*11,213),(-sign*57,1271-j*16,219),
             (-sign*17,1151-j*15,287),(sign*106,h,271),(sign*213,984+7*j,139)]
        ridge(fibre,pts,[9,13,11,14,9,3],tint("745635",.83+.21*cos(j*3)),"near",.74,.33,n=6)
    # Small subcutaneous swellings follow the original silhouette.
    for j in range(31):
        s=1 if j%2 else -1
        h=922+241*abs(sin(j*21.))
        x0=s*(98+84*cos(j*2.3))
        z0=depth(x0,h)
        if z0<60:continue
        r=7+5*cos(j*1.641)
        m.skin.oval((x0,h,z0-3),(r,r*1.1,r*.69),tint("81683a",.8+.12*sin(j*4.2)),"near",6,4)
    talons(m,19,14,"69502c",web=True)
    f.frame=((0,1.335,.028),1.026)

def burden(f):
    """The Bell-Eater. Haul the rim back against the belly, roll the crown
    forward onto its carrying leathers. The neck tips back against the load.
    """
    m=stock(f)
    torso,pale,bronze,iron,yoke=f.actor.parts
    for p in [torso,pale]:
        x,y,z=p.orig.T*1e3
        a=np.abs(x); s=np.sign(x)
        brow=hill(y,3636,27)*hill(a,60,52)*ramp((z-100)/42)
        neck=ramp((y-3120)/250)*ramp((3550-y)/105)*hill(a,0,260)
        chest=hill(y,3010,228)*ramp((641-a)/233)
        stomach=hill(y,2395,324)*ramp((654-a)/333)
        skull=ramp((y-3400)/160)*ramp((330-a)/160)
        chin=hill(y,3460,80)*ramp((z-65)/120)
        flesh=hill(y,3025,428)*ramp((a-452)/216)
        limb=flesh*(.26*hill(a,751,325)+.25*hill(a,1391,239)+.45*hill(a,1680,229))
        knuckle=ramp((a-1665)/225)
        thigh=hill(y,1640,378)
        shank=hill(y,650,364)
        boot=ramp((531-y)/292)
        groin=ramp((2255-y)/366)
        arm=hill(a,1100,788)*flesh
        t=skull*.31
        dz=z-55;dy=y-3462
        p.v[:,0]+=.001*(x*(neck*.14+chest*.083-.105*stomach+skull*.19+chin*.13)+
            s*((a-272)*groin*(.09*thigh+.23*shank+.43*boot)+27*shank+54*boot+arm*22+
               (a-1730)*knuckle*.036))
        p.v[:,1]+=.001*((y-3052)*(limb+knuckle*.37)+(np.cos(t)-1)*dy+np.sin(t)*dz-29*brow+18*chin)
        p.v[:,2]+=.001*((np.cos(t)-1)*dz-np.sin(t)*dy+9*brow-23*chin+30*skull+
                (z+172)*(limb+knuckle*.38)+96*neck+(z+45)*(.14*chest+.013*stomach)+
                (z+105)*(.1*thigh+.23*shank+.29*boot)+hilts(y,a,z))
        crust=hill(y,411,457)+.68*knuckle
        tone(p,1.08-.42*crust+.84*pores(x,y,z)+.19*chest,(.99,1.005,1.055))
    blend_surface(torso,ramp((abs(torso.orig[:,0])-.59)/.31)*ramp((1.91-abs(torso.orig[:,0]))/.48),4)
    # Carry the cast bell, its chains, and the attached ends of the old
    # harness through one continuous transformation.
    for p in [bronze,iron,yoke]:
        x,y,z=p.orig.T*1e3
        t=np.ones(len(y)) if p is bronze else ramp((z-186)/462)
        p.v[:,0]-=x*t*.000085
        p.v[:,1]+=(.158*(z-964)-42)*t*.001
        p.v[:,2]-=(237+.146*(y-2264))*t*.001
        tone(p,(.93+pores(x,y,z)*1.8-.19*hill(y,2200,176)),(1.,1.,.99))
    f.frame=((0,3.12,.1),2.21)
    pale.v[:,2]-=.046
    depth=Foreground(torso)
    mat=f.add("Dug bronze and fetter chain","metal")
    leather=f.add("Bell slings and back stays","leather")
    hide="8e6b56"
    for sign,side in ((-1,"r"),(1,"l")):
        # Pale eyes under waxen closed lids. The base model has one pale
        # ocular island only, recessed under this blindfold of skin.
        hr=depth(sign*59,3616)
        m.skin.oval((sign*57,3618,hr-2),(40,22,18),tint(hide,.85),"Head",12,7)
        m.eye.oval((sign*57,3616,hr+8),(31,8,11),"d6c4a6","Head",10,5)
        for k in [-1,1]:
            ridge(m.skin,[(sign*a,b,depth(sign*a,b,hr)+c) for a,b,c in [(16,3613,0),(43,3617+k*6,17),(63,3617+k*7,21),(84,3621,3),(98,3616,-5)]],
                  [1,10,10,6,1],tint(hide,.91 if k<0 else 1.05),"Head",.74)
        ridge(m.skin,[(sign*a,b,depth(sign*a,b,hr)+c) for a,b,c in [(19,3644,0),(51,3648,4),(79,3643,-4),(94,3631,-13)]],
                  [4,23,19,2],hide,"Head",.76)
        ridge(m.skin,[(sign*44,3459,198),(sign*98,3501,176),(sign*136,3546,86),(sign*124,3604,4)],
                  [14,43,31,7],tint(hide,.84),"Head",.75)
        ridge(m.skin,[(sign*138,3542,79),(sign*181,3425,197),(sign*190,3298,232),(sign*140,3199,266),(sign*60,3153,246)],
                [2,66,64,39,1],tint(hide,.97),"near",.78,n=10)
        for j in range(3):
            ridge(m.skin,[(sign*121,3467-40*j,225),(sign*73,3438-j*43,297),(0,3433-j*41,313)],
                  [8,13,9],tint(hide,1.-j*.059),"near",.75,n=6)
        # The cast-in lugs run through the outer links of the original
        # fine chain and are carried by the same pelvis bone as the bell.
        ridge(mat,[(sign*303,2397,741),(sign*401,2409,816),(sign*463,2362,854),
                 (sign*452,2313,870),(sign*337,2286,861)],
              [47,44,30,24,37],"806038","pelvis",.78,.14,9)
        ridge(mat,[(sign*318,2216,65),(sign*315,2269,168),(sign*277,2234,213),
                 (sign*235,2177,152),(sign*236,2112,108)],
              [51,34,24,24,31],"6b533a","pelvis",.82,.16,7)
        # Stitch the lip along its curved edge and blend the high chin back
        # into the tendons. Broken leather-coloured fissures on the temples.
        ridge(m.skin,[(sign*19,3472,264),(sign*65,3481,261),(sign*97,3509,206),
                 (sign*121,3547,91)], [22,33,29,17],"92715e","Head",.82,.16,9)
        for i in (-1,1):
            pts=[]
            for xx,yy in ((0,3516),(22,3516),(41,3524),(61,3527),(71,3528)):
                height=yy+6*i
                pts.append((sign*xx,height,depth(sign*xx,height,238)-1))
            ridge(m.skin,pts,[7,8,9,7,1],tint("7f5346",1.1 if i>0 else .85),"Head",.84)
        # Leather shoulder braces lead down from the collar bones to the
        # crown. Sling and river chain follow different paths.
        def shoulder(v,u):
            return {"spine_03":max(0.,1-u*1.45),"pelvis":min(1.,u*1.45)}
        sling=[(sign*x,y,z) for x,y,z in [(257,3298,-77),(308,3217,175),(329,2947,273),(335,2770,297),(326,2617,444),(307,2538,627),(306,2484,884)]]
        leather.line(sling,[59,61,59,55,51,54,48],"553c2b",shoulder,3,10,.32,ref=(1,0,0),rough=.08)
        for j in (-1,1):
            ridge(leather,[(u+j*42,v,w+7) for u,v,w in sling],6,"89664a",shoulder,1,n=5,steps=3)
        for j in (2,3,5):
            u,v,w=sling[j]
            mat.oval((u,v+14,w+15),(18,21,21),"92774c",shoulder(None,j/6),8,5)
        ridge(leather,[(sign*295,3210,-39),(sign*334,3312,-250),(sign*311,3221,-341),
               (sign*181,2988,-382),(0,2776,-326),(-sign*236,2513,-258),(-sign*327,2321,-219)],
               [37,66,67,57,55,53,27],"59402e","near",.48,n=7)
        # Forearms taper under the cuffs. At the end of a swing the loose
        # ends of broken fetters follow the hand, never the opposing leg.
        wrist="lowerarm_"+side
        cord(mat,[sign*1590,3051,-162],0,144,148,24,"605143",wrist,2,sign*39,22)
        for j in range(5):
            loop=[]
            for u in np.linspace(0,tau,12):
                loop.append((sign*(1670+86*j+67*sin(u)),2891-46*j+28*sin(u)+(0 if j%2 else 43*cos(u)),-72+j*21+(43*cos(u) if j%2 else 0)))
            ridge(mat,loop,15,"685847","hand_"+side,.9,n=5,steps=1)
        for k in range(5):
            x0=sign*(220+k*49)
            h=162-k*12
            m.skin.oval((x0,69-k*3,211-k*29),(56-k*4,64-k*3,h),tint("795b43",.98-.066*k),"foot_"+side,10,6)
            m.teeth.oval((x0,98-k*4,211-k*29+h*.77),(30-k*2,16,47-k*3),"7b684e","foot_"+side,7,4)
        for j in range(8):
            pos=sign*(215+69*np.sin(1.7*j)+j*15)
            y1=171+123*j
            z1=depth(pos,y1,0)
            if z1>0:
                ridge(m.skin,[(pos,y1-120,z1-54),(pos+21,y1,z1-9),(pos+16,y1+88,z1-21)],
                       [2,42,2],"826048","near",.67,n=6)
    m.skin.oval((0,3473,206),(97,74,109),"896751","Head",15,8)
    m.skin.oval((0,3332,210),(195,229,120),"896854","near",15,10)
    for j in range(3):
        h=3330+j*49
        ridge(m.skin,[(r,h+31*(r/153.)**2,326-59*(r/153.)**2-4*j) for r in np.linspace(-159,159,11)],
               [6,17,14,17,19,21,18,14,11,12,5],tint("82604f",1.05+.035*j),"near",.5,.23,6,1)
    leather.line([(-322,2834,281),(0,2795,311),(322,2841,276)],49,"4b3326","spine_02",4,8,.31,ref=(0,1,0))
    for j in range(9):
        mat.oval((-248+62*j,2808-15*sin(j*pi/8),307+19*sin(j*pi/8)),(12,13,11),"a98a5d","spine_02",7,4)

def hilts(y,a,z):
    return 9*hill(y,326,328)*np.sin(.042*a+.019*y)+hill(a,1268,386)*hill(y,3140,167)*np.sin(y*.044+z*.047)*7

def grave(f):
    """Low crested sallet with a slit visor, layered mantle of old linen,
    reed bells, a riveted coffin shield. Reuse the sword and its grip."""
    m=stock(f)
    plate,legs=f.actor.parts
    x,y,z=plate.orig.T*1000
    a=np.abs(x)
    # Broaden the upper cuirass. Keep hand bind, shield and sword unchanged.
    thorax=hill(y,1425,161)*ramp((406-a)/156)
    knees=hill(y,450,73)
    skirt=hill(y,747,257)
    plate.v[:,0]+=.001*x*(.089*thorax+.047*skirt)
    plate.v[:,2]+=.001*((z+16)*(.14*thorax+.069*skirt)+23*knees)
    shield=ramp((x-353)/55)*ramp((z+25)/10)*ramp((81-z)/25)*(y>=1007)
    crown=hill(y,1830,51)*ramp((128-a)/24)
    plate.v[:,1]+=.001*31*hill(a,0,42)*crown
    plate.v[:,2]+=.001*shield*(27-24*((x-695)/248)**2)
    scale=(.89+1.98*pores(x,y,z)-.14*ramp((1535-y)/127)*hill(y,1334,112)-.17*skirt-.32*shield)
    tone(plate,scale,(1.,.99,.974))
    iron=f.add("Steel, peened edges and rivets","metal")
    strap=f.add("Cuirass straps","leather")
    linen=f.add("Burial linen","linen")
    # The slit, raised flanges and the rim cast actual shadows. The eye
    # opening is black because this armour has long been unoccupied.
    helm="Head"
    iron.oval((0,1697,81),(91,98,37),"191714",helm,12,7)
    ridge(iron,[(0,1877,-21),(0,1893,34),(0,1872,94),(0,1812,117),(0,1741,126)],
          [11,14,11,9,6],"908271",helm,.65,.17,7)
    for s,side in ((1,"l"),(-1,"r")):
        panel=[]
        for k,(y0,slip) in enumerate([(1610,-5),(1624,0),(1680,1),(1723,0),(1735,-3)]):
            cols=[]
            for j,(x0,z0) in enumerate(((9,143),(28,133),(72,118),(89,79),(104,8))):
                cols.append(iron.vertex((s*x0,y0+(11 if k>2 else -16)*j/4,z0+slip),
                    tint("5d5c5d",.72+.12*(k==0)+.15*sin(j*7+k*5)),helm))
            panel.append(cols)
        iron.rows(panel,False,s>0)
        ridge(iron,[(s*2,1740,139),(s*43,1747,129),(s*86,1759,93),(s*106,1763,47),(s*101,1754,-33)],
              [16,14,12,16,5],"1d1916",helm,.76,.18,6)
        ridge(iron,[(s*4,1754,133),(s*44,1765,125),(s*88,1778,89),(s*108,1778,34),(s*99,1770,-35)],
              [8,9,10,9,4],"8c7963",helm,.72,.18,6)
        ridge(iron,[(s*7,1612,142),(s*9,1655,144),(s*7,1735,144),(s*54,1743,128),(s*90,1751,84)],
              [4,5,6,5,4],"675339",helm,.7,n=6,steps=1)
        ridge(iron,[(s*93,1776,52),(s*105,1757,31),(s*108,1725,9),(s*108,1653,-46),(s*97,1618,-68)],
              [8,19,22,16,4],"614b38",helm,.56)
        for h in (1717,1757):
            iron.oval((s*111,h,29),(8,11,13),"b29061",helm,7,5)
        # Overlapping shoulder lames follow the upper arm, including the
        # hanging edge on the shield side. Round the sword vambrace too.
        for j in range(3):
            arc=[]
            for a0 in np.linspace(-1.73,1.51,13):
                arc.append((s*(218+52*j+6*sin(a0)),1487+(142-j*20)*cos(a0),-57+(139-15*j)*sin(a0)))
            iron.line(arc,[21]+[42]*11+[21],tint("5d6060",1.-.13*j),"upperarm_"+side,1,9,.43,ref=(1,0,0),rough=.18)
            ridge(iron,[(u+s*31,h+3,w) for u,h,w in arc],6,"91785a","upperarm_"+side,.94,n=5,steps=1)
            for i in (1,-2):
                iron.oval(np.array(arc[i])+[s*7,3,17*(1 if i<0 else -1)],(8,8,6),"9a744b","upperarm_"+side,7,4)
        ridge(iron,[(s*438,1485,-71),(s*478,1483,-74),(s*533,1482,-77),
                (s*589,1481,-76),(s*645,1482,-75),(s*698,1476,-69)],
              [49,81,74,71,64,53],"555557","lowerarm_"+side,.93,.16,11)
        for j in (0,1,2,3):
            cord(iron if j%2 else strap,[s*(481+56*j),1482,-75],0,77-5*j,77-6*j,13,
                 "494440" if j%2 else "493424","lowerarm_"+side,1,0,20)
        cord(iron,[s*95,379,-53],1,107,92,14,"594738","calf_"+side,1,0,21)
        ridge(iron,[(s*91,82,41),(s*88,151,48),(s*94,313,44),(s*98,389,61),(s*95,440,72)],
             [8,21,35,61,42],"595a57","calf_"+side,.69,n=7)
    for j in range(3):
        v=[]
        for a0 in np.linspace(0,tau,31):
            v.append(((184-19*j)*sin(a0),1515+j*37-58*cos(a0+.43*j)+25*sin(2*a0-.9*j),
                   -8+(198-20*j)*cos(a0)))
        ridge(linen,v,39-j*4,tint("a58d6a",.89+.06*j),"spine_03",.8,.23,8,1)
        ridge(linen,[(u,h-17,w) for u,h,w in v],24,"776149","spine_03",.81,.29,6,1)
    for j,side in enumerate([1,-1]):
        # Ragged mantle tails front and back on the diagonal, tucked
        # through the obi. Frayed edges, not solid rectangular scarves.
        flap=[]
        for k,(h,x0,z0,width) in enumerate([(1540,144,84,57),(1480,139,169,72),(1390,89,189,83),
                    (1284,38,166,66),(1150,-41,141,56),(1074,-46,145,72),
                    (944,-13,155,83),(770,-17,169,79),(591,-27,179,74),(444,-13,156,64)]):
            row=[]
            for i in range(22):
                u=i/21
                fold=cos(i*1.3+.77*k+j)*10+sin(i*2.+2*k)*4
                rag=(-34-148*sin(i*5)**4) if k==9 else 0
                y1=h+rag-31*cos(u*2*pi+k*.83)
                z1=(z0+fold+24*j+14)*side
                row.append(linen.vertex((x0*side+width*(2*u-1),y1,z1),tint("ad9879",(.81+.011*fold-.21*(k==9))*(.81+.16*cos(4*i+k))),"near"))
            flap.append(row)
        linen.rows(flap,False)
    strap.band([(1008,198,167,-3),(1034,209,187,2),(1103,201,187,4),(1127,177,152,2)],
              "503622","pelvis",34,lambda u,v,c:tint(c,.83+.19*cos(u*13+v)),
              contour=lambda p,u,v:p+[0,37*sin(u+v*.4),0])
    for k in range(2):
        ridge(strap,[(205*sin(a),1063+k*24+33*sin(a*.999+k),194*cos(a)) for a in np.linspace(0,tau,29)],
              12,"78553a","pelvis",.67,.19,5,1)
    for j in range(3):
        x0=-157+j*39
        z0=148+j*22
        y0=921-36*j
        ridge(strap,[(x0-4,1070,z0-12),(x0+12,990,z0+4),(x0,y0,z0)],6,"5d3922","pelvis",.73,n=6)
        iron.band([(y0-39,24,22,z0,x0),(y0-33,21,19,z0,x0),(y0-21,15,15,z0,x0),(y0-3,12,11,z0,x0),(y0,5,5,z0,x0)],
            "93784f","pelvis",11)
        iron.oval((x0,y0-41,z0),(7,7,8),"4f3926","pelvis",6,4)
    rim=[(574,1029),(788,1009),(931,1284),(951,1794),(880,1947),(503,1947),(442,1773),(452,1284),(574,1029)]
    owner="hand_l"
    ridge(iron,[(x,y,37) for x,y in rim],21,"705336",owner,.82,.18,7,1)
    for u,v in zip(rim,rim[1:]):
        for t in (.15,.55):
            x0,y0=np.array(u)*(1-t)+np.array(v)*t
            iron.oval((x0,y0,54),(11,11,9),"b4986d",owner,7,4)
    # Two warm scraped strokes across the old field of iron.
    ridge(iron,[(677,1120,64),(682,1410,66),(707,1760,68),(699,1880,64)],[7,12,13,6],"826644",owner,.52)
    ridge(iron,[(539,1751,60),(708,1749,69),(858,1751,55)],[5,13,8],"806142",owner,.6)
    f.frame=((0,1.422,.09),1.348)

def split_oak(f):
    """Rootbound grows in plates from one warm split in a dead oak.
    Mirrored scaffold, broken radial grain and different wound patterns."""
    m=stock(f)
    bark=f.add("Slabs of wind split oak","bark")
    root,cut=f.actor.parts
    x,y,z=root.orig.T*1000
    a=np.abs(x); side=np.sign(x)
    waist=hill(y,2617,583)*ramp((1207-a)/261)
    log=hill(y,2110,632)*ramp((a-1129)/167)
    hip=hill(y,1614,618)*ramp((1180-a)/268)
    bole=hill(y,3682,590)*ramp((1177-a)/380)
    tread=hill(y,832,520)
    grain=np.sin(.026*a+.008*z+.004*y+np.sin(.011*y))*.5+np.sin(.026*z-.011*x+.002*y)*.37
    root.v[:,0]+=.001*(-x*(waist*.265+hip*.07)+log*(x-side*1600)*.34+(x-side*764)*tread*.16+
        side*(24*grain+80*bole)*ramp(y/256.))
    root.v[:,2]+=.001*(-.14*waist*z+99*bole-.053*hip*z+log*.24*(z-220)+grain*28)
    tone(root,1.16+.14*grain+pores(x,y,z)+.25*bole+.08*log,(1.05,1.,.97))
    x,y,z=cut.orig.T*1e3
    cut.v[:,0]*=1.01-.24*np.cos(.009*y)+.045*np.sin(.051*y)
    cut.v[:,1]+=.433
    cut.v[:,2]+=.001*(94+32*np.sin(.003*y-4.))
    tone(cut,1.35+pores(x,y,z), (1.,.955,.92))
    def slab(pts,widths,wood,bone,twist=0,noise=.14,faces=8):
        # Raised outer grain, dark wet fibre below, pointed flaking toe.
        p0=np.array(pts,dtype=float)
        strip=[]
        for j,(center,width) in enumerate(zip(p0,widths)):
            row=[]
            for i in range(faces):
                a0=tau*i/faces+twist+j*.06
                along=width*cos(a0)
                up=.38*width*sin(a0)*(1+.19*sin(i*1.63+2.1*j))
                dv=np.array([along,along*.31*sin(j*.61+twist),up])
                value=.8+noise*cos(4*i+3.31*j)+.19*sin(a0)-.13*(j==len(pts)-1)
                row.append(bark.vertex(center+dv,tint(wood,value),bone))
            strip.append(row)
        bark.rows(strip,True,True)
    # Cut crown, hollow knot in place of a face, one old branch fork.
    def rim(v,a,t):
        v[1]+=t*t*(97*cos(3*a)+154*sin(5*a+2.7)+48*cos(12*a))
        v[2]+=28*sin(a*6.+t)
        v[0]+=47*sin(a*8.+t)+t*85
        return v
    bark.band([(3934,472,377,178),(4227,563,447,155),(4410,428,392,147),
            (4614,321,305,193),(4621,238,200,202),(4387,171,164,227),(4341,4,6,211)],
             "95714a","Body",35,
             lambda a,t,c: tint(c,(.29 if t>.67 else .88+.22*cos(8*a+2*t))*(.98+.1*cos(a*21))),rim)
    m.skin.oval((0,4075,686),(182,174,78),"1f140c","Head",13,7)
    for j in range(9):
        u=(j-4)*38
        v=83*cos(j*5)
        dz=16*sin(j*8.54)
        ridge(bark,[(u-23,3685+v,548),(u+6,3392+v,650+dz),(u-24,3124-v,667+dz),
                (u+36,2851+v,615+dz),(u-16,2534,526+dz),(u+9,2225+v,457)],
              [5,47,42,34,71,8],tint("c47528",.52+.42*(1-abs(u)/175)+.14*sin(j*3.8)),"Body",.72,.49,7)
    for j in range(5):
        for side in (-1,1):
            x0=34+122*j
            slab([(side*x0,4034-60*j,-161),(side*(x0+140),3771,-321),
                    (side*(x0+101),3452,-499+21*j),(side*(x0+144),3020-35*j,-517+33*j),
                    (side*(x0+30),2620+41*j,-411+35*j),(side*(x0+25),2294+54*j,-347+35*j)],
                  [59,168,184,162,124,3],tint("685139",.89+.16*cos(j*5)),"Body",side*j*.82)
    for sign in (1,-1):
        s=str(sign)
        arm="Arm"+s+"_0"; wrist="Arm"+s+"_1"; leg="Leg"+s+"_0"; ankle="Leg"+s+"_1"
        def pair(points):return [(sign*a,b,c) for a,b,c in points]
        for j in range(3):
            ridge(bark,pair([(243-40*j,4505,401),(163-41*j,4321,589),(262-33*j,4141,703),
                (230-27*j,4014,760),(140-24*j,3896,737),(101-26*j,3510,622)]),
                [8,98,88,61,45,11],tint("84613e",.98+.11*j),"Head",.82,.27,8)
        # Broad flakes overlap in a herringbone path around the core.
        for j in range(6):
            t=316*j
            y0=4155-t*.34
            x0=226+j*127
            r=1.-.07*j
            slab(pair([(x0,y0-28,275),(x0+141,y0-146,456),(x0+56,y0-455,566),
                  (x0-60,y0-672,565),(x0-139,y0-842,565),(x0-205,y0-1078,478)]),
                 np.array([21,236,246,188,122,8])*r,tint("a8855b",1.-.08*(j%3)),"Body",sign*.36)
            ridge(bark,pair([(x0+111,y0-199,503),(x0+76,y0-445,634),(x0-36,y0-675,628),
                      (x0-163,y0-935,561)]),[9,32,43,4],"937251","Body",.6,.41,5)
        for j in range(3):
            ridge(bark,pair([(49+j*44,2240,452),(144+j*41,2699,481),(171+j*68,2898,554),
                       (114+j*31,3162,611),(199+j*67,3360,558),(153+j*56,3676,580)]),
                   [11,44,37,56,71,16],tint("8f6437",.78+.087*j),"Body",.93,.24,7)
        ridge(bark,pair([(0,2590,-310),(561,2882,-448),(861,3676,-347),(1028,3931,-221),
                (1081,4171,118),(879,4110,383),(621,3851,501)]),
             [95,213,231,192,171,164,71],"604b34","Body",.73,.28,10)
        for j in range(6):
            top=4450-62*j-31*sign
            cx=724+j*66
            slab(pair([(cx-151,top-327,28),(cx,top-154,163),(cx+158,top-226,332),
                    (cx+318,top-369,394),(cx+494,top-451,267)]),
                  [133,211,206,154,12],tint("978265",.88+.12*sin(2.89*j)),arm,sign*.31)
        for j in range(9):
            t=(j-2)*.738
            radius=357
            px=sin(t)*radius
            pz=cos(t)*radius
            u=sign*(5+3*j)
            slab(pair([(1421+px*.26,2844,166+pz*.41),(1514+px*.97,2520,204+pz),
                (1613+px,2132,226+pz*1.13),(1609+px*.76,1831,391+pz),
                (1494+px*.84,1370+u*7,547+pz*.68),(1510+px*.75,1174+u*3,574+pz*.97)]),
                [26,169,176,157,65,7],tint("876949",.85+.17*cos(3*j)),wrist,.67*j)
        for j in range(4):
            u=j*161
            ridge(bark,pair([(1431+u*.6,1713,544),(1356+u*.97,1498,635),(1311+u,1194+43*cos(j),767),
                        (1255+u,983,824),(1255+u,849+76*sin(j),751),(1252+u,784+81*cos(j*2),617)]),
                       [98,129,122,93,59,5],tint("775b39",.85+.17*sin(j*4)),wrist,.82,.35,7)
        for j in range(3):
            ridge(bark,pair([(1220+j*74,3356,-323),(1157+47*j,2862,-209),(1251+37*j,2621,221),
                    (1471+74*j,2571-137*j,518),(1707,2297-131*j,561),(1911,1934,421)]),
                  [46,143,119,83,49,3],"756144","near",.72,.34,7)
        for j in range(5):
            u=285+107*j
            slab(pair([(u,2311+41*j,154),(u+57,2109,358),(u+101,1884,471),
                         (u+127,1610,581),(u,1261+87*cos(j*7),633)]),
                  [36,181,197,177,6],tint("876846",.92+.1*cos(j*3)),leg,.33*j+.65)
        for j in range(9):
            t=.69*j+.24*sign
            ridge(bark,pair([(663+174*sin(t-1),1353+97*cos(j),461+173*cos(t-1)),
                 (666+317*sin(t-.53),1027,382+368*cos(t-.53)),(719+330*sin(t),554,423+477*cos(t)),
                 (734+385*sin(t),258,439+623*cos(t)),(718+507*sin(t),111,431+770*cos(t)),
                 (770+621*sin(t),39,526+868*cos(t))]),
                        [32,143,139,101,67,6],tint("795737",.92+.14*cos(j*3)),ankle,.86,.26,7,1)
        for j in range(29):
            a=3.17*j+sign*2.21
            if j%3==0:
                pt=(sign*(1321+59*sin(a)),2143+170*sin(j),568+50*cos(a))
                bind=wrist
            else:
                pt=(sign*(735+192*sin(a)+10*j),4098+51*cos(a)-j*8,274+121*cos(.9*j))
                bind=arm
            r=61+49*cos(j*1.39)
            m.skin.oval(pt,(r*1.6,r,r*1.2),tint("5d5627",.8+.24*sin(j*6)) ,bind,6,4,variation=.23)
    # Desaturate the pale cut wood under the same game lighting as the old
    # atlas. Fibres on each flank are scarred differently.
    for i,v in enumerate(bark.v):
        x,y,z=v
        k=.79+.089*sin(.026*x+.009*z)+.10*sin(.005*y+.05*z)+.12*cos(x*.13+z*.11)
        if 2260<y<3600 and abs(x)<157 and z>500:
            k=1.24+.12*cos(x*.3)
        bark.c[i]=np.clip(bark.c[i]*k*np.array([.87,.99,1.078]),.0,1.)
    f.frame=((0,3.442,.109),3.46)

def stag(f):
    """Ivory in shadow, dark wet nose, russet winter fur and a living crown.
    Work around the Stag's asymmetric mesh origin, including the separate
    antler node. Hoof heights and inverse kinematics remain authoritative."""
    m=stock(f)
    p,crown=f.actor.parts
    x,y,z=p.orig.T*1000
    mid=-36.
    w=x-mid
    a=abs(w)
    face=ramp((z-907)/215)*ramp((y-2324)/167)
    muzzle=face*ramp((z-1131)/152)
    chest=hill(y,1989,358)*hill(z,475,423)
    fore=hill(y,2213,323)*hill(z,567,352)
    tendon=hill(y,906,238)
    tail=ramp((-z-1147)/94)*ramp((y-1900)/92)
    hock=hill(y,1320,149)*ramp((-z-650)/151)
    flank=hill(z,-931,459)*hill(y,1943,421)
    p.v[:,0]+=.001*(w*(.118*fore+.081*chest+.076*flank-.128*muzzle)+
               (w-np.sign(w)*218)*(.11*hock+.11*tendon))
    p.v[:,1]+=.001*(17*fore-25*muzzle-21*hill(z,-327,545)*hill(y,1525,250)-13*tail)
    p.v[:,2]+=.001*(19*face+21*muzzle-22*hock+33*chest-25*tail+13*flank)
    blend_surface(p,ramp((y-1277)/369)*ramp((881-z)/311)*.59,2)
    x,y,z=crown.orig.T*1000
    tip=ramp((y-2710)/426)
    crown.v[:,0]+=.001*(.26*x*tip+15*tip*np.sin(.011*z))
    crown.v[:,1]+=.001*(57*tip*np.cos(.007*z)+37*tip*np.sin(.009*x))
    crown.v[:,2]+=.001*(22*tip-44*tip*np.sign(x))
    antler=crown.v*1000
    coat=Foreground(p)
    # Project each tine and burr to the transformed branch. All branch
    # vertices are weighted entirely to Head in the original stag skin.
    for s,sign in ((-1,".R"),(1,".L")):
        def front(seq):return [(mid+s*q,h,b) for q,h,b in seq]
        def tine(q):
            aim=np.array([s*q[0],*q[1:]])
            return antler[np.sum((antler-aim)**2,axis=1).argmin()].astype(float)
        for j,(start,curve) in enumerate([
            ((121,2777,1042),[(65,-15,104),(158,9,224),(211,82,297),(229,141,343)]),
            ((281,2841,901),[(14,82,27),(55,196,11),(37,296,-62),(17,352,-106)]),
            ((514,2898,769),[(112,45,153),(157,122,191),(176,221,199),(161,263,193)]),
            ((690,3027,441),[(127,24,35),(228,58,11),(329,188,7),(361,249,14)]),
            ((734,3344,339),[(-21,103,97),(-77,192,117),(-213,218,114),(-291,206,89)]),
            ((616,3240,208),[(84,52,-57),(112,173,-83),(91,221,-92),(59,257,-105)])]):
            start=tine(start)
            pts=[start]
            for n,(u,h,z0) in enumerate(curve):
                pts.append(start+[s*u+11*cos(s+j+n),h*(1+.12*sin(s*3.1+2*j)),z0])
            ridge(m.teeth,pts,[42,36,29,15,1.2],tint("493a2b",.87+.13*sin(.85*j)),"Head",.83,.26,8)
        for j in range(4):
            offsets=[]
            for a0 in np.linspace(0,tau,13):
                offsets.append((s*(89+11*j+49*sin(a0)),2746+18*j+8*cos(3*a0),1017+52*cos(a0)))
            ridge(m.teeth,offsets,11,tint("665035",.83+.16*cos(5*j)),"Head",.91,.28,6,1)
        # Lacrimal pocket, almond eye, two lids and a tight brow highlight.
        # The cornea is oval in frontal projection, with the limbus on the side.
        def pt(x0,h,z0):return (mid+s*x0,h,z0)
        m.skin.oval(pt(174,2698,1039),(43,41,64),"90745b","Head",13,8)
        m.eye.oval(pt(183,2698,1044),(40,31,46),"281f1b","Head",12,9)
        m.eye.oval(pt(210,2701,1060),(15,21,25),"523421","Head",11,7)
        m.eye.oval(pt(218,2703,1064),(11,12,23),"161210","Head",11,6)
        m.eye.oval(pt(221,2711,1077),(5,5,5),"dfcdb7","Head",7,5)
        for k in (1,-1):
            ridge(m.skin,front([(129,2691,1107),(176,2692+k*18,1081),(204,2698+k*24,1041),
                    (206,2706+k*16,1004),(196,2713,979)]),
                  [5,13,13,14,4],"c7b08b" if k>0 else "8d765d","Head",.68,.18,7)
        ridge(m.fur,front([(134,2704,1092),(155,2721,1081),(198,2748,1018),(201,2776,915),(162,2798,865)]),
              [7,26,32,28,4],"d2bf99","Head",.83,.22)
        ridge(m.fur,front([(144,2753,947),(229,2788,877),(349,2831,819),(405,2889,788)]),
               [21,45,37,5],"e0cfad","Head",.73,.26)
        ridge(m.skin,front([(205,2777,899),(287,2818,873),(347,2844,856),(404,2882,803)]),
              [8,31,21,2],"8e7458","Head",.39)
        # Dark tear trail, velvet muzzle and lip, behind the whisker pad.
        ridge(m.fur,front([(159,2687,1082),(141,2657,1106),(104,2597,1176),(82,2545,1264)]),
             [5,9,9,3],"ad9574","Head",.69)
        m.skin.oval(pt(45,2467,1298),(52,53,66),"c8b695","Head",11,7)
        m.eye.oval(pt(50,2500,1385),(24,14,13),"171310","Head",10,6)
        ridge(m.skin,front([(0,2410,1338),(51,2416,1326),(76,2421,1271),(96,2441,1216),(113,2471,1149)]),
             [6,8,9,8,1],"533c2d","Head",.64,.12)
        # Tangled forelock and long winter ruff above the narrow hocks.
        for j in range(9):
            u=j*22
            ridge(m.fur,front([(31+u*.27,2802,924),(6+u*.65,2808+24*cos(j*5),1006),
                 (33+u*.72,2797,1068-j*11),(23+u*.55,2737+21*sin(j*5),1108-j*13)]),
                 [12,34,22,.41],tint("cfba93",.91+.11*sin(j*4.22)),"Head",.76,.26,5)
        for j in range(27):
            a0=(j%9)/8.
            v0=j//9
            q=sin(2.53*j)
            u=11+216*a0+28*v0
            h=2446-151*v0+93*sin(a0*2.9)+27*q
            pts=[]
            for k,(shift,dy,dz) in enumerate([(-24,-28,-59),(-4,-94,-13),
                       (5,-156,11),(21,-239,20),(17+13*q,-310-49*q,31)]):
                cx=mid+s*(u+shift*a0)
                cy=h+dy
                cz=coat(cx,min(cy,2365),758-a0**2*151)
                pts.append((cx,cy,cz+dz-5*a0))
            m.fur.line(pts,[15,47,55,32,.25],tint("decfb0",.94+.07*cos(5*j+.45*s)),"near",
                       2,6,.46,ref=(1,0,0),rough=.24)
        for j in range(6):
            u=j*24
            ridge(m.fur,front([(u*.43,2238,-1158),(u*.89,2177,-1265),(u*.64,2041,-1350),
                        (u*.48,1921+52*sin(j),-1381+16*j)]),
                     [19,52,37,1],tint("cab699",1.+.12*cos(j*3.1)),"near",.75,.21,6)
        for front_foot in [True,False]:
            b0="FF" if front_foot else "FFB"
            x0=mid+s*(208 if front_foot else 222)
            z0=361 if front_foot else -1144
            for k in (-1,1):
                m.teeth.band([(563,33,63,z0+7,x0+k*31),(579,35,79,z0,x0+k*37),
                         (607,32,54,z0-14,x0+k*28),(622,25,37,z0-26,x0+k*26)],
                         "392f28",b0+sign,9)
    m.eye.oval([mid,2486,1356],[83,52,45],"3d3430","Head",15,8)
    # The pale bases get progressively warmer and then aged ivory at the tips.
    for i,v in enumerate(m.teeth.v):
        if v[1]>2757:
            m.teeth.c[i]=tint(m.teeth.c[i],1+max(0.,(v[1]-2900)/932.))
    f.frame=((-0.038,2.56,.644),2.49)

def feather(plate,points,width,c,bind,squash=.32,ref=(1,0,0)):
    # Thick stalk, narrower terminal penetrating the next layer. Off-axis
    # spine so adjacent rows do not read as one row of perfect cones.
    plate.line(points,[.39*width,width,.77*width,.024*width],c,bind,
            steps=2,n=6,squash=squash,ref=ref,rough=.24)

def drake(f):
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1000
    a=abs(x)
    mid=ramp((623-a)/248)
    skull=ramp((y-3230)/365)*mid
    neck=hill(y,3176,372)*mid
    gullet=skull*hill(y,3580,207)*hill(z,1020,322)
    bulk=hill(y,2010,676)*hill(z,-491,1082)*ramp((1130-a)/550)
    w=ramp((a-734)/802)
    wrist=hill(a,2205,240)*w*hill(y,3483,242)
    tip=ramp((z-1260)/236)
    # The spurs used to read as a domestic bird's comb. Swept-back beak
    # and occipital plates now continue the spine across the high nape.
    p.v[:,0]+=.001*x*(.157*neck+.042*bulk+.083*skull-.22*tip+.021*wrist)
    p.v[:,1]+=.001*(42*tip-43*gullet+139*wrist+19*np.cos(.026*z)*w*ramp((2847-y)/1131))
    p.v[:,2]+=.001*(46*tip-43*skull+52*neck+70*wrist+78*bulk)
    web=ramp((-z+196)/643)*w
    tone(p,.88+.08*bulk+pores(x,y,z)*.69-.09*web+.08*web*np.sin(.016*x+.014*z),(.95,.92,.895))
    # Draw the outer sclerotic and iris forward of the folded crest.
    for island in islands(p):
        a0=p.orig[island]*1000
        if (abs(a0[:,0]).min()>166 and a0[:,1].min()>3890 and a0[:,2].min()>988 and
                a0[:,2].max()<1117 and a0[:,1].max()<4054):
            p.v[island,2]+=.052
    plate=f.add("Ash washed neck scutes","bark")
    # Keratin hook and cere; leave the animated lower beak separate.
    ridge(m.teeth,[(0,3960,1234),(0,3914,1442),(0,3834,1511),
          (0,3687,1559),(0,3577,1553),(0,3498,1488)],
        [153,176,141,82,38,3],"44372f","Head",.83,.23,11)
    ridge(m.skin,[(0,3788,846),(0,3620,1023),(0,3350,1050),(0,3125,904)],
        [167,202,218,143],"745141","Neck",.87,.25,11)
    for s in (1,-1):
        def pair(points):return [(s*x,y,z) for x,y,z in points]
        ridge(m.eye,pair([(113,3952,1331),(127,3938,1413),(98,3901,1497)]),[21,29,5],"261810","Head",.63,n=6)
        # Lash lines follow the existing atlas eye.
        for k in (-1,1):
            ridge(m.skin,pair([(197,3978,1073),(227,3975+33*k,1086),(274,3975+40*k,1094),
                    (307,3971+31*k,1084),(348,3972,1056)]),
               [7,19,21,23,8],"6a4832" if k<0 else "574139","Head",.91,.14,8)
        # Preserve authored irises. The brow laps the eye, it does not cover it.
        ridge(plate,pair([(157,3990,1288),(219,4067,1073),(287,4077,957),(279,4095,824),(301,4135,601)]),
                [21,58,51,91,6],"524433","Head",.68,.31,7)
        ridge(m.skin,pair([(158,3888,1255),(234,3866,1104),(272,3874,998),(289,3933,869),(224,3914,690)]),
                   [11,27,25,52,8],"68472f","Head",.66,.21,7)
        ridge(m.skin,pair([(83,3803,1395),(154,3784,1263),(231,3817,1073),(298,3877,801)]),
                [9,31,53,22],"62442d","Jaw",.69,.17,8)
        for j in range(7):
            y0=4101-j*52
            feather(plate,pair([(125,y0,913),(228+8*j,y0+17,804),(247+11*j,y0+45,645),
                    (378-16*j,y0+105-57*j,427-25*j)]),
                    124,tint("51453b",.96+.17*cos(j*4)),"Head",.51,(0,1,0))
        for j in range(8):
            y0=3678-j*81
            ridge(m.skin,pair([(41,y0+69,881),(175,y0+47,958),(181,y0-18,1101-j*30),
                    (113,y0-87,1226-j*34),(0,y0-98,1220-j*44)]),
                [27,39,53,37,28],tint("825844",.94+.14*cos(j*2.21)),"Neck",.64,.18,7)
        # Pale, frayed vanes lie back over the cervical spine. Thick
        # coverts at the wing joint move with the proximal wing bone.
        for j in range(9):
            y0=3940-123*j
            b0=519-j*32
            for k in range(2):
                xp=173+103*k
                feather(plate,pair([(xp*.73,y0,b0+253),(xp,y0-59,b0+69),
                   (xp*1.33,y0-134,b0-142),(xp+134,y0-311+61*cos(j*4+k),b0-247)]),
                     154-23*k,tint("534838",.91+.14*cos(j*3+k*2)),"near",.45)
        for j in range(6):
            q=573+106*j
            h=2840+38*j
            feather(plate,pair([(q-118,h,233),(q,h+67,386),(q+72,h-192,395),(q+198,h-441,166)]),
                       147,tint("4b4030",.98+.21*sin(j*2)),"Wing"+str(s)+"_0",.41)
        ridge(m.teeth,pair([(2137,3602,714),(2211,3703,706),(2297,3834,690),
                   (2403,3909,720),(2526,3874,788)]),
              [102,114,82,43,2],"664833","Wing"+str(s)+"_1",.84,.21,8)
        # Find the ridge of each membrane fan on the live deformed surface.
        # Narrow spurs emerge at its actual weighted tip.
        for j,mark in enumerate([(4231,3646,-171),(3946,2960,-954),(3261,2062,-1609),(2261,1390,-1884)]):
            bone="WingFinger"+str(s)+"_"+str(j)
            v=p.v[p.influence(bone)>.56]*1e3
            end=np.array([s*mark[0],*mark[1:]])
            end=v[np.argmin(np.sum((v-end)**2,axis=1))]
            ridge(m.teeth,[end+[-s*94,61,89],end,end+[s*67,-85,-56],end+[s*94,-185,-63]],
                [23,52,33,2],"443328",bone,.82,.23,7)
        foot="HindLeg"+str(s)+"_2"
        for j in range(3):
            xp=514+132*j
            ridge(m.teeth,pair([(xp,197,287),(xp,152,437),(xp+13*(j-1),172,497),(xp+68*(j-1),135,565),(xp+98*(j-1),69,594)]),
                [69,63,48,32,4],"473321",foot,.78,.22,7)
        for j,(z0,h) in enumerate([(-367,2530),(-543,2323),(-778,2104),(-957,1998),(-1180,1833),
                (-1379,1663),(-1584,1538),(-1831,1319),(-2121,1143),(-2442,946),(-2752,756),(-3001,536)]):
            w=138-7*j
            feather(plate,pair([(w*.4,h-248,z0+231),(w*.74,h-55,z0+104),
                    (w,h+45,z0-13),(w*.81,h+94-8*j,z0-214)]),w,tint("4e4135",.9+.13*cos(2.6*j)),"near",.5)
    f.frame=((0,3.27,.14),3.411)

def coalback(f):
    """A blackened stove of a body on heavy forelegs, small amber eyes
    under the rim of the skull. Keep the existing lip and eye atlas."""
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1000
    a=abs(x)
    h=hill(z,410,414)
    taper=ramp((y-41)/347)
    skull=ramp((z-247)/263)*ramp((y-184)/211)*ramp((419-a)/89)
    throat=hill(y,257,157)*hill(z,521,221)*ramp((398-a)/96)
    chest=hill(z,41,467)*ramp((828-a)/293)*taper
    paw=ramp((a-421)/212)*hill(y,143,108)
    p.v[:,1]+=.001*(218*skull+154*chest+94*throat+71*paw)
    p.v[:,0]+=.001*(x*(.083*chest-.041*skull)+np.sign(x)*47*paw)
    p.v[:,2]+=.001*(98*skull+143*throat+49*chest)
    tone(p,.84-.11*paw+.14*skull+pores(x,y,z),(.994,.953,.915))
    # Measure the closed muzzle on the continuous cheek and chin panels.
    # Project the nostrils, lip seam and folds on the skin beneath them,
    # excluding the separate features themselves from the depth sample.
    # Compress the round juvenile throat into a broad lower jaw.
    # Sculpt folds into the actual surface. Do not paint ribs across it.
    X,H,Z=p.v.T*1000
    chin=p.influence("Jaw")*hill(H,390,182)*hill(X,0,298)*hill(Z,731,248)
    crease=H+31*np.cos(X*.012)+8*np.sin(.017*X-.006*H)
    p.v[:,2]+=.001*chin*(-42+10*np.sin(crease*.095)+4*np.sin(crease*.145))
    p.color[:,:3]*=1.-chin[:,None]*np.array([.235,.32,.24])
    pieces=islands(p)
    panels=np.concatenate([m for m in pieces if len(m)>112])
    skin=Foreground(SimpleNamespace(v=p.v,tri=p.tri[np.isin(p.tri[:,0],panels)]))
    for island in pieces:
        vs=p.orig[island]*1000
        if len(vs)==22 and vs[:,2].min()>640 and vs[:,1].max()<392:
            u=vs[:,0]/342.
            p.v[island,0]=.251*u
            p.v[island,1]=.001*(587+6*u*u+(vs[:,1]-362)*.30)
            p.v[island,2]=[.001*(skin(x*1000,y*1000,675)+1.) for x,y in p.v[island,:2]]
        if len(vs)==88 and vs[:,2].min()>700 and vs[:,1].min()>498:
            side=np.sign(vs[:,0].mean())
            xy=p.v[island,:2]*1000
            xy[:,0]=side*156+(xy[:,0]-xy[:,0].mean())*.87
            xy[:,1]=742+(xy[:,1]-xy[:,1].mean())*.89
            deep=(p.v[island,2]-.828)*1000
            p.v[island,:2]=xy*.001
            p.v[island,2]=[.001*(skin(x,y,815)+.68*q-1.7) for (x,y),q in zip(xy,deep)]
        # Keep the original nail bed inside each keratin sheath.
        if len(vs) in (18,19,20) and np.min(abs(vs[:,0]))>360 and np.max(vs[:,1])<175 and (np.min(vs[:,2])>509 or -253<np.min(vs[:,2])<-210):
            p.color[island,:3]*=[.27,.24,.23]
        if (vs[:,1].min()>530 and vs[:,1].max()<635 and abs(vs[:,0]).min()>188 and
                vs[:,2].min()>479 and vs[:,2].max()<556):
            side=np.sign(vs[:,0].mean())
            gaze=p.v[island]-[side*.265,.867,.628]
            p.v[island,0]=side*.252+gaze[:,0]*.815
            p.v[island,1]=.817+gaze[:,1]*.814+abs(gaze[:,0])*.10
            p.v[island,2]=.731+gaze[:,2]*.85-side*gaze[:,0]*.52
            p.color[island,:3]*=[.81,.75,.64]
    # Narrow hinge at the commissure, with ochre scales below. One
    # unbroken line tucked into the muzzle, following the lower jaw.
    border=[]
    for u in np.linspace(-1.,1.,29):
        x=u*255
        y=587+6*u*u+1.7*sin(u*9)
        border.append((x,y,skin(x,y,684)+1-9*abs(u)**6))
    ridge(m.skin,border,[3,7]+[9]*25+[7,3],"422b20","Jaw",.66,.09,8)
    rock=f.add("Basalt scales","bark")
    def shingle(center,span,long,v,bone,tilt=.36):
        x0,y0,z0=center
        sign=1 if x0>=0 else -1
        row=[]
        for j,(a0,b0,c0) in enumerate(((.5,-.21,.54),(.93,.22,.17),(1.,.36,-.34),(.66,.5,-.67),(.08,.44,-.917))):
            strip=[]
            for i in range(10):
                w=tau*i/10.
                k=cos(w)
                dx=k*span*a0
                dy=span*(b0+.34*sin(w))
                dz=c0*long+12*cos(7*w)
                point=(x0+dx+sign*dy*tilt,y0+dy-tilt*dx*sign,z0+dz)
                grain=.81+.14*sin(8*i+3*j)+.13*sin(3*i)-.06*cos(3*dz)
                strip.append(rock.vertex(point,tint(v,grain),bone))
            row.append(strip)
        rock.rows(row,True)
        for ring in (row[0],row[-1][::-1]):
            for i in range(2,len(ring)):
                rock.t.append([ring[0],ring[i-1],ring[i]])
    for s in (1,-1):
        def pair(points):return [(s*x,y,z) for x,y,z in points]
        bone="Head"
        for j in range(5):
            h0=834+75*sin(j*.83)
            z0=690-127*j
            shingle((s*119,h0,z0),137,199,tint("594839",1.+.19*cos(j*3)),bone if j<3 else "Body")
            shingle((s*287,h0-21,z0-116),99+3*j,181,tint("675244",.93+.18*sin(j*5)),bone if j<3 else "Body",.72)
        ridge(rock,pair([(69,781,796),(199,897,723),(319,906,669),(391,843,458),(409,789,324)]),
            [9,39,42,73,9],"544235",bone,.73,.28,7)
        # A padded cheek bridges the edge of the socket to the first
        # armour scale. The eye rim beds into it rather than crossing air.
        m.skin.oval([s*269,664,553],[98,125,141],"754d31",bone,14,9)
        m.skin.oval([s*242,792,673],[92,62,57],"59412d",bone,14,8)
        ridge(rock,pair([(50,771,805),(108,822,801),(184,849,781),(252,858,742),(301,844,683),(336,809,567)]),
              [6,15,24,21,24,8],"584632",bone,.84,.11,8)
        # Dense nasal shield between brow and nostril.
        q=[(s*u,t,skin(s*u,t,780)-6) for u,t in [(34,775),(91,798),(145,783),(186,766),(197,741)]]
        ridge(m.skin,q,[4,17,23,18,4],"745236",bone,.72,.17,7)
        ridge(m.skin,pair([(128,712,771),(258,762,721),(314,732,654),(338,700,487),(347,643,332)]),
            [7,23,30,61,7],"764527",bone,.66,.18,7)
        for j in range(2):
            fold=[]
            for t in np.linspace(0.,1.,14):
                u=s*(t*198+22)
                h0=491-60*j+31*t*t-12*sin(5.12*t+j*2)
                fold.append((u,h0,skin(u,h0,641)-21))
            ridge(m.skin,fold,[2,14,23,29,32,34,35,33,28,26,24,19,12,3],
                  tint("997348",1.-.07*j),"Jaw",.76,.13,8,1)
        for k in range(3):
            for j in range(5):
                h0=881-k*81-j*61
                z0=51-159*j
                shingle((s*(115+113*k),h0,z0),158-13*k,241-j*17,
                     tint("584c42",.86+.13*cos(j*4.5+k*2)),"Body",.26+.33*k)
        for role,z0,yp in (("Fore",327,589),("Hind",-487,454)):
            joint=role+str(s)
            for j in range(3):
                for k in (0,1):
                    shingle((s*(444+j*77),yp-j*103-k*35,z0-j*19-k*154),123,158,
                           tint("6f5441",.88+.19*cos(j*2+k*.7)),joint+"_0",.69+.14*j)
            for j in range(4):
                fore=role=="Fore"
                x0,h0=([(516,121),(630,155),(724,158),(817,161)] if fore else
                       [(430,24),(516,32),(602,43),(684,45)])[j]
                dist=519 if fore else -242
                x1=(x0*.72+(538+j*76)*.28) if fore else x0
                ridge(m.teeth,pair([(x1,h0-4,dist-55),(x0,h0+8,dist),(x0,h0,dist+42),
                                     (x0,h0*.63,dist+77),(x0+6*(j-1),12,dist+106)]),
                       [24,34,29,19,3] if fore else [17,22,19,14,3],"4f4030",joint+"_1",.88,.14,8)
        for j in range(8):
            x0=99-j*8
            z0=-761-j*134
            y0=617-j*68
            shingle((s*x0,y0-55,z0),99-9*j,169-j*9,tint("514337",1.-.05*j),"near",.49)
    f.frame=((0,.517,.062),1.685)

def glass(f):
    """Slender segmented tarsi, a feathered comb, woolly head and
    thorax. Trace the wing nervures ON the existing translucent membrane."""
    m=stock(f)
    p,wing=f.actor.parts
    x,y,z=p.orig.T*1000
    back=ramp((-z-64)/308)
    cheek=hill(y,604,165)*ramp((z-130)/118)
    leg=ramp((457-y)/168)*ramp((abs(x)-157)/73)
    p.v[:,0]+=.001*(.116*x*back+.063*x*cheek+41*leg*np.sign(x))
    p.v[:,1]+=.001*((y-488)*.057*back+26*cheek)
    p.v[:,2]+=.001*(10*back+19*cheek+leg*37)
    tone(p,.92-.16*leg+pores(x,y,z),(.96,.93,.91))
    x,y,z=wing.orig.T*1e3
    # Sweep up the larger forewing. Keep the animated membrane and
    # its translucent double-sided treatment in the native surface.
    arc=ramp((abs(x)-151)/877)
    sweep=ramp((z+186)/263)
    wing.v[:,1]+=.001*(arc*(271*sweep-76*(1-sweep)))
    wing.v[:,2]+=.001*(64*arc*sweep)
    tone(wing,.97+.078*np.cos(.031*x+.033*z)+pores(x,y,z))
    vein=f.add("Wing cells and fringing","hide")
    for s in (-1,1):
        def pair(pts):return [(s*x,y,z) for x,y,z in pts]
        for fore in (True,False):
            bone=("Fore" if fore else "Hind")+"Wing"+str(s)
            v=wing.v[wing.influence(bone)>.51]*np.array([s,1.,1.])*1e3
            triangles=wing.tri[(wing.influence(bone)[wing.tri]>.5).all(1)]
            patch=SimpleNamespace(v=wing.v[:,[0,2,1]]*[s,1.,1.],tri=triangles)
            surface=Foreground(patch)
            def on_wing(x0,u):
                dz=np.abs(v[:,0]-x0)
                pool=v[dz<max(29,dz.min()+21.)]
                z0=(1.-u)*pool[:,2].min()+u*pool[:,2].max()
                h=surface(x0,z0)
                if h<0:
                    z0=.9*z0+.1*pool[:,2].mean()
                    h=surface(x0,z0)
                if h<0:
                    d2=(v[:,0]-x0)**2+(v[:,2]-z0)**2
                    x0,h,z0=v[d2.argmin()]
                return (s*x0,h+1.8,z0)
            tip=1043 if fore else 876
            for j in range(6):
                end=tip-(39 if fore else 66)*(j%2)
                path=[on_wing(131+t*(end-131),.2*j+.073*sin(t*pi*2.17+j*.72)*sin(.628*j)) for t in np.linspace(0,1,17)]
                # Join at the shoulder inboard of the membrane.
                path[0]=(s*101,638,57 if fore else -112)
                r=7.5 if j in (0,5) else 5.8
                ridge(vein,path,[10]+[r]*15+[2],"5f4b32" if j%3==0 else "745a3e",bone,.83,.12,5,1)
            for j in range(4):
                path=[on_wing((451 if fore else 333)+86*j+54*sin(u*pi),.2*(j+u)) for u in np.linspace(0,1,8)]
                ridge(vein,path,3.7,"5c4633",bone,.87,.21,5,1)
        # The old stalks stay in place. Add comb teeth mid-span on both sides.
        for j in range(17):
            u=(j+2)/21.
            form=sin(u*pi)**.77
            for k in (1,-1):
                cx=65+345*u
                cy=719+173*sin(u*1.64)
                cz=272+78*sin(u*1.55)
                feather(m.fur,pair([(cx,cy-5,cz),(cx+19,cy-3,cz+k*38*form),
                      (cx+35,cy-29,cz+k*67*form),(cx+40,cy-55,cz+k*93*form)]),
                       10*form,"735235","Head",.64)
        for j in range(17):
            h0=743+39*cos(2.3*j)
            q=9+j*9
            feather(m.fur,pair([(q*.67,h0-106,234),(q*.9,h0-33,256),
                     (q+17,h0+8,281),(q+50,h0+42,225+21*sin(3.4*j))]),
                     39,tint("ab8965",.75+.22*sin(j*4.17)),"Head",.69)
        for j in range(14):
            z0=166-26*j
            x0=135+42*cos(j*.52)
            feather(m.fur,pair([(64,616,z0),(x0*.74,708,z0-21),(x0,721,z0-71),
                     (x0+53,618+68*sin(j*4),z0-151)]),
                     73,tint("795d45",.83+.18*cos(j*4.37)),"Body",.78)
        for j in range(42):
            u=-201-62*(j//6)
            t=(j%6)*.501+.051*sin(4*j)
            rx=148-2*(j//6)-14*max(0,j//6-4)
            ry=136-4*(j//6)-13*max(0,j//6-4)
            h=403+ry*cos(t)
            xx=rx*sin(t)
            feather(m.fur,pair([(xx*.73,404+.73*ry*cos(t),u+53),
                  (xx, h,u+2),(xx+7*sin(t),h+14*cos(t),u-36),
                  (xx*.97,398+ry*.98*cos(t),u-97+13*sin(j*4.7))]),
                  43,tint("ac8d69",.92+.16*sin(j*4.11)),"Body",.65,(cos(t),-sin(t)*s,0))
        for j in range(6):
            ridge(m.fur,pair([(53,581,294),(89+j*9,527,289-j*13),
                (106+j*8,456,275-j*17),(99+j*11,417+19*cos(j*3),209-14*j)]),
                    [9,36,31,1],tint("745235",.81+.23*cos(2.1*j)),"Head",.69,.34,5)
        ridge(m.skin,pair([(89,563,327),(144,612,322),(177,674,299),(165,724,318),(116,746,345)]),
              [7,24,28,23,6],"423021","Head",.77,.18)
        for j in range(3):
            u=236-j*120
            bone="Leg"+str(s)+"_"+str(j)
            ridge(m.skin,pair([(112,531,u-72),(187,439,u-50),(271,328,u-45),(323,257,u+26)]),
                 [13,24,22,11],"583d29",bone+"_0",.73,.18,5)
            ridge(m.skin,pair([(326,281,u+15),(351,203,u+40),(355,42,u+62),(411,39,u+93)]),
                 [17,21,11,2],"453224",bone+"_1",.78,.21,6)
    path=[]
    for a0 in np.linspace(0,1,25):
        r=63*(1-a0*.91)
        path.append((0,499+r*cos(12*a0),394+r*sin(12*a0)))
    ridge(m.teeth,path,11,"5e4029","Jaw",.82,.16,7,1)
    f.frame=((0,.793,.01),1.49)

def mud_rings(m,p,spans,shade,seed,lip):
    """Find each flank on the actual warped skin. The alternating loose and
    taut creases bend with the segments, rather than a new chain of bones."""
    v=p.v*1000
    for i,z0 in enumerate(spans):
        section=v[np.abs(v[:,2]-z0)<max(36,lip*3.3)]
        if len(section)<8:
            continue
        x,y,z=section.T
        cx=(x.min()+x.max())*.5
        cy=(y.min()+y.max())*.5
        rx=(x.max()-x.min())*.5
        ry=(y.max()-y.min())*.5
        arc=[]
        for t in np.linspace(-2.24,2.24,20):
            b=1.+.02*sin(4*t+.82*i)
            arc.append((cx+rx*b*sin(t),cy+ry*b*cos(t),z0+lip*sin(t*3+i*.73)))
        k=.98+sin(i*2.43+seed)*.17
        ridge(m.skin,arc,[1.4]+[lip*k]*18+[1.4],tint(shade,k),"near",.8,.23,6,1)
        for j in range(3):
            t=1.7*sin(i*7.436+j*1.313)
            r=lip*(.23+.66*sin(i*.561+2.13*j)**2)
            m.skin.oval((cx+rx*sin(t),cy+ry*cos(t),z0+lip*1.47),
                   (r,r*.81,r*.83),tint(shade,.87+.17*sin(t*8)),"near",6,3)

def silt(f):
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1e3
    head=ramp((z-873)/281)
    low=1-ramp((y-60)/165.)
    trunk=hill(z,130,1120.)
    scar=np.sin(.006*z+.022*x)*np.cos(.011*y+.017*z)
    p.v[:,0]+=.001*(x*(-.26*head+.41*trunk)+63*hill(z,-1263,366))
    p.v[:,1]+=.001*(head*(y*.55-38)*ramp(y/111)+36*trunk*ramp(y/122)+(1-low)*scar*5.)
    # The original paddle-like lower lip steps forward of the mouth.
    p.v[:,2]+=.001*(head*(23*hill(x,0,157)-124*(x/478)**2)+14*trunk*scar)
    gums=p.influence("Jaw")*ramp((abs(x)-123)/184)
    p.v[:,0]*=1-.117*gums
    p.v[:,2]-=.116*gums*ramp((z-1343)/179)
    p.v[:,1]+=.018*gums
    tone(p,.91+pores(x,y,z)+.05*scar-.12*trunk,(1.,.887,.807))
    # Follow the plane of the snout instead of wrapping the polar seam over
    # the face. Keep the clay and throat patches within their respective tiles.
    shell=islands(p)
    for index,u0,base,width,pitch in [(1,.125,274,3970,.35),(2,.375,155,3250,.22)]:
        r=shell[index]
        ax,ay,az=p.v[r].T*1000.
        snout=ramp((az-1195)/295)
        if index==1:
            p.v[r,2]+=.001*snout*(51*hill(ay,351,144)-32*(ax/297)**2)
            p.v[r,1]+=.001*snout*(36*hill(ax,0,157)-15)
        else:
            p.v[r,2]-=.001*snout*(9+39*(ax/262)**2)
            p.v[r,1]+=.001*snout*(32*hill(ax,0,114)+12)
        p.uv[r,0]=u0+ax/width
        p.uv[r,1]=.75-(ay-base-pitch*(az-1330))/(2040 if index==1 else 1250)
        assert np.all((p.uv[r,0]>u0-.121)&(p.uv[r,0]<u0+.121)&(p.uv[r,1]>.506)&(p.uv[r,1]<.995))
    # The nose uses the same two dark islands, now inset under the hood.
    for index,side in [(3,1.),(5,-1.)]:
        r=shell[index]
        p.v[r]=(p.v[r]-p.v[r].mean(axis=0))*[.69,.77,.24]+[side*.056,.412,1.606]
    mud_rings(m,p,np.linspace(-1414,912,23),"695b48",3,11.4)
    m.skin.oval([0,329,1510],[233,111,119],"65513d","Head",22,10)
    m.skin.oval([0,172,1515],[258,82,102],"785e44","Jaw",22,10)
    # Loft the flared mouth as two continuous fleshy pads. A recess
    # follows the jaw hinge, meeting a central vertical nose seam.
    for lower in (False,True):
        grid=[]
        levels=([(-13,23),(-8,2),(0,-4),(8,3),(16,9),(30,7),(53,13),(76,19),(100,32),(138,89)] if not lower else
                [(-8,24),(1,5),(14,-7),(31,-10),(43,1),(56,-4),(82,8),(109,37),(120,111)])
        for j,(height,offset) in enumerate(levels):
            row=[]
            for i in range(-20,21):
                t=i/20
                u=abs(t)
                edge=ramp((u-.74)/.26)
                depth=1661.-286.*u**1.91-67*edge-8*hill(t,0,.037)
                mid=231.+30.*hill(t,0,.28)-26.*u+26.*edge
                rise=height*(1.-.39*edge)
                bend=offset*(1.+.46*u)
                if lower:
                    point=(t*(352.-.19*height-7*edge),mid-14.-rise,depth-bend-9*edge)
                    amount=(.42,.63,.94,1.,.86,.95,.88,.81,.61)[j]
                else:
                    point=(t*(352.+.13*height),mid+rise,depth-bend-3*edge)
                    amount=(.54,.78,1.,1.,.86,.97,.91,.85,.91,.79)[j]
                shade=amount*(1.+.079*sin(14*t+j*.12)+.046*sin(16*t-j*.58)-.38*hill(t,0,.048))
                idx=m.skin.vertex(point,tint("836747" if lower else "72583d",shade),"Jaw" if lower else "Head")
                m.skin.uv[idx]=[t*4.65,(-1 if lower else 1)*height/75]
                row.append(idx)
            grid.append(row)
        m.skin.rows(grid,False,not lower)
    for s in (-1,1):
        def side(pts):return [(s*x,y,z) for x,y,z in pts]
        # Nostril cartilage, continuous into the long fold below the brow.
        ridge(m.skin,side([(40,399,1600),(33,420,1607),(49,433,1596),(69,426,1585),
                (83,401,1572),(160,346,1533),(244,310,1470),(333,314,1384),
                (370,302,1287),(391,264,1178)]),
              [5,11,14,21,26,29,26,29,22,5],"69513b","Head",.92,.11,8)
        m.skin.oval((s*54,408,1579),(36,40,32),"594633","Head",14,7)
        for k in range(2):
            ridge(m.skin,side([(83,415+13*k,1552-22*k),(167,433+28*k,1467-33*k),
                    (254,451+27*k,1399-35*k),(316,472+20*k,1305-17*k),(341,429+12*k,1191-35*k),
                    (313,359,1034-41*k)]),
                  [3,14,18,20,21,3],tint("604e3f",1.-.087*k),"Head",.72,.14,7)
        ridge(m.skin,side([(17,397,1584),(19,359,1622),(14,315,1641),(9,280,1661)]),
              [6,22,22,11],"604a37","Head",.72,.17,8)
        ridge(m.skin,side([(0,242,1655),(77,227,1631),(199,205,1542),(288,197,1448),(314,205,1311)]),
                [10,16,15,14,4],"36271b","Jaw",.74,.14,7)
        for j in range(10):
            t=j/10.
            x0=22+284*t
            z0=1624-237*t**1.69
            h=221.-36*t
            ridge(m.teeth,side([(x0,h+41,z0-17),(x0,h+19,z0+4),(x0-6,h-14+6*sin(j*4),z0-4)]),
                 [11,9,1],"b09a6d","Head",.83,.11,5)
        for j in range(23):
            x0=47+j*11
            z0=1576-j*13+46*cos(j*1.33)
            h=391-84*t+14*sin(j*.89)
            r=7+6*cos(j*2.74)
            m.skin.oval((s*x0,h,z0),(r,r*.78,r*.88),tint("6e5636",.9+.21*cos(j*6.61)),"Head",6,4)
    f.frame=((0,.268,.862),1.63)

def knell(f):
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1e3
    collar=ramp((z-579)/105)
    tail=ramp((-z-658)/193)
    roll=hill(z,-201,475)
    wrinkles=np.sin(z*.134+.021*y)*np.sin(.051*x+.016*z)
    p.v[:,0]+=.001*(x*(-.18*collar+.128*roll+.47*tail)+2.1*wrinkles)
    p.v[:,1]+=.001*((y-223)*(.13*collar+.085*roll-.44*tail)-94*tail+wrinkles*3.7+18*ramp((108-y)/76))
    # Recess the original inner pad. The visible aperture stays open
    # under Jaw and its working teeth are attached to the native head.
    p.v[:,2]-=.001*(69*collar*hill(x,0,98)*hill(y,232,81))
    tone(p,.81+pores(x,y,z)+.035*wrinkles,(.92,.851,.83))
    mud_rings(m,p,np.linspace(-709,586,17),"65443d",12,10.)
    for j in [0,1]:
        arc=[]
        for t in np.linspace(0,tau,43):
            arc.append(((203-48*j)*sin(t),220+(165-43*j)*cos(t),746+6*cos(t*9)+16*j))
        ridge(m.skin,arc,34-j*9,"7e5141" if j==0 else "77433b","Head",.93,.21,9,1)
    m.skin.oval((0,224,691),(162,127,53),"261211","Head",24,8)
    for j,n in enumerate([26,21,16]):
        for k in range(n):
            a=tau*(k+.431*j)/n
            x0=sin(a)*(153-36*j)
            y0=cos(a)*(118-27*j)
            h=741+8*cos(19*a)
            ridge(m.teeth,[(x0,224+y0,h+3),(x0*.891,224+y0*.89,h+26),
                    (x0*.71,224+y0*.71,h+29),(x0*.57,224+y0*.57,h+12)],
                  [12-j,11-j,7-j,1],tint("c9aa81",.81-.11*j+.14*cos(k*7)),
                  "Head",.71,.16,5,1)
    for j in range(49):
        a=j*tau/49.
        ridge(m.skin,[(sin(a)*217,222+181*cos(a),739),(sin(a)*201,222+163*cos(a),777),
            (sin(a)*182,222+138*cos(a),785),(sin(a)*151,222+115*cos(a),764)],
            [4,11,9,4],tint("855447",.85+.18*cos(j*2.55)),"Head",.72,.17,5)
    for j in range(3):
        r=191-12*j
        ridge(m.skin,[(r*sin(a)-34,62+j*21+5*cos(3*a),-836+r*.73*cos(a)) for a in np.linspace(0,tau,22)],
              24-j*3,tint("79534a",.76+j*.09),"Segment5",.79,.23,6,1)
    f.frame=((0,.257,.36),1.132)

def ferryman(f):
    """A millstone of a crab. Slate-blue plates with mussel shells at the
    rims, unmistakable shovel feet and a proper pair of opposing chelae."""
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1000
    shell=hill(z,-216,776)*ramp((y-329)/324)*ramp((809-abs(x))/244)
    fringe=hill(y,499,181)*ramp((727-abs(x))/138.)
    claws=ramp((z-682)/222)*ramp((637-y)/181.)
    p.v[:,0]+=.001*x*(.131*shell+.05*fringe-.062*claws)
    p.v[:,1]+=.001*(63*shell+28*fringe+(y-247)*.34*claws)
    p.v[:,2]+=.001*(53*shell-21*claws)
    for j in ((1,0),(1,1),(1,2),(-1,0),(-1,1),(-1,2)):
        t=p.influence("Leg"+str(j[0])+"_"+str(j[1])+"_1")
        pad=t*ramp((154-y)/84)
        p.v[:,0]-=.001*(x-j[0]*1001)*.38*pad
        p.v[:,1]+=.001*pad*(97-y*.43)
        p.v[:,2]+=.001*t*ramp((y-290)/118)*14
    for ids in islands(p):
        vs=p.orig[ids]*1000
        if vs[:,1].min()>554 and vs[:,1].max()<668 and vs[:,2].min()>623 and vs[:,2].max()<684:
            p.v[ids,2]+=.049
            p.v[ids,1]-=.028
    tone(p,.8+pores(x,y,z)-.17*fringe+.1*shell,(.97,.92,.89))
    carapace=f.add("Mussel shell, carapace and paddles","horn")
    m.skin.oval([0,572,560],[339,137,132],"4f3d2a","Head",22,9)
    m.skin.oval([0,493,523],[302,116,148],"50402d","Head",20,7)
    for k in range(6):
        arc=[]
        for t in np.linspace(-1,1,19):
            z0=601-237*k-217*t*t
            arc.append(((612+101*sin(k*.88))*t,672-155*t*t+221*sin(k*.81),z0))
        ridge(carapace,arc,[9]+[43]*17+[9],tint("524938",.91+.097*cos(k*5)),"Body",.68,.23,6,1)
    for s in (-1,1):
        def pair(pts):return [(s*x,y,z) for x,y,z in pts]
        for j in range(5):
            z0=569-j*210
            h0=(676,844,932,873,679)[j]
            ridge(carapace,pair([(4,h0-51,z0),(197,h0-7,z0-32),(399,h0-51,z0-51),
                    (592,h0-157,z0-147),(684,h0-215,z0-249)]),
                 [81,138,141,121,5],tint("60594c",1.-.05*j),"Body",.48,.28,8)
        for j in range(8):
            t=j/7.
            feather(carapace,pair([(488,583,496-171*j),(609,668,429-157*j),
                    (677,571,342-163*j),(727,446,239-145*j)]),
                    122-12*t,tint("645843",.89+.19*cos(j*4)),"Body",.61,(0,0,1))
        m.skin.oval([s*231,607,635],[98,72,77],"4f4439","Head",14,7)
        ridge(m.skin,pair([(0,648,664),(80,672,687),(175,688,685),
                (281,679,669),(355,604,622)]),[31,41,42,32,16],"67503a","Head",.76)
        ridge(m.skin,pair([(0,541,699),(111,532,693),(215,519,690),
                (291,538,674),(374,512,611)]),[34,44,46,32,12],"6b5133","Head",.82)
        for j in range(3):
            ridge(m.teeth,pair([(63+j*72,492,668),(74+j*57,423,722),(53+j*61,347,698),(22+j*51,286,645)]),
                   [19,44,34,5],tint("705640",1.-.071*j),"Head",.86,.23,6)
        for j in range(11):
            t=j/10.
            r=13+19*cos(j*2.62)**2
            pt=(s*(259+336*t),638-64*t,612-90*t)
            m.skin.oval(pt,(r,r*.91,r*1.16),tint("9e8866",1+.15*sin(j*4)),"Body",7,5)
        claw="ClawArm"+str(s)+"_1"
        ridge(carapace,pair([(506,283,934),(531,332,1100),(508,297,1231),
                    (463,187,1341),(350,119,1438),(239,105,1461)]),
               [111,129,104,65,31,2],"584b37",claw,.84,.28,8)
        ridge(carapace,pair([(453,201,982),(387,216,1064),(334,197,1215),(315,155,1335),(282,153,1408)]),
               [93,116,94,51,3],"826b46",claw,.86,.23,7)
        for j in range(3):
            z0=1078-112*j
            ridge(carapace,pair([(409,349,z0),(501,415,z0+12),(572,383,z0+37),(631,302,z0+83)]),
                  [17,51,52,4],tint("766346",1.-.11*j),claw,.77,.2,6)
        for j,(knee,end) in enumerate([(729,1059),(274,432),(-176,-313)]):
            foot="Leg"+str(s)+"_"+str(j)+"_1"
            ridge(carapace,pair([(584,527,knee),(754,455,.69*knee+.31*end),(887,262,.22*knee+.78*end),
                   (988,107,end)]),[83,112,72,38],tint("685c49",.9+.063*j),foot,.73,.24,9)
            for k in range(-2,3):
                ridge(carapace,pair([(915,241,end-24),(974,149,end+34*k),(1047,66,end+58*k),
                   (1141-19*k*k,-13,end+73*k)]),[36,48,39,10],tint("756344",.88+.09*cos(k*2)),
                    foot,.6,.21,7)
            for k in range(4):
                u=k*31
                ridge(m.skin,pair([(614+u,577-u*.43,knee+19),(648+u,521-u*.53,knee+72),
                     (683+u,449-u*.69,knee+112),(715+u,316-67*sin(j*2.13+k),knee+85)]),
                    [7,18,17,2],tint("64592a",.87+.12*sin(j*4+k)),foot,.65,.28,6)
    f.frame=((0,.52,.14),2.85)

def shroud(f):
    """A sand-coloured ray in its own surf. The soft leading edge turns
    into a paper-thin trailing edge. Keep the swimmer's unbarbed tail."""
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1000
    a=abs(x)
    fin=ramp((a-203)/632)
    core=hill(z,-14,741)*ramp((568-a)/274.)
    edge=ramp((a-742)/619.)
    tail=ramp((-z-910)/708)
    # Swept manta planform on the same articulated fins. Small variations
    # along the leading edge, no animated displacement against the fin bones.
    p.v[:,0]+=.001*(x*(.064*fin+.28*core)+137*np.sin((z+1298)*.0031)*tail)
    p.v[:,1]+=.001*(85*fin+107*edge+41*edge*np.sin(.015*z)+
                    22*tail*np.cos(.009*z)-.29*core*(y-158))
    p.v[:,2]+=.001*(z*.56*fin-162*edge)
    speckle=(np.sin(x*.089+z*.184)+np.sin(.13*x-.042*z)+np.sin(.041*x+.037*z))
    tone(p,.79-.17*core-.21*ramp((speckle-.63)/1.03)+pores(x,y,z)*.57,(1.,.82,.77))
    # Sample the ventral and dorsal surfaces in plan. The spots are small
    # flush discs shared by one skinned material, not separate draw calls.
    surface=Foreground(SimpleNamespace(v=p.v[:,[0,2,1]],tri=p.tri))
    back=p.v[:,[0,2,1]].copy();back[:,2]*=-1
    under=Foreground(SimpleNamespace(v=back,tri=p.tri))
    for s in (-1,1):
        def pair(pts):return [(s*x,y,z) for x,y,z in pts]
        for j in range(84):
            x0=s*(135+1197*((j*.75487766)%1))
            z0=-784+1556*((j*.5698402)%1)
            h=surface(x0,z0,0.)
            if h<34:continue
            r=(9+22*sin(j*27.56)**4)*(1.-.22*abs(x0)/1381)
            m.skin.oval((x0,h-2,z0),(r,6.2,r*.88),tint("554535",.87+.27*cos(j*3.71)),"near",6,3)
        for k in range(5):
            arc=[]
            for j in range(7):
                xp=s*(106+j*32)
                zp=516-78*k-13*j
                low=-under(xp,zp,-92)
                arc.append((xp,low-4,zp))
            ridge(m.skin,arc,[4,12,14,13,12,9,4],"5a422e","near",.66,.13,6,1)
        for k in range(4):
            xp=166+19*k
            arc=[]
            for j in range(8):
                x0=s*(xp+76*j+7*k)
                z0=674-45*j-48*k
                h=surface(x0,z0,0.)
                if h>0:arc.append((x0,h-3,z0))
            if len(arc)>2:ridge(m.skin,arc,8,"746244","near",.81,.23,5,1)
        # Bony orbit and raised spiracle. No extra eyes painted onto the fin.
        x0=s*268
        cy=surface(x0,539,329)
        m.skin.oval((x0,cy-7,539),(81,43,67),"705436","near",13,7)
        m.eye.oval((x0,cy+11,554),(52,39,50),"38240f","near",13,7)
        m.eye.oval((x0,cy+35,569),(37,21,29),"a47231","near",11,7)
        m.eye.oval((x0,cy+51,578),(27,8,14),"16100a","near",9,5)
        m.eye.oval((x0-11,cy+57,579),(8,3,6),"ede0bd","near",6,4)
        ridge(m.skin,pair([(121,124,756),(82,137,821),(19,151,854),(0,173,861)]),
           [17,29,24,19],"ad8e67","Jaw",.67,.09,7)
    f.frame=((0,.309,-.03),3.386)

def weaver(f):
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1000
    a=abs(x)
    flank=hill(z,-575,558)*ramp((541-a)/114)
    face=hill(z,469,313)*ramp((366-a)/99)
    p.v[:,0]+=.001*x*(flank*.086+face*.057)
    p.v[:,1]+=.001*(flank*(207+.17*(y-600))+face*28)
    p.v[:,2]-=.001*flank*58
    # All eight eyes were inside the head behind the former fang plate.
    # Move each ocular island to the same raised carapace, keeping Head.
    for ids in islands(p):
        v=p.orig[ids]*1e3
        if not (len(ids)>16 and v[:,1].min()>400 and v[:,2].min()>525 and v[:,2].max()<626):continue
        c=v.mean(0)
        top=c[1]>520
        s=1 if c[0]>0 else -1
        outer=abs(c[0])>102
        mid=np.array([s*(130 if outer else 55), (568 if top else 465)+(17 if outer else 0), (556 if top else 592)])
        point=[s*(136 if outer else 52), (608 if top else 528)+(13 if outer else 0), (643 if top else 701)-(38 if outer else 0)]
        p.v[ids]=.001*((v-mid)*[.8,.88,1.24]+point)
    tone(p,.74+pores(x,y,z)*1.46+.08*np.sin(.021*z+.017*y)-.13*face,(.94,.88,.85))
    # Vary the spread from front to back. Every joint and bristle follows
    # the actual rest transform of one of four separate leg pairs.
    coat=f.add("Abdominal bands and velvet","hair")
    for s in (-1,1):
        def pair(seq):return [(s*x,y,z) for x,y,z in seq]
        for j,(kz,tz) in enumerate(zip((730,276,-178,-632),(1011,430,-310,-1050))):
            bone="Leg"+str(s)+"_"+str(j)
            leg=np.maximum(p.influence(bone+"_0"),p.influence(bone+"_1"))
            mask=ramp((a-247)/355)*(leg>.25)
            kx=(534,683,822,657)[j]
            tx=(991,1299,1366,1049)[j]
            ky=(852,1094,1235,1071)[j]
            u=ramp((a-585)/612)
            p.v[:,0]+=.001*s*mask*((kx-600)*(1-u)+(tx-1200)*u)
            p.v[:,1]+=.001*mask*((ky-1001)*(1-u)-67*u)
            k=(kx,ky,kz)
            t=(tx,33,tz)
            bend=(.38*kx+.62*tx,.382*ky+24,.41*kz+.59*tz)
            ridge(m.skin,pair([(213,473,334-178*j),(394,621+38*j,445-209*j),
                   (kx-82,ky-92,kz-41),k]),[63,77,51,36],"4e3728",bone+"_0",.87,.25,7)
            ridge(m.skin,pair([k,(kx*.78+tx*.22,ky*.792,kz*.79+tz*.21),bend,
                     (tx*.963,139,tz*.95),t]),[54,49,46,22,5],"443124",bone+"_1",.79,.26,8)
            m.skin.oval((s*kx,ky,kz),(71,59,73),"674a30",bone+"_1",9,6)
            for i in range(11):
                u=.077*i
                cx=kx+u*(tx-kx)
                cy=ky+u*(33-ky)
                cz=kz+u*(tz-kz)
                q=cos(j*2.026+i*4.19)
                ridge(coat,pair([(cx-11,cy,cz),(cx+28,cy+8,cz+31*q),
                       (cx+57,cy+35,cz+52*q),(cx+73+22*q,cy+57,cz+79*q)]),
                    [7,11,5,1],tint("694731",.79+.26*q),bone+"_1",.69,.36,4,1)
        # Bristled chelicerae over the animated jaw. Two dark polished fangs.
        ridge(m.fur,pair([(96,456,583),(127,413,683),(145,358,721),(141,257,729),(102,202,752)]),
             [49,86,97,67,8],"4f3320","Jaw",.82,.28,9)
        ridge(m.teeth,pair([(141,338,706),(133,266,782),(91,198,813),(61,179,766)]),
             [45,42,24,1],"241916","Jaw",.72,.15,7)
        for j in range(6):
            u=72+j*25
            ridge(coat,pair([(u,436,659),(u+15,396,735),(u+11,317,786),(u+9,258+61*sin(j*3.5),766)]),
              [16,26,18,1],tint("533426",.88+.17*cos(j*3.87)),"Jaw",.65,.31,5)
        ridge(m.skin,pair([(0,661,487),(109,678,495),(205,617,516),(241,552,547),(276,456,506)]),
                [34,48,41,36,13],"664d34","Head",.7,.28)
        # Spinnerets sit low, well away from the raised leg joints.
        ridge(m.skin,pair([(79,618,-900),(86,623,-985),(91,602,-1106),(102,544,-1176)]),
                 [84,68,46,19],"4e3628","Body",.84,.22,7)
    dome=Foreground(SimpleNamespace(v=p.v[:,[0,2,1]],tri=p.tri))
    for j in range(7):
        width=434-14*j-6*j*j
        pts=[]
        for t in np.linspace(-1,1,17):
            x0=t*width
            z0=-113-119*j-121*abs(t)
            h=dome(x0,z0,0)
            if h>520:pts.append((x0,h-13,z0))
        if len(pts)>=5:
            ridge(coat,pts,[11]+[34]*(len(pts)-2)+[8],tint("aa8860" if j%2 else "452f21",
                    .82+.1*sin(j*2.56)),"Body",.59,.27,6,1)
    f.frame=((0,.751,.066),2.76)

def ink(f):
    """The archive scavenger wears its shell over the eyes. Feelers and
    ink brushes do the work. Leave each foot and feeler rooted on its rig."""
    m=stock(f)
    plate=f.add("Brown-black elytra","horn")
    p=m.body
    x,y,z=p.orig.T*1000
    a=abs(x)
    wing=ramp((265-a)/74)*hill(z,-64,471)*ramp((y-78)/204)
    limb=ramp((a-266)/141)
    p.v[:,0]+=.001*(.24*x*wing-.12*x*limb)
    p.v[:,1]+=.001*(.11*y*wing+13*ramp((64-y)/46))
    p.v[:,2]+=.001*(26*wing-14*limb)
    tone(p,.72+pores(x,y,z)-.16*wing,(1.,.87,.78))
    for s in [1,-1]:
        def pair(seq):return [(s*x,y,z) for x,y,z in seq]
        # The broad forward flange roots into the crown behind the muzzle.
        ridge(plate,pair([(0,329,286),(91,351,261),(166,332,214),(236,253,184)]),
              [71,79,65,31],"483629","Head",.84,.17,8)
        # Ribbed keel on two sweeping elytra. Quad strips bend down
        # the sides so the old shell remains visible underneath.
        for j in range(4):
            z0=229-169*j
            w=(219,292,277,241)[j]
            h=(451,557,549,482)[j]
            plate_rows=[]
            for k in range(7):
                row=[]
                t=k/6
                for i in range(12):
                    u=i/11*pi*.54
                    x0=s*(7+w*sin(u))*(.9+.12*sin(pi*t))
                    h0=h+48*cos(u)-239*(1-cos(u))+58*sin(t*pi)-31*t+8*cos(5*u+t)
                    z1=z0+99-241*t-76*sin(u)-39*(i/11)**2
                    if j==0:
                        h0-=109*(1.-t)
                    h0-=19.+.17*(j==0)*(h0-320.)
                    row.append(plate.vertex((x0,h0,z1),tint("695446",.74+.18*cos(i*1.36+k)+.25*(k in [0,6])),"Body"))
                plate_rows.append(row)
            plate.rows(plate_rows,False,s>0)
            for skirt in (plate_rows[0],plate_rows[-1]):
                lip=[plate.vertex(np.asarray(plate.v[i])*[.94,1.,1.]-[0,38,0],"463527","Body") for i in skirt]
                plate.rows([skirt,lip],False,(s>0)==(skirt is plate_rows[0]))
            ridge(m.skin,pair([(0,h+57,z0+84),(71,h+65,z0+29),(w*.68,h-8,z0-17),
                      (w,h-172,z0-91),(w*.96,h-219,z0-146)]),
                  [7,11,12,11,3],"856745","Body",.62,n=6)
        ridge(plate,pair([(0,363,291),(71,383,293),(133,351,291),(183,305,266),(195,231,238)]),
              [53,56,67,53,19],"524239","Head",.74,.19,7)
        for j in range(7):
            u=49+13*j
            ridge(m.fur,pair([(u,181,292),(u+14,164,357),(u+8,117,414),(u+17,71+22*sin(j*5),434)]),
              [13,25,19,2],tint("9e835d",.92+.19*cos(j*3.76)),"Jaw",.71,.31,6)
        # Wrap the long extant sensilla in overlapping articulated rings.
        shaft=p.v[(p.influence("Head")>.44)&(s*p.v[:,0]>.065)&(p.v[:,2]>.367)]*1e3
        tip=[]
        for z0 in range(387,769,32):
            a0=shaft[abs(shaft[:,2]-z0)<29]
            if len(a0):tip.append(a0.mean(0))
        if len(tip)>2:
            ridge(m.skin,tip,np.linspace(17,6,len(tip)),"473022","Head",.82,.17,7)
            for i,pt in enumerate(tip[1:-1:2]):
                r=18-i*2
                m.skin.oval(pt,(r,r,9),"77513a","Head",7,4)
        for j,(kz,tz) in enumerate(zip((402,151,-98),(632,235,-175))):
            bone="Leg"+str(s)+"_"+str(j)
            ridge(m.skin,pair([(128,238,189-119*j),(224,266,234-138*j),(293,291,kz)]),
                 [41,49,44],"4b372c",bone+"_0",.81,.21,7)
            ridge(plate,pair([(293,300,kz),(342,234,kz*.78+tz*.22),(412,144,kz*.32+tz*.68),
                  (467,84,tz),(492,34,tz+5)]),[45,62,47,56,29],"5c4935",bone+"_1",.87,.2,7)
            for k in range(-1,2):
                ridge(m.teeth,pair([(458,77,tz+19*k),(486,46,tz+42*k),(512,23,tz+49*k),(553,12,tz+57*k)]),
                    [19,21,16,2],"846444",bone+"_1",.82,n=6)
    f.frame=((0,.327,.007),1.55)

def choir(f):
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1000
    pouch=ramp((y-560)/142)*ramp((-z+71)/98)*ramp((481-abs(x))/127)
    dewlap=hill(y,316,218)*hill(z,377,254)
    face=ramp((z-371)/199)*ramp((y-383)/108)*ramp((446-abs(x))/129)
    crouch=hill(abs(x),560,178)*ramp((y-51)/114)
    p.v[:,0]+=.001*x*(.07*dewlap-.081*pouch-.02*crouch-.093*face)
    p.v[:,1]+=.001*(57*dewlap+116*pouch*hill(x,0,180)-38*crouch+39*face)
    p.v[:,2]+=.001*(34*face+48*dewlap+12*crouch)
    # The original sacs now pulse behind three fans of pale rays. Follow
    # the posed lobe even when the routine interrupts an inflation.
    tone(p,.89+pores(x,y,z)-.13*crouch-.06*pouch,(.94,.823,.761))
    for j in range(3):
        bone="AirSac"+str(j)
        vs=p.v[p.influence(bone)>.4]*1e3
        bas=710 if j==1 else 632
        top=vs[:,1].max()
        centre=np.median(vs[:,0])
        for i in range(12):
            a=i*tau/12
            knots=[]
            for u in (.0,.23,.54,.73,.864,.951):
                h=bas+u*(top-bas)
                sl=vs[abs(vs[:,1]-h)<42]
                if len(sl):
                    d=np.cos(a)*(sl[:,0]-centre)+np.sin(a)*(sl[:,2]+212)
                    edge=sl[d>d.max()-17].mean(0)
                    knots.append((edge[0],h,edge[2]))
            if len(knots)==6:
                ridge(m.skin,knots,[7,11,9,8,5,1],tint("aa8855",.84+.13*cos(2*i)),bone,.69,.23,5)
    depth=Foreground(p)
    for j in range(4):
        pts=[]
        for t in np.linspace(-1,1,29):
            x0=t*354
            y0=449-46*j-74*t*t
            pts.append((x0,y0,depth(x0,y0,438)-17))
        ridge(m.skin,pts,[3,8]+[23-j*2]*25+[8,3],tint("937345",.88+.095*j),"Head" if j==0 else "Jaw",.65,.27,7,1)
    for s in (-1,1):
        def pair(seq):return [(s*x,y,z) for x,y,z in seq]
        head="Head"
        ridge(m.skin,pair([(52,686,683),(163,712,646),(229,737,592),(315,746,512),
               (372,719,469),(391,663,388)]),[11,56,69,47,53,18],"594922",head,.76,.23,8)
        ridge(m.skin,pair([(208,641,647),(263,616,617),(329,622,580),(377,652,513),
                (391,677,478)]),[8,32,34,33,12],"866236",head,.72,.26,8)
        m.eye.oval((s*316,682,583),(48,43,24),"945827",head,12,7)
        m.eye.oval((s*316,683,605),(41,9,9),"241609",head,11,6)
        m.eye.oval((s*307,692,611),(8,8,4),"eed1a2",head,7,4)
        # Upper lip and free throat are not one rigid piece.
        ridge(m.skin,pair([(126,696,119),(202,741,11),(334,682,-24),(416,599,-194),
                   (392,586,-363),(271,527,-498),(93,534,-592)]),[13,31,39,43,41,21,5],"5a4325","Body",.71,.24,6)
        for j in range(85):
            x0=82+309*((.61807*j)%1.)
            h0=401+261*((.421337*j+.151*s)%1.)
            if h0>583 and x0>210:continue
            z0=depth(s*x0,h0,0.)
            if z0<390:continue
            r=6+10*sin(5.11*j)**2
            m.skin.oval((s*x0,h0,z0-4),(r,.87*r,.64*r),tint("776134",.76+.23*cos(j*3.92)),head,6,4)
        for j in range(4):
            ridge(m.skin,pair([(428+j*25,319,337-j*36),(503+j*28,254,319-j*31),
               (498+j*32,117,314-j*37),(490+j*33,71,338-j*41)]),[19,36,26,7],
                 tint("6a5429",.84+.14*cos(j*3.66)),"Fore"+str(s)+"_1",.8,.24)
        for hand in (True,False):
            bone=("Fore"+str(s)+"_1") if hand else ("Hind"+str(s)+"_2")
            foot=p.v[p.influence(bone)>.52]*1e3
            pad=foot[foot[:,1]<67]
            if not len(pad):continue
            cx,_,cz=pad.mean(0)
            z0=pad[:,2].max()
            for k in range(-2,3):
                tip=[cx+s*k*63,20,z0+56-24*abs(k)]
                ridge(m.skin,[[cx,65,cz],[cx+s*k*44,46,z0-59],[cx+s*k*46,32,z0-21],tip],
                      [25,22,17,13],"6f562c",bone,.76,.22,6)
                m.skin.oval(tip,(27,15,34),"735729",bone,7,4)
    f.frame=((0,.543,.093),1.91)

def cairn(f):
    m=stock(f)
    p=m.body
    x,y,z=p.orig.T*1000
    summit=ramp((y-455)/714)*ramp((881-z)/525)
    shell=ramp((y-284)/341)*ramp((966-z)/317)
    sensor=ramp((y-623)/242)*ramp((z-937)/144)
    crust=np.cos(z*.051+x*.012)*np.sin(y*.023+z*.007)
    p.v[:,0]+=.001*(x*.063*shell+31*crust*shell)
    p.v[:,1]+=.001*(summit*62+sensor*99+14*crust*shell)
    p.v[:,2]+=.001*(43*shell+23*sensor)
    tone(p,.84+.13*crust-.16*hill(z,1042,362)+pores(x,y,z),(.94,.871,.77))
    # The old cream-coloured snout and nine pale detached toe pieces
    # interrupt the gliding edge. Sink the snout into the new soft lip
    # and bring each toe back into the underside of the mantle.
    for ids in islands(p):
        src=p.orig[ids]*1e3
        if len(ids)==434 and src[:,2].min()>1300:
            p.v[ids,2]-=.198
            p.v[ids,1]-=.036
        if src[:,1].max()<166 and src[:,2].min()>1212:
            p.v[ids,2]-=.111
            p.v[ids,1]+=.047
    stone=f.add("Flakes of schist and calcified whorls","bark")
    body="Body"
    depth=Foreground(p)
    for j in range(2):
        pts=[]
        for t in np.linspace(-1,1,17):
            x0=215*t
            h0=349+58*j-37*t*t
            pts.append((x0,h0,depth(x0,h0,1234)+6))
        ridge(m.skin,pts,[9]+[39]*15+[8],"493524" if j else "654d37","Jaw",.74,.23,7)
    for s in (-1,1):
        def pair(seq):return [(s*x,y,z) for x,y,z in seq]
        # Broad mantle skirt has soft corrugations against the road. The
        # skirt follows the asymmetric footprint of the native body.
        for j in range(2):
            edge=[]
            for t in np.linspace(0,pi,33):
                u=707+18*cos(19*t+.3*j)+22*sin(5*t)
                q=sin(t)
                edge.append((s*u*q+12*sin(9*t),83+48*j+12*cos(8*t+j),
                    -104+(1603-24*j)*cos(t)+22*cos(15*t)))
            ridge(m.skin,edge,54-j*6,tint("614b36",.97-j*.14),body,.69,.23,7,1)
        # Fine striations along the lower foot and pebbled dorsal ridges.
        for j in range(25):
            t=pi*(j+.3)/25
            xp=sin(t)*710
            zp=cos(t)*1607-102
            ridge(m.skin,pair([(xp*.92,177,zp*.94),(xp*.98,135,zp),(xp+18,82,zp+8*cos(t)),
                 (xp+12,44,zp+23*cos(t))]),[7,21,19,4],tint("756044",.88+.16*cos(j*4.62)),body,.69,.26,6)
        for j in range(68):
            xp=11+317*((j*.64523)%1)
            h=445+321*((j*.224718+.173*s)%1)
            if xp>191 and h>599:continue
            zp=depth(s*xp,h,0.)
            if zp<942:continue
            r=14+13*sin(.713*j)**2
            m.skin.oval((s*xp,h,zp-7),(r,.91*r,.74*r),tint("4a3929",.93+.16*cos(j*2.67)),
                    "Head",6,4)
        # A logarithmic inner coil over the old high-vaulted shell.
        for j in range(3):
            pts=[]
            radii=[]
            for u in np.linspace(.23,2.31*tau,66):
                r=36+45*u
                a=u+.14
                b0=-507+r*1.21*cos(a)
                h0=1091+r*sin(a)
                pts.append((s*(743-.00045*r*r+23*sin(7*a)+5*j),
                    h0+(j-1)*48*sin(a),b0+(j-1)*58*cos(a)))
                radii.append((26+u*5.42)*(1+.08*sin(u*5)))
            ridge(stone,pts,radii,tint("826748",.76+.145*j),body,.86,.28,8,1)
        for j,(z0,w,h,rise) in enumerate([(487,416,1263,287),(258,539,1476,432),
                     (-65,599,1645,413),(-303,541,1776,431),(-572,490,1862,332),
                     (-796,449,1844,253),(-1012,378,1609,241),(-1167,336,1406,289)]):
            for k in range(7):
                u=k/6
                a=cos(j*6.13+3*k+.63*s)
                y0=h-rise*u*u
                x0=w*u
                b0=z0+61*a
                # Split stone faces with overlapping jagged edges. These are
                # strata on one load bearing shell rather than floating cairns.
                feather(stone,pair([(x0*.87,y0-139,b0-133),(x0,y0-38,b0-26),
                     (x0+39,y0-85+46*a,b0+89),(x0+76,y0-148+54*a,b0+191+64*a)]),
                     103+21*cos(2.11*k),tint("806d57",.88+.21*a),body,.51)
        for j in range(16):
            u=j/15
            t=u*tau
            x0=664-118*cos(t*3)
            h=1067+633*cos(t)
            b0=-412+818*sin(t)
            feather(stone,pair([(432,h-54,b0-161),(x0-91,h,b0-43),(x0,h-53,b0+97),
                  (x0+46,h-136,b0+233)]),148,tint("7a674d",.92+.19*sin(4.87*j)),
                    body,.46,(0,1,0))
        for j in range(39):
            a0=j*2.347
            x0=593+42*cos(7*a0)
            h=1067+583*cos(a0)
            b0=-464+683*sin(a0)
            r=27+22*sin(j*5)**2
            m.skin.oval((s*x0,h,b0),(r*1.35,r,r*1.28),tint("766c32",.79+.13*cos(a0*3)),body,6,4)
        # Socket roots, cornea, tactile lower feelers and dark pebbled skin.
        eyestalk="EyeStalk"+str(s)
        ridge(m.skin,pair([(154,681,1087),(254,833,1217),(379,1006,1348),(459,1082,1386)]),
                 [94,54,33,18],"594533",eyestalk,.87,.21,8)
        m.eye.oval((s*459,1091,1385),(38,39,42),"34291e",eyestalk,11,6)
        m.eye.oval((s*454,1099,1415),(28,29,17),"201912",eyestalk,10,5)
        m.eye.oval((s*447,1112,1431),(9,8,6),"dfc9a5",eyestalk,6,4)
        ridge(m.skin,pair([(21,373,1394),(114,393,1383),(211,437,1290),(326,469,1110)]),
                [35,61,68,16],"62482f","Head",.71,.29,7)
        for j in range(3):
            ridge(m.skin,pair([(160,483+76*j,1211-71*j),(235,522+71*j,1211-62*j),
                    (298,533+71*j,1170-61*j),(366,394+72*j,1045-76*j),
                    (457,391+68*j,818-51*j)]),
                   [6,36,46,38,6],tint("56422e",.89+.12*sin(j*5)),"near",.61,.24,7)
    f.frame=((0,1.032,-.19),3.93)

def design(f):
    {"M01":ghoul,"M15":choir,"M17":cairn,"M14":weaver,"M16":ink,"M10":ferryman,"M18":shroud,"M09":silt,"M12":knell,"M11":glass,"M13":coalback,"M07":drake,"M08":stag,"M06":split_oak,"M04":grave,"M05":burden,"M03":wretch,"M19":raider,"M20":brute,"M02":stalker}[f.actor.id](f)
