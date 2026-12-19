"""Mill and burnt crofts. World coordinates follow the shipped campaign.
The surviving western roof, open yard and eastern combat lane are kept intact."""
from wildwood import *


def shell():
    h=Yard(73)
    # Existing mill centre, sill, west roof and fascia. The eastern slope
    # remains burned away; the wheat hatch looks over the worker approach.
    h.origin((-5.2,0,-5.25))
    hewn='c4a386'
    ash='716455'
    soot='473e39'
    h.box('medieval_brick',[0,.24,-.1],[8.79,.479,5.59],'9e998d',.045)
    for i in range(18):
        x=(i-8.5)*.475
        h.box('timber',[x,.482,-.07],[.471,.016,5.41],tone('c8af98',h.rand(.82,1.11)),.006)
    # Jointed plinths and outward facing lap joints at existing corners.
    for s in [-1,1]:
        for z in (-2.52,2.52):
            start=v(s*4.02,0,z)
            h.pad(start+Y*.019,.62,.65)
            h.box('medieval_brick',start+Y*.48,[.54,.78,.56],'aaa798',.065)
            h.box('cobblestone',start+Y*.897,[.60,.102,.62],'c5c0b2',.026)
            h.beam('timber',start+Y*.92,start+Y*2.98,.291,.32,hewn,.039,taper=.88)
            h.beam('timber',start+Y*1.88,start+Y*2.73-X*s*.91,.15,.21,hewn,.02)
            h.beam('timber',start+Y*2.71,start+Y*2.8-Z*np.sign(z)*.98,.14,.22,ash,.011)
        for z in [-2.,-.78,.47,1.84]:
            h.beam('timber',(s*4.19,.45,z),(s*4.19,2.74,z),.175,.137,tone(hewn,.83),.014)
        for y in [.65,2.53]:
            h.beam('timber',(s*4.21,y,-2.69),(s*4.21,y,2.66),.113,.14,hewn,.014)
    for z in [-2.68,.96,2.65]:
        h.beam('timber',(-4.36,2.74,z),(4.27,2.74,z),.19,.23,hewn,.019)
        h.beam('timber',(-4.47,2.74,z),(.03,4.31,z),.15,.175,hewn,.015)
        h.beam('timber',(0,2.68,z),(0,4.32,z),.235,.19,hewn,.022)
        for p in [-1.2,-2.5]:
            h.beam('timber',(p,2.78,z),(p-.01,4.24+p*.33,z),.123,.12,ash)
    # Uneven burned-off ends meet the intact ridge. Keep the silhouette
    # low enough that the east pitch reads as missing from the ground.
    h.beam('timber',(0,4.22,-2.86),(0,4.22,3.58),.215,.21,ash,.017)
    for i in range(12):
        z=-2.69+i*.486
        p=v(0,4.235,z)
        end=p+v(1,-.355,h.rand(-.062,.06))*h.rand(.28,1.68)
        h.beam('timber',p,end,.139,.136,tone(soot,h.rand(.77,1.2)),.013,taper=h.rand(.55,.87))
        if i%3:
            h.beam('timber',end-X*.29,end+v(.15,-.09,.03),.07,.066,'4d443f',taper=.21)
    for i in range(7):
        h.beam('roof_tiles',(-4.45+.67*i,2.82+.233*i,-2.99),
               (-4.45+.67*i,2.82+.233*i,3.05),.63,.113,'b59983',.02,twist=.34)
    for i in range(18):
        p=v(-.14,4.32,-2.81+i*.342)
        h.beam('roof_tiles',p,p+Z*.362,.44,.113,tone('ae8874',h.rand(.85,1.14)),.038)
    # Stays and pulley above the open working bay.
    for p in (-.18,.18):
        h.beam('timber',(p,3.41,2.62),(p,4.16,3.52),.09,.088,hewn)
    h.spike('metal',(-.143,4.08,3.39),(.143,4.08,3.39),.123,.123,'624a36',10)
    for p in (-.091,.091):
        h.spike('timber',(p,4.02,3.4),(p,2.68,3.4),.014,.015,'ddc39f',5)
    h.box('metal',(0,2.68,3.4),(.25,.057,.09),'968474',.011)
    # Low wheel-race on the west wall, with the dry sill visible even
    # before an operation is chosen. No extra simulated water surface.
    h.origin((-9.62,0,-3.45))
    for x in (-.93,.24):
        for i in range(6):
            p=v(x,.28,-1.86+i*.736)
            h.box('medieval_brick',p,[.22,.58,.734],tone('9a9981',h.rand(.75,1.12)),.024)
        h.beam('timber',(x,.645,-2.19),(x,.645,2.15),.16,.12,'897552',.016)
    h.box('wet_mud',[-.32,.037,0],[1.19,.07,4.58],'84979b')
    h.box('timber',[-.89,1.11,.0],[.25,1.49,.28],hewn,.023)
    h.box('timber',[-.89,1.53,.0],[.29,.31,.58],ash,.025)
    for s in [-1,1]:
        h.beam('timber',(-.89,.65,1.37*s),(-.89,1.46,.05*s),.137,.172,ash,.016)
    for i in range(10):
        h.box('timber',(-.314,.098,2.03+.032*i),(.9,.047,.02),'695a41')
    h.bake('mill_bay')


def spindle():
    # Local coordinates in the *moving* pivot, not a separate animation.
    h=Yard()
    h.spike('timber',(-1.13,0,0),(.51,0,0),.128,.126,'896e57',10)
    for x in (-.52,-.68):
        h.spike('metal',(x,0,0),(x+.076,0,0),.186,.186,'705c4b',12)
    h.spike('timber',(-.52,0,0),(-.39,0,0),.439,.45,'917057',18)
    for j in range(16):
        a=j*tau/16.
        r=v(0,cos(a),sin(a))
        h.beam('timber',r*.41-X*.45,r*.55-X*.45,.109,.125,'c19a74',.014,up=X,taper=.87)
        h.spike('metal',r*1.439-X*.231,r*1.439-X*.248,.038,.026,'a8a089',6)
    for j in range(8):
        a=j*tau/8.+.189
        r=v(0,cos(a),sin(a))
        h.spike('metal',r*.29-X*.493,r*.29-X*.549,.036,.03,'938475',6)
    h.bake('mill_pinions')

def cinders():
    h=Yard(699)
    # Common ash-black timbers sit inside the retained wall envelopes only.
    # The broken side at x>0 opens to the road. Mirror for the east building.
    for x in [-2.72,-1.31,.03,1.44,2.67]:
        start=v(x,0,1.84)
        height=h.rand(2.21,3.34)
        h.box('medieval_brick',start+Y*.311,[.46,.61,.54],'948477',.033)
        h.beam('timber',start+Y*.41,start+Y*height,.232,.21,'453732',.019,taper=.79)
        for i in range(3):
            off=X*(i-1)*.047
            h.beam('timber',start+Y*(height-.47)+off,start+Y*(height+h.rand(.05,.45))+off-X*.091,.08,.075,'483e35',taper=.23)
    h.beam('timber',(-2.96,2.26,1.93),(2.95,2.32,1.93),.21,.18,'695043',.019)
    h.beam('timber',(-2.68,2.25,-2.23),(-2.71,2.28,2.16),.195,.228,'57453d',.013)
    for k in range(9):
        z=h.rand(-1.86,1.77)
        p=v(-2.66,2.16,z)
        end=p+v(1,.44,-.05)*h.rand(.31,1.78)
        h.beam('timber',p,end,.14,.14,tone('52423c',h.rand(.7,1.13)),.009,taper=.71)
        h.beam('timber',end-X*.14,end+v(.21,.017,0),.047,.052,'55453e',taper=.15)
    for z in [-1.82,-.83,.49]:
        h.beam('timber',(-2.62,.33,z),(-2.6,2.44,z),.14,.2,'6d5044',.015)
    for i in range(5):
        x=h.rand(-2.4,2.4)
        h.box('cobblestone',(x,.56,1.69),(.72,.22,.22),tone('baaaa1',h.rand(.62,1.12)),.033)
    # A lodged shutter, split open at one corner. Thin slats and iron bands
    # still catch the light under the soot on the inside of the back wall.
    for i in range(5):
        h.beam('timber',(.49+i*.15,.97,1.717),(.6+i*.15,h.rand(1.31,1.91),1.70),.153,.073,'8b6351',.008)
    for z in [1.09,1.29]:
        h.beam('metal',(.5,z,1.644),(1.25,z-.06,1.644),.061,.051,'796150')
    h.bake('crofter_ruin')


def cider_apple(y,spur,hang,skin):
    # The stem ends in the recessed crown. Rounded cheeks light independently
    # of the compressed calyx. A warm side and a green shoulder share one skin.
    y.spike("timber",spur,hang,.006,.0029,"7e6643",4)
    r=y.rand(.035,.051)
    centre=hang-Y*r*.74
    bands=[(.12,-.73),(.69,-.64),(1.,.12),(.75,.76),(.22,.67)]
    order=[];light=[]
    for radius,height in bands:
        ring=[];ns=[]
        for j in range(7):
            a=j*tau/7
            across=cos(a)*X+sin(a)*Z
            ring.append(centre+(radius*across+height*Y)*r)
            ns.append(norm(radius*across+height*Y))
        order.append(ring)
        light.append(ns)
    for j in range(7):
        k=(j+1)%7
        for n in range(4):
            corners=((n,j),(n,k),(n+1,k),(n+1,j))
            normals=[light[u][a] for u,a in corners]
            y.face('reed',[order[u][a] for u,a in corners],sum(normals),skin,
                   [.83+.09*normal[0]+.126*normal[1] for normal in normals],normals=normals)
    y.face('reed',order[0],-Y,'653a21')
    y.face('reed',order[-1],Y,'806231')


def cider():
    # Three fire-scarred apple standards on the far shoulder of orchard work,
    # with living suckers at the heel, and the fallen stump the quest names.
    y=Yard(1526)
    for i,(x,z) in enumerate([(-6.03,5.98),(-9.65,7.98),(-10.72,4.41)]):
        p=v(x,0,z)
        start=p+v(.073,.5,.02)
        crotch=p+v(.103,1.61,-.064)
        bole(y,[p-Y*.12,start,crotch],[.25,.145,.126],'976e4b',7)
        y.pad(p+Y*.021,1.,1.28,.51,.52)
        for j in range(4):
            a=j*tau/4+i*.73
            out=v(cos(a),0,sin(a))
            # Pollarded leaders turn up above the camera on the mill return.
            spur=crotch+out*.23+Y*.42
            knee=spur+out*.32+Y*y.rand(.49,.75)
            end=knee+out*.47+Y*y.rand(.49,.78)
            bole(y,[crotch,spur,knee,end],[.096,.078,.057,.023],'745844' if i!=1 else '513a2e',6)
            if i!=1 or j==1:
                leaf_set(y,end-Y*.07,.92,1.27,'9e9b58',6)
                for t in range(3):
                    ang=t*tau/3+a+y.rand(-.3,.3)
                    radial=v(cos(ang),0,sin(ang))
                    side=norm(np.cross(radial,Y))
                    elbow=end+radial*.26+Y*.28
                    tip=elbow+radial*y.rand(.25,.41)-Y*y.rand(.06,.17)
                    bole(y,[end,elbow,tip],[.022,.014,.006],'796344',4)
                    for sign in (-1,1):
                        loc=tip+side*sign*.055-Y*y.rand(.052,.094)
                        cider_apple(y,tip,loc,y.rng.choice(['b56638','a14631','b78348','ad5136','b59a50']))
        bank_fern(y,p+X*.23,.56)
    p=v(-8.9,0,4.91)
    bole(y,[p,p+Y*.19+X*.31,p+v(.84,.12,.03),p+v(1.21,.053,.28)],[.19,.154,.105,.018],'6e5442',6)
    y.bake('windfall_stock')


def memorial():
    h=Yard(330)
    # An interrupted circle of worn roots and verdigris. Keep the centre
    # completely open. The memory altar and its authored runes are untouched.
    for i in range(4):
        h.origin((0,.0,-9.6),i*90+15)
        base=v(0,.047,0)
        for j in range(7):
            a=j*tau/34
            r=v(cos(a),0,sin(a))
            t=v(-sin(a),0,cos(a))
            start=base+r*1.68
            h.beam('cobblestone',start-t*.149,start+t*.149,.41,h.rand(.056,.115),tone('aaac8b',h.rand(.6,1.)),.018)
            if j in (0,4,6):
                h.beam('metal',start+Y*.065-r*.162,start+Y*.065+r*.162,.047,.017,'829686')
            if j%2==0:continue
            tip=base+r*h.rand(3.72,4.69)
            branch=[start+r*.19,base+r*2.46+t*.16+Y*.031,base+r*2.93+t*.13,tip-Y*.083]
            bole(h,branch,[.04,.063,.04,.011],'806547',4)
    h.bake('root_circle')

def hopper():
    h=Yard(712)
    h.origin((-8.23,.49,-6.12))
    # Stationary bedstone, brass race, adjustable shoe and cracked grain chute.
    # The power shaft terminates beneath the bedstone, at the wheel outside.
    h.pad(v(0,.017,0),1.02,.99)
    for s in (-1,1):
        for z in (-.45,.45):
            h.box('timber',[s*.45,.264,z],[.17,.54,.173],'896a4c',.018)
        h.box('timber',[s*.45,.47,0],[.193,.185,1.31],'bc9a76',.023)
        h.beam('timber',[s*.535,.46,0],[s*.58,1.91,0],.126,.112,'b69675',.014)
        h.spike('metal',[s*.534,1.674,-.084],[s*.534,1.674,.084],.046,.046,'775f44')
        h.box('timber',[0,1.65,s*.26],[1.21,.076,.087],'c4ac8c',.009)
    p=v(0,.568,0)
    for a,b,r,color in [(0,.14,.48,'959080'),(.16,.342,.474,'bcb6a5')]:
        h.spike('cobblestone',p+Y*a,p+Y*b,r,r-.005,color,16)
    for y in (.04,.27):
        h.spike('metal',p+Y*y,p+Y*(y+.055),.487,.487,'655643',16)
    h.spike('metal',p,p+Y*.51,.064,.064,'967957')
    h.beam('timber',(.09,1.25,.121),(.26,.981,.79),.173,.055,'c9af7e')
    # Open tapered bin. Blackened throat and a lip with exposed end-grain.
    for k in range(4):
        h.origin((-8.23,.49,-6.12),90*k)
        for j in range(3):
            a=.147+.112*j
            y=1.232+.233*j
            h.beam("timber",v(-a,y,a),v(a,y,a),.079,.263,tone("cfad84",h.rand(.81,1.1)),.007,twist=-.437)
        h.box("timber",(0,1.847,.43),(.91,.086,.11),"9e7951",.014)
    h.box("timber",(0,1.246,0),(.324,.053,.324),"62452c")
    # Keep the top and the pages under the story director. The dark, open
    # rack under them always stays put, even before the records are moved.
    h.origin((-2.8,.48,-4.))
    for s in (-1,1):
        for z in (-.21,.21):
            h.box('timber',[s*.332,.21,z],[.069,.42,.074],'946e4e',.009)
            h.box('metal',[s*.332,.313,z],[.08,.058,.084],'695439',.004)
        h.box('timber',[s*.33,.135,0],[.077,.077,.413],'b89574')
        h.box('timber',[0,.074,s*.184],[.624,.074,.08],'927558',.012)
    h.box('timber',(0,.036,0),(.679,.068,.432),'a58361',.008)
    h.pad(Y*.015,.574,.439)
    h.bake('granary')


def seams():
    h=Yard(444)
    # Forking paths of heat. Follow the original five paths' width and length.
    for i in range(-2,3):
        h.origin((5.+1.3*i,0,-6.5),h.rand(-6,6))
        p=v(.03,.0431,-2.72+h.rand(0,.37))
        for k in range(12):
            q=p+v(h.rand(-.31,.31),h.rand(-.004,.004),h.rand(.27,.59))
            q[0]=np.clip(q[0],-.51,.51)
            q[1]=np.clip(q[1],.041,.051)
            w=h.rand(.061,.21)
            h.beam("patina",p-Y*.016,q-Y*.016,w,.024,tone("4a3327",h.rand(.54,1.)),taper=.71)
            h.beam('ember',p,q,h.rand(.012,.046),.01,'892f09',taper=.51)
            if k%3==1:
                edge=q+v(-.37,0,.31)
                h.beam("patina",q-Y*.014,edge-Y*.014,.069,.017,'52352a',taper=.34)
                h.beam("ember",q,edge,.023,.009,'c74317',taper=.15)
                h.spike("cobblestone",edge-Y*.044,edge+Y*.041,.15,.082,'79594a',5,jitter=.21)
            p=q
    h.bake('embers')

def sawhouse():
    y=Yard(741)
    for side in (-1,1):
        x=side*1.44
        for z in (-.76,1.52):
            post=v(x,0,z)
            y.pad(post+Y*.017,.49,.44)
            y.box("cobblestone",post+Y*.155,(.26,.335,.27),"948677",.027)
            y.beam("timber",post+Y*.304,post+Y*2.827,.17,.188,"c4a584",.018)
            y.beam("timber",post+Y*2.062,post+Y*2.665-X*side*.527,.116,.127,"a68059",.009)
            y.beam("timber",post+Y*2.172,post+Y*2.771-Z*(.48 if z>0 else -.48),.126,.143,"9e7f62",.012)
            y.box("metal",post+Y*.403,(.185,.085,.20),"80684e",.012)
        for h in (.332,.817,2.678):
            y.box("timber",(x,h,.38),(.132,.135,2.293),"a37855",.013)
    # Backboards fit the wall collider. Stop the sight slit above standing reach.
    for i in range(13):
        x=(i-6)*.213
        y.box("timber",(x,1.154,-.765),(.211,y.rand(2.213,2.304),.105),
              tone("b59675",y.rand(.8,1.15)),.009)
    for i in (-1,1):
        y.box("timber",(0,2.65,.38+i*1.141),(3.145,.192,.154),"a98b70",.022)
        y.box("timber",(0,.38+i*.299,-.682),(2.852,.125,.137),"816247",.009)
    # Shingled pitch and repaired eaves.
    for i in range(8):
        z=-.873+i*.363
        p=v(0,2.86-z*.126,z)
        y.beam("roof_tiles",p-X*1.696,p+X*1.696,.402,.093,tone("9a8477",y.rand(.83,1.16)),.014,twist=.097)
    for x in (-1.645,-.76,0,.76,1.645):
        y.beam("timber",(x,2.939,-1.086),(x,2.571,1.832),.129,.126,"ae8c66",.015)
    y.bake("sawyer")
