extends "res://scripts/interactable.gd"

## A look at the ledger and the four objects already laid out on Anwen’s table.
## The recovery transaction still belongs to Wychwood and the village report.
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Layout = preload("res://scripts/hud_layout_policy.gd")
const STATION := "brams_purse_at_the_shrine"
const LABEL := "Look inside Bram’s purse"
const TOPIC := "rook_brams_ledger"
const DISPLAY := ^"AnwenCareTable/BramsReturnedThings"
const CONTENTS := ^"Purse/ThreeCoinsAndButton"
const PIECES := [^"BroadCoin", ^"ClippedCoin", ^"LittleCoin", ^"HornButton"]
const PAGE_WORDS := "Lamp oil, barley, a mallet returned. Bram kept the figures in his freight book."
const PURSE_WORDS := "Three coins lie in the open purse. Beside them is a horn button."
const TOGETHER := "Bram’s open freight book lists lamp oil, barley and a returned mallet. Beside it, his purse holds three coins and a horn button."

var game: Node
var display: Node3D
var running: WeakRef

static func install(host: Node, returned: Node3D) -> void:
	if not is_instance_valid(returned) or returned.has_node(STATION): return
	var coins := returned.get_node_or_null(CONTENTS) as Marker3D
	var table := returned.get_parent_node_3d()
	if coins == null or table == null or not is_instance_valid(host.zone_root) or host.zone_root.get_node_or_null(DISPLAY) != returned: return
	var site := new()
	site.game = host
	site.display = returned
	site.setup(STATION, "field_observation", LABEL)
	site.display_name = "Bram’s purse"
	site.build_collision(.78)
	returned.add_child(site)
	# Stand to the right of Anwen's front work mark. Use still points directly
	# to the purse instead of asking the player to step inside the solid table.
	site.global_position = table.to_global(Vector3(.59,.62,.38))
	site.set_meta("interaction_anchor", site.to_local(coins.global_position))
	site.set_meta("interaction_reach", 1.9)
	for key: String in ["SpreadFocus", "SpreadEye", "PurseFocus", "PurseEye"]:
		var mark := Marker3D.new()
		mark.name = key
		site.add_child(mark)
	returned.visibility_changed.connect(site._availability)
	site._availability()
	host._connect_interactable(site)

func get_context_prompt() -> String:
	return LABEL

func get_prompt_model() -> Dictionary:
	var result := super.get_prompt_model()
	result.verb = "Look inside"
	result.subject = "Bram’s purse"
	return result

static func _visible_mesh(mesh: MeshInstance3D) -> bool:
	return is_instance_valid(mesh) and mesh.mesh != null and mesh.layers != 0 and not mesh.is_queued_for_deletion() and mesh.is_visible_in_tree()

static func _items(host: Node, returned: Node3D) -> bool:
	if not is_instance_valid(host) or host.current_zone_id != "greyfen" or not is_instance_valid(host.zone_root): return false
	if not is_instance_valid(returned) or returned != host.zone_root.get_node_or_null(DISPLAY) or not returned.is_visible_in_tree() or returned.is_queued_for_deletion(): return false
	if host.story_state.get_flag("final_choice_completed", false) or host.zone_transition_pending or host.zone_load_request_pending: return false
	var book := returned.get_node_or_null("BramFreightLedger") as Node3D
	var leaf := returned.get_node_or_null("LedgerLeaf") as Marker3D
	var coins := returned.get_node_or_null(CONTENTS) as Marker3D
	var purse := returned.get_node_or_null("Purse") as MeshInstance3D
	if book == null or not book.is_visible_in_tree() or leaf == null or not leaf.is_visible_in_tree(): return false
	if not _visible_mesh(purse) or coins == null or not coins.is_visible_in_tree(): return false
	for piece: NodePath in PIECES:
		if not _visible_mesh(purse.get_node_or_null(piece) as MeshInstance3D): return false
	return true

func _availability() -> void:
	# The producer can hide this display on story refresh, then show this same
	# instance again. Scene visibility never leaves a selectable hidden purse.
	var available := display != null and display.is_visible_in_tree()
	set_interaction_enabled(available)
	if not available and running != null:
		var direction := running.get_ref() as Node
		if direction != null and not direction.is_queued_for_deletion(): direction.skip()

func look(host: Node) -> void:
	if host != game or not is_interaction_enabled() or not _items(host, display) or not is_instance_valid(host.player): return
	if host.player.global_position.distance_squared_to(global_position) > 2.55*2.55 or not host.input_router.is_gameplay_context(): return
	var layer: Node = host.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if layer != null and not layer.pending.is_empty(): return
	if layer == null: layer = self
	var settings: Node = host.input_router.settings_manager
	var reduced: bool = settings != null and bool(settings.settings.get("reduced_motion", false))
	var book_center := _book_center(display)
	var coins := display.get_node(CONTENTS) as Marker3D
	var spread := book_center.lerp(coins.global_position, .43)
	var axis := display.global_basis.z.slide(Vector3.UP).normalized()
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := maxf(.1, viewport_size.x / maxf(1.,viewport_size.y))
	var half_vertical := maxf(tan(deg_to_rad(25.)), tan(deg_to_rad(15.))/aspect)
	var spread_distance := maxf(.49, maxf(.26/(half_vertical*aspect), .15/(half_vertical*.72)))
	var contents_distance := maxf(.25, .095/(half_vertical*aspect))
	var keeper := Cast.registered_actor(host.zone_root, "sister_anwen")
	var spread_fits := _place_lens("Spread", spread, axis, spread_distance, 58., keeper)
	var purse_fits := (not reduced or not spread_fits) and _place_lens("Purse", coins.global_position, axis, contents_distance, 65., keeper)
	var shots: Array = []
	if spread_fits and purse_fits:
		shots.append(_shot("Spread", PAGE_WORDS, 3.1))
		shots.append(_shot("Purse", PURSE_WORDS, 3.5))
	elif spread_fits:
		shots.append(_shot("Spread", TOGETHER, 5.8))
	elif purse_fits:
		shots.append(_shot("Purse", PURSE_WORDS, 3.5))
	else:
		host.hud.toast("Bram’s purse holds three coins and a horn button.", 4.)
		return
	# A voluntary look is read-only. The original roadside evidence continues
	# to own the durable record, including on a loaded journey.
	if Director.play_landmark_sequence(layer, host, STATION, 0, self, shots, ""):
		running = weakref(layer.get_node("CinematicDirection"))

static func _book_center(returned: Node3D) -> Vector3:
	var book := returned.get_node("BramFreightLedger") as Node3D
	var leaf := returned.get_node("LedgerLeaf") as Marker3D
	# The genuine lower corner supplies the height of the open upper spread.
	var height := book.to_local(leaf.global_position).y
	return book.to_global(Vector3(0., height, 0.))

func _place_lens(label: String, focus: Vector3, front: Vector3, distance: float, elevation: float, keeper: Node3D) -> bool:
	for yaw: float in [.08, -.40, .47, -.83, .83, PI]:
		var horizontal := front.rotated(Vector3.UP, yaw)
		var radians := deg_to_rad(elevation)
		var eye := focus + (horizontal*cos(radians) + Vector3.UP*sin(radians))*distance
		if _blocked_person(keeper, focus, eye) or not _clear_ray(display, eye, focus): continue
		var aim := get_node(label+"Focus") as Marker3D
		var lens := get_node(label+"Eye") as Marker3D
		aim.global_position = focus
		lens.global_position = eye
		return true
	return false

static func _shot(key: String, words: String, seconds: float) -> Dictionary:
	# The physical spread sits immediately above the table collider. The two
	# direct sight marks use the same reversible static view as other close
	# interiors; the lens is only placed after a real upward sightline fits.
	return {"subject":"part:"+key+"Focus", "interior_eye":NodePath(key+"Eye"), "include_player":false,
		"framing":"insert", "target_height":0., "seconds":seconds, "caption":words}

static func _clear_ray(subject: Node3D, eye: Vector3, focus: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eye, focus+Vector3.UP*.006, 1 | (1<<6))
	return subject.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

static func _blocked_person(person: Node3D, focus: Vector3, eye: Vector3) -> bool:
	if not is_instance_valid(person) or not person.is_visible_in_tree(): return false
	var at := Vector2(person.global_position.x, person.global_position.z)
	var a := Vector2(focus.x, focus.z)
	var b := Vector2(eye.x, eye.z)
	var closest := Geometry2D.get_closest_point_to_segment(at, a, b)
	return at.distance_squared_to(closest) < .26*.26

static func bind_pages(topic: Dictionary, host: Node) -> void:
	if not is_instance_valid(host) or host.current_zone_id != "greyfen" or not is_instance_valid(host.zone_root): return
	var returned := host.zone_root.get_node_or_null(DISPLAY) as Node3D
	if not _items(host, returned): return
	for page: Dictionary in topic.get("pages", []):
		if page.get("topic_id") == TOPIC and page.get("beat") == "under_cart" and page.get("speaker_id") in ["kael", "player"]:
			page.dialogue_insert = _dialogue_frame.bind(weakref(host), weakref(returned))

static func _dialogue_frame(rig: Node, actor: Node3D, host_ref: WeakRef, display_ref: WeakRef) -> Dictionary:
	var host := host_ref.get_ref() as Node
	var returned := display_ref.get_ref() as Node3D
	if not _items(host, returned) or not is_instance_valid(actor) or actor != Cast.registered_actor(host.zone_root, "rook"): return {}
	var policy: Dictionary = host.hud.state._layout_policy
	if policy.is_empty(): return {}
	var size: Vector2 = policy.canvas_size
	var safe: Rect2 = policy.safe_rect
	var panel: Rect2 = Layout.dialogue_layout(policy, false, 1, 2).frame
	var room := panel.position.y-safe.position.y
	if size.x <= 0. or size.y <= 0. or room < size.y*.16: return {}
	var purse := returned.get_node("Purse") as MeshInstance3D
	var coins := returned.get_node(CONTENTS) as Marker3D
	var leaf := returned.get_node("LedgerLeaf") as Marker3D
	var point := coins.global_position.lerp(leaf.global_position, .25)
	var front := purse.global_basis.z.slide(Vector3.UP).normalized()
	var keeper := Cast.registered_actor(host.zone_root, "sister_anwen")
	var frame_y := (safe.position.y+room*.49)/size.y
	var frame_x := safe.get_center().x/size.x
	var tan_angle := tan(deg_to_rad(18.))
	var aspect := size.x/size.y
	var tangent_y := tan_angle/aspect if rig.camera.keep_aspect == Camera3D.KEEP_WIDTH else tan_angle
	var tangent_x := tangent_y*aspect
	# The Rook topic does not move any participant. The real near page corner
	# and the whole little group of coins share the strip above Kael’s words.
	for bearing: float in [.0, -.42, .48, -.85, .85]:
		var sight := (front.rotated(Vector3.UP,bearing)*.45 + Vector3.UP*.89).normalized()
		var up := (-sight).cross(Vector3.UP).normalized().cross(-sight)
		var right := (-sight).cross(up).normalized()
		var extent_x := .015
		var extent_y := .015
		for where: Vector3 in [leaf.global_position, coins.global_position]:
			extent_x = maxf(extent_x, absf((where-point).dot(right))+.038)
			extent_y = maxf(extent_y, absf((where-point).dot(up))+.027)
		var distance := maxf(.48, maxf(extent_x/(tangent_x*.83*safe.size.x/size.x), extent_y/(tangent_y*.83*room/size.y)))
		if distance > 1.05: continue
		var eye := point + sight*distance
		if _blocked_person(host.player,point,eye) or _blocked_person(actor,point,eye) or _blocked_person(keeper,point,eye): continue
		if not _clear_ray(returned,eye,point): continue
		var aim := point - up*(1.-2.*frame_y)*distance*tangent_y - right*(2.*frame_x-1.)*distance*tangent_x
		# The ordinary camera sweeps its 22 cm probe from the supplied look
		# point to the lens. Keep that point on the same optical ray but above
		# the solid timber; the off-centre projection remains exactly the same.
		var look := eye + eye.direction_to(aim)*.14
		var actual: Vector3 = rig._collide_camera(look,eye)
		if actual.distance_squared_to(eye) > .003: continue
		return {"subject_id":"brams_returned_purse_%d"%returned.get_instance_id(), "fov":36., "eye":actual, "look":look}
	return {}
