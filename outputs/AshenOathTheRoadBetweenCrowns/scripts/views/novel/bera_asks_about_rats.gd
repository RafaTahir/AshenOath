extends MeshInstance3D

## The street sweeper is the same mesh from the breakfast work. Only the
## uppermost original skin weights are live. Both hands stay on their loads.
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const STATION := "novel_boots_and_supper_1"
const ID := "bera_and_the_sword"
const TITLE := "Bera by the soup pot"
const LABEL := "Listen to Bera before she goes"
const LAST := "scene:bera_and_the_sword:0:inspect:2"
const SIGHT := [^"BeraAtThePot/StreetSweeper", ^"BeraAtThePot/StreetBroom", ^"BeraAtThePot/BreadForTheHouse"]
const WORDS := ["Bera looks at Kael’s sword. “Can you do anything about rats?”",
	"Kael: “With this? It would be expensive.”", "Bera: “Everything is.”"]
var joints: Skeleton3D
var centers := PackedVector3Array()
var front := Vector3.BACK
var right := Vector3.RIGHT
var blade_angles := Vector2.ZERO
var kael_angles := Vector2.ZERO

func _ready() -> void:
	if mesh == null or not mesh.has_meta("breakfast_face_bones"): return
	var names: PackedStringArray = mesh.get_meta("breakfast_face_bones")
	centers = mesh.get_meta("breakfast_face_centers")
	if names.size() != 12 or centers.size() != names.size(): return
	joints = Skeleton3D.new()
	joints.name = "BerasListeningFace"
	add_child(joints)
	var binding := Skin.new()
	for i in names.size():
		joints.add_bone(names[i])
		# Fixed, neck, head, followed by the original paired eyes, brows,
		# jaw and lids. Their posed centers are in the mesh's baked frame.
		var parent := -1 if i == 0 else (i - 1 if i < 3 else 2)
		var relative := centers[i]
		if parent >= 0:
			joints.set_bone_parent(i, parent)
			relative -= centers[parent]
		joints.set_bone_rest(i, Transform3D(Basis.IDENTITY, relative))
		binding.add_named_bind(names[i], Transform3D(Basis.IDENTITY, -centers[i]))
	joints.reset_bone_poses()
	skin = binding
	skeleton = get_path_to(joints)
	front = Vector3(mesh.get_meta("forward")).slide(Vector3.UP).normalized()
	right = Vector3.UP.cross(front).normalized()

static func waiting(game: Node) -> bool:
	if game.current_zone_id != "greyfen" or game.story_state.get_flag("novel_done_boots_and_supper", false) != true: return false
	if not game.quests.is_active("main_road_of_crows"): return false
	if game.progression != null and game.progression.visited_sectors.get("wychwood", false) == true: return false
	if game.seamless_world != null and game.seamless_world.discovered_sectors.get("wychwood", false) == true: return false
	for objective in ["bram", "sella", "oren", "drag_marks", "fight_ghoulkin"]:
		if game.quests.is_objective_done("main_road_of_crows", objective): return false
	# While the final line is on screen keep her physically present. On
	# leaving the shot the same saved history row lets her go on her way.
	var layer := game.zone_root.get_node_or_null("StoryActivities/NovelScenes") as Node
	var playing := layer.get_node_or_null("CinematicDirection") as Director if layer != null else null
	if playing != null and playing.scene_id == ID: return true
	if not is_instance_valid(game.hud): return false
	for row: Dictionary in game.hud.text_history.entries:
		if row.get("source_id", "") == LAST: return false
	return true

static func with_her_things(area: Node3D) -> bool:
	var bera := area.get_node_or_null(SIGHT[0]) as MeshInstance3D
	var broom := area.get_node_or_null(SIGHT[1]) as Node3D
	var bread := area.get_node_or_null(SIGHT[2]) as Node3D
	if bera == null or bera.mesh == null or not bera.mesh.has_meta("breakfast_face_centers") or broom == null or bread == null: return false
	bera.set_blend_shape_value(0, 0.)
	bera.set_blend_shape_value(1, 0.)
	bera.set_blend_shape_value(2, 1.)
	broom.transform = bera.mesh.get_meta("broom_held")
	bread.transform = bera.mesh.get_meta("bread_held")
	area.display_name = "Bera at Nessa’s"
	area.state_label = LABEL
	return true

static func listen(layer: Node, area: Node3D) -> void:
	var game: Node = layer.game
	if not waiting(game) or not layer.pending.is_empty() or not area.is_interaction_enabled() or not area.is_visible_in_tree(): return
	if layer.stations.get(STATION) != area or not game.zone_root.is_ancestor_of(area) or not is_instance_valid(game.player): return
	if not game.input_router.is_gameplay_context() or game.get_tree().paused or game._story_has_active_combat(): return
	if game.player.global_position.distance_to(area.global_position) > 3.6 or layer.has_node("CinematicDirection"): return
	var bera = area.get_node_or_null(SIGHT[0])
	if bera == null or not is_instance_valid(bera.joints): return
	bera._speak(layer, area)

func _speak(layer: Node, area: Node3D) -> void:
	var game: Node = layer.game
	var player: Node3D = game.player
	var blade := _blade_point(player)
	var eyes := _player_eyes(player)
	if not blade.is_finite() or not eyes.is_finite():
		game.hud.toast("Bera waits beside the soup pot, her bread tucked against her.")
		return
	var my_eyes := to_global(Vector3(mesh.get_meta("eyes")))
	var forward := (global_basis * front).slide(Vector3.UP).normalized()
	var toward := (eyes - my_eyes).slide(Vector3.UP).normalized()
	if toward.is_zero_approx() or forward.dot(toward) < .04:
		game.hud.toast("Come round to the front of Bera, beside the soup pot.")
		return
	blade_angles = _angles(blade)
	kael_angles = _angles(eyes)
	var side := toward.cross(Vector3.UP)
	if side.dot(forward) < 0.: side = -side
	var across := (side * .80 + toward * .60).normalized()
	var face_axis := (forward * .52 + toward * .48 + side * .25).normalized()
	var still := false
	if game.input_router.settings_manager != null:
		still = bool(game.input_router.settings_manager.settings.get("reduced_motion", false))
	var shots: Array[Dictionary] = []
	var center := my_eyes - Vector3.UP * .10
	for i in WORDS.size():
		var beat := Delivery.new()
		beat.sweeper = self
		beat.page = i
		beat.reduced = still
		var wide := i == 0 and not still
		beat.focus = center.lerp(blade, .42) if wide else center
		var distance := 1.05
		if wide:
			var span := center.distance_to(blade)
			var screen: Vector2 = game.get_viewport().get_visible_rect().size
			var aspect := maxf(screen.x / maxf(1., screen.y), .55)
			distance = clampf(.56 + span * 1.15 / minf(1.35, aspect), 1.22, 3.25)
		shots.append({"subject":"node:BerasLook", "site_arrangement":beat, "framing":"reaction",
			"axis":across if wide else face_axis, "include_player":wide, "distance":distance,
			"seconds":[2.5, 2.1, 1.55][i], "target_height":0., "caption":WORDS[i]})
	if Director.play_landmark_sequence(layer, game, ID, 0, area, shots, TITLE):
		var showing := layer.get_node_or_null("CinematicDirection") as Director
		if showing != null: showing.tree_exited.connect(layer.refresh, CONNECT_DEFERRED | CONNECT_ONE_SHOT)

func _angles(target: Vector3) -> Vector2:
	var from := Vector3(mesh.get_meta("eyes"))
	var d := (to_local(target) - from).normalized()
	return Vector2(clampf(atan2(d.dot(right), d.dot(front)), -.98, .98),
		clampf(-asin(clampf(d.y, -1., 1.)), -.38, .65))

static func _blade_point(player: Node) -> Vector3:
	if player.equipment_loadout == null or player.equipment_loadout.is_transitioning(): return Vector3.INF
	# In the resting loadout the actual steel remains in its back scabbard.
	# If he is holding a different blade, it is that one she can look at.
	var drawn: bool = player.weapon_mode == "sword" and not player.sword_sheathed
	var id := str(player.get_selected_blade_id()) if drawn else "steel"
	var slot := (player.blade_hand_visuals.get(id) if drawn else player.blade_back_visuals.get(id)) as Node3D
	if slot == null or not slot.is_visible_in_tree(): return Vector3.INF
	for child in slot.find_children("*", "MeshInstance3D", true, false):
		var visual := child as MeshInstance3D
		if visual.mesh != null and visual.layers != 0 and visual.is_visible_in_tree():
			# The authored blade descends along local -Y; the housed grip is
			# above the guard, so no gaze is aimed inside the leather sheath.
			return slot.to_global(Vector3(0., -.23 if drawn else .085, 0.))
	return Vector3.INF

static func _player_eyes(player: Node) -> Vector3:
	if not is_instance_valid(player.visual_root): return Vector3.INF
	var skeleton_at: Skeleton3D = player._find_skeleton(player.visual_root)
	if skeleton_at == null: return Vector3.INF
	var left := skeleton_at.find_bone("Face_Eye_L")
	var right_eye := skeleton_at.find_bone("Face_Eye_R")
	if left < 0 or right_eye < 0:
		var head := skeleton_at.find_bone("Head")
		return skeleton_at.to_global(skeleton_at.get_bone_global_pose(head).origin) if head >= 0 else Vector3.INF
	return skeleton_at.to_global(skeleton_at.get_bone_global_pose(left).origin.lerp(skeleton_at.get_bone_global_pose(right_eye).origin, .5))

func _pose(neck_aim: Vector2, eye_aim: Vector2, brow: float, jaw: float, lid: float, tilt: float) -> void:
	if not is_instance_valid(joints): return
	var yaw := neck_aim.x
	var pitch := neck_aim.y
	joints.set_bone_pose_rotation(1, Quaternion(Vector3.UP, yaw * .32) * Quaternion(right, pitch * .30))
	joints.set_bone_pose_rotation(2, Quaternion(Vector3.UP, yaw * .46) * Quaternion(right, pitch * .46) * Quaternion(front, tilt))
	var dart := eye_aim - Vector2(yaw * .78, pitch * .76)
	var glance := Quaternion(Vector3.UP, clampf(dart.x, -.34, .34)) * Quaternion(right, clampf(dart.y, -.33, .33))
	for eye: int in [3,4]: joints.set_bone_pose_rotation(eye, glance)
	joints.set_bone_pose_position(5, centers[5] - centers[2] + Vector3.UP * brow)
	joints.set_bone_pose_position(6, centers[6] - centers[2] + Vector3.UP * brow * .48)
	joints.set_bone_pose_rotation(7, Quaternion(right, jaw))
	for id: int in [8,9,10,11]:
		var shift := -.0048 if id < 10 else .0014
		joints.set_bone_pose_position(id, centers[id] - centers[2] + Vector3.UP * shift * lid)

## The journal can repeat the heard final reply on its own Bera. Resolve the
## remembered listener in the same native head frame as the original line.
func remember_last_reply(observer: Vector3, fraction: float, reduced: bool) -> void:
	kael_angles = _angles(observer)
	deliver(2, fraction, reduced)

func deliver(page: int, t: float, reduced: bool) -> void:
	if reduced:
		_pose(kael_angles * .72, kael_angles, .0018, 0., .13, -.016)
		return
	match page:
		0:
			var eye := smoothstep(.0, .19, t)
			var turn := smoothstep(.06, .48, t)
			var question := sin(PI * smoothstep(.31, .91, t))
			_pose(blade_angles * turn, blade_angles * eye, .0037 * question,
				.056 * question * (.55 + .45 * absf(sin(t * 15.))), 0., -.022 * turn)
		1:
			var eye := smoothstep(.04, .27, t)
			var head := smoothstep(.12, .70, t)
			_pose(blade_angles.lerp(kael_angles, head), blade_angles.lerp(kael_angles, eye),
				.0012 * head, 0., .22 * sin(PI * head), lerpf(-.022, .012, head))
		2:
			var reply := sin(PI * smoothstep(.15, .65, t))
			var leave := smoothstep(.65, 1., t)
			_pose(kael_angles * (1. - .63 * leave), kael_angles * (1. - .84 * leave),
				.0012 * (1. - leave), .049 * reply, .24 * reply, .012 * (1. - leave))

class Delivery extends RefCounted:
	var sweeper
	var page := 0
	var reduced := false
	var focus := Vector3.ZERO
	func bind_site(_game: Node, area: Node3D, _shot: Dictionary) -> bool:
		return is_instance_valid(sweeper) and area.is_ancestor_of(sweeper) and sweeper.is_visible_in_tree()
	func dress(stage: Node3D) -> void:
		if not is_instance_valid(sweeper): return
		var mark := Marker3D.new()
		mark.name = "BerasLook"
		stage.add_child(mark)
		mark.global_position = focus
		sweeper.deliver(page, 0., reduced)
		if not reduced:
			var beat := stage.create_tween()
			beat.tween_method(_turn, 0., 1., [2.35, 1.98, 1.45][page])
		stage.tree_exiting.connect(_release, CONNECT_ONE_SHOT)
	func _turn(t: float) -> void:
		if is_instance_valid(sweeper): sweeper.deliver(page, t, false)
	func _release() -> void:
		if is_instance_valid(sweeper) and is_instance_valid(sweeper.joints):
			sweeper.joints.reset_bone_poses()
