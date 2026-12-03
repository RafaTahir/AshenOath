extends SceneTree
## Mesh-space bake of the named C05, the same sleeve and existing household hair band.
const C05 := "elna|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const BAND := "res://assets_external/characters_prepared/opening/elna_linen_band.res"
const PATCH := "res://assets/characters/elna_elbow_patch.res"
const WORKED := "res://assets/characters/elna_worked_hands.res"
const OUT := "res://assets/narrative_props/greyfen/elna_tends_harls_herbs.res"
const STAGES := [&"rest",&"lifted",&"set"]
const FLOOR := -.048
var result := ArrayMesh.new()
var bounds := AABB()
var has_bounds := false
var frames: Array = []
var textures := {}
var corneas := [[],[]]
var skin: Skin

func _initialize() -> void:
	var file := OS.get_cmdline_user_args()[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var donor := (load(actors[C05].path) as PackedScene).instantiate()
	var body := donor.find_child("C05_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null:
		donor.free()
		quit(ERR_INVALID_DATA)
		return
	skin = body.skin
	for stage: StringName in STAGES:
		var transforms: Array[Transform3D] = []
		for i in skin.get_bind_count():
			var a: Array = data.frames[stage][skin.get_bind_name(i)]
			var rotation := Basis(Vector3(a[0],a[3],a[6]),Vector3(a[1],a[4],a[7]),Vector3(a[2],a[5],a[8]))
			transforms.append(Transform3D(rotation,Vector3(a[9],a[10],a[11])))
		frames.append(transforms)
	result.resource_name = "Elna moves a fallen leaf from Harl’s winter herbs"
	result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	result.add_blend_shape(&"LiftLeaf")
	result.add_blend_shape(&"SetAside")
	for i in body.mesh.get_surface_count():
		var material := body.get_active_material(i) as BaseMaterial3D
		if material != null:
			_add(body.mesh,i,material,true,i==2)
	for garment: String in [BAND,PATCH]:
		var mesh := load(garment) as ArrayMesh
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as BaseMaterial3D
			if material != null: _add(mesh,i,material,false,false)
	donor.free()
	result.custom_aabb = bounds.grow(.002)
	for key: String in data.marks:
		var p: Array = data.marks[key]
		result.set_meta(key,Vector3(p[0],p[1],p[2]))
	if not corneas[0].is_empty() and not corneas[1].is_empty():
		for phase in STAGES.size():
			var midpoint := Vector3.ZERO
			for eye: Array in corneas:
				var front := -INF
				for item: Array in eye: front = maxf(front,item[0])
				var sum := Vector3.ZERO
				var count := 0
				for item: Array in eye:
					if item[0] > front-.002:
						sum += item[phase+1]
						count += 1
				midpoint += .5*sum/maxi(count,1)
			result.set_meta("eyes_"+String(STAGES[phase]),midpoint)
	result.set_meta("floor_y",FLOOR)
	result.set_meta("stem_axis",Vector3.RIGHT)
	var error := ResourceSaver.save(result,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Elna at Harl’s grave: ",error_string(error)," ",result.get_surface_count()," surfaces; bounds ",bounds)
	for stage: StringName in STAGES:
		var suffix := "_"+String(stage)
		print(stage," eyes ",result.get_meta("eyes"+suffix)," wrist ",result.get_meta("wrist"+suffix),
				" thumb ",result.get_meta("thumb"+suffix)," index ",result.get_meta("index"+suffix))
	quit(error)


func _add(source: ArrayMesh, index: int, native: BaseMaterial3D, main_body: bool, worked: bool) -> void:
	var source_arrays := source.surface_get_arrays(index)
	var original: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
	var original_normals: PackedVector3Array = source_arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = source_arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = source_arrays[Mesh.ARRAY_WEIGHTS]
	var has_tangent: bool = source_arrays[Mesh.ARRAY_TANGENT] != null and source_arrays[Mesh.ARRAY_TANGENT].size()==original.size()*4
	var stride := int(indices.size()/original.size())
	var base := source_arrays.duplicate()
	base[Mesh.ARRAY_BONES] = null
	base[Mesh.ARRAY_WEIGHTS] = null
	var extra: Array[Array] = []
	for phase in frames.size():
		var coords := PackedVector3Array()
		var normal := PackedVector3Array()
		var tangent := PackedFloat32Array()
		var m: Array = frames[phase]
		for j in original.size():
			var v := Vector3.ZERO
			var n := Vector3.ZERO
			var t := Vector3.ZERO
			var old_t := Vector3.ZERO
			if has_tangent:
				var a: PackedFloat32Array = source_arrays[Mesh.ARRAY_TANGENT]
				old_t = Vector3(a[4*j],a[4*j+1],a[4*j+2])
			var total := 0.
			for k in stride:
				var w := weights[j*stride+k]
				if w <= .000001: continue
				var bone: Transform3D = m[indices[j*stride+k]]
				v += w*(bone*original[j])
				n += w*(bone.basis*original_normals[j])
				t += w*(bone.basis*old_t)
				total += w
			v /= maxf(total,.00001)
			if main_body and original[j].y < 1.03 and v.y < FLOOR+.008:
				# Let the soft hem settle around her two real boot plants.
				var u := clampf((v.y-FLOOR)/.008,0.,1.)
				v.y = FLOOR+.00012*(1.-u)*(1.-u)+.008*(2.*u*u-u*u*u)
			if main_body and original[j].x < -.65 and v.y < FLOOR+.0008:
				# Less than a millimetre of give at the distal skin at set-down.
				v.y=maxf(v.y,FLOOR+.00007)
			coords.append(v)
			normal.append(n.normalized())
			if has_tangent:
				t=t.normalized()
				tangent.append_array(PackedFloat32Array([t.x,t.y,t.z,source_arrays[Mesh.ARRAY_TANGENT][4*j+3]]))
			if has_bounds: bounds=bounds.expand(v)
			else:
				has_bounds=true
				bounds=AABB(v,Vector3.ZERO)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=coords
		arrays[Mesh.ARRAY_NORMAL]=normal
		if has_tangent: arrays[Mesh.ARRAY_TANGENT]=tangent
		if phase==0:
			base[Mesh.ARRAY_VERTEX]=coords
			base[Mesh.ARRAY_NORMAL]=normal
			if has_tangent: base[Mesh.ARRAY_TANGENT]=tangent
		else: extra.append(arrays)
	if main_body:
		for j in original.size():
			if original[j].y < 1.59: continue
			for k in stride:
				if weights[j*stride+k] < .79: continue
				var bone_name := skin.get_bind_name(indices[j*stride+k])
				if bone_name not in [&"Face_Eye_R",&"Face_Eye_L"]: continue
				var side := 0 if bone_name==&"Face_Eye_R" else 1
				corneas[side].append([original[j].z,base[Mesh.ARRAY_VERTEX][j],extra[0][Mesh.ARRAY_VERTEX][j],extra[1][Mesh.ARRAY_VERTEX][j]])
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,extra)
	var slot := result.get_surface_count()-1
	result.surface_set_name(slot,source.surface_get_name(index))
	var mat := _surface_material(native,main_body)
	if worked:
		var source_ink := load(WORKED) as ShaderMaterial
		var finish := ShaderMaterial.new()
		var shader := Shader.new()
		shader.code=source_ink.shader.code
		finish.shader=shader
		finish.set_shader_parameter("ink",_embed(source_ink.get_shader_parameter("ink"),512,false))
		mat.next_pass=finish
	result.surface_set_material(slot,mat)


func _surface_material(source: BaseMaterial3D, main_body: bool) -> BaseMaterial3D:
	var local := source.duplicate(false) as BaseMaterial3D
	local.albedo_texture=_embed(source.albedo_texture,768 if main_body else 512,false)
	local.normal_texture=_embed(source.normal_texture,384,true)
	if local is ORMMaterial3D: local.orm_texture=_embed(source.orm_texture,320,false)
	elif local is StandardMaterial3D:
		local.metallic_texture=_embed(source.metallic_texture,256,false)
		local.roughness_texture=_embed(source.roughness_texture,320,false)
	return local


func _embed(source: Texture2D, size: int, normal: bool) -> Texture2D:
	if source == null: return null
	var key := "%d/%d"%[source.get_instance_id(),size]
	if textures.has(key):return textures[key]
	var image := source.get_image()
	if image==null or image.is_empty():return null
	if image.is_compressed():image.decompress()
	var ratio := minf(1.,float(size)/maxi(image.get_width(),image.get_height()))
	image.resize(maxi(1,roundi(image.get_width()*ratio)),maxi(1,roundi(image.get_height()*ratio)),Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGBA8 if image.detect_alpha()!=Image.ALPHA_NONE else Image.FORMAT_RGB8)
	image.generate_mipmaps(normal)
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,normal,.92)
	textures[key]=texture
	return texture
