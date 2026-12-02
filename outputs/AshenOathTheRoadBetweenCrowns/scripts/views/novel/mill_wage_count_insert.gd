extends RefCounted

const Wages = preload("res://scripts/views/novel/mill_wage_marks.gd")
var marks: Wages

static func passage(state: Node) -> Dictionary:
	if not state.has_evidence(Wages.RECORD) or state.get_flag("novel_done_workers_count", false) != true: return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:YardWageCount", "framing":"insert",
		"include_player":false, "seconds":3.6, "distance":0.43, "target_height":0.0, "elevation_degrees":65.0,
		"caption":"A group of five marks, then two more. Seven workers are owed wages."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "old_mill" or site.get("interaction_id") != Wages.COUNT: return false
	marks = game.zone_root.get_node_or_null("StoryActivities/NovelScenes/" + Wages.MOUNT) as Wages
	if marks == null or not marks.checked or not marks.readable(): return false
	shot.axis = marks.leaf.global_basis * Vector3(0.06, 0.0, 1.0)
	var size := game.get_viewport().get_visible_rect().size
	if size.x > 0 and size.x < size.y:
		# Fit the 28 cm slip with a margin after the director's portrait pullback.
		var aspect := size.x / size.y
		var frame_width := 2.0 * tan(deg_to_rad(37.0 * 0.5)) * aspect * minf(1.7, 1.0 / aspect)
		shot.distance = maxf(float(shot.distance), 0.32 / frame_width)
	return true

func dress(stage: Node3D) -> void:
	var aim := Marker3D.new()
	aim.name = "YardWageCount"
	stage.add_child(aim)
	aim.global_position = marks.leaf.to_global(Vector3(-0.009, 0.003, 0.0))
	marks.leaf.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
