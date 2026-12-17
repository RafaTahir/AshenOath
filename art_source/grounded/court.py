"""Individual portrait and workwear edits for the eleven supporting players.

All dimensions are in the measured, unscaled local bind spaces. Tailoring
inherits the four strongest bone influences of the relevant body surface.
"""
from loom import *
from bind_body import hill, islands
from facial import growth,arch

def wash(p,*channels):
    p.tint(np.column_stack(np.broadcast_arrays(*channels)))

def trim(f,caption,mat,basis):
    layer=f.add(caption,mat)
    layer.basis=basis
    return layer

def buckle(m,x,y,z,rx,ry,tone,bind,r=3.25,n=12):
    m.line([(x+rx*cos(i*tau/n),y+ry*sin(i*tau/n),z) for i in range(n+1)],
           r,tone,bind,1,5,close=False)

def cuff(m,s,rows,tone,bind="near",fold=.06,n=16):
    loops=[]
    for i,(x,cy,cz,ry,rz) in enumerate(rows):
        ring=[]
        for j in range(n):
            a=tau*j/n
            factor=1+fold*(.78*sin(a*3.-x*.031)+.72*cos(a*5.+x*.019))
            vertex=[s*(x+2.1*cos(a*3)),cy+ry*sin(a)*factor,cz+rz*cos(a)*factor]
            c=tint(tone,(.85+.07*sin(a)+.12*(i%2))*factor)
            ring.append(m.vertex(vertex,c,bind))
        loops.append(ring)
    m.rows(loops,True,s<0)

def boot_fold(m,s,x,y,rx,rz,cz,c,bind):
    m.band([(y+a,rx+b,rz+b,cz,s*x) for a,b in [(-13,-6),(-7,4),(1,7),(8,3),(14,-5)]],
        c,bind,13,shade=lambda a,w,c:tint(c,.84+.14*sin(w*pi)+.09*cos(4*a)),
        contour=lambda p,a,w:p+np.array([0,3.5*sin(a*3)+s*5*cos(a),0]))

def roll_edge(m,path,width,color,bind="near",axis=(1,0,0),depth=.27):
    m.line(path,width,color,bind,steps=2,n=7,squash=depth,ref=axis,rough=.033)

def trace(p,lineset,part,colour,r=1.2,bind="Head"):
    depth=Foreground(part)
    for row in lineset:
        pts=[]
        for x,y in row:
            z=depth(x,y)
            if z>0:pts.append((x,y,z+.19))
        if len(pts)>2:
            p.line(pts,[r*(.09+sin(pi*u)) for u in np.linspace(0,1,len(pts))],
                   colour,bind,1,4,.6,[0,1,0])

def tor(f):
    b=f.actor
    head,bib,coat,arms,tools=b.parts
    # Old paint and whiskers all follow the same headshell correction.
    # His original cheek flesh was actually wider than the cranium.
    for p in (head,bib):
        x,y,z=p.orig.T.astype(float)*1000
        a=abs(x)
        front=ramp((z-5)/32)
        cheek=hill(y,1651,42)*ramp((a-23)/39)*ramp((z+22)/42)
        sides=hill(y,1668,45)*ramp((a-63)/25)
        high=hill(y,1749,44)
        chin=hill(y,1597,34)*front
        brow=hill(y,1715,14)*hill(a,29,28)*front
        eye=hill(y,1697,17)*hill(a,34,22)*front
        bridge=hill(y,1656,32)*hill(a,0,19)*front
        cheekbone=hill(y,1677,17)*hill(a,45,20)*front
        throat=hill(y,1563,55)
        lip=hill(y,1619,11)*hill(a,17,22)*front
        dx=-13.7*cheek-6*sides+2.5*high+4.5*chin*ramp(a/38)+1.7*bridge+2*throat
        p.v[:,0]+=np.sign(x)*.001*dx
        p.v[:,1]+=.001*(6.3*cheek-2.5*chin+1.1*bridge+2*lip-2.8*eye+1.1*high)
        p.v[:,2]+=.001*(-3.2*cheek+6.1*chin+2.3*brow-1.8*eye+1.3*bridge+2.7*cheekbone+2.3*lip+3.*throat)
        if p is head:
            sockets=1.-.17*eye-.11*cheek-.07*throat-.14*hill(y,1714,11)*front*hill(a,5,15)
            sight=p.influence('Face_Eye_L','Face_Eye_R')
            cast=.85*sockets+.022*high
            wash(p,cast+.08*sight,cast*.951+.12*sight-.06*cheekbone-.09*lip,cast*.965+.11*sight-.03*cheekbone)
        else:
            r=(y>1720)&(y<1750)&(z>60)
            p.v[r,1]-=.001*(12.5-.095*a[r])
            p.v[r,2]-=.0041
            stache=(y>1598)&(y<1650)&(z>51)
            p.v[stache,0]*=1.03
            p.v[stache,2]+=.003
            wash(p,1.-.24*r-.19*stache,1.-.25*r-.23*stache,1.-.26*r-.21*stache)
    def grown(v,label,uv,b,j,w):
        x,y,z=v.T.astype(float)*1000
        a=abs(x)
        front=ramp((z-5)/32)
        cheek=hill(y,1651,42)*ramp((a-23)/39)*ramp((z+22)/42)
        sides=hill(y,1668,45)*ramp((a-63)/25)
        high=hill(y,1749,44)
        chin=hill(y,1597,34)*front
        cheekbone=hill(y,1677,17)*hill(a,45,20)*front
        dx=-13.7*cheek-6*sides+2.5*high+4.5*chin*ramp(a/38)
        beard=('oxidised' in label)
        tuft=hill(y,1593,32)*front if beard else 0
        v[:,0]+=np.sign(x)*.001*(dx+tuft*4)
        v[:,1]+=.001*(6.3*cheek-2.5*chin+1.1*high-11.4*tuft)
        v[:,2]+=.001*(-3.2*cheek+6.1*chin+2.7*cheekbone+9.5*tuft)
        return v
    f.accessories=[(label,grown) for label in ('tor_forge_hair','tor_silver_beard','tors_healed_cheek')]
    f.frame=((0,1.549,.013),.68)
    hair=f.add("Coal and pewter beard","hair")
    growth(hair,head,1627,"38302a",9.7,1.13,1.08)
    for i,v in enumerate(hair.v):
        x,y,z=v
        frost=ramp((1606-y)/28)*hill(x,0,35)
        hair.c[i]=hair.c[i]+frost*np.array([.37,.365,.35])*(.8+.24*cos(x*1.43))
    for s in (-1,1):
        arch(hair,head,s,[(9,1712),(18,1719),(29,1721),(41,1720),(52,1716),(60,1710)],"2d201b",5.8)
        hair.line([(s*1,1635,97),(s*11,1634,107),(s*24,1629,99),(s*36,1615,85)],
                  [2,5.3,5.5,2],"39322e","Head",2,6,1.15,rough=.18)
        for k in range(4):
            q=5+6*k
            hair.line([(s*q,1602,95-q*.30),(s*(q+3),1593,101-q*.34),(s*(q+1),1579,90-q*.46),(s*(q-2),1567+1.8*k,79-q*.49)],
                      [1,3.4,4.6,.7],["79726a","584e48","443c35","36302c"][k],{"Head":.63,"Face_Jaw":.37},2,5,1.27,rough=.19)
    trace(hair,[[(x,1745-abs(x)*.091+cos(x*.095)) for x in range(-53,55,6)],
                [(x,1756-abs(x)*.097+cos(x*.088)) for x in range(-40,43,7)]],head,"59372a",.68)
    # Replace the vertical panel with a split apron fitted against the
    # shirt at the chest, waist and seat. The lower points keep thigh weights.
    panels=islands(bib)
    raw=bib.orig*1000
    skirt=panels[0]
    x,y,z=raw[skirt].T
    marks=np.array([530,630,720,820,920,1020,1100,1200,1300,1400,1491])
    width=np.interp(y,marks,[235,236,241,263,303,322,323,302,262,206,165])
    u=x/width
    width=np.interp(y,marks,[272,266,260,252,260,248,236,228,218,186,143])
    raised=np.interp(y,marks,[145,146,144,145,182,193,190,194,192,164,122])
    turn=np.interp(y,marks,[1.73,1.78,1.86,1.86,1.67,1.53,1.49,1.25,.96,.76,.61])
    exposed=np.interp(y,marks,[178,176,176,185,186,190,190,187,186,158,134])
    ripple=sin(1)*np.cos(u*18+y*.009)*hill(y,834,307)*6
    xx=width*np.sin(turn*u)/np.sin(turn)
    # Move the high bib down to the chest opening.
    yy=y+47*ramp((792-y)/260)-46*ramp((y-1320)/178)+5*u
    zz=(raised+33)*np.cos(turn*u)-33+.37*(z-exposed)+ripple
    bib.v[skirt]=np.array([xx,yy,zz]).T*.001
    facing=Foreground(bib)
    # Re-seat the stitched patch, its stitches and both tools on the new surface.
    for piece in panels[1:]:
        if np.min(raw[piece,1])>1580:continue
        x,y,z=raw[piece].T
        patch=np.mean(y)<850
        nx=x*.95+18 if patch else (x-45)
        ny=y+22 if patch else y+3
        nz=np.array([facing(a,b,40) for a,b in zip(nx,ny)]) if not patch else 152*np.cos((nx/267)*1.79)-30*(1-np.cos((nx/267)*1.79))+5*np.cos(nx/263*17+ny*.009)
        nz+=np.where(z<142,6.,11.) if patch else 10.+(z-np.mean(z))*.7
        bib.v[piece]=np.array([nx,ny,nz]).T*.001
    x,y,z=bib.v.T*1000
    worn=(.76+.055*np.sin(x*.066+y*.146)+.071*np.sin(y*.073+x*.043)+.09*hill(y,1010,96)-.08*hill(y,1345,62))
    soot=np.where(y<1510,worn,1.)
    wash(bib,soot,soot*(1.-.075*(y<1510)),soot*(1.-.105*(y<1510)))
    x,y,z=tools.orig.T*1000
    upper=y>1300
    tongs=(~upper)&(x< -110)
    tools.v[tongs,0]*=.88
    tools.v[tongs,2]-=.014
    # Pull back the pouch with the belly.
    tools.v[(~upper)&(~tongs),2]+=.022
    # Fuller forearms and soot on the linen. Do not move wrists or fingers.
    x,y,z=coat.orig.T*1000
    bat=hill(abs(x),378,110)*ramp((y-1300)/50)
    coat.v[:,1]+=(y-1451)*.001*.091*bat
    coat.v[:,2]+=(z+66)*.001*.09*bat
    cuffs=hill(abs(x),376,130)*ramp((y-1331)/50)
    waist=hill(y,1061,123)*ramp((264-abs(x))/50)
    coat.v[:,0]-=.001*(.055*x)*waist
    coat.v[:,2]-=.001*(.105*(z+24))*waist
    shoe=ramp((472-y)/143)
    tinting=1-.46*shoe-.17*cuffs-.21*waist
    wash(coat,tinting*.93,tinting*.89,tinting*.84)
    x,y,z=arms.orig.T*1000
    fore=hill(abs(x),575,106)
    arms.v[:,1]+=(y-1450)*.001*.175*fore
    arms.v[:,2]+=(z+65)*.001*.2*fore
    wash(arms,.66-.08*fore,.52-.05*fore,.47-.04*fore)
    hide=trim(f,"Tanned apron, burnished seams","leather",2)
    iron=trim(f,"Forged rings and rivets","metal",2)
    cuffing=trim(f,"Forge linen rolled to the elbow","linen",2)
    for s in (-1,1):
        cuff(cuffing,s,[(338,1455,-67,93,98),(357,1452,-65,103,105),(378,1451,-65,98,101),
                         (409,1453,-67,108,106),(439,1450,-68,95,98),(464,1451,-69,98,97),
                         (484,1451,-69,93,94),(491,1451,-69,76,78)],"d1bc99",fold=.079)
        cuff(cuffing,s,[(418,1450,-67,100,102),(433,1451,-67,113,113),(449,1451,-67,106,106),
                         (471,1452,-67,103,104),(482,1450,-66,108,106),(495,1451,-65,94,95)],"e2d1ae")
        # Front ring sits over the corner of the bib, rear strap joins the yoke.
        path=[(s*x,y,z) for x,y,z in [(123,1444,123),(135,1495,68),(145,1537,4),(139,1555,-54),(136,1541,-119),(118,1480,-167),(88,1409,-176),(46,1331,-185)]]
        roll_edge(hide,path,22,"563929")
        roll_edge(hide,[(x+s*16,y+1,z+adj) for (x,y,z),adj in zip(path,[5,5,3,0,-1,-5,-6,-5])],1.75,"99714c",depth=.91)
        buckle(iron,s*122,1430,130,22,18,"b8986b","near",4.7)
        roll_edge(hide,[(s*122,1418,133),(s*122,1402,144),(s*122,1371,158)], [16,19,14],"694530")
        iron.oval([s*122,1391,158],[5,5,3],"d0ad76","near",7,4)
        strap=[(s*x,y,z) for x,y,z in [(51,1343,-195),(118,1258,-162),(162,1179,-135),(208,1110,-114)]]
        roll_edge(hide,strap,[18,22,22,19],"4c3025")
        boot_fold(hide,s,104,363,77,84,-42,"402c21","near")
    # Fill the yoke between shoulder straps with a piece cut on the bias.
    patch=[]
    for i,(x,y,z) in enumerate([(72,1338,-189),(108,1279,-186),(156,1197,-176),(192,1115,-166),(210,1060,-175)]):
        row=[]
        for u in np.linspace(-1,1,11):
            q=(x*u,y+3*cos(9*u),z+(.32*x)*u*u-11*cos(1.57*u))
            row.append(hide.vertex(q,tint("573929",.87+.09*sin(i*.8+7*u)),"near"))
        patch.append(row)
    hide.rows(patch,False,False)
    # Broad overlapping wrap belt tied on the left hip.
    hide.band([(1008,259,205,-12),(1013,262,211,-12),(1042,257,209,-12),(1086,253,205,-12),(1090,245,198,-12)],
              "533727","near",32,shade=lambda a,w,c:tint(c,.81+.21*sin(w*pi)+.07*cos(5*a)),
              contour=lambda p,a,w:p+np.array([0,sin(a+.94)*13+cos(a*3.)*4,0]))
    for j in (-1,1):
        roll_edge(hide,[(262*sin(a),1042+29*j*sin(a+.72),-13+213*cos(a)) for a in np.linspace(0,tau,28)],
                  10,"865c3c","near",(0,1,0),.59)
    roll_edge(hide,[(204,1074,128),(210,1043,141),(203,930,129),(218,828,114)],18,"6d492e")
    buckle(iron,202,1042,147,22,29,"ad8353","near",3.7)

def design(f):
    import fieldwork,rook,homespun,road,vargan
    {"C10":vargan.merrow,"C09":vargan.vale,"C08":vargan.edric,"C07":road.senn,"C12":road.nera,"C05":homespun.elna,"C11":homespun.nessa,"C03":homespun.mira,"C02":rook.make,"C04":tor,"C06":fieldwork.toma}[f.actor.id](f)
