"""Blend-key transfer for retained fitted layers. Keep the original skin,
materials, UV maps and story metadata in Godot. Blender edits a copy.
"""
from pathlib import Path
import json
import numpy as np
from loom import srgb,unit

def normals(v,t):
    n=np.zeros_like(v)
    a,b,c=v[t].transpose(1,0,2)
    np.add.at(n,t.ravel(),np.repeat(unit(np.cross(c-a,b-a)),3,axis=0))
    return unit(n)

def panels(work,name):
    info=json.loads((work/'out'/(name+'.json')).read_bytes())
    assert info['relative']
    with (work/'out'/(name+'.bin')).open('rb') as f:
        for src in info['surfaces']:
            def read(n,dtype,width):
                if not n:return None
                return np.frombuffer(f.read(n),dtype).reshape(-1,width).copy()
            v,n,uv,c,j,w,t=[read(size,('<i4' if i in (4,6) else '<f4'),stride) for i,(size,stride) in enumerate(zip(src['arrays'],[3,3,2,4,4,4,3]))]
            if t is None:t=np.arange(len(v)).reshape(-1,3)
            poses={k:read(size,'<f4',3) for k,size in zip(info['keys'],src['morphs'])}
            if c is None:c=np.ones((len(v),4))
            c[:,:3]*=srgb(src['color'])
            yield src['name'],v,n,uv,c,j,w,t,poses

def dress(name,style,ctx,arm,b,shelf):
    work=ctx['work']
    with (work/'bakes'/(name+'.bind')).open('wb') as file:
        def emit(a):file.write(np.ascontiguousarray(a,dtype='<f4').tobytes())
        for label,original,normal,uv,c,j,w,t,poses in panels(work,name):
            v=style(original.copy(),label,uv,b,j,w)
            n=normals(v,t)
            # Recalculate the delta normal against the new fold. Zeroed areas
            # remain identical for all poses and compress cleanly.
            n=np.where((np.linalg.norm(n,axis=1)>.04)[:,None],n,normal)
            emit(v);emit(n)
            file.write(j.astype("<i4").tobytes());emit(w)
            mat=ctx['shader'](label,None,True,'hair' if 'hair' in name else 'cloth')
            obj=ctx['sculpt'](shelf,arm,label,v,t[:,::-1],b.bind,j,w,uv,c,mat,original,record=name)
            if name=='senn_shaving_nick':
                # Runtime applies a state-driven translucent stain to this
                # otherwise white mask. It is off for the neutral portrait.
                obj.hide_render=True
                obj.hide_set(True)
            if obj.data.shape_keys is None:obj.shape_key_add(name='Rest')
            # Use the fitted coordinates as the relative key for the original
            # poses. A neutral shape key can be disabled to inspect prior art.
            rest=obj.data.shape_keys.key_blocks[-1]
            for key,delta in poses.items():
                shaped=v+delta
                change=normals(shaped,t)-n
                change[np.linalg.norm(change,axis=1)<.00045]=0
                emit(delta);emit(change)
                k=obj.shape_key_add(name=key)
                k.relative_key=rest
                k.data.foreach_set('co',np.ascontiguousarray(ctx['xyz'](shaped),np.float32).ravel())
