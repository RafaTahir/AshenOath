extends Node3D

const Applewood = preload("res://scripts/builders/novel/applewood_spoon.gd")
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const Reach = preload("res://scripts/views/novel/mill_cup_reach.gd")
const STATION := "novel_wooden_spoon_0"
const FIXTURE := ^"LivingWork_vale_community"
const MOUNT := ^"WashhouseApplewood"
const KNIFE_REST := Vector3(-0.054, 0.003, -0.066)
const CUT_START := Vector3(-0.018, 0.016, -0.018)
const LIP := Vector3(-0.018, 0.0041, 0.031)
const LANDED := Vector3(-0.015, 0.0003, 0.060)

var spoon: MeshInstance3D
var knife: Node3D
var grip: Marker3D
var hand: Reach
var curl: MeshInstance3D
var facet: MeshInstance3D
var focus: Marker3D
var carved := false
var advised := false
var working := false
var still := false
var fall_owner := 0

static func _worked(state: Node) -> bool:
	var step: Variant = state.get_flag("novel_step_wooden_spoon", 0)
	var done: Variant = state.get_flag("novel_done_wooden_spoon", false)
	return ((step is int or step is float) and step >= 1) or (done is bool and done)

static func project(layer: Node):
	if layer.zone != "hearthward": return null
	var stand := layer.game.zone_root.get_node_or_null(FIXTURE) as Node3D
	if stand == null: return null
	var work = stand.get_node_or_null(MOUNT)
	var complete := _worked(layer.game.story_state)
	var active: bool = layer.turns.get("wooden_spoon", {}).get("index", -1) == 0
	if not complete and not active:
		if work != null:
			work.cancel_work()
			work.hide()
		return null
	if work == null:
		var top := stand.get_node_or_null("SupportedWorkTable") as MeshInstance3D
		if top == null or top.mesh == null or not top.is_visible_in_tree(): return null
		var bounds := top.transform * top.mesh.get_aabb()
		# The dry records porch is Hearthward's retained washhouse work area.
		# The split applewood fits at the outer end, behind Vale's pen and
		# away from her standing point, sealed packets and hand contacts.
		var corner := Vector3(0.345, bounds.end.y, -0.905)
		if bounds.end.x < corner.x + 0.095 or bounds.position.z > corner.z - 0.176: return null
		work = new()
		work.name = "WashhouseApplewood"
		stand.add_child(work)
		work.position = corner
		work.rotation.y = PI / 2.0
		work._build()
	work.show()
	var coast: Variant = layer.game.story_state.get_flag("novel_mira_coast", false)
	var turned: bool = complete and coast is bool and coast
	if work.carved != complete or work.advised != turned:
		work.carved = complete
		work.advised = turned
		work.fall_owner = 0
		work.cancel_work()
	elif not work.working and work.fall_owner == 0:
		work._rest()
	var area := layer.stations.get(STATION) as Node3D
	if active and is_instance_valid(area):
		area.set_meta("interaction_anchor", area.to_local(work.focus.global_position))
	return work

static func begin(layer: Node, area: Node3D):
	if area.get("interaction_id") != STATION or not layer.work_is_current(area): return null
	var work = project(layer)
	if work == null or work.carved: return null
	var settings = layer.game.input_router.settings_manager
	work.still = settings != null and bool(settings.settings.get("reduced_motion", false))
	work.working = true
	work.advance(0.0)
	if not work.still:
		work.hand = Reach.fit(layer.game.player, work.grip)
		if is_instance_valid(work.hand):
			work.hand.name = "ApplewoodKnifeReach"
			work.hand.weight = 0.0
	return work

func _build() -> void:
	var wood := Craft.material(Color("#b89069"), "wood")
	spoon = _piece(self, "CrookedApplewoodSpoon", Applewood.spoon(), wood)
	facet = _piece(self, "CrossGrainFacet", Craft.box(Vector3(0.007, 0.0014, 0.044)), Craft.material(Color("#dab78b"), "wood"))
	facet.rotation.x = 0.10
	knife = Node3D.new()
	knife.name = "SmallParingKnife"
	add_child(knife)
	_piece(knife, "Steel", Applewood.knife_edge(), Craft.material(Color("#94958b"), "iron"))
	var handle := _piece(knife, "Handle", Craft.box(Vector3(0.067, 0.014, 0.014)), Craft.material(Color("#674a36")))
	handle.position = Vector3(0.079, 0.007, 0.0)
	grip = Marker3D.new()
	grip.name = "HandleGrip"
	knife.add_child(grip)
	grip.position = handle.position
	curl = _piece(self, "ApplewoodCurl", Applewood.shaving(), Craft.material(Color("#ecd1a4"), "wood"))
	focus = Marker3D.new()
	focus.name = "CrookedBowl"
	add_child(focus)
	focus.position = Vector3(-0.015, 0.013, 0.015)
	_rest()

static func _piece(parent: Node3D, id: String, shape: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = shape
	node.material_override = mat
	parent.add_child(node)
	return node

func advance(fraction: float) -> void:
	if not working: return
	var p := 0.62 if still else clampf(fraction, 0.0, 1.0)
	var approach := smoothstep(0.02, 0.22, p)
	var cut := smoothstep(0.24, 0.72, p)
	var clear := smoothstep(0.76, 1.0, p)
	var cutting := CUT_START.lerp(LIP, cut)
	# The tip follows the shallow trough before it reaches the low rim. The
	# shaving leaves that exact edge, across the lengthwise applewood grain.
	cutting.y = lerpf(CUT_START.y, LIP.y, cut) - 0.003 * sin(PI * cut)
	knife.position = KNIFE_REST.lerp(cutting, approach).lerp(KNIFE_REST, clear)
	knife.position.y += 0.016 * (sin(PI * approach) + sin(PI * clear))
	knife.rotation.z = 0.13 * approach * (1.0 - clear)
	_facet(cut)
	curl.visible = cut > 0.01
	curl.position = cutting
	curl.scale = Vector3.ONE * maxf(0.04, cut)
	if is_instance_valid(hand): hand.weight = approach * (1.0 - clear)

func _facet(cut: float) -> void:
	facet.visible = cut < 0.997
	facet.scale.z = maxf(0.003, 1.0 - cut)
	facet.position = Vector3(-0.018, lerpf(0.0105, 0.006, cut), lerpf(0.005, 0.027, cut))

func cancel_work() -> void:
	working = false
	_release_hand()
	_rest()

func _rest() -> void:
	if not is_instance_valid(spoon): return
	spoon.rotation.y = -0.30 if advised else 0.0
	knife.position = KNIFE_REST
	knife.rotation = Vector3.ZERO
	_facet(1.0 if carved else 0.0)
	curl.visible = carved
	curl.scale = Vector3.ONE
	curl.position = LANDED
	curl.rotation = Vector3(0, 0.36, 0) if carved else Vector3.ZERO

func _land_curl(t: float) -> void:
	curl.position = LIP.lerp(LANDED, t)
	curl.rotation = Vector3(0.0, 0.36 * t, 0.12 * sin(PI * t))

func _release_hand() -> void:
	if is_instance_valid(hand):
		hand.active = false
		hand.queue_free()
		hand = null

func _exit_tree() -> void:
	_release_hand()

static func passage(state: Node) -> Dictionary:
	if not _worked(state): return {}
	return {"shots":[{"site_arrangement":Detail.new(), "subject":"node:ApplewoodLowRim", "framing":"insert",
		"include_player":false, "target_height":0.0, "seconds":3.25, "distance":0.31, "elevation_degrees":39.0,
		"caption":"A shaving of applewood slips over the low side of the bowl."}]}

class Detail extends RefCounted:
	var work
	var reduced := false

	func bind_site(game: Node, area: Node3D, shot: Dictionary) -> bool:
		if game.current_zone_id != "hearthward" or area.get("interaction_id") != "novel_wooden_spoon_0": return false
		work = game.zone_root.get_node_or_null("LivingWork_vale_community/WashhouseApplewood") as Node3D
		if work == null or not work.is_visible_in_tree() or not work.carved or work.advised or not is_instance_valid(work.curl) or not work.curl.is_visible_in_tree(): return false
		var settings = game.input_router.settings_manager
		reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
		shot.axis = work.global_basis * Vector3(-0.11, 0.0, 1.0)
		var screen := game.get_viewport().get_visible_rect().size
		var ratio := maxf(0.1, screen.x / maxf(1.0, screen.y))
		var half_width := tan(deg_to_rad(18.5)) * ratio * clampf(1.0 / ratio, 1.0, 1.7)
		shot.distance = maxf(float(shot.distance), 0.113 / half_width)
		return true

	func dress(stage: Node3D) -> void:
		var aim := Marker3D.new()
		aim.name = "ApplewoodLowRim"
		stage.add_child(aim)
		aim.global_position = work.to_global(Vector3(0.022, 0.014, 0.010))
		work.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
		if reduced: return
		var fall := Fall.new()
		fall.work = work
		stage.add_child(fall)
		work.fall_owner = fall.get_instance_id()
		fall.pose(0.0)

class Fall extends Node:
	var work
	var elapsed := 0.0

	func _process(delta: float) -> void:
		if not is_instance_valid(work) or work.fall_owner != get_instance_id():
			set_process(false)
			return
		elapsed += delta
		var p := clampf((elapsed - 0.28) / 0.84, 0.0, 1.0)
		pose(p)
		if p >= 1.0: set_process(false)

	func pose(p: float) -> void:
		var t := smoothstep(0.0, 1.0, p)
		work._land_curl(t)

	func _exit_tree() -> void:
		if is_instance_valid(work) and work.fall_owner == get_instance_id():
			work.fall_owner = 0
			work._rest()
