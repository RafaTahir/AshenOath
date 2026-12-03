"""Bram's bay cart mare at Toma's fold. Build with the project art Python."""
import json
import math
from pathlib import Path
import struct
import sys
sys.dont_write_bytecode=True
from bridle import make_tack
from mare_eyes import fit_eyes
import subprocess
import tempfile
from collections import defaultdict

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1] / "outputs/AshenOathTheRoadBetweenCrowns"
TAU = math.tau
V = np.asarray


def unit(v):
    v = V(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1.e-10)


def smooth(lo, hi, x):
    t = np.clip((x-lo)/(hi-lo), 0, 1)
    return t*t*(3.-2*t)


def form(p):
    # Godot metres. The original FBX conversion stored Z up and -Y forward.
    x, y, z = (p[..., 0]*44., p[..., 2]*44.+.00494, -p[..., 1]*44.)
    barrel = smooth(.70, 1.04, y)*(1.-smooth(.53, .91, z))
    shoulder = np.exp(-((z-.49)/.34)**2 - ((y-1.13)/.36)**2)
    neck = smooth(.65,1.14,z)*smooth(1.12,1.49,y)
    return np.stack([x*(1.+.115*barrel+.10*shoulder), y-.037*barrel-.088*neck,
                     z+.038*neck+.026*shoulder],axis=-1)


class Horse:
    def __init__(self):
        raw = (HERE/'horse_source.glb').read_bytes()
        size = struct.unpack_from('<I',raw,12)[0]
        self.doc = json.loads(raw[20:20+size])
        self.bin = raw[28+size:]
        nodes = self.doc['nodes']
        skin = self.doc['skins'][0]
        joints = skin['joints']
        self.names = [nodes[k]['name'] for k in joints]
        parent = {ch:i for i,n in enumerate(nodes) for ch in n.get('children',[])}
        self.parents = []
        for k in joints:
            p = parent.get(k,-1)
            while p >= 0 and p not in joints: p = parent.get(p,-1)
            self.parents.append(joints.index(p) if p >= 0 else -1)
        matrices = self.arr(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
        self.rest = form(np.linalg.inv(matrices)[:,:3,3])
        self.parts = []
        for prim in self.doc['meshes'][0]['primitives']:
            att = prim['attributes']
            p = form(self.arr(att['POSITION']))
            f = self.arr(prim['indices']).reshape(-1,3)
            j,w = self.arr(att['JOINTS_0']), self.arr(att['WEIGHTS_0'])
            dense = np.zeros((len(p),len(joints)))
            np.add.at(dense,(np.arange(len(p))[:,None],j),w)
            self.parts.append((self.doc['materials'][prim['material']]['name'],p,f,dense))

    def arr(self, idx):
        a = self.doc['accessors'][idx]
        view = self.doc['bufferViews'][a['bufferView']]
        dtype = np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']])
        dim = {'SCALAR':1,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
        return np.ndarray((a['count'],dim),dtype,buffer=self.bin,offset=view.get('byteOffset',0)+a.get('byteOffset',0),
                          strides=(view.get('byteStride',dim*dtype.itemsize),dtype.itemsize))

    def coat(self):
        # Weld identical surface points across the donor's flat normals. Round
        # the silhouette once, retaining angular hoof walls and the eye socket.
        result = []
        for key,points,faces,weights in self.parts:
            _,first,ids = np.unique(np.round(points,6),axis=0,return_index=True,return_inverse=True)
            p,w = points[first],weights[first]
            f = ids[faces]
            normals = unit(np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]))
            edges = defaultdict(list)
            for i,(a,b,c) in enumerate(f):
                for l,r,opp in [(a,b,c),(b,c,a),(c,a,b)]: edges[tuple(sorted((l,r)))].append((opp,i))
            pp = list(p); ww = list(w); mids = {}
            for (a,b),adj in edges.items():
                m = (p[a]+p[b])*.5
                g = (w[a]+w[b])*.5
                if len(adj)==2 and normals[adj[0][1]]@normals[adj[1][1]]>.46 and key not in ('Eye_White','Eye_Black','Hooves'):
                    rounded = .112 if key in ('Main','Main_Dark','Muzzle','Main_Light') else .045
                    c,d = adj[0][0],adj[1][0]
                    m = m*(1-2*rounded)+rounded*(p[c]+p[d])
                    g = g*(1-2*rounded)+rounded*(w[c]+w[d])
                mids[a,b] = len(pp); pp.append(m); ww.append(g)
            ff = []
            for a,b,c in f:
                ab,bc,ca = [mids[tuple(sorted(pair))] for pair in ((a,b),(b,c),(c,a))]
                ff.extend(((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)))
            pp,ff = V(pp),V(ff); ww = V(ww)
            n = np.cross(pp[ff[:,1]]-pp[ff[:,0]],pp[ff[:,2]]-pp[ff[:,0]])
            sn = np.zeros_like(pp)
            for k in range(3): np.add.at(sn,ff[:,k],n)
            sn = unit(sn)
            # Half-shared normals keep the planes under the chin and cheek readable.
            fac = .69 if key=='Hair' else (.79 if key=='Hooves' else .95)
            ns = unit(sn[ff]*fac+unit(n)[:,None,:]*(1-fac))
            result.append((key,pp[ff],ns,ww[ff]))
        return result

    def leg_section(self,y):
        # Exact horizontal cross-section of the authored near foreleg. Ignore the
        # opposite leg, hindquarters and floor; never size the wrap from the rig.
        _,p,faces,w = self.parts[0]
        outline = []
        v = p[faces]
        mask=(v[:,:,0].min(axis=1)>.03)&(v[:,:,2].min(axis=1)>.28)&(v[:,:,1].max(axis=1)>=y)&(v[:,:,1].min(axis=1)<y)
        for f in faces[mask]:
            v = p[f]
            cuts = []
            for a,b in ((0,1),(1,2),(2,0)):
                if (v[a,1]>y)==(v[b,1]>y): continue
                t = (y-v[a,1])/(v[b,1]-v[a,1])
                cuts.append((v[a]*(1-t)+v[b]*t,w[f[a]]*(1-t)+w[f[b]]*t))
            if len(cuts)==2: outline.append(cuts)
        all_xz = V([s[0][[0,2]] for edge in outline for s in edge])
        mid = (all_xz.min(axis=0)+all_xz.max(axis=0))*.5
        ring = []
        for j in range(49):
            a = j*TAU/48; ray = V([math.cos(a),math.sin(a)])
            intersections = []
            for (p0,w0),(p1,w1) in outline:
                v0 = p0[[0,2]]-mid; edge = (p1-p0)[[0,2]]
                den = ray[0]*edge[1]-ray[1]*edge[0]
                if abs(den)<1e-8: continue
                u = (v0[0]*ray[1]-v0[1]*ray[0])/den
                r = (v0[0]*edge[1]-v0[1]*edge[0])/den
                if r>=0 and -.0001<=u<=1.0001: intersections.append((r,(1-u)*w0+u*w1))
            reach,binding = max(intersections,key=lambda hit:hit[0])
            ring.append((mid+ray*reach,binding))
        return ring


def noise(p):
    i=np.floor(p); f=p-i; f=f*f*(3-2*f)
    result=np.zeros(p.shape[:-1])
    for x in range(2):
        for y in range(2):
            for z in range(2):
                wave=np.sin((i[...,0]+x)*127.1+(i[...,1]+y)*311.7+(i[...,2]+z)*74.7)*43758.5453
                result+=(wave-np.floor(wave))*(f[...,0] if x else 1-f[...,0])*(f[...,1] if y else 1-f[...,1])*(f[...,2] if z else 1-f[...,2])
    return result


def colour(key,p):
    x,y,z = p.transpose(2,0,1)
    base = {'Main':[115,76,52], 'Main_Dark':[87,63,50], 'Muzzle':[79,69,63], 'Main_Light':[139,102,73],
            'Hair':[58,48,40], 'Hooves':[71,65,57], 'Eye_Black':[39,29,24], 'Eye_White':[149,126,98]}[key]
    fine=noise(p*[87,132,71]); broad=noise(p*[9,11,7]); cloud=noise(p*3.1)
    color=np.zeros_like(p)+V(base)
    if key in ('Main','Main_Dark','Main_Light','Muzzle'):
        # Hair lays back along the ribs; the neck and jaw have short downward nap.
        n=smooth(.67,1.04,z)[...,None]
        grain=noise(p*[75,96,19])*(1-n[...,0])+noise(p*[100,24,75])*n[...,0]
        low=(1-smooth(.40,.91,y))[...,None]
        color = color*(1-.31*low)+V([2,2,2])*low
        dust=(1-smooth(.07,.29,y))*(.35+.65*broad)
        color += dust[...,None]*[15,13,10]
        color += (grain[...,None]-.5)*14+(cloud[...,None]-.5)*19+(broad[...,None]-.5)*8
        age = smooth(1.21,1.44,z-.10*(y-1.58))*(1-.32*smooth(1.66,1.81,y))
        if key=='Muzzle': age=np.maximum(age,.74)
        grey=age*(.20+.18*broad+.47*smooth(.46,.79,fine))
        color=color*(1-grey[...,None])+V([168,153,134])*grey[...,None]
        # Small irregular pale throat hairs where the jaw runs into the muzzle.
        edge=np.exp(-((z-1.325)/.13)**2)*np.exp(-((y-1.61)/.19)**2)
        color+=edge[...,None]*smooth(.57,.83,fine)[...,None]*23
    elif key=='Hair':
        fibres=noise(p*[163,14,77]); silver=smooth(.62,.84,fibres)*(.42+.58*smooth(1.1,1.9,y))
        color += (fibres[...,None]-.5)*30+silver[...,None]*[39,37,32]+(broad[...,None]-.5)*9
    elif key=='Hooves':
        color+= (1-smooth(.035,.082,y))[...,None]*[15,13,10]+(noise(p*[101,7,105])[...,None]-.5)*19
    else: color+=(broad[...,None]-.5)*5
    return np.uint8(np.clip(color,0,255))


def skin(w):
    ids=np.argsort(w,axis=-1)[...,-4:][...,::-1]
    amount=np.take_along_axis(w,ids,axis=-1)
    return ids,amount/np.maximum(amount.sum(axis=-1,keepdims=True),1e-12)


def dump_surface(p,n,w,uv,ids):
    j,w=skin(w)
    return {k:np.round(v,6).reshape(-1).tolist() for k,v in [('p',p),('n',n),('j',j),('w',w),('uv',uv),('i',ids)]}


def paint_atlas(parts,tmp):
    # Each ORIGINAL triangle gets a guarded micro UV island; its four new
    # triangles retain the island, letting baked detail cross the softened edge.
    count=sum(len(pp)//4 for key,pp,nn,ww in parts)
    tile=26; cols=math.ceil(math.sqrt(count)); rows=math.ceil(count/cols)
    atlas=np.zeros((rows*tile,cols*tile,3),np.uint8)
    ys,xs=np.mgrid[:tile,:tile]
    b=np.clip((xs+.5-3)/(tile-6),0.,1.)
    c=np.clip((ys+.5-3)/(tile-6),0.,1.)
    spill=np.maximum(b+c,1)
    b,c=b/spill,c/spill
    triuv=V([[[0,0],[.5,0],[0,.5]], [[.5,0],[1,0],[.5,.5]],
             [[0,.5],[.5,.5],[0,1]], [[.5,0],[.5,.5],[0,.5]]])
    surfaces={}; offset=0
    for key,pp,nn,ww in parts:
        uv_entries=[]
        for i,patch in enumerate(pp.reshape(-1,4,3,3)):
            col=(offset+i)%cols; row=(offset+i)//cols
            a,e,k=patch[0,0],patch[1,1],patch[2,2]
            samples=a+b[...,None]*(e-a)+c[...,None]*(k-a)
            atlas[row*tile:(row+1)*tile,col*tile:(col+1)*tile]=colour(key,samples)
            uv_entries.append((triuv*(tile-6)+3+V([col*tile,row*tile]))/V([cols*tile,rows*tile]))
        idx=np.arange(pp.shape[0]*3).reshape(-1,3)[:,[0,2,1]]
        surfaces[key]=dump_surface(pp,nn,ww,V(uv_entries),idx)
        offset+=len(uv_entries)
    Image.fromarray(atlas).save(tmp/'coat.png')
    return surfaces

class NewCloth:
    def __init__(self):
        self.p=[]; self.w=[]; self.uv=[]; self.col=[]; self.tri=[]

    def point(self,p,w,uv,col):
        self.p.append(p); self.w.append(w); self.uv.append(uv); self.col.append(col)
        return len(self.p)-1

    def face(self,a,b,c,out):
        p,q,r=[V(self.p[i]) for i in (a,b,c)]
        self.tri.append((a,c,b) if np.cross(q-p,r-p)@out>0 else (a,b,c))

    def encode(self):
        p=V(self.p); f=V(self.tri)
        n=np.zeros_like(p)
        fn=np.cross(p[f[:,2]]-p[f[:,0]],p[f[:,1]]-p[f[:,0]])
        for j in range(3):np.add.at(n,f[:,j],fn)
        result=dump_surface(p,unit(n),V(self.w),V(self.uv),f)
        result['color']=np.round(V(self.col),4).reshape(-1).tolist()
        return result


def dressing(horse,tmp):
    wrap=NewCloth(); sections={}
    def point(a,y,thick):
        key=round(y*500)/500.
        if key not in sections: sections[key]=horse.leg_section(key)
        u=(a/TAU%1)*48; j=int(u); t=u-j
        ray=V([math.cos(a),0.,math.sin(a)])
        (q,w),(r,v)=sections[key][j:j+2]
        xz=q*(1-t)+r*t
        return V([xz[0],y,xz[1]])+ray*thick, w*(1-t)+v*t, ray
    # A length of undyed cloth spirals up the cannon. The lifted selvedge
    # overlaps the next turn rather than making four disconnected rings.
    last=None
    for step in range(122):
        total=step/121.*3.1
        a=total*TAU+.16
        row=[]
        for k,v in enumerate([0,.045,.16,.37,.65,.86,.965,1.]):
            y=.234+total*.046+v*.060+.0025*math.sin(a+.8)+.0018*math.sin(2*a)
            thick=.007+total*.0018+.003*math.sin(v*math.pi)+.002*smooth(.85,.98,v)
            p,w,out=point(a,y,thick)
            faded=(.75+.17*v+.045*math.cos(a-.2))*(.93 if k in (0,7) else 1.)
            row.append(wrap.point(p,w,[total*5,v*.54], [faded,faded*.976,faded*.922]))
        if last:
            for k in range(len(row)-1):
                wrap.face(last[k],last[k+1],row[k],out)
                wrap.face(row[k],last[k+1],row[k+1],out)
        last=row
    # Tucked end, just below the final fold. The former underside is cooler
    # than the outside and only a thumb-length of the tail is left showing.
    last=None
    for i in range(12):
        t=i/11.; row=[]
        for u in (-1.,-.65,0.,.67,1.):
            a=.16+.1*TAU+.09*math.sin(t*math.pi)+u*.23*(1.-.27*t)
            y=.407-.056*t+.0035*u
            p,w,out=point(a,y,.016+.009*math.sin(t*math.pi)+.0015*(1-u*u))
            tint=.78+.12*(1-t)+.035*math.cos(u*3.3)
            row.append(wrap.point(p,w,[(u+1)*.23,t*.58],[tint*.97,tint*.95,tint*.88]))
        if last:
            for k in range(4):
                wrap.face(last[k],last[k+1],row[k],out)
                wrap.face(row[k],last[k+1],row[k+1],out)
        last=row
    u,v=np.mgrid[:96,:96]
    noise2=np.random.default_rng(534).normal(0,2.6,(96,96))
    linen=178+7*np.cos(u*TAU/4)+9*np.sin(v*TAU/6)+noise2
    Image.fromarray(np.uint8(np.clip(linen[...,None]*V([1.04,.999,.888]),0,255))).save(tmp/'linen.png')
    return wrap.encode(),point(0.,.333,.016)[0]


def groom(parts):
    out=NewCloth(); rng=np.random.default_rng(1861)
    for key,pp,normals,ww in parts:
        if key not in ('Main','Muzzle','Main_Dark','Hair'):continue
        center=pp.mean(axis=1)
        for group in (['crest','tail'] if key=='Hair' else ['whisker']):
            x,y,z=center.T
            if group=='crest':
                ok=(y>1.30)&(z>.10)&(abs(x)>.018); count=84
            elif group=='tail':
                ok=(z<-.70)&(y>.59)&(y<1.40); count=62
            else:
                ok=(z>1.285)&(y<1.72)&(y>1.43)&(abs(x)>.045);count=35 if key=='Muzzle' else 28
            indices=np.flatnonzero(ok)
            if not len(indices):continue
            area=np.linalg.norm(np.cross(pp[indices,1]-pp[indices,0],pp[indices,2]-pp[indices,0]),axis=1)
            for i in rng.choice(indices,count,p=area/area.sum()):
                b,c=rng.random(2)
                if b+c>1:b,c=1-b,1-c
                bary=V([1-b-c,b,c]); p=bary@pp[i]; w=bary@ww[i]; n=unit(bary@normals[i])
                if group=='whisker':
                    if n[1]>.58 or abs(n[0])<.31:continue
                    direction=unit(n*.65+[0,-.65,.13]);length=rng.uniform(.010,.025)
                    width=rng.uniform(.00045,.00082); tip=.0001
                    tint=V([.57,.52,.45])*rng.uniform(.83,1.12)
                else:
                    direction=unit([np.sign(p[0])*rng.uniform(.06,.25),-1.,(-.34 if group=='crest' else .07)])
                    if group=='crest' and p[2]>1.04: direction[2]=.32
                    length=rng.uniform(.041,.103) if group=='crest' else rng.uniform(.056,.13)
                    width=rng.uniform(.0020,.0052); tip=.0003
                    tint=V([.21,.168,.132])*rng.uniform(.75,1.65)
                side=unit(np.cross(direction,n))
                if np.linalg.norm(side)<.1:continue
                old=None
                for s in (0.,.42,.78,1.):
                    pos=p+n*(.0009+math.sin(math.pi*s)*length*.115)+direction*s*length
                    radius=width*(1-s)**.74+tip
                    row=[]
                    for j in range(3):
                        a=j*TAU/3; off=(side*math.cos(a)+n*.45*math.sin(a))*radius
                        row.append(out.point(pos+off,w,[0,0],np.clip(tint*(1+.08*s),0,1)))
                    if old:
                        for j in range(3):
                            k=(j+1)%3
                            normal=unit(V(out.p[old[j]])+out.p[old[k]]-2*(p+direction*length*previous))
                            out.face(old[j],old[k],row[j],normal);out.face(row[j],old[k],row[k],normal)
                    old=row;previous=s
    return out.encode()


def main():
    h=Horse()
    body=h.coat()
    with tempfile.TemporaryDirectory(prefix='brams-mare-') as directory:
        tmp=Path(directory)
        parts=paint_atlas(body,tmp)
        lids=fit_eyes(h,body,parts,tmp)
        parts['Guard hairs and mane ends']=groom(body)
        wrap,leg=dressing(h,tmp)
        def nearest(kind,goal):
            p=next(p for key,p,n,w in body if key==kind).reshape(-1,3)
            return p[np.argmin(np.linalg.norm(p-goal,axis=1))]
        # Track the actual highest skinned tip, using the donor's named ear joint.
        ear_index=h.names.index('Ear4.L')
        ear_points=np.concatenate([p[w[:, :, ear_index]>.70] for key,p,n,w in body if key in ('Main','Main_Light')])
        ear=ear_points[ear_points[:,1].argmax()]
        targets={'NearEar':['Ear4.L',ear.tolist()], 'Muzzle':['Head',nearest('Muzzle',[.054,1.48,1.52]).tolist()],
                 'NearShoulder':['Torso3',nearest('Main',[.26,1.20,.50]).tolist()],
                 'DressedLeg':['FrontLowerLeg.L',leg.tolist()],
                 'NearEye':['Head',nearest('Eye_Black',[.125,1.738,1.314]).tolist()]}
        model={'names':h.names,'parents':h.parents,'rest':h.rest.tolist(),'parts':parts,'lids':lids,'wrap':wrap,'tack':make_tack(h,body,NewCloth,unit),'markers':targets}
        (tmp/'horse.json').write_text(json.dumps(model,separators=(',',':')))
        subprocess.run(['godot','--headless','--audio-driver','Dummy','--path',str(PROJECT),
                        '--script',str(HERE/'bake_mare.gd'),'--',str(tmp)],check=True)


if __name__=='__main__':
    main()
