extends RefCounted

const Composition = preload("res://scripts/views/novel/cinematic_shot.gd")

# A fixed prop arrangement can serve the whole passage. Performed scenes keep
# staging their successive poses while the lens and the player's mask hold.
var stage_index := -1
var _primary := 0
var _secondary := -1
var _weight := 0.5
var _distance := 0.0
var _wide := false
var _include_player := false
var _shots: Array

func _init(scene_id: String, beat: int, shots: Array) -> void:
	_shots = shots
	_include_player = shots.any(Composition.includes_player)
	if shots.size() == 1:
		stage_index = 0
		return
	if scene_id in ["bog_memory_destroyed", "bog_memory_preserved", "bog_memory_returned"]:
		# The fallen weed and the core's chosen fate share one still patch of ground.
		_tableau(1, 0, 0.40, 1.14)
		return
	if scene_id.begins_with("spring_"):
		# The actual public table, watch post, seed rows or mended chair.
		_tableau(1, 0, 0.20, 2.12)
		return
	if scene_id == "hearthward_first_watch":
		# Hold the whole posted rota with the notch on its outer upright.
		_tableau(1, 0, 0.09, maxf(2.38, float(shots[1].get("distance", 2.38))))
		return
	match "%s/%d" % [scene_id, beat]:
		"bera_and_the_sword/0":
			# Stay on Bera with her two parcels of work visible from the brow down.
			_tableau(1, -1, 0., 1.05)
		"tor_wrist/2":
			# Tor's square and both ends of Nera's grip share the same sill.
			_tableau(0, 2, .49, 2.0)
		"willow_frame/4":
			if shots.size() == 3 and shots[1].get("subject") == "node:MirasFingersAtTheGraves":
				# Hold their hands, the real folded coat and the graves in one view.
				_tableau(1, 2, .26, 3.50)
			else: _wide = true
		"gate_hub/1":
			# Keep the driver and the repaired rim together for both captions.
			_tableau(0, 1, .48, 2.7)
		"greyfen_cart_pin/0":
			# One still close-up includes the polished eye and the crack.
			_tableau(0, 1, .23, .43)
		"lantern_first_meal_central/0", "lantern_first_meal_households/0":
			# Keep both the food and its book or basket in one stationary view.
			_tableau(0, 1, 0.5, 1.55)
		"open_road_handover/1":
			# Keep the first repair entry in the frame with Rook beside the tray.
			_tableau(1, 0, 0.24, 1.75)
		"short_track/1":
			# Keep the little heels in front of the water where they run out.
			_tableau(0, 1, 0.27, 1.30)
		"dry_floor/2":
			# The branch-specific screen and the cup share the actual bed.
			_tableau(0, 1, 0.40, 2.05)
		"loaned_bell/0":
			_tableau(0, 1, 0.35, 1.38)
		"bell_return/0":
			# Only an earned rubbing has a second setup. It already stands
			# beside the real bell on its peg, rather than beside the NPC.
			_tableau(0, 1, 0.47, 1.19)
			stage_index = 1
		"graves_in_spring/0":
			_tableau(1, 0, 0.26, 0.28)
		"graves_in_spring/1":
			_tableau(0, 1, 0.08, 1.85)
			stage_index = 1 # The settled light reaches the third flower.
		"omitted_return/1":
			# Keep Vale’s poised hand, the unmarked sheet and Nera’s open side in one view.
			if shots.size() >= 3: _tableau(2,1,.37,2.40)
		"north_drain/2":
			# Hold the edge of Vale’s real copy desk and the stool in one frame.
			_tableau(1, 0, 0.12, 2.08)
		"levy_inventory/1":
			# Keep the bracelets and the opening of the little shoe together.
			_tableau(0, 1, 0.47, 1.30)
		"freight_sill/1":
			# Leave the empty end of the yielding timber in the shot.
			_tableau(0, 1, 0.18, 2.05)
		"chain_wedge/0":
			_tableau(0, 1, .40, 1.62)
		"chain_wedge/2":
			_tableau(1, 0, .43, 1.65)
		"blanket_count/0":
			_tableau(0, 2, .12, 2.55)
		"two_doors/1":
			if shots.size() >= 3: _tableau(2, 1, 0.26, 3.05)
			else: _tableau(1, 0, 0.27, 2.72)
		"tally_house/1":
			_tableau(0, 1, 0.50, 0.88)
		"seals/0", "seals/2":
			_tableau(0, 1, 0.46, 0.72)
		"rook_schedule/2":
			_tableau(1, 0, 0.32, 1.72)
		"pear_and_broth/1":
			_tableau(1, 0, 0.26, 1.95)
		_:
			_wide = true

func _tableau(primary: int, secondary: int, weight: float, distance: float) -> void:
	stage_index = primary
	_primary = primary
	_secondary = secondary
	_weight = weight
	_distance = distance

func compose(game: Node, site: Node3D, stage: Node3D, camera: Composition) -> Dictionary:
	var lead: Dictionary = _shots[_primary]
	var anchor := camera.find_subject(game, site, stage, str(lead.subject))
	# A cast member may be away or their field geometry may have retired.
	# Favor a visible part of this same earned passage before the site.
	if not is_instance_valid(anchor):
		for item: Dictionary in _shots:
			anchor = camera.find_subject(game, site, stage, str(item.subject))
			if is_instance_valid(anchor):
				lead = item
				break
	if not is_instance_valid(anchor):
		return {"subject":"site", "framing":"wide", "include_player":_include_player}
	var view := lead.duplicate()
	view.include_player = _include_player
	if _wide:
		view.framing = "wide"
		view.distance = maxf(2.85, float(lead.get("distance", 3.2)))
		return view
	if _distance > 0.0: view.distance = _distance
	if _secondary < 0: return view
	var second: Dictionary = _shots[_secondary]
	var other := camera.find_subject(game, site, stage, str(second.subject))
	if not is_instance_valid(other) or anchor == other: return view
	var from := point(lead, anchor)
	var to := point(second, other)
	# A resident still at a distant schedule mark does not belong in a close-up.
	if from.distance_squared_to(to) > 16.0: return view
	view.still_focus = from.lerp(to, _weight)
	var viewport: Vector2 = game.get_viewport().get_visible_rect().size
	if viewport.x > 0.0 and viewport.y > viewport.x:
		var axis: Vector3 = view.get("axis", Vector3.BACK)
		var side := axis.cross(Vector3.UP).normalized()
		var aspect := viewport.x / viewport.y
		var fov := 37.0 if view.framing == "insert" else 57.0
		var extent := absf((to - from).dot(side)) * maxf(_weight, 1.0 - _weight)
		# Composition applies its normal portrait pullback after this fit.
		var fit := (extent + 0.06) / (tan(deg_to_rad(fov * 0.5)) * aspect * minf(1.7, 1.0 / aspect))
		view.distance = maxf(float(view.distance), fit)
	return view

static func point(shot: Dictionary, subject: Node3D) -> Vector3:
	var id := str(shot.get("subject", "site"))
	var height := 0.0 if id.begins_with("node:") else (0.75 if id == "site" else 1.44)
	return subject.global_position + Vector3.UP * float(shot.get("target_height", height))
