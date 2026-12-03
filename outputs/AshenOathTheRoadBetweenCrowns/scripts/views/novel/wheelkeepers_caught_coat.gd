extends "res://scripts/views/novel/field_body_pose.gd"
## Only the two borrowed people at the broken mill gallery use this pose.
## The original character lease owns the clothes, their contacts and cleanup.

const LAST_LINK := Vector3(.95,.30,-.78)
const RAIL_HOLD := Vector3(1.52,.875,-1.06)
var stage: Node3D
var coat: MeshInstance3D
var hem: MeshInstance3D
var folds := ImmediateMesh.new()
var belt_target: Marker3D
var binding := Transform3D.IDENTITY
var grip := {}
var cloth_marks := {}
var last_a := Vector3.INF
var last_b := Vector3.INF
var last_tip := Vector3.INF
var wool := StandardMaterial3D.new()

func bind(point: ActorMark, animation: AnimationDriver) -> void:
	super.bind(point,animation)
	stage = point.get_parent().get_parent() as Node3D
	if stage == null: return
	belt_target = stage.get_node_or_null("Actors/blacksmith_tor/RightHand") as Marker3D
	var keeper := point.support == "mill_keeper"
	grip = ArmIK.bind_gripping_hand(get_skeleton(),"l" if keeper else "r",-1. if keeper else 1.)
	if not keeper or pelvis < 0: return
	var native := animation.character_root.find_child("C06_MotionFittedAssembly",true,false) as MeshInstance3D
	var cloth := stage.get_meta(&"keeper_coat",null) as ArrayMesh
	if native == null or native.skin == null or cloth == null: return
	var rig := get_skeleton()
	var slot := -1
	for i in native.skin.get_bind_count():
		var label := native.skin.get_bind_name(i)
		if label == rig.get_bone_name(pelvis) or (label == &"" and native.skin.get_bind_bone(i) == pelvis):
			slot = i
			break
	if slot < 0: return
	binding = native.skin.get_bind_pose(slot)
	for key: String in ["belt_grip","belt_axis","pleat_a","pleat_b","loose_hem"]:
		cloth_marks[key] = cloth.get_meta(key)
	coat = MeshInstance3D.new()
	coat.name = "WheelkeepersCaughtCoat"
	coat.mesh = cloth
	add_child(coat)
	hem = MeshInstance3D.new()
	hem.name = "PleatThroughTheLastLink"
	hem.mesh = folds
	wool.albedo_color = Color(.296,.280,.210)
	wool.roughness = .98
	wool.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(hem)
	_fit_cloth(rig)

func _process_modification() -> void:
	super._process_modification()
	if not is_instance_valid(stage) or not is_instance_valid(mark) or not is_instance_valid(driver):
		return
	if not mark.is_visible_in_tree() or driver.dead or driver.story_dialogue_active or driver.distance_suspended or driver.has_active_action(): return
	var rig := get_skeleton()
	if rig == null: return
	var clear: float = stage.get("rescue_drawn")
	if mark.support == "mill_keeper":
		if is_instance_valid(coat): _fit_cloth(rig)
		if not grip.is_empty() and clear < .20:
			var rail := stage.to_global(RAIL_HOLD)
			var axis := (stage.global_basis * Vector3(.02,-.38,1.06)).normalized()
			var across := (stage.global_basis * Vector3.RIGHT).normalized()
			ArmIK.wrap_hand(rig,grip,rail,axis,across,Vector3.UP,.047,1.-smoothstep(.04,.20,clear))
	elif not grip.is_empty() and is_instance_valid(belt_target) and belt_target.has_meta(&"belt_axis"):
		var axis: Vector3 = belt_target.get_meta(&"belt_axis")
		var outward: Vector3 = belt_target.get_meta(&"belt_outward")
		ArmIK.wrap_hand(rig,grip,belt_target.global_position,axis,outward,Vector3.UP,.021,.9)

func _fit_cloth(rig: Skeleton3D) -> void:
	var frame := rig.global_transform * rig.get_bone_global_pose(pelvis) * binding
	coat.global_transform = frame
	if is_instance_valid(belt_target):
		belt_target.global_position = frame * Vector3(cloth_marks.belt_grip)
		belt_target.set_meta(&"belt_axis",(frame.basis * Vector3(cloth_marks.belt_axis)).normalized())
		belt_target.set_meta(&"belt_outward",(frame.basis * Vector3.FORWARD).normalized())
	var a := stage.to_local(frame * Vector3(cloth_marks.pleat_a))
	var b := stage.to_local(frame * Vector3(cloth_marks.pleat_b))
	var loose := stage.to_local(frame * Vector3(cloth_marks.loose_hem))
	var released := smoothstep(.06,.39,float(stage.get("rescue_drawn")))
	var tip := LAST_LINK.lerp(loose,released)
	hem.global_transform = stage.global_transform
	if a.distance_squared_to(last_a) < .000009 and b.distance_squared_to(last_b) < .000009 and tip.distance_squared_to(last_tip) < .000009: return
	last_a = a
	last_b = b
	last_tip = tip
	_fold(a,b,tip,released)

func _fold(a: Vector3,b: Vector3,tip: Vector3,released: float) -> void:
	folds.clear_surfaces()
	folds.surface_begin(Mesh.PRIMITIVE_TRIANGLES,wool)
	var span := (b-a).normalized()
	var normal := (b-a).cross(tip-(a+b)*.5).normalized()
	var prior := PackedVector3Array()
	for f: float in [0.,.24,.52,.81,.94,1.]:
		var middle := ((a+b)*.5).lerp(tip,f)
		middle.y -= sin(PI*f)*lerpf(.012,.031,released)
		var width := lerpf(a.distance_to(b)*.5,lerpf(.012,.044,released),f)
		var ridge := normal * sin(PI*f) * (.015-.008*f)
		var row := PackedVector3Array([middle-span*width,middle-span*width*.46+ridge,middle+span*width*.18-ridge*.45,middle+span*width])
		if not prior.is_empty():
			for j in 3:
				_triangle(prior[j],row[j],prior[j+1])
				_triangle(prior[j+1],row[j],row[j+1])
		prior = row
	folds.surface_end()

func _triangle(a: Vector3,b: Vector3,c: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	for p: Vector3 in [a,c,b]:
		folds.surface_set_normal(n)
		folds.surface_add_vertex(p)

func _exit_tree() -> void:
	if is_instance_valid(coat) and is_instance_valid(belt_target):
		if belt_target.has_meta(&"belt_axis"): belt_target.remove_meta(&"belt_axis")
		if belt_target.has_meta(&"belt_outward"): belt_target.remove_meta(&"belt_outward")
