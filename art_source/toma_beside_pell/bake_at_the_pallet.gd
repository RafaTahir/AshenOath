extends SceneTree

const C06 := "farmer_toma|res://assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb"
const HAIR := "res://assets/characters/toma_field_forelock.res"
const COMPLEXION := "res://scripts/views/toma_field_complexion.gd"
const DST := "res://assets/narrative_props/greyfen/toma_beside_pell.scn"
var mesh:=ArrayMesh.new()
var frames: Array[Array]=[]
var paints: Dictionary={}
var images: Dictionary={}
var bounds:=AABB()
var have_bounds:=false

func _initialize() -> void:
	var doc: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var cast: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node=(load(cast[C06].path) as PackedScene).instantiate()
	var body:=actor.find_child("C06_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null:
		actor.free()
		quit(ERR_INVALID_DATA)
		return
	preload(COMPLEXION).attach(actor)
	var hair:=load(HAIR) as ArrayMesh
	for phase in ["standing","stopped"]:
		var row: Dictionary=doc.poses[phase]
		var fitted: Array[Transform3D]=[]
		for j in body.skin.get_bind_count():
			var key:=String(body.skin.get_bind_name(j))
			if not row.has(key):
				push_error("Toma's original C06 binding is missing: "+key)
				actor.free()
				quit(ERR_INVALID_DATA)
				return
			var b: Array=row[key]
			fitted.append(Transform3D(Basis(Vector3(b[0],b[3],b[6]),Vector3(b[1],b[4],b[7]),Vector3(b[2],b[5],b[8])),Vector3(b[9],b[10],b[11])))
		frames.append(fitted)
	mesh.resource_name="Toma keeps watch beside Pell"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("HandStops")
	for i in body.mesh.get_surface_count():
		_surface(body.mesh,i,body.get_active_material(i))
	for i in hair.get_surface_count():
		_surface(hair,i,hair.surface_get_material(i))
	actor.free()
	mesh.custom_aabb=bounds.grow(.003)
	for key: String in doc.marks:
		var v: Array=doc.marks[key]
		mesh.set_meta(key,Vector3(v[0],v[1],v[2]))
	var parent:=MeshInstance3D.new()
	parent.name="TomaBesidePell"
	parent.mesh=mesh
	var scene:=PackedScene.new()
	var err:=scene.pack(parent)
	if err==OK: err=ResourceSaver.save(scene,DST,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Toma at the fever pallet ",error_string(err)," • eyes ",mesh.get_meta("eyes_standing")," • resting finger ",mesh.get_meta("index_standing")," • stopped finger ",mesh.get_meta("index_stopped")," • forehead ",mesh.get_meta("pell_forehead"))
	parent.free()
	quit(err)

func _surface(from: ArrayMesh, slot: int, paint: BaseMaterial3D) -> void:
	var data:=from.surface_get_arrays(slot)
	var pv: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var pn: PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array=data[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var stride:=int(ids.size()/pv.size())
	var tangent: PackedFloat32Array
	if data[Mesh.ARRAY_TANGENT]!=null: tangent=data[Mesh.ARRAY_TANGENT]
	var base:=data.duplicate()
	base[Mesh.ARRAY_BONES]=null
	base[Mesh.ARRAY_WEIGHTS]=null
	var shapes: Array[Array]=[]
	for phase in 2:
		var out:=PackedVector3Array()
		var normals:=PackedVector3Array()
		var tangents:=PackedFloat32Array()
		for j in pv.size():
			var p:=Vector3.ZERO
			var n:=Vector3.ZERO
			var t:=Vector3.ZERO
			var t0:=Vector3.ZERO
			if not tangent.is_empty(): t0=Vector3(tangent[j*4],tangent[j*4+1],tangent[j*4+2])
			var total:=0.
			for k in stride:
				var weight:=ws[j*stride+k]
				if weight<=.000001: continue
				var at: Transform3D=frames[phase][ids[j*stride+k]]
				p+=(at*pv[j])*weight
				n+=(at.basis*pn[j])*weight
				t+=(at.basis*t0)*weight
				total+=weight
			if total>0.: p/=total
			if pv[j].y<.23: p.y=maxf(.0001,p.y)
			out.append(p)
			normals.append(n.normalized())
			if not tangent.is_empty():
				t=t.normalized()
				tangents.append_array(PackedFloat32Array([t.x,t.y,t.z,tangent[j*4+3]]))
			bounds=bounds.expand(p) if have_bounds else AABB(p,Vector3.ZERO)
			have_bounds=true
		var arr: Array=base if phase==0 else []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=out
		arr[Mesh.ARRAY_NORMAL]=normals
		if not tangent.is_empty(): arr[Mesh.ARRAY_TANGENT]=tangents
		if phase==1: shapes.append(arr)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes)
	var index:=mesh.get_surface_count()-1
	mesh.surface_set_name(index,from.surface_get_name(slot))
	if paint!=null: mesh.surface_set_material(index,_finish(paint))

func _finish(source: BaseMaterial3D) -> BaseMaterial3D:
	if paints.has(source): return paints[source]
	var local:=source.duplicate(false) as BaseMaterial3D
	local.albedo_texture=_embed(source.albedo_texture,640,false)
	local.normal_texture=_embed(source.normal_texture,352,true)
	if source is ORMMaterial3D:
		local.orm_texture=_embed(source.orm_texture,352,false)
	elif source is StandardMaterial3D:
		local.roughness_texture=_embed(source.roughness_texture,320,false)
		local.metallic_texture=_embed(source.metallic_texture,256,false)
	paints[source]=local
	return local

func _embed(source: Texture2D, size: int, normal: bool) -> Texture2D:
	if source==null: return null
	var key:="%d/%d" % [source.get_instance_id(),size]
	if images.has(key): return images[key]
	var img:=source.get_image()
	if img==null or img.is_empty(): return source
	if img.is_compressed(): img.decompress()
	var scale:=minf(1.,float(size)/maxi(img.get_width(),img.get_height()))
	img.resize(maxi(1,roundi(img.get_width()*scale)),maxi(1,roundi(img.get_height()*scale)),Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8 if img.detect_alpha()!=Image.ALPHA_NONE else Image.FORMAT_RGB8)
	img.generate_mipmaps(normal)
	var baked:=PortableCompressedTexture2D.new()
	baked.set_keep_compressed_buffer(true)
	baked.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,normal,.90)
	images[key]=baked
	return baked
