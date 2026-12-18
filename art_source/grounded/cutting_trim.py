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
    h.bake("verge_stone")
