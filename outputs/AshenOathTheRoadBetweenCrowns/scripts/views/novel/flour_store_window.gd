extends Node

const Shutter = preload("res://scripts/builders/novel/flour_store_shutter.gd")
const STATION := "novel_above_the_flour_1"
const MOUNT := "FlourStoreWindow"
var fitting: Shutter
var enabled := false
var settled := false
var drawing := false
var reduced := false

static func bell_is_quiet(state: Node) -> bool:
	return state.get_flag("cemetery_bell_silent", false) or state.get_flag("bell_eater_defeated", false) or state.get_flag("bell_eater_legacy_retired", false)

static func left_open(state: Node) -> bool:
	return preload("res://scripts/models/flour_store_lodging.gd").settled(state)

static func project(layer: Node) -> void:
	if layer.zone != "greyfen": return
	var complete := left_open(layer.game.story_state)
	var turn: Dictionary = layer.turns.get("above_the_flour", {})
	var shown: bool = complete or turn.get("index", -1) == 1
	var mount = layer.get_node_or_null(MOUNT)
	if mount == null:
		if not shown: return
		mount = new()
		mount.name = MOUNT
		layer.add_child(mount)
	mount._project(shown, complete)

func _ready() -> void:
	var root: Node3D = get_parent().game.zone_root
	root.child_entered_tree.connect(_arrives)

func _arrives(child: Node) -> void:
	# Opening streaming adds the prepared facade after the root of the house.
	if child.name == Shutter.HOUSE: _fit.call_deferred()

func _project(shown: bool, complete: bool) -> void:
	if complete != settled or not shown: drawing = false
	enabled = shown
	settled = complete
	_fit()

func _fit() -> void:
	if not enabled:
		if is_instance_valid(fitting): fitting.hide()
		return
	if not is_inside_tree() or is_queued_for_deletion(): return
	var layer := get_parent()
	if not is_instance_valid(fitting):
		var house := layer.game.zone_root.get_node_or_null(Shutter.HOUSE) as Node3D
		fitting = Shutter.fit(house)
	if not is_instance_valid(fitting): return
	fitting.show()
	if not drawing: fitting.set_draw(1.0 if settled else 0.0)
	if not settled:
		var area := layer.stations.get(STATION) as Node3D
		if is_instance_valid(area):
			area.set_meta("interaction_anchor", area.to_local(fitting.grip.global_position))

static func begin(layer: Node, area: Node3D):
	if not is_instance_valid(area) or area.get("interaction_id") != STATION or not layer.work_is_current(area): return null
	project(layer)
	var mount = layer.get_node_or_null(MOUNT)
	if mount == null or mount.settled or not is_instance_valid(mount.fitting) or not mount.fitting.is_visible_in_tree(): return null
	var settings = layer.game.input_router.settings_manager
	mount.reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	mount.drawing = true
	return mount

func advance(fraction: float) -> void:
	if not drawing or reduced or not is_instance_valid(fitting): return
	# First take the cord, then draw the leaf and settle the toggle at the cleat.
	fitting.set_draw(smoothstep(0.10, 0.91, fraction))

func cancel_work() -> void:
	if not drawing: return
	drawing = false
	if is_instance_valid(fitting): fitting.set_draw(1.0 if settled else 0.0)

func _exit_tree() -> void:
	if is_instance_valid(fitting): fitting.queue_free()
