"""Vargan. Fit the Quaternius gate, barracks, stone returns and archive.
World convention is metres, +z a south-facing frontage. All added masonry
sits on a wall, tower, seat, floor or the interior of an existing shell.
The arch, vestibules and map lanes stay open on their original axes.
"""
from stonework import *

stone="medieval_brick"
base="cobblestone"
wood="timber"
iron="metal"
limestone="c1b9a4"
grey="918f85"
soot="665f54"
slate="737c87"
oak="ae9478"
brass="b09654"


def voussoirs(y,seat,radius,rise,band,depth,count=13,colour=limestone):
    # The voussoirs are true radial wedges with a deeper central keystone.
    c=v(*seat)
    for i in range(count):
        pts=[]
        for a in (i+.013,i+.987):
            r=a*pi/count
            pts.append(v(cos(r)*radius,sin(r)*rise,0))
        key=i==count//2
        h=band*(1.24 if key else 1.)
        front=Z*(depth/2+.03*key)
        color=tone(colour,y.rand(.82,1.12))
        profile=[pts[0],pts[1],pts[1]+norm(pts[1])*h,pts[0]+norm(pts[0])*h]
        y.face(stone,c+profile+front,Z,color,(.75,.74,1,1))
        y.face(stone,c+profile-front,-Z,color,.74)
        centre=sum(profile)/4
        for j,p in enumerate(profile):
            a=c+profile[j-1]
            b=c+p
            y.face(stone,[a-front,b-front,b+front,a+front],p+profile[j-1]-centre*2,color,(.57,.57,.85,.85))


def embrasure(y,x,foot,z,width=.65,tall=1.1):
    # Thin arch and splayed recess, iron shutter and a worn sloping sill.
    r=.5*width
    spring=foot+tall-r*.86
    wall=v(x,foot,z)
    y.box('patina',wall+Y*tall*.51,[width,tall,.047],'342e29')
    for side in (-1,1):
        y.box(stone,(x+side*(r+.063),.5*(foot+spring),z+.037),(.126,spring-foot+.026,.168),limestone,.015)
    voussoirs(y,(x,spring,z+.047),r,r*.88,.132,.19,7)
    y.box(base,(x,foot-.052,z+.054),(width+.43,.135,.254),'ada894',.014)
    y.beam(iron,(x,foot,z+.053),(x,spring+.17,z+.053),.055,.084,'766a52',.006)
    for h in (.2,.62):
        y.box(iron,(x,foot+tall*h,z+.05),(width,.052,.046),'836a50')


def watch():
    """Crown, stone edge and sills for a single six metre tower.
    Repeat at the authored tower's height and footprint with a common mesh."""
    y=Yard(610)
    for k in range(4):
        y.origin(yaw=90*k)
        for row in (0,1):
            embrasure(y,0,.783+3*row,2.605,.73,1.51)
        y.box(base,(0,.32,2.588),(5.34,.656,.223),grey,.035)
        y.box(stone,(0,.656,2.566),(5.39,.141,.394),limestone,.028)
        for i in range(10):
            # Each quoin wraps the corner. Alternate headers and stretchers.
            p=v(2.49,.965+.516*i,2.494)
            y.box(stone,p,(.604 if i%2 else .398,.505,.402 if i%2 else .595),
                  tone(limestone,y.rand(.85,1.09)),.025)
        for i in range(5):
            p=v(1.01*(i-2),5.48,2.658)
            y.beam(stone,p-Y*.036,p+Y*.491+Z*.085,.249,.385,grey,.025,1.18)
        for h,w in [(3.089,5.46),(6.145,5.81)]:
            y.box(stone,(0,h,w*.5-.135),(w,.224,.295),limestone,.028)
            y.box(base,(0,h-.16,w*.5-.254),(w-.21,.14,.207),'88877e',.015)
    y.bake("watch_crown")


def louvre():
    # Roof on the lookout. Folded lead cheeks, exposed oak, overlapping slate,
    # capping roll and a lightning rod. Step back from the crenellations.
    y=Yard(4567)
    for k in range(4):
        y.origin(yaw=90*k)
        y.box(wood,(0,6.994,1.346),(2.91,.174,.205),oak,.025)
        for x in [-1.31,0,1.31]:
            y.box(wood,(x,6.517,1.31),(.172,1.013,.177),'998674',.016)
            if x!=0:y.beam(wood,(x,6.596,1.292),(x*.709,7.,1.288),.084,.109,oak)
        for j in range(6):
            slope=1.86/6
            h=3.331/6
            b=1.9-j*slope
            a=b-slope
            e=7.04+j*h
            y.face("roof_tiles",[v(-b,e,b),v(b,e,b),v(a,e+h,a),v(-a,e+h,a)],Z,
                   tone(slate,y.rand(.89,1.1)),(.76,.76,1.,1.))
            y.beam(iron,(-b,e,b),(b,e,b),.065,.056,'767983')
        y.beam(iron,(-1.878,7.,1.878),(0,10.43,0),.093,.11,'807761',.015,taper=.81)
    y.spike(iron,v(0,10.041,0),v(0,11.32,0),.115,.009,brass)
    y.spike(iron,v(0,10.499,0),v(0,10.741,0),.144,.11,brass)
    y.bake('watch_louvre')


def arch():
    y=Yard(816)
    for k in (0,180):
        y.origin(yaw=k)
        # Stay clear of the original open gate leaves, and the crest of the
        # bridge. Suspend a raised portcullis in line with its existing rail.
        voussoirs(y,(0,3.372,1.86),4.485,1.265,.312,.333,21)
        for i in range(-8,9):
            basepoint=v(i*.416,3.755,1.586)
            y.spike(iron,basepoint,basepoint+Y*.32,.013,.071,'564536',4)
            y.box(iron,basepoint+Y*.793,(.104,1.013,.121),'574a39',.01)
        y.box(iron,(0,4.116,1.61),(7.1,.129,.175),'736049',.015)
        for x in [-3.45,0.,3.45]:
            embrasure(y,x,5.43,1.778,.716,1.126)
        for side in [-1,1]:
            x=side*4.847
            for i in range(7):
                y.box(stone,(x,.261+.489*i,1.631),(.551,.478,.634),
                      tone(limestone,y.rand(.72,.97)),.031)
            y.box(base,(x,.322,1.721),(.713,.669,.757),grey,.052)
            y.box(stone,(x,3.35,1.72),(.814,.225,.815),limestone,.028)
            # Banded gate leaves and bronze clench nails.
            for indent in (.541,2.576,3.449):
                y.box(iron,(side*4.433,indent,.05),(.095,.135,2.753),'736054',.009)
                for z in (-1.18,-.679,.021,.963,1.28):
                    pt=v(side*4.396,indent,z)
                    y.spike(iron,pt,pt-X*side*.035,.051,.032,brass,6)
        for i in range(13):
            x=(i-6)*.795
            y.beam(stone,(x,6.63,1.744),(x,7.034,1.97),.284,.331,
                   tone(grey,y.rand(.91,1.1)),.019,1.151)
        for i in range(7):
            y.box(stone,((i-3)*1.557,7.113,1.769),(1.545,.222,.67),
                  tone(limestone,y.rand(.89,1.09)),.023)
        for i in (-2,-1,0,1,2):
            y.box(stone,(i*2.224,8.24,1.53),(.987,.164,.788),limestone,.017)
    # Massive oak ceiling joists overhead with open sightlines under the arch.
    for i in (-1.,0.,1.):
        y.box(wood,(0,4.948,i*.95),(9.45,.268,.21),oak,.022)
    y.bake('portcullis')

def standard():
    """Simple faded logwood standard. The ash and iron motif is sewn into
    the cloth. Fold and fray belong to the mesh, not a printed shadow."""
    y=Yard(862)
    y.spike(iron,(-1.11,1.801,0),(1.11,1.801,0),.042,.044,'7b6658',8)
    for s in (-1,1):
        y.spike(iron,(s*1.102,1.801,0),(s*1.193,1.801,0),.094,.019,brass)
        y.box(iron,(s*.922,1.797,-.227),(.112,.124,.504),'5a4539',.018)
        y.box(iron,(s*.922,1.799,-.45),(.245,.331,.091),'937650',.019)
    hem=[]
    for i in range(25):
        hem.append(.454*abs(i-12)/12+y.rand(-.052,.042)+(.13 if i in (0,5,19) else 0.))
    def cloth(i,j):
        u=i/24.
        h=j/38.
        z=sin(u*32.14+.81*h)*(.042+h*.053)+.114*h+.064*h*sin(h*8.+i*.4)
        return v((u-.5)*1.62*(1-.045*h)+sin(6*h)*.026,
                 1.817-h*(3.587-hem[i])-.063*sin(u*3.14)*sin(h*pi),z)
    for j in range(38):
        for i in range(24):
            a=abs(i-11.5)
            if j>=36 and i in [3,4,18,22] or j==37 and i in (2,5,9):continue
            pigment='8b2e2d' if j<23 else '853537'
            if i in (1,22) or j in (2,34):pigment='c09658'
            if i in (0,23) or j==3:pigment='622b2d'
            if abs(j-15)+a*1.16<8.:pigment='582626'
            if abs(abs(j-15)+a-7)<1:pigment='dfb464'
            if a<1 and 10<=j<=22 or a<=4 and 16<=j<=17:pigment='d9be82'
            if j in (21,22) and a<3:pigment='c4a669'
            if (i in (5,6,17,18) and j in (7,8)) or (a<=1.5 and j==29):pigment='c3a864'
            ao=y.rand(.91,1.04)
            y.face('standard',[cloth(i,j),cloth(i+1,j),cloth(i+1,j+1),cloth(i,j+1)],Z,
                   pigment,ao*(.91+.093*cos(i*1.28)),uv=[(i/24,j/38),((i+1)/24,j/38),((i+1)/24,(j+1)/38),(i/24,(j+1)/38)])
    y.bake("ash_standard")


def yard():
    # Knightly accoutrements on the public face, barrels and hatch at the
    # service elevation. Keep the stable front and its working corridor clear.
    y=Yard(563)
    y.origin((-13,0,1))
    for z in [-4.856,-2.485,.06,2.54,4.853]:
        y.box(wood,(3.759,1.717,z),(.18,2.556,.196),oak,.023)
        y.box(base,(3.735,.315,z),(.361,.656,.349),grey,.039)
        y.box(iron,(3.771,1.046,z),(.213,.145,.223),"696158",.011)
        y.beam(wood,(3.72,2.314,z),(4.187,2.974,z),.116,.116,oak,.009)
    y.box(wood,(3.993,2.979,0),(.48,.16,10.28),'957a58',.015)
    y.box(wood,(3.714,2.5,0),(.21,.152,10.11),'ac906b',.013)
    for z in [-3.66,-1.23,1.28,3.64]:
        # Arched ventilation slot. Leave the iron strap visible at a distance.
        y.box('patina',(3.765,1.944,z),(.103,.98,1.91),'4d433a')
        for i in range(-4,5):
            y.spike(iron,(3.845,1.461,z+i*.2),(3.845,2.411,z+i*.2),.026,.023,"665640",5)
        for h in (.265,1.466,2.445):
            y.box(wood,(3.816,h,z),(.163,.113,2.041),oak,.017)
        for i in range(6):
            y.box(wood,(3.771,.847,z+(i-2.5)*.317),(.164,1.062,.308),
                  tone(oak,y.rand(.72,1.03)),.016)
        y.beam(wood,(3.874,.41,z-.804),(3.874,1.35,z+.84),.115,.117,oak,.011)
    for side in [-1,1]:
        z=side*5.208
        for x in (-2.978,0,2.977):
            y.box(wood,(x,1.769,z),(.176,2.813,.188),oak,.014)
        for i in range(-3,4):
            x=i*.87
            y.box(wood,(x,3.142+(1.-abs(i)/4),z),(.137,2.1*(1.-abs(i)/4),.153),oak,.009)
        for s in (-1,1):
            y.beam(wood,(s*3.61,2.964,z),(0,5.316,z),.187,.216,oak,.027)
        for h in (.44,2.992):
            y.box(wood,(0,h,z),(7.489,.228,.226),oak,.017)
    # Working well at the existing cistern. The rim stays where the player
    # stops, and the water level still belongs to the supplied asset.
    y.origin((8,0,3))
    for k in range(4):
        y.origin((8,0,3),k*90)
        for j in range(5):
            y.box(stone,((j-2)*.79,1.12,1.891),(.773,.128,.336),
                  tone(limestone,y.rand(.79,1.11)),.021)
    y.origin((8,0,3))
    for s in [-1,1]:
        p=v(1.739*s,0,0)
        y.beam(wood,p+Y*1.092,p+Y*2.831,.161,.182,oak,.021,taper=.87)
        for g in [-1,1]:
            y.beam(wood,p+Y*2.219,p+Y*1.186+Z*g*.61,.122,.139,oak,.016)
        y.box(iron,p+Y*2.562,(.177,.133,.202),soot,.013)
    y.spike(wood,(-1.911,2.641,0),(1.971,2.641,0),.093,.095,oak,9)
    y.spike(wood,(.0,2.641,0),(.703,2.641,0),.164,.164,"c09c70",12)
    y.spike(wood,(.347,2.621,.153),(.347,.88,.153),.019,.018,"d2ad81",6)
    y.box(iron,(1.922,2.481,0),(.114,.442,.108),grey)
    y.spike(wood,(1.95,2.318,0),(2.243,2.318,0),.054,.047,oak)
    # Chimney cap and iron straps on the armoury.
    for i in range(4):
        y.origin((15.1,0,-2.5),90*i)
        y.box(base,(0,4.172,.395),(.915,.201,.156),grey,.024)
        y.box(stone,(0,4.683,.416),(.992,.28,.202),limestone,.019)
        for side in [-1,1]:
            y.box(stone,(side*.327,5.029,.315),(.103,.461,.114),grey,.013)
    y.box(base,(0,5.237,0),(1.143,.129,1.144),soot,.018)
    y.bake('inner_yard')

def sally():
    # Gate in each return of the military road. Four metres between the
    # dressed jambs. The two different roads from the west each get a gate.
    y=Yard(247)
    for sign in [-1,1]:
        p=X*sign*2.315
        y.box(stone,p+Y*1.429,(.501,2.853,1.811),grey,.031)
        y.box(base,p+Y*.237,(.617,.516,2.181),grey,.057)
        y.box(stone,p+Y*2.703,(.651,.208,2.064),limestone,.039)
        for i in range(4):
            y.box(stone,p+Y*(.801+i*.506),(.553,.466,1.934),
                  tone(limestone,y.rand(.81,1.)),.021)
    y.box(stone,(0,4.237,0),(5.321,.61,1.913),grey,.046)
    y.box(base,(0,4.544,0),(5.594,.189,2.118),limestone,.031)
    for sign in [-1,1]:
        p=X*sign*2.14
        y.box(base,p+Y*4.913,(.505,.75,1.491),grey,.021)
    y.box(base,Y*4.981,(.586,.971,1.483),limestone,.027)
    for k in [0,180]:
        y.origin(yaw=k)
        voussoirs(y,(0,2.776,.48),2.088,1.222,.289,1.236,15)
        for sign in [-1,1]:
            for i in range(1,6):
                x=.34*i
                size=1.26*(1.-sqrt(1.-(x/2.1)**2))+.032
                y.box(stone,(sign*x,4.13-size*.5,.475),(.373,size,.88),grey)
        for x in (-1.511,1.511):
            y.beam(stone,(x,4.12,.969),(x,4.431,1.137),.245,.251,grey,.015)
    y.bake("sally_port")


def ribs():
    # Reusable frame seated on the old 32 m barrel vault in the archive.
    y=Yard(1703)
    for s in (-1,1):
        x=15.66*s
        y.box(stone,(x,2.85,0),(.52,5.672,.68),grey,.046)
        for h,w in [(.472,.924),(.83,.69),(4.721,.66),(5.023,.781),(5.419,1.16)]:
            y.box(stone,(x,h,0),(w,.266,w),limestone,.031)
        y.beam(stone,(x,4.102,0),(x-2.46*s,5.72,0),.396,.456,limestone,.047)
    for i in range(28):
        x=15.66*(i/14-1)
        z=x+15.66/14
        p=lambda a:v(a,5.273+1.65*(1-(a/16.)**2),0)
        y.beam(stone,p(x),p(z),.612,.262,tone(limestone,y.rand(.8,1.07)),.023)
    # Small iron hoops and tallow lamps hung from the bosses of the arch.
    for x in (-4.25,4.25):
        y.spike(iron,(x,5.10,0),(x,6.984,0),.032,.023,'4a433a',6)
        y.spike(iron,(x,6.776,0),(x,6.853,0),.332,.41,brass)
        y.spike(iron,(x,5.29,0),(x,5.08,0),.088,.326,brass)
        for i in range(6):
            d=v(cos(i*tau/6),0,sin(i*tau/6))*.216
            y.spike(iron,v(x,5.11,0)+d,v(x,4.672,0)+d,.021,.015,brass,4)
        y.spike("candle",(x,4.703,0),(x,5.074,0),.163,.192,'d68e47',6)
        y.spike(iron,(x,4.568,0),(x,4.712,0),.091,.277,'62412d',6)
    y.bake("lamp_rib")


def scribes():
    # The Grand Register. Low pilasters of loose and re-used stone.
    y=Yard(457)
    for k in [90.,-90.]:
        y.origin((0,0,0),k)
        for x in (-12.,-6.,0.,6.,12.):
            # Window niches in the side walls, each with a stone seat and
            # recessed metal tracery. No new obstruction among the shelves.
            z=15.81
            y.box('patina',(x,2.313,z),(3.167,4.418,.028),'493d34')
            for side in [-1,1]:
                y.box(stone,(x+side*1.631,1.81,z-.134),(.288,3.619,.372),limestone,.028)
            voussoirs(y,(x,3.532,z-.094),1.52,1.124,.335,.394,13)
            for side in [-1,1]:
                y.box("timber",(x+side*.587,2.303,z-.139),(.903,2.455,.088),'6f523d',.021)
                for step in range(7):
                    y.box("timber",(x+side*.587,1.338+step*.332,z-.227),(.938,.213,.15),oak,.014)
            y.box(stone,(x,.683,z-.174),(3.39,.357,.591),grey,.037)
            y.box(base,(x,.948,z-.207),(3.662,.175,.716),limestone,.033)
    y.origin()
    for i in range(6):
        # Floor inlays outside the working tables.
        for s in (-1,1):
            x=s*3.333
            z=(i-3)*5.6
            p=v(x,.046,z)
            y.beam(iron,p,p+Z*5.582,.042,.012,'997951')
            for j in range(4):
                a=j*pi/2
                q=p+v(cos(a),0,sin(a))*.13
                b=p+v(cos(a+pi/2),0,sin(a+pi/2))*.13
                y.beam(iron,q,b,.038,.014,brass)
    y.bake('archives')


def crypt():
    # Respond to the ellipse of the shipped ossuary. Travellers pass between
    # the two runs of tombs and the name-bearing wall. No false doors.
    y=Yard(9821)
    for s in [-1,1]:
        x=s*13.272
        y.box(stone,(x,1.704,0),(.791,3.52,.91),grey,.057)
        for i in (0,1,2):
            y.box(base,(x,.14+i*.202,0),(1.368-.121*i,.215,1.371-.132*i),
                  tone(limestone,y.rand(.75,1.01)),.029)
        for i in range(4):
            y.box(stone,(x-s*i*.188,2.763+i*.221,0),(.938+i*.335,.223,.91),
                  tone(limestone,y.rand(.68,.93)),.024)
    # Curve the lower soffit below the masonry vault.
    for i in range(25):
        ring=lambda u:v(sin(u)*13.278,3.21+cos(u)*2.264,0)
        a=ring(i*pi/25-pi/2)
        b=ring((i+1)*pi/25-pi/2)
        y.beam(stone,a,b,.535,.363 if i!=12 else .617,tone("8f8b85",y.rand(.87,1.14)),.028)
    for x in (-6.76,.0,6.76):
        p=v(x,5.223 if x==0 else 4.844,0)
        y.spike(iron,p,p+Y*.282,.391,.54,'7f6340',8)
        y.spike(iron,p-Y*.113,p,.208,.327,"a47c45",8)
        y.spike(iron,p-Y*.407,p-Y*.114,.019,.15,"856b46",8)
    y.bake('tomb_rib')
