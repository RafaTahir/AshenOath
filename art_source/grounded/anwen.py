"""Anwen. Fit to the 76-bone prepared keeper, in millimetres before the 0.9297 rig scale."""
from loom import *
from bind_body import hill, ramp, islands

def face(body):
    face,brow=body.parts[2:4]
    for s in (face,brow):
        x,y,z=s.orig.T.astype(float)*1000
        a=abs(x)
        front=ramp((z-28)/52)
        # Shorter lower third, less angular mass over the buccal fat pad.
        # Use the same continuous displacement through the split UV seams.
        jaw=hill(y,1569,38)*ramp((a-15)/31)*ramp((z+12)/51)
        mouth=hill(y,1596,19)*hill(a,24,12)*front
        orbit=hill(y,1664,12)*hill(a,31,17)*front
        arch=hill(y,1688,15)*hill(a,31,23)*front
        cheek=hill(y,1639,23)*hill(a,43,25)*front
        nose=hill(y,1635,30)*hill(x,0,15)*front
        chin=hill(y,1565,32)*hill(x,0,28)*front
        temple=hill(y,1690,57)*ramp((a-38)/32)
        ear=hill(y,1620,32)*ramp((a-60)/17)*(1-ramp((z-25)/35))
        s.v[:,0] += .001*np.sign(x)*(-6.9*jaw-1.3*cheek-4.5*ear+1.5*temple-1.8*nose+mouth)
        s.v[:,1] += .001*(3.2*chin+3.35*mouth-1.1*arch+2.3*cheek+1.1*jaw)
        s.v[:,2] += .001*(2.9*chin+1.4*mouth-2.8*nose+1.4*cheek+.7*orbit-.2*arch)
        if s.color is not None:
            # Rosy bridge and cheeks, warmer lips, natural orbital falloff.
            t=hill(y,1597,6)*hill(x,0,22)*front
            lid=hill(y,1672,7)*hill(a,30,19)*front
            f=1-.12*arch-.22*lid-.15*hill(y,1550,20)*front-.17*temple
            s.tint(np.column_stack([f*(.97-.045*cheek),f*(1.04+.15*cheek-.15*t),f*(1.055+.09*cheek-.04*t)]))
    eye=face.influence('Face_Eye_L','Face_Eye_R')
    lid=face.influence('Face_LidUpper_L','Face_LidUpper_R')
    lower=face.influence('Face_LidLower_L','Face_LidLower_R')
    x,y,z=face.orig.T*1000
    # Centre the iris beneath the individual aperture. Keep the original
    # eye pivot, tear duct and blink bones. Ease the upper lid over the iris.
    face.v[:,0]+=.00124*np.sign(x)*eye
    face.v[:,2]+=.00136*eye+.00067*lid
    face.v[:,1]-=.00072*lid-.00027*lower
    socket=hill(abs(x),31,17)*hill(y,1665,8)*ramp((z-66)/23)
    lash=socket*lid
    iris=hill(abs(x),30,7)*hill(y,1664,6)*eye
    tone=1.-.17*eye+.23*iris-.17*lash-.04*lower
    face.tint(np.column_stack((tone,tone*(1.-.043*iris),tone*(1.-.02*iris))))
    # Several small UV islands on the earlier neck share the former outfit's
    # piping and collar. Resample them on an adjacent plain section of the
    # SAME head atlas, including the two panels beneath the jaw hinges.
    x,y,z=face.orig.T*1000
    for rows in islands(face):
        if y[rows].max()>1580 or y[rows].min()>1520: continue
        uv=np.column_stack((89.+.50*x[rows]+.30*z[rows],325.-.46*(y[rows]-1510)))
        face.uv[rows]=uv/1024.
        face.color[rows,:3]*=np.array([.92,.89,.89])
    # Shift the rim of the large cheek charts off the two old gold seams.
    for rows in islands(face):
        if y[rows].min()>1520 or y[rows].max()<1660 or z[rows].max()<70: continue
        u,v=face.uv[rows].T.copy()*1024
        if x[rows].mean()>0:
            t=ramp((854-v)/27)*ramp((420-u)/35)
            face.uv[rows,1]+=(t*10.)/1024.
        else:
            t=ramp((450-v)/25)*ramp((u-604)/35)
            face.uv[rows,1]+=(t*13.)/1024.
    # Suppress the old neck piping in the broad cheek side-charts.
    for rows in islands(face):
        if y[rows].min()>1540 or y[rows].max()<1680: continue
        uv=face.uv[rows].copy()
        ratio=ramp((1611-y[rows])/45)*ramp((62.-z[rows])/40)
        if np.mean(x[rows])<-22:
            face.uv[rows,0]+=.022*ratio
            face.uv[rows,1]+=.014*ratio
            face.color[rows,:3]*=np.column_stack((1+.045*ratio,1+.16*ratio,1+.15*ratio))
        # Leave original jaw, cheek and ear landmarks intact.
    blend_charts(face,body.path)
    # Give the heavy skirt real gores and a stronger lower sweep. Keep cuffs
    # and the belt clear. No change to wrist, ankle or foot positions.
    garment=body.parts[0]
    x,y,z=garment.orig.T*1000
    a=np.arctan2(x,z)
    skirt=ramp((1100-y)/520)*ramp((y-183)/65)*ramp((np.hypot(x,z)-70)/70)
    seam=1+.115*skirt+skirt*(.058*np.cos(11*a+y*.002)+.036*np.sin(17*a-.12))
    garment.v[:,0]*=seam
    garment.v[:,2]*=seam
    garment.v[:,1]+=.001*(4*np.sin(a*7)+4*np.cos(2*a))*skirt
    # Pull the upper garment closer under the diagonal wool wrap.
    yoke=ramp((y-1230)/80)*ramp((1492-y)/32)*ramp((247-abs(x))/48)
    garment.v[:,2]*=1-.062*yoke
    for slot in body.parts[:2]:
        x,y,z=slot.orig.T*1000
        chest=ramp((y-1400)/75)*ramp((143-abs(x))/55)*ramp((z+35)/66)
        slot.v[:,2]-=.024*chest
        slot.v[:,1]-=.029*chest
        peak=ramp((y-1370)/42)*ramp((160-abs(x))/40)*ramp((70-z)/31)
        slot.v[:,1]-=.014*peak

def blend_charts(face,work):
    # Balance the exposed neck across the split UV charts using the retained
    # colour texture. Sample in scene-linear and bias the two sides together
    # without flattening the painted variations within each chart.
    import bpy
    from pathlib import Path
    atlas=work/'atlases'/Path(face.info['texture']).name
    image=bpy.data.images.load(str(atlas),check_existing=True)
    w,h=image.size
    rgb=np.empty(4*w*h,'<f4')
    image.pixels.foreach_get(rgb)
    rgb=rgb.reshape(h,w,4)[::-1,:,:3]
    uv=np.floor(face.uv*[w,h]).astype(int)
    rgb=np.maximum(.025,rgb[uv[:,1]%h,uv[:,0]%w,:])
    rgb=rgb**(1./2.2)
    pos,lookup=np.unique(np.round(face.orig,5),axis=0,return_inverse=True)
    lookup=lookup.ravel()
    # A large cheek chart continues down the left side of the throat.
    # Correct its warm cast gradually behind the angle of the mandible.
    x,y,z=face.orig.T
    area=ramp((1.594-y)/.033)*ramp((.089-z)/.039)*ramp((y-1.483)/.021)
    area*=ramp((rgb[:,1]-.34)/.115)
    target=np.array([.656,.504,.38])
    ratio=np.clip(target/np.maximum(rgb*face.color[:,:3],.036),.78,1.25)
    face.color[:,:3]=np.clip(face.color[:,:3]*(1.+.83*area[:,None]*(ratio-1.)),0.,1.)
    select=(pos[:,1]>1.497)&(pos[:,1]<1.615)&(pos[:,2]<.078)
    for i in np.flatnonzero(select&(np.bincount(lookup)>1)):
        idx=np.flatnonzero(lookup==i)
        y,z=pos[i,1:]
        if (face.norm[idx]@face.norm[idx].T).min()<.92:continue
        colour=rgb[idx]*face.color[idx,:3]
        weight=.97*ramp((1.604-y)/.046)*ramp((.076-z)/.023)
        target=colour.mean(0)*(.98+.02*weight)
        change=np.clip(target/np.maximum(.012,colour),.74,1.24)
        face.color[idx,:3]=np.clip(face.color[idx,:3]*(1.+weight*(change-1.)),0.,1.)

def plait(layer,guide,width,side,colour):
    # Braid the three sections over and under along a pinned guide.
    points=cubic(guide,5)
    dirs=unit(np.gradient(points,axis=0))
    cross=np.array([0.,1.,0.])
    frames=[]
    for j,v in enumerate(dirs):
        axis=unit(np.cross(v,cross))
        cross=unit(np.cross(axis,v))
        frames.append((axis,cross))
    for t in range(3):
        strand=[];thick=[]
        for j,(axis,cross) in enumerate(frames):
            p=j/(len(points)-1)
            r=width*(.5+.5*sin(p*pi)**.4)
            a=j*1.02+tau*t/3
            strand.append(points[j]+cross*sin(a)*r*.68+axis*sin(2*a)*r*.31)
            thick.append(r*(.47+.045*cos(a)))
        layer.line(strand,thick,colour[t],"Head",1,6,.90,rough=.12)

def keeper_hair(f):
    hair=f.add('Braid and knot','hair')
    rows=[]
    for j in range(12):
        row=[]
        for i in range(40):
            a=tau*i/40
            # Slightly off-centre part. The hairline opens above both ears.
            lat=-.26+.94*max(0,cos(a))**1.45-.65*max(0,-cos(a))**1.75
            lat+=.05*sin(3*a)-.066*exp(-((min(abs(a-.12),tau-abs(a-.12)))/.18)**2)
            h=lat+(1.565-lat)*j/11
            w=.9+sin(a*13+1.15*h)*.08+sin(a*4-2*h)*.06
            row.append(hair.vertex([91*sin(a)*cos(h),1690+123*sin(h),15+110*cos(a)*cos(h)],tint("776552",w),"Head"))
        rows.append(row)
    hair.rows(rows,True,True)
    tones=["74675b","a89988","948779","c1b39d","8e8070","b9a893","756e66"]
    for side in [-1,1]:
        # Fan the roots over the dome rather than cutting them all at the part.
        # Depth and height at the crown follow an ellipse to keep the head round.
        for j in range(12):
            w=j/11
            ph=.49+1.4*w
            lift=cos(j*1.7+side)*3
            xoff=5+3*sin(j*1.17)
            points=[(xoff-side*4,1690+107*sin(ph),16+97*cos(ph)),
              (xoff+side*(5+6*w),1692+121*sin(ph),16+111*cos(ph)),
              (side*(30+6*w)+xoff*.42,1693+119*sin(ph+.08)+lift,18+109*cos(ph+.08)),
              (side*(56+4*w),1692+100*sin(ph+.1)+lift,12+94*cos(ph+.14)),
              (side*(75-6*w),1682+78*sin(ph+.12)+lift+4*side,11+86*cos(ph+.32)),
              (side*(84-12*w),1660+61*sin(ph+.25)+lift,14+76*cos(ph+.88)),
              (side*(81-21*w),1663+38*sin(ph+.2)+lift,-35-54*w),
              (side*(57-30*w),1630+32*w,-78-23*w)]
            hair.line(points,[2,7,9,10,10,10,9,3],tones[(j+side)%7],"Head",3,7,.72,rough=.07)
            if j%2==0:
                offset=np.array([[0,0,0],[0,5*sin(ph),5*cos(ph)],[2*side,8*sin(ph+.1),8*cos(ph+.04)],[5*side,6*sin(ph+.1),6*cos(ph+.14)],[7*side,4,2],[7*side,2,0],[2*side,0,-4],[0,0,0]])
                hair.line(np.array(points)+offset,[.1,1.1,1.8,1.6,1.8,1.6,1,.2],"d7ccba","Head",3,4)
        # A little lifted edge on either side of the part. Both roots disappear
        # under the fringe. Allow the left side to fall more heavily.
        for j in range(4):
            h=j*3+side*3
            lock=[(4*side+3,1748,96),(side*13+5,1752+h,108),(side*28,1756+h,108),(side*48,1745+h,103),
                  (side*67,1725+h,87),(side*77,1705+h,60),(side*89,1696+h,27),(side*84,1680,-15)]
            hair.line(lock,[.7,4,6,6,5,6,5,1],['ac9880','9f886e','7b644f','c4ad94'][j],"Head",3,6,.78,rough=.079)
        # Asymmetric uncombed locks, tucked behind the lower braid.
        for j in range(3):
            s=j-1
            ribbon=[(side*13+3,1753+3*j,99),(side*(38+s*5),1750+4*j,109),
                    (side*(58+s*4),1737+6*j,97),(side*(64+5*j),1713+3*j,82),
                    (side*(73+4*j),1690-6*side,59),(side*(82+2*j),1679-8*side,1)]
            hair.line(ribbon,[.24,2.11,2.33,1.57,1.05,.2],['ac9c85','897c6c','c6b7a0'][j],"Head",3,5,.81,rough=.16)
        for j in range(9):
            q=(j+.05)/9
            hair.line([(2*side,1806,-15),(side*(3+43*q),1812-23*q,-39),
                       (side*(5+56*q),1757-8*q,-96+24*q),
                       (side*(5+54*q),1695,-108+24*q),
                       (side*(15+32*q),1654,-97+17*q),(side*(10+20*q),1626,-86)],
                      [1,8,10,11,9,4],tones[(7-j*2)%7],"Head",2,6,.78,rough=.075)
        plait(hair,[(side*58,1757,90),(side*86,1725,60),(side*91,1681,5),(side*85,1653,-41),(side*58,1627,-80),(side*13,1629,-95)],11.5,side,["78614d","b8a288","96826e"])
        # Ear tendrils are rooted and taper at the point of release.
        for j in range(3):
            hair.line([(side*69,1743,77),(side*75,1714,74),(side*(76+j*3),1682,65),(side*(69+j*5),1658,61),(side*(73+j*3),1642-j*4,63),(side*(72-5*j),1607+15*j,66+5*j)],[4,4,3,2,1,.12],tones[j+1],"Head",3,5)
        for i in range(5):
            q=i/4
            hair.line([(side*71,1734+8*q,58),(side*81,1713+17*q,52),(side*89,1691+18*q,29),
                       (side*88,1670+21*q,-19),(side*80,1649+27*q,-51),
                       (side*55,1632+22*q,-86),(side*28,1620+16*q,-98)],
                      [3,4,5,5,6,7,2],tones[i],"Head",2,6,.68,rough=.12)
        # Escaped fine hairs leave the braid, then settle against a cheek.
        for j in (0,2):
            hair.line([(side*55,1730+6*j,91),(side*(71-2*j),1706,86+j*4),
            (side*(76-j),1685,78+j*3),(side*(73-j*2),1661,71+j*4),
            (side*(65-j),1640,77+j*4),(side*(70-j*3),1619+j*9,77+j*4)],
            [.6,1,.85,.7,.65,.09],tones[j+1],"Head",3,3)
    hair.oval([0,1619,-94],[56,42,40],"695744","Head",18,10)
    for k in range(3):
        path=[]
        for a in np.linspace(0,2.5*pi,23):
            w=1-.074*a
            path.append([51*w*cos(a+k*2.1),1619+39*w*sin(a+k*2.1),-105-30*(1-w)-9*cos(a*3)])
        hair.line(path,9.5,["a28a6f","84705f","ab947b"][k],"Head",1,7,.9,rough=.10)
    pin=f.add("Bone bodkin","horn")
    pin.line([(-41,1601,-108),(0,1625,-122),(51,1640,-114)],[1.1,2.2,2.8],"c1a880","Head",2,6)
    pin.oval([50,1640,-114],[5,6,5],"b09059","Head",7,4)

def expression(f):
    brow=f.add("Ash brows","hair")
    for side in (-1,1):
        # These ride the same eyebrow controls as the face surface.
        name="Face_Brow_"+("L" if side==1 else "R")
        x=[10,18,28,36,44,51,56]
        for j in range(2):
            y=[1683,1684,1686,1688+side,1689+side,1687,1684]
            z=[117,116,114,111,105,98,91]
            brow.line([(s*side,v+j*2.4,u+1.2) for s,v,u in zip(x,y,z)],[.3,2.26,2.65,2.46,1.78,.86,.08],["584334","806957"][j],name,2,5,.56,ref=(0,1,0))

def wrap(f):
    shirt=f.add("Linen standing collar")
    def fall(p,t):
        collar=ramp((p[1]-1455)/63)
        clav=ramp((abs(p[0])-72)/122)*.74
        side='clavicle_l' if p[0]>0 else 'clavicle_r'
        return {'neck_01':collar*.73,side:clav,'spine_03':1-collar*.73-clav}
    def notch(p,a,t):
        p[1]-=(1-t)**1.1*(4*cos(a)+57*max(0,cos(a+.12))**21-11*sin(a)**2)
        p[0]+=2*cos(a*6)
        return p
    shirt.band([(1521,46,45,1),(1534,58,59,0),(1535,61,62,1),(1504,69,67,3),
                (1479,71,71,4),(1458,76,78,4),(1390,99,96,0)],"ae9678",fall,40,
                lambda a,t,c:tint(c,(1+.06*cos(a*11+t*2))*(1.13-.49*t-.11*cos(t*tau*2))),notch)

    for s in [-1,1]:
        shirt.line([(s*35,1525,48),(s*26,1504,61),(s*15,1480,73),(s*7,1455,84),(s*3,1430,89)],
                   [2,4,5,4,3],"c4ad89",fall,2,5,.64)
    shawl=f.add('Charcoal broadcloth')
    # Offset fold lines. The two selvages cross at the heart rather than
    # forming concentric rings above the shoulders.
    def fold(p,a,t):
        front=max(0,cos(a))
        back=max(0,-cos(a))
        p[1]-=(11+22*t)*sin(a+.32)+front*(30+43*t)+back**3*(24+44*t)
        p[1]+=(31*sin(a)**2)*(t**1.6)+sin(a*4+4*t)*4
        drape=2.7*cos(10*a+t*1.6)+4*cos(4*a+3*t)+5*cos(15*t+a*1.8)+2*sin(19*a+7*t)
        p[0]+=sin(a)*drape
        p[2]+=cos(a)*drape-5*back
        return p
    def velvet(a,t,c):
        return tint(c,.9+.08*cos(4*a-7*t)+.09*cos(13*a+t*6)-.25*cos(5*pi*t+1.76*sin(a))+.08*sin(a*11+t*3)+.15*t)
    levels=[(1509,65,59,-8),(1514,82,81,-8),(1506,108,104,-6),(1493,129,113,-5),
        (1491,144,121,-3),(1496,162,134,-7),(1489,181,145,-9),(1466,200,150,-8),
        (1464,219,160,-6),(1451,231,173,-4),(1435,233,173,-5),(1393,233,182,-4),(1390,217,160,-3)]
    shawl.band(levels,'423e43',fall,48,velvet,fold)
    # Drape over the far shoulder and tuck behind the upper arm.
    for k in range(2):
        seam=[]
        for a in np.linspace(-1.67,1.56,26):
            t=.38+k*.215
            u=t*(len(levels)-1)
            vals=np.array(levels[int(u)])*(1-u%1)+np.array(levels[int(u)+1])*(u%1)
            y,x,z,o=vals
            seam.append(fold(np.array([(x+3)*sin(a),y+1,(z+4)*cos(a)+o]),a,t))
        shawl.line(seam,[2.2]+[7-1*k]*24+[2.1],['464149','5a5050','504749'][k],fall,1,7,.75,ref=[0,1,0],rough=.06)
    for a in np.arange(0,tau,.073):
        p=fold(np.array([233*sin(a),1393,182*cos(a)-4]),a,11/12)
        q=p+np.array([2*sin(a),-7-9*(.5+.5*sin(19*a)),4*cos(a)])
        shawl.line([p+[0,2,0],(p+q)*.5,q],[1.25,.86,.20],'75645a',fall,1,3)
    # Thin lapped edging to suggest the split fronts above the belt.
    for sign in [-1,1]:
        shirt.line([(sign*x,y,z) for x,y,z in [(70,1313,159),(46,1240,151),(38,1192,144),(21,1133,138),(3,1089,135)]],
                   [10,8,9,8,4],"495266","near",3,6,.52,ref=[1,0,0])
        cuff='lowerarm_'+('l' if sign>0 else 'r')
        for j in range(3):
            # End the binding before the rolled edge of the linen at 548 mm.
            t=sign*(507+15*j)
            shirt.line([(t-8*sign,1415,-50),(t,1415,-50),(t+9*sign,1415,-50)],
                 [56-j,61-j,55-j],['4e4643','967859','3c4655'][j],cuff,2,16,.92,rough=.055,close=False)
    strap=f.add("Scuffed edges","leather")
    for y in (1016,1047):
        strap.band([(y+3,160,139,6),(y,162,140,6),(y-3,161,139,6)],'855a39','pelvis',34,
            lambda a,w,c:tint(c,.96+.22*sin(5*a)+.19*cos(a*16)+.16*(.5-w)),
            lambda v,a,t:v+[0,8*sin(a+.45),4*cos(a*4)])
    metal=f.add("Buckles and brass","metal")
    for center,radius,colour in [([3,1036,151],23,'a27a4e'),([143,970,121],9,'92714f')]:
        pts=[np.array(center)+[radius*sin(a),radius*cos(a),2*sin(a)] for a in np.linspace(0,tau,19)]
        metal.line(pts,3,colour,"pelvis",1,6)
    metal.line([(-6,1034,155),(12,1036,157),(28,1037,154)],[1,2,1.2],"aa875c",'pelvis',2,6)
    # Leather gaiters and crossed laces.
    for side in [-1,1]:
        leg="foot_"+("l" if side==1 else "r")
        for k in range(4):
            t=k/3
            p=[side*111,117-60*t,1+62*t]
            for j in [-1,1]:
                strap.line([np.array(p)+[x,-.15*abs(x)+x*j*.22,-.31*abs(x)] for x in [-37,-17,0,19,37]],
                      3.1,"62432e",leg,1,5)
        strap.band([(145,43,58,-67,side*111),(153,49,61,-66,side*111),(140,53,61,-63,side*111),(112,55,74,-61,side*111)],'593925',leg,14)

def riding_hem(f):
    # The original hem hangs from the pelvis, with a void between its edge
    # and each ankle. Use the matching C05 tailoring block for the inner
    # stockings, and give this robe its own longer sweep over the knee.
    from bind_body import Body
    source=Body(f.actor.path,'C05')
    body=f.actor.parts[0]
    def weight(y):
        upper=float(ramp((y-430)/180))
        hip=float(ramp((y-626)/247))
        return (1.-upper,upper*(1.-hip),hip)
    inside=f.add('Darned stockings')
    boot=f.add('Turned leather gaiter','leather')
    for side,suffix in [(1,'l'),(-1,'r')]:
        ankle='foot_'+suffix
        shin='calf_'+suffix
        leg='thigh_'+suffix
        for name in [ankle,shin,leg]:
            assert np.allclose(source.skeleton[name],f.actor.skeleton[name],atol=.003)
        data=source.parts[2]
        cloth=data.v[(data.influence(leg,shin)>.5)&(data.v[:,1]<.85)]*1000.
        def fit(pos,w):
            k,t,h=weight(pos[1])
            return {shin:k,leg:t,'pelvis':h}
        fitted=[(123,36,45,-73,111*side),(167,45,50,-71,111*side),
                (218,42,47,-68,111*side),(276,47,54,-66,111*side),
                (345,55,63,-62,111*side),(411,59,68,-60,111*side)]
        for y in (465,504,539,564,601,642,693,743,794,841):
            patch=cloth[abs(cloth[:,1]-y)<48]
            assert len(patch)
            x,z=np.percentile(patch[:,[0,2]],(3,97),axis=0).T
            fitted.append((y,min(75,max(53,np.ptp(x)/2)), min(82,max(55,np.ptp(z)/2)),z.mean(),x.mean()))
        inside.band(fitted,'393537',fit,14,lambda a,t,c:tint(c,.88+.1*cos(5*a+t*22)+.09*sin(2*a)))
        boot.band([(123,43,52,-72,111*side),(166,50,58,-72,111*side),
            (182,48,54,-71,111*side),(221,48,51,-66,111*side),(256,51,56,-65,111*side),
            (277,52,59,-66,111*side),(284,54,59,-66,111*side),(286,47,54,-66,111*side)],
            '4d3426',lambda pos,w:{shin:min(1,w*3+.65),ankle:max(0,.35-w*3)},16,
            lambda a,t,c:tint(c,1.+.10*cos(7*a)+.26*sin(19*t)),
            lambda v,a,t:v+np.array([1.8*sin(3*a),4.6*sin(2*a)*t,2.2*cos(a)]))
    # New bindings only for verified robe vertices. Never modify the boots,
    # belt, authored torso, sockets or any element of the facial rig.
    x,y,z=body.orig.T*1000
    mask=(y<869)&(y>153)&(body.influence("pelvis")>.49)
    assert mask.sum()>1500
    body.refit_skin=np.flatnonzero(mask)
    # Give each ankle its own pocket of cloth on the back sweep. With
    # cross-leg blending on the outside of the calf, the opposite foot
    # used to pull the entire rear of the skirt through a moving boot.
    rear=ramp((18.-z)/91.)
    loop=ramp((875.-y)/523.)*ramp((y-153)/55.)
    bell=hill(abs(x),117.,92.)
    sweep=(57.+46.*bell+9.*np.cos(.059*x+.009*y))*rear*loop
    body.v[mask,2]-=.001*sweep[mask]
    body.v[mask,2]+=.017*(loop*ramp((z-29)/89.))[mask]
    for i in body.refit_skin:
        k,t,h=weight(y[i])
        # A shared centre strip stretches over the two kneecaps.
        softness=72.-39.*rear[i]*ramp((797.-y[i])/228.)
        left=.5+.497*np.tanh(x[i]/softness)
        weights=[('calf_l',left*k),('calf_r',(1-left)*k),('thigh_l',left*t),
                 ('thigh_r',(1-left)*t),('pelvis',h)]
        assert sum(v>0 for b,v in weights)<=4
        for j,(name,value) in enumerate(sorted(weights,key=lambda e:-e[1])[:4]):
            body.bones[i,j]=body.bind.index(name)
            body.weights[i,j]=value

def keeper_layers(body):
    """Repin the shawl end and put the blue under-sleeve inside the linen."""
    shell,trim=body.parts[:2]
    # Identify continuous pieces across the tiny UV splits. Do not merge
    # the native points or the skin weights on opposite sides of a seam.
    _,labels=np.unique(np.round(shell.orig,4),axis=0,return_inverse=True)
    labels=labels.ravel()
    triangles=labels[shell.tri]
    links=np.arange(labels.max()+1)
    for _ in range(128):
        old=links.copy()
        lowest=links[triangles].min(1)
        for corner in triangles.T:
            np.minimum.at(links,corner,lowest)
        links=links[links]
        if np.array_equal(old,links): break
    groups=links[labels]
    sizes=np.bincount(groups)
    def piece(n):
        ids=np.flatnonzero(sizes==n)
        assert len(ids)==1, ("Revisit the keeper pattern", n)
        return np.flatnonzero(groups==ids[0])

    # Several thin triangles crossed the atlas' black gutters. Use large
    # matching islands of her own linen, slate and skin. Preserve the fine
    # colour grain and the normals without duplicating the texture.
    def grain(rows,mid,span):
        u=shell.orig_uv[rows]
        uv=(u-u.min(0))/np.maximum(np.ptp(u,axis=0),1.e-6)
        shell.uv[rows]=(np.array(mid)+(uv-.5)*span)/1024.
    for size in (597,607):
        hand=piece(size)
        assert np.min(abs(shell.orig[hand,0]))>.607
        # Across the palm along the metacarpals, then from heel to tips.
        x,y,z=shell.orig[hand].T*1000.
        shell.uv[hand,0]=(429.+(abs(x)-720.)*.146)/1024.
        shell.uv[hand,1]=(754.+(z+41.)*.112+(y-1400.)*.019)/1024.
    for size in (629,623):
        cuff=piece(size)
        grain(cuff,(382,755),(9,17))
        # Extend to cover the inside of the wrist when it turns palm up.
        t=ramp((abs(shell.orig[cuff,0])-.576)/.029)
        shell.v[cuff,0]+=np.sign(shell.v[cuff,0])*.012*t
        for col,axis in ((1,1.418),(2,-.052)):
            shell.v[cuff,col]=axis+(shell.v[cuff,col]-axis)*(1.-.15*t)
    for size in (413,421):
        sleeve=piece(size)
        assert np.min(abs(shell.orig[sleeve,0]))>.16
        grain(sleeve,(249,855),(32,16))
        t=ramp((abs(shell.orig[sleeve,0])-.482)/.062)
        for col,axis in ((1,1.417),(2,-.054)):
            shell.v[sleeve,col]=axis+(shell.v[sleeve,col]-axis)*(1.-.28*t)

    # There are two layers of dark wool. Tuck the inside one, including
    # its matching basting, below the clavicle-weighted outer folds.
    for part,rows in [(shell,piece(2470)),(trim,np.arange(trim.n))]:
        x,y,z=part.orig[rows].T*1000.
        side=ramp((abs(x)-106.)/115.)*ramp((y-1190.)/133.)
        part.v[rows,0]*=1.-.19*side
        part.v[rows,1]-=.040*side+.008*ramp((y-1360.)/62.)
        part.v[rows,2]*=1.-.073*side
    tail=piece(404)
    assert shell.orig[tail,2].max()<-.10
    x,y,z=shell.orig[tail].T*1000.
    fall=ramp((1400.-y)/282.)
    shell.v[tail,0]-=.021*fall
    shell.v[tail,2]+=.048*fall
    grain(tail,(238,726),(31,15))
    # Stitch the loose end to the lower back. A single spine_03 binding
    # was cantilevering all 36 cm of cloth out through thin air on a bow.
    shell.refit_skin=np.concatenate((shell.refit_skin,tail))
    for row,drop,height in zip(tail,fall,y):
        lumbar=ramp((1260.-height)/155.)*.84
        shell.bones[row]=[shell.bind.index('spine_03'),shell.bind.index('spine_02'),shell.bind.index('spine_01'),0]
        shell.weights[row]=[1.-drop,drop*(1.-lumbar),drop*lumbar,0.]

def design(f):
    face(f.actor)
    keeper_hair(f)
    expression(f)
    wrap(f)
    riding_hem(f)
    keeper_layers(f.actor)
