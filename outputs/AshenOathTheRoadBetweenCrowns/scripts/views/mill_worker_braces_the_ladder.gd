extends SkeletonModifier3D

## The Gallery's older escort worker uses his actual boot to stop a fallen rung.
const Driver = preload("res://scripts/character_animation_driver.gd")
const Presence = preload("res://scripts/character_presence.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const Route = preload("res://scripts/models/mill_escape_route.gd")
const ART := "res://assets/narrative_props/greyfen/mill_inspection_ladder.tscn"
const NAME := ^"FallenInspectionLadder"
# Foremost physical point in the lowest two centimetres of C04's right
# Blacksmith_Tor_MI_Peasant boot, weighted wholly to ball_r.
const TOE := Vector3(-.09773065,.01249652,.16754064)

var body: Node3D
var driver: Driver
var rig: Skeleton3D
var figure: MeshInstance3D
var rung: Marker3D
var state: Node
var legs: Array[Dictionary] = []
var toe := -1
var toe_local := Vector3.ZERO
var pelvis := -1
var spine := -1
var chest := -1
var neck := -1

static func install(zone: Node3D, group: Node3D, state_: Node) -> void:
	if not is_instance_valid(group) or not is_instance_valid(state_) or zone.has_node(NAME): return
	if not ResourceLoader.exists(ART,"PackedScene"): return
	var packed := load(ART) as PackedScene
	if packed == null: return
	var ladder := packed.instantiate() as Node3D
	var forward := Route.START.direction_to(Route.YARD)
	var right := forward.cross(Vector3.UP).normalized()
	ladder.transform = Transform3D(Basis(right,Vector3.UP,-forward),Route.START+right*.129+forward*.012)
	zone.add_child(ladder)
	# The ladder stays on the channel floor through the rescue and on Continue.
	if Route.underway(state_) or state_.get_flag("mill_workers_rescued",false) == true: return
	var worker := group.get_node_or_null("MillWorkerBody0") as Node3D
	if worker == null: return
	var anim := worker.find_child("CharacterAnimationDriver",true,false) as Driver
	var native := worker.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	var pin := ladder.get_node_or_null("RungAtBoot") as Marker3D
	if anim == null or not anim.is_valid() or native == null or native.skin == null or pin == null: return
	if native.get_node_or_null(native.skeleton) != anim.skeleton: return
	var brace := new()
	brace.name = "KeeperOfTheInspectionLadder"
	brace.body = worker
	brace.driver = anim
	brace.rig = anim.skeleton
	brace.figure = native
	brace.rung = pin
	brace.state = state_
	if not brace._fit():
		brace.free()
		return
	anim.skeleton.add_child(brace)
	state_.changed.connect(brace._state_changed)

func _state_changed() -> void:
	if Route.underway(state) or state.get_flag("mill_workers_rescued",false) == true:
		active = false
		queue_free()

func _fit() -> bool:
	pelvis = rig.find_bone("pelvis")
	spine = rig.find_bone("spine_01")
	chest = rig.find_bone("spine_02")
	neck = rig.find_bone("neck_01")
	toe = rig.find_bone("ball_r")
	if mini(mini(pelvis,spine),mini(chest,mini(neck,toe))) < 0: return false
	for side: String in ["r","l"]:
		var hip := rig.find_bone("thigh_"+side)
		var knee := rig.find_bone("calf_"+side)
		var ankle := rig.find_bone("foot_"+side)
		if mini(hip,mini(knee,ankle)) < 0: return false
		legs.append({"upper":hip,"lower":knee,"hand":ankle,"side":1. if side=="r" else -1.})
	for i in figure.skin.get_bind_count():
		var joint := figure.skin.get_bind_name(i)
		if joint == &"ball_r" or (joint == &"" and figure.skin.get_bind_bone(i) == toe):
			toe_local = figure.skin.get_bind_pose(i) * TOE
			return true
	return false

func _process_modification() -> void:
	if not is_instance_valid(rung) or not is_instance_valid(body) or not body.is_visible_in_tree(): return
	if not is_instance_valid(driver) or driver.dead or driver.distance_suspended or driver.story_dialogue_active or driver.has_active_action() or driver.current_speed_mps > .06: return
	if body.get_meta("locomotion_owner","") != "mill_escort" or Presence.has_protected_owner(body) or Presence.has_protected_owner(driver.character_root): return
	if not figure.is_visible_in_tree() or figure.layers == 0: return
	var toe_world := (rig.global_transform*rig.get_bone_global_pose(toe))*toe_local
	var delta_to_rung := rung.global_position-toe_world
	# An externally posed or turned body should never get hauled back to this spot.
	if delta_to_rung.length_squared() > .30*.30: return
	var front := -rung.global_basis.z.normalized()
	var right := rung.global_basis.x.normalized()
	if driver.get_visible_forward().dot(front) < .55: return
	var right_ankle := rig.global_transform*rig.get_bone_global_pose(int(legs[0].hand))
	var other_ankle := rig.global_transform*rig.get_bone_global_pose(int(legs[1].hand))
	# Lower the hips onto the forward boot. Compensate at the other ankle
	# so the trailing sole stays on its own original floor contact.
	var parent := rig.get_bone_parent(pelvis)
	var basis := rig.global_basis
	if parent >= 0: basis *= rig.get_bone_global_pose(parent).basis
	var shift := right*.023 + front*.019 - Vector3.UP*.046
	rig.set_bone_pose_position(pelvis,rig.get_bone_pose_position(pelvis)+basis.inverse()*shift)
	IK.solve(rig,legs[0],right_ankle.origin+delta_to_rung,right,right_ankle.basis.orthonormalized(),front+right*.08,1.)
	IK.solve(rig,legs[1],other_ankle.origin,right,other_ankle.basis.orthonormalized(),front-right*.17,1.)
	_turn(spine,Vector3.UP.cross(front).normalized(),.19)
	_turn(chest,Vector3.UP.cross(right).normalized(),.105)
	_turn(neck,Vector3.UP.cross(front).normalized(),.085)

func _turn(joint: int, axis: Vector3, angle: float) -> void:
	var parent := rig.get_bone_parent(joint)
	var frame := rig.global_basis
	if parent >= 0: frame *= rig.get_bone_global_pose(parent).basis
	frame = frame.orthonormalized()
	var local := (frame.transposed()*Basis(axis,angle)*frame).get_rotation_quaternion()
	rig.set_bone_pose_rotation(joint, local*rig.get_bone_pose_rotation(joint))
