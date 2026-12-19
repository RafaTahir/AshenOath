"""Restore the separate pieces of Kael's carried Ranger bow, and fit
a double keeper to the existing quiver. All measurements in metres. The
hardware uses the original animation pivot and the real spine sockets.
"""
from stonework import *

work = Path(os.environ['AO_STUDIO'])


def parts(v, faces):
    # FBX split UVs and normals at the seams. Rejoin for naming only.
    leaders = list(range(len(v)))

    def top(k):
        while k != leaders[k]:
            k = leaders[k]
        return k
    for a, b, c in faces:
        leaders[top(a)] = top(c)
        leaders[top(b)] = top(c)
    loc = {}
    for j, k in enumerate(np.round(v * 1e5).astype(int)):
        pt = tuple(k)
        if pt in loc:
            leaders[top(j)] = top(loc[pt])
        loc[pt] = j
    groups = {}
    for i in range(len(v)):
        groups.setdefault(top(i), []).append(i)
    return list(groups.values())


def bow():
    xy = np.frombuffer((work/'out/limb.bin').read_bytes(),'<f4').reshape(-1,3)
    f = np.frombuffer((work/'out/limb.faces').read_bytes(),'<i4').reshape(-1,3)
    groups = parts(xy,f)
    assert [len(a) for a in groups] == [60,176,176,109,138,109,56,95,95,32,32,36,36]
    hues = np.empty_like(xy)
    uv = np.empty((len(xy),2))
    for i,g in enumerate(groups):
        x,y,z = xy[g].T
        h = np.abs(y)
        if i == 0: # The centre serving is replaced by the moving nock on draw.
            col = pigment('bda674')
            factor = .82 + .15*np.sin(7*h)
            lane = 0
        elif i in (1,2):
            # Dark heartwood toward the riser and amber sapwood at the tips.
            col = pigment('704629')
            factor = .67 + .31*(h-.13)/.39 + .14*np.sin(36*z+9*h) + .1*np.cos(120*x)
            lane = 0
        elif i in (3,5):
            col = pigment('55402f')
            factor = .74 + .32*np.sin(32*z+3*x) + .18*np.cos(21*y)
            lane = 2
        elif i == 4: # inset boss
            col = pigment('ac8d56')
            factor = .76 + .22*np.cos(39*y) + .06*np.cos(53*x)
            lane = 2
        elif i == 6:
            col = pigment('663e2b')
            factor = .85+.16*np.cos(x*128)
            lane = 1
        elif i in (7,8):
            col = pigment('ae9069')
            factor = .43+.43*np.clip((z-.035)/.12,0,1) + .11*np.cos(h*69)
            lane = 0
        else:
            col = pigment('b6965f') if i in (9,10) else pigment('947340')
            factor = .88+.11*np.sin(15*z-6*y)
            lane = 2
        hues[g] = col * factor[:,None]
        # One small repeating strip per substance. Metal and leather keep
        # different specular responses in one surface as the limbs bend.
        uv[g,0] = y*6.3 + z*2.1 + x*.7
        uv[g,1] = (lane+.5+.39*np.sin(z*17+x*24+y*1.25))/3
    with (work/'out/limb.dye').open('wb') as file:
        file.write(np.clip(hues,0,255).round().astype('u1').tobytes())
        file.write(uv.astype('<f4').tobytes())
    y,x=np.mgrid[0:96,0:128]
    u,v=x/128,y/32
    grain=np.random.default_rng(257).standard_normal(u.shape)
    curl=np.sin(tau*(u+.32*v))
    patina=np.sin(tau*3*u+v*7.)
    veneer=.905+.046*np.sin(42*v+curl)+.036*grain+.038*np.sin(123*v+3*patina)
    wrap=(12*u+.41*(v-1))%1
    hide=.92-.40*np.exp(-((wrap-.19)/.093)**2)+.069*np.sin(6.28*wrap)+.044*grain
    raw=np.where(y<32,veneer,np.where(y<64,hide,.89+grain*.047+patina*.054))
    # Albedo and the red/green metallic and roughness channels.
    ox=np.where(y<64,0,.61+.05*grain)
    dull=np.where(y<32,.66,np.where(y<64,.85,.49))+.038*grain
    for name,a in [('tint',raw),('alloy',np.stack([ox,dull,np.zeros_like(ox)],axis=2))]:
        (work/'out'/('bow_'+name+'.tex')).write_bytes(np.round(np.clip(a,0.,1.)*255).astype('u1').tobytes())


def turn(axis,angle):
    c,s=cos(angle),sin(angle)
    m=np.array([[1.,0,0],[0,c,-s],[0,s,c]])
    return np.roll(m,(axis,axis),(0,1))


def harness():
    y=Yard(257)
    ring=turn(0,6.5*pi/180)@turn(2,13.*pi/180)
    origin=v(-.240,-.056,-.267)
    def tube(h,t,r):
        # Match the radial compression of the field quiver without
        # changing the mouth height, nock height or arrow length.
        return origin+ring@v(.75*(.004+1.09*r*cos(t)),h,.75*(.001+r*sin(t)))
    # Two welted bands along the real taper of the arrow case.
    for height,radius in [(.075,.073),(-.148,.061)]:
        for h,width,color,r in [(height,.034,'72452c',radius),
                                 (height-.014,.003,'ba8657',radius+.0015),
                                 (height+.014,.003,'b68854',radius+.0015)]:
            for j in range(18):
                a=tau*(j-.5)/18
                b=tau*(j+.5)/18
                w=width*.5
                y.face('hide',[tube(h-w,a,r),tube(h+w,a,r),tube(h+w,b,r),tube(h-w,b,r)],
                       ring@v(cos(a),0,sin(a)),color,[.8,.98,.98,.8])
        edge=tube(height,-1.144,radius)
        normal=ring@v(.41,0,-.91)
        y.spike('brass',edge-normal*.002,edge+.006*normal,.009,.006,'cca472',9)
    # The hidden length bears on the mantle, with the visible part of
    # the keeper running to the quiver and back round the two leather flats.
    def thong(points,w=.033):
        for a,b in zip(points,points[1:]):
            y.beam('hide',a,b,.009,w,'69442e',.002)
    thong([tube(.075,pi*.50,.073),(-.204,.046,-.195),(-.105,.079,-.168),(.098,.136,-.143)])
    thong([tube(-.148,pi*.50,.061),(-.112,-.173,-.22),(.123,-.15,-.177)],.028)
    thong([tube(.063,-1.01,.073),(-.179,.015,-.296),(-.117,.018,-.285),(.022,.052,-.284),(.112,.063,-.248),(.131,.073,-.17)])
    # Independent loop for the handgrip. Leave the opening visible on draw.
    inset=v(.088,.072,-.375)
    bend=turn(0,.263)@turn(2,-.405)@turn(1,1.503)
    def loop(a,h):
        return inset+bend@v(.028*cos(a),h,.003+.031*sin(a))
    for i in range(12):
        a,b=tau*i/12,tau*(i+1)/12
        y.face('hide',[loop(a,-.019),loop(b,-.019),loop(b,.012),loop(a,.012)],
               bend@v(cos(a),0,sin(a)),'9b623a',[.72,.72,1.,1.])
    start=loop(pi,0)
    thong([start,(.076,.073,-.288),(.043,.067,-.276)],.026)
    y.spike('brass',loop(0,-.004)+Z*.001,loop(0,-.004)-Z*.004,.008,.007,'c99561',8)
    y.bake('keepers')


def oath():
    # The stock ring spans 907..995 mm on the right of the belt. Fold
    # Kael's broken oath through its bottom, leaving a short selvedge on
    # the outside of the hip clear of both strides and the free satchel.
    y=Yard(259)
    def pleat(line,widths,shade,leaves=False):
        cols=[-1.,-.86,-.54,-.13,.45,.82,1.]
        old=None
        for i,pt in enumerate(line):
            points=[]
            for j,f in enumerate(cols):
                w=widths[i]
                hem=leaves and i==len(line)-1
                end=([.0,-.004,.001,.007,-.002,.001,.006][j] if hem else 0.)
                points.append(v(*pt)+v(f*w*.81,end,f*w*.43+.00183*cos(f*4.27+i*.54)))
            if old is not None:
                for j in range(len(cols)-1):
                    dye='bc9454' if j in (0,5) else shade
                    y.face('linen',[old[j],old[j+1],points[j+1],points[j]],Z,dye,.79+.14*cos(i*2+j*.67))
            old=points
    pleat([(-.169,.907,.091),(-.170,.919,.095),(-.171,.921,.103),(-.174,.916,.115),
           (-.176,.904,.117),(-.181,.891,.123),(-.186,.877,.132),(-.186,.856,.139),
           (-.184,.839,.149),(-.192,.818,.156)],
          [.013,.013,.012,.012,.012,.010,.016,.017,.014,.016],'f4edce',True)
    pleat([(-.169,.907,.091),(-.166,.896,.109),(-.167,.886,.126),(-.162,.870,.151),
           (-.149,.856,.155),(-.150,.838,.166)],[.012,.013,.013,.011,.009,.011],'e5dabf',True)
    y.beam('linen',(-.193,.896,.110),(-.154,.894,.132),.015,.012,'d7bd8c',.003)
    y.bake('oath_knot')


if __name__=='__main__':
    bow()
    harness()
    oath()
