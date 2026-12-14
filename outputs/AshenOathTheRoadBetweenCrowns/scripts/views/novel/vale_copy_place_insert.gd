extends RefCounted

const Place = preload("res://scripts/builders/novel/vale_copy_place.gd")
var place: Place

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_done_north_drain", false) != true: return {}
	var view := new()
	return {"shots":[
		{"site_arrangement":view, "subject":"node:ReturnedReed", "framing":"insert", "include_player":false,
			"axis":Vector3(0.66, 0, 0.74), "distance":0.60, "elevation_degrees":47.0, "seconds":2.8,
			"caption":"Vale’s second pen rests beside the lamp."},
		{"site_arrangement":view, "subject":"node:CopyStool", "framing":"insert", "include_player":false,
			"axis":Vector3(0.68, 0, 0.73), "distance":2.08, "elevation_degrees":23.0, "seconds":3.4,
			"caption":"The stool stands on dry stone, close enough to write by the light."}
	]}

func bind_site(game: Node, site: Node3D, _shot: Dictionary) -> bool:
	if game.current_zone_id != "record_hall" or site.get("interaction_id") != "vargan_record_keeper": return false
	var layer: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if layer == null: return false
	place = layer.get_node_or_null(Place.MOUNT) as Place
	return is_instance_valid(place) and place.is_visible_in_tree()

func dress(stage: Node3D) -> void:
	if not is_instance_valid(place): return
	for mark: String in ["ReturnedReed", "CopyStool"]:
		var aim := Marker3D.new()
		aim.name = mark
		stage.add_child(aim)
		aim.global_position = place.to_global(Place.TABLETOP_FOCUS if mark == "ReturnedReed" else Place.PLACE_FOCUS)
	var skip := Callable(stage.get_parent(), "skip")
	if not place.tree_exiting.is_connected(skip):
		place.tree_exiting.connect(skip, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
