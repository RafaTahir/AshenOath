"""Hartlands. Stone, old growth and the pavement at the witness circle.
No actor, fence, saved memorial or quest consequence is part of these meshes."""
from wildwood import *
from citadel import voussoirs, stone, base

chalk='c5bfa7'
lichen='809353'
horn='a29676'


def roots(h,origin,length,count=6):
    for i in range(count):
        a=tau*i/count
        u=v(cos(a),0,sin(a))
        t=norm(np.cross(u,Y))
        tip=h.rand(.74,1.27)*length
        curve=[origin+Y*.563+u*.21,origin+Y*.18+u*.51,
               origin+u*.969+Y*.057+t*h.rand(-.33,.33),
               origin+u*tip*.78-Y*.019+t*h.rand(-.28,.428),origin+u*tip-Y*.116]
        bole(h,curve,[.216,.228,.137,.069,.023],tone("9f8965",h.rand(.77,1.08)),6)
        bole(h,[curve[2],curve[2]+u*.26+t*.383,curve[3]+t*1.017-Y*.045],[.089,.062,.011],"998964",4)
        if i%2:bank_fern(h,origin+u*.81+t*.396,.67)


def oak():
    h=Yard(987)
    h.pad(Y*.028,1.93,1.964)
    trunk=[v(0,-.044,0),v(.045,.611,.037),v(-.281,1.798,.042),
           v(-.079,2.634,.248),v(-.472,3.86,.11),v(-.51,4.726,-.231),v(.02,6.251,.08)]
    bole(h,trunk,[.817,.624,.511,.542,.406,.233,.05],"ad9573",11)
    roots(h,v(0,.011,0),2.975,7)
    # Light comes through a fork. One weather-broken lateral points down.
    for i in range(11):
        a=i*2.39996
        u=v(cos(a),0,sin(a))
        t=v(-sin(a),0,cos(a))
        joint=trunk[min(i//3+2,5)]
        pos=joint+u*(.85-i*.032)+Y*(.182+.042*i)
        elbow=pos+u*h.rand(.271,1.2)+Y*h.rand(.652,1.2)+t*h.rand(-.413,.13)
        last=elbow+u*(.879-i*.031)+Y*(1.21 if i>2 else .51)+t*.31
        tint=tone("ae9774",h.rand(.83,1.06))
        if i==1:
            end=elbow+u*.648-Y*.922
            bole(h,[joint,pos,elbow,end],[.233,.185,.171,.084],tint,6)
            bole(h,[end,end+u*.135-Y*.33],[.062,.027],"c6a36e",4)
            continue
        crown=last+Y*h.rand(.38,1.197)+u*.689
        bole(h,[joint,pos,elbow,last,crown],[.278-i*.009,.211-i*.01,.114,.069,.035],tint,7)
        for direction in [-1,1]:
            q=elbow+u*.33+t*direction*.985+Y*h.rand(.22,.91)
            twig=q+u*h.rand(.68,1.071)+Y*.391+t*direction*.5
            bole(h,[elbow,q,twig],[.082,.054,.014],tint,5)
            leaf_set(h,twig-Y*.25,h.rand(1.318,1.887),1.215,
                     tone("7e8d43",h.rand(.73,1.14)),5)
        leaf_set(h,crown-Y*.382,1.857,1.446,tone("92a957",h.rand(.85,1.12)))
    for i in range(6):
        stem=trunk[1]+v(cos(i*1.175),.35,sin(i*1.175))*.537
        leaf_set(h,stem,.42,.46,lichen,4)
    h.bake('witness_oak')


def creeper(h,p,span,drop):
    q=np.array(p)
    for i in range(7):
        flow=v(h.rand(-.18,.18),-drop/7,h.rand(-.06,.052))
        end=q+flow
        h.beam("patina",q,end,.021,.039,"5b5f32")
        for s in (-1.,1.):
            tip=end+v(h.rand(.061,.16)*span*s,h.rand(-.19,.031),h.rand(-.01,.128))
            leaf(h,q+flow*.67,tip,h.rand(.043,.097)*span,tone("839747",h.rand(.58,1.19)))
        q=end


def ruin():
    h=Yard(106)
    # Three offset courses and a broken coping. Only the two actual
    # flanking plinths carry a wall. The central path passes under a vault.
    for layer in range(6):
        a=-2.461
        end=2.469
        if layer>=4:
            end-=.552+(layer-4)*.923
            a+=h.rand(.202,.617)
        if layer==5:end-=.732
        while a<end-.032:
            b=min(a+h.rand(.683,1.318),end)
            if end-b<.341:b=end
            c=(a+b)*.5
            deep=h.rand(.651,.782)
            tone1=tone(chalk,h.rand(.64,1.03))
            h.box(stone,(c,.226+.417*layer,h.rand(-.019,.012)),(b-a-.012,.414,deep),tone1,.031)
            if layer in (3,4,5) and h.rand(0,1)<.76:
                h.box('forest_ground',(c,.437+.417*layer,.019),(b-a-.024,h.rand(.063,.132),deep+.065),
                      tone(lichen,h.rand(.78,1.11)),.052)
                leaf_set(h,v(c,.487+.417*layer,.138),.591,.496,'789741',4)
                creeper(h,v(c,.422+.417*layer,.429),1.,h.rand(.62,1.337))
            a=b
    for s in (-1.,1.):
        for x in [-2.14,-1.21,1.88]:
            bank_fern(h,v(x,.018,.432*s),h.rand(.312,.83))
            h.spike(base,(x-.22,-.13,s*.57),(x-.21,.12,s*.62),.327,.189,horn,6,jitter=.215)
    h.bake("choir_wall")


def crossing():
    h=Yard(327)
    voussoirs(h,(0,3.369,0),2.622,1.717,.566,.964,17,"b1a78b")
    for s in [-1,1]:
        p=X*s*2.928
        h.pad(p+Y*.018,1.423,1.426)
        h.box(base,p+Y*.182,(1.227,.432,1.248),'867962',.078)
        h.box(stone,p+Y*.451,(1.131,.164,1.139),chalk,.046)
        for k in range(7):
            h.box(stone,p+Y*(.702+k*.372),(h.rand(.759,.857),.375,.973),
                  tone('bcb69e',h.rand(.71,1.08)),.033)
        for z in [-.423,.423]:
            h.spike(base,p+v(-s*.265,.539,z),p+v(-s*.265,3.187,z),.154,.138,horn,8)
        for i in range(3):
            w=.912+.146*i
            h.box(stone,p+Y*(3.15+i*.154),(w,.16,w),chalk,.028)
        h.box('forest_ground',p+Y*3.593,(1.227,.165,1.079),lichen,.052)
        creeper(h,p+v(0,3.641,.611),1.,2.333 if s>0 else 1.681)
        if s<0:
            h.box(stone,p+Y*3.799-X*.173,(.632,.441,.883),horn,.052)
            leaf_set(h,p+v(-.37,3.97,0),1.18,.42,'799342')
        bank_fern(h,p+Z*.541,.61)
    for j in [1,4,5,9,10,12]:
        a=(j+.43)*pi/15
        p=v(cos(a)*3.161,3.369+sin(a)*2.235,.128)
        leaf_set(h,p,.902,.653,tone(lichen,h.rand(.68,1.21)),4)
        if j%2==1:creeper(h,p+Z*.337,1.2,.925)
    h.bake("choir_crossing")


def pier():
    h=Yard(736)
    for i in range(5):
        h.spike(stone,v(0,i*.561,0),v(.01,(i+1)*.561-.012,.03),
                .436-i*.013,.43-i*.013,tone('b6b29e',h.rand(.64,1.04)),8,jitter=.08)
    h.box(base,Y*.17,(1.194,.387,1.17),horn,.051)
    h.box(stone,Y*.4,(1.062,.153,1.055),chalk,.033)
    h.spike(base,Y*2.596,Y*2.796,.463,.513,horn,8)
    h.box(stone,Y*2.892,(.882,.205,.898),chalk,.029)
    h.box("forest_ground",Y*3.02,(.793,.099,.856),lichen,.033)
    leaf_set(h,Y*3.064,.834,.624,'839154')
    creeper(h,v(.17,3.084,.417),1.3,1.763)
    bank_fern(h,v(.39,0,.353),.882)
    h.pad(Y*.02,1.215,.983)
    h.bake("choir_pier")

def witness():
    h=Yard(913)
    # Twelve growths on the ancestral plinth. Root scars turn from copper
    # to chalk as they leave the circle and fork into the turf. Keep the
    # central oval level for legs, antler shadows and the spoken encounter.
    for i in range(12):
        h.origin((0,0,-9),i*30+2.86)
        start=Y*.038+X*.752
        bend=X*1.483+Z*.15+Y*.052
        broken=X*1.786+Z*.138+Y*.047
        tip=X*h.rand(3.313,4.015)+Z*h.rand(.076,.514)-Y*.045
        bole(h,[start,bend,broken,X*2.54-Z*.235+Y*.046,tip],
             [.019,.046,.064,.079,.012],tone('bfaa7f',h.rand(.79,1.03)),5)
        bole(h,[broken,broken+Z*.255+X*.327,tip-X*.264+Z*.672],
             [.056,.043,.011],'ab9367',4)
        if i%3:
            h.beam('metal',X*1.928+Y*.092-Z*.008,X*2.275+Y*.092-Z*.176,.029,.018,'ac9761')
        for j in range(3):
            a=j*tau/36
            n=v(cos(a),0,sin(a))
            t=v(-sin(a),0,cos(a))
            p=Y*.048+n*h.rand(2.226,2.369)
            h.beam(base,p-t*.187,p+t*.192,h.rand(.191,.336),h.rand(.074,.1),
                   tone("b1b29f",h.rand(.72,1.07)),.022)
        if i in (3,9):continue
        meadow(h,v(3.669,.037,-.721),.427)
    h.bake("memory_roots")


def meadow(h,point,width):
    for j in range(9):
        d=point+v(h.rand(-1.,1.),0,h.rand(-1.,1.))*width
        tip=d+v(.012,h.rand(.145,.394),.03)*max(width,.63)
        leaf(h,d,tip+X*.056,.037,'7d9c57')
        leaf(h,d,tip-X*.127-Y*.035,.038,'617939')
        if j%2==0:
            h.spike("reed",d,tip,.006,.008,"7c8845",3)
            h.spike("reed",tip,tip+v(.003,.033,.005),.012,.048,
                    "eee3cb" if j%4 else "bf9a49",5)


def paving():
    # Fractured tesserae from the demolished nave. The arc stops short of
    # its lost southern gates. Never lift a horizontal tile into a collider.
    h=Yard(3197)
    for j in range(38):
        a=j*tau/38
        n=v(cos(a),0,sin(a))
        t=v(-sin(a),0,cos(a))
        p=Y*.034+n*h.rand(5.275,5.604)
        if j in (9,10,14,18,19,28):continue
        h.beam(stone,p-t*.412,p+t*.429,h.rand(.361,.832),.105,
               tone("b2ac93",h.rand(.72,1.05)),.033)
        if j%3==1:meadow(h,p+n*.59,.409)
        if j%2:continue
        for k in range(2):
            mid=p-n*(.52+k*.211)
            h.beam('metal',mid-t*.412,mid+t*.393,.054,.022,'827850',.006)
    # A thin branch welds the fragments together. Layers keep the original
    # black-glass destination and all the ruins' inscription sites visible.
    for k in range(7):
        h.origin((0,0,0),41.5*k)
        a=v(2.41,.058,0)
        b=v(1.196,.056,.267)
        h.beam("cobblestone",a,b,.297,.071,tone("aaa18d",h.rand(.63,1.12)),.025)
        h.beam("metal",a+Y*.048,b+Y*.046,.054,.011,"977748")
    h.bake("choir_tesserae")
