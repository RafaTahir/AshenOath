extends RefCounted

const Cast = preload("res://scripts/views/novel/field_cast.gd")
const Presence = preload("res://scripts/character_presence.gd")
const ActorPerformance = preload("res://scripts/story_performance.gd")

var subject: Node3D
var focus := Vector3.ZERO
var _opening_fov_offset := 0.0
var _settled_fov := 51.0
var claimed: Node3D
var _avatar: Node3D
var _tree: SceneTree
var _avatar_layers := {}
var _interior_camera: Camera3D
var _interior_rig: Node3D
var _doorway_pose := Transform3D.IDENTITY
var _doorway_fov := 0.0

static func includes_player(shot: Dictionary) -> bool:
	return str(shot.get("subject", "")) in ["player", "actor:kael", "actor:player"] or bool(shot.get("include_player", false))

## A conversation result has already been committed. Only take its optional
## reaction shot when the same speaker is present and free to perform it.
static func prepare_speaker_reaction(zone: Node3D, site: Node3D, shot: Dictionary) -> bool:
	var id := str(shot.get("subject", ""))
	if not id.begins_with("actor:") or Cast.resident(zone, id.trim_prefix("actor:")) != site: return false
	if not site.is_visible_in_tree() or Presence.has_protected_owner(site): return false
	var driver := site.find_child("CharacterAnimationDriver", true, false)
	var face := site.find_child("CharacterFaceDriver", true, false)
	if driver == null or not driver.is_valid() or driver.dead or driver.has_active_action() or driver.story_dialogue_active: return false
	if face == null or not is_instance_valid(face.head_modifier) or not driver.character_root.is_visible_in_tree(): return false
	# Keep the face in three-quarter view even if the player answered while
	# the conversation's turn toward Kael was still settling.
	var forward := Vector3.BACK if bool(site.get_meta("source_forward_positive_z", false)) else Vector3.FORWARD
	forward = (site.global_basis * (site.get_meta("cast_forward_axis", forward) as Vector3)).slide(Vector3.UP).normalized()
	shot.axis = (forward + forward.cross(Vector3.UP) * 0.28).normalized()
	shot.target_height = Presence.eye_height(site) - 0.09
	return true

func mask_foreground_player(player: Node3D, shot: Dictionary) -> void:
	if includes_player(shot): return
	_avatar = player.get("visual_root") as Node3D
	if not is_instance_valid(_avatar):
		# A prepared cast can mount the mapped player skin directly.
		var driver := player.get("animation_driver") as Node
		if is_instance_valid(driver) and player.is_ancestor_of(driver): _avatar = driver.get_parent() as Node3D
	if not is_instance_valid(_avatar) or _avatar == player or not player.is_ancestor_of(_avatar): return
	_tree = _avatar.get_tree()
	_tree.node_added.connect(_mask_attachment)
	if _avatar is GeometryInstance3D: _mask_attachment(_avatar)
	for visual: Node in _avatar.find_children("*", "GeometryInstance3D", true, false):
		_mask_attachment(visual)

func _mask_attachment(node: Node) -> void:
	var geometry := node as GeometryInstance3D
	if geometry == null or geometry.layers == 0 or not is_instance_valid(_avatar): return
	if geometry != _avatar and not _avatar.is_ancestor_of(geometry): return
	_avatar_layers[weakref(geometry)] = geometry.layers
	geometry.layers = 0

func _named(root: Node, id: String) -> Node3D:
	if not is_instance_valid(root): return null
	var target := root.find_child(id, true, false) as Node3D
	return target if is_instance_valid(target) and target.is_visible_in_tree() and not target.is_queued_for_deletion() else null

func find_subject(game: Node, site: Node3D, stage: Node3D, id: String) -> Node3D:
	if id == "site": return stage
	if id in ["player", "actor:kael", "actor:player"]: return game.player
	if id.begins_with("actor:"):
		var actor := Cast.resident(game.zone_root, id.trim_prefix("actor:"))
		if not is_instance_valid(actor): actor = _named(game.zone_root, "FieldActor_" + id.trim_prefix("actor:"))
		return actor if is_instance_valid(actor) and actor.is_visible_in_tree() else null
	if id.begins_with("part:") and is_instance_valid(site):
		var part := site.get_node_or_null(NodePath(id.trim_prefix("part:"))) as Node3D
		return part if is_instance_valid(part) and site.is_ancestor_of(part) and part.is_visible_in_tree() and not part.is_queued_for_deletion() else null
	if id.begins_with("node:"):
		var item := id.trim_prefix("node:")
		var target := _named(stage, item)
		if target == null: target = _named(site, item)
		if target == null: target = _named(game.zone_root, item)
		return target
	return null

func compose(game: Node, site: Node3D, stage: Node3D, shot: Dictionary, reduced: bool) -> void:
	var rig: Node3D = game.camera_rig
	var player: Node3D = game.player
	var framing := str(shot.get("framing", "wide"))
	var id := str(shot.get("subject", "site"))
	subject = find_subject(game, site, stage, id)
	var actor: Node3D = subject if id == "player" or id.begins_with("actor:") else null
	if subject == null: subject = stage
	_gesture(actor, stage, game, str(shot.get("gesture", "")), reduced)
	var height := float(shot.get("target_height", 0.0 if id.begins_with("node:") else (1.44 if actor != null else 0.75)))
	focus = subject.global_position + Vector3.UP * height
	if reduced and shot.has("still_focus"): focus = shot.still_focus
	if shot.has("interior_eye"):
		var eye := site.get_node_or_null(shot.interior_eye) as Marker3D
		if eye != null and eye.get_parent() == site and subject.get_parent() == site and eye.is_visible_in_tree():
			# An authored room inside a solid exterior collider has its own
			# stationary camera mark. Ordinary world shots still use the rig sweep.
			_interior_camera = rig.camera
			_interior_rig = rig
			_doorway_pose = _interior_camera.global_transform
			_doorway_fov = _interior_camera.fov
			var size: Vector2 = game.get_viewport().get_visible_rect().size
			var aspect := maxf(0.1, size.x / maxf(size.y, 1.0))
			var vertical := maxf(tan(deg_to_rad(25.0)), tan(deg_to_rad(15.0)) / aspect)
			var spread := vertical * aspect if _interior_camera.keep_aspect == Camera3D.KEEP_WIDTH else vertical
			_interior_camera.fov = clampf(rad_to_deg(2.0 * atan(spread)), 30.0, 100.0)
			_interior_camera.look_at_from_position(eye.global_position, focus, Vector3.UP)
			_interior_camera.reset_physics_interpolation()
			return
	var axis := (player.global_position - stage.global_position).slide(Vector3.UP)
	if axis.length_squared() < 0.1: axis = rig.camera.global_basis.z.slide(Vector3.UP)
	if axis.is_zero_approx(): axis = Vector3.BACK
	axis = axis.normalized()
	var fixed: Vector3 = shot.get("axis", Vector3.ZERO)
	if not fixed.slide(Vector3.UP).is_zero_approx(): axis = fixed.slide(Vector3.UP).normalized()
	var side := axis.cross(Vector3.UP)
	if fixed.is_zero_approx() and side.dot(rig.camera.global_position - focus) < 0.0: side = -side
	var distance := 3.4
	var rise := 0.7
	var fov := 51.0
	match framing:
		"wide", "pair":
			var separation := player.global_position.distance_to(focus)
			if framing == "pair" and includes_player(shot) and separation < 6.0:
				focus = focus.lerp(player.global_position + Vector3.UP * 1.15, 0.35)
			distance = 4.7 if framing == "wide" else maxf(3.1, 1.0 + separation)
			fov = 57.0
		"reaction":
			distance = 2.15
			rise = 0.20
			fov = 40.0
		"insert":
			distance = 0.96
			rise = 0.62
			fov = 37.0
	if shot.has("distance"):
		var authored := maxf(0.25, float(shot.distance))
		if framing == "insert": rise *= authored / distance
		distance = authored
	var viewport_size: Vector2 = game.get_viewport().get_visible_rect().size
	if viewport_size.x < viewport_size.y:
		distance *= minf(1.7, viewport_size.y / maxf(viewport_size.x, 1.0))
	var look_from := (axis + side * (0.85 if framing == "pair" else 0.45)).normalized()
	if not fixed.is_zero_approx(): look_from = axis
	elif actor == player: look_from = (-axis + side * 0.45).normalized()
	if framing == "insert" and shot.has("elevation_degrees"):
		var elevation := deg_to_rad(clampf(float(shot.elevation_degrees), 0.0, 80.0))
		rise = distance * sin(elevation)
		distance *= cos(elevation)
	var wanted := focus + look_from * distance + Vector3.UP * rise
	var point: Vector3 = rig._resolve_dialogue_camera(focus, wanted, subject)
	rig._dialogue_focus = focus
	rig._place_dialogue_camera(point)
	rig._look_at_dialogue_point(focus)
	_settled_fov = fov
	_opening_fov_offset = 0.0 if reduced else float(shot.get("opening_fov_offset", 0.0))
	rig.camera.fov = fov + _opening_fov_offset

func settle_lens(camera: Camera3D, progress: float) -> void:
	if _opening_fov_offset == 0.0:
		return
	var blend := smoothstep(0.16, 0.84, progress)
	camera.fov = _settled_fov + (1.0 - blend) * _opening_fov_offset

func _gesture(actor: Node3D, stage: Node3D, game: Node, gesture: String, reduced: bool) -> void:
	if reduced or gesture.is_empty() or not is_instance_valid(actor) or Presence.has_protected_owner(actor): return
	var driver := actor.find_child("CharacterAnimationDriver", true, false)
	if not is_instance_valid(driver) or driver.dead or driver.has_active_action() or driver.story_dialogue_active: return
	ActorPerformance.begin_actor(actor, stage if actor == game.player else game.player, game.story_state)
	var performance := actor.get_node_or_null("StoryPerformance")
	if not is_instance_valid(performance) or not performance.active: return
	claimed = actor
	performance.process_mode = Node.PROCESS_MODE_PAUSABLE
	for node: Node in performance.saved_modes:
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
	driver.play_story_gesture(gesture, 0.9)
	if is_instance_valid(performance.face): performance.face.play_story_gesture(gesture)

func release() -> void:
	# Start the normal release on the cart road, so its blend never sweeps
	# through the solid wall on Skip, normal completion or a lost scene.
	if is_instance_valid(_interior_camera) and _interior_camera.is_inside_tree() and is_instance_valid(_interior_rig) and _interior_rig.camera == _interior_camera and _interior_rig._dialogue_frame_key == "cinematic":
		_interior_camera.global_transform = _doorway_pose
		_interior_camera.fov = _doorway_fov
		_interior_camera.reset_physics_interpolation()
	_interior_camera = null
	_interior_rig = null
	if is_instance_valid(_tree) and _tree.node_added.is_connected(_mask_attachment):
		_tree.node_added.disconnect(_mask_attachment)
	for reference: WeakRef in _avatar_layers:
		var geometry := reference.get_ref() as GeometryInstance3D
		if is_instance_valid(geometry) and geometry.layers == 0:
			geometry.layers = int(_avatar_layers[reference])
	_avatar_layers.clear()
	_avatar = null
	_tree = null
	if is_instance_valid(claimed):
		ActorPerformance.finish_actor(claimed)
	claimed = null
