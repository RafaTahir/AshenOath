extends SceneTree
## Offline native scene cooker. The fold owns interaction, pacing and later care.

const DEST := "res://assets/narrative_props/greyfen/brams_cart_mare.scn"
var data: Dictionary
var root3d := Node3D.new()
var skeleton := Skeleton3D.new()
var skin := Skin.new()
var rest: Array[Vector3] = []
var marker_bones := {}
var marker_positions := {}

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	data = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("horse.json")))
	root3d.name = "BramsCartMare"
	skeleton.name = "Skeleton3D"
	_node(skeleton)
	for i in data.names.size():
		var key: String = data.names[i]
		var bone := skeleton.add_bone(key)
		var parent: int = data.parents[i]
		var p := _v(data.rest[i])
		rest.append(p)
		skeleton.set_bone_parent(bone,parent)
		var local := p-rest[parent] if parent>=0 else p
		skeleton.set_bone_rest(bone,Transform3D(Basis.IDENTITY,local))
		skeleton.set_bone_pose_position(bone,local)
		skin.add_named_bind(key,Transform3D(Basis.IDENTITY,-p))
	var hide := _image(folder,"coat")
	var linen := _image(folder,"linen")
	var iris := _image(folder,"mare_iris")
	var body := ArrayMesh.new()
	body.resource_name = "Bram's bay cart mare"
	for key: String in data.parts:
		var mat := StandardMaterial3D.new()
		mat.resource_name = key
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = .87
		mat.metallic = 0.
		mat.metallic_specular = .28
		if key=="Guard hairs and mane ends":
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
		else:
			mat.albedo_texture = iris if key in ["Eye_Black","Eye_White"] else hide
			mat.texture_repeat = false
		if key.begins_with("Eye_"):
			mat.roughness=.32
			mat.metallic_specular=.50
		elif key=="Muzzle": mat.roughness=.69
		_surface(body,data.parts[key],key,mat)
	_mesh("Mare",body)
	var lids := ArrayMesh.new()
	lids.resource_name = "Bay mare's eyelids and lash margins"
	lids.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	lids.add_blend_shape(&"LeftBlink")
	lids.add_blend_shape(&"RightBlink")
	var lid_skin := StandardMaterial3D.new()
	lid_skin.resource_name = "Short bay hair and pigmented eyelid rim"
	lid_skin.vertex_color_use_as_albedo = true
	lid_skin.vertex_color_is_srgb = true
	lid_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	lid_skin.roughness = .76
	lid_skin.metallic_specular = .29
	var closure: Array[Array] = []
	for side: String in ["l","r"]:
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = _vectors(data.lids["d"+side])
		shape[Mesh.ARRAY_NORMAL] = _vectors(data.lids["n"+side])
		closure.append(shape)
	_surface(lids,data.lids,"Upper and lower lids",lid_skin,closure)
	_mesh("Lids",lids)
	var wrap := ArrayMesh.new()
	wrap.resource_name = "Tucked linen for the near foreleg"
	var cloth := StandardMaterial3D.new()
	cloth.resource_name = "Unbleached overlapping linen"
	cloth.albedo_texture = linen
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.roughness = .97
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_surface(wrap,data.wrap,"Fold and tucked end",cloth)
	_mesh("LegWrap",wrap)
	if data.has("tack"):
		var tack := Node3D.new()
		tack.name = "RoadTack"
		tack.visible = false
		_node(tack)
		var bridle := ArrayMesh.new()
		bridle.resource_name = "Bram's open bridle and paired lines"
		var hide_tack := StandardMaterial3D.new()
		hide_tack.resource_name = "Oiled leather and dulled cheek metal"
		hide_tack.vertex_color_use_as_albedo = true
		hide_tack.vertex_color_is_srgb = true
		hide_tack.roughness = .76
		hide_tack.cull_mode = BaseMaterial3D.CULL_DISABLED
		_surface(bridle,data.tack,"Road harness",hide_tack)
		_mesh("BridleAndLines",bridle,tack)
	for key: String in data.markers:
		var marker := Marker3D.new()
		marker.name = key
		marker.position = _v(data.markers[key][1])
		marker_bones[key] = skeleton.find_bone(data.markers[key][0])
		marker_positions[key] = marker.position
		_node(marker)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	_node(player)
	var library := AnimationLibrary.new()
	library.add_animation("FoldRest",_clip("FoldRest",8.,0.))
	library.add_animation("ListenLeft",_clip("ListenLeft",4.4,1.))
	library.add_animation("ListenRight",_clip("ListenRight",4.4,-1.))
	library.add_animation("OldStones",_clip("OldStones",2.8,0.))
	player.add_animation_library(&"",library)
	# The fold starts ambient motion only when the player's motion setting allows.
	var scene := PackedScene.new()
	var result := scene.pack(root3d)
	if result == OK:
		result = ResourceSaver.save(scene,DEST,ResourceSaver.FLAG_BUNDLE_RESOURCES|ResourceSaver.FLAG_COMPRESS)
	if result!=OK: push_error("Cart mare cook: "+error_string(result))
	else: print("Baked ",DEST,". FoldRest / ListenLeft / ListenRight / OldStones. Markers ",marker_positions,". Bounds ",body.get_aabb())
	root3d.free()
	quit(result)

func _node(child: Node) -> void:
	root3d.add_child(child)
	child.owner = root3d

func _mesh(key: String, model: ArrayMesh, mount: Node3D=null) -> void:
	var actor := MeshInstance3D.new()
	actor.name = key
	actor.mesh = model
	actor.skin = skin
	actor.skeleton = ^"../Skeleton3D" if mount==null else ^"../../Skeleton3D"
	actor.custom_aabb = model.get_aabb().grow(.28)
	if mount==null: _node(actor)
	else:
		mount.add_child(actor)
		actor.owner = root3d

func _image(folder: String, key: String) -> PortableCompressedTexture2D:
	var pixels := Image.load_from_file(folder.path_join(key+".png"))
	pixels.generate_mipmaps()
	var native := PortableCompressedTexture2D.new()
	native.resource_name = key
	native.set_keep_compressed_buffer(true)
	native.create_from_image(pixels,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.90)
	return native

func _v(row: Array) -> Vector3:
	return Vector3(row[0],row[1],row[2])

func _vectors(values: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	result.resize(values.size()/3)
	for i in result.size(): result[i]=Vector3(values[3*i],values[3*i+1],values[3*i+2])
	return result

func _surface(mesh: ArrayMesh, d: Dictionary, key: String, material: Material, shapes: Array = []) -> void:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _vectors(d.p)
	a[Mesh.ARRAY_NORMAL] = _vectors(d.n)
	if d.has("uv"):
		var uv := PackedVector2Array()
		for i in range(0,d.uv.size(),2): uv.append(Vector2(d.uv[i],d.uv[i+1]))
		a[Mesh.ARRAY_TEX_UV] = uv
	if d.has("color"):
		var c := PackedColorArray()
		for i in range(0,d.color.size(),3): c.append(Color(d.color[i],d.color[i+1],d.color[i+2]))
		a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_BONES] = PackedInt32Array(d.j)
	a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(d.w)
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(d.i)
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if d.j.size() == (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()*8 else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes,{},flags)
	mesh.surface_set_name(mesh.get_surface_count()-1,key)
	mesh.surface_set_material(mesh.get_surface_count()-1,material)

# Pose the four real supports in floor space. The ribs can settle over a foot
# while the cannon and hoof retain their native coordinates and orientation.
func _pose(t: float, duration: float, side: float, road: bool) -> Dictionary:
	var phase := t/duration*TAU
	var shift := sin(phase)*(.014 if side==0. else .008)
	var breath := sin(phase*2)*.007
	var flattened := smoothstep(.68,1.11,t) if road else 0.
	if road:
		shift = 0.
		breath *= .24
	var head := smoothstep(.48,1.64,t)*(1.-smoothstep(2.55,4.30,t)) if side!=0. else 0.
	var ear := smoothstep(.06,.47,t)*(1.-smoothstep(1.75,3.86,t)) if side!=0. else 0.
	var late_ear := smoothstep(.57,1.38,t)*(1.-smoothstep(2.27,3.86,t)) if side!=0. else 0.
	var wave := 0. if road else sin(phase*2)*.9
	var worlds: Array[Transform3D]=[]
	var local_pose: Array[Transform3D]=[]
	for i in rest.size():
		var key: String = data.names[i]
		var parent: int = data.parents[i]
		var base := Transform3D.IDENTITY if parent < 0 else worlds[parent]
		var local := Transform3D(Basis.IDENTITY,rest[i] if parent<0 else rest[i]-rest[parent])
		var world := base*local
		var angles := Vector3.ZERO
		if key in ["Back","Torso","Torso2","Torso3"] or "Shoulder" in key:
			var shoulder_factor := smoothstep(-.7,.65,rest[i].z)
			world = Transform3D(Basis(Vector3.FORWARD,shift*(.47+.28*shoulder_factor)),rest[i]+Vector3(shift,breath*(.26+.74*shoulder_factor),0.))
		elif "Leg" in key or key.begins_with("FF"):
			var carry := smoothstep(.60,1.08,rest[i].y)
			var p := rest[i]+Vector3(shift*carry,breath*.60*carry,0.)
			world = Transform3D(Basis(Vector3.FORWARD,shift*.8*carry),p)
		elif key.begins_with("Neck"):
			var n := int(key.right(1))
			angles = Vector3(-1.1*head+.24*wave, (3.+n*.75)*head*side, -.38*head*side)
			world.basis *= Basis.from_euler(angles*PI/180.)
		elif key=="Head":
			angles = Vector3(-1.1*head+.32*wave,7.0*head*side,1.8*head*side)
			world.basis *= Basis.from_euler(angles*PI/180.)
		elif key.begins_with("Ear1"):
			var sign_side := 1. if key.ends_with(".L") else -1.
			var attention := ear if sign_side==side else late_ear
			angles = Vector3(-11.*attention,sign_side*( (31. if sign_side==side else 13.)*attention),-sign_side*8.*attention)
			if road:
				# At the tongue click both pin back against the poll. She holds her ground.
				angles = Vector3(-52.*flattened,(15. if sign_side>0. else -13.)*flattened,-sign_side*8.*flattened)
			else: angles.z += .9*sin(phase)*sign_side
			world.basis *= Basis.from_euler(angles*PI/180.)
		elif key.begins_with("Ear2"):
			world.basis *= Basis(Vector3.RIGHT,-.18*flattened)
		elif key in ["Tail3","Tail4","Tail5"] and not road:
			world.basis *= Basis(Vector3.FORWARD,sin(phase)*.015)
		worlds.append(world)
		local_pose.append(base.affine_inverse()*world)
	var marker := {}
	for key: String in marker_bones:
		var b: int=marker_bones[key]
		marker[key]=worlds[b]*(Vector3(marker_positions[key])-rest[b])
	return {"bones":local_pose,"markers":marker}

func _clip(title: String, duration: float, side: float) -> Animation:
	var a := Animation.new()
	a.resource_name = title
	a.length = duration
	if title=="FoldRest": a.loop_mode=Animation.LOOP_LINEAR
	var times := PackedFloat32Array()
	var frames: Array[Dictionary]=[]
	var steps := ceili(duration*10.)
	for k in range(steps+1):
		var t := float(k)*duration/steps
		times.append(t)
		frames.append(_pose(t,duration,side,title=="OldStones"))
	for i in rest.size():
		var initial: Transform3D = frames[0].bones[i]
		var move := false
		var turn := false
		for frame in frames:
			var xf: Transform3D = frame.bones[i]
			move = move or initial.origin.distance_squared_to(xf.origin)>.000000005
			turn = turn or initial.basis.get_rotation_quaternion().angle_to(xf.basis.get_rotation_quaternion())>.0015
		var path := NodePath("Skeleton3D:"+str(data.names[i]))
		if move:
			var track := a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(track,path)
			for k in frames.size(): a.position_track_insert_key(track,times[k],frames[k].bones[i].origin)
		if turn or str(data.names[i]).begins_with("Ear2"):
			var track := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(track,path)
			for k in frames.size(): a.rotation_track_insert_key(track,times[k],frames[k].bones[i].basis.orthonormalized().get_rotation_quaternion())
	for key: String in marker_bones:
		var track := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(track,NodePath(key))
		for k in frames.size(): a.position_track_insert_key(track,times[k],frames[k].markers[key])
	_blink_tracks(a,title,side)
	return a


func _blink_tracks(clip: Animation, title: String, listen_side: float) -> void:
	# Keep both ends open for the fold's rest hold and the prologue's held
	# last frame. At the stones the open eyes can receive the tongue click.
	var onset := 3.37
	var span := .246
	match title:
		"ListenLeft","ListenRight":
			onset = 1.92
			span = .201
		"OldStones":
			onset = .279
			span = .211
	for side: int in [1,-1]:
		var track := clip.add_track(Animation.TYPE_BLEND_SHAPE)
		clip.track_set_path(track,NodePath("Lids:LeftBlink" if side == 1 else "Lids:RightBlink"))
		clip.track_set_interpolation_type(track,Animation.INTERPOLATION_LINEAR)
		var second := side == -1 if listen_side == 0.0 else side != int(listen_side)
		var start := onset + (.010 if second else 0.0)
		var length := span - (.004 if second else 0.0)
		clip.blend_shape_track_insert_key(track,0.0,0.0)
		# Fast upper-lid descent, a short contact, then the slower reopening.
		for key: Vector2 in [Vector2(0,0),Vector2(.14,.19),Vector2(.33,.92),Vector2(.40,1),
				Vector2(.48,1),Vector2(.61,.70),Vector2(.85,.15),Vector2(1,0)]:
			clip.blend_shape_track_insert_key(track,start+length*key.x,key.y)
		clip.blend_shape_track_insert_key(track,clip.length,0.0)
