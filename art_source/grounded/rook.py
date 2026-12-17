"""Rook wears the cap canted back so it clears the new temple curls."""
from fieldwork import *

def cap(f):
    wool=f.add("Newsboy cap with a darned crown","cloth")
    hair=f.add("Loose black corkscrews","hair")
    p=f.actor.parts[0]
    skin=Foreground(p)
    for s in (-1,1):
        arch(hair,p,s,[(10,1713+s),(18,1718+s),(30,1720+2*s),(43,1719+3*s),(57,1713+s*3)],"352721",5.9)
        hair.line([(s*70,1727,43),(s*74,1703,29),(s*76,1676,21),(s*72,1661,22)],
                  [12,9,6,1],"2d211c","Head",2,7,.72)
    # Asymmetry, weight toward the back. Correct the crown to the actual
    # cranial volume and bias the front fold to clear the arched brow.
    def decline(t):return 18*cos(t)-9*sin(t)+3.2*cos(3*t-.2)
    def bias_cut(pt,t,u):
        a=sin(pi*u)**2
        kernel=.6*cos(7*t+.47*u)+.38*sin(12*t+3*u)
        return pt+np.array([4*kernel*a*sin(t),decline(t)*(1.-.7*u)+1.3*sin(9*t)+5.*a*kernel,4*a*kernel*cos(t)])
    def shade(t,u,c):return tint(c,.89+.11*sin(7*t+.5*u)+.09*cos(23*t)+.07*u)
    wool.band([(1728,88,104,-8),(1734,94,110,-9),(1744,98,110,-11),(1750,94,106,-14),
               (1755,103,114,-16,-4),(1772,108,118,-17,-8),(1794,102,111,-17,-11),
               (1814,83,92,-22,-12),(1829,61,63,-23,-13),(1838,35,34,-24,-9),(1841,2,2,-26,-7)],
              "584438","Head",34,shade,bias_cut)
    for y,x,z,c in [(1735,95,112,"352921"),(1741,98,111,"856040"),(1752,103,116,"30241e")]:
        pts=[(x*sin(a),y+decline(a),z*cos(a)-11) for a in np.linspace(0,tau,40)]
        hair.line(pts,2.0,c,"Head",1,5,close=False)
    # Short curved peak.
    rows=[]
    for k in range(6):
        w=k/5
        row=[]
        for t in np.linspace(-1,1,22):
            a=t*1.23
            pt=[sin(a)*(92+6*w),1738+decline(a)-11*(1-t*t)*w,103*cos(a)-12+(1.-t*t)*29*w]
            row.append(wool.vertex(pt,tint("49372c",.70+.23*w+.19*(k==4)),"Head"))
        rows.append(row)
    wool.rows(rows,False)
    for a in [.1,1.5,3.53,5.25]:
        paths=[]
        for y,rx,rz,k in [(1757,106,117,0),(1770,110,119,.17),(1795,104,112,.40),
                          (1816,83,92,.7),(1831,63,64,.83),(1841,4,4,1)]:
            paths.append(bias_cut(np.array([rx*sin(a)-9,y,rz*cos(a)-18]),a,k))
        wool.line(paths,1.8,"856346","Head",2,5)
    # Broad interlocked clusters surround the front opening and ears.
    for i in range(22):
        t=i/21.
        a=-1.84+t*3.68
        offset=sin(i*2.3)*6+4*cos(13*t)
        base=np.array([82*sin(a),1727+decline(a)*.82+offset,104*cos(a)-6])
        n=np.array([sin(a),0,cos(a)])
        lateral=np.array([cos(a),0,-sin(a)])
        down=np.array([0,-1.,0])
        path=[]
        for j in range(9):
            u=j*.125
            theta=u*6.9+i*.43
            path.append(base+n*(7+12*sin(u*pi)-5*u)+lateral*(12*cos(theta)+5*u)+
                        down*(-8+12*u+7*sin(theta)+u*8*abs(sin(a))))
        weight=[8,9,9,9.5,8.3,7.7,5.5,2.6,.7]
        hair.line(path,weight,tint("31231d",.93+.155*sin(i*5)),"Head",1,7,.82,rough=.25)
    for i in range(7):
        a=.87+i*.19
        center=np.array([83*sin(a)+4,1726+7*cos(5*i),87*cos(a)-7])
        path=[]
        for j in range(9):
            u=j/8
            theta=2*pi*u+.3*i
            path.append(center+[12*sin(theta),-21*u-9*cos(theta),8*cos(theta)+5])
        hair.line(path,[6,6,7,6,7,5,4,3,.5],"241c19","Head",1,6,.76,rough=.21)
    # A faint growth rooted at the corners of his half smile.
    trace(hair,[[(3*s,1630),(11*s,1631),(20*s,1629),(26*s,1626+2*s)] for s in [-1,1]],p,"6a4938",1.3)
    hair.oval((-44,1661,skin(-44,1661)+.1),(1.4,1.3,.93),"573123","Head",6,4)

def face(f):
    p,detail=f.actor.parts[:2]
    for a in [p,detail]:
        x,y,z=a.orig.T*1000
        ax=abs(x)
        front=ramp((z-6)/49)
        dimple=hill(y,1627,17)*hill(ax,34,11)*front
        mouth=hill(y,1620,9)*hill(ax,24,14)*front
        lip=hill(y,1619,7)*hill(ax,6,15)*front
        ridge=hill(y,1672,22)*hill(ax,48,20)*front
        chisel=hill(y,1647,18)*hill(ax,48,17)*front
        tip=hill(y,1654,25)*hill(ax,0,19)*front
        brow=hill(y,1714,15)*hill(ax,37,24)*front
        socket=hill(y,1694,14)*hill(ax,34,20)*front
        jaw=hill(y,1607,24)*hill(ax,42,20)*ramp((z+14)/52)
        chin=hill(y,1595,20)*hill(x,0,29)*front
        ear=hill(y,1689,41)*ramp((ax-65)/19)*ramp((26-z)/23)
        a.v[:,0]+=.001*(np.sign(x)*(2.8*ridge-1.8*chisel+1.57*jaw+2.1*mouth+.77*tip-3*ear)+1.32*tip)
        a.v[:,1]+=.001*((3.72+1.81*np.sign(x))*mouth+1.8*dimple+.82*x/49*socket+1.4*tip+.92*ear+.78*ridge)
        a.v[:,2]+=.001*(2.3*ridge-2.1*dimple-2.4*chisel+2.21*lip+1.75*brow-.98*tip+4.2*chin+1.5*jaw)
        if a is p:
            film=.96-.113*socket-.16*jaw-.147*chin-.056*dimple-.055*ear-.04*chisel
            wash(p,film+.016*ridge,film-.044*ridge-.099*lip-.063*mouth,film-.035*ridge-.041*mouth+.06*chin)
        else:
            row=(y>1717)&(y<1745)&(z>51)&(ax<60)
            a.v[row,1]-=.001*(7.7-.085*x[row])
            a.v[row,2]-=.004
    cap(f)

def make(f):
    face(f)
    b=f.actor
    d=b.parts[1]
    front=[a for a in islands(d) if len(a)>300 and d.orig[a,1].min()<1.]
    narrow_coat(b,front,(.87,.81,.80),(.88,.91,.94),-.028)
    # Reunite the torn-away shoulder surface and fit a stand-up lapel.
    x,y,z=d.v.T*1000
    d.v[:,2]+=np.where((y<1556)&(y>1070),(z+53)*.000046,0.)
    # The village coat is a second, fully skinned layer outside the
    # brown tunic. Avoid shrinking it into the animated travel silhouette.
    coat=hill(y,1340,210)*ramp((1567-y)/94)*ramp((y-1044)/162)
    smooth=hill(y,1448,108)*ramp((abs(x)-127)/110)
    d.v[:,0]-=(x*.000092*coat)*ramp((259-abs(x))/85)
    d.v[:,2]-=(z+41)*.001*(coat*.131+smooth*.15)
    d.v[:,1]-=(y-1450)*.001*.145*smooth
    # Thread the original floating ring on a stitched belt loop.
    bridle=islands(d)[4]
    d.v[bridle,0]+=.03
    d.v[bridle,1]+=.025
    d.v[bridle,2]-=.029
    woven=trim(f,"Sage wool lapels","cloth",2)
    stripe=trim(f,"Frayed linen undershirt","linen",2)
    saddler=trim(f,"Scuffed satchel and baldric","leather",2)
    iron=trim(f,"Turned brass","metal",2)
    roll_edge(saddler,[(-112,1063,102),(-132,1020,104),(-138,990,85),(-142,1009,65)],13,"6c4b31","pelvis")
    woven.band([(1477,121,107,-40),(1530,134,115,-36),(1580,121,105,-25),(1597,130,116,-28)],"494932","near",28,
       contour=lambda p,a,w:p+np.array([0.,-158*max(cos(a),0)**2,0.]))
    for s in [-1,1]:
        # Open collar rises behind the ear. Its front folds are softer than
        # the worn, double-turned fronts of the coat.
        collar(woven,s,[(133,1509,-104,92,1544,-89),(158,1545,-38,105,1611,-88),
               (162,1542,10,114,1607,7),(127,1513,65,94,1568,61),(93,1489,89,85,1482,87),
               (179,1433,76,79,1433,102),(118,1377,101,60,1357,123),
               (109,1304,106,45,1299,126),(132,1221,95,56,1218,124),
               (139,1134,76,71,1111,126),(149,1054,79,87,1050,114)],"525941","867351")
        collar(stripe,s,[(90,1506,-32,95,1563,-30),(82,1491,65,88,1549,38),
                         (63,1440,98,47,1460,101),(47,1409,107,14,1428,99),
                         (59,1341,131,0,1353,116),(62,1199,134,0,1209,130),
                         (92,1080,119,0,1086,131),(103,1026,96,0,1020,123)],"cabb99","a0916b")
        cuff(woven,s,[(182,1455,-59,107,116),(231,1454,-58,110,131),(306,1454,-67,114,129),
                      (379,1451,-67,106,109),(426,1451,-66,82,87),(452,1451,-67,77,80),
                      (495,1448,-64,90,86),(506,1447,-60,76,86)],"626447",fold=.07)
        cuff(saddler,s,[(387,1450,-64,90,96),(399,1450,-64,101,107),(426,1450,-65,93,97),
                        (437,1450,-65,89,94)],"6c4933")
        cuff(stripe,s,[(487,1450,-63,81,87),(499,1449,-64,97,97),(511,1448,-64,88,88),
                       (521,1447,-64,91,92),(543,1445,-64,87,88),(558,1444,-61,61,63)],"c1ae88")
        for x,y,z in [(72,1322,141),(80,1223,143),(96,1122,131)]:
            iron.oval((x*s,y,z),(10,10,5),"b5975e","near",8,4)
    bias(f,(saddler,iron),1.,"5b3e32","Rook")
    # The strap terminates at a flap satchel. A sewn bottom and a strap
    # keeper put the two brass toggles behind the knotted rope.
    saddler.band([(737,25,16,9,198),(744,69,97,8,196),(755,72,128,9,200),
                  (929,73,132,9,197),(1002,62,114,9,194),(1013,45,99,9,191),
                  (1019,27,77,11,187),(1020,3,3,5,186)],"4d3529","pelvis",16,
        shade=lambda a,w,c:tint(c,.81+.2*sin(w*pi)+.04*cos(8*a)))
    for j in (-1.,1.):
        roll_edge(saddler,[(185,966,j*102),(216,1018,j*105),(260,971,j*92),(263,865,j*89),(258,835,j*88)],
                [21,24,21,21,18],"725138","pelvis",(0,0,1))
    roll_edge(saddler,[(211,1013,0),(265,985,0),(274,900,0),(272,845,0),(268,780,0)],
             [52,42,25,23,19],"704c32","pelvis",(0,0,1))
    iron.line([(281,896,26),(281,850,26),(281,850,-26),(281,896,-26),(281,896,26)],4,"be9756","pelvis",1,5)
    rope=trim(f,"Braided rope with two capped ends","linen",2)
    rope.line([(121,905,156),(108,931,177),(113,1018,160),(144,1037,147),
               (158,986,154),(138,908,173),(100,930,179),(112,955,192),
               (163,944,173),(153,904,172),(112,919,161),(123,948,152)],11,"a88752","pelvis",2,8,rough=.26)
    for j in (-1.,1.):
        end=729+19*j
        rope.line([(125+21*j,929,176),(124+18*j,886,176),(129+16*j,790,158),(126+18*j,end,152)],
                  [9,10,8,7],"b2905c","pelvis",3,7,rough=.27)
        iron.line([(126+18*j,end+20,155),(126+18*j,end,152),(126+18*j,end-14,149)],
                  [9,10,9],"b18b56","pelvis",1,8)
    f.frame=((0,1.552,.0),.705)
