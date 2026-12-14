extends RefCounted

const Pan = preload("res://scripts/builders/novel/household_alarm_pan.gd")

var instrument: Pan
var focus: Vector3

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_alarm_heard", false) != true or state.get_flag("novel_done_alarm_test", false) != true:
		return {}
	return {"shots":[{
		"site_arrangement":new(), "framing":"insert", "subject":"node:PanAndStriker",
		"seconds":2.8, "distance":1.15, "elevation_degrees":11.0, "target_height":0.0,
		"include_player":false, "caption":"The striker hangs within reach of the covered step."
	}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "hearthward" or site.get("interaction_id") != "novel_alarm_test_2": return false
	var layer: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if layer == null: return false
	instrument = layer.get_node_or_null(Pan.PATH_FROM_LAYER) as Pan
	if not is_instance_valid(instrument) or not instrument.is_visible_in_tree(): return false
	if not is_instance_valid(instrument.face) or not is_instance_valid(instrument.knob): return false
	focus = instrument.face.global_position.lerp(instrument.knob.global_position, 0.42) + Vector3.UP * 0.09
	shot.axis = instrument.global_basis * Vector3(0.20, 0.0, 1.0)
	return true

func dress(stage: Node3D) -> void:
	var aim := Marker3D.new()
	aim.name = "PanAndStriker"
	stage.add_child(aim)
	aim.global_position = focus
	instrument.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
