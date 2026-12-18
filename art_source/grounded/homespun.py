"""Greyfen women. The five principal women's masks share a bind topology.
Move the actual lid, socket rim and tear duct together with the eye controls.
All work clothes retain animation, pocket and injury owners.
"""
from court import *
from fieldwork import collar

def mother(f, *,width,cheek,lower,chin,bridge,jaw,tilt,brow,lips,eye,weather,base,arch_tone,ears=0):
    skin,d=f.actor.parts[:2]
    for p in [skin,d]:
        x,y,z=p.orig.T*1000
        a=abs(x)
        forward=ramp((z+3)/50)
        temples=hill(y,1672,56)*ramp((a-28)/38)
        high=hill(y,1638,23)*hill(a,45,25)*ramp((z+28)/56)
        mid=hill(y,1605,31)*hill(a,54,33)*ramp((z+26)/49)
        mouth=hill(y,1584 if f.actor.id!='C05' else 1576,10)*hill(a,22,13)*forward
        mandible=hill(y,1571,29)*ramp((a-17)/29)*ramp((z+20)/45)
        tip=hill(y,1611,28)*hill(x,0,15)*forward
        socket=hill(y,1656,16)*hill(a,35,21)*forward
        arching=hill(y,1678,12)*hill(a,30,25)*forward
        root=hill(y,1666,19)*hill(a,4,9)*forward
        point=hill(y,1556,21)*hill(a,0,26)*forward
        ear=ramp((a-67)/21)*hill(y,1631,39)*ramp((27-z)/22)
        throat=hill(y,1515,58)
        u=(tilt+.013*x)*mouth
        p.v[:,0]+=.001*np.sign(x)*(width*temples+cheek*high+lower*mid+bridge[0]*tip+jaw*mandible+eye[0]*socket+ear*ears+1.5*throat)
        p.v[:,1]+=.001*(bridge[1]*tip+u+cheek*.4*high+chin[0]*point+2*ear+eye[1]*socket)
        p.v[:,2]+=.001*(2*high+min(lower*.45,0)*mid+bridge[2]*tip+chin[1]*point+1.6*throat+2.7*arching+eye[2]*socket+lips*mouth+.45*jaw*mandible)
        if p is d:
            for s in (-1,1):
                mask=p.influence('Face_Brow_'+('L' if s>0 else 'R'))
                p.v[:,1]+=(brow[0]+s*brow[1]-(a-30)*brow[2])*.001*mask
                p.v[:,2]-=.0021*mask
        else:
            lids=p.influence('Face_LidUpper_L','Face_LidUpper_R')
            eyes=p.influence('Face_Eye_L','Face_Eye_R')
            orbit=hill(y,1643,13)*hill(a,34,24)*forward
            resp=hill(y,1579 if f.actor.id!='C05' else 1570,7)*hill(x,0,24)*forward
            shadow=(1.-.13*socket-.093*throat-.11*lids-.089*root-.07*temples-
                    .055*mid-.115*orbit*weather-.054*tip-.075*mandible)
            shadow=shadow*(1.-eyes)+eyes*1.12
            wash(p,shadow*base[0]+.028*high,shadow*base[1]-.062*high-.18*resp-.017*tip,
                 shadow*base[2]-.026*high-.074*resp-.028*tip)
    trim=f.add("Lid lines, brows and creases","hair")
    surface=Foreground(skin)
    for s in [-1,1]:
        h=1682+brow[0]+s*brow[1]
        arch(trim,skin,s,[(10,h-.5),(18,h+3),(30,h+4),(43,h+2.1-9*brow[2]),(55,h-3-18*brow[2])],arch_tone,3.8+.5*weather)
        lid='Face_LidUpper_'+('L' if s>0 else 'R')
        blink=skin.influence(lid)
        lane=skin.v[(blink>.20)&(skin.v[:,2]>.061)]*1000
        if len(lane)>4:
            points=[]
            for x in np.linspace(lane[:,0].min()+1,lane[:,0].max()-1,8):
                band=lane[np.abs(lane[:,0]-x)<5]
                if len(band)<1:continue
                y=band[:,1].min()+.58
                depth=surface(x,y)
                if depth>63:points.append((x,y,depth+.05))
            if len(points)>3:
                trim.line(points,[.13+.89*sin(t*pi) for t in np.linspace(0,1,len(points))],
                          tint(arch_tone,.90),{lid:.74,'Head':.26},2,5,.82,[0,1,0])
        if weather>.82:
            eyes=[]
            for i in range(2):
                eyes.append([(s*x,1651-3*i+(x-51)*(.05-.24*i)) for x in (46,49,54,59,64)])
            eyes.append([(s*x,1649-.33*(52-x)-3*sin(pi*(x-21)/31)) for x in (21,29,36,44,48,52)])
            trace(trim,eyes,skin,"8d5948",.69*weather)
    return trim

def apron(v,label,uv,b,j,w):
    x,y,z=v.T.astype(float)*1000
    baker=b.id=='C11'
    # Follow the new cloth through to the embroidered surfaces and pockets,
    # offsetting every layer consistently relative to its old surface.
    t=ramp((y-738)/350)
    collar=ramp((y-1250)/185)
    blend=ramp((y-360)/175)
    heights=[325,465,630,798,943,1080,1190,1260,1350,1418]
    if baker:
        scale=1.-.23*t+.052*collar
        yy=y+23-17*t
        crown=np.interp(y,heights,[218,211,204,193,204,211,219,224,221,163])
        old_z=np.interp(y,heights,[171,171,145,174,220,226,233,231,210,176])
        width=np.interp(y,heights,[264,280,256,245,266,253,238,229,217,211])
        floor=-2.
    else:
        scale=1.-.161*t+.012*collar
        yy=y+8-14*t
        crown=np.interp(y,heights,[211,212,211,187,161,145,151,163,163,119])
        old_z=np.interp(y,heights,[168,155,139,149,149,143,151,151,151,130])
        width=np.interp(y,heights,[282,282,256,226,213,189,190,179,187,162])
        floor=-9.
    v[:,0]*=scale
    v[:,1]=.001*(yy+3.5*np.sin(x*.06)*(1.-t))
    off=sin(1.)*np.sin(x*.048+y*.008)*2.1*(1.-.62*t)
    ratio=x*scale/width
    wide=np.sqrt(np.maximum(.034,1.-.86*ratio*ratio))
    ease=.40 if label=="apron" else .80
    v[:,2]=.001*(floor+(crown-floor)*wide+(z-old_z)*ease+off+(6 if label!="apron" else 0))
    # Keep the front layer consistently outside of the pleats as the
    # supporting leg travels forward beneath it.
    v[:,2]+=.001*(24*hill(y,828,160)+12*hill(y,558,240))
    return v

def woven(f,note,tone,scale,low,lining,twist,low_edge=0):
    # Pleats at the hem broaden toward the calf. Share the support between
    # legs over the front panel so a single stride does not invert it.
    garment=trim(f,note,"cloth",3)
    p=f.actor.parts[3]
    x,y,z=p.orig.T*1000
    cloth=(y<917)&(y>266)
    move=ramp((964-y)/438)*ramp((y-293)/112)
    p.v[:,0]-=.00019*x*move
    p.v[:,2]-=.00013*(z+19)*move
    # The older front slit and hip yoke sit UNDER the new bell skirt.
    # At a long stride the seat and pocket lining can cross the outer cloth.
    # Fit both waist surfaces against the pelvis, keeping limbs untouched.
    for part in (f.actor.parts[2],p):
        px,py,pz=part.orig.T*1000
        hip=ramp((py-681)/156)*ramp((1145-py)/137)
        part.v[:,0]-=.001*px*.24*hip
        part.v[:,2]-=.001*(pz+14)*.23*hip
    lining_zone=ramp((y-low+28)/71)*ramp((876-y)/127)
    p.v[:,2]-=.001*(z+23)*.12*lining_zone
    shadow=1-.39*ramp((471-y)/146)
    wash(p,shadow,shadow*.92,shadow*.94)
    def pattern(p,a,w):
        r0=(1.-w)
        wave=(sin(13*a+w*twist)+.46*cos(19*a+.36*w))*r0
        p[0]+=wave*12*sin(a)
        p[1]+=r0*(7*sin(7*a)+9*sin(2*a)+low_edge)
        p[2]+=r0*wave*10*cos(a)
        return p
    def bind(p,w):
        x,y,z=p
        thigh=ramp((1044-y)/293)
        calf=ramp((628-y)/326)
        left=ramp((x+135)/270)
        if calf>0:
            return {'calf_l':left*calf,'calf_r':(1-left)*calf,
                    'thigh_l':left*(1-calf),'thigh_r':(1-left)*(1-calf)}
        return {'pelvis':1.-thigh,'thigh_l':left*thigh,'thigh_r':(1.-left)*thigh}
    # The older work skirts include a slit facing and separate hem tapes.
    # Fit those eight source islands inside the new lining. Identical knee
    # weighting keeps narrow tapes from escaping on a high seated bend.
    strips=[]
    for region in islands(p):
        if y[region].min()<280 and y[region].max()>425 and z[region].min()>0:
            strips.extend(region)
    assert len(strips)==156
    p.refit_skin=np.asarray(strips)
    for j in strips:
        t=float(ramp((905-y[j])/300))
        p.v[j,0]*=1.-.24*t
        p.v[j,2]=p.v[j,2]*(1.-.36*t)-.023*t
        p.v[j,1]+=.115*ramp((331-y[j])/164)
        weights=sorted(bind(p.v[j]*1000.,None).items(),key=lambda pair:-pair[1])
        weights+= [('pelvis',0.)]*(4-len(weights))
        p.bones[j,:]=[p.bind.index(bone) for bone,value in weights]
        p.weights[j,:]=[value for bone,value in weights]
    def shade(a,w,c):
        return tint(c,(.89+.095*sin(13*a+w*twist)+.06*cos(5*a-w*2.)+.05*cos(16*a)+
                   .03*cos(2*w+a))*(.82+.18*ramp(w*6)))
    def r(y,x,z,m):
        s=1.+(scale-1.)*ramp((y-380)/609)
        return (y,x*s,z*s,m)
    garment.band([r(low,254,205,-39),r(low+4,268,217,-39),r(low+24,271,217,-39),
                  r(438,279,213,-34),r(517,266,206,-32),r(635,247,199,-30),
                  r(743,219,179,-25),r(839,198,154,-20),
                  r(896,203,163,-18),r(993,183,139,-10),r(1058,164,122,-10)],tone,bind,38,shade,pattern)
    garment.band([r(low-36,243,192,-37),r(low-31,259,204,-36),r(low+45,257,202,-36)],lining,bind,37,shade,pattern)
    return garment

def badge(m,s,x,y,z,scale,color):
    for j in range(3):
        rho=scale*(1.-.2*j)
        m.oval((x+s*2*j,y-j*scale*.74,z),[rho,rho*.83,rho*.37],tint(color,1+.19*j),"near",7,4)

def trim_apron(f):
    b=f.actor
    dress=b.parts[1]
    panel=islands(dress)[0]
    dress.v[panel]=apron(dress.v[panel],"apron",None,b,None,None)
    x,y,z=dress.v[panel].T*1000
    stain=.83+.054*np.cos(x*.063+y*.064)+.04*np.cos(x*.18-y*.043)-.185*ramp((605-y)/223)
    dress.color[panel,:3]*=np.column_stack((stain,stain*.96,stain*.86))
    kit=b.parts[4]
    sel=(kit.v[:,2]>.097)&(kit.v[:,1]<1.48)
    kit.v[sel]=apron(kit.v[sel],"kit",None,b,None,None)
    if b.id=='C11':
        ky=kit.v[sel,1]*1000
        kit.v[sel,2]+=.001*(43*hill(ky,897,138)+19*hill(ky,1044,85))

def mira(f):
    b=f.actor
    t=mother(f,width=1.,cheek=1.53,lower=-4.55,chin=(-4.9,5.4),bridge=(1.1,-2.6,1.25),
             jaw=-1.5,tilt=-1.15,brow=(-8.6,.6,-.034),lips=1.7,eye=(-1.25,-.5,-.1),
             weather=.8,base=(.95,.92,.94),arch_tone="30221e",ears=-1.)
    trim_apron(f)
    # Retain the pinned braid and give it a wider, lower tail falling
    # across the back, linked to the same bone groups as its root.
    def hair(v,label,uv,b,j,w):
        x,y,z=v.T.astype(float)*1000
        tail=ramp((1660-y)/341)
        v[:,0]+=(-60*tail+(x-25)*.22*tail)*.001
        v[:,1]-=.001*tail*48
        v[:,2]-=.001*tail*58
        return v
    f.accessories=[("mira_work_braid",hair),("mira_stillroom_apron",apron)]
    dye=b.parts[1]
    for region in islands(dye):
        if len(region)==150:
            dye.v[region]=hair(dye.v[region],"",None,b,None,None)
    hair=f.add("Ridged waves to the braid","hair")
    for i in range(-7,8):
        a=i/7.
        hair.line([(a*48,1748-8*a*a,61),(a*73,1770-42*a*a,17),
                   (a*86,1760-62*a*a,-42),(a*88,1730-68*a*a,-79+47*a*a),
                   (a*56,1661+23*a*a,-124+28*a*a),(a*31,1649,-132+14*a*a)],
                   [6,14,13,14,11,4],tint("302527",.9+.13*cos(2*i)),"Head",3,6,.78,rough=.19)
    for side in (-1,1):
        for i in range(8):
            a=i/7
            h=1739+17*sin(pi*a)-36*a
            hair.line([(side*(6+a*9),1741+29*a,76-98*a),
                       (side*(43+24*a),h+14,78-88*a),
                       (side*(66+21*a),h-14,60-a*104),
                       (side*(78+7*a),1698-33*a,31-121*a),
                       (side*(80-30*a),1660-27*a,-21-98*a),
                       (side*(55-20*a),1626+16*a,-95-11*a),
                       (side*19,1625,-117)],
                      [6.,13,11,13,12,10,2.],tint("302323",.93+.17*sin(i*1.9)),
                      "Head",2,7,.81,rough=.29)
        # Two free, swept wisps and a lighter catch at the temple.
        for j in range(2):
            hair.line([(side*31,1749,87),(side*60,1723,81),(side*(71+j*4),1690,51),
                       (side*(66+j*9),1666,52),(side*(77+j*6),1638,24),(side*(74-j*5),1611,34),
                       (side*(79-3*j),1596-12*j,23)],
                       [4.1,5,3.9,3.,2.2,1.45,.4],["382723","5b4438"][j],"Head",3,6,.91,rough=.20)
    shirt=b.parts[2]
    x,y,z=shirt.orig.T*1000
    arm=ramp((abs(x)-114)/84)*ramp((y-1273)/93)*ramp((554-abs(x))/64)
    shirt.v[:,1]+=(y-1416)*arm*.00025
    shirt.v[:,2]+=(z+55)*arm*.00024
    wash(shirt,.98-.012*arm,.96-.28*arm,.95-.32*arm)
    skirt=woven(f,"Mira's moss skirt","5c5538",1.02,254,"794a36",2.7)
    body=b.parts[3]
    x,y,z=body.orig.T*1000
    above=ramp((y-848)/150)
    wash(body,1.-.24*above,1.-.085*above,1.-.19*above)
    blouse=trim(f,"Rust linen to the elbow","linen",2)
    belt=trim(f,"Measuring cup and sling","leather",3)
    brass=trim(f,"Old brass","metal",3)
    herbs=trim(f,"Wound roots and sachets","linen",3)
    for s in [-1,1]:
        cuff(blouse,s,[(172,1418,-52,59,59),(204,1415,-53,74,77),(269,1418,-53,80,78),
                       (340,1413,-57,73,76),(381,1416,-54,82,76),(428,1416,-54,67,66),
                       (451,1415,-59,72,72),(477,1415,-59,63,67)],"96563c",fold=.099)
        cuff(blouse,s,[(421,1416,-52,75,81),(438,1415,-55,82,86),(450,1413,-54,74,79),
                       (468,1415,-53,81,76),(484,1413,-54,71,73),(496,1414,-54,57,61)],"985a3c")
        # Support the apron corners directly under the shoulder seams.
        lateral=[(s*x,y,z) for x,y,z in [(111,1380,132),(104,1444,68),(105,1484,-6),(95,1492,-88),(60,1411,-145),(44,1371,-146)]]
        roll_edge(skirt,lateral,23,"61583d")
        roll_edge(skirt,[(x-14*s,y+2,z+(5 if z>0 else -5)) for x,y,z in lateral],2.7,"92865a",depth=.9)
    belt.band([(1043,165,142,4),(1046,176,151,6),(1088,169,144,4),(1091,154,134,4)],
              "624530","pelvis",28,contour=lambda p,a,w:p+[0,7*sin(a*2.+.5),0])
    buckle(brass,-7,1064,164,26,18,"bc9758","pelvis",4.)
    roll_edge(belt,[(159,1003,84),(138,1114,130),(46,1244,168),(-56,1342,185),(-91,1416,116),
                     (-116,1471,61),(-114,1501,-52),(-101,1455,-114),(-69,1396,-147),(80,1181,-116),(157,1049,-72)],
              13.5,"6e472f")
    # Wooden medicine measure and gathered plants.
    belt.band([(880,36,37,78,172),(887,42,42,78,172),(984,43,43,78,172),(990,47,47,78,172),
               (992,39,39,78,172),(894,35,35,78,172)],"704931","pelvis",14,
               shade=lambda a,w,c:tint(c,.78+.15*cos(7*a)+.09*sin(a)))
    for height in [899,971]:
        brass.band([(height-5,44,44,78,172),(height+4,44,44,78,172)],"937147","pelvis",14)
    roll_edge(belt,[(142,1060,107),(136,1031,129),(156,975,105)],7,"492f20","pelvis")
    for i in range(15):
        a=i*2.414
        dx=cos(a)
        dz=sin(a)
        herbs.line([(181+36*dx,1039+28*dz,5+27*dz),(188+12*dx,967,5+14*dz),
                    (188+30*dx,897,5+37*dz),(194+45*dx,834+39*dz,5+46*dz),
                    (200+46*dx,769+40*dz,4+55*dz)],
                  [5,4,3.1,2.4,.4],tint("bb8c46",.83+.23*cos(a)),"pelvis",2,4,rough=.34)
    for i in range(2):
        cx=-172+39*i
        cy=936+42*i
        herbs.band([(cy-73,3,4,103,cx),(cy-58,40,32,103,cx),(cy-17,52,39,104,cx),
                    (cy+27,32,24,105,cx+7),(cy+61,12,15,102,cx+23),(cy+76,22,22,105,cx+27)],
                   ["9e8556","b4a486"][i],"pelvis",11,shade=lambda a,w,c:tint(c,.81+.16*cos(a*5)))
    f.frame=((0,1.5,.024),.736)

def nessa(f):
    b=f.actor
    mother(f,width=-1.7,cheek=-2.9,lower=-13.9,chin=(-1.75,5.3),bridge=(-.86,1.3,1.25),
           jaw=-7.7,tilt=3.52,brow=(-7.9,1.,.085),lips=1.06,eye=(-3.38,2.1,-1.52),
           weather=.46,base=(.92,.87,.84),arch_tone="6d3927",ears=-4.6)
    trim_apron(f)
    dress=b.parts[1]
    skin=b.parts[0]
    x,y,z=skin.orig.T*1000
    side=hill(y,1607,36)*ramp((abs(x)-30)/38)*ramp((z+26)/49)
    skin.v[:,0]-=.001*np.sign(x)*side*8.3
    skin.v[:,2]-=.001*side*3.6
    # Bring the carried blade to her side, keeping the open-work scabbard.
    for region in islands(dress):
        x,y,z=dress.orig[region].T*1000
        if y.mean()>=1540 or len(region)==1218:continue
        if x.mean()>180:
            dress.v[region,0]=x*.00058+.067
            dress.v[region,2]=z*.00075-.065
            dress.v[region,1]-=.015
    panel=islands(dress)[0]
    x,y,z=dress.v[panel].T*1000
    overwash=ramp((y-1153)/25)
    dress.color[panel,:3]*=np.column_stack([1.-.73*overwash,1.-.70*overwash,1.-.55*overwash])
    # The skirt passes the near thigh first on a right step.
    # Keep the apron and its trim lifted clear of that fold.
    dress.v[panel,2]+=.001*(43*hill(y,897,138)+19*hill(y,1044,85)+11*hill(y,738,162)*hill(abs(x),132,93))
    skirt=woven(f,"Oven red skirt","85422e",1.21,244,"b0815f",3.7)
    hair=f.add("Baker's auburn crown","hair")
    # A plait crosses each side of the kerchief then gathers below the knot.
    for s in [-1,1]:
        for j in range(3):
            path=[]
            for a in np.linspace(0,pi*.914,50):
                turn=8.94*a+j*tau/3
                r=6.4*sin(turn)
                path.append([s*(89+r)*sin(a),(1696+46*cos(a)+8*cos(turn)+5*s*sin(a)),(106+r)*cos(a)-13])
            hair.line(path,6.5,tint("8a4126",1.12-.17*j),"Head",1,6,rough=.17)
        hair.line([(s*10,1733,95),(s*42,1729,85),(s*71,1706,53),(s*89,1680,32),
                   (s*85,1640,30),(s*95,1625,33),(s*88,1597,28)],
                  [4.4,10,8,6.2,3.6,2.8,.61],"8c3920","Head",3,7,.76,rough=.24)
    # Deep-set, rolled hair softens the exposed neck seam.
    for q in islands(dress):
        if len(q)==150 and dress.orig[q,1].min()>1.70:
            dress.v[q,0]*=.86
            dress.v[q,2]*=.88
            dress.v[q,1]-=.016
    for j in range(7):
        a=(j-3)*.39
        x=50*sin(a)
        hair.oval((x,1611+11*sin(a),-97-19*cos(a)),[17,28,24],tint("74341c",1+.12*sin(5*a)),"Head",9,5)
    def tie(v,label,uv,b,j,w):
        x,y,z=v.T.astype(float)*1000
        peak=ramp((y-1684)/78)
        v[:,0]+=x*peak*.000027
        v[:,1]+=.001*peak*(7+2*np.cos(x*.19)+3*np.sin(z*.063))
        v[:,2]-=.001*(8+5*np.cos(x*.095)+13*peak)
        return v
    f.accessories=[("nessas_baking_kerchief",tie)]
    flour=trim(f,"Twice-turned linen","linen",2)
    lacing=trim(f,"Indigo bodice","cloth",3)
    belt=trim(f,"Tied leather girdle","leather",3)
    brass=trim(f,"Baker's hooks","metal",3)
    sleeve=trim(f,"Indigo sleeve binding","cloth",2)
    lacing.band([(1088,214,161,14),(1147,217,167,19),(1190,220,173,20),
                  (1250,224,186,24),(1328,218,196,20),(1381,205,169,16),
                  (1411,179,137,6)],"3d3c4b","near",28,
                shade=lambda a,w,c:tint(c,.84+.085*cos(a*7)+.06*sin(11*a)))
    body=b.parts[3]
    x,y,z=body.orig.T*1000
    t=ramp((y-1110)/174)*ramp((1486-y)/82)
    body.v[:,0]-=.001*(x*.083)*t
    body.v[:,2]-=.001*(z+19)*.187*t
    for s in [-1,1]:
        cuff(flour,s,[(176,1415,-53,64,65),(205,1416,-52,80,78),(252,1414,-50,87,94),(313,1412,-52,88,82),
                       (372,1413,-57,76,79),(400,1413,-58,86,82),(429,1415,-56,75,77),
                       (461,1418,-51,82,77),(485,1414,-50,68,69)],"ddcdb3",fold=.095,n=18)
        cuff(flour,s,[(426,1415,-52,80,82),(438,1418,-52,89,85),(469,1414,-51,75,71)],"d2c3a7")
        cuff(sleeve,s,[(445,1414,-50,85,83),(448,1416,-51,90,86),(456,1418,-51,85,83)],"49516a")
        roll_edge(lacing,[(s*x,y,z) for x,y,z in [(143,1350,183),(129,1404,139),(121,1457,68),(119,1489,-1),
                    (122,1478,-103),(97,1407,-162),(77,1310,-172)]],29,"464559")
        roll_edge(flour,[(s*x,y,z) for x,y,z in [(142,1369,133),(127,1373,153),(87,1374,178),(44,1372,188),(0,1368,195)]],6.4,"cbb697","spine_03",depth=.56)
    # Follow the actual centre of her bib instead of placing free-floating laces.
    relief=Foreground(dress)
    for y0 in [1205,1255,1305,1355]:
        for s in [-1,1]:
            x=19*s
            z=relief(x,y0,192)
            brass.oval((x,y0,z+5),(5.4,5.4,3),"9e8052","near",7,4)
            if y0>1330:continue
            path=[(x*(1-2*w),y0+w*50,relief(x*(1-2*w),y0+50*w,197)+6+2*s) for w in np.linspace(0,1,6)]
            belt.line(path,2.8,"835636","near",1,5)
    belt.band([(1096,224,178,19),(1105,234,190,20),(1141,229,190,15),(1151,220,180,15)],
              "633f2e","spine_01",31,shade=lambda a,w,c:tint(c,.84+.12*sin(w*pi)+.09*sin(4*a)),
              contour=lambda p,a,w:p+[0,7*cos(a+1),0])
    buckle(brass,0,1126,213,29,18,"c1a16e","spine_01",4.)
    for s in (-1,1):
        roll_edge(flour,[(36*s,1148,-155),(73*s,1141,-154),(116*s,1121,-148),(101*s,1081,-144),
                       (54*s,1097,-161),(38*s,1112,-177),(63*s,976,-149),(89*s,823,-181)],
                   [8,17,14,19,16,14,13,17],"d2ba90",depth=.36)
    # Alder measuring weight and a hand-turned dowel on the scabbard.
    brass.band([(845,38,29,74,226),(857,41,31,74,226),(933,27,24,74,226),(940,12,10,74,226)],"735030","pelvis",11)
    buckle(brass,226,955,76,18,22,"835f39","pelvis",4.)
    belt.line([(230,1069,75),(236,1031,77),(223,970,76)],8,"62422a","pelvis",2,7)
    f.frame=((0,1.50,.041),.715)

def elna(f):
    b=f.actor
    # Angular, high-set malar planes and a longer nose. Keep the asymmetry
    # of the lip and the dominant brow when the blink driver takes over.
    grey=mother(f,width=.8,cheek=2.53,lower=-3.2,chin=(-2.4,4.1),bridge=(.83,-3.7,2.77),
                jaw=4.03,tilt=-.63,brow=(-9.,1.73,-.07),lips=1.84,eye=(-1.2,-.52,-1.06),
                weather=1.37,base=(.93,.87,.83),arch_tone="594338",ears=-1.85)
    skin,d,blouse,boots,pins=b.parts
    x,y,z=skin.orig.T*1000
    h=hill(abs(x),43,16)*ramp(z/48)*hill(y,1612,22)
    skin.v[:,2]-=.0036*h
    wash(skin,1.-.055*h,1.-.10*h,1.-.084*h)
    traces=[]
    for s in [-1,1]:
        traces.extend([[(x*s,y) for x,y in [(19,1606),(23,1601),(30,1592),(31,1584),(34,1574)]],
            [(x*s,y) for x,y in [(10,1675),(8,1683),(9,1689),(8,1696)]],
            [(x*s,y) for x,y in [(45,1655),(53,1655),(58,1653),(62,1655)]]])
    for y0 in (1697,1706):
        traces.append([(x,y0+.33*sin(x*.26)-.078*abs(x)) for x in range(-51,53,5)])
    trace(grey,traces,skin,"965e48",.70)
    # Sweep the broad coils away from the part and pin them to the worn band.
    for s in [-1.,1.]:
        for j in range(6):
            t=j/5
            grey.line([(s*6.,1742+21*t,72-63*t),(s*(41.+17*t),1743-11*t,74-52*t),
                       (s*(70+8*t),1716-9*t,52-67*t),(s*(78+7*t),1688-4*t,13-82*t),
                       (s*(62+9*t),1665+2*t,-76-12*t),(s*(36+13*t),1637+4*t,-118),
                       (s*11,1620,-127)], [5,12,10,9.7,10,7,1.9],
                      tint("8a7c75",.88+.22*sin(j*4.31)),"Head",2,7,.82,rough=.24)
        grey.line([(s*33,1739,85),(s*72,1715,64),(s*66,1688,58),(s*79,1661,28),
                  (s*86,1633,15),(s*81,1613,17)], [1,3.1,2,2.9,1.4,.45],"b7ac9a","Head",3,5,.86,rough=.21)
    for j in range(5):
        a=j*tau/5
        grey.oval([21*cos(a),1632+19*sin(a),-121],[29,25,25],
                  tint("6f6159",.9+.2*cos(a)),"Head",12,7)
    for j in range(-5,6):
        a=j/5
        grey.line([(74*a,1640+18*a*a,-109+39*a*a),(69*a,1605,-101+42*a*a),
                   (59*a,1573+20*a*a,-85+41*a*a),(61*a,1562+28*a*a,-75+43*a*a)],
                  [10,11,8,1],tint("73685f",.91+.16*sin(7*j)),"Head",2,6,.87,rough=.2)
    ribbon=f.add("Frayed linen band","linen")
    ribbon.line([(81*cos(a),1679+97*sin(a),-4-16*sin(a)) for a in np.linspace(-.24,pi+.24,18)],
                17,"ad9174","Head",2,7,.35,[0,0,1],.091)
    wool=trim(f,"Heather shawl worn at the fold","cloth",3)
    leather=trim(f,"Two lengths of worn tape","leather",3)
    linen=trim(f,"Sleeve turnbacks, edge and patch","linen",2)
    # Her original rectangular shawl has a dense woven hem. Fold the
    # existing surface front to back around her shoulders, pin and all.
    def fold(v):
        x,y,z=v.T.copy()*1e3
        left=hill(x,-183,97)
        a=abs(x)
        rear=ramp((-z-3)/78)
        high=ramp((y-1314)/154)
        low=1.-high
        drape=hill(a,124,78)*low
        v[:,1]+=.001*(high*(10+33*hill(x,0,118))-(1.-high)*(34+37*left+112*rear*hill(x,0,153))+3.8*np.sin(x*.04+z*.03))
        v[:,0]*=1.-.147*ramp((1351-y)/146)+.078*hill(y,1415,87)
        v[:,2]+=.001*(np.sign(z+16)*(6*np.sin(x*.097+y*.013)+9*low+21*rear*high+12*high)+7*left)
        return v
    outer=islands(d)[0]
    d.v[outer]=fold(d.v[outer])
    x,y,z=d.v[outer].T*1000
    var=.70+.082*np.cos(x*.095+y*.015)+.033*np.sin(y*.041+z*.09)-.065*ramp((1300-y)/180)
    d.color[outer,:3]*=np.column_stack((var,var*.992,var*1.05))
    loc=pins.v[:,1]>1.23
    pins.v[loc]=fold(pins.v[loc])
    x,y,z=boots.v.T*1000
    hide=ramp((y-1170)/100)*ramp((1520-y)/70)
    boots.v[:,2]-=.001*z*.23*hide
    boots.v[:,0]-=.001*x*.14*hide
    # Tie the cowl to a raised back collar. Both front folds meet the belt.
    for s in [-1.,1.]:
        roll_edge(wool,[(s*x,y,z) for x,y,z in [(-4,1522,-123),(104,1500,-79),(155,1475,-16),(163,1458,49),
             (139,1420,122),(121,1355,157),(99,1258,166),(84,1130,125),(62,1024,110)]],
             [22,38,32,26,25,29,30,22,13],"635454","near",depth=.57)
        roll_edge(wool,[(s*x,y,z) for x,y,z in [(105,1511,-86),(166,1461,-3),(157,1419,114),(137,1358,154),(115,1252,169),(98,1130,142)]],
             [4,6,4,5,4,2],"87746b","near",depth=.67)
        cuff(linen,s,[(451,1417,-52,65,70),(462,1415,-55,72,72),(499,1415,-55,65,68),
                      (530,1415,-52,60,68),(554,1415,-56,55,60)],"c6b297")
    dress=woven(f,"Pieced plum wool","56363f",.965,211,"ae9383",3.1)
    xx,y,z=boots.orig.T*1000
    top=ramp((y-645)/260)
    wash(boots,1.-.167*top,1.-.27*top,1.-.14*top)
    # A patch on the left in the front, held by uneven running stitches.
    for i,y in enumerate([432,557]):
        path=[(-148,y,138),(-119,y+3,147),(-96,y,158),(-57,y,172)]
        roll_edge(dress,path,2.1,"927460","thigh_r")
    leather.band([(971,178,143,-2),(976,186,152,-2),(1010,178,143,-2),(1018,164,134,-2)],
                 "61402c","pelvis",29,contour=lambda p,a,w:p+[0,13*sin(a-1.73),0])
    roll_edge(leather,[(89,1013,125),(95,965,148),(116,869,140),(147,725,124)],
              [13,20,22,17],"87654c","pelvis")
    for i in [-1,1]:
        roll_edge(leather,[(-96,1028,120),(-117,962,132),(-129+i*12,892,140)],6.8,"694636","pelvis",depth=.8)
    leather.band([(796,4,4,143,-141),(809,44,31,148,-143),(865,47,34,148,-135),
                  (913,21,11,138,-127),(926,9,7,134,-119)],"52332a","pelvis",13,
                  shade=lambda a,w,c:tint(c,.88+.13*sin(7*a)))
    f.frame=((0,1.507,.011),.722)
