"""Ashlar over a cut through alternating sandstone and clay.
The existing quadrant road has six metres to the turn. The natural ramp
is above head height at its peak. Seat broken bedrock in that ramp and run
ivy over the exposed rib edges. Do not extend into the supported road.
"""
from stonework import *
from watershed import leaf_set
from wildwood import bank_fern


def bedrock(h, p, r, length, color):
    corners = [v(r*cos(t*pi/3), 0., length*sin(t*pi/3)) * h.rand(.87,1.12) for t in range(6)]
    rings = [[p+u*h.rand(.87,1.1)-Y*h.rand(.4,.65) for u in corners],
             [p+u+Y*h.rand(.05,.214) for u in corners],
             [p+u*h.rand(.46,.65)+Y*h.rand(.32,.47)-Z*.1 for u in corners]]
    for j in range(2):
        a,b=rings[j:j+2]
        for k in range(6):
            u,v0=corners[k-1:k+1] if k else (corners[-1],corners[0])
            h.face("medieval_brick",[a[k-1],a[k],b[k],b[k-1]],u+v0+Y*.14,
                   color, [.57+.22*j,.56+.21*j,.86+.13*j,.82+.13*j])
    h.face("forest_ground",rings[2],Y,"aea575")


def track(h):
    """The axle leaves two parallel grooves through the double turn.
    Keep the final strip inside the meeting plane of the two sectors."""
    stations=[]
    for z in (-1.87,-1.25,-.1,.72,1.5):
        stations.append((v(0,.018,z),X))
    for a in np.linspace(.0,pi*.5,10)[1:]:
        out=X*cos(a)+Z*sin(a)
        stations.append((v(-2.5,.018,1.5)+out*2.5,out))
    for a in np.linspace(0.,pi*.5,10):
        out=Z*cos(a)+X*sin(a)
        stations.append((v(-3.5,.018,6.5)-out*2.5,out))
    for z in (7.12,7.71,7.99):
        stations.append((v(-6,.018,z),X))
    for side in (1.,-1.):
        last=None
        along=0.
        for i,(pt,out) in enumerate(stations):
            w=(.206+h.rand(-.026,.047))*(.42 if i==0 else 1.)
            pt=pt+out*(side*.67+.024*cos(i*1.38))
            row=[pt+out*(w*u)+Y*(.008-.007*abs(u)) for u in (-1.,-.61,.24,1.)]
            if last is not None:
                length=np.linalg.norm(last[1]-row[1])
                tint=('8e8069','c0a986','bc9f7b','847a63')
                for j in range(3):
                    h.face('forest_ground',[last[j],row[j],row[j+1],last[j+1]],Y,
                           tone(tint[j],h.rand(.952,1.086)),[.86,.90,1.,.96],
                           [(j*.135,along),(j*.135,along+length),((j+1)*.135,along+length),((j+1)*.135,along)])
                along+=length
            last=row


def verge(h):
    # A weathered retaining course follows the *outside* of the second
    # turn. Its cap carries loose spalls and the fern roots into the bank.
    for i in range(7):
        x=1.87-.827*i
        y=.23+.049*cos(i*1.8)
        lower=v(x,y,6.89+.08*sin(i*1.3))
        h.box('medieval_brick',lower,(.813,.441,.64),tone('897d69',h.rand(.85,1.12)),.052)
        if i<6 and i!=3:
            h.box('medieval_brick',lower+v(-.321,.292,.124),(.773,.18,.607),'a29277',.034)
        q=lower+v(-.19,.3+.192*sin(3.81*i),.416)
        bedrock(h,q,.608,.552,tone('877d67',h.rand(.79,1.04)))
        bank_fern(h,lower+v(-.27,.217,-.124),.36+.31*abs(sin(i*1.1)))
        top=q+v(-.03,.51,.126)
        leaf_set(h,top,.91+h.rand(-.25,.59),.91,'818847' if i%2 else '6d823c',5)
    # The short and long slopes have unequal profiles. Fit each separately
    # and embed the back of each stone, presenting its weathered front.
    for s,row in [(-1,[(3.37,.11,-1.02),(3.68,.41,-.48),(3.68,.74,.24),
                       (3.02,.11,.38),(3.21,.32,1.01),(4.22,.96,.12)]),
                  (1,[(3.19,.07,-.72),(3.51,.34,1.21),(3.44,.68,2.5),
                      (3.36,.98,3.54),(3.71,1.43,4.43),(3.61,1.57,5.48)])]:
        for i,(x,y,z) in enumerate(row):
            root=v(x*s,y,z)
            bedrock(h,root,.581 if i>0 else .49,.619,tone('998c76',h.rand(.74,1.03)))
            if i!=2:
                leaf_set(h,root+v(.061*s,.32,-.07),.746+.24*sin(i*4.74),.66,'687c37' if i%2 else '829050',5)
            if i%2==0:bank_fern(h,root-X*s*.359,.482)


def cutting():
    h=Yard(1617)
    for side in (1.,-1.):
        # The inner mitre has a shorter approach, and is almost entirely
        # front-facing from the path. Bring the bed back from its toe.
        p=v(side*3.984,.012,-1.1)
        pts=[(.035,.01,.0,.98),(.66,.055,.15,1.16),(1.11,.182,.42,.89),
             (.39,.512,1.12,1.124),(-.23,.04,.41,.74),(.59,.885,1.81,.88),
             (.015,.38,1.39,.75),(.46,1.201,2.52,.74)]
        for i,(x,y,z,r) in enumerate(pts):
            if side>0.:y*=.33
            q=p+v(side*x,y,z*(1.62 if side>0 else 1.))
            bedrock(h,q,h.rand(.64,.84)*r,h.rand(.61,1.17)*r,tone("938771",h.rand(.85,1.08)))
            if i in (0,3,5,7):
                leaf_set(h,q+Y*.25,h.rand(.74,1.03),.69,"717634" if i%2 else "748343",6)
                if i==3:
                    h.spike("timber",q,q+Y*.947,.09,.046,"716141",6)
                    leaf_set(h,q+Y*.709,.946,.779,"687837",6)
        for i in range(4):
            spot=v(side*h.rand(2.99,3.26),.118*i,(.75 if side<0 else 1.14)*i-1.665)
            bank_fern(h,spot,h.rand(.37,.65))
        # Cap the outside post with a voussoir return and an impost. The
        # arch diagonal runs from (-2.88,1.6) to (1.92,6.4) in local x,z.
        root=v(-.48,0.,4.)+norm(X+Z)*3.66*side
        h.origin(root,-45.)
        h.box('medieval_brick',(0,.26,0),(.868,.54,.941),"837a61",.04)
        h.box('medieval_brick',(0,3.91,0),(.673,.23,.764),"c4b296",.047)
        h.box('medieval_brick',(0,4.25,0),(.73,.182,.87),"a19686",.041)
        for i in (-1,1):
            q=v(.24*i,4.59,-.31)
            h.spike("timber",q,q-Y*.88,.047,.023,"686742",5)
            for j in range(5):
                leaf_set(h,q+v(.075*i*cos(2.37*j),.09-.222*j,.04*j),.443-.042*j,.293,"78864e",4)
        h.origin()
    # Close the light leak at the top of the front rim, follow the actual
    # diagonal and put the worn cap above the retained arch clearance.
    h.origin((-.48,0.,4.),-45.)
    for i in range(11):
        x=(i-5.)*.607
        crown=4.856+.70*cos(x*pi/6.78)
        tilt=-.70*pi/6.78*sin(x*pi/6.78)
        p=v(x,crown,0.)
        d=v(.318,tilt*.318,0.)
        h.beam('medieval_brick',p-d,p+d,.842,.17,tone('a79878',h.rand(.86,1.12)),.028)
        if i%3==0 or i==10:
            leaf_set(h,p+Y*.073,.536,.458,'829152',5)
    h.origin()
    track(h)
    verge(h)
    h.bake("verge_stone")
