extends RefCounted

const Hands = preload("res://scripts/views/novel/mira_wring_hands.gd")
const DressingCheck = preload("res://scripts/views/novel/mira_checks_the_dressing.gd")
const Collar = preload("res://scripts/views/novel/miras_floured_collar.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")

var mira: Node3D
var hands: Hands
var direction: Node
var aim := Vector3.ZERO
var reduced := false
var routine_cloth: MeshInstance3D
var cloth_layers := 0
var cuff_shot: Dictionary
var collar_shot: Dictionary


static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_done_mira_basin", false) != true or state.get_flag("novel_heard_mira_mira_basin", false) != true: return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:MiraAndLinen", "framing":"reaction",
		"include_player":false, "target_height":0.0, "seconds":3.7,
		"caption":"The cloth twists between Mira’s thumbs."}]}


func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or site.get("interaction_id") != "mira" or Cast.registered_actor(game.zone_root, "mira") != site: return false
	if not site.is_visible_in_tree() or not site.is_interaction_enabled() or Presence.has_protected_owner(site) or site.has_meta("cast_social_owner"): return false
	var driver := site.find_child("CharacterAnimationDriver", true, false)
	if driver == null or not driver.is_valid() or driver.dead or driver.distance_suspended or driver.story_dialogue_active or driver.has_active_action(): return false
	if not is_instance_valid(driver.character_root) or not driver.character_root.is_visible_in_tree() or not site.is_ancestor_of(driver.character_root): return false
	var rig := driver.get_skeleton() as Skeleton3D
	if not is_instance_valid(rig): return false
	var left_eye := rig.find_bone("Face_Eye_L")
	var right_eye := rig.find_bone("Face_Eye_R")
	if left_eye < 0 or right_eye < 0 or not _available_hands(rig): return false
	hands = Hands.new()
	if not hands.fit(driver) or not Presence.claim(site, "work", get_instance_id()):
		hands.free()
		return false
	mira = site
	var eyes := rig.to_global(rig.get_bone_global_pose(left_eye).origin.lerp(rig.get_bone_global_pose(right_eye).origin, 0.5))
	var palms := hands.palms_centre()
	aim = eyes.lerp(palms, 0.55)
	var shoulder := 1.0
	var bowl := preload("res://scripts/views/novel/mira_window_wash.gd").settled_bowl(game)
	if is_instance_valid(bowl) and bowl.is_visible_in_tree() and bowl.global_position.distance_squared_to(palms) < 0.81:
		shoulder = -1.0 if (bowl.global_position - palms).dot(hands.across) > 0.0 else 1.0
	shot.axis = (hands.forward + hands.across * (0.41 * shoulder)).normalized()
	shot.distance = clampf(eyes.distance_to(palms) * 2.12, 1.22, 1.76)
	var settings: Node = game.input_router.settings_manager
	reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	var next := DressingCheck.cuff_followup(game, site)
	if not next.is_empty():
		if reduced:
			# On the steady-camera setting, keep the cloth and the exposed
			# edge together only if they fit on this side of the two bodies.
			var cuff = next.site_arrangement
			var side_view: Vector3 = shot.axis
			var width := float(shot.distance) * 0.42
			var size := game.get_viewport().get_visible_rect().size
			if size.y > 0.0: width *= minf(1.0, size.x / size.y)
			if cuff.focus_at.distance_to(palms) < minf(width, 0.55) and cuff.knot.global_basis.z.normalized().dot(side_view) > 0.18:
				aim = palms.lerp(cuff.focus_at, 0.40)
				shot.include_player = true
				shot.distance = maxf(shot.distance, 1.4)
				shot.caption = "Mira wrings the cloth. A fold of linen shows beneath Kael’s left cuff."
		else:
			cuff_shot = next
	collar_shot = Collar.prepare(mira,driver,palms)
	if reduced and not collar_shot.is_empty(): shot.caption += " A little flour is caught in her collar."
	return true

func followup_shots() -> Array:
	var shots: Array = []
	if not cuff_shot.is_empty(): shots.append(cuff_shot)
	if not reduced and not collar_shot.is_empty(): shots.append(collar_shot)
	return shots


func _available_hands(rig: Skeleton3D) -> bool:
	# The care routine may have left its fitted linen in Mira's palm.
	# Project that same cloth through the gesture. Any other held work wins.
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or str(socket.bone_name) not in ["hand_l", "hand_r"]: continue
		for item: Node in socket.find_children("*", "MeshInstance3D", true, false):
			var held := item as MeshInstance3D
			if held.mesh == null or not held.is_visible_in_tree() or held.layers == 0: continue
			if held.mesh != Hands.Linen.cloth() or routine_cloth != null: return false
			routine_cloth = held
	return true


func dress(stage: Node3D) -> void:
	direction = stage.get_parent()
	if not collar_shot.is_empty(): collar_shot.site_arrangement.hold(direction)
	stage.tree_exiting.connect(_release, CONNECT_ONE_SHOT)
	mira.tree_exiting.connect(_interrupt, CONNECT_ONE_SHOT)
	mira.visibility_changed.connect(_visibility_changed)
	mira.set_meta("cast_work_cancel", _interrupt)
	var focus := Marker3D.new()
	focus.name = "MiraAndLinen"
	stage.add_child(focus)
	focus.global_position = aim
	if is_instance_valid(routine_cloth):
		cloth_layers = routine_cloth.layers
		routine_cloth.layers = 0
	hands.name = "MirasWringPose"
	hands.set_squeeze(0.86 if reduced else 0.0)
	hands.make_linen(stage)
	hands.contact_lost.connect(_interrupt, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	hands.rig.add_child(hands)
	if not reduced:
		var clock := Wring.new()
		clock.hands = hands
		stage.add_child(clock)


func _visibility_changed() -> void:
	if not is_instance_valid(mira) or not mira.is_visible_in_tree(): _interrupt()


func _interrupt() -> void:
	if is_instance_valid(direction) and not direction.is_queued_for_deletion(): direction.skip()


func _release() -> void:
	if is_instance_valid(hands):
		hands.active = false
		hands.queue_free()
	if is_instance_valid(routine_cloth): routine_cloth.layers = cloth_layers
	if is_instance_valid(mira):
		if mira.tree_exiting.is_connected(_interrupt): mira.tree_exiting.disconnect(_interrupt)
		if mira.visibility_changed.is_connected(_visibility_changed): mira.visibility_changed.disconnect(_visibility_changed)
		Presence.release(mira, "work", get_instance_id())
	direction = null


class Wring extends Node:
	var hands: Hands
	var elapsed := 0.0

	func _process(delta: float) -> void:
		if not is_instance_valid(hands): return
		elapsed += delta
		var turn := smoothstep(0.20, 1.76, elapsed)
		var ease := smoothstep(1.98, 2.75, elapsed)
		hands.set_squeeze(turn * (1.0 - 0.34 * ease))
		if elapsed >= 2.75: set_process(false)
