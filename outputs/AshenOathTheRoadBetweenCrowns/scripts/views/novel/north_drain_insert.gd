extends RefCounted

const Clearance = preload("res://scripts/views/novel/north_drain_clearance.gd")
const Inkblind = preload("res://scripts/views/novel/drain_inkblind.gd")

var resident: Inkblind
var still := false

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_step_north_drain", 0) != 2: return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:BelowTheAshShelf", "framing":"insert",
		"seconds":4.1, "target_height":0.0, "include_player":false, "elevation_degrees":15.0,
		"caption":"Water runs into the yard. The pale Inkblind crosses from the wet paste to the shade beneath the ash cupboard."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "vargan_court" or site.get("interaction_id") != Clearance.STATION: return false
	var work := game.zone_root.get_node_or_null(Clearance.MOUNT) as Clearance
	if work == null or not work.is_visible_in_tree() or not work.cleared: return false
	resident = work.resident
	if resident == null or not resident.readable(): return false
	var settings: Node = game.input_router.settings_manager
	still = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	var axis := (work.global_basis * Vector3(0.93, 0, -0.55)).normalized()
	shot.axis = axis
	# Allow for the antennae and all six feet at either end of the short crossing.
	var route := resident.shade.global_position - resident.mouth.global_position
	var size := game.get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(1.0, size.y)
	var extent := 0.55 * absf(route.dot(axis.cross(Vector3.UP))) + 0.32
	var portrait_pullback := clampf(1.0 / maxf(0.1, aspect), 1.0, 1.7)
	shot.distance = maxf(1.66, extent / (tan(deg_to_rad(18.5)) * maxf(0.1, aspect) * portrait_pullback))
	return true

func dress(stage: Node3D) -> void:
	var focus := Marker3D.new()
	focus.name = "BelowTheAshShelf"
	stage.add_child(focus)
	focus.global_position = resident.mouth.global_position.lerp(resident.shade.global_position, 0.49) + Vector3.UP * 0.092
	resident.begin_departure(still)
	stage.tree_exiting.connect(resident.settle, CONNECT_ONE_SHOT)
	if still: return
	var departure := Departure.new()
	departure.resident = resident
	stage.add_child(departure)

class Departure extends Node:
	var resident: Inkblind
	var elapsed := 0.0
	var brushed := false

	func _process(delta: float) -> void:
		if not is_instance_valid(resident) or not resident.performing:
			set_process(false)
			return
		elapsed = minf(elapsed + delta, Inkblind.SHELTER)
		# The native Feed contact is at 61% of its brush cycle. Sample that
		# pose even when a slow frame crosses the contact and the start of Walking.
		var contact := Inkblind.DEPART * inverse_lerp(0.48, 0.68, 0.61)
		if not brushed and elapsed >= contact:
			brushed = true
			resident.advance(contact)
			if is_instance_valid(resident.game.audio):
				resident.game.audio.play_cinematic_detail(get_parent() as Node3D, "inkblind_brush", resident.brush_position(), 6.0)
		resident.advance(elapsed)
		if elapsed >= Inkblind.SHELTER: set_process(false)
