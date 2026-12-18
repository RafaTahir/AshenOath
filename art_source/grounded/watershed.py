"""The valley seen from the sixteen physical links. One shared skirt, three
tree/scrub meshes, no baked sky or embedded images. Godot metres and +Y up.
Derive the road exclusions (including the doglegs) from the game atlas.
"""
from stonework import *


def slope():
    h = Yard(356)
    # Drape an unbroken apron under the road foundations first. The deepest
    # connector ends 8m out. Even the narrowest cell admits another 3m.
    layers = [(-1.7,-.29),(.1,-.14),(2,-.083),(6,-.12),(11.2,-.17),
              (13.,.26),(16,1.1),(19,2.1),(24,3.45),(29,3.7),
              (34,4.8),(41,7.),(49,6.8),(56,9.2),(68,10.6),(78,8.8),(97,14.4)]
    count=112
    points=[]
    for i,(w,y) in enumerate(layers):
        line=[]
        for k in range(count):
            t=k*tau/count
            # Sample each side with the same number of points. Keep the seams
            # exactly coincident under the near verge and at all corners.
            a=k/(count/4)
            p=2*(a%1)-1
            u,z=[(p,-1),(1,p),(-p,1),(-1,-p)][int(a)]
            far=min(1.,max(0.,(w-12)/30.))
            inc=h.rand(-1,1) if w>11.9 else 0
            drop=(1.-far*.44*(u*z)**2)
            pt=v(u*(22+w+inc*.49),0,z*(18+w+inc*.49))*drop
            crest=(.42*sin(4*t+sin(t*3)+w*.073) + .21*sin(t*9.3+cos(4*t))+
                   .18*sin(13*t+w*.206)+.13*cos(23*t+w*.116)+.08*h.rand(-1,1))
            pt[1]=y*(1.+crest)+inc*min(y*.30,.73) if y>0 else y
            line.append(pt)
        points.append(np.array(line))
    g=np.array(points)
    for step in range(3):
        g[9:,:,1]=(np.roll(g[9:,:,1],-1,axis=1)+np.roll(g[9:,:,1],1,axis=1)+g[9:,:,1]*2)*.25
    normals=np.cross(np.gradient(g,axis=0),np.roll(g,-1,axis=1)-np.roll(g,1,axis=1))
    normals=normals/np.linalg.norm(normals,axis=-1)[:,:,None]
    normals*=np.sign(normals[:,:,1:2])
    for i in range(1,len(layers)):
        for j in range(count):
            pair=(i-1,i-1,i,i),(j-1,j,j,j-1)
            q=g[pair];n=normals[pair]
            sage=np.clip(.7+.16*np.sin(q[:,0]*.27)+.09*np.cos(q[:,2]*.27)+.15*n[:,1],.53,1.1)
            hue='9aaf7c' if i<8 else '83996c' if i<11 else '757e6e' if i<14 else '707880'
            h.face('forest_ground',q,n.mean(axis=0),hue,sage,q[:,::2],n)
    h.bake('march_hills')


def bole(h, path, width, dye, sides=6):
    """A continuous taper with a fluted base, bent axis and a common UV seam."""
    phase=h.rand(0,tau)
    start=norm(path[1]-path[0])
    right=norm(np.cross(start,X if abs(start[0])<.88 else Y))
    pts=[];norms=[];length=0
    for i,(p,r) in enumerate(zip(path,width)):
        axis=norm(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
        top=norm(np.cross(axis,right))
        right=norm(np.cross(top,axis))
        ring=[];radials=[]
        for j in range(sides):
            a=phase+j*tau/sides
            normal=cos(a)*right+sin(a)*top
            radials.append(normal)
            ring.append(p+r*(1.+.079*sin(3*a+i*.6))*normal)
        pts.append(np.array(ring));norms.append(np.array(radials))
        if not i:continue
        end=length+np.linalg.norm(path[i]-path[i-1])
        for j in range(sides):
            q=np.array([pts[i-1][j-1],ring[j-1],ring[j],pts[i-1][j]])
            normals=np.array([norms[i-1][j-1],radials[j-1],radials[j],norms[i-1][j]])
            u=j*width[0]*tau/sides
            v0=u+width[0]*tau/sides
            h.face('timber',q,normals.mean(axis=0),dye,[.69 if i==1 else .94,1,1,.69 if i==1 else .94],
                   [(u,length),(u,end),(v0,end),(v0,length)],normals)
        length=end
    h.face('timber',ring,axis,dye)


def leaf_set(h,p,w,spread,color,segments=6):
    """Fold the retained leaf cluster around a spray instead of a flat cross."""
    for i in range(segments):
        a=tau*i/segments+h.rand(-.13,.13)
        radial=v(cos(a),0,sin(a))
        side=norm(np.cross(radial,Y))
        a0=p+radial*w*.06+Y*spread*h.rand(.0,.3)
        a1=p+radial*w*.46+Y*spread*h.rand(.47,.67)
        a2=p+radial*w*h.rand(.89,1.06)+Y*spread*h.rand(.06,.39)
        roll=h.rand(-.43,.43)
        edge=norm(side+Y*roll)*h.rand(.57,.79)*w
        up=norm(Y+radial*.4-side*roll)
        out=norm(Y*.35+radial-side*roll)
        h.face('spray',[a0-edge*.74,a1-edge,a1+edge,a0+edge*.74],up,color,[.73,1,1,.73],
               [(0,1),(0,.48),(1,.48),(1,1)],[up,up,up,up])
        h.face('spray',[a1-edge,a2-edge*.89,a2+edge*.89,a1+edge],out,color,[1,.86,.86,1],
               [(0,.48),(0,0),(1,0),(1,.48)],[up,out,out,up])


def ash():
    h=Yard(556)
    trunk=[v(0,-.34,0),v(.035,.3,0),v(-.12,2.4,.16),v(.19,3.9,.12),v(.34,5.34,-.2),v(.5,6.85,.15)]
    bole(h,trunk,[.49,.36,.217,.167,.091,.023],'b9ac95',8)
    for i in range(9):
        a=i*2.34
        r=v(cos(a),0,sin(a))
        side=norm(np.cross(r,Y))
        base=trunk[2+i//3]
        reach=1.63-i*.058
        joint=base+r*.75+Y*(.24+i%3*.32)
        tip=joint+r*reach*.68+Y*h.rand(.4,1.37)+side*.42
        bole(h,[base,joint,tip],[.123-i*.005,.082-i*.004,.023],'ae9d86',5)
        tine=joint+r*.75+Y*.69-side*.63
        bole(h,[joint,tine],[.051,.015],'aa9b82',4)
        leaf_set(h,tip,1.93-.042*i,1.98,tone('789248',h.rand(.73,1.06)))
        leaf_set(h,tine,1.5,1.72,tone('64783e',h.rand(.77,1.13)),4)
    leaf_set(h,trunk[-1],1.75,2.29,'869f59')
    h.bake('ravine_ash')

def bank():
    h=Yard(14)
    # Hummock facing the playable side. A band of exposed roots and gorse
    # separates the squared-off collision barrier from the meadow.
    m=11
    rings=[]
    for f,y in [(1.,-.29),(.82,.32),(.57,.78),(.28,.95)]:
        ring=[]
        for i in range(m):
            t=i*tau/m
            ring.append(v(cos(t)*f*2.46,h.rand(-.12,.07)+y,sin(t)*f*1.21))
        rings.append(ring)
        if len(rings)==1:continue
        prev=rings[-2]
        for j in range(m):
            q=np.array([prev[j-1],prev[j],ring[j],ring[j-1]])
            up=np.array([norm(w+Y*.64) for w in q])
            h.face('forest_ground',q,up.mean(axis=0),'afbf8b',[.64,.64,.94,.94],q[:,::2],up)
    h.face('forest_ground',ring,Y,'bcc899')
    for i in range(7):
        p=v(h.rand(-1.91,1.91),h.rand(.31,.84),h.rand(-.36,.36))
        leaf_set(h,p,h.rand(.5,1.),h.rand(.65,1.14),tone('809446',h.rand(.69,1.12)),4)
    for k in range(2):
        p=v(.65 if k==0 else -1.2,.84,.43)
        bole(h,[p,p+v(.24,-.23,.24),p+v(.28,-.6,.5),p+v(.7,-.92,.75)],[.108,.098,.057,.016],'9f8b6a',5)
    h.bake('earth_thorn')


def plant():
    proj=Path(os.environ['AO_PROJECT'])
    contract=json.loads((proj/'world_sector_manifest.json').read_text(encoding='utf-8-sig'))['sectors']
    import re
    links=json.loads(re.search(r'const WALKABLE_LINKS := (.+?)\n\]',(proj/'scripts/world_sector_manifest.gd').read_text(),re.S)[1]+']')
    data={}
    for zone,cfg in contract.items():
        if (not cfg.get('exterior') and zone!='vargan_court') or zone in ['assembly','cemetery']:continue
        rng=Random(zone+'67')
        rand=rng.uniform
        ext=np.array(cfg['bounds'])
        crossings=[]
        for row in links:
            for i in [0,3]:
                if row[i]!=zone:continue
                normal={'north':np.array([0,-1]),'south':np.array([0,1]),'east':np.array([1,0]),'west':np.array([-1,0])}[row[i+1]]
                tangent=np.array([-normal[1],normal[0]])
                p=normal*ext+row[i+2]*np.abs(tangent)
                line=np.array([p-normal*2,p+normal*4,p+normal*4+tangent*6,p+normal*11+tangent*6])
                crossings+=list(zip(line[:-1],line[1:]))
        def clear(p,r):
            for a,b in crossings:
                t=np.clip((p-a).dot(b-a)/np.square(b-a).sum(),0,1)
                if np.linalg.norm(p-(a+t*(b-a))) < r:return False
            return True
        salt=zone in ['marsh_crossing','lantern_reach']
        wood=zone in ['wychwood','deep_wood','hart_glade','ruins']
        stands=[];hollows=[]
        for j in range(4):
            orient=j*pi/2
            normal=np.array([sin(orient),cos(orient)])
            tangent=np.array([cos(orient),-sin(orient)])
            length=ext[j%2]
            center=ext*normal
            for x in np.arange(-length+.39,length,3.46):
                pos=center+normal*rand(.48,1.21)+tangent*(x+rand(-.19,.19))
                if not clear(pos,4.42):continue
                hollows.append([*pos,orient+rand(-.13,.13)+pi,rand(.83,1.34),rand(.5,.83) if salt else rand(.71,1.12)])
            for i in range(2):
                for x in np.arange(-length-2,length+2,3.6 if wood else 5.4):
                    z=rand(2.8,6.7) if not i else rand(8.7,14.9)
                    pos=center+normal*z+tangent*(x+rand(-1.3,1.3))
                    if not clear(pos,4.73) or (salt and rng.random()<.32):continue
                    if zone in ['vargan_approach','vargan_court','burned_farmstead'] and ((not i and j in (0,2)) or rng.random()<.25):continue
                    size=rand(.84,1.73) if wood else rand(.6,1.29)
                    stands.append([*pos,rand(0,tau),size*rand(.79,1.18),size*rand(.77,1.25)])
        data[zone]={'ash':np.round(stands,3).tolist(),'hedge':np.round(hollows,3).tolist()}
    folder=Path(os.environ["AO_STUDIO"])/'join'
    (folder/'stands.json').write_text(json.dumps(data,separators=(',',':'))+'\n','utf8')
    print('districts',list(data))
