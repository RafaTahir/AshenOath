extends "res://scripts/interactable.gd"

## The original helmet remains on the floor. Only the player's later, optional
## look needs the evidence from the sketch; none of these objects is a pickup.
const HELM := "res://assets/characters/halvern_unhelmed/dented_sallet.res"
const STATION := "halverns_lantern_star"
const RECORD := "novel:helm_star"
const LABEL := "Examine the star on the helm"
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const Text = preload("res://scripts/source_text.gd")
const WorldMaterials = preload("res://scripts/world_material_library.gd")

var state: Node
var fixture: Node3D
var helmet: MeshInstance3D
var star: Marker3D
var lens: Marker3D

static func install(context: ZoneBuildContext, memorial: Node3D) -> void:
	if memorial.has_node(STATION): return
	var site := new()
	site.setup(STATION, "field_observation", LABEL)
	site.display_name = "the star on the helm"
	site.state = context.story_state
	# The raised processional walk ends at x=-3.25. The undisturbed sallet
	# sits on the published flat stone floor immediately to its west (y=.014).
	site.position = Vector3(-3.58, 0.014, 5.91)
	site.rotation.y = 1.08
	site.set_meta("interaction_reach", 1.62)
	site.build_collision(0.80)
	memorial.add_child(site)
	site._place_setting(context.make_world_material("medieval_brick", Color(0.67, 0.65, 0.60)))
	site._mount_helm()
	site.state.changed.connect(site._refresh)
	var packs: Node = context.construction_host().coordinator.runtime_packs
	if not is_instance_valid(site.helmet) and is_instance_valid(packs):
		packs.pack_ready.connect(site._pack_ready)
	site._refresh()
	context.construction_host()._connect_interactable(site)

func _pack_ready(id: String) -> void:
	if id == "actor_m04" and not is_instance_valid(helmet):
		_mount_helm()
		_refresh()

func _mount_helm() -> void:
	if not ResourceLoader.exists(HELM, "ArrayMesh"): return
	var metal := load(HELM) as ArrayMesh
	if metal == null or metal.get_surface_count() < 2: return
	var at: Variant = metal.get_meta("scratched_star", null)
	if not at is Vector3 or not (at as Vector3).is_finite(): return
	helmet = MeshInstance3D.new()
	helmet.name = "DentedSallet"
	helmet.mesh = metal
	fixture.add_child(helmet)
	star = Marker3D.new()
	star.name = "ScratchedStar"
	star.position = at
	helmet.add_child(star)
	lens = Marker3D.new()
	lens.name = "AtTheRim"
	helmet.add_child(lens)
	# Put the Use bearing on the marked piece of steel rather than on a
	# surrounding mesh or at the generic chest height for an interaction.
	set_meta("interaction_anchor", fixture.transform * helmet.transform * star.position)

func _refresh() -> void:
	set_interaction_enabled(is_instance_valid(star) and state.has_evidence(RECORD) and state.get_flag("novel_done_felt_under_iron", false) == true)

func get_context_prompt() -> String:
	return LABEL

func look(game: Node) -> void:
	if not is_interaction_enabled() or game.current_zone_id != "undercroft" or not game.zone_root.is_ancestor_of(self): return
	if not state.has_evidence(RECORD) or state.get_flag("novel_done_felt_under_iron", false) != true: return
	if not is_instance_valid(game.player) or game.player.global_position.distance_squared_to(global_position) > 2.1 * 2.1: return
	if game.story_action_in_progress or game._story_has_active_combat() or not game.input_router.is_gameplay_context(): return
	if game.get_tree().paused or game.hud._gameplay_surface_blocked(): return
	if not is_instance_valid(helmet) or helmet.layers == 0 or not helmet.is_visible_in_tree() or not is_instance_valid(star): return
	var layer := game.zone_root.get_node_or_null("StoryActivities/NovelScenes") as Node
	if layer == null or not layer.pending.is_empty(): return
	if not _frame_rim(game.player):
		game.hud.toast(Text.localize("The dented rim faces the middle of the aisle."), 3.0)
		return
	var shot := {"subject":"part:ScratchedStar", "interior_eye":^"AtTheRim", "framing":"insert",
		"target_height":0.0, "include_player":false, "seconds":3.4,
		"caption":Text.localize("Five uneven points are scratched into the dented rim.")}
	Direction.look_at_landmark(layer, game, STATION, helmet, shot, Text.localize("The scratched star"))

func _frame_rim(player: Node3D) -> bool:
	# The score is fitted to the foremost sheet of metal, facing local +Z.
	# Approach at rim height, below the lip of the projecting crown. The
	# fixed eye serves ordinary and Reduced Motion views alike.
	for offset: Vector3 in [Vector3(.018, .033, .225), Vector3(-.025, .017, .238)]:
		var eye := helmet.to_global(star.position + offset)
		var ray := PhysicsRayQueryParameters3D.create(eye, star.global_position, 1 | (1 << 6))
		if player is CollisionObject3D:
			ray.exclude = [(player as CollisionObject3D).get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		lens.global_position = eye
		return true
	return false

func _place_setting(stone: StandardMaterial3D) -> void:
	fixture = Node3D.new()
	fixture.name = &"UnderTheOldLanternBracket"
	add_child(fixture)
	# The surviving cheek of the bracket stands behind the helmet, outside
	# both the player's working edge and the central combat lane.
	for course: Array in [
		[Vector3(-.037,.073,-.254),Vector3(.431,.146,.224)],
		[Vector3(-.048,.214,-.264),Vector3(.379,.140,.192)],
		[Vector3(-.055,.354,-.256),Vector3(.367,.144,.195)],
		[Vector3(-.056,.467,-.267),Vector3(.341,.085,.169)]]:
		var block := MeshInstance3D.new()
		block.mesh = WorldMaterials.make_tiled_box(course[1], course[0])
		block.position = course[0]
		block.material_override = stone
		fixture.add_child(block)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#66574a")
	iron.roughness = 0.87
	iron.metallic = 0.39
	var stock := SurfaceTool.new()
	stock.begin(Mesh.PRIMITIVE_TRIANGLES)
	stock.set_material(iron)
	_strip(stock, [Vector3(-.05,.315,-.152),Vector3(-.05,.476,-.152)], Vector3.RIGHT, .014, .003)
	_strip(stock, [Vector3(-.05,.464,-.154),Vector3(-.05,.468,-.025),Vector3(-.05,.476,.090),Vector3(-.05,.454,.096),Vector3(-.05,.443,.087)], Vector3.RIGHT, .009, .004)
	_strip(stock, [Vector3(-.05,.349,-.154),Vector3(-.05,.422,-.077),Vector3(-.05,.465,-.036)], Vector3.RIGHT, .004, .004)
	_fastener(stock, Vector3(-.05,.331,-.146))
	_fastener(stock, Vector3(-.05,.452,-.146))
	var bracket := MeshInstance3D.new()
	bracket.name = &"EmptyIronBracket"
	bracket.mesh = stock.commit()
	fixture.add_child(bracket)

	var buckle := SurfaceTool.new()
	buckle.begin(Mesh.PRIMITIVE_TRIANGLES)
	buckle.set_material(iron)
	# One rounded frame, broken short at its front right corner. The tongue
	# remains wound round its heel bar and lies at a slant inside the opening.
	_strip(buckle, [Vector3(.020,.004,.014),Vector3(.010,.004,.019),Vector3(-.019,.004,.018),
		Vector3(-.026,.004,.012),Vector3(-.025,.004,-.013),Vector3(-.018,.004,-.018),
		Vector3(.018,.004,-.018),Vector3(.025,.004,-.012),Vector3(.024,.004,.003)], Vector3.UP, .0021, .0028)
	_strip(buckle, [Vector3(-.003,.005,-.013),Vector3(-.003,.007,-.017),Vector3(-.003,.005,-.021),
		Vector3(-.003,.0025,-.018),Vector3(.000,.006,-.010),Vector3(.009,.005,.012)], Vector3.UP, .0013, .0016)
	var clasp := MeshInstance3D.new()
	clasp.name = &"BrokenBuckle"
	clasp.mesh = buckle.commit()
	clasp.position = Vector3(.206, 0., .063)
	clasp.rotation.y = -.48
	fixture.add_child(clasp)

static func _fastener(tool: SurfaceTool, at: Vector3) -> void:
	_strip(tool, [at - Vector3.BACK * .004, at + Vector3.BACK * .002], Vector3.RIGHT, .004, .003)

static func _strip(tool: SurfaceTool, path: Array, across: Vector3, width: float, depth: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for index in path.size():
		var direction: Vector3 = path[mini(index+1, path.size()-1)] - path[maxi(0, index-1)]
		var side := across.slide(direction.normalized()).normalized()
		if side.is_zero_approx(): side = Vector3.RIGHT.slide(direction.normalized()).normalized()
		var thin := direction.normalized().cross(side)
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
			ring.append(path[index] + side * width * corner.x + thin * depth * corner.y)
		rings.append(ring)
	for index in range(1, rings.size()):
		for side in 4:
			var next := (side+1) % 4
			_quad(tool, rings[index-1][side], rings[index][side], rings[index][next], rings[index-1][next])
	_quad(tool, rings[0][0], rings[0][1], rings[0][2], rings[0][3])
	var last := rings[-1]
	_quad(tool, last[3], last[2], last[1], last[0])

static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for vertex: Vector3 in [a,b,c,a,c,d]:
		tool.set_normal(normal)
		tool.add_vertex(vertex)
