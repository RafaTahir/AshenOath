extends SceneTree
## Runs offline with the game project. The native seat, hands and the sole of
## the sweeper's right boot all come from the same woman who met Nessa.

const SOURCE := "villager_female_human|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const BAKERY := "res://assets/narrative_props/greyfen/bera_at_nessas.res"
const CLOTH := "res://assets/characters/bera_pale_headcloth.res"
const OUTPUT := "res://assets/narrative_props/greyfen/bera_after_supper.res"
const Fusion = preload("res://scripts/character_animation_fusion.gd")
const BeraHands = preload("res://tools/bera_worked_hands.gd")
const SkinPose = preload("res://tools/skin_surface_at_pose.gd")
const Joint = preload("res://scripts/views/character_arm_ik.gd")
const STOOL := Vector3(0,-.34,.53)
const FLOOR := -.84
const CONTACT := [
	Vector3(.077,.030,-.101), Vector3(.077,.030,.016),
	Vector3(.077,.030,.141), Vector3(.201,.105,.244)
]
const PALM := Vector3(.077,.004,.168)
const PALM_RAISED := Vector3(.047,.139,.254)
const TARGETS := ["Poised","MidSweep","AtTheRim","AcrossAtRook"]
var person: Node3D
var body: MeshInstance3D
var rig: Skeleton3D
var original: ArrayMesh
var square: ArrayMesh
var native: Array[Array] = []
var sole: Array
var old_floor: Vector3
var old_foot: Transform3D
var samples: Array[Array] = []
var landmarks := {}
var images := {}
var hand_surface := -1
var palm := {}
var sweep := {}
var target_error := 0.


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	person = (load(cast[SOURCE].path) as PackedScene).instantiate()
	root.add_child(person)
	body = person.find_child("C05_MotionFittedAssembly",true,false) as MeshInstance3D
	rig = body.get_node(body.skeleton) as Skeleton3D
	original = load(BAKERY) as ArrayMesh
	square = load(CLOTH) as ArrayMesh
	var player := Fusion.attach_shared_library(person)
	_play(player,"Idle",.43)
	old_floor = (_joint("foot_r")+_joint("foot_l"))*.5
	old_floor.y = INF
	for i in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(i)
		BeraHands.shape(body,i,arrays)
		if body.mesh.surface_get_name(i) == "Widow_Elna_MI_Peasant": hand_surface = i
		native.append(arrays)
		var posed := SkinPose.capture(body,rig,arrays)
		for p: Vector3 in posed[Mesh.ARRAY_VERTEX]: old_floor.y = minf(old_floor.y,p.y)
	old_floor.y -= .007
	old_foot = _bone("foot_r")
	if hand_surface < 0:
		_stop("Original Bera finger surfaces are missing.")
		return
	var shoe_surface := original.surface_find_by_name("Loose black heel and the exposed welt")
	if shoe_surface < 0:
		_stop("Original bakery boot sole is missing.")
		return
	sole = original.surface_get_arrays(shoe_surface)
	_prepare_hand_contacts()

	_play(player,"Sitting_Idle",.42)
	_seat_on_stool()
	_plant_feet()
	var sitting: Array[Transform3D] = []
	for i in rig.get_bone_count(): sitting.append(rig.get_bone_pose(i))
	for i in TARGETS.size():
		for bone in sitting.size(): rig.set_bone_pose(bone,sitting[bone])
		rig.force_update_all_bone_transforms()
		_perform(i)
		samples.append(_capture())
	if target_error > .013:
		_stop("Bera cannot reach her board with this seat; maximum contact discrepancy is %.3f m." % target_error)
		return

	var mesh := ArrayMesh.new()
	mesh.resource_name = "Bera collecting her Three Marks beans"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for label in TARGETS.slice(1): mesh.add_blend_shape(label)
	for i in samples[0].size():
		var title: String
		var material: Material
		if i < native.size():
			title = body.mesh.surface_get_name(i)
			material = _material(body.get_active_material(i))
		elif i < native.size()+square.get_surface_count():
			title = "Bera's pale headcloth"
			material = _material(square.surface_get_material(i-native.size()))
		else:
			title = "Bera's black boot sole and waxed heel threads"
			material = _material(original.surface_get_material(shoe_surface))
		_add_shapes(mesh,i,title,material)
	var extent := AABB(STOOL,Vector3.ZERO)
	for pose in samples:
		for surface: Array in pose:
			for p: Vector3 in surface[Mesh.ARRAY_VERTEX]: extent=extent.expand(p)
	mesh.custom_aabb=extent.grow(.003)
	mesh.set_meta("collection_poses",landmarks)
	mesh.set_meta("seat",STOOL)
	mesh.set_meta("board_forward",Vector3.FORWARD)
	var result := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK: result = preload("res://tools/share_character_portrait_maps.gd").share("bera")
	if result != OK:
		_stop(error_string(result))
		return
	print("Baked ",OUTPUT,". Bound ",mesh.get_aabb(),"; Bera's actual marks: ",landmarks)
	person.free()
	quit()


func _stop(message: String) -> void:
	push_error(message)
	if is_instance_valid(person): person.free()
	quit(1)


func _play(player: AnimationPlayer, clip: String, t: float) -> void:
	player.play(clip)
	player.seek(player.get_animation(clip).length*t,true)
	rig.force_update_all_bone_transforms()


func _joint(label: String) -> Vector3:
	return Joint.world(rig,rig.find_bone(label))


func _bone(label: String) -> Transform3D:
	return rig.global_transform*rig.get_bone_global_pose(rig.find_bone(label))


func _bind(label: String) -> Transform3D:
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == StringName(label):
			return body.skin.get_bind_pose(i).affine_inverse()
	push_error("Missing bind " + label)
	return Transform3D.IDENTITY


func _prepare_hand_contacts() -> void:
	var l := Joint.bind_gripping_hand(rig,"l",-1.)
	var left := _bind("hand_l")
	var left_out := (left.basis*(-Vector3(l.frame.z))).normalized()
	var center := left*Vector3(l.palm)
	palm = _skin_point(center+left_out*.010,left_out)
	var r := Joint.bind_gripping_hand(rig,"r",1.)
	var right := _bind("hand_r")
	var right_out := (right.basis*Vector3(r.frame.z)).normalized()
	var last := _bind("middle_03_r").origin
	var forward := _bind("middle_02_r").origin.direction_to(last)
	sweep = _skin_point(last+forward*.012+right_out*.0045,right_out)


func _skin_point(near: Vector3, outward: Vector3) -> Dictionary:
	var array := native[hand_surface]
	var p: PackedVector3Array = array[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = array[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = array[Mesh.ARRAY_INDEX]
	var closest := INF
	var result := {}
	for i in range(0,ix.size(),3):
		var a := p[ix[i]]
		if a.distance_squared_to(near) > .014: continue
		var b := p[ix[i+1]]
		var c := p[ix[i+2]]
		var hit := Geometry3D.get_closest_point_to_segment(near,a,b)
		var bary := Geometry3D.get_triangle_barycentric_coords(near,a,b,c)
		if not bary.is_finite(): continue
		if bary.x >= 0. and bary.y >= 0. and bary.z >= 0.:
			hit = a*bary.x+b*bary.y+c*bary.z
		else:
			for pair: Array in [[b,c],[a,c]]:
				var other := Geometry3D.get_closest_point_to_segment(near,pair[0],pair[1])
				if other.distance_squared_to(near)<hit.distance_squared_to(near): hit=other
			bary = Geometry3D.get_triangle_barycentric_coords(hit,a,b,c)
		var surface_normal := (n[ix[i]]*bary.x+n[ix[i+1]]*bary.y+n[ix[i+2]]*bary.z).normalized()
		if surface_normal.dot(outward) < .18: continue
		var d := hit.distance_squared_to(near)
		if d<closest:
			closest=d
			result={"vertices":ix.slice(i,i+3),"bary":bary}
	return result


func _live(contact: Dictionary) -> Vector3:
	var array := native[hand_surface]
	var vertices: PackedVector3Array = array[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = array[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = array[Mesh.ARRAY_WEIGHTS]
	var slots := bones.size()/vertices.size()
	var point := Vector3.ZERO
	for i in 3:
		var idx := int(contact.vertices[i])
		for k in slots:
			var amount := weights[idx*slots+k]*float(contact.bary[i])
			if amount < .000001: continue
			var bind := bones[idx*slots+k]
			var joint := rig.find_bone(body.skin.get_bind_name(bind))
			point += (rig.global_transform*rig.get_bone_global_pose(joint)*body.skin.get_bind_pose(bind)*vertices[idx])*amount
	return point


func _seat_on_stool() -> void:
	var knees := (_joint("calf_l")+_joint("calf_r"))*.5
	var hips := (_joint("thigh_l")+_joint("thigh_r"))*.5
	var front := (knees-hips).slide(Vector3.UP).normalized()
	person.rotate_y(PI-atan2(front.x,front.z))
	rig.force_update_all_bone_transforms()
	var seat := _joint("pelvis")
	var heights := PackedFloat32Array()
	for surface in native:
		var at := SkinPose.capture(body,rig,surface)
		var points: PackedVector3Array=at[Mesh.ARRAY_VERTEX]
		for p in points:
			if absf(p.x-seat.x) < .14 and p.z > seat.z-.080 and p.z < seat.z+.080 and p.y > seat.y-.202 and p.y < seat.y-.018:
				heights.append(p.y)
	heights.sort()
	var bottom := heights[mini(heights.size()-1,roundi(heights.size()*.055))] if not heights.is_empty() else seat.y-.102
	person.position += Vector3(STOOL.x-seat.x,STOOL.y-bottom,STOOL.z-seat.z)
	rig.force_update_all_bone_transforms()


func _plant_feet() -> void:
	for side: String in ["r","l"]:
		var sign_x := 1. if side=="r" else -1.
		var heel := _joint("foot_"+side)
		var leg := {"upper":rig.find_bone("thigh_"+side),"lower":rig.find_bone("calf_"+side),
			"hand":rig.find_bone("foot_"+side),"side":sign_x}
		var frame := _bone("foot_"+side).basis.orthonormalized()
		var forward := heel.direction_to(_joint("ball_"+side))
		var turn := Basis(Quaternion(forward,forward.slide(Vector3.UP).normalized()))
		var floor_at := INF
		for src in native:
			var bind: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
			var p: PackedVector3Array = SkinPose.capture(body,rig,src)[Mesh.ARRAY_VERTEX]
			for i in p.size():
				if bind[i].y < .055 and bind[i].x*sign_x < -.020:
					floor_at = minf(floor_at,(heel+turn*(p[i]-heel)).y)
		var goal := Vector3(sign_x*(.137 if side=="r" else .15), heel.y+FLOOR-floor_at+.005, STOOL.z-(.235 if side=="r" else .18))
		Joint.solve(rig,leg,goal,Vector3.RIGHT,turn*frame,Vector3(sign_x*.12,0.,-1.),1.)
		rig.force_update_all_bone_transforms()
		# The soft boot and the extra sole have their own native outlines.
		# Seat the lowest leather on the yard floor after the final ankle turn.
		for adjustment in 3:
			var lowest := INF
			for src in native:
				var bind: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
				var at: PackedVector3Array = SkinPose.capture(body,rig,src)[Mesh.ARRAY_VERTEX]
				for i in at.size():
					if bind[i].y < .09 and bind[i].x*sign_x < -.020:
						lowest=minf(lowest,at[i].y)
			if side=="r":
				var on_foot := _bone("foot_r")*old_foot.affine_inverse()*Transform3D(Basis.IDENTITY,old_floor)
				for p: Vector3 in sole[Mesh.ARRAY_VERTEX]: lowest=minf(lowest,(on_foot*p).y)
			var corrected := _joint("foot_"+side)+Vector3.UP*(FLOOR+.001-lowest)
			Joint.solve(rig,leg,corrected,Vector3.RIGHT,turn*frame,Vector3(sign_x*.12,0.,-1.),1.)
			rig.force_update_all_bone_transforms()


func _turn(label: String, rotation: Basis) -> void:
	var bone := rig.find_bone(label)
	var parent := rig.get_bone_parent(bone)
	var frame := (rig.global_basis*rig.get_bone_global_pose(parent).basis).orthonormalized()
	var delta := (frame.inverse()*rotation*frame).get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone,(delta*rig.get_bone_pose_rotation(bone)).normalized())
	rig.force_update_all_bone_transforms()


func _face(label: String, delta: Vector3) -> void:
	var i := rig.find_bone(label)
	if i<0: return
	var parent := rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(i)).basis
	rig.set_bone_pose_position(i,rig.get_bone_pose_position(i)+parent.inverse()*delta)


func _perform(index: int) -> void:
	var looking := index==3
	var lean := -.015 if looking else -.122
	_turn("spine_01",Basis(Vector3.RIGHT,lean))
	_turn("spine_02",Basis(Vector3.RIGHT,lean*.78))
	_turn("spine_03",Basis(Vector3.UP,-.036 if looking else -.072))
	_turn("neck_01",Basis(Vector3.RIGHT,.058 if looking else -.098))
	var eyes_at := (_joint("Face_Eye_L")+_joint("Face_Eye_R"))*.5
	var aim := Vector3(.03,eyes_at.y+.095,-.94) if looking else Vector3(.077,.022,.012)
	var forward := (_bone("Head").basis*rig.get_bone_global_rest(rig.find_bone("Head")).basis.inverse()*Vector3.BACK).normalized()
	var rotation := Quaternion(forward,eyes_at.direction_to(aim))
	_turn("Head",Basis(Quaternion.IDENTITY.slerp(rotation,minf(1.,(.62 if looking else .49)/maxf(.001,rotation.get_angle())))))
	if looking:
		# The mouth corners lift by ~1.5 mm; no open jaw, lipsync or new line.
		_face("Face_Mouth_R",Vector3(.0008,.00175,-.0003))
		_face("Face_Mouth_L",Vector3(-.0005,.0011,-.00015))
		_face("Face_LidLower_R",Vector3(0,.0006,0))
		_face("Face_LidLower_L",Vector3(0,.00045,0))
		_face("Face_Brow_R",Vector3(0,.0007,0))
	rig.force_update_all_bone_transforms()
	var left_goal := PALM_RAISED if looking else PALM
	var left_normal := Vector3(.09,.986,.14).normalized() if looking else Vector3.UP
	var left_along := Vector3(.961,.027,-.262).normalized()
	_hand("l",-1.,palm,left_goal,left_along,left_normal,.41 if looking else .23,
			Vector3(-.50,-.70,.19))
	var towards := Vector3(-.12,-.19,-.972).normalized() if not looking else Vector3(-.27,-.20,-.94).normalized()
	_hand("r",1.,sweep,CONTACT[index],towards,Vector3.DOWN,.33 if not looking else .46,
			Vector3(.62,-.66,.20))
	var hand_frame := _bone("hand_l").basis.orthonormalized()
	var grip := Joint.bind_gripping_hand(rig,"l",-1.)
	var up := (hand_frame*(-Vector3(grip.frame.z))).normalized()
	var x_axis := (hand_frame*Vector3(grip.frame.y)).slide(up).normalized()
	var palm_basis := Basis(x_axis,up,x_axis.cross(up))
	var eyes := (_joint("Face_Eye_L")+_joint("Face_Eye_R"))*.5
	var sight := (_bone("Head").basis*rig.get_bone_global_rest(rig.find_bone("Head")).basis.inverse()*Vector3.BACK).normalized()
	var sight_frame := Basis.looking_at(-sight,Vector3.UP)
	var exact_tip := _live(sweep)
	var exact_palm := _live(palm)
	target_error = maxf(target_error,maxf(exact_tip.distance_to(CONTACT[index]), exact_palm.distance_to(left_goal)))
	landmarks[TARGETS[index]]={"BeraBeanPalm":Transform3D(palm_basis,exact_palm),
			"BeraSweepingFingers":Transform3D(Basis.IDENTITY,exact_tip),"BeraTableEyes":Transform3D(sight_frame,eyes)}
	print(TARGETS[index],": fingertip ",exact_tip," palm ",exact_palm," eyes ",eyes)


func _hand(side: String,sign_hand: float,contact: Dictionary,goal: Vector3,forward: Vector3,out: Vector3,curl: float,pole: Vector3) -> void:
	var arm := Joint.bind_gripping_hand(rig,side,sign_hand)
	var z := (out*sign_hand).slide(forward).normalized()
	var frame := Basis(forward.cross(z).normalized(),forward,z)*(arm.frame as Basis).inverse()
	var rest := rig.get_bone_global_rest(arm.hand)
	var bend := Vector3(arm.frame.y).cross(Vector3(arm.frame.z)*sign_hand)
	for f: String in ["index","middle","ring","pinky"]:
		for k in range(1,4):
			var i := rig.find_bone("%s_0%d_%s" % [f,k,side])
			var axis := (rig.get_bone_global_rest(i).basis.inverse()*rest.basis*bend).normalized()
			var slope := [.90,1.13,.66]
			var factor := 1.23 if f=="pinky" or f=="ring" else .93
			rig.set_bone_pose_rotation(i,rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()*Quaternion(axis,curl*float(slope[k-1])*factor))
	for name: String in ["thumb_01_","thumb_02_"]:
		var i := rig.find_bone(name+side)
		rig.set_bone_pose_rotation(i,rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion())
	rig.force_update_all_bone_transforms()
	var wrist := _joint("hand_"+side)
	var ref := _bone("hand_"+side).basis.orthonormalized()
	var offset := frame*ref.inverse()*(_live(contact)-wrist)
	var dest := goal-offset
	for repeat in 3:
		Joint.solve(rig,arm,dest,Vector3.RIGHT,frame,pole,1.)
		rig.force_update_all_bone_transforms()
		dest+=goal-_live(contact)


func _capture() -> Array:
	var set: Array = []
	for src in native: set.append(SkinPose.capture(body,rig,src))
	for i in square.get_surface_count(): set.append(_move(square.surface_get_arrays(i),_bone("Head")))
	var carry := _bone("foot_r")*old_foot.affine_inverse()*Transform3D(Basis.IDENTITY,old_floor)
	set.append(_move(sole,carry))
	return set


func _move(src: Array, xf: Transform3D) -> Array:
	var result := src.duplicate()
	var p: PackedVector3Array = src[Mesh.ARRAY_VERTEX].duplicate()
	var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL].duplicate()
	var frame := xf.basis.inverse().transposed()
	for i in p.size():
		p[i]=xf*p[i]
		n[i]=(frame*n[i]).normalized()
	result[Mesh.ARRAY_VERTEX]=p
	result[Mesh.ARRAY_NORMAL]=n
	result[Mesh.ARRAY_TANGENT]=null
	return result


func _add_shapes(mesh: ArrayMesh, index: int, title: String, mat: Material) -> void:
	var rest: Array=samples[0][index]
	var initial: PackedVector3Array=rest[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array=rest[Mesh.ARRAY_NORMAL]
	var shapes: Array[Array]=[]
	for k in range(1,TARGETS.size()):
		var source: Array=samples[k][index]
		var p: PackedVector3Array=source[Mesh.ARRAY_VERTEX].duplicate()
		var n: PackedVector3Array=source[Mesh.ARRAY_NORMAL].duplicate()
		for i in p.size():
			p[i]-=initial[i]
			n[i]-=norms[i]
		var shape: Array=[]; shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=p
		shape[Mesh.ARRAY_NORMAL]=n
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rest,shapes)
	var id:=mesh.get_surface_count()-1
	mesh.surface_set_name(id,title)
	mesh.surface_set_material(id,mat)


func _material(original_mat: StandardMaterial3D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color=original_mat.albedo_color
	mat.roughness=original_mat.roughness
	mat.metallic=original_mat.metallic
	mat.cull_mode=original_mat.cull_mode
	mat.vertex_color_use_as_albedo=original_mat.vertex_color_use_as_albedo
	mat.vertex_color_is_srgb=original_mat.vertex_color_is_srgb
	var tex := original_mat.albedo_texture
	if tex == null: return mat
	if not images.has(tex.get_instance_id()):
		var image := tex.get_image()
		if image == null or image.is_empty():
			# The headcloth uses vertex-dyed native linen; keep its existing
			# authored bundled weave if the donor does not publish CPU pixels.
			mat.albedo_texture=tex
			return mat
		if image.is_compressed(): image.decompress()
		var scale_down := minf(1.,768./maxf(image.get_width(),image.get_height()))
		if scale_down<1.:
			image.resize(maxi(1,roundi(image.get_width()*scale_down)),maxi(1,roundi(image.get_height()*scale_down)),Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		var baked := PortableCompressedTexture2D.new()
		baked.set_keep_compressed_buffer(true)
		baked.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.88)
		images[tex.get_instance_id()]=baked
	mat.albedo_texture=images[tex.get_instance_id()]
	return mat
