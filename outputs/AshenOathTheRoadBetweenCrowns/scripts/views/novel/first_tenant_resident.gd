extends Node3D

const Box = preload("res://scripts/builders/novel/first_tenant_box.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const STATION := "novel_first_tenant_0"
const BOX_PATH := "Workpiece/WarmingBox"
const RESIDENT_PATH := BOX_PATH + "/LittleHearthscale"
const FOCUS_PATH := RESIDENT_PATH + "/TenantCorner"
const SOURCE := "res://assets_external/design_pack_v1/creatures/M13_Hearthscale.glb"
const CAMERA_SIDE := Vector3(0.38, 0.0, 1.0)
const FACE_TOWARD := Vector3(0.86, 0.0, 0.51)
const LOOK := "Inspect the Hearthscale in its warming box"

var layer: Node
var wool: Node3D
var body: Node3D
var rig: Skeleton3D
var animator: AnimationPlayer
var focus: Marker3D
var head := -1
var sleep_clip: StringName
var investigate_clip: StringName
var revealing := false
var reduced := false
var requested_pack := ""
var invalid_asset := false


static func earned(state: Node) -> bool:
	return is_instance_valid(state) and state.get_flag("novel_warming_box_left", false) == true


static func project(owner: Node, station: Node3D, opened: bool) -> bool:
	var box := station.get_node_or_null(BOX_PATH) as Node3D
	if box == null: return false
	var tenant = box.get_node_or_null("LittleHearthscale")
	if tenant == null:
		tenant = new()
		tenant.name = "LittleHearthscale"
		tenant.layer = owner
		tenant.wool = box.get_node("DampWool")
		tenant.position = Vector3(-0.015, Box.BASE_HEIGHT, -0.055)
		tenant.scale = Vector3.ONE * 0.62
		box.add_child(tenant)
	if not opened:
		station.prompt = station.state_label
		tenant.cover()
		tenant._resource_available()
		return false
	station.prompt = LOOK
	station.state_label = ""
	station.display_name = "Hearthscale in its warming box"
	if not tenant.revealing: Box.draw_clear(tenant.wool, 1.0)
	return tenant._hydrate()


static func look(owner: Node, station: Node3D) -> void:
	var game: Node = owner.game
	if game.current_zone_id != "hearthward" or owner.stations.get(STATION) != station or not earned(game.story_state): return
	if not station.is_visible_in_tree() or not station.is_interaction_enabled() or not owner.pending.is_empty(): return
	if not is_instance_valid(game.player) or station.global_position.distance_squared_to(game.player.global_position) > 10.24: return
	if owner.owner_director.has_node("CinematicDirection") or game.hud._gameplay_surface_blocked(): return
	var point := station.get_node_or_null(FOCUS_PATH) as Node3D
	if not is_instance_valid(point) or not point.is_visible_in_tree(): return
	var box := station.get_node(BOX_PATH) as Node3D
	var shot := {"subject":"part:" + FOCUS_PATH, "framing":"insert", "include_player":false, "target_height":0.0,
		"axis":box.global_basis * CAMERA_SIDE, "distance":1.24, "seconds":3.9,
		"caption":"The wool hangs over the side. The little Hearthscale rests in the open box."}
	Director.look_at_landmark(owner, game, "hearthward_warming_box", station, shot, "The Hearthscale’s corner")


func _ready() -> void:
	var game: Node = layer.game
	if game.runtime_packs != null:
		game.runtime_packs.pack_ready.connect(_pack_ready)
		game.runtime_packs.pack_cancelled.connect(_pack_cancelled)
		game.runtime_packs.pack_failed.connect(_pack_failed)
	if game.input_router != null and game.input_router.settings_manager != null:
		var settings: Node = game.input_router.settings_manager
		reduced = bool(settings.settings.get("reduced_motion", false))
		settings.changed.connect(_settings_changed)
	visibility_changed.connect(_rest)


func _resource_available() -> bool:
	var game: Node = layer.game
	if not is_instance_valid(game.asset_helper): return false
	var path: String = game.asset_helper.role_resource_path("hearthscale", true)
	if path.is_empty(): return false
	if ResourceLoader.exists(path): return true
	var packs: Node = game.runtime_packs
	if packs != null and requested_pack.is_empty():
		var id: String = packs.actor_pack("hearthscale")
		if not id.is_empty() and not packs.get_pack(id).is_empty():
			requested_pack = id
			packs.request_pack(id, 20)
	return false


func _pack_ready(id: String) -> void:
	if id == requested_pack and is_instance_valid(layer) and is_inside_tree():
		layer.schedule_refresh()


func _pack_cancelled(id: String) -> void:
	if id != requested_pack: return
	requested_pack = ""
	var game: Node = layer.game
	if game.current_zone_id == "hearthward" and not game.zone_transition_pending and is_instance_valid(game.zone_root) and game.zone_root.is_ancestor_of(self):
		layer.schedule_refresh()


func _pack_failed(id: String, _reason: String) -> void:
	# A later visit/refresh can make a bounded retry through the pack manager.
	if id == requested_pack: requested_pack = ""


func _hydrate() -> bool:
	if is_instance_valid(body): return true
	if invalid_asset or not _resource_available(): return false
	var helper = layer.game.asset_helper
	var native := helper.spawn_visual_role("hearthscale", "enemies") as Node3D
	if native == null: return false
	var path: String = helper.role_resource_path("hearthscale", true)
	var source := str(native.get_meta("prepared_actor_source", path))
	var skeletons := native.find_children("*", "Skeleton3D", true, false)
	var players := native.find_children("*", "AnimationPlayer", true, false)
	if source == SOURCE and not skeletons.is_empty() and not players.is_empty():
		rig = skeletons[0] as Skeleton3D
		animator = players[0] as AnimationPlayer
		for index in rig.get_bone_count():
			if str(rig.get_bone_name(index)).to_lower().ends_with("head"):
				head = index
				break
		for clip: StringName in animator.get_animation_list():
			match str(clip).get_file():
				"Sleep": sleep_clip = clip
				"Investigate": investigate_clip = clip
	if head < 0 or sleep_clip == &"" or investigate_clip == &"":
		invalid_asset = true
		native.free()
		return false
	body = native
	add_child(body)
	focus = Marker3D.new()
	focus.name = "TenantCorner"
	add_child(focus)
	animator.animation_finished.connect(_loop_sleep)
	_rest()
	return true


func _pose(clip: StringName, fraction: float) -> void:
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.active = true
	animator.play(clip, 0.0)
	animator.seek(animator.get_animation(clip).length * fraction, true)
	animator.advance(0.0)
	rig.force_update_all_bone_transforms()
	rotation.y = 0.0
	var toward := to_local(rig.to_global(rig.get_bone_global_pose(head).origin)).slide(Vector3.UP)
	if not toward.is_zero_approx(): rotation.y = atan2(FACE_TOWARD.x, FACE_TOWARD.z) - atan2(toward.x, toward.z)
	var head_at := rig.to_global(rig.get_bone_global_pose(head).origin)
	focus.global_position = head_at.lerp(get_parent_node_3d().to_global(Vector3(-0.11, 0.23, 0.0)), 0.35)


func reveal() -> void:
	revealing = true
	_pose(investigate_clip if reduced else sleep_clip, 0.28 if reduced else 0.38)
	Box.draw_clear(wool, 1.0 if reduced else 0.0)


func settle() -> void:
	revealing = false
	if not is_instance_valid(body) or not is_inside_tree(): return
	Box.draw_clear(wool, 1.0)
	_rest()


func cover() -> void:
	revealing = false
	Box.draw_clear(wool, 0.0)
	if is_instance_valid(body):
		focus.free()
		body.free()
		body = null
		head = -1
		sleep_clip = &""
		investigate_clip = &""


func _rest() -> void:
	if not is_inside_tree() or not is_instance_valid(body) or not is_instance_valid(focus) or not focus.is_inside_tree() or revealing: return
	_pose(sleep_clip, 0.38)
	if reduced or not is_visible_in_tree():
		animator.pause()
	else:
		animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


func _loop_sleep(clip: StringName) -> void:
	if clip == sleep_clip and not revealing and not reduced and is_visible_in_tree():
		animator.play(sleep_clip, 0.0)


func _settings_changed(values: Dictionary) -> void:
	var next := bool(values.get("reduced_motion", false))
	if next == reduced: return
	reduced = next
	if reduced and revealing and is_instance_valid(body):
		_pose(investigate_clip, 0.28)
		Box.draw_clear(wool, 1.0)
	else:
		_rest()
