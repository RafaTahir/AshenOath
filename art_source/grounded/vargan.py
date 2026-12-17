"""Tailoring for Vargan's three institutions. Individual cuts, pockets,
skin tones and creases sit on the same bound story assemblies.
"""
from court import *
from homespun import mother,woven
from road import mature,facing,tails,belt

def shirt(layer,profile,tone,closing,bind="near"):
    # Buttons and facing directly on the centre of the shirt.
    layer.band(profile,tone,bind,29,shade=lambda a,w,c:tint(c,.91+.046*sin(7*a+w*2)+.049*sin(w*8.)+.035*cos(13*a)),
               contour=lambda p,a,w:p+[2.*cos(a*6),3*sin(a*4+2*w),3*sin(6.*a+7*w)])
    for i,(y,rx,rz,cz) in enumerate(profile):
        if i==0 or i==len(profile)-1:continue
        closing.oval((0,y,rz+cz+6),[6.4,6.4,4.4],"b2996d",bind,9,5)
    layer.line([(6,y,rz+cz+3) for y,rx,rz,cz in profile],5.7,tint(tone,.67),bind,2,6,.58,[1,0,0])

def edric(f):
    hair,planes=mature(f,jaw=4.2,gaunt=-3.8,brow=(3.1,1.5,-.121),lids=(-.84,-1.5,-1.16),
                     nose=(1.27,-3.86,1.08),chin=(-2.91,3.24,5.87),lip=(-.66,2.17),neck=2.36,weather=.85,
                     base=(.888,.834,.769),pigment="32241e")
    b=f.actor
    skin,lapel,coat,hands,trimwork=b.parts
    growth(hair,skin,1627,"302726",8.87,1.1,1.18)
    for j,p in enumerate(hair.v):
        x,y,z=p
        k=hill(y,1587,21)*hill(abs(x),14,16)*(.68+.52*cos(x*.99+1.9))
        hair.c[j]=hair.c[j]+k*np.array([.23,.211,.185])
    for j in range(-6,7):
        u=j/6.
        hair.line([(62*u,1772-11*u*u,77-36*u*u),(66*u+7,1811-26*u*u,50-22*u*u),
                   (81*u+3,1821-42*u*u,-12),(90*u,1782-34*u*u,-72+18*u*u),
                   (86*u,1746-18*u*u,-106+45*u*u),(75*u,1694-10*u,-116+39*u*u),
                   (72*u+5,1643,-99+45*u*u),(68*u-8*sin(j*5),1611+10*sin(2.1*j),-94+47*u*u)],
                   [1,10,14,14,12,12,9.,1.6],tint("282022",1.+.21*sin(3.9*j)),"Head",2,7,.77,rough=.28)
    for s in (-1,1):
        for j in range(6):
            u=j/5.
            hair.line([(s*(43+31*u),1760+31*u,71-97*u),(s*(68+12*u),1786-18*u,47-83*u),
                       (s*82,1769-56*u,5-78*u),(s*(86-7*u),1724-63*u,-35-65*u),
                       (s*(76-19*u),1699-75*u,-79-39*u),(s*(63-22*u),1670-63*u,-84-18*u)],
                      [1,9.5,12,10,9,.9],tint("372925",1.2-.076*j),"Head",2,7,.78,rough=.23)
        hair.line([(0,1635,98),(s*15,1633,104),(s*27,1628,96),(s*38,1617,80)],
                 [1,5.8,4.7,.71],"352826","Head",3,6,1.23,rough=.21)
    for j in range(-7,8):
        a=j/7.
        hair.line([(a*51,1770+7*cos(j),74-29*a*a),(a*77-4,1806-23*a*a,55-9*a*a),
                 (a*85-6,1811-24*a*a,0),(a*85+7*sin(j),1791-42*a*a,-69+16*a*a),
                 (a*86,1748-22*a*a,-112+45*a*a),(a*76,1660+10*sin(j),-103+34*a*a),
                 (a*63,1624,-86+38*a*a)], [2,7,9,13,13,12,1.6],tint("2c241f",1+.2*cos(j*7)),
                "Head",2,6,.86,rough=.26)
    for p in [lapel,coat,trimwork]:
        x,y,z=p.orig.T*1000
        front=hill(y,1267,222)*ramp(z/51)
        waist=hill(y,1129,208)
        p.v[:,0]-=.001*(x*.037)*waist
        p.v[:,2]-=.001*(z*.094)*front
        lining(p.v,1452,.39,65)
        ash=1.-.45*ramp((1588-y)/91)
        wash(p,ash,ash*.92,ash*.887)
    gown=trim(f,"Wine broadcloth, silk-bound revers","cloth",2)
    cuffing=trim(f,"Chocolate cuff leathers","leather",3)
    facingtrim=trim(f,"Seal and leather girdle","leather",2)
    buttons=trim(f,"Old gold thread and stamped studs","metal",2)
    linen=trim(f,"Fitted waistcoat and ivory stock","linen",2)
    shirt(linen,[(879,191,156,-4),(963,186,154,-7),(1065,179,155,-9),(1148,166,148,-6),
                (1222,177,152,-8),(1289,182,161,-11),(1354,184,166,-14),(1418,192,160,-29),
                (1485,178,140,-31),(1539,113,113,-35)],"433b36",buttons)
    linen.band([(1496,135,130,-22),(1531,116,126,-21),(1570,86,86,-24),(1582,79,74,-24)],
               "c2ad88","spine_03",23,shade=lambda a,w,c:tint(c,.9+.092*sin(13*a)),
               contour=lambda p,a,w:p+[0,-21*max(0.,cos(a))**8+2*sin(a*7),4*cos(a*7)])
    # A high standing stock covers the old shirt placket.
    linen.band([(1481,124,123,-9),(1511,120,129,-11),(1549,105,109,-18),(1576,84,95,-18)],
               "ba9e77","spine_03",23,shade=lambda a,w,c:tint(c,.91+.088*cos(11*a)+.06*sin(7*a)),
               contour=lambda p,a,w:p+[0,-9*max(cos(a),0.)**5+3*sin(4*a),0])
    facing(gown,[(1034,206,183,-18,.66),(1118,190,167,-13,.53),(1220,209,184,-12,.48),
                (1310,226,206,-22,.44),(1409,240,202,-32,.39),(1474,228,182,-45,.37),
                (1532,186,158,-45,.5),(1570,151,129,-38,.62),(1602,145,126,-37,.75)],"652e2c",9,"957052")
    tails(gown,facingtrim,[(288,309,261,-61,.59),(308,311,264,-61,.58),(392,301,264,-61,.57),
            (572,273,240,-54,.57),(750,252,219,-41,.56),(900,228,201,-34,.55),
            (1024,207,180,-17,.53),(1103,192,167,-16,.5)],"602f32","79483a",.91,3.)
    for s in (-1,1):
        # Rolled sleeve seams bridge the old short jacket and full cuff.
        cuff(gown,s,[(163,1482,-54,80,83),(207,1473,-65,99,99),(251,1468,-67,101,93),
                     (297,1457,-66,93,87),(322,1456,-65,94,88),(370,1455,-65,79,83),
                     (422,1452,-69,74,77),(459,1451,-72,78,82),(478,1456,-69,77,81),
                     (526,1449,-62,69,72),(573,1450,-66,67,66),(617,1447,-64,52,53)],"643133",fold=.049,n=16)
        cuff(cuffing,s,[(531,1451,-64,73,74),(543,1451,-64,78,81),(604,1451,-64,67,69),
                       (655,1449,-63,64,65),(661,1449,-65,52,53)],"41302a",n=15)
        cuff(cuffing,s,[(657,1448,-65,55,53),(670,1448,-65,58,55),(683,1448,-65,49,53)],"d6bf9c",n=13)
        for j in range(4):
            x=553+26*j
            cuffing.oval((s*x,1460,11-j*3),[6,8,6],"c99a57","near",8,4)
        boot_fold(facingtrim,s,94,374,79,91,-47,"422d29","near")
        for j in range(9):
            x=s*(111+6*cos(j*.71))
            y=1161+30*j
            z=127+14*sin(j*.39)
            facingtrim.line([(x,y-11,z),(x+8*s,y,z+5),(x,y+11,z+2),(x-8*s,y,z+1),(x,y-11,z)],
                     1.7,"ac8152","near",1,4)
    belt(facingtrim,buttons,1109,207,180,-14,"472f26")
    # Dark stocking breeches beneath the open coat instead of the
    # scarlet parade panels showing through the lower vent.
    for garment in [lapel,coat]:
        x,y,z=garment.orig.T*1000
        hem=ramp((953-y)/136)*ramp((y-341)/105)
        wash(garment,1.-.65*hem,1.-.41*hem,1.-.43*hem)
    # Hanging signet on the right of the buckle. Keep the hands available
    # for the drinking cup, dialogue and the gatehouse story.
    facingtrim.line([(-146,1112,122),(-159,1040,127),(-141,999,143)],8,"62483b","pelvis",2,6)
    buttons.oval((-141,967,148),(32,41,16),"78583b","pelvis",14,6)
    buckle(buttons,-141,967,159,26,32,"b39251","pelvis",3)
    def outer(v,label,uv,b,j,w):
        x,y,z=v.T.copy()*1e3
        edge=ramp((1484-y)/187)*ramp((y-407)/128)
        v[:,0]-=.00009*x*edge
        skirt=ramp((942-y)/125)
        v[:,2]-=.001*skirt*(z+35)*.39
        v[:,2]-=.00012*z*edge
        return lining(v,1452,.39,65)
    f.accessories=[("edric_court_coat",outer)]
    f.frame=((0,1.56,.005),.738)

def vale(f):
    b=f.actor
    grey=mother(f,width=-1.8,cheek=1.93,lower=-5.91,chin=(-6.2,4.66),bridge=(2.26,-3.44,1.9),
             jaw=2.5,tilt=-2.57,brow=(-7.63,-1.32,.048),lips=2.82,eye=(.8,-1.94,-2.6),
             weather=1.23,base=(.89,.865,.851),arch_tone="635b52",ears=-1.8)
    skin,apron,arms,body,kit=b.parts
    x,y,z=skin.orig.T*1e3
    hollows=hill(abs(x),46,15)*hill(y,1601,31)*ramp(z/63.)
    skin.v[:,2]-=.0053*hollows
    wash(skin,1.-.11*hollows,1.-.156*hollows,1.-.182*hollows)
    trace(grey,[[(x*s,y) for x,y in [(18,1606),(24,1605),(29,1597),(33,1587),(37,1578)]] for s in (-1,1)]+
             [[(5*s,1667),(7*s,1674),(9*s,1686),(14*s,1697)] for s in (-1,1)],skin,"6a4134",.78)
    x,y,z=apron.orig.T*1e3
    high=ramp((y-1520)/90)
    shadow=1-.44*high
    wash(apron,shadow,shadow*.978,shadow*.96)
    # The old stiff front panel becomes the indigo lining. Copy across its
    # actual seam widths from the wool skirt below.
    outer=islands(apron)[0]
    x,y,z=apron.orig[outer].T.copy()*1000
    yy=[384,540,729,844,951,1076,1170,1270,1360,1465]
    rad=np.interp(y,yy,[260,249,233,202,188,166,159,163,173,138])
    dep=np.interp(y,yy,[180,179,173,161,154,146,145,157,148,89])
    turn=x/rad
    apron.v[outer,2]=.001*(dep-(1.-np.cos(turn))*rad*.79+np.sin(x*.05+y*.017)*3.-28.*hill(y,872,136)-27*ramp((y-1220)/105))
    apron.color[outer,:3]*=np.array([.23,.25,.37])
    for p in (arms,body):
        x,y,z=p.orig.T*1000
        top=ramp((y-1026)/137)
        thin=hill(y,1232,154)
        p.v[:,0]-=.000117*x*thin
        p.v[:,2]-=.000087*z*thin
        wash(p,.57-.06*top,.64-.03*top,.77+.072*top)
    shade="343345"
    skirt=woven(f,"Indigo gown","373748",1.03,196,"37353d",3.24)
    shirt_rows=[(984,191,149,-8),(1074,192,153,-11),(1110,179,164,-7),(1208,166,165,-4),
                (1294,178,189,-12),(1364,179,173,-19),(1413,159,145,-24),(1475,132,113,-31),
                (1520,89,94,-28)]
    skirt.band(shirt_rows,shade,"near",31,shade=lambda a,w,c:tint(c,.97+.064*sin(12*a+3*w)),
               contour=lambda p,a,w:p+[0,5*cos(5*a+w),6*sin(11*a+4*w)])
    # Lower sleeveless tabard. Both fronts taper to the original key
    # and pen belt. Keep her real torn cuff clear down to the forearm.
    linen=trim(f,"Waxed flax and parchment","linen",3)
    wool=trim(f,"Archive sleeves","cloth",2)
    beltwork=trim(f,"Repaired pen cases","leather",3)
    iron=trim(f,"Records keys","metal",3)
    facing(linen,[(1018,203,177,-4,.166),(1110,193,184,-6,.172),(1194,187,184,-3,.207),
                   (1288,202,207,-9,.298),(1368,224,185,-16,.432),
                   (1426,209,157,-28,.56),(1475,186,132,-33,.61),
                   (1498,145,118,-41,.75)],"bda27c",3.3,"937551")
    tails(linen,linen,[(356,292,251,-26,.25),(368,299,252,-29,.24),
                 (494,298,248,-29,.216),(671,270,235,-25,.19),(832,241,207,-18,.173),
                 (944,233,200,-12,.17),(1051,202,174,-7,.172)],"bba37e","876e52",1.9,9)
    belt(beltwork,iron,1098,209,198,-9,"503327")
    for s in (-1,1):
        cuff(wool,s,[(161,1417,-57,62,59),(184,1416,-53,78,73),(233,1418,-51,77,71),
                   (312,1414,-52,77,73),(366,1416,-59,81,78),(409,1420,-56,70,68),(445,1417,-48,66,68),
                   (468,1416,-55,77,79),(503,1417,-48,81,76),(518,1418,-50,77,78),
                   (540,1417,-51,53,52)],"3c3a4c",fold=.093)
        cuff(wool,s,[(384,1418,-57,78,78),(395,1417,-56,82,81),(408,1416,-55,73,80),
                  (429,1414,-55,80,75),(435,1414,-54,70,73)],"693b2b")
        wool.line([(s*395,1398,29),(s*409,1384,24),(s*421,1351,8),(s*431,1332,3)],
                      [8,13,11,8],"713e2b","near",2,5,.52)
        for i in (0,1):
            a=.48+.12*i
            roll_edge(linen,[(s*x,y,z) for x,y,z in [(90+i*55,1370,141-28*i),(98+i*56,1461,82-21*i),
                     (98+i*50,1504,-3),(97+i*57,1486,-114),(92+i*41,1416,-171),
                     (73+i*56,1331,-186)]],[24,31,36,35,37,24],"c6af84")
    # The same native pen roll is passed out one pen at a time in the story.
    def fitted(v,label,uv,b,j,w):
        x,y,z=v.T.copy()*1000
        if 'ilver' in label:
            v[:,0]*=1.014
            v[:,1]+=.001*(1.9+3.5*np.cos(x*.18+z*.085))
            v[:,2]*=1.02
        elif 'forehead' in label.lower():
            v[:,2]+=.001*(3.*hill(y,1679,19)*hill(abs(x),31,28)-.64*hill(y,1708,28))
        else:
            v[:,0]+=.022
            v[:,2]+=.044
        return v
    f.accessories=[(n,fitted) for n in ['vale_silver_coils','vales_reading_brow','vales_three_pens']]
    # Short spirals layered into the existing silver coils. Seeded offsets
    # follow a sunflower pattern on top and curved ear-to-ear rows behind.
    for j in range(118):
        a=j*2.39996323
        v=(j+.51)/118
        u=1.-1.356*v
        s=np.sqrt(max(.0,1-u*u))
        cx=87*s*sin(a)
        cy=1678+93*u
        cz=-14+109*s*cos(a)
        if cz>41 and cy<1728-abs(cx)*.33 or cz>-12 and cy<1699:continue
        curl=[]
        for t in np.linspace(.0,1.,11):
            phase=t*tau*(.77+.22*sin(j*1.7))+.91*j
            r=7.8+3.7*sin(j*5.11)
            curl.append([cx+r*cos(phase)*cos(a)+5*t*sin(a),cy+r*sin(phase+a)*.73+t*11,
                        cz-r*cos(phase)*sin(a)+t*9*cos(a)+3.*cos(j*3)])
        grey.line(curl,[3.1+3.9*sin(t*pi) for t in np.linspace(.0,1.,11)],
                  tint("837a75",.92+.22*cos(j*3.719)),"Head",1,4,.83,rough=.27)
    # Iron key opposite the pen pouch.
    buckle(iron,-161,1043,155,16,20,"9c7c4e","pelvis",5)
    iron.line([(-161,1024,155),(-165,970,155),(-163,937,158)],5,"8c744d","pelvis",1,7)
    for k in (947,957):
        iron.line([(-163,k,158),(-181,k,157)],4.8,"776441","pelvis",1,5)
    beltwork.line([(-167,1104,130),(-160,1067,151),(-165,1059,167)],9,"654327","pelvis",2,6)
    f.frame=((0,1.508,.022),.754)

def lining(v,centre,extent,depth):
    x,y,z=v.T.copy()*1000
    compress=ramp((abs(x)-206)/66)*ramp((y-1274)/63)*ramp((482-abs(x))/67)
    v[:,1]-=.001*extent*(y-centre)*compress
    v[:,2]-=.001*extent*(z+depth)*compress
    return v

def merrow(f):
    hair,planes=mature(f,jaw=7.93,gaunt=-10.2,brow=(3.3,-1.47,-.1),lids=(-2.86,-1.2,-1.69),
            nose=(3.26,-1.07,2.6),chin=(-3.44,3.1,3.52),lip=(-.57,1.48),neck=9.65,weather=1.,
            base=(.908,.823,.773),pigment="433029")
    b=f.actor
    skin,coat,shirtfront,arms,hardware=b.parts
    # Reveal the actual scalp on the older steward. Keep the brows and
    # moustache as independent islands, not part of the horseshoe haircut.
    for l in islands(coat):
        x,y,z=coat.orig[l].T*1000
        if y.min()<1590:continue
        if y.max()>1780:
            n=ramp((y-1685)/43)*ramp((z+106)/66)+.21*ramp((y-1780)/22)
            n=np.minimum(1.,n)
            coat.v[l,0]-=.001*x*.23*n
            coat.v[l,1]-=.001*(y-1671)*.27*n
            coat.v[l,2]-=.001*(z+15)*.35*n
        elif len(l)==378:
            coat.v[l,1]-=.0041
            coat.v[l,2]+=.0053
    x,y,z=skin.orig.T*1000
    full=hill(y,1596,37)*ramp((z-7)/44.)
    skin.v[:,2]+=.0028*full
    wash(skin,1.+.05*full,1.-.064*full,1.-.03*full)
    # A thinning, kinked fringe remains behind both ears.
    # Short overlapping waves lie against the scalp. Leave the temple
    # and ear edges unobstructed, extending right to the nape behind.
    for j in range(-9,10):
        a=j/9.
        c=tint("342524",.88+.21*cos(j*4.1))
        hair.line([(a*61,1767-16*a*a+6*sin(j*6.3),-65+34*a*a),
              (a*70+3*cos(j),1741+5*cos(j*2),-87+41*a*a),
              (a*75+9,1720-4*sin(j),-99+44*a*a),
              (a*78-2,1695,-107+46*a*a),(a*75-4,1676+4*sin(j),-105+44*a*a),
              (a*66,1650,-95+41*a*a),(a*63+4*sin(j),1638+5*cos(j*2),-88+42*a*a),
              (a*51+4*cos(j),1626+9*sin(j),-75+33*a*a)],
              [.5,11,13,12,11,10,6.5,.47],c,"Head",2,6,.71,rough=.34)
    for j in range(-6,7):
        a=j/6
        hair.line([(a*39,1784-7*a*a+5*sin(j*3),-61+24*a*a),(a*65,1756+4*sin(j),-89+36*a*a),
              (a*71,1737,-104+38*a*a),(a*71,1696,-112+42*a*a),(a*65+7,1668,-104+41*a*a)],
              [1,8,10,10,2],tint("372624",1+.18*cos(j*3.7)),"Head",2,6,.91,rough=.26)
    for s in (-1,1):
        for j in range(7):
            u=j/6
            hair.line([(s*(63-28*u),1745+17*u,35-97*u),
                     (s*(74-22*u),1755+14*u,17-88*u),
                     (s*(82-15*u),1746-7*u,-4-81*u),
                     (s*(86-9*u),1718+9*u,-21-68*u),
                     (s*(84-21*u),1701+4*u,-37-60*u),
                     (s*(86-21*u),1678-18*u,-46-55*u),
                     (s*(67-18*u),1653-11*u,-50-40*u)],
                    [1,6.,11.,12,11.,9,2],tint("3d302b",1+.23*cos(4*j+.5*s)),"Head",3,6,.86,rough=.29)
        hair.line([(s*71,1742,35),(s*81,1727,24),(s*84,1701,23),
                   (s*83,1684,28),(s*83,1665,26)],[6,10,10,6,1],"3b2a25","Head",2,7,.52,rough=.19)
        for i in range(5):
            hair.line([(s*3,1642-i*1.2,98),(s*13,1641-i*2,105),(s*27,1638-i*2,99),
                      (s*37,1631-i*2,87),(s*41,1624-i*.8,77)],
                      [1.3,4.4,5.2,3.6,1.2],tint("3c2a23",1+.15*sin(i*4)),"Head",2,5,1.12,rough=.2)
    # Take in the old barrel costume across his flank. Preserve the ledgers,
    # worn key and flour caked onto the boots, including their story markers.
    def trim_old(v,label,uv,b,j,w):
        x,y,z=v.T.copy()*1000
        flank=ramp((y-770)/118)*ramp((1395-y)/140)
        v[:,0]-=.001*x*.137*flank
        v[:,2]-=.001*z*.064*flank
        return lining(v,1447,.39,68)
    f.accessories=[("merrows_office_coat",trim_old)]
    for p in (coat,shirtfront,hardware):
        trim_old(p.v,'',None,b,None,None)
        x,y,z=p.orig.T*1e3
        wash(p,1.-.38*ramp((1590-y)/135),1.-.434*ramp((1590-y)/135),1.-.46*ramp((1590-y)/135))
    waistcoat=trim(f,"Wheat linen and pleated waistcoat","linen",2)
    jacket=trim(f,"Steward's fulled brown wool","cloth",2)
    edging=trim(f,"Bottle-green turnbacks","leather",2)
    rings=trim(f,"Dull brass and board markers","metal",2)
    shirt(waistcoat,[(984,263,231,-8),(1078,283,239,2),(1150,278,249,0),
                     (1218,263,238,-1),(1295,238,234,-7),(1375,221,213,-23),
                     (1450,208,182,-37),(1501,172,135,-28),(1564,99,108,-34)],"b69b74",rings)
    facing(jacket,[(770,304,279,-19,.316),(789,307,279,-19,.32),(923,315,278,-9,.34),
             (1041,310,265,-4,.37),(1148,302,267,-2,.41),(1223,294,265,-6,.43),
             (1301,264,252,-12,.49),(1390,253,242,-20,.51),(1483,236,199,-43,.58),
             (1542,186,166,-46,.61),(1575,138,138,-40,.67)],"69503a",7,"413a2a")
    belt(edging,rings,1101,316,273,-12,"533929")
    for s in (-1,1):
        cuff(jacket,s,[(193,1463,-59,65,91),(233,1474,-61,92,96),(274,1466,-63,107,108),
                 (299,1459,-68,103,103),(345,1450,-69,99,97),(371,1448,-65,98,96),
                 (412,1452,-69,81,89),(448,1450,-68,91,90),(489,1452,-67,80,80),
                 (523,1450,-68,81,84),(546,1452,-70,64,71),(564,1451,-72,60,60)],"6c563e",fold=.066)
        # Turned seam above the counting cuffs.
        cuff(edging,s,[(504,1452,-67,86,85),(531,1452,-69,81,84),(541,1452,-69,75,77)],"474634")
        roll_edge(edging,[(s*x,y,z) for x,y,z in [(116,1358,189),(134,1424,149),(167,1491,91),
                  (164,1546,51),(109,1564,64),(108,1546,9),(124,1534,-99),(62,1547,-181)]],
              [4,34,43,17,31,33,41,16],"424032",depth=.36)
    # Tuck the shirt into the front of the trousers.
    jacket.band([(812,179,184,9),(893,256,211,5),(984,274,225,8),(1063,289,233,9)],
             "443831","pelvis",24,shade=lambda a,w,c:tint(c,.91+.094*cos(8*a)))
    # Tie the original animated iron to the belt without changing
    # the grip point Merrow reaches for during the count.
    edging.line([(209,1112,192),(221,1082,211),(243,1049,221),(241,1021,211)],
                [12,13,11,8],"412b1d","pelvis",2,6)
    rings.line([(235,1038,203),(241,1034,222),(251,1023,223),(255,1014,210)],
              5,"84613b","pelvis",2,6)
    waistcoat.band([(1465,123,129,-24),(1501,129,124,-31),(1547,105,96,-31),(1579,93,87,-34)],
             "ad946c","spine_03",22,contour=lambda p,a,w:p+[0,8*sin(a)-27*max(cos(a),0.)**8,0])
    # Reed tally hung on the opposite hip to the original keys.
    for j in range(6):
        h=1130+53*j
        rings.oval((-125,h,231-(h-1130)*.173),[8,8,5],"806144","near",8,4)
    edging.band([(803,66,20,199,-234),(814,72,25,199,-234),(1010,70,24,201,-234),
                    (1022,66,22,201,-234)],"593b27","pelvis",16)
    for i in range(4):
        x=-270+i*23
        z=231-6*abs(i-1.5)
        edging.line([(x,828,z),(x,997,z+3)],4,"946641","pelvis",1,5)
        for j in range([5,3,2,6][i]):
            rings.oval([x,845+19*j,z+4],[6,7,4],"ac8653","pelvis",6,3)
    edging.line([(-207,1111,194),(-229,1023,208),(-232,1004,223)],12,"483221","pelvis",2,6)
    f.frame=((0,1.52,.03),.85)
