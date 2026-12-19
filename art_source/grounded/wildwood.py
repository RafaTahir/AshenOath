"""Wychwood. Paired leaning birches; bent growth, pollard scars, ribbons
above the two evidence sites. X=0 remains the open carriage lane."""
from watershed import *


def threshold():
    y=Yard(709)
    for side in (-1,1):
        bend=side==-1
        start=v(side*3.94,0,9.42 if bend else 9.95)
        def off(inward,rise,distance=0):
            return start+v(-side*inward,rise,distance)
        tone0='968167' if bend else 'b6a489'
        path=[off(0,-.18),off(.01,.33),off(.19,1.12,.07),off(.13,1.77,.04),off(.38,2.57,-.07),off(.49,3.38,-.35),off(.32,4.5,-.63),off(.73,5.52,-.81)]
        bole(y,path,[.427,.316,.26,.24,.19,.152,.08,.017],tone0,9)
        y.pad(off(0,.013),.76,.72)
        for i in range(7):
            a=i*tau/7
            r=v(cos(a),0,sin(a))
            sidebranch=norm(np.cross(r,Y))
            k=y.rand(.68,1.1)
            if bend and r[2]>.5:k*=.6
            root=[off(.03,.63)+r*.18,start+r*.27+Y*.26,start+r*.49+Y*.093+sidebranch*.10,start+r*(.81*k)+Y*.035+sidebranch*.13,start+r*k+sidebranch*.26-Y*.05]
            bole(y,root,[.079,.154,.123,.060,.012],tone0,5)
        fork=off(1.02,3.13 if bend else 3.22,.13)
        beam=[path[4],fork,off(1.86,3.33,.29),off(2.35,3.72,.4),off(3.45,3.86,.32),off(4.48,4.36,.48)]
        if not bend:
            beam=[path[4],fork,off(1.73,3.58,-.21),off(2.57,3.87,-.18),off(3.98,4.1,-.19),off(4.79,4.64,-.37)]
        bole(y,beam,[.18,.165,.123,.091,.055,.011],tone0,8)
        for n in (2,3,4):
            start2=beam[n]
            shoot=start2+v(side*.27,.41,y.rand(-.5,.34))
            top=shoot+v(side*.18,.4,.23)
            bole(y,[start2,shoot,top],[.049,.025,.007],tone0,4)
            # The fork tapers over the road. No limb below 3m at its crown.
            leaf_set(y,top,y.rand(.56,.92),1.1,tone('738540',y.rand(.9,1.25)),5)
        leaf_set(y,path[-1],2.33,2.7,'6c8b47',8)
        for n in range(4):
            base=path[4+(n%3)]
            r=v(-side*1.05,n*.21+.33,(-1.)**n)
            twig=base+r*.75
            end=twig+r*.64+Y*.43
            bole(y,[base,twig,end],[.072,.054,.013],tone0,5)
            leaf_set(y,end,1.53,y.rand(1.26,2.0),tone('6a773c',y.rand(.74,1.3)),6)
        # Shed strips of bark. The two different splits keep the entrance
        # from reading as a mirrored gate or a metal pipe.
        for n in range(7):
            t=y.rand(.53,2.54)
            half=y.rand(.015,.07)
            a=off(.22-.08*sin(t*2.)+y.rand(-.13,.13),t,.233)
            y.beam('timber',a-Y*.11,a+Y*.23+X*.038,half,.041,'ae9b7b',taper=.29)
        for t in (1.,2.4):
            a=beam[int(t)]
            b=a+v(side*.055,-.73,.057)
            for j in range(4):
                c=a+(b-a)*j/4
                end=a+(b-a)*(j+1)/4
                y.spike('reed',c,end,.01,.009,'524a19',4)
                k=(-1)**j
                y.face('reed',[c,c+v(k*.103,-.016,.024),c+v(k*.172,-.11,.02),end],Z,'7f963d',[.67,.84,1,.77])
    timber=Yard(22)
    timber.plan['timber']=y.plan.pop('timber')
    timber.bake('witch_hazel')
    y.bake('hazel_wreath')

def leaf(h,a,b,w,base,tip=None):
    d=norm(b-a)
    side=norm(np.cross(d,Z if abs(d[1])>.85 else Y))*w
    roll=norm(np.cross(side,d))
    k=(a+b)*.5+Y*w*.39
    h.face('reed',[a,k+side,b,k-side],roll,base,[.62,.83,1.,.92])


def bank_fern(h,point,size):
    for i in range(6):
        a=i*tau/6+h.rand(0,.28)
        out=v(cos(a),0,sin(a))
        side=norm(np.cross(Y,out))
        p=point+out*size*.64+Y*size*h.rand(.29,.93)
        stem=norm(p-point)
        h.face('reed',[point,p+side*.006,p+side*.017,point+side*.021],side,'b0bc5a')
        for j in range(1,4):
            k=point+(p-point)*j/4
            for s in [-1,1]:
                q=k+(p-point)*.43+side*size*(.34-.062*j)*s-Y*size*(.02+.02*j)
                leaf(h,k,q,size*.061,tone('778637',.64+.069*j+.04*i))


def floor():
    y=Yard(877)
    # Small buttress roots and windfall. Keep the twigs low, including in
    # combat lanes. Spread them from the *actual* relocated trunk origins.
    y.pad(v(0,.016,0),1.55,1.16,.42,.34)
    for i in range(6):
        a=i*tau/6+y.rand(-.34,.34)
        out=v(cos(a),0,sin(a))
        side=norm(np.cross(out,Y))
        k=y.rand(.59,1.4)
        bole(y,[Y*.44+out*.041,Y*.093+out*.39+side*.09, Y*.031+out*(k*.7)+side*.13,
                out*k-Y*.054],[.131,.11,.059,.015],'89755f',4)
    for i in range(14):
        a=y.rand(0,tau)
        off=y.rand(.37,1.25)*v(cos(a),0,sin(a))
        p=off+Y*y.rand(.022,.039)
        end=p+v(sin(2*a)*.17,.009,cos(2*a)*.17)
        leaf(y,p,end,y.rand(.031,.068),y.rng.choice(['90733b','594733','aa6f37','a98c51']))
    for i in range(2):
        bank_fern(y,v(cos(i*3.)*.51,0,sin(i*3.)*.73),y.rand(.38,.59))
    y.bake('roots_and_fern')


def litter():
    y=Yard(67)
    # Sedges, seed bracts and hard-packed pebbles along verges.
    y.pad(v(.07,.023,0),.47,.85,.21,.59)
    for j in range(51):
        x,z=y.rand(-.42,.43),y.rand(-.87,.78)
        p=v(x,.006,z)
        high=y.rand(.11,.32)*(.77+.23*cos(4*z))
        dx=y.rand(-.105,.116)
        offset=y.rand(-.07,.07)
        w=y.rand(.014,.024)
        y.face('reed',[p-X*w,p+v(dx*.3,high*.61,offset*.14),p+v(dx,high,offset),p+X*w],
               norm(v(sin(j),.51,cos(j))),y.rng.choice(['706331','909044','958450','717531','6a7233']),[.37,.88,1.,.41])
        if j%6==0:
            q=p+Y*high*1.4
            y.face('reed',[p,p+X*.008,q],Z,'a19b5c')
            leaf(y,q,q+v(.013,.092,.01),.013,'cac17a')
    for j in range(6):
        p=v(y.rand(-.69,-.3),.018,y.rand(-1.,1.))
        y.spike('cobblestone',p-Y*.022,p+Y*y.rand(.04,.076),y.rand(.062,.129),.047,'c7b9a5',5,jitter=.3)
    y.bake('cocksfoot')

def deadfall():
    """The same collision envelope and axis as the 3.4m trunk.
    Broken sapwood, torn bark, branch scar and an end split in low relief."""
    y=Yard(987)
    core=v(.028,.0,-.016)
    n=12
    sections=[(-1.70,.212),(-1.56,.216),(-.42,.195),(.67,.17),(1.51,.152),(1.685,.15)]
    rays=[v(cos(tau*j/n),.0,sin(tau*j/n)) for j in range(n)]
    lines=[y.rand(.93,1.03) for j in range(n)]
    rings=[]
    for i,(t,r) in enumerate(sections):
        base=core*cos(t*1.06)+Y*t
        ring=[base+ray*r*lines[j]+Y*(y.rand(-.14,.04) if i==5 else .0) for j,ray in enumerate(rays)]
        rings.append(ring)
        if i==0: continue
        for j,ray in enumerate(rays):
            a,b,c,e=rings[i-1][j-1],rings[i-1][j],ring[j],ring[j-1]
            k=norm(ray+rays[j-1])
            tint=['836e59','6a5645','745840','8e7666','7a5c4a','856d58'][j%6]
            y.face('timber',[a,b,c,e],k,tint,[.81,1.,1.,.81])
            if i==1 or j%2==i%2 or j==8:
                l=a*.68+b*.32
                h=c*.32+e*.68
                y.face('timber',[l+k*.003,l+(h-l)*.67+(b-a)*.15+k*.004,h+k*.003],k,'43332c')
    for i,side in [(0,-1),(-1,1)]:
        ring=rings[i]
        heart=np.mean(ring,axis=0)+v(.018,0,.019)
        for j in range(n):
            a,b=ring[j-1],ring[j]
            q=heart
            for h,tint in [(.32,'aa7c50'),(.67,'c19364'),(.74,'987044'),(.9,'dab380'),(1.,'523b2b')]:
                u,w=heart+(a-heart)*h,heart+(b-heart)*h
                if q is heart:
                    face=[q,u,w]
                else:
                    face=[q,z,w,u]
                y.face('timber',face,Y*side,tint if j!=2 else '57402b')
                q,z=u,w
    for y0,rot,length in [(-1.12,.8,.38),(.36,2.1,.26),(.89,4.5,.31)]:
        normal=v(cos(rot),0,sin(rot))
        start=Y*y0+normal*.095
        end=start+normal*(length-.10)+Y*.132
        y.spike('timber',start,end,.104,.053,'76563e',7)
        y.spike('timber',end,end+normal*.007,.046,.042,'ca9e6a',7)
    y.bake('fallen_alder')
