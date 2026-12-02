extends RefCounted

const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")

var speaker: Node3D
var rig: Skeleton3D
var finger := -1
var hand := Vector3.ZERO
var knuckle := Transform3D.IDENTITY
var outside := Vector3.ZERO
var axis := Vector3.ZERO
var grip := Transform3D.IDENTITY
var reduced := false

## Uses the actual speaker from the running optional exchange. Natural completion
## owns the callback; an interrupted exchange still owns its ordinary receipt.
static func after_favour(service: Node, controller: Node, id: String, asset: String, show: Callable) -> void:
	var exchange: Dictionary = controller.social_scene
	var actors: Array = exchange.get("actors", [])
	if actors.size() != 1: return
	var game: Node = service.host.coordinator if service.host is ZoneConstructionApi else service.host
	for favour: Dictionary in service.content.get("favours", []):
		if favour.id != id or favour.asset != asset or favour.zone != game.current_zone_id: continue
		if not Cast.same_person(str(actors[0].entry.id), str(favour.actor)) or not _earned(game, id): return
		var actor := actors[0].entry.node as Node3D
		if not is_instance_valid(actor): return
		if OS.has_feature("web") and is_instance_valid(game.runtime_packs) and not game.runtime_packs.is_ready("leisure"):
			game.runtime_packs.request_pack("leisure", 30)
		exchange["after_exchange"] = _offer.bind(weakref(service), weakref(game), weakref(actor), favour, show)
		return

static func _earned(game: Node, id: String) -> bool:
	return game.story_state.get_flag("everyday_favour:" + id, false) == true and game.story_state.has_evidence("everyday_keepsake:" + id)

static func _offer(service_ref: WeakRef, game_ref: WeakRef, actor_ref: WeakRef, favour: Dictionary, show: Callable) -> void:
	var service := service_ref.get_ref() as Node
	var game := game_ref.get_ref() as Node
	var actor := actor_ref.get_ref() as Node3D
	if not is_instance_valid(service) or not is_instance_valid(game) or not is_instance_valid(actor): return
	if not service.is_inside_tree() or not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(service): return
	if game.current_zone_id != favour.zone or not _earned(game, str(favour.id)): return
	if not is_instance_valid(game.player) or not service.valid_actor(actor): return
	if game.player.velocity.slide(Vector3.UP).length_squared() > 0.04 or Presence.player_threat(game.player) != "": return
	if OS.has_feature("web") and (not is_instance_valid(game.runtime_packs) or not game.runtime_packs.is_ready("leisure")): return
	if str(favour.title).is_empty() or not show.is_valid(): return
	show.call(service, game, actor, str(favour.title))

func sample_hand(game: Node, site: Node3D) -> bool:
	if not site.is_visible_in_tree() or Presence.has_protected_owner(site): return false
	var driver := site.find_child("CharacterAnimationDriver", true, false)
	if driver == null or not driver.is_valid() or driver.dead or driver.has_active_action() or driver.story_dialogue_active: return false
	rig = driver.skeleton
	if not is_instance_valid(rig) or not rig.is_visible_in_tree(): return false
	var wrist := rig.find_bone("hand_r")
	finger = rig.find_bone("middle_01_r")
	if wrist < 0 or finger < 0: return false
	hand = rig.to_global(rig.get_bone_global_pose(wrist).origin)
	knuckle = rig.global_transform * rig.get_bone_global_pose(finger)
	outside = (knuckle.origin - site.global_position).slide(Vector3.UP).normalized()
	var forward: Vector3 = driver.get_visible_forward()
	axis = (outside + forward.slide(Vector3.UP).normalized() * 0.65).normalized()
	var settings: Node = game.input_router.settings_manager
	reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	return not outside.is_zero_approx() and not axis.is_zero_approx() and absf(knuckle.basis.determinant()) >= 0.000000000001

static func load_prop(path: String) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var packed := load(path) as PackedScene
	return packed.instantiate() as Node3D if packed != null else null

func claim_prop(site: Node3D, prop: Node3D, complete: bool) -> bool:
	if not complete or not Presence.claim(site, "work", get_instance_id()):
		prop.free()
		return false
	speaker = site
	return true

func hold(stage: Node3D, anchor_name: String) -> Node3D:
	var stop := Callable(stage.get_parent(), "skip")
	speaker.set_meta("cast_work_cancel", stop)
	stage.tree_exiting.connect(_release, CONNECT_ONE_SHOT)
	var held := HandAnchor.new()
	held.name = anchor_name
	stage.add_child(held)
	held.follow(rig, finger, grip, stop)
	return held

func _release() -> void:
	if is_instance_valid(speaker): Presence.release(speaker, "work", get_instance_id())

class HandAnchor extends Node3D:
	var skeleton: Skeleton3D
	var bone: int
	var hand_offset: Transform3D
	var stop_shot: Callable

	func follow(source: Skeleton3D, finger_bone: int, offset: Transform3D, stop: Callable) -> void:
		skeleton = source
		bone = finger_bone
		hand_offset = offset
		stop_shot = stop
		_update_hand()
		skeleton.skeleton_updated.connect(_update_hand)
		skeleton.visibility_changed.connect(_visibility)
		skeleton.tree_exiting.connect(_lost_hand, CONNECT_ONE_SHOT)

	func _update_hand() -> void:
		if is_inside_tree():
			global_transform = skeleton.global_transform * skeleton.get_bone_global_pose(bone) * hand_offset

	func _visibility() -> void:
		if not skeleton.is_visible_in_tree(): _lost_hand()

	func _lost_hand() -> void:
		if is_inside_tree() and stop_shot.is_valid(): stop_shot.call_deferred()
