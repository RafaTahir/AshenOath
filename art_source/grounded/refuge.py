"""Hearthward and Lantern Reach. Open buildings so every work station and
rescue handoff can keep its original position. New work sits on the same four
post positions and the old rain panels form the underside of each roof."""
from stonework import *


def lantern(h,anchor,depth):
    top=anchor-Y*depth
    h.spike("metal",anchor,top,.014,.019,"82694e",6)
    h.spike("metal",top,top-Y*.09,.032,.216,"826443",6)
    for j in range(5):
        q=top+v(.164*cos(j*tau/5),-.087,.164*sin(j*tau/5))
        h.spike("metal",q,q-Y*.296,.016,.011,"876747",4)
    h.spike("candle",top-Y*.118,top-Y*.346,.124,.132,"e3b876",6)
    h.spike("metal",top-Y*.374,top-Y*.421,.197,.12,"956e3f",5)


def shelter(h,w,d,spring,rise,spacing,surface):
    # Ends are half-timbered with a raised tie and a central kingpost. Knock
    # out all the panels below the tie so Kael can work and turn in place.
    c="ac885f"
    for side in (-1,1):
        x=side*w
        h.box("timber",(x,spring-.033,0),(.257,.227,2*d+.97),c,.031)
        for g in (-1,1):
            post=v(x,0,g*d)
            h.box("medieval_brick",post+Y*.271,(.391,.583,.39),"a49c86",.057)
            h.box("cobblestone",post+Y*.516,(.462,.103,.469),"c3b298",.021)
            h.beam("timber",post+Y*.571,post+Y*spring,.238,.259,
                   tone(c,h.rand(.9,1.144)),.021,taper=.89)
            for u in (X*side,Z*g):
                h.beam("timber",post+Y*(spring-1.174),post+Y*(spring-.059)-u*1.162,
                       .139,.179,c,.019)
            h.box("metal",post+Y*.638,(.254,.101,.273),"654f3e",.012)
            h.box("metal",post+Y*(spring-.46),(.255,.101,.267),"7e6349",.012)
            h.pad(post+Y*.036,.553,.589)
        z=side*d
        h.box("timber",(0,spring+.11,z),(2*w+1.07,.229,.222),c,.019)
        h.box("timber",(0,spring+rise*.5+.223,z),(.263,rise+.418,.245),c,.019)
        for k in range(-2,3):
            p=v(w*.367*k,spring+.2,z)
            h.beam("timber",p,p+Y*(rise*(1.-abs(.367*k))+.124),.132,.15,c,.016)
        for g in (-1,1):
            h.beam("timber",(g*w*.43,spring+.139,z),(0,spring+rise*.921,z),
                   .132,.165,"927155",.013)
        for i in (-1,0,1):
            u=v(.58*i*w,spring-.074,z)
            lantern(h,u,.507 if w>5. else .268)
    edges=np.linspace(-d-.397,d+.397,spacing+1)
    boards=8 if w>5 else 5
    pitch=atan2(rise,w)
    for side in (-1,1):
        for z in edges:
            h.beam("timber",(0,spring+.323+rise,z),(side*(w+.563),spring+.141,z),
                   .148,.216,h.rng.choice([c,"8c694c","98765c"]),.017)
        for j in range(boards):
            r=(w+.569)/boards
            k=(j+.5)*r
            p=v(k*side,spring+.50+rise-(rise+.164)*(k/(w+.569)),0)
            h.beam(surface,p-Z*(d+.563),p+Z*(d+.563),r*1.084,.118,
                   tone("ad8263" if surface=="roof_tiles" else "a69273",h.rand(.88,1.116)),.016,
                   twist=-pitch*side)
            for g in (-1.,1.):
                q=p+Z*(d+.595)*g
                h.beam("timber",q+(X-Y*np.tan(pitch)*side)*.541*r,
                       q-(X-Y*np.tan(pitch)*side)*.541*r,.131,.221,"b9916a",.017)
        h.box("timber",(side*(w+.524),spring+.222,0),(.137,.221,2*d+1.276),"8b714e",.029)
    h.beam(surface,(0,spring+.49+rise,-d-.723),(0,spring+.49+rise,d+.723),.531,.19,"917050",.049)
    for z in edges[1:-1:2]:
        p=v(0,spring,z)
        h.beam("timber",p-X*w,p+X*w,.19,.221,c,.018)
        h.box("timber",p+Y*(.5*rise+.227),(.177,rise+.245,.201),c,.018)


def hall():
    h=Yard(765)
    h.origin((-5,0,0))
    shelter(h,6.,5.5,3.693,1.96,11,'roof_tiles')
    h.bake("relief_hall")


def porch():
    h=Yard(491)
    h.origin((5.5,0,-3.))
    shelter(h,3.5,4.,3.238,1.31,7,'timber')
    h.bake("record_porch")


def quay():
    # Timber cheeks and bank stone finish the service path, without
    # bridging the player's survey, handcart and ferry work.
    h=Yard(194)
    h.origin((6.5,-.02,0))
    for side in (-1.,1.):
        for j in range(9):
            mid=v(.667*(j-4),-.214,side*2.019)
            h.box("medieval_brick",mid,(.661,.463,.137),tone('867965',h.rand(.77,1.14)),.022)
        for j in range(7):
            mid=v(3.015*side,-.216,.565*(j-3))
            h.box("timber",mid,(.133,.524,.56),tone("a99168",h.rand(.73,.96)),.025)
        for j in [-1.,1.]:
            p=v(2.851*side,-.42,1.838*j)
            h.spike('timber',p,p+Y*.61,.103,.099,'795c3c')
            h.spike('metal',p+Y*.524,p+Y*.579,.11,.111,'88674a')
    for k in range(20):
        h.box("timber",(.34*(k-9.5),.073,-3.066),(.321,.071,1.535),
              tone("a78a69",h.rand(.77,1.22)),.019)
    for side in (-1,1):
        h.box("timber",(0,.072,-3.061+side*.78),(6.94,.136,.143),"7d6047",.019)
    h.bake("landing_sill")
