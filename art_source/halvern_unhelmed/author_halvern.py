"""Sir Halvern at the sanctuary doorway. Fit a new human likeness and slipped
wool coat to the particular M04 armour and its original bind space."""
from pathlib import Path
import json, math, shutil, subprocess, sys, tempfile

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
GAME = REPO / "outputs/AshenOathTheRoadBetweenCrowns"
EX = GAME / "assets_external"
HUMAN = EX / "characters_universal"
OUTPUT = GAME / "assets/characters/halvern_unhelmed/halverns_face_and_coat.res"
sys.path.insert(0, str(REPO / "art_source/art_recovery_v2/tools"))
import living_world_gltf_transport as G
X,Y,Z = np.eye(3)
TAU = math.tau


def unit(a):
    a=np.asarray(a)
    return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)


def fade(a,b,v):
    t=np.clip((v-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def gauss(x, c, w):
    return np.exp(-((x-c)/w)**2)


class Donor:
    def __init__(self,path):
        if path.suffix=='.glb': _,d,b=G._read(path)
        else:
            d=json.loads(path.read_text()); b=(path.parent/d['buffers'][0]['uri']).read_bytes()
        self.parts={}
        for node in d['nodes']:
            if 'mesh' not in node: continue
            skin=d['skins'][node['skin']]
            self.names=[d['nodes'][j]['name'] for j in skin['joints']]
            acc=d['accessors'][skin['inverseBindMatrices']]; view=d['bufferViews'][acc['bufferView']]
            inv=np.frombuffer(b,'<f4',count=acc['count']*16,offset=view.get('byteOffset',0)+acc.get('byteOffset',0)).reshape(-1,4,4).transpose(0,2,1)
            self.pivots={k:v[:3,3] for k,v in zip(self.names,np.linalg.inv(inv))}
            for prim in d['meshes'][node['mesh']]['primitives']:
                def att(k):return np.array(G._accessor(d,b,prim['attributes'][k]))
                w=att('WEIGHTS_0').astype(float);w/=np.maximum(w.sum(1,keepdims=True),1.e-10)
                data={'p':att('POSITION'),'n':att('NORMAL'),'uv':att('TEXCOORD_0'),'j':att('JOINTS_0').astype(int),'w':w,
                      'tri':np.array(G._accessor(d,b,prim['indices'])).reshape(-1,3)}
                self.parts[node['name']]=data
                self.parts[d['materials'][prim['material']]['name']]=data


def crop(src,mask):
    used, ix=np.unique(src['tri'][mask],return_inverse=True)
    return {**{k:q[used].copy() for k,q in src.items() if k!='tri'},'tri':ix.reshape(-1,3)}


def weights(names,values):
    flat={}
    for n,w in zip(np.ravel(names),np.ravel(values)):
        if w>.00001: flat[int(n)]=flat.get(int(n),0.)+float(w)
    top=sorted(flat,key=flat.get,reverse=True)[:4]
    vals=np.array([flat[n] for n in top])
    vals/=vals.sum()
    return (top+[0]*4)[:4], (vals.tolist()+[0.]*4)[:4]


class Surface:
    def __init__(self,src):
        self.src=src
        self.idx=src['tri']
        self.a,b,c=src['p'][self.idx].transpose(1,0,2)
        self.u,self.v=b-self.a,c-self.a

    def hit(self,o,axis):
        cross=np.cross(axis,self.v); det=np.sum(self.u*cross,axis=1)
        inv=np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>.0000000001)
        t=o-self.a
        v=np.sum(t*cross,axis=1)*inv
        q=np.cross(t,self.u)
        w=np.sum(q*axis,axis=1)*inv
        d=np.sum(self.v*q,axis=1)*inv
        good=(d>0.)&(v>=-1.e-6)&(w>=-1.e-6)&(v+w<=1.000001)
        if not good.any():return None
        face=np.argmax(np.where(good,d,-np.inf)); bary=np.array([1-v[face]-w[face],v[face],w[face]])
        ids=self.idx[face]
        normal=unit(bary@self.src['n'][ids])
        if normal@axis<0:normal=-normal
        return bary@self.src['p'][ids],normal,ids,bary


def head_cut(p):
    p=np.asarray(p);x,y,z=p.T
    q=p.copy()
    # A longer, blunt bridge with a small asymmetric kink, narrow temples,
    # and more bone visible beneath the spent fullness of his cheeks.
    front=fade(.003,.060,z)
    cheek=gauss(y,1.658,.039); jaw=gauss(y,1.610,.035); temple=gauss(y,1.729,.043)
    q[:,0]*=1.-.059*temple-.079*cheek+.045*jaw
    q[:,0]+=.0025*gauss(x,0.,.017)*gauss(y,1.669,.033)*front
    q[:,2]+=front*(.0068*gauss(x,0.,.016)*gauss(y,1.675,.040)
        -.0032*gauss(abs(x),.052,.019)*gauss(y,1.642,.025)
        +.0022*gauss(abs(x),.043,.021)*gauss(y,1.680,.008))
    q[:,1]-=.0028*front*gauss(abs(x),.042,.020)*gauss(y,1.702,.010)
    q[:,1]+=.0011*np.tanh(x/.028)*front*gauss(y,1.631,.019)
    q[:,0]+=.0010*gauss(y,1.625,.030)*front
    return q


class Art:
    def __init__(self):
        self.human=Donor(HUMAN/'runtime/Universal_Male_FullBody_1K.gltf')
        self.knight=Donor(EX/'design_pack_v1/creatures/M04_Gravebound_Knight.glb')
        self.names=self.knight.names
        self.scale=(self.knight.pivots['Head'][1]-self.knight.pivots['neck_01'][1])/(self.human.pivots['Head'][1]-self.human.pivots['neck_01'][1])
        self.parts={};self.marks={}
        self.neutral=self.human.parts['SuperHero_Male']
        p=self.neutral['p']; tri=self.neutral['tri']
        # The neckline descends inside the pre-existing iron. Keep the whole
        # jaw, both ears and the original skin continuing beneath the gorget.
        self.base=crop(self.neutral,np.all((np.abs(p[tri,0])<.151)&(p[tri,1]>1.486),axis=1))
        self.face=self.human_part(self.base)
        self.surface=Surface(self.face)
        self.head=self.names.index('Head')
        iron=self.knight.parts['M04_PittedIron']; tri=iron['tri']
        head_w=((iron['j']==self.head)*iron['w']).sum(1)
        torso=(np.abs(iron['p'][:,0])<.279)&(iron['p'][:,1]>.974)&(iron['p'][:,1]<1.638)
        self.plate=Surface(crop(iron,np.all(torso[tri],axis=1)&~np.all(head_w[tri]>.999,axis=1)))
        self.neck_pin=self.find_neck()

    def space(self,p):
        q=head_cut(p)
        q=self.knight.pivots['Head']+(q-self.human.pivots['Head'])*self.scale
        # His throat rises just above the retained high gorget; the bottom
        # still runs into the native M04 chest and both neck bones articulate.
        q[:,1]+=.018*fade(1.501,1.575,p[:,1])
        return q

    def human_part(self,src):
        rest=src['p'];jac=np.stack([(self.space(rest+axis*.00003)-self.space(rest-axis*.00003))/.00006 for axis in (X,Y,Z)],axis=2)
        normal=unit(np.einsum('nji,nj->ni',np.linalg.inv(jac),src['n']))
        remap=np.array([self.names.index(n) if n in self.names else self.names.index('Head') for n in self.human.names])
        return {**src,'p':self.space(rest),'n':normal,'j':remap[src['j']]}

    def packed(self,key,src):
        src={k:np.asarray(v) for k,v in src.items()}
        tri=src['tri'].copy(); a,b,c=src['p'][tri].transpose(1,0,2)
        normal=np.mean(src['n'][tri],axis=1)
        rev=np.sum(np.cross(b-a,c-a)*normal,axis=1)>0.
        tri[rev]=tri[rev][:,[0,2,1]]
        src['tri']=tri
        self.parts[key]={k:np.round(src[k],6).ravel().tolist() for k in ('p','n','uv','j','w','tri')}
        if key=='Face and neck':
            a,b,c=src['p'][tri].transpose(1,0,2); ua,ub,uc=src['uv'][tri].transpose(1,0,2)
            v1=ub-ua;v2=uc-ua;det=v1[:,0]*v2[:,1]-v1[:,1]*v2[:,0]
            inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-12)
            tangent=((b-a)*v2[:,1,None]-(c-a)*v1[:,1,None])*inv[:,None]
            bitangent=((c-a)*v1[:,0,None]-(b-a)*v2[:,0,None])*inv[:,None]
            u=np.zeros_like(src['p']);v=np.zeros_like(u)
            for i in range(3):
                np.add.at(u,tri[:,i],tangent);np.add.at(v,tri[:,i],bitangent)
            n=src['n'];u=unit(u-n*np.sum(n*u,axis=1)[:,None])
            flip=np.where(np.sum(np.cross(n,u)*v,axis=1)<0,-1.,1.)
            self.parts[key]['tangent']=np.round(np.column_stack((u,flip)),6).ravel().tolist()

    def find_neck(self):
        # Prefer the anterolateral hollow below the left jaw. The top edge of
        # the M04 gorget is quite high at the back. Measure its real silhouette
        # rather than painting a mark that the steel would hide.
        best=None
        for h in np.arange(1.609,1.635,.0024):
            for a in np.arange(.76,1.39,.07):
                o=np.array([0.,h,-.032]); ray=np.array([math.sin(a),0.,math.cos(a)])
                s=self.surface.hit(o,ray); iron=self.plate.hit(o,ray)
                if s is None:continue
                clearance=(s[0]-iron[0])@ray if iron is not None else .035
                score= min(.017,clearance)-.50*abs(h-1.622)-.018*abs(a-1.07)
                if best is None or score>best[0]:best=(score,s)
        if best is None:raise ValueError("The original head lacks a left-neck skin contact.")
        return best[1]

    def landmark(self,key,src,ids,bary,normal):
        # Store a mean per joint, so barycentric points stay on the very same
        # triangle during neck flexion even when its three vertices differ.
        points=src['p'][ids]; skin=src['j'][ids]; w=src['w'][ids]*bary[:,None]
        samples=[]
        for b in np.unique(skin):
            weights_per_vertex=np.sum(w*(skin==b),axis=1); total=weights_per_vertex.sum()
            if total<.000001:continue
            samples.append([self.names[b],round(float(total),7),np.round(weights_per_vertex@points/total,7).tolist()])
        self.marks[key]={'samples':samples,'normal':np.round(normal,7).tolist()}

    def anatomy(self):
        self.packed('Face and neck',self.face)
        eyes=self.human_part(self.human.parts['Eyes'])
        self.packed('Brown-grey eyes',eyes)
        brows=self.human_part(self.human.parts['Eyebrows'])
        self.packed('Worn brows',brows)
        poles=[]
        for side in (-1,1):
            ids=np.flatnonzero(eyes['p'][:,0]*side>0)
            poles.append(ids[np.argmax(eyes['p'][ids,2])])
        self.landmark('HalvernEyes',eyes,np.array(poles),np.array([.5,.5]),Z)
        self.landmark('HalvernNearEye',eyes,np.array([poles[1]]),np.array([1.]),Z)
        point,normal,ids,bary=self.neck_pin
        self.landmark('HalvernNeckMark',self.face,ids,bary,normal)
        self.palm= {'mesh':'M04_FittedArmourAssembly','surface':'M04_PittedIron',
                    'point':[-.90163213,1.46833479,-.03477455],'outward':[-.3193095,-.9382279,-.1333040],'binds':[['index_03_r',1.]]}

    def skin_textures(self,work):
        # Paint into the licensed UV skin itself; the discolouration ends at
        # the neck and follows the human jaw on every native pose.
        img=Image.open(HUMAN/'T_Superhero_Male_Dark_1K.png').convert('RGB').resize((896,896),Image.Resampling.LANCZOS)
        tex=np.array(img,dtype=float)/255.; size=tex.shape[0]
        st=self.base['uv']*size-.5;pts=self.base['p']
        pin,normal=self.neck_pin[:2]
        horizontal=unit(np.cross(Y,normal)); vertical=unit(np.cross(normal,horizontal))
        rng=np.random.default_rng(2513)
        grain=rng.normal(0.,1.,(size,size))
        for tri in self.base['tri']:
            a,b,c=st[tri];lo=np.maximum(0,np.floor(np.minimum.reduce((a,b,c))).astype(int));hi=np.minimum(size-1,np.ceil(np.maximum.reduce((a,b,c))).astype(int))
            if np.any(hi<lo):continue
            yy,xx=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1];ab=b-a;ac=c-a
            det=ab[0]*ac[1]-ab[1]*ac[0]
            if abs(det)<1e-10:continue
            vb=((xx-a[0])*ac[1]-(yy-a[1])*ac[0])/det;vc=(ab[0]*(yy-a[1])-ab[1]*(xx-a[0]))/det
            good=(vb>=0)&(vc>=0)&(vb+vc<=1)
            if not good.any():continue
            xx=xx[good];yy=yy[good];bary=np.column_stack((1-vb[good]-vc[good],vb[good],vc[good]))
            p=bary@pts[tri]; w=bary@self.face['p'][tri]; n=unit(bary@self.face['n'][tri]); x,y,z=p.T; ax=np.abs(x)
            base=tex[yy,xx]; luma=base@np.array([.29,.57,.14])
            base=luma[:,None]*.27+base*.73
            base=base*np.array([.935,.969,.99])+.019
            frontal=fade(.008,.061,z); g=grain[yy,xx]
            trough=np.exp(-((ax-.039)/.021)**2-((y-(1.684-.002*np.cos(x*88)))/.0083)**2)*frontal
            base*=1-np.column_stack((.12*trough,.15*trough,.112*trough))
            contour=0.; sheen=0.
            for i in range(3):
                curve=1.7368+i*.0067+.0043*((x/.057)**2)+.0015*np.sin(x*109+i*.53)
                taper=gauss(x,0.,.046)*frontal
                contour+=gauss(y,curve,.00068+.00011*i)*taper
                sheen+=gauss(y,curve+.0011,.00071)*taper
            for i in range(3):
                line=1.698+(.10-.24*i)*(ax-.050)-i*.0012
                contour+=gauss(y,line,.00070)*gauss(ax,.060,.009)*frontal*.81
            nasolabial=.031+.50*np.maximum(0.,1.650-y)
            contour+=gauss(ax,nasolabial,.0011)*gauss(y,1.638,.013)*frontal*.71
            base*=1-.070*contour[:,None]
            base+=.014*sheen[:,None]
            beard=fade(1.665,1.604,y)*fade(.013,.074,z)*(.26+.55*fade(.012,.046,ax))
            beard+=gauss(y,1.638,.006)*gauss(x,0.,.026)*fade(.057,.080,z)*.36
            base*=1-(beard*(.068+.11*(g>.84)))[:,None]
            delta=w-pin; u=delta@horizontal; v=delta@vertical
            seam=v-.18*u+.0017*np.sin(u*148.)-.0008*np.cos(u*239.)
            mark=np.exp(-((u+.0008)/.020)**4-(seam/.0065)**2)
            outer=.53*np.exp(-(u/.027)**2-((seam+.003)/.012)**2)
            mottled=(np.clip(.83+.12*np.sin(u*274+v*163)+.045*g,.48,1.0))
            ink=np.clip((.65*mark+outer)*mottled,0.,.89)*fade(.24,.78,n@normal)*gauss(delta@normal,0.,.017)
            # A soft, irregular shadow in intact skin; no scar incision.
            shade=base*np.array([.39,.345,.47]) + [.025,.018,.027]
            base=base*(1-ink[:,None])+shade*ink[:,None]
            tex[yy,xx]=base
        Image.fromarray(np.uint8(np.clip(tex*255,0,255))).save(work/'skin.png')
        with Image.open(HUMAN/'T_Superhero_Male_Normal_1K.png') as im: im.convert('RGB').resize((512,512),Image.Resampling.LANCZOS).save(work/'skin_normal.png')
        with Image.open(HUMAN/'T_Eye_Brown.png') as im:
            im=im.convert('RGB').resize((256,256),Image.Resampling.LANCZOS)
            a=np.array(im,dtype=float)/255.; l=a@np.array([.28,.54,.18]);a=.62*a+.38*l[:,:,None]
            Image.fromarray(np.uint8(np.clip(a*np.array([.92,.96,.96])*255,0,255))).save(work/'eyes.png')
        y,x=np.mgrid[:192,:192];fleck=rng.normal(0,1.3,(192,192))
        herring=np.cos(TAU*(y+np.abs((x%24)-12))/6.7);warp=np.cos(TAU*x/3.7)
        wool=np.clip(228+fleck+4.5*herring+3.7*warp+2*np.sin(TAU*(y+x)/21.),0,255).astype('uint8')
        Image.fromarray(wool,'L').save(work/'wool.png')

    def hair(self):
        origin=self.space(np.array([[0.,1.731,-.017]]))[0]
        columns,rows=84,28
        field=np.zeros((rows+1,columns+1,3));norm=np.zeros_like(field)
        for col in range(columns):
            a=TAU*col/columns;f=math.cos(a);s=math.sin(a)
            edge=1.75-.42*max(0.,f)+.63*max(0.,-f)
            edge-=.27*math.exp(-((abs(s)-.68)/.18)**2)*max(f,0.)
            edge+=.085*math.exp(-(s/.20)**2)*max(f,0.)+.027*math.sin(7*a+.7)
            for row in range(rows+1):
                t=row/rows;phi=.003+t*edge
                ray=np.array([s*math.sin(phi), math.cos(phi), f*math.sin(phi)])
                q=self.surface.hit(origin,ray)
                if q is None:raise ValueError("Missing Halvern scalp on neutral head.")
                p,n=q[:2]
                lift=.0013+(.0036+.003*max(0.,f))*math.sin(math.pi*t)**.70
                field[row,col]=p+n*lift;norm[row,col]=n
        field[:,-1]=field[:,0];norm[:,-1]=norm[:,0]
        def sample(a,t):
            u=(a%TAU)*columns/TAU;v=np.clip(t,0,1)*rows
            i=int(u);j=min(rows-1,int(v));u=u-i;v-=j
            def interp(data):
                return (1-v)*((1-u)*data[j,i]+u*data[j,i+1])+v*((1-u)*data[j+1,i]+u*data[j+1,i+1])
            return interp(field),unit(interp(norm))
        def strandsurf(p,n,uv,ix):
            count=len(p)
            return {'p':np.array(p),'n':np.array(n),'uv':np.array(uv),'tri':np.array(ix),
                'j':np.tile([self.head,0,0,0],(count,1)),'w':np.tile([1,0,0,0],(count,1))}
        uv=[];ix=[]
        for j in range(rows+1):
            for i in range(columns+1):
                uv.append([i/columns,j/rows])
                if i and j:
                    k=j*(columns+1)+i;ix.extend([[k-columns-2,k-columns-1,k],[k-columns-2,k,k-1]])
        self.packed('Short undergrowth',strandsurf(field.reshape(-1,3),norm.reshape(-1,3),uv,ix))
        rng=np.random.default_rng(7031); locks={k:[[],[],[],[]] for k in ['Combed locks','Grey temples']}
        for i in range(252):
            a=(i+.33*rng.random())*2.399963;t0=rng.uniform(.04,.81); t1=min(1.,t0+rng.uniform(.18,.49))
            if i<74:t1=1.;t0=rng.uniform(.65,.85)
            side=abs(math.sin(a));silver=rng.random()<(.09+.36*side**5*t0)
            ps,ns,uvs,faces=locks['Grey temples' if silver else 'Combed locks'];off=len(ps);swirl=rng.uniform(.12,.28)*(-1. if math.cos(a-.8)<-.35 else 1.)
            width=rng.uniform(.0014,.0036) if not silver else rng.uniform(.00055,.0018)
            ends=rng.uniform(.001,.0046) if i<74 else 0.
            for k,t in enumerate(np.linspace(0,1,8)):
                at=a+swirl*t+.038*math.sin(math.pi*t)*math.sin(a-1.2)
                u=t0+(t1-t0)*t; pt,n=sample(at,u)
                e1=sample(at+.004,u)[0]-sample(at-.004,u)[0]
                lateral=unit(e1);l=width*(.06+.94*math.sin(math.pi*(.06+.94*t))**.65)
                lift=.00045+.00115*math.sin(math.pi*t)
                if i<74 and t>.7:
                    tangent=unit(pt-sample(at,max(.01,u-.009))[0]);pt+=tangent*ends*fade(.7,1.,t)
                for h in (-1.,0.,1.):
                    ps.append(pt+lateral*(l*h)+n*(lift*(1-h*h)));ns.append(unit(n+.46*h*lateral))
                    uvs.append([.5+.5*h,t])
                if k:
                    x=off+3*k
                    faces.extend([[x-3,x-2,x],[x,x-2,x+1],[x-2,x-1,x+1],[x+1,x-1,x+2]])
        for key,arr in locks.items():self.packed(key,strandsurf(*arr))

    def coat(self):
        cols,rows=76,36
        field=np.zeros((rows+1,cols+1,3)); skin=np.zeros((rows+1,cols+1,4),dtype=int)
        ws=np.zeros_like(skin,dtype=float)
        source=self.plate.src
        for j in range(rows+1):
            t=j/rows
            for i in range(cols+1):
                u=i/cols; a=(1-u)*(.24+.17*(1-t))+u*(TAU-.20-.16*(1-t))+.09*t
                sine,cosine=math.sin(a),math.cos(a); r=np.array([sine,0.,cosine])
                hem=1.039+.019*math.cos(2*a-.45)+.020*sine
                top=1.579+.002*cosine-.079*max(sine,0.)**1.60+.022*max(-sine,0.)**1.4
                h=(1-t)*hem+t*top
                center=np.array([0.,h,-.041+.017*math.sin(t*math.pi)])
                xrad=.167+.026*math.sin(t*math.pi)+.060*math.exp(-((h-1.482)/.062)**2)
                zrad=.118+.025*math.sin(t*math.pi)
                minimum=1./math.sqrt((sine/xrad)**2+(cosine/zrad)**2)
                minimum*=1.-.43*fade(1.527,1.608,h)
                hit=self.plate.hit(center,r)
                if hit is not None:
                    p,n,ids,bary=hit
                    skin[j,i],ws[j,i]=weights(source['j'][ids],source['w'][ids]*bary[:,None])
                    radius=max(minimum,(p-center)@r)
                else:
                    near=np.linalg.norm(source['p']-(center+r*minimum),axis=1).argmin()
                    skin[j,i],ws[j,i]=source['j'][near],source['w'][near]
                    radius=minimum
                fall=(1.-t**2)*(.0042*math.sin(11*a+.8*t)+.0022*math.sin(18*a-2*t))
                gentle=.006+.0061*(1.-t)+.0044*math.exp(-((t-.87)/.10)**2)
                # Its low left edge doubles back on itself in a broad, soft
                # fold; the other shoulder still holds the collar high.
                sag=.009*max(sine,0.)**2*math.sin(3*math.pi*t+a*.9)*fade(.38,.87,t)
                field[j,i]=center+r*(radius+gentle+fall+sag)
        # Bridge small valleys between adjacent iron plates with taut wool.
        for _ in range(3):
            q=field.copy()
            neighbours=(q[1:-1,:-2]+q[1:-1,2:]+q[:-2,1:-1]+q[2:,1:-1])*.25
            field[1:-1,1:-1]=q[1:-1,1:-1]*.52+neighbours*.48
        du=np.gradient(field,axis=1);dv=np.gradient(field,axis=0)
        normals=unit(np.cross(du,dv))
        radial=field-np.array([0.,0.,-.036]);radial[:,:,1]=0
        normals=np.where((np.sum(normals*radial,axis=2)<0)[:,:,None],-normals,normals)
        ix=[];uv=[]
        for j in range(rows+1):
            for i in range(cols+1):
                uv.append([4.6*i/cols+.13*j/rows, 2.8*(1.-j/rows)])
                if j and i:
                    k=j*(cols+1)+i;ix.extend([[k-cols-2,k-cols-1,k],[k-cols-2,k,k-1]])
        self.packed('Slipped work coat',{'p':field.reshape(-1,3),'n':normals.reshape(-1,3),'uv':uv,'tri':ix,'j':skin.reshape(-1,4),'w':ws.reshape(-1,4)})
        def sample(u,t):
            ui=np.clip(u,0,1)*cols;tj=np.clip(t,0,1)*rows
            i=min(cols-1,int(ui));j=min(rows-1,int(tj));u=ui-i;t=tj-j
            f=np.array([(1-u)*(1-t),u*(1-t),(1-u)*t,u*t])
            y=[j,j,j+1,j+1];x=[i,i+1,i,i+1]
            bones,w=weights(skin[y,x],ws[y,x]*f[:,None])
            return f@field[y,x],unit(f@normals[y,x]),bones,w
        trim={k:[] for k in ('p','n','j','w','uv','tri')}
        def facing(points,width,rise):
            off=len(trim['p']); data=[sample(u,v) for u,v in points]
            for k,(p,n,j,w) in enumerate(data):
                tangent=unit(data[min(k+1,len(data)-1)][0]-data[max(0,k-1)][0]); side=unit(np.cross(tangent,n))
                for s in (-1.,-.70,.15,1.):
                    trim['p'].append(p+side*s*width+n*(.001+rise*(1.-s*s)))
                    trim['n'].append(unit(n+side*s*.32));trim['j'].append(j);trim['w'].append(w);trim['uv'].append([.5+.5*s,k*.18])
                if k:
                    for h in range(3):
                        c=off+k*4+h
                        trim['tri'].extend([[c-4,c-3,c],[c,c-3,c+1]])
        facing([(u,.985) for u in np.linspace(0,1,95)],.0073,.0033)
        facing([(u,.023) for u in np.linspace(0,1,95)],.0043,.0012)
        for edge in (.0025,.9975):
            facing([(edge,t) for t in np.linspace(.03,.98,40)],.0057,.0018)
        for u in (.23,.72):
            facing([(u+.032*math.sin(math.pi*t),t) for t in np.linspace(.36,.964,34)],.0026,.0015)
        self.packed('Turned wool and shoulder seams',trim)

    def bake(self,work):
        self.anatomy();self.hair();self.coat();self.skin_textures(work)
        payload={'parts':self.parts,'names':self.names,'marks':self.marks,'right_index_pad':self.palm}
        (work/'cut.json').write_text(json.dumps(payload,separators=(',',':')))
        print('Cut Halvern on the original M04: neck',np.round(self.neck_pin[0],6),'out',np.round(self.neck_pin[1],6),
              'eyes',self.marks['HalvernEyes']['samples'][0][2],flush=True)
        # Load only this prepared M04 skin in the offline project baker. The
        # final mesh uses its exact bind slots without retaining a scene copy.
        setup=['godot','--headless','--audio-driver','Dummy','--path',str(GAME),'--script',str(HERE/'bake_halvern.gd'),'--',str(work),str(work/OUTPUT.name)]
        subprocess.run(setup,check=True,timeout=280)
        shutil.copyfile(work/OUTPUT.name,OUTPUT)


if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix='halvern-doorway-') as folder:
        Art().bake(Path(folder))
