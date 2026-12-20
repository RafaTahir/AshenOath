extends SkeletonModifier3D
## On loan from the fold only for the journey the household actually agreed.

const CAP := "res://assets/characters/toma_pells_knit_cap.res"
const IK := preload("res://scripts/views/character_arm_ik.gd")
const GARDENER := "saga_odran"
const GARDEN := "saga_var_q03"
const FIT := ^"TomasKnittedCapFit"

var rig: Skeleton3D
var body: MeshInstance3D
var cap: MeshInstance3D
var actor: Node3D
var driver: Node
var screen: Node
var arm: Dictionary
var index_joints := PackedInt32Array()
var pad := Vector3.ZERO
var point := Vector3.ZERO
var bone_ids := PackedInt32Array()
var portions := PackedFloat32Array()
var inverse_binds: Array[Transform3D] = []
var delivery: Node
var started := 0.0
var awaiting_petition := false
var greeting_page := -1

## SagaSiteView already refreshes on local actor creation, quest changes and
## restored flags. A written account never creates a body for this fitting.
static func project(activities: Node):
	if activities.zone != "vargan_court" or not is_instance_valid(activities.host): return null
	var area: Node3D = activities.points.get(GARDENER)
	if not is_instance_valid(area) or area.get("interaction_id") != GARDENER: return null
	var person := area
	var alias := int(activities.read_tag(area,"saga_actor_instance",0))
	if alias != 0:
		if not is_instance_id_valid(alias): return null
		person = instance_from_id(alias) as Node3D
		if not is_instance_valid(person) or person.get("interaction_id") not in [GARDENER,"farmer_toma"]: return null
	if not activities.host.zone_root.is_ancestor_of(person): return null
	var mapped := person.find_child("C06_MotionFittedAssembly",true,false) as MeshInstance3D
	if mapped == null or mapped.skin == null: return null
	var skeleton := mapped.get_node_or_null(mapped.skeleton) as Skeleton3D
	if skeleton == null: return null
	var fitted = skeleton.get_node_or_null(FIT)
	var state: Node = activities.host.story_state
	var away: bool = state.get_flag("novel_edition",0) == 1 and state.get_flag("novel_pell_care","") == "elna"
	var returned: bool = state.get_flag("saga_var_q03_outcome","") == "departed" and activities.host.quests.is_completed(GARDEN)
	if not away or returned:
		if fitted != null: fitted._retire()
		return null
	if fitted != null: return fitted
	if not mapped.is_visible_in_tree() or not ResourceLoader.exists(CAP,"ArrayMesh"): return null
	var knit := load(CAP) as ArrayMesh
	if knit == null: return null
	fitted = new()
	fitted.name = FIT.get_name(0)
	fitted.active = false
	fitted.rig = skeleton
	fitted.body = mapped
	fitted.actor = person
	fitted.driver = person.find_child("CharacterAnimationDriver",true,false)
	fitted.screen = activities.host.hud
	skeleton.add_child(fitted)
	fitted._wear(knit)
	return fitted

## Called only while opening the living petitioner's own greeting. An initial
## cast introduction is a narrated page and leaves the gesture waiting.
static func offer_petition(activities: Node) -> void:
	var fitting = project(activities)
	if fitting != null: fitting.awaiting_petition = true

func _wear(knit: ArrayMesh) -> void:
	cap = MeshInstance3D.new()
	cap.name = "PellsCapInTheBelt"
	cap.mesh = knit
	cap.skin = body.skin
	cap.layers = body.layers
	cap.cast_shadow = body.cast_shadow
	cap.lod_bias = body.lod_bias
	cap.visibility_range_begin = body.visibility_range_begin
	cap.visibility_range_end = body.visibility_range_end
	cap.visibility_range_begin_margin = body.visibility_range_begin_margin
	cap.visibility_range_end_margin = body.visibility_range_end_margin
	cap.visibility_range_fade_mode = body.visibility_range_fade_mode
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	cap.custom_aabb = bounds.merge(knit.get_aabb())
	body.add_child(cap)
	cap.skeleton = cap.get_path_to(rig)
	if not is_instance_valid(driver) or not is_instance_valid(screen): return
	arm = IK.bind_gripping_hand(rig,"r",1.0)
	if arm.is_empty(): return
	for joint: String in ["index_01_r","index_02_r","index_03_r","index_04_leaf_r"]:
		var index := rig.find_bone(joint)
		if index < 0: return
		index_joints.append(index)
	var wrist := rig.get_bone_global_rest(int(arm.hand))
	pad = wrist.affine_inverse()*rig.get_bone_global_rest(index_joints[3]).origin
	point = knit.get_meta("touch_point")
	portions = knit.get_meta("touch_weights")
	var binds: PackedInt32Array = knit.get_meta("touch_indices")
	for i in binds.size():
		var id := rig.find_bone(body.skin.get_bind_name(binds[i]))
		if id < 0 and portions[i] > 0: return
		bone_ids.append(id)
		inverse_binds.append(body.skin.get_bind_pose(binds[i]))
	screen.dialogue_page_changed.connect(_page)
	screen.dialogue_closed.connect(_closed)

func _retire() -> void:
	_closed()
	if is_instance_valid(cap): cap.free()
	# Release the named socket immediately so a same-frame restore can refit it.
	if get_parent() != null: get_parent().remove_child(self)
	queue_free()

func _page(_name: String, speaker: String, index: int, _total: int) -> void:
	if active:
		if speaker == GARDENER and index == greeting_page: return
		_closed()
	if not awaiting_petition or speaker != GARDENER: return
	awaiting_petition = false
	if not cap.is_visible_in_tree() or screen.reduced_motion: return
	delivery = actor.get_node_or_null("StoryPerformance")
	if not is_instance_valid(delivery) or not delivery.active or not driver.story_dialogue_active: return
	greeting_page = index
	started = delivery.elapsed
	active = true

func _closed() -> void:
	awaiting_petition = false
	active = false
	delivery = null
	greeting_page = -1

func _process_modification_with_delta(_delta: float) -> void:
	if not is_instance_valid(delivery) or not delivery.active or not driver.story_dialogue_active or driver.dead or driver.distance_suspended or not cap.is_visible_in_tree() or screen.reduced_motion:
		_closed()
		return
	# An action, prop grip or protected task owns the hand. The ordinary
	# conversational gesture retains the other arm as well as its face and gaze.
	var occupied: bool = driver.has_active_action() and str(driver.current_state) not in ["story_explain","story_offer","story_recall","story_remember","story_guarded_listening","story_acknowledge"]
	if occupied or is_instance_valid(driver.story_prop) or not driver.story_prop_borrowed_book.is_empty() or actor.has_meta("cast_work_owner") or actor.has_meta("cast_cinematic_owner"):
		_closed()
		return
	var t := float(delivery.elapsed) - started
	if t >= 2.32:
		_closed()
		return
	var strength := smoothstep(.30,.99,t)*(1.-smoothstep(1.54,2.32,t))
	if strength <= .0001: return
	var target := Vector3.ZERO
	var out := Vector3.ZERO
	for i in portions.size():
		if portions[i] <= 0: continue
		var pose := rig.global_transform*rig.get_bone_global_pose(bone_ids[i])*inverse_binds[i]
		target += (pose*point)*portions[i]
		out += (pose.basis*Vector3(-.72,0,.69))*portions[i]
	out = out.normalized()
	var down := Vector3.DOWN.slide(out).normalized()
	if out.is_zero_approx() or down.is_zero_approx(): return
	var inside := -out
	var wrist: Basis = Basis(down.cross(inside).normalized(),down,inside)*(arm.frame as Basis).inverse()
	var scale_at_wrist := (rig.global_basis*rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
	var wanted := target + out*.002 - wrist*(scale_at_wrist*pad)
	var elbow := IK.world(rig,int(arm.upper)) - IK.world(rig,rig.find_bone("upperarm_l"))
	var pole := elbow.normalized()*.70+Vector3.DOWN*.52-out*.18
	var moved := PackedInt32Array([int(arm.upper),int(arm.lower),int(arm.hand),index_joints[0],index_joints[1],index_joints[2]])
	var animated: Array[Quaternion] = []
	for joint in moved: animated.append(rig.get_bone_pose_rotation(joint))
	IK.solve(rig,arm,wanted,elbow.normalized(),wrist,pole,1.0)
	for i in 3:
		var joint := index_joints[i]
		rig.set_bone_pose_rotation(joint,rig.get_bone_rest(joint).basis.orthonormalized().get_rotation_quaternion())
	for i in moved.size():
		rig.set_bone_pose_rotation(moved[i],animated[i].slerp(rig.get_bone_pose_rotation(moved[i]),strength))
