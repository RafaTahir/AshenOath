extends Node3D

const Joinery = preload("res://scripts/prop_craft_geometry.gd")
const Cloth = preload("res://scripts/held_prop_geometry.gd")
const Reach = preload("res://scripts/views/novel/mill_cup_reach.gd")
const STATION := "novel_cold_hands_1"
const TABLE := ^"CommunityMeasured_rook"
const MOUNT := ^"RookFlourCount"
const PLACED := Vector3(0.0, 0.043, 0.164)
const LOOSE := Vector3(-0.49, 0.013, 0.15)
const LEAN := 0.584
static var roll_seam: ArrayMesh

var slate: Node3D
var grip: Marker3D
var hand: Reach
var focus: Marker3D
var settled := false
var working := false
var still := false

static func earned(state: Node) -> bool:
	var step: Variant = state.get_flag("novel_step_cold_hands", 0)
	var done: Variant = state.get_flag("novel_done_cold_hands", false)
	return (done is bool and done) or ((step is int or step is float) and step >= 2)

static func project(layer: Node):
	if layer.zone != "hearthward": return null
	var table := layer.game.zone_root.get_node_or_null(TABLE) as Node3D
	if table == null or not table.has_node("LifeWork_rook_community") or not table.is_visible_in_tree(): return null
	var place = table.get_node_or_null(MOUNT)
	var done := earned(layer.game.story_state)
	var pending: bool = layer.turns.get("cold_hands", {}).get("index", -1) == 1
	if not done and not pending:
		if place != null:
			place.cancel_work()
			place.hide()
		return null
	if place == null:
		# This native table's work edge and satchel belong to Rook on the west.
		# Use the southern edge of its retained timber top, clear of his hands.
		var timber: MeshInstance3D
		for child in table.get_children():
			if child is MeshInstance3D and child.mesh != null and child.is_visible_in_tree():
				timber = child
				break
		if timber == null: return null
		var bounds := timber.transform * timber.mesh.get_aabb()
		var corner := Vector3(0.38, bounds.end.y, 0.43)
		if bounds.position.x > corner.x - 0.71 or bounds.end.x < corner.x + 0.60 or bounds.end.z < corner.z + 0.18: return null
		place = new()
		place.name = "RookFlourCount"
		table.add_child(place)
		place.position = corner
		place._build()
	place.show()
	if done != place.settled:
		place.settled = done
		place.cancel_work()
	if not place.working: place._pose(1.0 if done else 0.0)
	var area := layer.stations.get(STATION) as Node3D
	if pending and is_instance_valid(area):
		area.set_meta("interaction_anchor", area.to_local(place.focus.global_position))
	return place

static func begin(layer: Node, area: Node3D):
	if area.get("interaction_id") != STATION or not layer.work_is_current(area): return null
	var place = project(layer)
	if place == null or place.settled: return null
	var settings = layer.game.input_router.settings_manager
	place.still = settings != null and bool(settings.settings.get("reduced_motion", false))
	place.working = true
	place.advance(0.0)
	if not place.still:
		place.hand = Reach.fit(layer.game.player, place.grip)
		if is_instance_valid(place.hand):
			place.hand.name = "FlourSlateReach"
			place.hand.weight = 0.0
	return place

func advance(fraction: float) -> void:
	if not working: return
	var p := 1.0 if still else clampf(fraction, 0.0, 1.0)
	_pose(p)
	if is_instance_valid(hand): hand.weight = smoothstep(0.0, 0.13, p) * (1.0 - smoothstep(0.84, 1.0, p))

func cancel_work() -> void:
	_release_hand()
	working = false
	_pose(1.0 if settled else 0.0)

func _exit_tree() -> void:
	_release_hand()

func _release_hand() -> void:
	if is_instance_valid(hand):
		hand.active = false
		hand.queue_free()
		hand = null

func _pose(p: float) -> void:
	var across := smoothstep(0.14, 0.84, p)
	slate.position = LOOSE.lerp(PLACED, across)
	slate.position.y += 0.117 * smoothstep(0.02, 0.30, p) * (1.0 - smoothstep(0.65, 1.0, p))
	slate.rotation = Vector3(LEAN * smoothstep(0.23, 0.94, p), -0.12 * (1.0 - across), 0.0)

func _build() -> void:
	var wool := Joinery.material(Color("#7d8076"), "cloth")
	var hem := Joinery.material(Color("#999a86"), "cloth")
	_piece(self, "FoldedWool", Joinery.box(Vector3(0.56, 0.024, 0.39)), wool, Vector3(0, 0.012, -0.008))
	_piece(self, "TurnedHem", Joinery.box(Vector3(0.547, 0.013, 0.354)), hem, Vector3(0.003, 0.030, 0.007))
	var roll := CylinderMesh.new()
	roll.radial_segments = 16
	roll.rings = 1
	roll.top_radius = 0.075
	roll.bottom_radius = 0.075
	roll.height = 0.53
	_piece(self, "BlanketRoll", roll, wool, Vector3(0, 0.104, -0.075)).rotation.z = PI * 0.5
	_piece(self, "CoiledEdges", _seam(), hem, Vector3(0, 0.104, -0.075))
	# The slate's origin is its near lip. Its underside comes tangent to the
	# wool roll when the lip settles onto the folded hem.
	slate = Node3D.new()
	slate.name = "RooksSlate"
	add_child(slate)
	grip = Marker3D.new()
	grip.name = "SlateEdge"
	slate.add_child(grip)
	grip.position = Vector3(0.125, 0.012, -0.010)
	var wood := Joinery.material(Color("#805b3c"))
	_piece(slate, "BeechFrame", Joinery.box(Vector3(0.405, 0.021, 0.286)), wood, Vector3(0, 0, -0.143))
	var stone := Joinery.material(Color("#323d40"), "stone")
	_piece(slate, "WritingSurface", Joinery.box(Vector3(0.378, 0.007, 0.257)), stone, Vector3(0, 0.010, -0.143))
	var chalk := Joinery.material(Color("#9faaa1"), "chalk")
	_piece(slate, "ChalkRule", Joinery.box(Vector3(0.0017, 0.0008, 0.183)), chalk, Vector3(0.001, 0.014, -0.147))
	for side in [-1.0, 1.0]:
		var word := Label3D.new()
		word.name = "Weight" if side < 0.0 else "Meals"
		word.text = "weight" if side < 0.0 else "meals"
		word.font_size = 48
		word.pixel_size = 0.00082
		word.outline_size = 0
		word.modulate = Color("#eee9cd")
		word.double_sided = false
		word.rotation.x = -PI * 0.5
		word.position = Vector3(0.094 * side, 0.0157, -0.151)
		slate.add_child(word)
	_open_sack()
	focus = Marker3D.new()
	focus.name = "BlanketEdge"
	focus.position = Vector3(0, 0.114, 0.021)
	add_child(focus)
	_pose(0.0)

func _open_sack() -> void:
	var bag := Node3D.new()
	bag.name = "OneOpenFlourSack"
	add_child(bag)
	bag.position = Vector3(0.421, 0.003, -0.091)
	bag.scale.z = 0.86
	var canvas := Joinery.material(Color("#a68f6b"), "cloth")
	var belly := SphereMesh.new()
	belly.radius = 0.139
	belly.height = 0.213
	belly.radial_segments = 14
	belly.rings = 6
	_piece(bag, "SlackCanvas", belly, canvas, Vector3(0, 0.105, 0))
	_piece(bag, "OpenCuff", Cloth.vessel(0.092, 0.108, 0.059, 0.005, 14), canvas, Vector3(0, 0.190, 0))
	var flour := SphereMesh.new()
	flour.radius = 0.090
	flour.height = 0.029
	flour.radial_segments = 14
	flour.rings = 4
	_piece(bag, "Flour", flour, Joinery.material(Color("#d9cbaa"), "flour"), Vector3(0, 0.202, 0))

static func _seam() -> ArrayMesh:
	if roll_seam != null: return roll_seam
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var end := Vector3(side * 0.2656, 0, 0)
		for i in 34:
			var t0 := float(i) / 34.0
			var t1 := float(i + 1) / 34.0
			var r0 := lerpf(0.010, 0.068, t0)
			var r1 := lerpf(0.010, 0.068, t1)
			var a := Vector3(0, sin(10.5 * t0), cos(10.5 * t0))
			var b := Vector3(0, sin(10.5 * t1), cos(10.5 * t1))
			Joinery._quad(surface, [end + a * (r0 - 0.002), end + a * (r0 + 0.002), end + b * (r1 + 0.002), end + b * (r1 - 0.002)], Vector3.RIGHT * side)
	surface.index()
	roll_seam = surface.commit()
	return roll_seam

static func _piece(parent: Node3D, title: String, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = mesh
	item.material_override = material
	item.position = at
	parent.add_child(item)
	return item

static func passage(state: Node) -> Dictionary:
	if not earned(state): return {}
	return {"shots":[{"site_arrangement":Detail.new(), "subject":"node:RookFlourReading", "framing":"insert",
		"include_player":false, "seconds":3.35, "distance":0.89, "elevation_degrees":54.0,
		"caption":"Beside one open sack, the slate has a column for weight and a column for meals."}]}

class Detail extends RefCounted:
	var target: Marker3D
	var aim: Vector3

	func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
		if game.current_zone_id != "hearthward" or site.get("interaction_id") != "novel_cold_hands_1": return false
		var place = game.zone_root.get_node_or_null("CommunityMeasured_rook/RookFlourCount")
		if place == null or not place.settled or not place.is_visible_in_tree(): return false
		target = place.focus
		if not is_instance_valid(target) or not target.is_visible_in_tree(): return false
		aim = target.to_global(Vector3(0.148, 0.012, -0.029))
		shot.axis = place.global_basis * Vector3(0.075, 0.0, 1.0)
		var size := game.get_viewport().get_visible_rect().size
		var aspect := maxf(0.1, size.x / maxf(1.0, size.y))
		var half_width := tan(deg_to_rad(18.5)) * aspect * clampf(1.0 / aspect, 1.0, 1.7)
		shot.distance = maxf(float(shot.distance), 0.49 / half_width)
		return true

	func dress(stage: Node3D) -> void:
		var point := Marker3D.new()
		point.name = "RookFlourReading"
		stage.add_child(point)
		point.global_position = aim
		target.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
