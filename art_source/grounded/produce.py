"""Create reversible Blender masters from the deployed bind surfaces.
Blender 5.2 --background --factory-startup --python produce.py -- C01 [...]
AO_STUDIO contains the captured native arrays and atlases on the work drive.
"""
from pathlib import Path
import os, sys, json
import bpy
import numpy as np
from mathutils import Vector, kdtree
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bind_body import Body, unit
from loom import Fitting

work=Path(os.environ['AO_STUDIO'])
base=work/'bakes'
base.mkdir(exist_ok=True)
out=work/'masters'
out.mkdir(exist_ok=True)

def xyz(p):
    return np.asarray(p)[...,[0,2,1]]*[1,-1,1]

def armature(b):
    rig=bpy.data.armatures.new("Bind landmarks")
    node=bpy.data.objects.new("Articulation | "+b.id,rig)
    bpy.context.scene.collection.objects.link(node)
    node.show_in_front=True
    node.hide_render=True
    rig.display_type='STICK'
    bpy.context.view_layer.objects.active=node
    order=sorted(b.rig['bones'],key=lambda k:b.rig['bones'][k][0])
    bpy.ops.object.mode_set(mode="EDIT")
    for k in order:
        row=b.rig["bones"][k]
        bone=rig.edit_bones.new(k)
        bone.head=Vector(xyz(row[2:]))
        child=next((o for o in order if b.rig['bones'][o][1]==row[0]),None)
        tail=Vector(xyz(b.skeleton[child])) if child else bone.head+Vector((0,0,.014))
        bone.tail=tail if (tail-bone.head).length>.002 else bone.head+Vector((0,0,.014))
        if row[1]>=0:bone.parent=rig.edit_bones[order[row[1]]]
    bpy.ops.object.mode_set(mode='OBJECT')
    node.hide_set(True)
    return node

def shader(name,uv_tex,vertex,kind):
    material=bpy.data.materials.new(name)
    material.use_nodes=True
    nt=material.node_tree
    shader=nt.nodes.get('Principled BSDF')
    shader.inputs['Roughness'].default_value={"metal":.46,"hair":.61,"horn":.51,"leather":.66}.get(kind,.84)
    if kind=="metal":shader.inputs['Metallic'].default_value=.66
    tex=None
    if uv_tex:
        file=work/'atlases'/(Path(uv_tex).stem+'.png')
        texnode=nt.nodes.new('ShaderNodeTexImage')
        texnode.location=(-740,320)
        img=bpy.data.images.load(str(file),check_existing=True)
        if not img.packed_file:img.pack()
        texnode.image=img
        tex=texnode.outputs[0]
    if vertex:
        color=nt.nodes.new('ShaderNodeVertexColor')
        color.layer_name='Finish'
        color.location=(-720,-120)
        if tex is not None:
            mix=nt.nodes.new('ShaderNodeMixRGB')
            mix.location=(-280,120)
            mix.blend_type='MULTIPLY'
            mix.inputs[0].default_value=1
            nt.links.new(tex,mix.inputs[1])
            nt.links.new(color.outputs['Color'],mix.inputs[2])
            tex=mix.outputs['Color']
        else:tex=color.outputs['Color']
    if tex is not None:nt.links.new(tex,shader.inputs['Base Color'])
    else:shader.inputs['Base Color'].default_value=(.32,.22,.16,1)
    return material

def sculpt(collection,arm,name,coords,tri,bind,bones,weights,uv,tint,mat,source=None,record=""):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(xyz(source if source is not None else coords).tolist(),[],tri.tolist())
    mesh.update()
    mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype='?'))
    obj=bpy.data.objects.new(name,mesh)
    collection.objects.link(obj)
    obj["source"]=record
    if source is not None and not np.array_equal(coords,source):
        obj.shape_key_add(name='Shipped')
        key=obj.shape_key_add(name='Silhouette and planes')
        key.data.foreach_set('co',np.ascontiguousarray(xyz(coords),np.float32).ravel())
        key.value=1
    if tint is not None:
        channel=mesh.color_attributes.new("Finish","BYTE_COLOR","POINT")
        color=np.ones((len(coords),4),np.float32)
        color[:,:3]=np.clip(tint[:,:3],0,1)
        channel.data.foreach_set("color_srgb",color.ravel())
    if uv is not None:
        target=mesh.uv_layers.new(name='Atlas')
        v=uv[tri.ravel()].astype(np.float32)
        v[:,1]=1-v[:,1]
        target.uv.foreach_set('vector',v.ravel())
    mesh.materials.append(mat)
    if len(bind):
        # Preserve all native weights including partially blended facial controls.
        groups=[obj.vertex_groups.new(name=k) for k in bind]
        i,j=np.where(weights>1e-5)
        for row,col,k,w in zip(i.tolist(),j.tolist(),bones[i,j].tolist(),weights[i,j].tolist()):
            groups[k].add((row,),w,'REPLACE')
        obj.modifiers.new("Pose landmarks","ARMATURE").object=arm
    return obj

def write_layers(b,arm,layers,collection):
    trees={}
    export={}
    for layer in layers:
        if len(layer.v)==0:continue
        v=layer.array()
        group=getattr(layer,'target','torso')
        basis=b.parts[getattr(layer,'basis',0)]
        assert basis.bind, (b.id,basis.name)
        if 'near' in layer.bind and basis not in trees:
            kd=kdtree.KDTree(basis.n)
            for idx,pos in enumerate(basis.v):kd.insert(pos,idx)
            kd.balance()
            trees[basis]=kd
        bones=np.zeros((len(v),4),dtype='<i4')
        weights=np.zeros((len(v),4),dtype='<f4')
        for i,k in enumerate(layer.bind):
            if k=='near':
                _,idx,_=trees[basis].find(v[i])
                bones[i]=basis.bones[idx,:4]
                weights[i]=basis.weights[idx,:4]
            elif isinstance(k,str):
                bones[i,0]=basis.bind.index(k)
                weights[i,0]=1
            else:
                for j,(name,w) in enumerate(sorted(k.items(),key=lambda item:-item[1])[:4]):
                    if w>0:
                        bones[i,j]=basis.bind.index(name)
                        weights[i,j]=w
        w=weights.sum(1)
        assert (w>0).all(),layer.name
        weights/=w[:,None]
        tri=np.asarray(layer.t,dtype='<i4')
        tint=np.asarray(layer.c)
        uv=np.asarray(layer.uv,dtype='<f4')
        material=shader(layer.name,None,True,layer.kind)
        obj=sculpt(collection,arm,layer.name,v,tri,basis.bind,bones,weights,uv,tint,material,record=group)
        nrm=np.empty(len(v)*3,np.float32)
        obj.data.vertices.foreach_get('normal',nrm)
        nrm=nrm.reshape(-1,3)[:,[0,2,1]]*[1,1,-1]
        assert np.isfinite(nrm).all()
        bad=np.linalg.norm(nrm,axis=1)<.1
        nrm[bad]=[0,0,1]
        # Accumulate layers using the same fabric response into one draw.
        parts=export.setdefault(group,{}).setdefault(layer.kind,[])
        parts.append((v,nrm,uv,np.clip(tint,0,1),bones,weights,tri[:,::-1]))
    info={}
    with (base/(b.id+'.bind')).open('wb') as sink:
        for kind,treatments in export.items():
            desc=[]
            for key,parts in treatments.items():
                counts=[]
                for i,values in enumerate(zip(*parts)):
                    if i==6:
                        start=0
                        for p,a in zip(parts,values):
                            a+=start
                            start+=len(p[0])
                    a=np.concatenate(values)
                    if i==3:a=np.column_stack([a,np.ones(len(a))])
                    payload=a.astype('<i4' if i in (4,6) else '<f4').tobytes()
                    counts.append(len(payload))
                    sink.write(payload)
                desc.append([key,counts])
            info[kind]=desc
    (base/(b.id+'.json')).write_text(json.dumps(info),encoding='utf8')
    print(b.id,'inlay cost',sum(len(p.v) for p in layers),'vertices',sum(len(p.t) for p in layers),'triangles')

def make(code):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    b=Body(work,code)
    fitting=Fitting(b)
    if code=='C01':
        import anwen
        anwen.design(fitting)
        for layer in fitting.layers[:3]:layer.target='groom'
    elif code=='P01':
        import kael
        kael.design(fitting)
    elif code.startswith('C'):
        import court
        court.design(fitting)
    else:
        import wild
        wild.design(fitting)
    source=bpy.data.collections.new("01 | Shipped topology")
    ornaments=bpy.data.collections.new("02 | Atelier")
    scene=bpy.context.scene
    scene.collection.children.link(source)
    scene.collection.children.link(ornaments)
    arm=armature(b)
    patch={}
    for j,p in enumerate(b.parts):
        mat=shader(p.info.get("material",p.name),p.info.get('texture'),p.info.get('use_color',False),'base')
        mesh=sculpt(source,arm,f"{p.name} {p.idx}",p.v,p.tri[:,::-1],p.bind,p.bones,p.weights,p.uv,p.color,mat,p.orig,p.name)
        if p.name=="Stag":
            for tri in mesh.data.polygons:
                tri.use_smooth=tri.center.z>.736
        if hasattr(p,'refit_skin'):
            sel=p.refit_skin
            patch['index%d'%j]=sel
            patch['bone%d'%j]=p.bones[sel]
            patch['weight%d'%j]=p.weights[sel]
        if not np.array_equal(p.orig,p.v):
            patch['v%d'%j]=p.v
        if p.uv is not None and not np.array_equal(p.orig_uv,p.uv):
            patch['u%d'%j]=p.uv
        if p.color is not None and not np.array_equal(p.color,p.orig_color):
            patch['c%d'%j]=p.color
        if j in getattr(fitting,'hidden',([4] if code=='C01' else [])):
            mesh.hide_render=True
            mesh.hide_set(True)
    np.savez(base/(code+'.npz'),**patch)
    write_layers(b,arm,fitting.layers,ornaments)
    for label,fn in getattr(fitting,'accessories',[]):
        from outfit import dress
        dress(label,fn,globals(),arm,b,ornaments)
    frame=getattr(fitting,'frame',None)
    if code=='C01':frame=((0,1.566,.012),.612)
    if frame is None:
        verts=np.vstack([p.v for p in b.parts])
        lo,hi=verts.min(0),verts.max(0)
        frame=(((lo+hi)*.5).tolist(),max(hi-lo)*1.22)
    lights(scene,frame)
    scene["native"]=code
    scene["note"]="Art master. Shape keys preserve the shipped topology. Bind landmarks illustrate weights. Runtime skins, clips and transforms stay in the prepared scene."
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.render.engine='CYCLES'
    scene.cycles.samples=12
    scene.cycles.max_bounces=3
    scene.cycles.use_denoising=True
    scene.render.resolution_percentage=100
    scene.render.resolution_x=520
    scene.render.resolution_y=570
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.overlay.show_extras=False
            space.overlay.show_relationship_lines=False
            space.region_3d.view_perspective='CAMERA'
            space.shading.color_type='TEXTURE'
    scene.render.filepath=str(work/'evidence'/('blender-'+code+'.png'))
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(code+'.blend')),compress=True,relative_remap=True)
    if os.environ.get('AO_RENDER')=='1':
        bpy.ops.render.render(write_still=True)

def lights(scene,frame):
    aim,size=frame
    focus=Vector(xyz(aim))
    world=bpy.data.worlds.new("Neutral bounce")
    scene.world=world
    world.use_nodes=True
    bg=world.node_tree.nodes.get('Background')
    bg.inputs[0].default_value=(.24,.25,.28,1)
    bg.inputs[1].default_value=.8
    for i,(pos,color,w) in enumerate([((-2,-2,2.5),(1.,.84,.72),163),((2,-1.3,.6),(.66,.8,1.),56),((1,1.4,1.6),(.85,.91,1.),221)]):
        light=bpy.data.lights.new('Studio '+str(i),'AREA')
        light.energy=w*size*size
        light.size=size*1.8
        light.color=color
        obj=bpy.data.objects.new(light.name,light)
        obj.location=focus+Vector(pos)*size
        obj.rotation_euler=(focus-obj.location).to_track_quat('-Z','Y').to_euler()
        scene.collection.objects.link(obj)
    camera=bpy.data.cameras.new("Portrait")
    camera.lens=87
    node=bpy.data.objects.new('Portrait',camera)
    node.location=focus+Vector((.91,-2.47,.083))*size
    node.rotation_euler=(focus-node.location).to_track_quat('-Z','Y').to_euler()
    scene.collection.objects.link(node)
    scene.camera=node

for code in sys.argv[sys.argv.index('--')+1:]:
    make(code)
