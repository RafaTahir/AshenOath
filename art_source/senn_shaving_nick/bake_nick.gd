extends SceneTree
## Copy only actual C07 chin triangles, retaining their native bone indices.
const SOURCE := "res://assets_external/characters_prepared/characters/059afcf524f89e085d260a6e.scn"
const TARGET := "res://assets/characters/senn_shaving_nick.res"

var anchor := {}
var origin := Vector2.ZERO
var extent := Vector2.ONE
var nick := Vector2.ZERO


func _initialize() -> void:
	var directory := OS.get_cmdline_user_args()[0]
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("contact.json")))
	origin = Vector2(spec.origin[0],spec.origin[1])
	extent = Vector2(spec.size[0],spec.size[1])
	nick = Vector2(spec.chin[0],spec.chin[1])
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("C07_MotionFittedAssembly",true,false) as MeshInstance3D
	var original := body.mesh as ArrayMesh
	var head := original.surface_find_by_name("Captain_Senn_C07_PrivateAnatomyAtlas")
	var hand := original.surface_find_by_name("Captain_Senn_MI_Regular_Male")
	if head<0 or hand<0:
		push_error("Senn's own facial and bare right-finger surfaces are required.")
		actor.free()
		quit(1)
		return
	var geometry := _chin(body,original.surface_get_arrays(head))
	var index_point := Vector3(spec.index[0],spec.index[1],spec.index[2])
	var hand_mark := _index_pad(body,original.surface_get_arrays(hand),index_point)
	if geometry==null or anchor.is_empty() or hand_mark.is_empty():
		push_error("The original C07 right finger and jaw contacts could not be fitted.")
		actor.free()
		quit(1)
		return
	var image := Image.load_from_file(directory.path_join("chin.png"))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_back, depth_draw_never;
uniform sampler2D passes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float fresh : hint_range(0.0, 1.0) = 0.0;
void fragment(){
	if (any(lessThan(UV, vec2(0.0))) || any(greaterThan(UV, vec2(1.0)))) { discard; }
	vec2 coords=vec2(UV.x,.5*UV.y);
	vec4 a=texture(passes,coords);
	vec4 b=texture(passes,coords+vec2(0.0,.5));
	vec4 coat=mix(a,b,fresh);
	if(coat.a<.004) { discard; }
	ALBEDO=coat.rgb;
	ALPHA=coat.a;
	ROUGHNESS=.79-.14*fresh*max(0.,b.a-a.a);
	SPECULAR=.24;
}"""
	var finish := ShaderMaterial.new()
	finish.resource_name = "Senn's razor pass and settled nick"
	finish.shader = shader
	finish.set_shader_parameter("passes",texture)
	geometry.surface_set_material(0,finish)
	geometry.resource_name = "Captain Senn, shaved around the old nick"
	geometry.set_meta("chin",anchor)
	geometry.set_meta("right_index_pad",hand_mark)
	var result := ResourceSaver.save(geometry,TARGET,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK:
		print("Cooked C07 chin ",anchor.point," normal ",anchor.normal," on ",anchor.binds,
			". Index pulp ",hand_mark.point," normal ",hand_mark.normal," on ",hand_mark.binds,".")
	else: push_error(error_string(result))
	actor.free()
	quit(result)


func _record(body: MeshInstance3D, data: Array, ids: PackedInt32Array, bary: PackedFloat32Array) -> Dictionary:
	var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var slots: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var stride := slots.size()/pts.size()
	var point := Vector3.ZERO
	var normal := Vector3.ZERO
	var samples: Array[Dictionary] = []
	var binds := {}
	var skeleton := body.get_node(body.skeleton) as Skeleton3D
	for corner in ids.size():
		var vertex := ids[corner]
		point += pts[vertex]*bary[corner]
		normal += ns[vertex]*bary[corner]
		for j in stride:
			var idx := vertex*stride+j
			var weight := ws[idx]*bary[corner]
			if weight <= .000001: continue
			var bind := slots[idx]
			var joint := body.skin.get_bind_name(bind)
			if joint == &"": joint = skeleton.get_bone_name(body.skin.get_bind_bone(bind))
			samples.append({"bone":joint,"point":pts[vertex],"normal":ns[vertex],"weight":weight})
			binds[joint] = float(binds.get(joint,0.))+weight
	return {"point":point,"normal":normal.normalized(),"binds":binds,"samples":samples}


func _index_pad(body: MeshInstance3D, data: Array, wanted: Vector3) -> Dictionary:
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var nearest := -1
	var best := .001*.001
	for i in p.size():
		var d := p[i].distance_squared_to(wanted)
		if d<best:
			best = d
			nearest = i
	if nearest<0: return {}
	return _record(body,data,PackedInt32Array([nearest]),PackedFloat32Array([1.]))


func _chin(body: MeshInstance3D, data: Array) -> ArrayMesh:
	var source: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var triangles: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var src_bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var src_weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var stride := src_bones.size()/source.size()
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var faces := PackedInt32Array()
	var remap := {}
	var region := Rect2(origin-extent*.5,extent)
	for index in range(0,triangles.size(),3):
		var ids := PackedInt32Array([triangles[index],triangles[index+1],triangles[index+2]])
		var a := source[ids[0]]
		var b := source[ids[1]]
		var c := source[ids[2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if not region.intersects(Rect2(Vector2(lo.x,lo.y),Vector2(hi.x-lo.x,hi.y-lo.y)),true) or hi.z<.051: continue
		if (normals[ids[0]]+normals[ids[1]]+normals[ids[2]]).z < .40: continue
		for v in ids:
			if not remap.has(v):
				remap[v] = p.size()
				# A tenth of a millimetre separates the film from the source face.
				p.append(source[v]+normals[v]*.000115)
				n.append(normals[v])
				uv.append(Vector2(.5+(source[v].x-origin.x)/extent.x,.5-(source[v].y-origin.y)/extent.y))
				for j in stride:
					bones.append(src_bones[v*stride+j])
					weights.append(src_weights[v*stride+j])
			faces.append(remap[v])
		var ab := Vector2(b.x-a.x,b.y-a.y)
		var ac := Vector2(c.x-a.x,c.y-a.y)
		var offset := nick-Vector2(a.x,a.y)
		var det := ab.cross(ac)
		if absf(det)<.0000000001: continue
		var v := offset.cross(ac)/det
		var w := ab.cross(offset)/det
		if minf(1.-v-w,minf(v,w))<0.: continue
		var hit := a*(1.-v-w)+b*v+c*w
		if anchor.is_empty() or hit.z>Vector3(anchor.point).z:
			anchor = _record(body,data,ids,PackedFloat32Array([1.-v-w,v,w]))
	if faces.is_empty(): return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride==8 else 0)
	mesh.surface_set_name(0,"ShavedChin")
	return mesh
