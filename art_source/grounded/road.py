"""Nera at the crossing and Senn of the west post.
The mending, rope, ribbon, lip scar, shaving nick and grey eye ownership
remain in the narrative scenes. No static copies of stateful props.
"""
from court import *
from homespun import mother

def tails(layer,edge,rows,color,seam,twist,wear):
    # Each row describes an open oval cut, from hem to waist. Stitch
    # lines use exactly the same support as the cloth on either side.
    def load(p,t):
        x,y,z=p
        a=ramp((x+138)/276)
        t=ramp((1020-y)/338)
        calf=ramp((581-y)/385)
        l='l' if x>=0 else 'r'
        if y<590:
            return {'thigh_l':a*(1.-calf),'thigh_r':(1.-a)*(1.-calf),
                    'calf_l':a*calf,'calf_r':(1.-a)*calf}
        return {'pelvis':1.-t,'thigh_l':a*t,'thigh_r':(1.-a)*t}
    for s in (-1,1):
        grid=[]
        points=[]
        for j,(y,rx,rz,z0,opening) in enumerate(rows):
            w=j/(len(rows)-1)
            line=[]
            verts=[]
            for u in np.linspace(0,1,19):
                a=opening+u*(pi-opening-(1-w)**2*.103+.017)
                r=(1-w*.77)*(cos(a*8+w*twist+s*.7)*13+6*sin(15*a+w*2))
                fray=(1.-w)**6*(7*sin(11*a)+4*sin(19*a)+5*s+wear*(1+cos(a)))
                p=np.array([s*(rx+r)*sin(a),y+fray+sin(2*a)*7,z0+(rz+r)*cos(a)])
                if u<.065:p[2]+=6
                c=tint(color,(.91+.009*r+.036*sin(17*a)+.06*sin(4*a+s*w))*(.8+.2*ramp(8*w)))
                if j==1:c*=1.27
                line.append(layer.vertex(p,c,load(p,w)))
                verts.append(p)
            grid.append(line)
            points.append(verts)
        layer.rows(grid,False,s<0)
        for col in (0,18):
            edge.line([row[col] for row in points],4,seam,load,1,5)
        for col in range(0,18,3):
            p=np.mean([points[1][col],points[1][col+1]],axis=0)
            x,y,z=p
            edge.line([(x,y,z),(x+s*2,y-11-6*sin(col),z+2)], [1.65,.19],seam,load,1,4)

def facing(m,profile,c,tip,rim):
    # A jacket front turns back on itself into a high collar.
    for s in (-1,1):
        rows=[]
        points=[]
        for j,(y,rx,rz,cz,cut) in enumerate(profile):
            strip=[]
            bind=[]
            for k in range(15):
                q=k/14.
                a=cut+q*(pi-cut+.012)
                fold=(4.3*sin(11*a+j*.336)+3*cos(7*a-j*.3))
                b=ramp((j-len(profile)+4.)/3.)
                ease=sin(2.9*a)**4*b
                pos=[s*(rx+fold+tip*ease)*sin(a),y+4.1*sin(2*a+.43*j)+8*s*b*(1.-q*q),
                    cz+(rz+fold)*cos(a)+7*(k==0)+tip*ease*.45]
                value=tint(c,.89+.022*fold+.046*s+.12*(k==0)+.06*sin(j+a))
                strip.append(m.vertex(pos,value,"near"))
                bind.append(pos)
            rows.append(strip)
            points.append(bind)
        m.rows(rows,False,s<0)
        m.line([v[0] for v in points],4.5,rim,"near",2,5)
        m.line(points[-1],3.3,rim,"near",1,5)

def nera(f):
    b=f.actor
    skin,wool,arms,boots,strip=b.parts
    hair=mother(f,width=.6,cheek=3.16,lower=-5.1,chin=(-5.9,3.45),bridge=(1.08,-3.1,3.6),
                jaw=4.5,tilt=-2.7,brow=(-10.7,1.6,-.15),lips=1.5,eye=(-1.34,-.81,-1.27),
                weather=1.13,base=(.86,.79,.755),arch_tone="261b19",ears=-1.3)
    x,y,z=skin.orig.T*1e3
    high=hill(y,1639,18)*hill(abs(x),49,18)*ramp(z/54.)
    low=hill(y,1596,36)*hill(abs(x),51,27)
    skin.v[:,2]+=.001*(2.8*high-3.8*low)
    wash(skin,1-.058*low+.066*high,1.-.083*low-.011*high,1.-.09*low-.024*high)
    trace(hair,[[(4,1671),(7,1687),(4,1695)],[(30,1608),(40,1591),(42,1582)]],skin,"764333",.65)
    # Retain the black braid at the temple. The larger sweep breaks on
    # the left, with one loose hank and two short pieces at the ear.
    for j in range(-6,7):
        a=j/6.
        hair.line([(a*44-12,1747-14*a*a,63),(a*76-13,1775-37*a*a,36),
                (a*86-9,1768-48*a*a,-26),(a*88,1736-58*a*a,-83+42*a*a),
                (a*85,1664+17*a*a,-114+60*a*a),(a*82,1584-7*sin(j),-101+58*a*a),
                (a*68+11*sin(j*8),1547+17*cos(j*2.6),-95+41*a*a)],
                 [3,12,15,13,16,13,2],tint("231e20",.94+.2*sin(j*5.2)),"Head",2,6,.85,rough=.3)
    for j in range(8):
        u=j/7
        hair.line([(-37+15*u,1733+21*u,78-36*u),(8+21*u,1763-7*u,95-88*u),
                  (58+32*u,1736,77-95*u),(78+22*u,1678+21*u,67-118*u),
                  (84+17*u,1648,52-121*u),(75-12*u,1601-28*u,73-164*u),
                  (87-37*u,1561+9*cos(2*j),44-171*u)],
                  [4,18,14,12,8,5,.45],tint("282022",.98+.2*cos(j*2)),"Head",3,7,.64,rough=.22)
    for k in range(3):
        path=[]
        for u in np.linspace(0.,1.,35):
            a=u*46.+k*tau/3
            path.append((-46-46*sin(u*pi*.73)+5*sin(a),1734-112*u+6*cos(a),74-162*u+6*sin(a)))
        hair.line(path,5.8,tint("281f1f",1.27-.19*k),"Head",1,5,rough=.19)
    # Bring the old neck cloth up onto the shoulders. Turn the original
    # scar and leg ribbon with the cheekbones and the new belt.
    def crossing(v,label,uv,b,j,w):
        x,y,z=v.T.copy()*1000
        if 'lip' in label:
            v[:,1]-=.0024
            v[:,2]+=.001*(2.7*hill(y,1570,26)-.9)
        elif 'belt' in label:
            v[:,0]+=.072
            v[:,2]+=.039
        else:
            v[:,1]+=.001*(50+59*ramp((y-1259)/170.)+9*np.sin(x*.018))
            v[:,2]+=.001*(8+20*ramp(z/60.))
        return v
    f.accessories=[(label,crossing) for label in ['nera_lower_lip_scar','nera_blue_belt_strip','nera_crossing_scarf']]
    x,y,z=wool.orig.T*1000
    old=y<1500
    # Tuck the base groom under the crown, leaving the outer temple braid.
    def tuck(v,label,uv,b,j,w):
        x,y,z=v.T.copy()*1e3
        edge=ramp((y-1655)/90)
        v[:,2]+=.001*edge*(-.18*z)
        v[:,0]*=1.-.107*edge
        v[:,1]-=.013*edge
        return v
    # Retain an unbroken dark underlayer between the locks.
    under=(y>1580)&(z<60)
    wash(wool,1-.39*under,1-.39*under,1-.26*under)
    for j in range(-5,6):
        a=j/5
        hair.line([(a*56,1760-23*a*a,10),(a*71,1763-30*a*a,-54+24*a*a),
               (a*75,1722-12*a*a,-98+43*a*a),(a*79,1650,-115+59*a*a),
               (a*62-11,1576+8*cos(j),-107+35*a*a)], [1,12,16,12,1.5],
               tint("281f1e",1.+.18*cos(j*1.63)),"Head",2,7,.92,rough=.22)
    f.accessories.append(('nera_drawn_back_hair',tuck))
    wool.v[old,1]+=.063
    wash(wool,1.-.48*old,1.-.66*old,1.-.70*old)
    # Weathered doublet beneath the storm coat.
    for part in [boots,arms]:
        x,y,z=part.orig.T*1000
        sole=ramp((526-y)/157)
        chest=ramp((y-1154)/116)
        shape=hill(y,1190,154)*ramp((208-abs(x))/40)
        part.v[:,0]+=.001*x*(.19*shape)
        part.v[:,2]+=.001*(.13*z*shape-.089*chest*ramp(z/63)*z)
        wash(part,.60-.19*chest-.081*sole,.62-.053*chest-.17*sole,.73+.065*chest-.21*sole)
    coat=trim(f,"Waterproof mantle, back vent and cuffs","cloth",3)
    sleeve=trim(f,"Turned sleeves and arm wraps","cloth",2)
    scarf=trim(f,"Russet cowl","linen",3)
    straps=trim(f,"Worn hide sling","leather",3)
    brass=trim(f,"Blackened lantern frame","metal",3)
    facing(coat,[(1032,198,146,-5,.19),(1100,178,144,-6,.145),(1219,181,160,-8,.11),
                 (1294,190,176,-6,.17),(1354,214,169,-16,.39),(1413,207,146,-21,.54),
                 (1471,175,130,-29,.62),(1496,162,124,-31,.73),(1540,181,138,-32,.95)],"334048",18,"554b3d")
    tails(coat,straps,[(277,315,264,-34,.61),(292,319,266,-34,.59),(362,311,264,-31,.56),
          (510,285,237,-29,.5),(707,240,199,-21,.40),(863,219,169,-19,.28),
          (971,208,166,-6,.2),(1060,193,144,-3,.18)],"354347","675340",1.9,24)
    for j in range(3):
        mid=1491+j*28
        rx=138-j*13
        rz=138-j*13
        scooped=50-8*j
        scarf.band([(mid-53,rx-9,rz-11,-7),(mid-26,rx+3,rz+8,-7),(mid+3,rx+8,rz+6,-7),(mid+19,rx-16,rz-6,-7)],
                   ["6a3224","7e3824","874328"][j],"spine_03",29,shade=lambda a,w,c:tint(c,.77+.26*sin(pi*w)+.075*cos(a*5.)),
                   contour=lambda p,a,w:p+[4*cos(a*3),-scooped*max(0.,cos(a+.29*j))**2+16*sin(a*2+j)+5*cos(a*4),14*max(0.,cos(a))])
    for s in (-1,1):
        cuff(sleeve,s,[(177,1415,-49,55,71),(199,1416,-49,82,79),(252,1415,-52,76,75),
                   (310,1412,-54,69,70),(374,1419,-56,75,72),(399,1416,-55,87,78),(417,1414,-55,75,76),
                   (451,1414,-55,78,72),(474,1415,-49,69,63)],"35444a",fold=.096)
        for i in range(5):
            x=466+i*24
            r=67-i*3.4
            cuff(sleeve,s,[(x,1416,-51,r-6,r-2),(x+6,1417,-49,r+4,r+2),(x+32,1419,-49,r,r)],
                 tint("937e60",.98-.06*i),n=11)
        path=[(s*x,y,z) for x,y,z in [(171,1097,61),(176,1160,70),(157,1293,119),(152,1390,102),(154,1455,60),
                   (156,1502,-18),(153,1485,-111),(129,1401,-166),(76,1256,-177),(29,1094,-162)]]
        roll_edge(straps,path,19,"62412d")
        buckle(brass,s*158,1294,127,21,26,"96774c","near",3.4)
        boot_fold(straps,s,105,331,74,89,-45,"453427","near")
    belt(straps,brass,1078,197,156,-2,"503727")
    # Hanging lamp with a handle tied through the belt. Amber glass, no
    # per-actor lighting. Rope itself still passes to the mill lift.
    anchor="pelvis"
    def turn(m,p,c):
        m.band([(y,r,r,93,201) for y,r in p],c,anchor,12)
    turn(brass,[(745,41),(757,56),(774,52),(781,43)],"574938")
    turn(scarf,[(767,38),(857,35)],"cd9860")
    turn(brass,[(859,41),(867,52),(878,53),(903,28),(908,11)],"5b5148")
    for k in range(6):
        a=k*tau/6.
        brass.line([(201+45*sin(a),770,93+45*cos(a)),(201+41*sin(a),869,93+41*cos(a))],3.5,"57473c",anchor,1,5)
    buckle(brass,201,929,93,32,39,"8c7653",anchor,4)
    straps.line([(184,1076,91),(192,996,124),(201,954,93),(213,943,55)],9,"613921",anchor,2,7)
    f.frame=((0,1.503,.008),.786)

def belt(leather,iron,y,rx,rz,cz,c):
    leather.band([(y-52,rx-13,rz-9,cz),(y-41,rx+4,rz+5,cz),
                (y+2,rx+1,rz+4,cz),(y+35,rx,rz+2,cz),(y+41,rx-5,rz-4,cz)],
             c,"spine_01",34,shade=lambda a,w,c:tint(c,.77+.21*sin(pi*w)+.07*cos(a*5)),
             contour=lambda p,a,w:p+[0,11*sin(a+1.1)+5*cos(3*a),0])
    buckle(iron,6,y+7,rz+cz+12,28,23,"936f46","spine_01",4.)

def mature(f,*,jaw,gaunt,brow,lids,nose,chin,lip,neck,weather,base,pigment):
    # Apply a continuous displacement to the face, attached hair and the
    # matching skin accessories. This preserves the existing actor UV masks.
    b=f.actor
    skin,d=b.parts[:2]
    def planes(v,label,uv,b,j,w):
        x,y,z=v.T.copy()*1000
        a=abs(x)
        high=hill(y,1683,18)*hill(a,46,23)
        heavy=hill(y,1656,40)*ramp((a-25)/33)*ramp((z+29)/52)
        jawline=hill(y,1607,23)*ramp((a-12)/41)*ramp((z+35)/51)
        front=ramp((z-8)/42)
        point=hill(y,1593,24)*front
        phil=hill(y,1626,12)*hill(a,18,20)*front
        bridge=hill(y,1655,38)*hill(a,0,19)*front
        vault=hill(y,1715,14)*hill(a,25,32)*front
        rim=hill(y,1698,15)*hill(a,34,24)*front
        throat=hill(y,1552,63)
        ear=hill(y,1663,43)*ramp((a-68)/18)*ramp((45-z)/54)
        v[:,0]+=.001*np.sign(x)*(jaw*jawline+gaunt*heavy+1.8*high+chin[1]*point*ramp(a/36)
                            +nose[0]*bridge+neck*throat+lids[0]*rim-6.2*ear)
        v[:,1]+=.001*(chin[0]*point+lip[0]*phil+2*high+nose[1]*bridge+lids[1]*rim-2*ear)
        v[:,2]+=.001*(2.55*high+.41*gaunt*heavy+chin[2]*point+brow[0]*vault+nose[2]*bridge+
                       2.*throat+lip[1]*phil+lids[2]*rim+ear)
        return v
    planes(skin.v,"",None,b,None,None)
    planes(d.v,"",None,b,None,None)
    x,y,z=skin.orig.T*1000
    front=ramp(z/56)
    a=abs(x)
    temporal=hill(y,1681,46)*ramp((a-42)/31)
    deep=hill(y,1697,16)*hill(a,35,22)*front
    mid=hill(y,1644,23)*hill(a,49,19)*front
    middle=hill(y,1674,21)*hill(a,46,23)*front
    under=hill(y,1683,10)*hill(a,34,23)*front
    phil=hill(y,1624,8)*hill(a,8,22)*front
    old=hill(y,1611,36)*ramp((z+24)/67)
    cut=hill(y,1651,21)*hill(x,0,17)*front
    pupil=skin.influence('Face_Eye_L','Face_Eye_R')
    sun=1-.095*temporal-.17*deep-.072*mid-.055*old-.13*weather*under-.145*hill(y,1555,57)
    sun=1.1*pupil+sun*(1.-pupil)
    wash(skin,base[0]*sun+.06*middle+.07*cut-.09*weather*old,base[1]*sun-.041*middle-.073*phil-.051*cut,
             base[2]*sun-.023*middle-.026*phil-.047*cut)
    hair=f.add('Hairline, brow and canthus','hair')
    for s in [-1,1]:
        side='L' if s>0 else 'R'
        h=1719.+brow[1]*s
        idx=d.influence('Face_Brow_'+side)
        d.v[:,1]+=.001*idx*(h-1734.+brow[2]*(abs(d.v[:,0]*1000)-25))
        d.v[:,2]-=.003*idx
        arch(hair,skin,s,[(7,h-3.),(14,h),(29,h+3),(43,h+3.+brow[2]*14),(53,h-.8+22*brow[2]),(58,h-3)],pigment,5.35)
        trace(hair,[[(s*x,1683-2*sin(x*.15)+.16*(x-39)) for x in [18,25,33,40,47,53]],
                [(s*48,1690),(s*57,1689),(s*63,1686)],[(s*48,1687),(s*54,1683),(s*61,1679)],
                [(s*22,1655),(s*30,1648),(s*35,1638),(s*36,1627),(s*41,1615)]],
                skin,"875748",weather*.82)
    trace(hair,[[(s*5,1710),(s*9,1723),(s*7,1736),(s*13,1741)] for s in [-1,1]]+
          [[(i,h-.082*abs(i)+1.02*sin(i*.177+h)) for i in range(-w,w+1,6)] for h,w in [(1742,46),(1750,43),(1759,36)]],
          skin,"965f48",.8*weather)
    return hair,planes

def senn(f):
    hair,planes=mature(f,jaw=6.3,gaunt=-11.34,brow=(4.25,1.1,.16),lids=(-2.3,-.94,-1.86),
                 nose=(2.45,-4.87,4.08),chin=(-4.4,4.56,5.1),lip=(-2.31,1.38),neck=6.5,weather=.92,
                 base=(.844,.782,.762),pigment="4c3b32")
    b=f.actor
    skin,pin,coat,hands,boots,trimwork=b.parts
    x,y,z=skin.orig.T*1000
    five_oclock=(hill(y,1601,37)+.72*hill(y,1636,8)*hill(x,0,31))*ramp((z+13)/41)
    wash(skin,1-.103*five_oclock,1.-.10*five_oclock,1.-.086*five_oclock)
    # The left breast tab is still cut by the story, so open the lapel
    # to either side of it. Keep the under-mail's original link geometry.
    x,y,z=pin.orig.T*1000
    ribbon=(y<1500)
    pin.v[ribbon,0]+=.029
    pin.v[ribbon,2]+=.048
    pin.v[ribbon,1]+=.007
    wash(pin,1.-.205*(y>1600),1.-.228*(y>1600),1.-.242*(y>1600))
    def mail(v,label,uv,b,j,w):
        x,y,z=v.T.copy()*1000
        v[:,2]+=.001*(12+13*ramp(z/105))
        v[:,0]*=1.09
        return v
    f.accessories=[("senn_shaving_nick",planes),("senn_mail_under_coat",mail)]
    for j in range(-6,7):
        w=j/6
        smoke=tint("766860",1.+.27*cos(j*2.14))
        hair.line([(w*53-11+7*sin(j*2.3),1781+13*cos(j*1.7),89-29*w*w),
                   (w*62+9*cos(j),1807-25*w*w+5*sin(j*1.4),64-22*w*w),
                   (w*75+12,1826-42*w*w,27-3*w),
                   (w*86,1804-55*w*w,-53+17*w*w),
                   (w*80,1769-49*w*w,-99+33*w*w),
                   (w*78,1699-8*w*w,-110+53*w*w),
                   (w*56,1649+11*sin(j*2.6),-92+35*w*w)],
                   [.31,9,13,13,13,10,2],smoke,"Head",2,6,.82,rough=.29)
        hair.line([(w*49-15+8*sin(j*2.6),1777+15*cos(j*4.1),91-33*w*w),
                   (w*54+1,1795-21*w*w,81-17*w*w),
                   (w*74+15,1820-37*w*w,56-12*w*w),
                   (w*76,1829-44*w*w,15),(w*67-12,1818-44*w*w,-19)],
                   [.31,5,9,6,.4],tint(smoke,1.14),"Head",2,6,.77,rough=.32)
    for j in range(-7,8):
        u=j/7.
        hair.line([(u*54+11,1784+2*sin(j),86-20*u*u),(u*66-3,1811-21*u*u+7*sin(j*2),66-3*u*u),
                  (u*74-14,1816-32*u*u,12),(u*69-29,1795-34*u*u,-59)],
                  [.31,6.,9.,.45],tint("70665e",1+.23*sin(3.4*j)),"Head",2,6,.65,rough=.33)
    for s in (-1,1):
        for j in range(7):
            u=j/7
            hair.line([(s*49,1793-u*66,62-u*134),(s*73,1767-u*43,45-u*129),
                     (s*81,1728-u*27,32-113*u),(s*78,1681+21*sin(pi*u),28-93*u)],
                     [3,12,8.,1.1],tint("988e82",.79+.143*cos(3.6*j)),"Head",2,6,.64,rough=.21)
        # The short beard shadow follows the moving lip itself. No little
        # rods across the mouth when he speaks or shaves at the west post.
    x,y,z=coat.orig.T*1000
    chest=hill(y,1389,107)*ramp((222-abs(x))/49)
    coat.v[:,0]+=.001*.063*x*chest
    coat.v[:,2]-=.001*.068*z*chest
    shade=1.-.21*hill(y,894,243)
    wash(coat,shade*.682,shade*.699,shade*.73)
    for p in (hands,boots):
        x,y,z=p.orig.T*1000
        a=abs(x)
        finger=ramp((a-712)/92)
        palm=hill(y,1436,58)
        wash(p,.36+.24*finger,.31+.162*finger,.32+.16*finger)
    storm=trim(f,"Officer's field coat and slashed cuffs","cloth",2)
    iron=trim(f,"Steel gorget and bullion edge","metal",2)
    saddle=trim(f,"Bridle leather and ledger sling","leather",2)
    trimwork.v[:,2]-=.063*ramp((1123-trimwork.v[:,1]*1000)/36)
    facing(storm,[(1091,199,165,-11,.65),(1158,199,163,-13,.59),(1240,207,184,-18,.64),
                 (1351,228,201,-23,.73),(1425,241,198,-29,.652),(1480,233,180,-34,.61),
                 (1532,195,154,-47,.57),(1555,139,129,-37,.59),(1604,158,131,-42,.71)],"353e4a",8,"5a5345")
    tails(storm,saddle,[(364,282,261,-63,.38),(381,288,264,-62,.38),(474,282,243,-63,.32),
                  (642,253,223,-49,.25),(813,246,206,-38,.16),(904,235,202,-27,.13),
                  (1044,211,179,-18,.1),(1139,196,158,-13,.13)],"343d49","735f46",2.88,12)
    for s in (-1,1):
        cuff(storm,s,[(156,1462,-49,65,66),(184,1462,-53,88,98),(222,1460,-54,89,93),(251,1457,-57,83,83),
                     (271,1455,-62,86,82),(320,1451,-65,82,81),(387,1451,-67,80,79),
                     (418,1456,-70,89,79),(459,1453,-73,80,71),(475,1453,-71,77,73),
                     (525,1452,-72,66,71),(583,1451,-71,58,58),(639,1449,-65,48,53)],"3d4753",fold=.078)
        cuff(storm,s,[(507,1452,-71,67,70),(524,1453,-72,79,81),
                (578,1453,-70,71,69),(602,1453,-69,69,69),(608,1452,-69,71,73),
                (628,1452,-68,61,65),(639,1450,-67,56,57)],"3b4550")
        cuff(saddle,s,[(537,1452,-71,79,83),(561,1453,-71,75,81)],"6e4a33")
        boot_fold(saddle,s,99,390,82,99,-58,"523829","near")
        boot_fold(saddle,s,99,141,68,79,-35,"402c23","near")
        for k in range(3):
            iron.oval([s*(127+8*k),1225+k*79,137+6*k],[7,7,5],"947654","near",9,5)
    grid=[]
    # The officer's open coat shows the lower quilted gambeson. Turn
    # its sides under the front facings and bind it to the moving jerkin.
    def quilting(x,y):
        t=x/154.
        lo=sin((.78*x+y)*pi/38)
        hi=sin((.78*x-y)*pi/38)
        return (x,y,153.+.056*(y-1130)-41*t*t+3.25*lo*hi)
    for j in range(14):
        y=1115+20*j
        row=[]
        for i in range(-9,10):
            x=i*16
            p=quilting(x,y)
            amt=.92+.05*cos(i*1.57+j*.71)+.04*cos(i*2.43)
            row.append(storm.vertex(p,tint("55493c",amt),"near"))
        grid.append(row)
    storm.rows(grid,False,True)
    for side in [-1.,1.]:
        for j in range(8):
            line=[]
            for i in range(-8,9):
                y=1078+j*54+side*i*13.2
                if 1139<y<1378:line.append(np.array(quilting(i*16,y))+[0.,0.,1.37])
            if len(line)>2:storm.line(line,1.35,"393330","near",1,4)
    grid=[]
    # Solid rim above the independent mail. V point protects the sternum.
    for j,(y,half,z) in enumerate([(1354,113,176),(1362,116,185),(1372,119,181),(1410,128,181),(1448,135,168),(1490,124,135),(1504,113,115),(1528,94,84),(1534,92,78)]):
        ring=[]
        for a in np.linspace(-1,1,23):
            pos=(half*a,y+35*abs(a)*(1-j/8),z-37*a*a+3.6*hill(a,0,.081))
            ring.append(iron.vertex(pos,tint("78766c",.8+.065*cos(a*7)+.18*(j==1)+.061*sin(17*a)+.085*sin(j*4+a*12)),"near"))
        grid.append(ring)
    iron.rows(grid,False,True)
    for i in range(7):
        a=(i-3)/3.4
        iron.oval((112*a,1365+31*abs(a),187-37*a*a),[4.1,4.1,3.3],"a48d62","near",7,4)
    # The cut ring returns to the coat on a short brass staple.
    iron.line([(96,1451,125),(99,1453,163),(111,1454,165),(116,1452,142)],4.7,"84704c","near",2,6)
    # A second standing facing covers the stock neck seam.
    storm.band([(1507,91,97,-28),(1521,96,102,-27),(1544,94,102,-25),
                (1566,93,98,-24),(1579,81,91,-26)],
                "342b26","spine_03",26,shade=lambda a,w,c:tint(c,.91+.23*sin(tau*w)+.08*sin(8*a)))
    # Across the rear of the coat to the small account case.
    roll_edge(saddle,[(174,1502,39),(176,1553,-7),(168,1567,-132),(128,1509,-189),
              (34,1420,-229),(-72,1310,-217),(-151,1196,-159),(-167,1141,-143)],
              21,"57402c")
    belt(saddle,iron,1116,216,177,-15,"503323")
    buckle(iron,111,1452,153,22,15,"b39b67","near",4)
    f.frame=((0,1.566,.01),.734)
