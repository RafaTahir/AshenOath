"""Return the sculpt edits to the retained binary scenes without a reimport.
Retain the skeleton, animation and material slots. Refit the marked hem and shawl weights only. Fail closed on any mismatch.
Run on the pinned input checkout from the Godot project directory.
"""
from pathlib import Path as P
import hashlib, json, os, re, struct, sys, subprocess
import numpy as np
here=P(__file__).resolve().parent
sys.path[:0]=[str(here),str(here.parent/'cast_portrait_fit')]
from fit import unpack, repack, oct_encode, carry_portrait
from bind_body import Body, unit
base=P(os.environ['AO_STUDIO'])
revision='0da9a5826823230be7099c6d1155dd3390dead7b'
project=P.cwd()
root=project.parents[1]

def load(p):return json.loads(P(p).read_bytes())
def digest(data):return hashlib.sha256(data).hexdigest()
def save(p,data):
    p.parent.mkdir(exist_ok=True,parents=True)
    p.write_bytes(data)

def original(path,expect=None):
    dest=base/'inputs'/path
    if not dest.is_file():
        name=(project/path).relative_to(root).as_posix()
        if expect and path.is_file() and digest(path.read_bytes())==expect:
            result=path.read_bytes()
        else:
            result=subprocess.check_output(['git','-C',str(root),'show',revision+':'+name])
        save(dest,result)
    result=dest.read_bytes()
    if expect:assert digest(result)==expect,path
    return result

def arrays(data,key):
    for tag in re.finditer(key+b"\0\x1f\0\0\0",data):
        n=struct.unpack_from("<I",data,tag.end())[0]
        start=tag.end()+4
        yield memoryview(data)[start:start+n]

def change_frame(p,frames):
    # Rotate the original split normals and imported tangent frames by the
    # change of the geometric normal. Preserve hard edges and handedness.
    def field(v):
        a,b,c=v[p.tri].transpose(1,0,2)
        group,ind=np.unique(p.orig,axis=0,return_inverse=True)
        n=np.zeros_like(group)
        np.add.at(n,ind.ravel()[p.tri.ravel()],np.repeat(unit(np.cross(c-a,b-a)),3,axis=0))
        return unit(n)[ind.ravel()]
    prev,now=field(p.orig),field(p.v)
    if p.name=="Stag":
        # The old deer uses one split normal per face corner even over the
        # unbroken ribs. Weld only the *lighting field*. The UVs, skin indices,
        # hoof edges, antler node and silhouette topology keep their seams.
        group,ind=np.unique(np.round(p.orig,5),axis=0,return_inverse=True)
        ind=ind.ravel()
        a,b,c=p.v[p.tri].transpose(1,0,2)
        n=np.zeros_like(group)
        np.add.at(n,ind[p.tri.ravel()],np.repeat(unit(np.cross(c-a,b-a)),3,axis=0))
        target=unit(n)[ind]
        norm=unit(p.norm)
        dot=(target*norm).sum(1)
        sel=(p.orig[:,1]>.736)&(dot>.38)
        prev[sel]=norm[sel]
        now[sel]=unit(target[sel]*.93+.07*norm[sel])
    dot=(prev*now).sum(1)
    sel=(dot>.08)&(dot<.999997)
    normal=unit(p.norm[sel])
    arc=np.cross(prev[sel],now[sel])
    def rotate(v):
        delta=np.cross(arc,v)
        return unit(v+delta+np.cross(arc,delta)/(1+dot[sel,None]))
    frames[sel,:2]=oct_encode(rotate(normal))
    tex=frames[sel,2:].astype(float)/32767.5-1
    sign=np.where(tex[:,1]>=0,1,-1)
    tex[:,1]=np.abs(tex[:,1])*2-1
    z=1-np.abs(tex).sum(1)
    xy=tex-np.sign(tex)*np.maximum(0,-z[:,None])
    t=rotate(unit(np.column_stack([xy,z])))
    encoded=oct_encode(t)
    encoded[:,1]=32768+sign*(encoded[:,1]//2)
    frames[sel,2:]=encoded

def refit_hem(payload,p,edits,j):
    sel=edits['index%d'%j]
    allowed={'Anwen_Review_body':0, 'C03_MotionFittedAssembly':3, 'C11_MotionFittedAssembly':3}
    assert p.name in allowed and allowed[p.name]==j==p.idx
    if j==3:assert len(sel)==156
    raw=list(arrays(payload,b'skin_data'))[j]
    assert len(raw)==p.n*16
    skin=np.frombuffer(raw,'<8H')
    assert np.array_equal(skin[:,:4],p.bones)
    assert np.allclose(skin[:,4:]/65535,p.weights,atol=.00002)
    names=edits['bone%d'%j]
    weights=edits['weight%d'%j]
    assert np.isfinite(weights).all() and np.allclose(weights.sum(1),1,atol=1e-5)
    assert np.min(names)>=0 and np.max(names)<len(p.bind)
    encoded=np.floor(weights*65535).astype(np.int32)
    encoded[:,0]+=65535-encoded.sum(1)
    assert np.all((encoded>=0)&(encoded<=65535))
    skin[sel,:4]=names
    skin[sel,4:]=encoded

def surface(data,p):
    vertices=list(arrays(data,b'vertex_data'))
    attrs=list(arrays(data,b'attribute_data'))
    matches=[j for j,v in enumerate(vertices) if len(v)==20*p.n and np.allclose(np.frombuffer(v,"<3f",p.n),p.orig,atol=2.e-6)]
    if not matches:
        raise RuntimeError((p.name,p.n,[len(v) for v in vertices]))
    j=matches[0]
    pos=np.frombuffer(vertices[j],"<3f",p.n)
    if not np.array_equal(p.v,p.orig):
        assert np.isfinite(p.v).all()
        pos[:]=p.v
        frames=np.frombuffer(vertices[j],"<4H",p.n,p.n*12)
        change_frame(p,frames)
    if p.uv is not None and not np.array_equal(p.orig_uv,p.uv):
        attr=attrs[j]
        step=len(attr)//p.n
        uv=np.ndarray((p.n,2),'<f4',attr,4 if p.color is not None else 0,(step,4))
        assert np.allclose(uv,p.orig_uv,atol=1.e-6)
        uv[:]=p.uv
    if p.color is not None and not np.array_equal(p.color,p.orig_color):
        attr=attrs[j]
        step=len(attr)//p.n
        assert step>=4 and len(attr)==step*p.n
        rgba=np.ndarray((p.n,4),"u1",attr,0,(step,1))
        assert abs(rgba-p.orig_color*255.).max()<=1.01
        rgba[:,:3]=np.clip(np.rint(p.color[:,:3]*255),0,255).astype('u1')

def transfer(data,b,posed):
    # Apply only relative changes. A burn, a wound and each posed transform
    # already in the story variant are independent of a portrait correction.
    from fit import Surface
    for j,p in enumerate(b.parts[:2] if posed else b.parts):
        slot=Surface(data,j,posed)
        assert len(slot.v)==len(p.v)
        moved=np.any(p.v!=p.orig,axis=1)
        if moved.any():
            assert np.allclose(p.uv[moved],slot.uv[moved],atol=1.e-6)
            delta=p.v-p.orig
            # The forge apron variant had its own, earlier fitting pass.
            # The new hand-fitted panel supersedes that offset, not its UV
            # map, material, weights, working tools or story alterations.
            if not posed and b.id=='C04' and j==1:
                delta=p.v-slot.v
            if posed:
                sel=(p.orig[:,1]>1.56)&(p.orig[:,2]>.018)
                if sel.sum()<8:sel=np.ones(len(slot.v),bool)
                x=p.orig[sel].astype(float)
                y=slot.v[sel].astype(float)
                a,c=x.mean(0),y.mean(0)
                u,s,v=np.linalg.svd((x-a).T@(y-c))
                rotate=u@v
                scale=s.sum()/np.square(x-a).sum()
                assert np.linalg.det(rotate)>.98 and np.quantile(np.linalg.norm((x-a)@rotate*scale+c-y,axis=1),.95)<.019
                delta=delta@rotate*scale
            slot.v[moved]+=delta[moved]
            slot.normals(moved)
        if p.color is not None:
            change=p.color[:,:3]/np.maximum(1./255,p.orig_color[:,:3])
            slot.tint[:,:3]=np.rint(np.minimum(255,slot.tint[:,:3]*change)).astype('u1')

def apply(code):
    b=Body(base,code)
    rows=load(base/'catalog.json')
    path=P(rows[code]['prepared'][6:])
    src=original(path,rows[code]['original_sha256'])
    payload=bytearray(unpack(src)[0])
    with np.load(base/'bakes'/(code+'.npz')) as edits:
        for j,p in enumerate(b.parts):
            if 'index%d'%j in edits: refit_hem(payload,p,edits,j)
            if 'v%d'%j not in edits and 'c%d'%j not in edits and 'u%d'%j not in edits:continue
            if 'v%d'%j in edits:p.v=edits['v%d'%j]
            if 'c%d'%j in edits:p.color=edits['c%d'%j]
            if 'u%d'%j in edits:p.uv=edits['u%d'%j]
            surface(payload,p)
    out=base/'patch'
    result=repack(src,payload)
    save(out/path,result)
    print(code,"base cost change",len(result)-len(src),"bytes",path.name)
    profiles=load(here.parent/'cast_portrait_fit'/'originals.json')
    for name,r in profiles.get(code,{}).get('variants',{}).items():
        prior=original(P(name))
        # Bera's supper visit uses Elna's posed mesh and a portable
        # textile. Carry the body over the restored thread, in that order.
        if name=='assets/narrative_props/greyfen/bera_at_nessas.res':
            from restore_story_grain import restore
            restore('greyfen/bera_at_nessas.res',['thread'])
            prior=(out/name).read_bytes()
        variant=bytearray(unpack(prior)[0])
        transfer(variant,b,r['posed'])
        save(out/name,repack(prior,variant))

if __name__=='__main__':
    for identity in sys.argv[1:]:apply(identity)
