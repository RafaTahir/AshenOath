extends SceneTree
## Offline bake for the optional yard memory. The clothed body, face, facial
## bind points, scale and groom come from the same carter as the Wychwood body.

const BODY := "res://assets_external/characters_universal/runtime/Villager_Male_Atlas.gltf"
const OUTPUT := "res://assets/narrative_props/prologue/bram_breakfast_figure.res"
const Beard := preload("res://tools/author_bram_road_beard.gd")
const PosedSurface := preload("res://tools/skin_surface_at_pose.gd")
const Arm := preload("res://scripts/views/character_arm_ik.gd")
const Fusion := preload("res://scripts/character_animation_fusion.gd")
const SLICES := 64
const FACE_RINGS := 24
var loaf: Vector3
var across: Vector3
var rise: Vector3
var outward: Vector3
var centres: Array[Vector4] = []
var grain := FastNoiseLite.new()

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var actor := (load(BODY) as PackedScene).instantiate() as Node3D
	root.add_child(actor)
	var body := actor.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var box: AABB = body.global_transform * body.mesh.get_aabb()
	actor.scale *= 1.72 / box.size.y
	var player := Fusion.attach_shared_library(actor)
	player.play("Idle")
	player.seek(player.get_animation("Idle").length * 0.34, true)
	rig.force_update_all_bone_transforms()
	# Let the weight sit on the existing idle. Only one arm enters the gesture.
	var head_id := rig.find_bone("Head")
	_world_turn(rig, head_id, Basis(Vector3.UP, 0.088) * Basis(Vector3.RIGHT, -0.023))
	_face_offset(rig,"Face_Brow_L",Vector3(0.0001, 0.00125, 0.0))
	_face_offset(rig,"Face_LidUpper_R",Vector3(0.0, -0.0007, 0.0))
	_face_offset(rig,"Face_Mouth_R",Vector3(-0.00055, 0.00075, 0.0))
	rig.force_update_all_bone_transforms()
	_pose_hand(rig)
	var original := body.mesh.surface_get_arrays(0)
	var posed := PosedSurface.capture(body, rig, original)
	var floor_y := INF
	var vertices: PackedVector3Array = posed[Mesh.ARRAY_VERTEX]
	for p in vertices: floor_y = minf(floor_y, p.y)
	var feet := (Arm.world(rig, rig.find_bone("foot_r")) + Arm.world(rig, rig.find_bone("foot_l"))) * 0.5
	var shift := Vector3(feet.x, floor_y, feet.z)
	for i in vertices.size(): vertices[i] -= shift
	posed[Mesh.ARRAY_VERTEX] = vertices
	var figure := ArrayMesh.new()
	figure.resource_name = "Bram Kett raising his breakfast across the yard"
	figure.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, posed)
	figure.surface_set_name(0, "Bram's own face and carter's clothing")
	var original_mat := body.get_active_material(0) as StandardMaterial3D
	var mat := original_mat.duplicate() as StandardMaterial3D
	var image := Image.load_from_file(ProjectSettings.globalize_path(BODY.get_basename() + ".png"))
	image.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.91)
	tex.resource_name = "Bram's original Villager Male Atlas"
	mat.albedo_texture = tex
	figure.surface_set_material(0, mat)
	Beard.bake_into(figure, original, vertices, true)
	var after_beard := figure.get_surface_count()
	preload("res://tools/author_bram_shirt_opening.gd").bake_into(figure, original, vertices, posed[Mesh.ARRAY_NORMAL])
	var purse_seat: Transform3D = figure.get_meta("purse_opening")
	loaf -= shift
	var first_bread := figure.get_surface_count()
	_bread(figure)
	var reactions := _reaction_targets(body,rig,original,shift)
	figure = _lowered_arm(figure,body.skin,original,rig,shift,first_bread,after_beard,posed,reactions)
	figure.set_meta("purse_opening",purse_seat)
	var head_delta := rig.global_transform * rig.get_bone_global_pose(head_id) * rig.get_bone_global_rest(head_id).affine_inverse()
	var forward := (head_delta.basis * Vector3.BACK).normalized()
	var eyes := (Arm.world(rig, rig.find_bone("Face_Eye_L")) + Arm.world(rig, rig.find_bone("Face_Eye_R"))) * 0.5
	figure.set_meta("face_mark", eyes - shift)
	figure.set_meta("loaf_mark", loaf)
	figure.set_meta("face_forward", forward)
	var result := ResourceSaver.save(figure, OUTPUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK:
		print("Baked ", OUTPUT, " face=", eyes-shift, " loaf=", loaf, " forward=", forward,
				" bounds=", figure.get_aabb(), " surfaces=", figure.get_surface_count())
	else:
		push_error(error_string(result))
	actor.free()
	quit(result)

func _lowered_arm(raised: ArrayMesh, skin: Skin, original: Array, rig: Skeleton3D, shift: Vector3, first_bread: int, after_beard: int, neutral: Array, reactions: Array[Dictionary]) -> ArrayMesh:
	var elbow := rig.find_bone("lowerarm_r")
	var pivot := Arm.world(rig,elbow)-shift
	var hinge := (loaf-pivot).cross(Vector3.DOWN).normalized()
	var turn := Basis(hinge,.33)
	var follows := PackedByteArray()
	for i in skin.get_bind_count():
		var bone := rig.find_bone(skin.get_bind_name(i))
		if bone < 0: bone=skin.get_bind_bone(i)
		while bone >= 0 and bone != elbow: bone=rig.get_bone_parent(bone)
		follows.append(1 if bone == elbow else 0)
	var joints: PackedInt32Array = original[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = original[Mesh.ARRAY_WEIGHTS]
	var count: int = original[Mesh.ARRAY_VERTEX].size()
	var stride: int = joints.size()/count
	var gesture := ArrayMesh.new()
	gesture.resource_name=raised.resource_name
	gesture.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	gesture.add_blend_shape("BeforeRaisingTheHeel")
	for target: Dictionary in reactions: gesture.add_blend_shape(target.name)
	for surface in raised.get_surface_count():
		var arrays := raised.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var displacement := PackedVector3Array()
		var shading := PackedVector3Array()
		for vertex in points.size():
			var weight := 1.0 if surface >= first_bread else 0.0
			if surface == 0:
				for j in stride:
					var slot := vertex*stride+j
					weight += weights[slot]*follows[joints[slot]]
			var offset := points[vertex]-pivot
			displacement.append((turn*offset-offset)*weight)
			shading.append((turn*normals[vertex]-normals[vertex])*weight)
		var before := []
		before.resize(Mesh.ARRAY_MAX)
		before[Mesh.ARRAY_VERTEX]=displacement
		before[Mesh.ARRAY_NORMAL]=shading
		var shapes: Array = [before]
		for target: Dictionary in reactions:
			shapes.append(_reaction_surface(arrays,neutral,target,shift,surface,after_beard))
		gesture.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
		gesture.surface_set_name(surface,raised.surface_get_name(surface))
		gesture.surface_set_material(surface,raised.surface_get_material(surface))
	return gesture

func _reaction_targets(body: MeshInstance3D, rig: Skeleton3D, original: Array, shift: Vector3) -> Array[Dictionary]:
	var saved: Array[Transform3D] = []
	for i in rig.get_bone_count(): saved.append(rig.get_bone_pose(i))
	var head := rig.find_bone("Head")
	var eyes := (Arm.world(rig,rig.find_bone("Face_Eye_L"))+Arm.world(rig,rig.find_bone("Face_Eye_R")))*.5
	var skull := rig.global_transform*rig.get_bone_global_pose(head)
	var forward := ((skull*rig.get_bone_global_rest(head).affine_inverse()).basis*Vector3.BACK).slide(Vector3.UP).normalized()
	var right := Vector3.UP.cross(forward).normalized()
	var bread_side := signf((loaf+shift-eyes).dot(right))
	var looks: Array[Dictionary] = []
	for beat: String in ["AcrossTheYard","EyesBackToBreakfast","BowsToHisLoaf"]:
		if beat=="BowsToHisLoaf":
			# His eyes leave first. Only then does the head follow them down.
			_world_turn(rig,head,Basis(Vector3.UP,.044*bread_side)*Basis(right,.088))
		else:
			var hear := beat=="AcrossTheYard"
			# Sella watches from the camera's bread-side quarter across the yard.
			# The second target is the actual raised heel, within a resting eye's
			# range of depression. The neck takes up another five degrees later.
			var destination := eyes+1.95*(forward+right*.25*bread_side-Vector3.UP*.047)
			if not hear: destination=loaf+shift
			for side: String in ["L","R"]:
				var eye := rig.find_bone("Face_Eye_"+side)
				var start := rig.global_transform*rig.get_bone_global_pose(eye)*rig.get_bone_global_rest(eye).affine_inverse()
				var ray := Arm.world(rig,eye).direction_to(destination)
				var yaw := clampf(atan2(ray.dot(right),ray.dot(forward)),-.33,.33)
				var elevation := clampf(asin(clampf(ray.y,-1.,1.)),-.37,.18)
				var sight := (forward+right*tan(yaw)+Vector3.UP*tan(elevation)).normalized()
				_world_turn(rig,eye,Basis(Quaternion((start.basis*Vector3.BACK).normalized(),sight)))
				var near_loaf := (Arm.world(rig,eye)-eyes).dot(right)*bread_side>0.
				if hear:
					_face_offset(rig,"Face_Brow_"+side,Vector3.UP*(.0039 if near_loaf else .0015))
					_face_offset(rig,"Face_LidUpper_"+side,Vector3.UP*(.00085 if near_loaf else .00028))
					_face_offset(rig,"Face_LidLower_"+side,Vector3.UP*.00048)
				else:
					_face_offset(rig,"Face_Brow_"+side,-Vector3.UP*(.0011 if near_loaf else .00065))
					_face_offset(rig,"Face_LidUpper_"+side,-Vector3.UP*.0024)
					_face_offset(rig,"Face_LidLower_"+side,-Vector3.UP*.0008)
		rig.force_update_all_bone_transforms()
		var moved := PosedSurface.capture(body,rig,original)
		var after := rig.global_transform*rig.get_bone_global_pose(head)
		# The crumbs belong to the beard, whose original fitted geometry follows
		# the same skull as the atlas beneath it. The shirt and loaf do not.
		looks.append({"name":beat,"p":moved[Mesh.ARRAY_VERTEX],"n":moved[Mesh.ARRAY_NORMAL],
			"skull":after*skull.affine_inverse()})
		for i in saved.size(): rig.set_bone_pose(i,saved[i])
		rig.force_update_all_bone_transforms()
	return looks


func _reaction_surface(arrays: Array, neutral: Array, target: Dictionary, shift: Vector3, surface: int, after_beard: int) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var moved := PackedVector3Array()
	var shaded := PackedVector3Array()
	moved.resize(points.size())
	shaded.resize(points.size())
	if surface==0:
		var baseline: PackedVector3Array = neutral[Mesh.ARRAY_VERTEX]
		var normal_base: PackedVector3Array = neutral[Mesh.ARRAY_NORMAL]
		var face: PackedVector3Array = target.p
		var turned: PackedVector3Array = target.n
		for i in points.size():
			var offset := (face[i]-shift)-baseline[i]
			var n := turned[i]-normal_base[i]
			if offset.length_squared()>.000000000004: moved[i]=offset
			if n.length_squared()>.00000002: shaded[i]=n
	elif surface<after_beard and target.name=="BowsToHisLoaf":
		var head: Transform3D = target.skull
		for i in points.size():
			moved[i]=(head*(points[i]+shift)-shift)-points[i]
			shaded[i]=(head.basis*normals[i]).normalized()-normals[i]
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX]=moved
	shape[Mesh.ARRAY_NORMAL]=shaded
	return shape


func _world_turn(rig: Skeleton3D, bone: int, turn: Basis) -> void:
	var parent := rig.get_bone_parent(bone)
	var parent_basis := (rig.global_basis * rig.get_bone_global_pose(parent).basis).orthonormalized()
	var relative := parent_basis.inverse() * turn * parent_basis
	rig.set_bone_pose_rotation(bone, relative.get_rotation_quaternion() * rig.get_bone_pose_rotation(bone))

func _face_offset(rig: Skeleton3D, name: String, offset: Vector3) -> void:
	var bone := rig.find_bone(name)
	if bone < 0: return
	var parent := rig.get_bone_parent(bone)
	var frame := rig.global_basis * rig.get_bone_global_pose(parent).basis
	rig.set_bone_pose_position(bone, rig.get_bone_pose_position(bone) + frame.inverse() * offset)

func _pose_hand(rig: Skeleton3D) -> void:
	var hand := Arm.bind_gripping_hand(rig, "r", 1.0)
	var shoulder := Arm.world(rig, int(hand.upper))
	# The torn face faces Sella. The fingers curl up behind its lower crust,
	# the thumb comes round on the near edge. The other hand stays free.
	outward = Vector3(0.18,0.12,0.976).normalized()
	rise = Vector3(0.32,0.94,-0.08).slide(outward).normalized()
	across = rise.cross(outward).normalized()
	var grip := shoulder + Vector3(-0.072, -0.034, 0.23)
	var wrist := Basis(across, rise, outward) * (hand.frame as Basis).inverse()
	var scale_at_wrist := (rig.global_basis * rig.get_bone_global_pose(int(hand.hand)).basis).get_scale().abs()
	var goal := grip - outward * 0.019 - wrist * (scale_at_wrist * Vector3(hand.palm))
	var solved := Arm.solve(rig, hand, goal, Vector3.LEFT, wrist, Vector3(-0.48,-0.92,0.06), 1.0)
	grip = solved + wrist * (scale_at_wrist * Vector3(hand.palm)) + outward * 0.019
	Arm.close_gripping_fingers(rig, hand, grip + across * 0.028 + rise * 0.009 + outward * 0.011, 0.72)
	rig.force_update_all_bone_transforms()
	loaf = grip + rise * 0.033 + outward * 0.002 - across * 0.004

func _bread(mesh: ArrayMesh) -> void:
	grain.seed = 11032
	grain.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 36299
	for i in 94:
		var a := TAU * rng.randf()
		var r := sqrt(rng.randf()) * 0.90
		var radius := rng.randf_range(0.017,0.070)
		centres.append(Vector4(r*cos(a),r*sin(a),radius,radius*rng.randf_range(0.53,1.12)))
	var crumb := SurfaceTool.new()
	crumb.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in FACE_RINGS:
		var r0 := float(j)/FACE_RINGS
		var r1 := float(j+1)/FACE_RINGS
		for i in SLICES:
			var a := TAU*i/SLICES
			var b := TAU*(i+1)/SLICES
			var p := _bread_point(a,r0)
			var q := _bread_point(a,r1)
			var s := _bread_point(b,r1)
			var t := _bread_point(b,r0)
			_bread_tri(crumb,p,s,q,outward)
			if j>0: _bread_tri(crumb,p,t,s,outward)
	_finish(crumb,mesh,"Torn wheat crumb",0.98)
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The heel rounds away from the torn face into a proper baked end.
	var outline := [Vector2(1.0,0.019),Vector2(1.027,0.013),Vector2(1.032,0.004),
			Vector2(1.005,-0.011),Vector2(0.91,-0.020),Vector2(0.72,-0.026),
			Vector2(0.47,-0.030),Vector2(0.20,-0.033),Vector2(0.0,-0.034)]
	for j in range(outline.size()-1):
		for i in SLICES:
			var a := TAU*i/SLICES
			var b := TAU*(i+1)/SLICES
			var h: Vector2 = outline[j]
			var k: Vector2 = outline[j+1]
			var p := _crust(a,h,j)
			var q := _crust(b,h,j)
			var s := _crust(b,k,j+1)
			var t := _crust(a,k,j+1)
			var normal := (p.p as Vector3) - loaf
			if j == outline.size()-2: normal = -outward
			_bread_tri(shell,p,t,q,normal)
			if k.x>0: _bread_tri(shell,q,t,s,normal)
	_finish(shell,mesh,"Oven-dark heel and the rolled edge of the crust",0.87)

func _perimeter(a: float) -> Vector2:
	var wave := 1.0 + 0.052*sin(3.0*a+0.35) + 0.029*sin(6.0*a-0.7) + 0.014*sin(11.0*a+0.52)
	var x := cos(a) * wave
	var y := sin(a) * wave
	if y<0: y*=1.0-0.25*pow(-y,3)
	return Vector2(x, y + 0.05*cos(a))

func _bread_point(a: float, r: float) -> Dictionary:
	var xy := _perimeter(a)*r
	var noise := grain.get_noise_2d(xy.x*16.0,xy.y*15.0)
	var fibrous := grain.get_noise_2d(xy.x*32.0+8.2,xy.y*21.0)
	var cavity := 0.0
	var lip := 0.0
	for cell in centres:
		var delta := (xy - Vector2(cell.x,cell.y))/Vector2(cell.z,cell.w)
		var distance := delta.length()
		cavity = maxf(cavity, 1.0-smoothstep(0.23,1.07,distance))
		lip = maxf(lip,(1.0-smoothstep(0.04,0.25,absf(distance-1.04)))*maxf(0.0,delta.y))
	var colour := Color("#d6ae72").lerp(Color("#f1dbab"),clampf(0.42+noise*0.73+fibrous*0.23+lip*0.25,0,1))
	colour = colour.lerp(Color("#8a602f"),cavity*0.77)
	var surface := 0.019+(1.0-r)*(0.004+noise*0.003)+fibrous*0.0016*(1.0-r)-cavity*0.0028
	# A very thin burnished ochre edge is visible where crust has torn away.
	colour = colour.lerp(Color("#bc8646"), smoothstep(.953,1.0,r)*0.73)
	var p := loaf + across*xy.x*.065 + rise*xy.y*.045 + outward*surface
	return {"p":p,"c":colour}

func _crust(a: float, section: Vector2, row: int) -> Dictionary:
	var xy := _perimeter(a)*section.x
	var grain_at := grain.get_noise_3d(xy.x*5.0,xy.y*7.0,section.y*93.0)
	var heat := clampf(0.39 + xy.y*0.19 + grain_at*0.71 + row*0.031,0.0,1.0)
	var colour := Color("#bb853e").lerp(Color("#684225"),heat)
	var p := loaf + across*xy.x*.065 + rise*xy.y*.045 + outward*(section.y+.0016*grain_at*minf(row,1))
	return {"p":p,"c":colour}

func _bread_tri(tool: SurfaceTool, a: Dictionary, b: Dictionary, c: Dictionary, facing: Vector3) -> void:
	var v: Vector3 = (b.p-a.p).cross(c.p-a.p)
	if v.length_squared()<1.e-17: return
	tool.set_smooth_group(0)
	var order := [a,b,c] if v.dot(facing)<0 else [a,c,b]
	for vertex in order:
		tool.set_color(vertex.c)
		tool.add_vertex(vertex.p)

func _finish(tool: SurfaceTool, mesh: ArrayMesh, title: String, roughness: float) -> void:
	tool.generate_normals()
	tool.index()
	tool.commit(mesh)
	var index := mesh.get_surface_count()-1
	mesh.surface_set_name(index,title)
	var mat := StandardMaterial3D.new()
	mat.resource_name = title
	mat.roughness = roughness
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mesh.surface_set_material(index,mat)
