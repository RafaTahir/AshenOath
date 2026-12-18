"""Village joinery and service fittings. Tabletop and hand positions are fixed."""
from byways import sack
from stonework import *

def sheet(m,c,w,h,z,angle,n,sun,ink=True):
    a=v(cos(angle),sin(angle),0);b=v(-sin(angle),cos(angle),0);out=Z*z
    def at(u,r):
        curl=abs(u)**4*.009+max(-r,0)**2*.019+cos(u*6.)*.002
        return c+a*u*w*.5+b*r*h*.5+out*curl
    for j in range(4):
        for i in (-1.,0.):
            u=.5*j-1
            m.face("linen",[at(u,i),at(u+.5,i),at(u+.5,i+1),at(u,i+1)],out,sun,[.87,.86,.98,1.])
    if ink:
        for i in range(n):
            y=.62-i*1.15/n
            u=m.rand(.075,.8)
            for a1,a2 in ((-.76,0.),(.0,u)):
                m.face("linen",[at(a1,y)+out*.006,at(a2,y)+out*.006,at(a2,y+.044)+out*.006,at(a1,y+.044)+out*.006],out,"756249")
    pin=at(.0,.831)
    m.spike("metal",pin-.004*out,pin+.013*out,.017,.012,"59462b",6)
    wax=at(.55,-.67)
    m.spike("linen",wax, wax+out*.011,.027,.023,"8a3720",8,jitter=.09)

def village():
    m=Yard(812)
    for x in (-.55,.55):
        m.beam("timber",v(x,-.036,0),v(x,1.79,0),.16,.16,"926f50",.011)
        m.box("metal",v(x,.178,0),(.17,.056,.17),"604d35",.007)
        m.box("metal",v(x,1.472,0),(.17,.08,.17),"604d35",.007)
        m.pad(v(x,.05,0),.234,.217,.73)
    for j in range(6):
        m.box("timber",v(.0,.871+.151*j,.0),(1.55,.15,.118),tone("bf9361",m.rand(.782,1.04)),.005)
    for z in (-1.,1.):
        p=z*Z
        for h in (.784,1.678):
            m.box("timber",v(0,h,.095*z),(1.61,.074,.077),"765033",.006)
            for x in (-.55,.55):
                b=v(x,h,.102*z)
                m.spike("metal",b,b+.051*p,.021,.018,"775f3c",7)
        m.beam("timber",v(-.55,.513,0),v(-.239,.809,.07*z),.083,.081,"9a764c",.005)
        m.beam("timber",v(.55,.513,0),v(.239,.809,.07*z),.083,.081,"9a764c",.005)
        for x,y,w,h,tilt,color in [(-.458,1.321,.294,.399,.095,"e3ca91"),(-.127,1.145,.285,.386,-.11,"d2b47c"),
                                  (.222,1.316,.298,.461,-.065,"f1dfa8"),(.532,1.131,.199,.284,.079,"b59869")]:
            sheet(m,v(x,y,z*.096),w,h,z,tilt,7,color)
        for i in range(13):
            x=-.813+i*.134
            m.beam("timber",v(x,1.872,.0),v(x,1.766,.284*z),.14,.037,tone("89603b",m.rand(.76,1.1)),.004)
    m.box("timber",v(0,1.877,.0),(1.797,.058,.077),"674a33",.008)
    m.bake("town_copies")

def proclamation():
    m=Yard(1713)
    m.beam("timber",v(0,-.016,0),v(0,1.281,0),.107,.113,"8a6447",.006)
    m.pad(v(0,.049,0),.194,.178,.68)
    m.box("timber",v(0,1.20,0),(1.45,.85,.09),"805732",.01)
    for side in (-1.,1.):
        m.beam("timber",v(0,.51,.0),v(.47*side,.82,0),.073,.079,"7e644b",.007)
        m.box("timber",v(.69*side,1.201,0),(.093,.892,.134),"7c684c",.009)
        for h in (.807,1.594):
            m.box("timber",v(0,h,.059*side),(1.51,.075,.048),"815e49",.005)
        m.beam("timber",v(-.677*side,.801,-.085),v(0,1.197,-.085),.059,.067,"937345",.005)
        m.beam("timber",v(.677*side,1.59,-.085),v(0,1.197,-.085),.059,.067,"806343",.005)
        for x in (-.58,.58):
            p=v(x,1.416,.068*side)
            m.spike("metal",p-Z*.031*side,p+Z*.013*side,.023,.022,"9e7c49",8)
    m.box("metal",v(0,1.656,.0),(1.524,.045,.202),"8a6747",.012)
    m.bake("clerk_frame")

def table(m,w,h,d):
    for end in [-1.,1.]:
        for sign in [-1.,1.]:
            foot=v(end*(w*.5-.078),.015,sign*(d*.5-.069))
            m.beam("timber",foot,foot+Y*(h-.052),.089,.096,"af855c",.012,.91)
            m.beam("timber",foot+Y*(h-.304),foot+Y*(h-.103)-X*end*.143,.047,.046,"aa8055",.005)
            m.box("metal",foot+Y*.073,(.109,.042,.108),"584331",.005)
            m.pad(foot+Y*.029,.193,.179,.65)
        m.box("timber",v(end*(w*.5-.078),.161,0),(.066,.071,d-.073),"956941",.006)
        m.box("timber",v(.0,h-.101,end*(d*.5-.068)),(w-.146,.099,.047),"916645",.005)
    m.box("timber",v(.0,.169,0),(w-.113,.05,.063),"744f38",.004)
    n=3 if d<.6 else 5
    for i in range(n):
        z=d*((i+.5)/n-.5)
        m.box("timber",v(0,h-.027,z),(w,.054,d/n-.001),tone("c2a077",m.rand(.88,1.083)),.005)
        for end in [-1.,1.]:
            start=v(end*(w*.5-.083),h-.005,z)
            m.spike("metal",start,start+Y*.007,.01,.008,"543f31",6)
    m.pad(v(0,.048,0),.56*w,d*.675,.363)

def tables():
    for name,w,h,d in [("hawker",.9,.77,.42),("trinkets",1.65,.81,.48),
                       ("bench_legs",1.10,1.,.80),("clerk_table",1.7,.82,.78)]:
        m=Yard(302)
        table(m,w,h,d)
        m.bake(name)

def firepot():
    m=Yard(8102)
    # Four iron hooks grip the vessel at the old rim height. Hearthstones sit
    # on either side of a charred log and a pile of hot cooking ash.
    for j in range(10):
        a=j*tau/10.
        side=X*cos(a)+Z*sin(a)
        c=side*.393+Y*.086
        m.origin(c,a*-180/pi)
        m.box("medieval_brick",v(0,0,0),(.154,.131,.23),tone("988372",m.rand(.65,1.027)),.021)
    m.origin()
    m.spike("medieval_brick",Y*.004,Y*.11,.326,.356,"584637",13,jitter=.058)
    for j in range(7):
        a=j*tau/7.
        out=X*cos(a)+Z*sin(a)
        m.spike("timber",Y*.16+out*.31,Y*.19-out*.027,.046,.041,"664432",6)
        m.spike("ember",Y*.197+out*.198,Y*.284+out*.171,.047,.012,"fb9a51",5)
    for sign in (-1.,1.):
        a=X*sign*.307+Y*.142; b=X*sign*.272+Y*.602
        m.spike("metal",a,b,.031,.019,"382d25",6)
    m.spike("metal",v(-.304,.581,0.),v(.304,.581,0.),.018,.018,"403428",6)
    m.spike("metal",Y*.382,Y*.57,.014,.015,"403428",6)
    m.pad(v(0,.046,0),.635,.62,.665)
    m.bake("porridge")
