"""Kael — a traveller with weathered skin, a yoke cut around the quiver and a
wool mantle which still performs the seven original road and bow poses."""
from loom import *
from bind_body import islands,hill

def mantle(a,t):
    a=np.array(a)
    t=np.array(t)
    front=np.maximum(0.,-np.cos(a))
    back=np.maximum(0.,np.cos(a))
    side=np.sin(a)
    seam=ramp((abs(side)-.61)/.30)
    def point(x,y,z,origin=-28.):return np.stack([x*side,y+0*t,origin-np.cos(a)*z],axis=-1)
    # The upper collar cradles the outside of the coat. The shoulder extends
    # beyond a straight line to make space for the raised draw arm.
    collar=point(82,1564.-48*front+5*side,110+19*front)
    ridge=point(192,1503+27*seam-32*front,153+19*front)
    shoulder=point(218,1454+41*seam-27*front,153+19*front)
    high=38*hill(a,-.55,.59)
    hem=point(219,978+350*np.power(side,2)+203*front+high+21*np.sin(a*3.2),171+13*front,-43)
    p=np.zeros_like(collar)
    # A low-amplitude windless set. Each key in the original shape library
    # still moves the edge independently when the body is in motion.
    u=np.clip(t/.26,0,1)
    for i in range(3):
        p[:,i]=collar[:,i]*(1-u)+ridge[:,i]*u
    p[:,1]+=np.sin(u*pi)*(9+4*seam)
    q=ramp((t-.26)/.74)
    h=ramp((t-.26)/.17)
    p+=(shoulder-ridge)*h[:,None]+(hem-shoulder)*q[:,None]
    # Keep the front panels off the sternum and fold the excess cloth
    # behind the upper arms. Shape the profile into broad radiating gores.
    fold=np.sin(11*a+.64*np.cos(6*a+3*t)+1.4*t)
    gathers=np.cos(18*a-2.2*t)+.37*np.sin(27*a+4*t)
    depth=.75+.25*back
    relief=(5.2*fold+4*gathers+12*(np.abs(fold)**3))*depth*(.42+.89*t)
    p[:,0]+=side*relief
    p[:,1]+=np.cos(5*a-3*t)*3+seam*(3+2*t)
    p[:,1]+=seam*(14.*hill(t,.37,.205)-24.*ramp((t-.51)/.36))
    p[:,0]+=side*seam*9.2*hill(t,.41,.31)
    p[:,2]-=np.cos(a)*relief
    p[:,2]+=front**2*23-14*back**2
    p[:,2]-=18*back*ramp((t-.18)/.35)*ramp((.94-t)/.25)
    p[:,2]-=34*np.maximum(0,np.cos(a))**3*np.exp(-((t-.90)/.17)**2)
    return p

def mantle_skin(a,t,b):
    x,y,z=mantle(a,t).T
    count=len(x)
    bones=np.zeros((count,4),'<i4')
    weights=np.zeros((count,4),'<f4')
    clav=ramp((abs(x)-56)/121)*ramp((y-1224)/204)*.72
    shoulder=ramp((abs(x)-146)/102)*ramp((y-1270)/143)*.46
    spine=ramp((1358-y)/235)*.86
    clav*=1-shoulder
    for side in [-1,1]:
        sel=x*side>=0
        suffix='_l' if side>0 else '_r'
        bones[sel,0]=b.bind.index('clavicle'+suffix)
        bones[sel,1]=b.bind.index('upperarm'+suffix)
    bones[:,2:]=[b.bind.index('spine_02'),b.bind.index('spine_03')]
    weights[:,0]=clav
    weights[:,1]=shoulder
    weights[:,2]=spine*(1.-clav-shoulder)
    weights[:,3]=1.-weights[:,:3].sum(1)
    return bones,weights

def cloak(v,label,uv,b,bones,weights):
    key=label.rsplit(' ',1)[1]
    n=len(v)
    def dress(sel,a,t,d):
        p=mantle(a,t)
        normal=unit(np.stack([np.sin(a),.98-.96*ramp(t/.42),-np.cos(a)],axis=1))
        v[sel]=(p+normal*np.broadcast_to(d,t.shape)[:,None])*.001
        bones[sel],weights[sel]=mantle_skin(a,t,b)
    if key=='wool':
        dress(slice(None),uv[:,0]/4.7,uv[:,1]/4.3,0.)
    elif key=='turned_hem':
        dress(slice(None),uv[:,0]/4.7,uv[:,1]/4.3,np.tile(np.repeat([.8,1.8,1.3],87),2))
    elif key=='facing':
        assert n==628
        dress(slice(0,348),uv[:348,0]/4.7,uv[:348,1]/4.3,np.repeat([.3,-3.6,.3,-3.6],87))
        for start,a in [(348,-2.51),(418,2.4)]:
            sl=slice(start,start+70)
            dress(sl,np.full(70,a),uv[sl,0]/4,np.tile([.55,-3.25],35))
        signs=np.tile([-.014,.014],70)
        dress(slice(488,None),uv[488:,0]/4+signs,uv[488:,1]/4.3,2.5)
    elif key=='thread':
        # Last twelve vertices are the two leather ties on the front panel.
        dress(slice(None,300),uv[:300,0]/4+np.tile([-.0035,.0035],150),uv[:300,1]/4.3,
              np.tile([2.8,2.8,4.1,4.1,2.8,2.8],50))
        move_clasp(v[300:])
    else:
        move_clasp(v)
    return v

def move_clasp(v):
    x,y,z=(a.copy() for a in v.T)
    side=np.where(x>0,2.36,-2.46)
    p=mantle(side,np.full(len(x),.25))*.001
    t=ramp(abs(x)*8)
    v[:,0]+=(p[:,0]-np.where(x>0,.138,-.125))*t
    v[:,1]+=(p[:,1]-1.465)*t
    v[:,2]+=(p[:,2]-np.where(x>0,.052,.069)-.004)*t+.018*(1-t)
    v[:,0]*=.89
    # Place the original toggle, thread and leather over the new padded bib.
    v[:,2]+=.015*ramp((.118-np.abs(v[:,0]))/.065)

def locks(v,label,uv,b,bones,weights):
    x,y,z=(v.T*1000)
    # Shift the sweep and break the blunt hairline at the temple and nape.
    low=ramp((1739-y)/92)
    nape=ramp((-z-21)/40)*low
    wave=1.7*np.cos(9*np.arctan2(x,z+14)+y*.015)
    v[:,0]+=.001*(.65*wave+1.6*np.sign(x)+4*hill(y,1805,37))
    v[:,1]+=.001*(wave-14*nape+2.3*hill(y,1800,27)-3.5*hill(x,27,28)*ramp((z-39)/23))
    v[:,2]+=.001*(3*np.sign(z+8)-2*nape+wave)
    comb=v.reshape(76,11,8,3)
    center=comb.mean(axis=2,keepdims=True)
    tangent=(center[:,9]-center[:,7])
    for j,row in enumerate(comb):
        a=j*1.819
        crown=ramp((center[j,3,0,1]-1.68)/.139)
        t=np.linspace(0,1.,11)[:,None,None]
        row[:]=center[j]+(row-center[j])*(1.-.48*t**2)
        row[:]+=t**2*tangent[j]*(.28+.41*cos(a))
        row[:,:,0]+=(.008*crown*np.sin(t*pi)+.0028*sin(a)*t)[:,:,0]
        row[:,:,1]-=(.007*ramp(t)*ramp((1.760-center[j,3,0,1])/.095))[:,:,0]
    return v

def features(body):
    skin,detail,coat,hands,boots,kit=body.parts
    for p in (skin,detail):
        x,y,z=p.orig.T.astype(float)*1000
        a=abs(x)
        f=ramp((z-9)/44)
        nose=f*hill(x,0,16)*hill(y,1658,29)
        orbit=f*hill(a,34,19)*hill(y,1696,15)
        arch=f*hill(a,28,26)*hill(y,1714,14)
        crease=f*hill(x,0,11)*hill(y,1715,15)
        cheek=f*hill(a,47,21)*hill(y,1678,21)
        drawn=f*hill(a,41,19)*hill(y,1641,23)
        jaw=hill(y,1603,27)*hill(a,40,26)*ramp((z+11)/45)
        chin=f*hill(y,1592,21)*hill(x,0,26)
        mouth=hill(y,1621,12)*hill(a,25,14)*f
        neck=ramp((1610-y)/57)*ramp((y-1489)/48)
        temple=hill(y,1710,50)*ramp((a-35)/40)
        ear=hill(y,1685,47)*ramp((a-60)/27)*ramp((36-z)/28)
        ridge=1.25*cheek-.8*nose+2.5*arch-.9*crease-2.1*drawn+4.8*chin+2.3*jaw
        brow=hill(y,1733,12)*ramp((z-42)/22)*hill(a,32,30)
        p.v[:,0]+=.001*(np.sign(x)*(3.4*jaw+1.5*cheek-1.85*drawn+2.5*temple-6*ear+2.8*chin-1.9*nose+1.7*neck)+.91*nose+.4*chin)
        p.v[:,1]+=.001*(-1.55*nose+1.75*mouth-.85*jaw-.8*chin-4.*brow+3*ear)
        p.v[:,2]+=.001*(ridge+1.4*neck+3.8*mouth+.8*orbit-1.1*ear)
        if p is detail:
            # Reduce the lifted brow and waxed tips of the old moustache.
            row=(y>1723)&(y<1742)&(z>66)&(a<58)
            p.v[row,1]-=.001*(8.-.05*a[row])
            p.v[row,2]-=.0064
            bristle=(y<1642)&(y>1613)&(z>64)&(a<39)
            p.v[bristle,0]*=.91
            p.v[bristle,2]-=.0028
            p.tint(np.column_stack((1-.14*bristle,1-.065*bristle,1-.04*bristle)))
            # The keeper and ring use the same authored atlas as the rest of
            # the equipment. Keep both, taking the white edge down to brass.
            groups=islands(p)
            hip=np.concatenate([groups[2],groups[7],groups[8]])
            assert len(hip)==311 and abs(x[hip].mean()+170)<3 and max(y[hip])<1116.
            p.color[hip,:3]*=[.61,.52,.39]
            continue
        eyes=p.influence('Face_Eye_L','Face_Eye_R')
        lash=p.influence('Face_LidUpper_L','Face_LidUpper_R')
        p.v[:,2]+=.0009*eyes+.00077*lash
        p.v[:,1]-=.00073*lash
        p.v[:,1]+=.00085*hill(y,1622,6)*hill(a,17,8)*f
        # A little sun and real structure in the planes around the eye.
        orbital=hill(y,1692,19)*hill(a,33,21)*f
        lips=hill(y,1622,7)*hill(a,8,20)*f
        stubble=ramp((1640-y)/26)*ramp((y-1550)/37)*ramp((z-6)/65)
        factor=(1.-.12*orbital-.13*crease-.12*drawn-.26*stubble-.16*lash-.13*temple-.14*neck)
        # Sun and wind darken the forehead and outer face. The nose and
        # lip planes retain their own pigment. No makeup over the eye atlas.
        temple_beard=hill(a,63,14)*hill(y,1647,27)*ramp((z-5)/18.)
        cheek_beard=ramp((1621+20*(a/68)**2-y)/19)*ramp((z-12)/24.)
        pores=.019*np.cos(x*.41+.27*y)*np.sin(z*.47+.13*y)+.02*np.sin(.68*y+.37*x)
        pigment=1.-.134*temple_beard-.078*cheek_beard-.04*hill(y,1752,29)+pores*.88
        factor*=1.+ramp((y-1479)/80)*(pigment*.93-1)
        factor=factor*(1-eyes)+eyes
        p.tint(np.column_stack([factor*(.96+.015*cheek),factor*(.985-.026*cheek-.04*nose-.15*lips),factor*(.99-.035*cheek-.025*nose-.075*lips+.06*stubble)]))
    # A broader upper trunk tapering into his load-bearing waist. The forearm,
    # palm and their sockets stay put.
    for p in [coat,kit]:
        x,y,z=p.orig.T*1000
        a=abs(x)
        chest=hill(y,1370,129)*ramp((249-a)/60)
        waist=hill(y,1161,112)*ramp((212-a)/47)
        arm=hill(a,325,140)*ramp((y-1330)/65)
        p.v[:,0]+=x*.001*(.045*chest-.03*waist)
        p.v[:,1]+=.001*arm*(y-1456)*.060
        p.v[:,2]+=.001*((z+19)*(.05*chest-.04*waist)+arm*(z+64)*.085)
        p.tint(np.column_stack([1-.094*arm,1-.04*chest,1+.048*chest]))
    x,y,z=boots.orig.T*1000
    cuff=ramp((y-265)/90)
    boot_lace=.011*np.sin(y*.22)*ramp((y-86)/45)*ramp((293-y)/45)
    boots.v[:,2]+=np.sign(z+18)*boot_lace*.22
    boots.tint(np.column_stack([.79+.10*cuff,.72+.06*cuff,.71+.13*cuff]))

def beard(f):
    hair=f.add("Road beard and temples","hair")
    face=f.actor.parts[0]
    z=Foreground(face)
    from facial import arch,growth
    growth(hair,face,1621,"4f382d",4.1,.70,.78,soft=True)
    for side in [-1,1]:
        # A broken upper line, emulating cropped dark stubble. The tips tuck
        # into the shell instead of crossing the animation of the lips.
        for j in range(27):
            u=6+j*2.12+.46*sin(j*1.53)
            y=1605+24*(u/70)**1.7+23*(u/70)**5-9*hill(u,22,15)+sin(j*4.8)
            strand=[]
            for t in (0, .45, 1):
                x=side*(u-t*(.88+2.1*sin(j*1.31)))
                height=y+2+2.1*sin(j*1.42)-t*(9+2.2*cos(j*1.61))
                front=z(x,height)
                strand.append([x,height,front+.6+t*2.7])
            if min(q[2] for q in strand)>19:
                hair.line(strand,[.13,.78,.27],['705341','543a29','755440'][j%3],'Head',1,4)
        arch(hair,face,side,[(10,1717),(16,1719),(24,1722),(32,1724),(40,1724+side),(48,1723+side),(55,1719)],"493529",3.97)
        for j in (0,1):
            arch(hair,face,side,[(12,1719+j),(19,1721+j),(25,1723+j),(38,1724+j),(49,1723+j)],["604736","422e22"][j],1.13)
        # A narrow, uneven overlap keeps the sideburn continuous when
        # the lower cheek moves. Sample the side of the actual face.
        points=face.v[islands(face)[0]]*1000.
        for j in range(6):
            lock=[]
            for k in range(5):
                y=1680-11*k+j*1.1
                depth=16+3*j+2.61*k
                dist=((points[:,1]-y)/7)**2+((points[:,2]-depth)/8)**2
                surface=np.max(points[:,0]*side-dist*1.1)
                lock.append([side*(surface+2.+.82*cos(j+k)),y,depth])
            hair.line(lock,[.75,2.41,2.02,1.8,.27],['584034','674736','50382a'][j%3],'Head',2,5,.94)
        # Give each receding temple a continuous dark hairline. Shorter locks
        # break the hard polygon silhouettes without crossing an eyebrow.
        for j in range(4):
            path=[]
            for t in (0.,.25,.52,.74,1.):
                xx=side*(18+j*11+11*t)
                yy=1789-4*j-5*side-t*(19+j*2.9)
                front=z(xx,yy)
                if front>0:path.append([xx,yy,front+1.4+cos(t*pi)])
            if len(path)==5:
                hair.line(path,[4.3,5.5,4.8,3,.16],["3b3027","503d31","3b2c21","513d2d"][j],"Head",2,7,.55,ref=[1,0,0],rough=.15)
        # Blend into the lower edges of the upper lip without a pointed tail.
        for i in range(9):
            x=side*(3+i*3.1)
            y=1637-8.1*(i/8)**1.5+.8*sin(i*3.77)
            u=x+side*4
            p=[[x,y,z(x,y)-1],[u,y-4,z(u,y-4)+.9],[u+side*2,y-8,z(u+side*2,y-8)+1]]
            hair.line(p,[.73,2.33,.46],['423126','4f3d2f','35261e'][i%3],'Head',2,4)
        # Stronger sideburn and broken wisps at the hairline.
        for j in range(3):
            off=j*3
            hair.line([(side*72,1733,31-off),(side*78,1716,28-off),(side*73,1691,24-off),(side*69,1658+j*4,27-off*.8),(side*66,1632+j*5,35-off*.67)],
                [4,6,6.5,5.8,2.7],['3e3129','38291e','513c2e','392c23'][j],'Head',3,6,.69,rough=.13)
        for i in (1,2):
            tone=['35281f','4d3c2e','634936','473325'][i]
            x=(i-1)*12
            points=[(side*(23+x*.2),1821,-9),(side*(46+x*.62),1803,40-x),
              (side*(54+x*.53),1782,68-x*.75),(side*(43+x*.67),1767,83-x*.6),(side*(30+x*.7),1759+5*i,65-x*.3)]
            hair.line(points,[2,5.4,6,4.7,.42],tone,'Head',3,6,.71,rough=.11)

def wardrobe(f):
    cowl=f.add("Faded storm collar","cloth")
    def tip(p,t):
        neck=.72*ramp((p[1]-1535)/51)
        side=ramp((abs(p[0])-54)/109)*.54
        return {'neck_01':neck,'spine_03':1.-neck-side,'clavicle_l' if p[0]>0 else 'clavicle_r':side}
    # Fold down the rear of the hood. The opening at the throat leaves room
    # for the sternum closure and does not move with the chin.
    grid=[]
    for j,(h,rx,rz) in enumerate([(1581,64,71),(1591,79,81),(1576,92,102),(1558,105,116),
                           (1559,123,117),(1546,147,134),(1524,156,144),(1513,144,139),(1505,125,128)]):
        row=[]
        for i in range(37):
            a=-2.81+5.69*i/36
            drop=max(0,-cos(a))**2*(51+j*4)+max(0,cos(a))**4*(20+4*j)
            fold=(sin(7*a+.9*j)*3+cos(11*a)*3+sin(2*a-.4*j)*6)
            p=[(rx+fold)*sin(a),h-drop+6*sin(3*a+j*.6)+sin(a)**2*9,-25-(rz+fold)*cos(a)]
            row.append(cowl.vertex(p,tint("4c5241",.89+.09*sin(j*2-a)+.11*cos(a*6+j*.5)+.04*cos(a*14+j)),tip(p,0)))
        grid.append(row)
    cowl.rows(grid,False,True)
    belt=f.add('Oil rubbed shoulder harness','leather')
    brass=f.add("Peened fittings","metal")
    for p in (belt,brass):p.basis=2
    cowl.band([(1583,56,72,-25),(1595,74,99,-26),(1580,84,103,-24),(1560,86,93,-19),(1535,99,104,-19),(1495,113,125,-19)],"414739",tip,30,
              lambda a,t,c:tint(c,.97+.12*cos(t*tau*2+a*1.37)+.094*cos(8*a+6*t)),
              lambda v,a,t:v+[3*sin(4*a),-max(0,cos(a))**3*(33+16*t)+9*sin(a+.4)+3*sin(3*a),4*cos(a*5)])
    # The old mantle has an open neck and deliberately separate folded
    # facings. A backed gambeson covers the gap to the moving shoulders.
    def bib(p,a,t):
        forward=max(0,cos(a))
        p[1]-=forward**4*(29+43*t)+6*sin(a+.6)
        p[2]+=forward*(5+7*sin(4*a+5*t)+1.5*cos(a*14))
        return p
    cowl.band([(1556,88,106,-23),(1549,115,124,-26),(1533,158,137,-24),
               (1520,192,148,-22),(1492,198,150,-21),(1451,182,153,-18),
               (1434,157,154,-18),(1417,125,138,-13)],"3d473b",tip,40,
              lambda a,t,c:tint(c,.79+.15*sin(4*a+t*4)+.058*cos(14*a+6*t)),bib)
    # The lower fold sits inside the working strap and in front of the
    # jerkin. This continuous lining closes the gap during a forward reach.
    def lining(p,a,t):
        p[2]+=max(0,cos(a))*(.85+3.*sin(a*14+t*1.6))
        p[1]+=7*sin(a*2+t)-10*max(0,cos(a))
        return p
    def lining_weight(p,t):
        bend=.80*ramp((t-.34)/.66)
        return {"spine_02":bend,"spine_03":1.-bend}
    cowl.band([(1491,170,143,-22),(1447,184,158,-18),(1402,192,159,-19),
               (1368,189,161,-19),(1344,181,162,-20),(1312,178,158,-21),
               (1291,170,149,-18),(1277,165,139,-21)],"3c4437",lining_weight,32,
              lambda a,t,c:tint(c,.66+.21*t+.09*cos(a*15+.41*t)+.073*sin(t*tau*2+a)),lining)
    # Keep the cloak's original leather tie and its moving toggle. Place
    # the new tongue over that strap rather than stacking a second one.
    for x,y,z in [(-84,1471,135),(67,1468,146)]:
        brass.oval([x,y,z+2],[3.6,3.6,2.9],"b29261",tip([x,y,z],0),8,4)
    link=[(-9+13*cos(a),1435+14*sin(a),151+2*cos(a)) for a in np.linspace(0,tau,15)]
    brass.line(link,2.8,'9c8158','spine_03',1,6)
    brass.line([(-19,1425,153),(-10,1438,155),(-4,1449,152)],[1.9,2.22,1.4],"b0925e","spine_03",1,6)
    # A broad strap crosses the quilted coat, with a pair of keeper studs.
    band=[(-141,1101,62),(-118,1167,94),(-69,1248,133),(-35,1286,148),(22,1351,152),
        (88,1426,142),(138,1482,125),(167,1528,87),(172,1551,39),(177,1558,-24),
        (161,1558,-104),(145,1505,-169),(110,1412,-202),(58,1336,-247),(-16,1222,-253),(-89,1106,-235)]
    def tie(p,t):
        side=ramp((p[0]-45)/88)*ramp((p[1]-1355)/160)*.52
        low=ramp((1340-p[1])/213)
        return {"spine_03":1.-low-side,"spine_02":low,"clavicle_l":side}
    belt.line(band,[14,16,18,20,21,21,22,22,23,23,22,21,20,20,19,18],"60432f",tie,3,8,.20,ref=[1,-1,0],rough=.06)
    for x,y,z in [(40,1372,154),(50,1383,153),(72,1357,-239),(65,1347,-244)]:
        brass.oval([x,y,z],[4.2,4.2,3],"95714a",tie([x,y,z],0),8,4)
    # Brass tongue and two worked strips at the back of a leather kidney belt.
    for j,h in enumerate((1072,1104)):
        belt.band([(h+15,153,141,-19),(h+12,160,143,-19),(h-12,159,145,-19),(h-16,154,142,-19)],"59402f","pelvis",36,
                  lambda a,t,c:tint(c,.82+.22*abs(t*2-1)+.11*sin(4*a)),
                  lambda p,a,t:p+[3*sin(6*a),9*sin(a+.26),3*cos(5*a)])
    for z in (135,-167):
        pts=[(-32,1103,z),(-32,1070,z),(32,1070,z),(32,1103,z),(-32,1103,z)]
        brass.line(pts,4,'aa8754',"pelvis",1,6)
        brass.line([(-22,1087,z),(6,1087,z+np.sign(z)*5),(38,1087,z)],[1.3,2.9,2.1],"99805b","pelvis",1,5)
    # Saddle-leather loop through the stock hip ring, on its pelvis bind.
    belt.line([(-145,1109,46),(-154,1083,76),(-162,1043,93),(-169,1001,109),
               (-169,991,113),(-170,984,105),(-170,990,96),(-165,1031,77)],
              [8,13,14,13,12,11,11,10],"64492e","pelvis",2,7,.33,ref=[1,0,0])
    for h,z in [(1074,83),(1014,110)]:
        brass.oval([-170+(h-1014)*.211,h,z],[3,3.2,2.94],"a18451","pelvis",8,4)
    for sign in (-1,1):
        suffix="_l" if sign==1 else "_r"
        bone="lowerarm"+suffix
        for k in range(2):
            x=sign*(501+114*k)
            # The sleeve widens and slopes toward the elbow. Seat the
            # leather on its actual ellipse at each of the two elevations.
            belt.line([(x+q*sign,1449+k,-76+9*k) for q in [-10,-6,6,10]],
                      [50-13*k,62-14*k,62-14*k,50-13*k],"654534",bone,1,18,.996,close=True)
        for j in range(2):
            h=148+j*17
            belt.band([(h+9,50,67,-60,sign*112),(h+4,53,75,-60,sign*112),(h-7,51,71,-60,sign*112)],"543a28","calf"+suffix,16)

def design(f):
    features(f.actor)
    beard(f)
    wardrobe(f)
    f.accessories=[("kael_travel_cloak",cloak),("kael_hunter_hair",locks)]
    f.frame=((0,1.573,.01),.635)
