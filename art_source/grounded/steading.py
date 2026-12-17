"""Finish the four Greyfen frames, millpond and road pieces. Uses the dimensions
of build_greyfen_house.gd, GreyfenHome and BridgeSurfaceContract. The separate
leaf remains part of GreyfenHome. Never span the entrance between x ±0.66.
"""
from stonework import *

OAK="timber"
LIME="plaster"
STONE="medieval_brick"
DARK="a99c88"
LIGHT="e1c7a6"
IRON="metal"

def stone_course(w,a,b,h,depth,count,color="b4ab9a",cut=.017):
    a,b=np.array(a),np.array(b)
    direction=norm(b-a)
    step=np.linalg.norm(b-a)/count
    point=a
    for i in range(count):
        end=a+direction*step*(i+1+(w.rand(-.18,.18) if i<count-1 else 0))
        w.beam(STONE,point+direction*.004,end-direction*.004,depth*w.rand(.96,1.04),h,
               tone(color,w.rand(.76,1.10)),cut,endshade=(.9,.99))
        point=end

def home():
    w=Yard(9825)
    # Both sides of the old kit had open wall bays even though they meet
    # the continuous side collider. Add the sill, braces and split lath.
    for j in (-1,1):
        for i in range(2):
            stone_course(w,(2.117*j,.101+i*.189,-1.8),(2.117*j,.101+i*.189,1.81),
                         .182,.31,7+i)
        w.box(OAK,(2.107*j,.421,0),(.23,.136,3.69),DARK)
        for z in [-1.71,-.24,.25,1.71]:
            w.beam(OAK,(2.128*j,.411,z),(2.128*j,2.24,z),.132,.155,LIGHT,.011)
        for l,r in ((-1.71,-.24),(-.24,.25),(.25,1.71)):
            # Plaster returns right into the wall thickness, with a cooler,
            # recessed face for the interior. Lower bounce from the floor.
            for plane,n in ((2.145,1),(1.935,-1)):
                x=plane*j
                for y,y2,t,b in [(.42,.78,.63,1.),(.78,1.89,1.,.86),(1.89,2.228,.86,.44)]:
                    w.face(LIME,[(x,y,l),(x,y,r),(x,y2,r),(x,y2,l)],X*j*n,
                        tone("ccbfa7",1 if n==1 else .68),[t,b if t==1 else t,b,b],
                        [(l,y),(r,y),(r,y2),(l,y2)])
        for k in [-1,1]:
            w.beam(OAK,(2.154*j,.48,k*1.68),(2.154*j,2.16,k*.235),.14,.12,DARK,.009)
            w.beam(OAK,(2.154*j,1.4,k*1.65),(2.154*j,2.16,k*1.08),.135,.118,DARK)
        w.box(OAK,(2.148*j,2.18,0),(.295,.205,3.99),DARK,.019)
        w.box(OAK,(2.38*j,2.122,0),(.119,.158,4.162),LIGHT,.009)
        for z in np.linspace(-1.92,1.92,9):
            w.beam(OAK,(j*2.09,2.05,z),(j*2.406,2.153,z),.107,.112,"af9278",.006)
        # The kit pitches at approximately 1:2. Lay shallow overlapping
        # pantiles with different firing colours along the ridge. Outer lip
        # and underside read separately at eye distance.
        def tile(x,z,dy=0):
            return v(j*x,3.403-x*.499+dy,z)
        for i in range(9):
            x=.044+.264*i
            x2=x+.286
            step=4.13/13
            for k in range(14):
                p=-2.065+step*(k-.47*(i%2))
                q=min(p+step+.0005,2.065)
                p=max(-2.065,p)
                if q-p<.01: continue
                h=w.rand(.021,.032)
                tail=x2+w.rand(-.009,.01)
                a,b,c,d=tile(x,p),tile(x,q),tile(tail,q,h),tile(tail,p,h)
                c0=tone("bbb4ab",w.rand(.88,1.06))
                w.face('roof_tiles',[a,b,c,d],Y,c0,[.68,.70,.96,1.0],[(x,p),(x,q),(tail,q),(tail,p)])
                w.face('roof_tiles',[c,d,d-Y*.051,c-Y*.051],X*j,c0,[.92,.92,.48,.48])
    for side in [-1,1]:
        z=side*1.829
        # Face and reverse of the gable survive the original mirrored roofs.
        for k in [-1,1]:
            for zz,sign in [(z,side),(side*1.646,-side)]:
                w.face(LIME,[(0,2.153,zz),(2.19*k,2.153,zz),(0,3.289,zz)],Z*sign,
                    "c0ae8f",[.9,.43,.48])
            w.beam(OAK,(.0,3.291,z),(2.339*k,2.107,z),.153,.135,DARK,.009)
            w.beam(OAK,(.21*k,2.248,z),(.975*k,2.772,z),.093,.107,LIGHT)
            w.beam(OAK,(1.051*k,2.234,z),(1.051*k,2.746,z),.097,.097,LIGHT)
            w.beam(OAK,(0,3.365,side*2.037),(k*2.472,2.118,side*2.037),.12,.148,LIGHT,.013)
            w.beam(OAK,(k*2.138,.294,z),(k*2.138,2.256,z),.169,.157,DARK,.013)
            w.beam(OAK,(k*.771,.25,z),(k*.771,2.233,z),.144,.141,LIGHT,.008)
            for i in range(2):
                left=.73 if side<0 else 0.
                stone_course(w,(left*k,.097+i*.193,side*1.696),(2.249*k,.097+i*.193,side*1.696),.185,.307,3+i+(side>0))
            w.box(OAK,(k*1.46,.39,z), (1.464,.116,.104),DARK)
            x=1.42*k
            w.box(OAK,(x,1.837,side*1.946),(1.194,.121,.246),DARK,.009)
            w.box(OAK,(x,.911,side*1.946),(1.14,.091,.257),LIGHT,.008)
            # Narrow dark shutter with ledges, pegs and canted plank tops.
            for l in [-1,1]:
                sx=x+.513*l
                w.box(OAK,(sx,1.375,side*1.899),(.193,.829,.081),"ab8466",.005)
                for y in [1.133,1.667]:
                    w.box(IRON,(sx,y,side*1.945),(.207,.046,.023),"635749")
                w.beam(OAK,(x+l*.381,.775,z),(x+l*.381,.891,side*2.032),.086,.079,DARK)
        w.box(OAK,(0,2.155,z),(4.53,.18,.178),LIGHT,.011)
        w.box(OAK,(0,2.698,z),(.123,1.056,.132),DARK,.008)
        # Small smoke vent with angled oak louvers.
        for m in range(4):
            y=2.52+.077*m
            w.beam(OAK,(-.212,y,z+.084*side),(.212,y,z+.084*side),.108,.062,"9a8169",twist=side*.34)
    w.box(LIME,(0,1.23,1.706),(1.486,1.788,.242),"b4a689")
    w.box(OAK,(0,.39,1.834),(1.538,.079,.103),DARK)
    for j in [-1,1]:
        w.beam(OAK,(0,.44,1.858),(j*.75,2.14,1.858),.114,.101,LIGHT,.009)
    for z in np.linspace(-1.44,1.44,5):
        w.box(OAK,(0,2.236,z),(4.012,.128,.109),"99836e")
        for j in [-1,1]:
            w.beam(OAK,(0,3.201,z),(j*2.02,2.173,z),.107,.114,DARK)
    # The original split floor has 2mm gaps. A continuous, worn backing
    # prevents grass and sunlight from shining through those seams.
    w.box(OAK,(0,-.017,0),(3.986,.043,3.39),"564834")
    for j in [-1,1]:
        w.pad((j*1.39,.018,-.08),1.55,2.70,.42)
        w.pad((j*2.119,.017,.005),.74,2.43,.51)
    w.pad((0,.019,1.712),2.78,.99,.57)
    w.bake("greyfen_frame")

def blades(w,center,height=.54,number=7,dyec="939451",feather=False):
    pos=np.array(center)
    for i in range(number):
        a=2.4*i+w.rand(-.56,.56)
        direction=v(cos(a),0,sin(a))
        p=pos+direction*w.rand(0,.156)
        radius=w.rand(.023,.053)*min(height*2.54,1.)
        side=np.cross(direction,Y)*radius
        h=w.rand(.49,1.11)*height
        end=p+direction*w.rand(.21,.76)*h+Y*h
        mid=(p+end)*.5+Y*h*.17-direction*h*.081
        c=tone(dyec,w.rand(.63,1.26))
        w.face('reed',[p-side,mid-side*.81,mid+side*.81,p+side],-direction,c,[.32,.78,.83,.36])
        w.face('reed',[mid-side*.81,end,mid+side*.81],-direction,c,[.78,1.07,.83])
    if feather:
        end=pos+v(.102,height*1.4,.022)
        w.spike("patina",pos,end,.013,.007,"858040",4)
        w.spike("patina",end,end+v(.021,.164,.003),.024,.012,"845135",5)
        w.spike("patina",end+v(.021,.164,.003),end+v(.03,.218,0),.009,.003,"d8b78c",4)

def bridge():
    w=Yard(3416)
    for side in [-1,1]:
        x=2.54*side
        # Ribs on the outer rail, just behind the existing guard.
        w.box(OAK,(x,-.03,0),(.267,.264,6.06),DARK,.024)
        w.box(OAK,(x,1.048,0),(.181,.067,5.806),LIGHT,.011)
        w.box(OAK,(x,.197,0),(.237,.1,5.81),"ad9781",.009)
        for i,z in enumerate(np.linspace(-2.79,2.79,5)):
            w.box(IRON,(x,.31,z),(.236,.131,.236),"786f63",.012)
            w.box(IRON,(x,1.107,z),(.243,.076,.242),"746a55",.01)
            w.box(OAK,(x,1.206,z),(.263,.11,.262),LIGHT,.034)
            # Broken-in end grain, peg and rivet.
            w.spike(IRON,(x,1.25,z),(x,1.319,z),.074,.023,"af8762",6)
            w.spike(IRON,(x,1.106,z),(x-.141*side,1.106,z),.042,.031,"c6a676",6)
            if i<4:
                a,b=(.216,.946) if i<2 else (.946,.216)
                w.beam(OAK,(x,a,z+.066),(x,b,z+1.32),.084,.093,LIGHT,.012)
            if i%2==1:
                w.spike(OAK,(x,-1.67,z),(x,.21,z),.173,.138,DARK,9)
                for k in [-1,1]:
                    w.beam(OAK,(x,-.836,z),(x,-.091,z+k*.854),.142,.156,LIGHT)
        for z in np.linspace(-2.82,2.82,14):
            w.spike(IRON,(2.234*side,.149,z),(2.234*side,.166,z),.046,.039,"696358",6)
        for bank in [-1,1]:
            # Braided riparian fringe only inside the existing protected edge.
            # Leave the 5.4 m ramp and the rock placements clear.
            for k in range(14):
                t=3.24+k*1.25+w.rand(-.24,.28)
                h=w.rand(.45,.83)
                z=(1.727+w.rand(-.23,.142))*bank
                blades(w,(t*side,-.213,z),h,8,"999d57",k%4==0)
                blades(w,((t+.31)*side,-.029,bank*1.926),h*.44,7,"777f44")
            for i in range(28):
                t=side*(2.98+i*.627)
                z=bank*1.691
                offset=w.rand(-.09,.114)
                # Irregular wet bank stones, just above the water.
                center=v(t,-.16+offset,z+w.rand(-.114,.13))
                w.spike("patina",center-Y*.233,center+Y*.203,w.rand(.285,.489),
                        w.rand(.197,.28),tone("41463f",w.rand(.66,1.12)),7,jitter=.33)
    w.bake('bank_carpentry')

def kiln():
    w=Yard(667)
    # Shoulder ties, ash marks, stock racks and overlapping slate on Tor's shed.
    w.pad((0,.015,1.06),2.88,2.18,.58)
    w.pad((1.47,.02,-1.032),1.26,1.14,.63)
    w.pad((-.075,.017,-1.03),1.46,1.04,.49)
    for j in [-1,1]:
        x=j*1.707
        w.beam(OAK,(x,.28,.003),(x,2.318,.003),.239,.247,DARK,.024)
        w.beam(OAK,(x,1.625,-.093),(x*.608,2.257,-.093),.149,.153,LIGHT,.011)
        w.beam(OAK,(j*1.813,.349,.048),(j*1.813,2.287,2.31),.109,.125,LIGHT)
        w.beam(OAK,(j*1.811,2.271,.047),(j*1.811,.389,2.276),.106,.103,LIGHT)
        for row in [.41,1.876,2.13]:
            w.box(IRON,(x,row,-.01),(.244,.07,.268),"776752",.009)
            w.spike(IRON,(x,row,-.128),(x,row,-.182),.037,.025,"af8864",6)
        for z in [-.36,.373,1.105,1.838,2.572]:
            w.beam(OAK,(0,3.052,z),(j*1.96,2.249,z),.159,.153,DARK,.012)
        for y in [.461,1.756]:
            w.box(OAK,(j*1.56,y,1.164),(.123,.118,2.178),DARK)
        for i in range(8):
            x=.245*i
            a=v(x*j,3.154-x*.416,0)
            b=v((x+.249)*j,3.193-(x+.249)*.416,0)
            w.beam("roof_tiles",a-Z*.413,a+Z*2.732,.352,.051,tone("886c5a",w.rand(.77,1.12)),.008,twist=-j*.394)
            w.beam("roof_tiles",b-Z*.416,b+Z*2.736,.066,.058,"705442",.005)
    w.box(OAK,(0,2.264,-.163),(3.665,.18,.217),LIGHT,.012)
    w.box(OAK,(0,2.596,-.183),(.152,.836,.149),LIGHT,.014)
    for i in range(2):
        stone_course(w,(-1.6,.13+i*.242,2.194),(1.603,.13+i*.242,2.194),.234,.196,8+i)
    for x in [-1.395,-.483,.438,1.41]:
        w.beam(OAK,(x,.36,2.188),(x,2.24,2.188),.109,.116,DARK,.01)
    w.box(OAK,(-.05,1.795,2.131),(2.907,.139,.13),DARK,.009)
    for i in range(9):
        x=-1.28+i*.287
        length=w.rand(.25,.65)
        w.spike(IRON,(x,1.79,2.13),(x,1.79,1.998),.029,.029,"76685a",6)
        w.spike(OAK,(x,1.795,2.011),(x,1.77-length,2.01),.021,.029,"d19b68",6)
        w.box(IRON,(x,1.79-length,2.01),(.164,.109,.11),"8b8174" if i%2 else "66564c",.018)
    # Ring the charcoal brazier rather than occupy the anvil or tool lanes.
    for i in range(3):
        stone_course(w,(1.002,.118+i*.186,-1.501),(1.963,.118+i*.186,-1.501),.178,.126,3+i%2,"77665c")
    for s in [-1.,1.]:
        x=1.487+s*.444
        w.box(STONE,(x,.53,-1.106),(.129,.26,.816),"a08c74",.013)
        w.box(IRON,(x,.68,-1.106),(.165,.068,.84),"554c44",.011)
    for i in range(22):
        p=v(1.45+w.rand(-.335,.337),.691+w.rand(-.04,.047),-1.121+w.rand(-.259,.291))
        w.spike("ember" if i%3==0 else "patina",p-Y*.102,p,.123,.078,"b85627" if i%3==0 else "423c39",6,jitter=.46)
    w.bake("forge_joinery")

def shrine():
    w=Yard(676)
    w.pad((0,.025,.1),1.694,1.378,.60)
    w.pad((-2.5,.023,-.35),.996,.801,.59)
    w.pad((2,.019,.8),1.575,.862,.43)
    w.origin((0,0,.161))
    # Carved voussoirs outline the existing 2.70 x 2.22 m stone arch.
    # The keystone and springers are just forward of the slab.
    for j in [-1,1]:
        x=j*1.259
        for i in range(6):
            w.box(STONE,(x,i*.261+.129,-.753),(.289,.251,.356),tone("bfb895",w.rand(.78,.99)),.012)
        for y in [.188,1.312]:
            w.box(STONE,(x,y,-.742),(.402,.115,.423),"b8a88d",.018)
        for k in range(5):
            p=v(x-.185*j+.052*k*j,.344,.46+w.rand(-.11,.107))
            r=w.rand(.028,.047)
            w.spike("patina",p,p+Y*w.rand(.113,.251),r,.9*r,"d1ae71",7)
        for i in range(6):
            blades(w,(j*(1.06+w.rand(-.26,.41)),.008,-.286+w.rand(-.86,.84)),.34,7,"737e46")
    for i in range(15):
        t1=i*pi/15+.006
        t2=(i+1)*pi/15-.006
        def arch(t,r,z):return v((1.209+r)*cos(t),1.331+(.783+r)*sin(t),z)
        q=.152 if i!=7 else .22
        for z,zsign in [(-.966,-1),(-.544,1)]:
            w.face(STONE,[arch(t1,-.097,z),arch(t2,-.097,z),arch(t2,q,z),arch(t1,q,z)],Z*zsign,
                tone("bcb6a1",w.rand(.85,1.06)),[.63,.68,1.,.96])
        for extent in [q,-.097]:
            out=v(cos(t1),sin(t1),0)*extent
            w.face(STONE,[arch(t1,extent,-.966),arch(t2,extent,-.966),arch(t2,extent,-.544),arch(t1,extent,-.544)],out,
                   "a8a48c" if extent>0 else "6e6758")
    w.origin()
    w.box(OAK,(-2.5,.86,-.35),(1.185,.085,.75),"eee5ca",.013)
    # Sill rail and joined braces underneath the keeper's tabletop, leaving
    # its story contact surface free for the patient's and returned effects.
    for x in [-2.981,-2.019]:
        w.box(OAK,(x,.228,-.35),(.096,.098,.788),LIGHT,.012)
        w.beam(OAK,(x,.154,-.321),(-2.5,.827,-.321),.068,.072,LIGHT,.009)
    w.bake("keeper_arch")

def vessel(w,center,r,h,color,handle=True,n=14):
    # A turned hollow vessel with a lower foot, belly and returned lip.
    p=np.array(center)
    outer=[(.67,0),(.72,.055),(.696,.081),(.948,.58),(.975,.683),(.915,.824),
           (.949,.923),(1.,.95),(.964,.997),(.862,1),(.842,.93),(.82,.818),(.84,.56),(.52,.118)]
    rings=[]
    for width,y in outer:
        rings.append([p+Y*(h*y)+r*width*v(sin(i*tau/n),0,cos(i*tau/n)) for i in range(n)])
    for i,b in enumerate(rings[1:],1):
        a=rings[i-1]
        for j in range(n):
            mid=(b[j]+b[j-1])*.5-p
            outward=norm(v(mid[0],0,mid[2]))
            outside=(outward if i<9 else -outward)+Y*(3 if i in (8,9) else 0)
            shade=[.64,.72,.86,1.,.97,.91,.81,1.,1.,1.,.69,.51,.34,.21]
            w.face("patina",[a[j-1],a[j],b[j],b[j-1]],outside,
                   "c89966" if i==8 else color,[shade[i-1],shade[i-1],shade[i],shade[i]])
    w.face("patina",rings[-1],Y,color,.16)
    if handle:
        pts=[v(r*x,y*h,0)+p for x,y in [(.884,.82),(1.22,.82),(1.32,.727),(1.295,.509),(.854,.335)]]
        for a,b in zip(pts,pts[1:]):w.spike("patina",a,b,r*.119,r*.11,color,6)

def vessels():
    w=Yard(192)
    for j,n in enumerate([8,5,3]):
        r=.15-j*.025
        h=.15+.026*n
        x=-.52+j*.38
        vessel(w,(x,.86,0.),r,h,["985232","a76547","8a4e32"][j])
        for i in range(n+1):
            w.box("patina",(x+.025,.86+i*h/n,-r),(.026,.003,.006),"e1cc89")
    w.bake("beds_pots")

def room():
    w=Yard(653)
    # Furniture stays in the worktable and rear window envelopes. The original
    # checks and puzzles keep their anchors and receive real moving water.
    for i in range(5):
        w.box(OAK,(0,.858,.765+i*.145),(1.695,.015,.144),
               tone("eac49a",1.-.051*((i*7)%3)),.004)
    w.box(OAK,(0,.737,.709),(1.65,.152,.056),LIGHT,.01)
    w.box(OAK,(0,.709,.68),(1.665,.024,.028),DARK,.006)
    for j in [-1,1]:
        w.beam(OAK,(.706*j,.23,.813),(.312*j,.746,.813),.061,.075,LIGHT,.005)
        w.box(OAK,(.71*j,.188,1.052),(.078,.066,.574),DARK,.004)
        w.box(OAK,(.735*j,1.455,1.534),(.118,1.515,.11),DARK,.014)
        w.beam(OAK,(1.884*j,.391,1.616),(1.884*j,2.182,1.616),.166,.161,DARK,.009)
        w.box(OAK,(j*1.365,.882,1.537),(1.201,.082,.257),LIGHT,.006)
        w.box(OAK,(j*1.294,1.837,1.61),(1.061,.083,.113),LIGHT,.006)
        w.beam(OAK,(1.806*j,.331,1.647),(1.296*j,.879,1.647),.094,.081,DARK)
    for wall in (-1,1):
        for z in (-1.32,.45):
            w.box(OAK,(1.888*wall,1.29,z),(.106,1.91,.114),LIGHT,.012)
        w.box(OAK,(1.916*wall,1.637,-.422),(.093,.168,1.997),DARK)
        for j in range(6):
            w.spike(OAK,(1.888*wall,1.639,-1.11+j*.27),(1.759*wall,1.691,-1.11+j*.27),.026,.025,"ebc995",6)
    w.box(OAK,(0,1.388,1.481),(1.43,.073,.171),DARK,.009)
    for j in [-1,1]:
        w.beam(OAK,(j*.566,1.162,1.571),(j*.566,1.377,1.414),.055,.071,LIGHT)
    for i in range(5):
        r=w.rand(.07,.099)
        vessel(w,(-.516+.238*i,1.425,1.464),r,w.rand(.101,.262),["708783","8e603f","8b5342","bc9c6b","788a76"][i],False,9)
    # Beeswax and rush wicks on the same shelf. Warm bounce is local to
    # the stationary fittings. No dynamic light or gameplay volumes here.
    for x in [-1.721,-1.58,1.58]:
        w.spike('patina',(x,.92,1.513),(x,1.135,1.513),.043,.041,'cfb882',7)
        w.spike('ember',(x,1.135,1.513),(x+.01,1.204,1.513),.024,.002,"eacf87",6)
    w.pad((0,.016,1.08),1.48,.942,.65)
    w.bake("workroom")

def green():
    w=Yard(51)
    # One bent fringe for dozens of shared, instanced verge clumps.
    for i in range(6):
        pos=v(w.rand(-.42,.48),-.016,w.rand(-.26,.24))
        blades(w,pos,w.rand(.127,.262),7,"8a8a4c" if i%2 else "717d39")
    for j in range(3):
        p=v(.21+j*.046,-.015,w.rand(.04,.144))
        k=p+v(-.08,.231+w.rand(-.04,.042),.054)
        w.face('reed',[p-X*.007,k-X*.003,k+X*.003,p+X*.007],Z,"838145")
        for a in range(5):
            spoke=v(cos(a*tau/5),.18,sin(a*tau/5))
            t=np.cross(spoke,Y)
            w.face("reed",[k,k+spoke*.017-t*.012,k+spoke*.033,k+spoke*.017+t*.012],Y,"efdb9a" if j else "c6a862")
    w.bake("buttercups")

def scatter():
    w=Yard(9454)
    # Seasoned ground around the existing village market and stalls.
    for i,(x,z,dx,dz) in enumerate([(-5.4,11.5,2.411,2.395),(7,10.3,1.788,2.12),(-5.1,.71,1.638,1.312),
             (-6.9,8.45,1.602,1.334),(-2.968,9.2,1.474,.842),(4.4,12.1,1.4,.72),
             (-3.614,7.474,1.397,1.123),(-7.958,-.594,1.736,1.833),(2.23,7.701,.987,.811)]):
        w.pad((x,.021+.0004*i,z),dx,dz,.615)
    for side in [-1,1]:
        for i in range(42):
            z=-13.36+i*.372
            x=(1.81+w.rand(-.09,.207))*side
            base=v(x,.038,z)
            a=base+Z*w.rand(.092,.178)
            b=base-Z*w.rand(.078,.164)
            w.beam(STONE,a-Y*.036,b-Y*.036,w.rand(.148,.336),.126,
                   tone("9a9485",w.rand(.74,1.066)),.027,twist=w.rand(-.11,.11))
    w.bake("village_verge")

def curtain():
    # The privacy linen remains c. 30 mm either side of the real camera
    # clearance. Bias-cut lower hem and the load of the ties give it weight.
    w=Yard(7654)
    def pleat(t,y):
        a=t*tau*7.0+.31*sin(t*9.)-.12*y*sin(t*6.7)
        low=1.-y
        return v((t-.5)*(1.135-.023*y)+low*.004*sin(a),
                 .311+1.419*y-.024*sin(pi*t)**2-.019*sin(t*7*pi)**2*low,
                 -.536+(.026+.009*low)*sin(a)+.023*low*sin(t*4.+.3))
    steps=[.0,.021,.026,.045,.053,.061,.071,.206,.46,.79,.947,.962,.988,1.]
    for i in range(42):
        a,b=i/42.,(i+1)/42.
        for j,(y0,y1) in enumerate(zip(steps,steps[1:])):
            band=j in [1,3,5,10]
            color=("56636a" if j==3 else "798583") if band else "bdaf92"
            xy=[(a,y0),(b,y0),(b,y1),(a,y1)]
            corners=[pleat(x,y) for x,y in xy]
            def dye(x,y):
                return .97-.11*cos(x*tau*7.-.6)-.09*(1.-sin(y*pi))-.075*sin(4*x+3*y)**2
            w.face("linen",corners,Z,color,[dye(x,y) for x,y in xy],[(x*6,y*7) for x,y in xy],
                   [norm(np.cross(pleat(x+.002,y)-pleat(x-.002,y),Y)) for x,y in xy])
    for i in range(8):
        x,t,z=pleat(i/7.,1)
        w.beam("linen",(x,t-.071,z+.014),(x,1.817,-.503),.031,.012,"9e8866")
        w.beam("linen",(x,1.817,-.50),(x,1.817,-.58),.031,.011,"93856c")
        w.beam("linen",(x,1.817,-.574),(x,t-.024,z-.009),.031,.009,"9e8866")
    for x in [-.6,.6]:
        w.box(OAK,(x,.057,-.536),(.101,.112,.428),LIGHT,.012)
        w.box(OAK,(x,1.749,-.539),(.078,.045,.078),DARK,.006)
        w.beam(OAK,(x,.067,-.35),(x,.288,-.541),.036,.037,LIGHT,.005)
    # A narrow bead below the work shelf, mortise rails and feet.
    w.box(OAK,(0,.621,0),(.706,.026,.399),DARK,.005)
    w.box(OAK,(0,.264,0),(.566,.052,.043),LIGHT,.005)
    for x in [-.27,.27]:
        w.box(OAK,(x,.039,0),(.095,.07,.372),LIGHT,.008)
        w.box(OAK,(x,.583,0),(.076,.065,.335),LIGHT,.009)
        w.beam(OAK,(x,.083,0),(x*.47,.26,0),.026,.026,DARK,.004)
    w.bake("care_linen")
