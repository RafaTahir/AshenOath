"""Small, repeated, close-view fittings made from the retained finish kit."""
from stonework import *
from wildwood import bank_fern,leaf

def path():
    m=Yard(23)
    # An exposed alder root just proud of a cart rut. Both forks dip under
    # the path instead of lying on top like boards. Scale in X at placement.
    b=v(-.55,.002,.11)
    for j in range(9):
        end=v(-.55+.122*(j+1),.005+.077*sin(pi*(j+1)/9)**1.28,.112*cos(.65*(j+1)))
        r=.062-.004*j
        direction=norm(end-b)
        m.spike("timber",b-.024*direction,end+.018*direction,r,r-.003,"947763",7,(.95,.84),jitter=.101)
        if j in (1,4,6):
            f=Z*(1 if j!=4 else -1)
            fork=end+X*.123+f*.126
            m.spike("timber",end-.012*X,fork,.03,.019,"aa865d",6)
            m.spike("timber",fork,fork-Y*.107+f*.157-X*.058,.022,.008,"6b553a",5)
        b=end
    m.pad(v(0,.061,.012),.483,.117,.48)
    m.bake("alder_toe")
    m=Yard(923)
    m.beam("timber",v(-.2,-.1,0),v(-.09,1.16,0),.101,.096,"ae9064",.014)
    for i in range(4):
        t=v(-.44,.81+i*.056,.07)
        end=t+v(.87+m.rand(-.119,.08),.101+.013*i,.05)
        m.beam("timber",t,end,.041,.076,tone("a4987d",m.rand(.84,1.07)),.007)
        m.spike("timber",end,end+v(.128,-.027,0),.023,.003,"caa476",4)
    m.spike("metal",v(-.113,.98,.086),v(-.113,.98,.145),.022,.019,"594139",6)
    bank_fern(m,v(-.24,0,.05),.275)
    m.bake("split_wayboard")


def sack(m,c,r):
    # Pinch the neck, wind the cord and fold the excess back.
    def pt(row,i):
        y,w,offset=row
        a=tau*i/14.
        h=1.+.073*sin(6*a)-.054*cos(3*a)
        return c+r*v(offset+.266*w*cos(a)*h,y,.172*w*sin(a)*h)
    rows=[(.006,.71,0),(.081,1.08,0),(.21,.945,.024),(.29,.61,.031),
          (.33,.154,.016),(.36,.16,.016),(.384,.21,.05),(.403,.203,.063)]
    for i in range(14):
        color=tone("aa8663",.849+.084*sin(i*2.64)+.073*cos(i*5.76))
        for j in range(1,len(rows)):
            a=rows[j-1];b=rows[j]
            side=v(cos((i+.5)*tau/14.),.3,sin((i+.5)*tau/14.))
            m.face("linen",[pt(a,i),pt(a,i+1),pt(b,i+1),pt(b,i)],side,color,(.41 if j==1 else .96))
        m.face("linen",[pt(rows[-1],i),pt(rows[-1],i+1),c+r*v(.063,.393,0)],Y,"805e41")
    for j in (0.,.012):
        bottom=c+v(.016,.325+j,0)*r
        m.spike("linen",bottom,bottom+.012*Y*r,.046*r,.046*r,"5e472c",10)


def wash():
    m=Yard(701)
    sack(m,v(.013,.013,-.01),1.)
    # Uneven staves, metal hoops and a bent bail. Leave the bucket open.
    c=v(-.524,0,.18)
    for i in range(12):
        a=tau*i/12.;r=X*cos(a)+Z*sin(a)
        centre=c+r*.127+Y*.021
        m.beam("timber",centre,centre+r*.041+Y*(.332+m.rand(-.01,.01)),.085,.017,tone("aa9078",m.rand(.82,1.21)),.003,up=r,taper=1.066)
        for y in (.058,.293):
            side=norm(np.cross(r,Y))
            p=c+r*(.14+y*.12)+Y*y
            m.beam("metal",p-side*.05,p+side*.05,.014,.033,"685746",.003)
    m.spike("timber",c+Y*.006,c+Y*.046,.128,.122,"573b21",12)
    left=c+v(-.174,.311,0.)
    for i in range(1,11):
        right=c+v(-.174*cos(i*.1*pi),.311+.156*sin(i*pi*.1),.07*sin(i*pi*.1))
        m.spike("metal",left,right,.008,.008,"645848",5)
        left=right
    for i in range(3):
        m.beam("timber",v(.159,.047,-.14+.054*i),v(1.021+m.rand(-.13,.069),.026,.07+.054*i),.056,.044,"9a7555",.005)
    # A patched strip of red wool.
    for k in range(9):
        def edge(j,t):
            a=j*tau*.144
            return v(-.31+.089*j,.038+.042*(.78+.63*sin(a+.17*t)),.4+.15*t+.106*sin(j*.46))
        for lane in range(2):
            m.face("linen",[edge(k,lane),edge(k,lane+1),edge(k+1,lane+1),edge(k+1,lane)],Y,"7e3324" if k!=1 else "aa7355")
    m.pad(v(.023,.039,0),.352,.258,.65)
    m.pad(v(-.526,.042,.18),.233,.232,.67)
    m.bake("wash_day")
    m=Yard(245)
    bank_fern(m,v(.0,.0,.0),.34)
    for j in range(9):
        angle=j*2.4
        direction=v(sin(angle),0,cos(angle))
        leaf(m,direction*.043,v(0,m.rand(.182,.43),0)+direction*m.rand(.063,.29),.033,"879543")
    m.bake("wild_sorrel")


def cage(m,origin,height=1.):
    for y,rad in [(-.173,.137),(.155,.15)]:
        base=origin+Y*height*y
        m.spike("metal",base-.022*Y*height,base+.007*Y*height,rad*height,rad*height,"705237",6)
    m.spike("metal",origin+.16*Y*height,origin+.236*Y*height,.15*height,.028*height,"746048",6)
    for i in range(6):
        a=tau*i/6.
        k=origin+v(cos(a)*.122,0,sin(a)*.122)*height
        m.spike("metal",k-.177*Y*height,k+.15*Y*height,.014*height,.011*height,"594938",5)


def lamp():
    m=Yard(820)
    m.beam("timber",-.043*Y,1.68*Y,.107,.108,"9c7858",.014)
    m.beam("timber",v(-.125,1.531,0),v(.68,1.531,0),.082,.091,"977451",.01)
    m.beam("timber",v(.0,1.12,0.),v(.379,1.53,.0),.061,.058,"816748",.009)
    m.spike("metal",v(.56,1.58,0),v(.56,1.358,0),.024,.014,"5c473b",6)
    for y in (.051,1.51):m.spike("metal",y*Y,(y+.063)*Y,.091,.091,"594333",8)
    cage(m,v(.56,1.17,0))
    m.bake("keeper_lantern")
    m=Yard(104)
    cage(m,v(0,0,0),1.54)
    m.spike("candle",-.24*Y,.19*Y,.158,.158,"8a5f38",6)
    m.spike("metal",.34*Y,1.61*Y,.018,.015,"584637",5)
    m.bake("archive_lamp")
