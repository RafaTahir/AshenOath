extends RefCounted

const Pan = preload("res://scripts/builders/novel/household_alarm_pan.gd")
const Sound = preload("res://scripts/core/household_pan_sound.gd")
const CAPTION := "Nine quick blows."
const CUE := "household_pan_rehearsal"

var _pan: Pan
var _stage: Node3D
var _reduced := false

static func begin(layer: Node, area: Node3D):
	if not is_instance_valid(area) or area.get("interaction_id") != "novel_alarm_test_0": return null
	var pan := layer.get_node_or_null(Pan.PATH_FROM_LAYER) as Pan
	if not is_instance_valid(pan) or not pan.is_visible_in_tree(): return null
	var game = layer.game
	if game.current_zone_id != "hearthward" or not layer.work_is_current(area): return null
	var work := new()
	work._pan = pan
	var settings = game.input_router.settings_manager
	work._reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	work._stage = Node3D.new()
	work._stage.name = "OpeningPanTest"
	pan.add_child(work._stage)
	work._stage.global_position = pan.face.global_position
	work._pan.pose_recoil(1.0)
	if is_instance_valid(game.audio):
		game.audio.play_cinematic_detail(work._stage, CUE, work._stage.global_position)
	return work

func advance(elapsed_seconds: float) -> void:
	if _reduced or not is_instance_valid(_pan): return
	if elapsed_seconds < Sound.FIRST_BLOW:
		_pan.pose_recoil(1.0 - smoothstep(0.0, Sound.FIRST_BLOW, elapsed_seconds))
		return
	var strokes := (elapsed_seconds - Sound.FIRST_BLOW) / Sound.BETWEEN_BLOWS
	var index := floori(strokes)
	if index >= Sound.QUICK_BLOWS:
		_pan.pose_recoil(1.0)
		return
	var phase := strokes - index
	if phase <= 0.64 or index == Sound.QUICK_BLOWS - 1:
		_pan.pose_recoil(smoothstep(0.0, 0.64, phase))
	else:
		_pan.pose_recoil(1.0 - smoothstep(0.64, 1.0, phase))

func close() -> void:
	if is_instance_valid(_stage):
		for child in _stage.get_children():
			if child is AudioStreamPlayer3D: child.stop()
		_stage.queue_free()
	if is_instance_valid(_pan) and not _pan.is_queued_for_deletion(): _pan.pose_recoil(1.0)
	_stage = null
	_pan = null
