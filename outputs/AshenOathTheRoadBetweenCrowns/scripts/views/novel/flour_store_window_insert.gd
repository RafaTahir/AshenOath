extends RefCounted

const Store = preload("res://scripts/views/novel/flour_store_window.gd")
const Shutter = preload("res://scripts/builders/novel/flour_store_shutter.gd")

var fitting: Shutter
var bell: Node3D
var audio: Node

static func passage(state: Node) -> Dictionary:
	if not Store.left_open(state): return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:LightBetweenBoards", "framing":"insert",
		"include_player":false, "seconds":3.2, "distance":0.85, "elevation_degrees":1.0,
		"caption":"A finger’s width of light stays between the shutters."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or site.get("interaction_id") != Store.STATION: return false
	var house := game.zone_root.get_node_or_null(Shutter.HOUSE) as Node3D
	if house == null: return false
	var facade := house.get_node_or_null("AuthoredHouse") as MeshInstance3D
	fitting = house.get_node_or_null(Shutter.DISPLAY) as Shutter
	if facade == null or not facade.is_visible_in_tree() or fitting == null or not fitting.is_visible_in_tree(): return false
	if not is_instance_valid(fitting.end_of_light) or not is_equal_approx(fitting.sash.position.x, Shutter.FINGER_GAP): return false
	# Look almost squarely into the crack from the frontage, below the roof lip.
	shot.axis = fitting.global_basis * Vector3(-0.09, 0.0, -1.0)
	var state: Node = game.story_state
	if Store.bell_is_quiet(state): return true
	var actual := game.zone_root.find_child("CrowCemeteryBell", true, false) as Node3D
	if is_instance_valid(actual) and actual.is_visible_in_tree() and is_instance_valid(game.audio):
		bell = actual
		audio = game.audio
		shot.caption = "A finger’s width of light stays between the shutters. A distant bell sounds."
	return true

func dress(stage: Node3D) -> void:
	var aim := Marker3D.new()
	aim.name = "LightBetweenBoards"
	stage.add_child(aim)
	aim.global_position = fitting.end_of_light.global_position
	fitting.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	if is_instance_valid(bell) and is_instance_valid(audio):
		# Leave a breath between the work ending and its one distant note.
		# Both the wait and the native audio player belong to the pausable shot.
		var pause := stage.create_tween()
		pause.tween_interval(0.48)
		pause.tween_callback(_sound.bind(stage))

func _sound(stage: Node3D) -> void:
	if not is_instance_valid(stage) or stage.is_queued_for_deletion() or not stage.is_inside_tree(): return
	if not is_instance_valid(bell) or not bell.is_visible_in_tree() or not is_instance_valid(audio): return
	audio.play_cinematic_detail(stage, "shrine_bell", bell.global_position, 40.0)
