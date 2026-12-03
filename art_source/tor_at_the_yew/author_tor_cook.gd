extends SceneTree
## Offline bake of Tor's own prepared C04 and his two retained native grooms.
const C04 := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const DEST := "res://assets/narrative_props/greyfen/tor_at_the_yew.res"
const BEARD := "res://assets/characters/tor_silver_beard.res"
const HAIR := "res://assets/characters/tor_forge_hair.res"
const STAGES := ["rest","feed","ease"]
var mesh := ArrayMesh.new()
var skin: Skin
var frames: Array = []
var bounds := AABB()
var has_bounds := false
var texture_cache := {}
var eye_pins: Array = [[],[]]

func _initialize() -> void:
	var path := OS.get_cmdline_user_args()[0]
	var cut: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var scene: PackedScene = load(catalog[C04].path)
	var actor := scene.instantiate()
	var body := actor.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null:
		actor.free()
		quit(ERR_INVALID_DATA)
		return
	skin = body.skin
	for phase: String in STAGES:
		var pose: Dictionary = cut.poses[phase]
		var binds: Array[Transform3D] = []
		for j in skin.get_bind_count():
			var key := String(skin.get_bind_name(j))
			if not pose.has(key):
				actor.free()
				push_error("No Tor bind in pose: "+key)
				quit(ERR_INVALID_DATA)
				return
			var a: Array = pose[key]
			var basis := Basis(Vector3(a[0],a[3],a[6]),Vector3(a[1],a[4],a[7]),Vector3(a[2],a[5],a[8]))
			binds.append(Transform3D(basis,Vector3(a[9],a[10],a[11])))
		frames.append(binds)
	mesh.resource_name = "Tor feeding his repaired link through the yew wall"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Feed")
	mesh.add_blend_shape("Ease")
	var donor := body.mesh as ArrayMesh
	for i in donor.get_surface_count():
		var mat := body.get_active_material(i) as BaseMaterial3D
		if mat == null: continue
		_surface(donor,i,mat,true)
	for groom: String in [BEARD,HAIR]:
		var resource := load(groom) as ArrayMesh
		for i in resource.get_surface_count():
			if resource.surface_get_name(i) == "ForgeFilings": continue
			var mat := resource.surface_get_material(i) as BaseMaterial3D
			if mat != null: _surface(resource,i,mat,false)
	actor.free()
	mesh.custom_aabb = bounds.grow(.002)
	for key: String in cut.marks:
		var v: Array = cut.marks[key]
		mesh.set_meta(key,Vector3(v[0],v[1],v[2]))
	# Retained eye UVs and the body pose are preserved. Prefer actual original
	# corneal vertices when the authored native skin includes them.
	if not eye_pins[0].is_empty() and not eye_pins[1].is_empty():
		for phase in STAGES.size():
			var target := Vector3.ZERO
			for eye: Array in eye_pins:
				var top := -INF
				for entry: Array in eye:
					top = maxf(top,entry[0])
				var sum := Vector3.ZERO
				var count := 0
				for entry: Array in eye:
					if entry[0] > top-.002:
						sum += entry[phase+1]
						count += 1
				if count > 0: target += .5*sum/count
			mesh.set_meta("eyes_"+STAGES[phase],target)
	mesh.set_meta("eyes",mesh.get_meta("eyes_rest"))
	var error := ResourceSaver.save(mesh,DEST,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Tor at the yew ",error_string(error)," • bounds ",bounds," • eyes ",mesh.get_meta("eyes"),
			" • rest thumb / index / middle ",mesh.get_meta("thumb_rest")," ",mesh.get_meta("index_rest")," ",mesh.get_meta("middle_rest"),
			" • feed ",mesh.get_meta("thumb_feed")," ",mesh.get_meta("index_feed")," ",mesh.get_meta("middle_feed"),
			" • ease ",mesh.get_meta("thumb_ease")," ",mesh.get_meta("index_ease")," ",mesh.get_meta("middle_ease"))
	quit(error)

func _surface(source: ArrayMesh, i: int, native: BaseMaterial3D, is_body: bool) -> void:
	var arr := source.surface_get_arrays(i)
	var p: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var joints: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var stride := int(joints.size()/p.size())
	var has_tangent: bool = arr[Mesh.ARRAY_TANGENT] != null and arr[Mesh.ARRAY_TANGENT].size() == p.size()*4
	var t := PackedFloat32Array()
	if has_tangent: t = arr[Mesh.ARRAY_TANGENT]
	var poses: Array[Array] = []
	var base: Array = arr.duplicate()
	base[Mesh.ARRAY_BONES] = null
	base[Mesh.ARRAY_WEIGHTS] = null
	for stage in STAGES.size():
		var v := PackedVector3Array()
		var normals := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var binds: Array = frames[stage]
		for j in p.size():
			var point := Vector3.ZERO
			var normal := Vector3.ZERO
			var tangent := Vector3.ZERO
			var original_t := Vector3.ZERO
			if has_tangent: original_t = Vector3(t[4*j],t[4*j+1],t[4*j+2])
			var total := 0.
			for k in stride:
				var weight := w[j*stride+k]
				if weight < .000001: continue
				var bind: Transform3D = binds[joints[j*stride+k]]
				point += (bind*p[j])*weight
				normal += (bind.basis*n[j])*weight
				if has_tangent: tangent += (bind.basis*original_t)*weight
				total += weight
			if total > .000001: point /= total
			# The folded knee, boot fronts and sole are supported on the same
			# masonry forecourt, with nothing extending into the floor.
			if is_body and p[j].y < 1.02 and point.y < .008:
				var u := clampf(point.y/.008,0.,1.)
				point.y = .00016*(1.-u)*(1.-u)+.008*(2.*u*u-u*u*u)
			v.append(point)
			normals.append(normal.normalized())
			if has_tangent:
				tangent = tangent.normalized()
				tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,t[4*j+3]]))
			if not has_bounds:
				bounds = AABB(point,Vector3.ZERO)
				has_bounds = true
			else: bounds = bounds.expand(point)
		if stage == 0:
			base[Mesh.ARRAY_VERTEX] = v
			base[Mesh.ARRAY_NORMAL] = normals
			if has_tangent: base[Mesh.ARRAY_TANGENT] = tangents
		else:
			var target := []; target.resize(Mesh.ARRAY_MAX)
			target[Mesh.ARRAY_VERTEX] = v
			target[Mesh.ARRAY_NORMAL] = normals
			if has_tangent: target[Mesh.ARRAY_TANGENT] = tangents
			poses.append(target)
	if is_body:
		for j in p.size():
			if p[j].y < 1.60: continue
			for k in stride:
				if w[j*stride+k] < .78: continue
				var name_: StringName = skin.get_bind_name(joints[j*stride+k])
				if name_ in [&"Face_Eye_L",&"Face_Eye_R"]:
					var side := 0 if name_ == &"Face_Eye_L" else 1
					eye_pins[side].append([p[j].z,base[Mesh.ARRAY_VERTEX][j],poses[0][Mesh.ARRAY_VERTEX][j],poses[1][Mesh.ARRAY_VERTEX][j]])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,poses)
	var index := mesh.get_surface_count()-1
	mesh.surface_set_name(index,source.surface_get_name(i))
	mesh.surface_set_material(index,_cloth_or_skin(native,is_body))

func _cloth_or_skin(source: BaseMaterial3D, body: bool) -> BaseMaterial3D:
	var local := source.duplicate(false) as BaseMaterial3D
	var size := 640 if body else 512
	local.albedo_texture = _embed(source.albedo_texture,size,false)
	if source.normal_texture != null:
		local.normal_texture = _embed(source.normal_texture,384,true)
	if local is ORMMaterial3D:
		local.orm_texture = _embed(source.orm_texture,320,false)
	elif local is StandardMaterial3D:
		if source.roughness_texture != null: local.roughness_texture = _embed(source.roughness_texture,320,false)
		if source.metallic_texture != null: local.metallic_texture = _embed(source.metallic_texture,256,false)
	return local

func _embed(source: Texture2D, size: int, normal: bool) -> Texture2D:
	if source == null: return null
	var id := "%d/%d" % [source.get_instance_id(),size]
	if texture_cache.has(id): return texture_cache[id]
	var img := source.get_image()
	if img == null or img.is_empty(): return source
	if img.is_compressed(): img.decompress()
	var scale := minf(1.,float(size)/maxi(img.get_width(),img.get_height()))
	img.resize(maxi(1,roundi(img.get_width()*scale)),maxi(1,roundi(img.get_height()*scale)),Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8 if img.detect_alpha()!=Image.ALPHA_NONE else Image.FORMAT_RGB8)
	img.generate_mipmaps(normal)
	var result := PortableCompressedTexture2D.new()
	result.set_keep_compressed_buffer(true)
	result.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,normal,.92)
	texture_cache[id]=result
	return result
