"""Marsh cuttings and Senn's dry checkpoint, fitted around authored openings.
The mooring stone and the testimony yard remain their own interaction sites."""
from wildwood import *


def pools():
    h=Yard(683)
    # Stitched irregular banks on the three already authored water planes.
    # Use material and vertex shades to show tide lines without raising terrain.
    for x,z,w,d in [(-8,-6,4,3.5),(8,2,4.5,4),(-9,9,3.5,2.5)]:
        h.origin((x,0,z))
        n=42
        ring=[]
        for i in range(n):
            t=tau*i/n
            p=v(w*cos(t),0,d*sin(t))
            ring.append(p*(1.+.068*sin(3*t)+.047*cos(7*t)))
        for i in range(n):
            p,q=ring[i-1],ring[i]
            a=p*.87+Y*.037
            b=q*.87+Y*.037
            c=q*1.06+Y*.063
            g=p*1.06+Y*.063
            h.face('wet_mud',[a,b,c,g],Y,'92a790',[.48,.54,.91,.91], np.array([a,b,c,g])[:,::2])
            c2=q*1.24+Y*.008
            g2=p*1.24+Y*.008
            h.face('forest_ground',[g,c,c2,g2],Y,'aaa783',[.65,.61,.96,.93],np.array([g,c,c2,g2])[:,::2])
            if i%3==0:
                h.spike('medieval_brick',g-Y*.21,g+Y*h.rand(.03,.13),h.rand(.17,.34),h.rand(.05,.19),'9c9b85',6,jitter=.33)
            if i%2==0:continue
            # A splay at the waterline. The taller heads are instanced
            # separately so the five moving reed beds keep their own pivots.
            for j in range(4):
                p=ring[i]*h.rand(.84,1.08)
                side=norm(v(-p[2],0,p[0]))
                t=p+side*h.rand(-.28,.28)+Y*h.rand(.27,.56)
                h.face('reed',[p-side*.028,t,p+side*.03],norm(p),'889054',[.35,1,.35])
        for j in range(5):
            a=h.rand(0,tau)
            p=v(w*cos(a),.055,d*sin(a))*.65
            p[1]=.055
            for k in range(3):
                leaf(h,p,p+v(h.rand(-.35,.31),.027,h.rand(-.26,.28)),.085,'687342')
    h.bake('silt_margin')


def rushes():
    h=Yard(1888)
    for j in range(26):
        p=v(h.rand(-.43,.44),.012,h.rand(-.27,.34))
        t=p+v(h.rand(-.14,.17),h.rand(.38,1.24),h.rand(-.16,.18))
        h.face('reed',[p-X*.017,t-X*.006,t+X*.006,p+X*.018],Z,'989141',[.4,1,1,.4])
        k=t-p
        leaf(h,p,p+k*.83+v(.24,.017,.1),.033,'82883c')
        leaf(h,p,p+k*.62-v(.29,.054,.11),.038,'65733c')
        if j%4==0:
            h.spike('reed',t-k*.14,t,.032,.022,'683c24',5)
            h.spike('reed',t,t+k*.077,.013,.006,'b29453',4)
    h.bake('bullrush')


def planks():
    h=Yard(277)
    # Same boards. A flush welt, a line of trenails and end-grain repairs.
    # Every side remains open towards the keeper, archive and signal sites.
    for sign in [-1,1]:
        for k in range(48):
            z=-13.8+k*.58
            point=v(sin(z*.4)*.05+sign*1.49,.066,z)
            h.spike('metal',point-Y*.024,point+Y*.014,.039,.032,'927956',5)
            h.box('timber',point+X*.161*sign,[.181,.061,h.rand(.48,.57)],tone('ad8e75',h.rand(.75,1.13)))
        for k in range(12):
            z=-12.75+2.32*k
            x=sign*1.79
            a=v(x,.043,z)
            h.beam('timber',a-Z*1.133,a+Z*1.133,.116,.114,'7f6d54',.013)
            h.spike('timber',a-Z*.84-Y*.083,a-Z*.84+Y*.091,.124,.104,'b3a385',7)
            h.spike('metal',a-Z*.84+Y*.023,a-Z*.84+Y*.067,.135,.13,'645744',7)
        for z in [-9.71,-3.38,2.42,10.52]:
            h.box('timber',(sign*.84,.082,z),(1.36,.036,.31),'907055',.01)
            for x in [.25,1.4]:
                p=v(sign*x,.083,z)
                h.spike('metal',p,p+Y*.025,.026,.021,'746459',6)
    h.bake('causeway_fixes')


def checkpoint():
    h=Yard(141)
    grain='c29e79';beam='926f58';slate='98a098';brick='afa69a'
    for s in [-1,1]:
        h.origin((7.5*s,0,-6))
        for k in [-1,1]:
            for j in [-1,1]:
                a=v(1.02*k,.012,1.03*j)
                h.box('medieval_brick',a+Y*.38,(.39,.75,.4),slate,.044)
                h.beam('timber',a+Y*.7,a+Y*2.82,.19,.22,grain,.025)
                h.beam('timber',a+Y*2,a+Y*2.64-X*k*.65,.119,.14,beam,.01)
                h.beam('metal',a+Y*1.21,a+Y*1.33,.211,.235,'655d55',.012)
            for z in [-1.22,1.22]:
                h.beam('timber',(1.32*k,2.73,z),(0.,3.56,z),.15,.136,beam,.018)
        for i in range(6):
            h.box('medieval_brick',(-.98+.397*i,.79,1.135),(.389,.164,.265),tone(brick,h.rand(.83,1.08)),.015)
        h.pad((0,.013,0),1.82,1.73,.43)
    h.origin()
    for s in [-1,1]:
        h.beam('timber',(5.89*s,2.31,-5.94),(4.62*s,3.13,-5.94),.175,.19,grain,.022)
        for i in range(3):
            p=v(s*(5.87-i*2.55),3.12,-6.)
            h.box('metal',p,(.16,.385,.41),'696054',.018)
            h.spike('metal',p+Z*.19,p+Z*.23,.055,.041,'bea668',7)
        h.beam('timber',(s*.01,3.34,-6),(s*6.82,3.34,-6),.58,.084,grain,.014)
    # Checkpoint slate roof and masonry support, within the retained shell.
    h.origin((12,0,-8))
    for s in [-1,1]:
        for i in [-1,1]:
            a=v(s*2.89,0,i*2.42)
            h.box('medieval_brick',a+Y*.44,(.42,.86,.38),slate,.061)
            h.beam('timber',a+Y*.86,a+Y*2.37,.26,.26,beam,.03)
            h.beam('timber',a+Y*1.28,a+Y*2.21-X*s*.88,.17,.19,grain,.02)
        for j in range(7):
            t=j/7.
            a=v(0,2.23+t*1.43,s*(2.76-2.75*t))
            h.beam('roof_tiles',a-X*3.38,a+X*3.38,.51,.088,tone('90918a',h.rand(.7,1.07)),.018,twist=.47*s)
        h.beam('timber',(-3.46,2.25,2.74*s),(3.46,2.25,2.74*s),.184,.228,grain,.019)
    h.beam('medieval_brick',(-3.45,3.64,0),(3.45,3.64,0),.38,.22,slate,.049)
    h.box('medieval_brick',(2.1,3.16,-1.32),(.68,1.78,.64),'ab9588',.033)
    h.box('medieval_brick',(2.1,4.07,-1.32),(.81,.164,.76),'80746b',.026)
    h.bake('marchers_lodge')
