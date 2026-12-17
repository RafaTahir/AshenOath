"""Cut the two country coats over the existing shared Peasant rig."""
from court import *

def collar(m,s,rows,color,lining):
    grid=[]
    for i,(x,y,z,u,v,t) in enumerate(rows):
        a=np.array([x*s,y,z])
        b=np.array([u*s,v,t])
        ring=[]
        for w in (0,.055,.24,.84,.99,1):
            brightness=[.72,1.12,.93,.98,1.16,.59][len(ring)]
            pt=a+(b-a)*float(w)
            normal=np.array([.21*s,.4,1.])
            if abs(x)>110 and pt[1]>1030 and pt[2]>-10:
                pt[2]+=17*ramp((1510-pt[1])/75)+6
                pt[1]+=9*ramp((pt[1]-1444)/94)
            pt+=normal*(7*sin(w*pi)+.75*cos(12*w))
            ring.append(m.vertex(pt,tint(lining if w<.06 or w>.97 else color,brightness),
                                 "near"))
        grid.append(ring)
    m.rows(grid,False,s==1)

def bias(f,materials,span,tinting,ident):
    # Front fastenings follow the trapezius and the shirt bib. The back
    # fold is one continuous loop. It is not an independent weapon socket.
    leather,metal=materials
    l=span
    path=np.array([(166,1020,83),(141,1099,131),(80,1217,157),
                   (9,1327,127),(-55,1430,135),(-119,1509,92),
                   (-136,1577,9),(-141,1569,-86),(-131,1517,-140),
                   (-82,1435,-180),(4,1288,-169),(88,1171,-155),(164,1047,-111)],float)
    path[:,0]*=l
    if ident=="Rook":
        path[:,2]+=np.array([15,10,14,15,20,22,11,-9,-16,-3,10,6,4])
    path[6:8,1]+=8
    roll_edge(leather,path,16,tinting)
    for j in [-1.,1.]:
        edge=path.copy()
        edge[:,0]+=13*j
        edge[:,2]+=np.array([4,4,5,5,5,6,4,-3,-3,-5,-4,-3,-4])
        roll_edge(leather,edge,1.35,"ad875b",depth=.88)
    buckle(metal,l*139,1102,144 if ident=="Rook" else 137,20,17,"b29669","near",3.6)
    # Aged oiled boots with two overlapping shaft wraps. Existing sole and
    # shoe fit, Toma's trouser layer and Rook's later repair remain intact.
    for s in (-1.,1.):
        for j in (0,1):
            roll_edge(leather,[(s*89.+50*sin(a),218+43*j+(.5-j)*cos(a+1)*71,65*cos(a)-65) for a in np.linspace(.0,tau,22)],
                [6.5]*22,'795339' if j else '533623','near',(0,1,0),.48)
    leather.band([(982,170,144,-25),(991,177,152,-25),(1035,174,151,-21),(1043,168,145,-21)],
              '573d2c','near',26,shade=lambda a,w,c:tint(c,.8+.16*sin(pi*w)+.04*sin(4*a)),
              contour=lambda p,a,w:p+np.array([0,-18*cos(a)+l*9*sin(a),6*cos(a)]))
    buckle(metal,l*18,993,139,28,20,'b8975f','near',4.,10)

def narrow_coat(b,fronts,shade,shirt,waist):
    head,top,body,arms,trim=b.parts
    # Move both sides of each overlarge short sleeve out of the body and
    # give the brown tunic and open overcoat separate hems and silhouettes.
    for p in (body,top,trim):
        x,y,z=p.orig.T*1000
        chest=hill(y,1340,198)*ramp((254-abs(x))/63)
        taper=ramp((y-817)/111)*ramp((1441-y)/223)*ramp((235-abs(x))/52)
        p.v[:,0]+=x*(waist*taper+.021*chest)*.001
        p.v[:,2]+=(z+28)*.001*(.024*chest+waist*.45*taper)
    x,y,z=top.orig.T*1000
    for part in fronts:
        shape=ramp((1575-y[part])/160)
        top.v[part,2]+=.004*np.sign(z[part]+37)*shape
    sleeve=ramp((abs(x)-143)/104)*hill(y,1475,98)
    fitted=ramp((y-1367)/79)*ramp((abs(x)-112)/89)
    top.v[:,1]+=(y-1451)*sleeve*.00018+fitted*.011
    top.v[:,2]+=(z+65)*sleeve*.00023
    lower=ramp((1033-y)/107)*ramp((y-680)/88)
    top.v[:,2]+=lower*(z+33)*.000066
    top.v[:,1]+=lower*.02
    noise=.048*np.cos(y*.046+x*.074)+.025*np.sin(x*.168-y*.11)
    for i,ch in enumerate(shade):
        top.color[:,i]*=np.where(y<1560,ch+noise,.92)
    x,y,z=body.v.T*1000
    boot=ramp((485-y)/152)
    shirt_area=ramp((y-850)/180)
    roll=hill(abs(x),357,161)*ramp((y-1255)/99)
    for i,ch in enumerate(shirt):
        body.color[:,i]*=(1-.38*boot+shirt_area*(ch-1)-.05*roll)
    x,y,z=arms.v.T*1000
    dirt=.11*ramp((abs(x)-604)/170)
    wash(arms,.92-dirt,.89-dirt,.84-dirt)
    return body

def forelock(v,label,uv,b,j,w):
    # Sweep the former even fringe beneath the longer split crown.
    x,y,z=v.T.astype(float)*1000
    tip=ramp((1810-y)/58)
    v[:,0]+=(10-31*tip)*.001
    v[:,1]+=(6+9*tip+3*np.cos(.09*x))* .001
    v[:,2]+=(3-7*tip)*.001
    return v

def field_head(f):
    skin,extra=f.actor.parts[:2]
    for p in (skin,extra):
        x,y,z=p.orig.T*1000
        front=ramp((z-16)/39)
        a=abs(x)
        lower=front*hill(y,1608,31)
        tip=front*hill(x,0,16)*hill(y,1655,29)
        crest=front*hill(a,38,25)*hill(y,1679,21)
        socket=front*hill(a,34,18)*hill(y,1695,18)
        arching=front*hill(a,34,23)*hill(y,1714,10)
        jaw=hill(y,1619,26)*hill(a,50,26)*ramp((z+12)/40)
        mouth=front*hill(y,1620,11)*hill(a,19,14)
        ear=hill(y,1676,38)*ramp((a-61)/17)*ramp((40-z)/26)
        neck=hill(y,1553,61)
        p.v[:,0]+=.001*(.79*tip+np.sign(x)*(3.65*jaw+2.3*lower+2.6*tip-3*ear+2*neck+2.1*crest))
        p.v[:,1]+=.001*(-2.2*lower-1.16*mouth-.5*tip+3.3*ear-1.6*socket)
        p.v[:,2]+=.001*(2*jaw+5*lower+1.41*tip+2.9*crest-1.24*socket+2.7*arching+1.72*neck)
        if p is extra:
            brows=(y>1718)&(z>43)&(a<60)&(y<1742)
            p.v[brows,1]-=.001*(10+.025*x[brows])
            p.v[brows,2]-=.004
            stache=(y>1605)&(y<1642)&(z>70)
            p.v[stache,0]*=1.11
            p.v[stache,2]+=.005
        else:
            hit=p.influence('Face_Eye_L','Face_Eye_R')
            sun=(.90-.12*socket-.085*jaw-.06*ear-.058*lower-.1*neck-.053*tip+.104*hit)
            wash(p,sun+.031*crest,sun-.095*tip-.044*mouth-.036*crest,sun-.1*tip-.03*crest-.011)
    hair=f.add("Corn brown, field-cut locks","hair")
    growth(hair,skin,1624,"6e482d",7.7,1.22,1.23,-.04)
    for s in (-1.,1.):
        arch(hair,skin,s,[(10,1716),(21,1719),(33,1720-s*1.8),(46,1717),(57,1710)],"4d3525",5.5)
        hair.line([(s*1,1634,98),(s*10,1633,104),(s*23,1627,99),(s*31,1621,92),(s*37,1609,85)],
                  [1.1,5.7,5.2,4.1,1.5],"785337","Head",2,6,.90,rough=.26)
        hair.line([(s*57,1758,59),(s*74,1724,42),(s*75,1697,31),(s*70,1664,24),(s*66,1651,26)],
                  [11,14,11,9,4],"68412a","Head",2,8,.86,rough=.20)
        for j in range(6):
            a=.82+j*.37
            p=s*sin(a)
            q=cos(a)
            curl=12*cos(j*2.5)
            top_y=1725+35*q
            hair.line([(p*64,1792,74*q-6),(p*85,1745,96*q-12),
                       (p*88+7,top_y,102*q-11),(p*85,top_y-54,97*q-18),
                       (p*84-4,top_y-58+curl,94*q-19)],
                       [9,19,14,10,1.4],tint("63412b",1+.16*sin(a*4)),"Head",2,7,.76,rough=.26)
    for i in range(10):
        t=i/9
        h=sin(pi*t)
        x=41-118*t
        end=1756-25*h+12*cos(t*16)
        path=[(58-56*t,1797,-42+12*sin(t*6)),
              (41-61*t,1812+14*sin(t*5),6),(29-69*t,1804-11*t,57-12*t),
              (x+8,1770+h*24,85-27*t*t),(x-15*t,1745+21*h,103-46*t*t),(x-22*sin(pi*t)-9*t+9*sin(i*4),end,103-47*t*t)]
        hair.line(path,[6,15,17.5,14,6.4,1.2],tint("69432c",1+.14*cos(i*4)),"Head",3,7,.69,rough=.22)
    for i in range(7):
        t=i/6
        hair.line([(21,1806,-56+t*65),(48,1798,-38+t*83),(74,1777,-48+t*98),
                   (80,1731,-45+t*74),(95,1709+12*cos(3*i),-56+t*67)],
                  [11,13,14,11,1.2],tint("65432e",1+.16*cos(i*4)),"Head",2,7,.79,rough=.17)
    # Cover the neck break with a continuous nape swept toward the ear.
    hair.band([(1620,56,43,-47),(1641,75,65,-40),(1674,79,81,-28),
               (1712,83,79,-26),(1745,79,80,-14)],"563722","Head",23,
               shade=lambda a,w,c:tint(c,.79+.12*sin(a*9-w)),
               contour=lambda p,a,w:p+np.array([0,max(0,cos(a))*(1.-w)*75+sin(7*a)*6,0]))
    for i in range(-5,6):
        x=i*13
        y0=1620+15*cos(i*2.8)
        h=(x/71)**2
        hair.line([(x+11,1798,-51+h*32),(x+6,1750,-111+h*42),(x-6,1701,-115+h*51),(x+7,1641,-97+h*26),(x+16,y0-5,-103+h*25)],
              [7,16,14,10,.7],tint("70462b",1+.13*cos(i*3)),"Head",2,6,.67,rough=.18)
    f.accessories=[('toma_field_forelock',forelock)]

def toma(f):
    b=f.actor
    field_head(f)
    narrow_coat(b,islands(b.parts[1])[:3],(1.04,1.13,1.15),(.95,.91,.84),.061)
    # Carry the ochre of the shirt under the linen shoulder instead of
    # the brown leather exposed at the side.
    shirt=b.parts[1]
    x,y,z=shirt.v.T*1000
    dye=ramp((abs(x)-125)/77)*ramp((y-1308)/82)*ramp((1612-y)/40)
    wash(shirt,1+.0*dye,1.-.075*dye,1.-.28*dye)
    # Original vest comes to the knee. Tuck its lower corners into the
    # farmer's girdle, leaving the patched trousers and linen visible.
    torso=b.parts[1]
    x,y,z=torso.v.T*1000
    move=(y<1016)&(y>707)
    torso.v[move,1]+=(1016-y[move])*.00059
    vest=trim(f,"Open vest of domestic flax","linen",2)
    strip=trim(f,"Roughspun collar and sleeve rolls","cloth",2)
    sling=trim(f,"Field sling and knife case","leather",2)
    metal=trim(f,"Brushed brass","metal",2)
    for s in (-1,1):
        collar(vest,s,[(158,1538,-85,118,1548,-92),(207,1553,-9,100,1566,10),(204,1491,28,77,1494,67),
            (175,1411,62,62,1416,106),(155,1332,81,47,1340,119),(147,1210,69,59,1211,122),
            (160,1118,63,64,1116,127),(173,1071,60,69,1065,121)],"b69970","926f46")
        collar(strip,s,[(100,1510,-38,95,1565,-37),(77,1481,70,99,1542,42),(34,1438,95,83,1434,99),(14,1397,108,51,1422,104)],"997040","bf9358")
        cuff(strip,s,[(352,1454,-70,93,89),(375,1454,-70,105,101),(397,1451,-70,92,99),(430,1451,-69,96,96),
                       (460,1451,-68,78,83),(468,1451,-68,89,91),(496,1451,-69,91,97),(512,1451,-69,73,76)],"b7874a",fold=.08)
        cuff(strip,s,[(463,1451,-69,94,91),(472,1451,-69,98,95),(479,1451,-69,96,94)],"d3a55e")
    bias(f,(sling,metal),-1,"63412b","Toma")
    sack=trim(f,"Canvas seed bag","linen",2)
    sack.band([(785,3,5,68,-191),(794,87,72,72,-194),(817,121,89,66,-201),
               (899,132,93,67,-203),(976,98,76,71,-198),(1048,67,58,74,-185),(1104,29,31,101,-145),
               (1123,32,39,97,-142),(1127,12,11,99,-146)],"bc996e","pelvis",19,
        shade=lambda a,w,c:tint(c,.87+.14*sin(7*a+.4*w)+.05*cos(17*a)+.057*sin(1.3*w)),
        contour=lambda p,a,w:p+np.array([8*sin(7*a+w),4*sin(5*a),9*cos(7*a-.7*w)]))
    roll_edge(sack,[(-147,1119,123),(-128,1097,136),(-177,1082,148),(-165,1108,132),(-136,1091,146),(-133,1042,154),(-151,1003,169)],[4,7,9,7,9,6,2],"d5b67b","pelvis",depth=.85)
    for j in (-1,1):
        roll_edge(sack,[(-149,1100,126),(-190+j*19,1055,139),(-228+j*44,986,125),(-240+j*78,917,105),(-246+j*64,846,87)],
                  [2.5,7,9,6,1.4],"c8a57c","pelvis",depth=.73)
    roll_edge(sling,[(165,1032,81),(181,949,78),(199,841,54),(212,740,39)],[41,40,30,17],"523125","pelvis",depth=.57)
    roll_edge(sling,[(161,1138,86),(162,1116,85),(166,1037,80)],[16,20,15],"895334","pelvis",depth=1.)
    metal.oval([162,1137,87],[18,9,16],"c9a171","pelvis",9,4)
    # Pull the sack in at the ribs and slim the loose knife profile.
    for j,pos in enumerate(sack.v):
        sack.v[j]=np.array(pos)+np.array([18,18,-8])
    f.frame=((0,1.52,0),.76)
