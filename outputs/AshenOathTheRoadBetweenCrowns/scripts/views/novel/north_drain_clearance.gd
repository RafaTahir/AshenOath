extends Node3D

const Cupboard = preload("res://scripts/builders/novel/vargan_north_cupboard.gd")
const Blockage = preload("res://scripts/builders/novel/north_drain_blockage.gd")
const Inkblind = preload("res://scripts/views/novel/drain_inkblind.gd")
const STATION := "novel_north_drain_1"
const MOUNT := "VarganNorthDrainWork/DrainClearance"

var blockage: Blockage
var resident: Inkblind
var working := false
var reduced := false
var cleared := false

static func earned(state: Node) -> bool:
	return state.get_flag("novel_step_north_drain", 0) in [2, 3] or state.get_flag("novel_done_north_drain", false) == true

static func project(layer: Node) -> Node3D:
	var fixture: Node3D = Cupboard.project(layer)
	if fixture == null: return null
	var mouth := fixture.get_node_or_null("PasteExit") as Marker3D
	var outlet := fixture.get_node_or_null("WaterOutlet") as Marker3D
	var shelter := fixture.get_node_or_null("CupboardShade") as Marker3D
	if mouth == null or outlet == null or shelter == null: return null
	var state: Node = layer.game.story_state
	var is_clear := earned(state)
	var shown: bool = is_clear or layer.turns.has("north_drain") or state.get_flag("novel_step_north_drain", 0) == 1
	var work = fixture.get_node_or_null("DrainClearance")
	if work == null:
		if not shown: return null
		work = new()
		work.name = "DrainClearance"
		fixture.add_child(work)
		work.blockage = Blockage.new()
		work.blockage.name = "RagAndPlaster"
		work.add_child(work.blockage)
		work.blockage.mount(mouth, outlet)
		work.resident = Inkblind.new()
		work.resident.name = "CupboardInkblind"
		work.add_child(work.resident)
		work.resident.prepare(layer.game, mouth, shelter)
	work.visible = shown
	var station := layer.stations.get(STATION) as Node3D
	if not is_clear and is_instance_valid(station) and station.is_visible_in_tree():
		station.set_meta("interaction_anchor", station.to_local(mouth.global_position + Vector3.UP * 0.035))
	if work.cleared != is_clear:
		work.cleared = is_clear
		work.blockage.draw(1.0 if is_clear else 0.0)
		work.resident.project(is_clear)
	return work

static func begin(layer: Node, site: Node3D) -> Node3D:
	if layer.zone != "vargan_court" or layer.stations.get(STATION) != site or not layer.work_is_current(site): return null
	var work = project(layer)
	if work == null or work.cleared: return null
	work.working = true
	var settings: Node = layer.game.input_router.settings_manager
	work.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	if work.reduced: work.blockage.draw(0.43)
	return work

func advance(fraction: float) -> void:
	if working and not reduced: blockage.draw(clampf(fraction, 0.0, 1.0))

func cancel_work() -> void:
	working = false
	if is_inside_tree() and is_instance_valid(blockage): blockage.draw(1.0 if cleared else 0.0)
