"""Fitted tallow basket on oak and a separate animated low resin flame."""
from stonework import Yard, pi, tau, sin, cos, v, Y, X, Z


def brazier():
    post = Yard(84)
    post.spike("timber",-.026*Y,1.49*Y,.101,.063,"aa8061",n=8,ao=(.65,.87),jitter=.047)
    for y,h,w in ((.039,.19,.115),(.22,.044,.106),(1.15,.062,.086),(1.39,.073,.083)):
        post.spike("metal", y*Y,(y+h)*Y,w,w*.947,"584333",n=8)
    post.spike("metal",1.46*Y,1.51*Y,.083,.127,"5c4735",n=8)
    post.spike("metal",1.51*Y,1.54*Y,.138,.145,"866847",n=8)
    post.spike("metal",1.55*Y,1.642*Y,.074,.108,"2b2621",n=8)
    for k in range(8):
        a=k*pi/4.
        r=X*cos(a)+Z*sin(a)
        next_r=X*cos(a+pi/4)+Z*sin(a+pi/4)
        post.beam("metal",1.52*Y+.123*r,1.748*Y+.164*r,.025,.024,"9b7951",.004,up=r)
        post.beam("metal",1.679*Y+.158*r,1.679*Y+.158*next_r,.019,.026,"6f5542")
        post.spike("metal",1.745*Y+.164*r,1.788*Y+.17*r,.026,.006,"907551",n=4)
    post.pad(Y*.044,.28,.28,.54)
    post.bake("rush_holder")
    fire=Yard(47)
    # The moving mesh is local to the fuel bed. Small tails share a draw.
    for j in range(5):
        a=j*1.2566
        foot=.047*(X*cos(a)+Z*sin(a))
        peak=foot*.89+Y*(.196+.049*sin(a*3.))+.04*X
        fire.spike("fire",foot-.035*Y,peak,.051,.0018,"ff8b43",6,(1.,.86))
    fire.spike("fire",-.036*Y,.095*Y,.085,.074,"ffe7b4",8)
    fire.spike("fire",.078*Y,.305*Y+.047*X,.076,.002,"ffdd85",8)
    fire.bake("rush_flame")
