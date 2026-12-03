extends "res://scripts/views/mira_hand_fit.gd"
## At the empty grave, Len still holds the height of a missing lantern.
## Fit the hands against the retained M04 wrist and finger frames.
const UNARMED_PLATE := "res://assets/characters/gravebound_reaped_armour.res"
const Interactable = preload("res://scripts/interactable.gd")
const Arrival = preload("res://scripts/views/len_appears_at_the_grave.gd")
const UnfinishedProfile = preload("res://scripts/views/len_unfinished_profile.gd")

var state: Node
var hud: Node
var actor: Node3D
var settled := false
var lowered := 0.0
var watch_time := 0.0
var name_pause := 0.0
var last_delivery := -1.0
var pelvis := -1
var spine := -1
var native_plate: MeshInstance3D
var profile: MeshInstance3D
var arrival: Arrival


static func bind_named_actor(animation: Node, story: Node, screen: Node) -> void:
	var body: Node3D = animation.character_root
	var skeleton: Skeleton3D = animation.get_skeleton()
	if not is_instance_valid(body) or not is_instance_valid(skeleton) or not is_instance_valid(story): return
	var station := body.get_parent()
	while station != null and not station is Interactable:
		station = station.get_parent()
	if station == null or station.interaction_id != "returned_soldier" or skeleton.has_node("LensEmptyWatch"): return
	var plate := body.find_child("M04_FittedArmourAssembly", true, false) as MeshInstance3D
	if plate == null or not ResourceLoader.exists(UNARMED_PLATE): return
	var empty := load(UNARMED_PLATE) as ArrayMesh
	if empty == null: return
	var iron := plate.get_active_material(0)
	var linen := plate.get_active_material(1)
	plate.mesh = empty
	plate.set_surface_override_material(0, iron)
	plate.set_surface_override_material(1, linen)
	var watch = new()
	watch.name = "LensEmptyWatch"
	watch.actor = station
	watch.driver = animation
	watch.state = story
	watch.hud = screen
	watch.native_plate = plate
	watch.profile = UnfinishedProfile.install(plate, skeleton)
	skeleton.add_child(watch)


func _ready() -> void:
	if not fit(driver):
		active = false
		set_process(false)
		return
	pelvis = rig.find_bone("pelvis")
	spine = rig.find_bone("spine_02")
	if pelvis < 0 or spine < 0:
		active = false
		set_process(false)
		return
	_sync_fate()
	arrival = Arrival.install(native_plate,profile,rig,state,is_instance_valid(hud) and bool(hud.reduced_motion))
	lowered = 1.0 if settled else 0.0
	state.state_changed.connect(_story_changed)
	if is_instance_valid(hud):
		hud.dialogue_page_changed.connect(_page_changed)
		hud.dialogue_closed.connect(_conversation_ended)
	rig.child_entered_tree.connect(_modifier_added)
	_place_last.call_deferred()


func _modifier_added(child: Node) -> void:
	if child is SkeletonModifier3D and child != self: _place_last.call_deferred()


func _place_last() -> void:
	if is_inside_tree() and get_index() != rig.get_child_count() - 1:
		rig.move_child(self, -1)


func _sync_fate() -> void:
	settled = str(state.get_flag("returned_soldier_fate", "")) in ["named", "anonymous"]


func _story_changed(changes: Dictionary) -> void:
	var flags: Dictionary = changes.get("flags", {})
	if changes.has("*") or flags.has("*") or flags.has("returned_soldier_fate"): _sync_fate()


func _page_changed(_speaker: String, speaker_id: String, _page: int, _total: int) -> void:
	var entry: Dictionary = hud.get_current_dialogue_page()
	if arrival != null and entry.get("scene_id","") == "returned_soldier":
		arrival.advance(0.,true,false,settled)
		arrival = null
		set_physics_process(false)
	if entry.get("scene_id", "") == "returned_soldier" and speaker_id == "returned_soldier" and str(entry.get("text", "")).begins_with("Len."):
		name_pause = 1.45


func _conversation_ended() -> void:
	name_pause = 0.0
	last_delivery = -1.0


func _physics_process(delta: float) -> void:
	if arrival == null:
		set_physics_process(false)
		return
	if driver.dead or driver.distance_suspended or not rig.is_visible_in_tree() or get_tree().paused: return
	if arrival.advance(delta, driver.story_dialogue_active, is_instance_valid(hud) and bool(hud.reduced_motion), settled):
		arrival = null
		set_physics_process(false)


func _process(delta: float) -> void:
	if driver.dead or driver.distance_suspended or not rig.is_visible_in_tree(): return
	# Dialogue owns the skeleton while the world is paused. Its existing
	# delivery clock also stops while the player reviews the conversation.
	var delivery := actor.get_node_or_null("StoryPerformance") if driver.story_dialogue_active else null
	if is_instance_valid(delivery) and delivery.active:
		var now: float = delivery.elapsed
		delta = maxf(0.0, now - last_delivery) if last_delivery >= 0.0 and now >= last_delivery else 0.0
		last_delivery = now
	else:
		last_delivery = -1.0
		if get_tree().paused: return
	if settled:
		lowered = minf(1.0, lowered + delta / 0.88)
	elif name_pause > 0.0:
		name_pause = maxf(0.0, name_pause - delta)
	else:
		watch_time = fmod(watch_time + delta, 4.8)
	UnfinishedProfile.advance(profile, watch_time, name_pause, settled, is_instance_valid(hud) and bool(hud.reduced_motion), delta)


func _process_modification() -> void:
	if spine < 0 or driver.dead or driver.distance_suspended or not rig.is_visible_in_tree(): return
	var left: Dictionary = arms[0]
	var right: Dictionary = arms[1]
	forward = driver.get_visible_forward()
	if forward.is_zero_approx(): return
	var still := is_instance_valid(hud) and bool(hud.reduced_motion)
	var released := (1.0 if settled else 0.0) if still else smoothstep(0.0, 1.0, lowered)
	var parent_frame := (rig.global_basis * rig.get_bone_global_pose(rig.get_bone_parent(spine)).basis).orthonormalized()
	var lean := Quaternion(parent_frame.inverse() * Vector3.UP.cross(forward).normalized(), 0.15 * (1.0 - released))
	rig.set_bone_pose_rotation(spine, lean * rig.get_bone_pose_rotation(spine))
	var l := IK.world(rig, left.upper)
	var r := IK.world(rig, right.upper)
	across = (r - l).slide(Vector3.UP).normalized()
	forward = forward.slide(across).normalized()
	if across.is_zero_approx() or forward.is_zero_approx(): return
	var hip := IK.world(rig, pelvis)
	var phase := 0.45 if still else watch_time / 4.8
	var brush := smoothstep(0.09, 0.45, phase) * (1.0 - smoothstep(0.63, 0.88, phase))
	var lift := smoothstep(0.59, 0.72, phase) * (1.0 - smoothstep(0.81, 0.96, phase))
	var aloft := l + (forward * 0.79 - across * 0.15 - Vector3.UP * 0.04) * reach
	var belt := hip + (across * lerpf(0.42, 0.23, brush) + forward * (0.19 + brush * 0.10 + lift * 0.05) + Vector3.UP * (0.21 + lift * 0.05)) * reach
	var left_rest := l + (-Vector3.UP * 0.90 - across * 0.08 + forward * 0.12) * reach
	var right_rest := r + (-Vector3.UP * 0.90 + across * 0.09 + forward * 0.10) * reach
	_set_hand(left, aloft.lerp(left_rest, released), (forward * 0.70 + across * 0.34 + Vector3.UP * 0.10).lerp(-Vector3.UP, released),
		(Vector3.UP * 0.70 + across * 0.55).lerp(across, released), 0.53 - released * 0.25)
	_set_hand(right, belt.lerp(right_rest, released), (-Vector3.UP * 0.88 - across * 0.30).lerp(-Vector3.UP, released),
		(-forward * 0.80 - across * 0.45).lerp(-across, released), 0.12 + 0.15 * (brush + released))


func _set_hand(arm: Dictionary, at: Vector3, along: Vector3, palm: Vector3, curl: float) -> void:
	var direction := along.normalized()
	var normal := palm.slide(direction).normalized() * float(arm.side)
	var wrist := Basis(direction.cross(normal), direction, normal) * (arm.frame as Basis)
	var pole := across * float(arm.side) * 0.48 - Vector3.UP * 0.82
	IK.solve(rig, arm, at, across, wrist, pole, 1.0)
	for finger: Dictionary in arm.fingers:
		rig.set_bone_pose_rotation(finger.bone, (finger.rest as Quaternion) * Quaternion(finger.axis, float(finger.angle) * curl))
