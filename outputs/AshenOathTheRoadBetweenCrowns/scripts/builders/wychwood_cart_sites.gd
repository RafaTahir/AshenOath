extends RefCounted

const Evidence = preload("res://scripts/wychwood_evidence_presentation.gd")

## The same site owns the Use target, the sightline and what remains in the mud.
const SITES := {
	"corpse": {
		"position": Vector3(-0.9, 0, 9.0), "objective": "bram", "color": Color(0.32, 0.18, 0.16),
		"prompt": "Read the ledger by the cart brake", "legacy_prompt": "Identify Bram by his cart ledger"
	},
	"black_feathers": {
		"position": Vector3(0.9, 0, 7.3), "objective": "sella", "color": Color(0.03, 0.03, 0.035),
		"prompt": "Inspect the threads around the feathers", "legacy_prompt": "Identify Sella by the red-thread feathers"
	},
	"oren_token": {
		"position": Vector3(3.8, 0, 2.2), "objective": "oren", "color": Color(0.46, 0.28, 0.12),
		"prompt": "Examine the painted brass crow", "legacy_prompt": "Recover Oren's scratched shrine token"
	},
	"claw_marks": {
		"position": Vector3(-0.8, 0, 5.6), "objective": "vargan_wire", "color": Color(0.18, 0.18, 0.18),
		"prompt": "Inspect the wire in the splintered board", "legacy_prompt": "Recover the blackened Vargan wire"
	},
	"tracks": {
		"position": Vector3(0, 0, -4.2), "objective": "drag_marks", "color": Color(0.15, 0.11, 0.08),
		"prompt": "Read the marks in the mud", "legacy_prompt": "Read the deliberate drag marks"
	}
}

static func build_sites(context: ZoneBuildContext, route: Node3D) -> void:
	var novel: bool = context.get_story_flag("novel_edition", 0) == 1
	for id: String in SITES:
		var site: Dictionary = SITES[id]
		var prompt: String = site.prompt if novel else site.legacy_prompt
		var target: Node3D = context.make_clue(id, prompt, site.position, "main_road_of_crows", site.objective, site.color)
		var anchor := Marker3D.new()
		anchor.name = "ClueSightline_%02d" % route.get_child_count()
		context.construction_host().write_construction_tag(anchor, "clue_identity", id)
		context.construction_host().write_construction_tag(anchor, "clearance", 1.35)
		context.construction_host().write_construction_tag(anchor, "purpose", "readable_layby")
		route.add_child(anchor)
		# Collected targets are absent on Continue. Match the placement used by _make_named_interactable.
		anchor.position = target.position if target != null else context.construction_host().river_safe_position(site.position, 0.8)
		if novel:
			_stage_site(context, id, anchor, target)
		elif context.is_objective_done("main_road_of_crows", site.objective) or context.get_story_flag("road_evidence_" + str(site.objective), false):
			var marker := MeshInstance3D.new()
			marker.name = "ExaminedEvidence_" + str(site.objective)
			var impression := BoxMesh.new()
			impression.size = Vector3(0.34, 0.025, 0.34)
			marker.mesh = impression
			marker.position.y = 0.10
			marker.material_override = context.make_material(site.color)
			context.construction_host().write_construction_tag(marker, "narrative_state", "examined")
			anchor.add_child(marker)

static func _stage_site(context: ZoneBuildContext, id: String, anchor: Node3D, target: Node3D) -> void:
	# Reading the ledger leaves Bram on the road.
	if id == "corpse":
		if target == null:
			Evidence.apply(anchor, id)
		else:
			var evidence := target.get_node_or_null("WychwoodInvestigationEvidence")
			if evidence != null:
				evidence.reparent(anchor, false)
		var bram := anchor.get_node_or_null("WychwoodInvestigationEvidence") as MeshInstance3D
		preload("res://scripts/views/novel/brams_purse_work.gd").dress_body(bram, context.story_state)
		preload("res://scripts/views/novel/a_stone_beside_bram.gd").install(context, bram)
		return
	if id == "tracks":
		# The old footprints described a walker. Kael now sees drag marks which part around a stone.
		_remove_initial_mesh(target)
		_lay_drag_marks(context, anchor)
		return
	if id == "claw_marks":
		# Two broken halves of one pale board frame the black wire. The split remains when it is lifted.
		var timber := context.make_world_material("timber", Color(0.75, 0.62, 0.46))
		for side: int in [-1, 1]:
			var splinter := MeshInstance3D.new()
			var plank := PrismMesh.new()
			plank.size = Vector3(0.48, 0.23, 0.012)
			plank.left_to_right = 0.78
			splinter.mesh = plank
			splinter.material_override = timber
			splinter.position = Vector3(side * 0.23, 0.069, -side * 0.055)
			splinter.rotation = Vector3(PI / 2.0, 0.16 + (PI if side < 0 else 0.0), 0)
			anchor.add_child(splinter)
		if target != null:
			var wire := target.get_node_or_null("WychwoodInvestigationEvidence") as MeshInstance3D
			if wire != null:
				wire.mesh = load("res://assets/narrative_props/crow/TwoWireTurns.res") as ArrayMesh
				wire.rotation_degrees = Vector3(-65, 12, 17)
				wire.scale = Vector3.ONE * 25.0
				var bounds := Transform3D(wire.basis, Vector3.ZERO) * wire.mesh.get_aabb()
				wire.position = Vector3(-bounds.get_center().x, 0.079 - bounds.position.y, -bounds.get_center().z)
		return
	# A pale scuff silhouettes dark feathers; the darker hollow catches the brass edge.
	var feathers := id == "black_feathers"
	if feathers:
		preload("res://scripts/views/novel/sella_in_the_bracken.gd").install(context, anchor)
	var hollow := MeshInstance3D.new()
	hollow.name = "DisturbedRoadSurface"
	var size := Vector3(0.95, 0.007, 0.66) if feathers else Vector3(0.56, 0.007, 0.39)
	hollow.mesh = preload("res://scripts/world_material_library.gd").make_organic_ground_patch(size, anchor.position)
	hollow.material_override = context.make_world_material("wet_mud", Color(0.79, 0.73, 0.61) if feathers else Color(0.48, 0.43, 0.35))
	hollow.position.y = 0.069
	hollow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anchor.add_child(hollow)
	if id == "oren_token":
		var bark := context.make_world_material("timber", Color(0.51, 0.44, 0.36))
		_branch(anchor, Vector3(-0.42, 0.071, -0.07), Vector3(-0.12, 0.32, 0.01), 0.033, 0.018, bark)
		_branch(anchor, Vector3(-0.12, 0.32, 0.01), Vector3(0.02, 0.29, 0.055), 0.019, 0.006, bark)
		_branch(anchor, Vector3(-0.19, 0.26, 0), Vector3(-0.23, 0.36, 0.02), 0.012, 0.002, bark)

static func _remove_initial_mesh(target: Node3D) -> void:
	if target == null:
		return
	var original := target.get_node_or_null("WychwoodInvestigationEvidence")
	if original != null:
		original.free()

static func _lay_drag_marks(context: ZoneBuildContext, anchor: Node3D) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for segment in 12:
			var points: Array[Vector3] = []
			for end: int in [segment, segment + 1]:
				var t := float(end) / 12.0
				var bow := pow(sin(PI * t), 4.0) * 0.21
				var middle := Vector3(side * (0.10 + bow), 0.084, lerpf(1.05, -1.1, t))
				points.append(middle + Vector3.LEFT * 0.042)
				points.append(middle + Vector3.RIGHT * 0.042)
			for index: int in [0, 2, 1, 1, 2, 3]:
				var point := points[index]
				surface.set_normal(Vector3.UP)
				surface.set_uv(Vector2(point.x, point.z))
				surface.add_vertex(point)
	surface.index()
	var ruts := MeshInstance3D.new()
	ruts.name = "DividedDragMarks"
	ruts.mesh = surface.commit()
	ruts.material_override = context.make_world_material("wet_mud", Color(0.37, 0.29, 0.22))
	ruts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anchor.add_child(ruts)
	var pebble := SphereMesh.new()
	pebble.radius = 0.16
	pebble.height = 0.16
	pebble.radial_segments = 7
	pebble.rings = 3
	var stone := MeshInstance3D.new()
	stone.name = "StoneBetweenRuts"
	stone.mesh = pebble
	stone.scale = Vector3(1.0, 0.78, 1.38)
	stone.rotation.y = 0.32
	stone.position.y = 0.102
	stone.material_override = context.make_world_material("forest_ground", Color(0.73, 0.72, 0.64))
	anchor.add_child(stone)

static func _branch(parent: Node3D, foot: Vector3, tip: Vector3, base: float, end: float, bark: Material) -> void:
	var wood := CylinderMesh.new()
	wood.height = foot.distance_to(tip)
	wood.bottom_radius = base
	wood.top_radius = end
	wood.radial_segments = 5
	wood.rings = 0
	var branch := MeshInstance3D.new()
	branch.mesh = wood
	branch.material_override = bark
	branch.position = (foot + tip) * 0.5
	branch.quaternion = Quaternion(Vector3.UP, (tip - foot).normalized())
	parent.add_child(branch)
