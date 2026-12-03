extends Node3D

const BASE := "res://assets/narrative_props/greyfen/"
const SCENE := BASE + "tor_feeds_the_chain.tscn"
@onready var smith: MeshInstance3D = $Tor
@onready var shirt: MeshInstance3D = $Tor/CleanShirtsleeves
@onready var strand: MeshInstance3D = $Chain
@onready var bearing_sound: AudioStreamPlayer3D = $LinkContact
var prior_feed := 0.
var eased_index := -1
var fed_index := -1

static func passage() -> Dictionary:
	for path: String in ["tor_at_the_yew.res", "tors_repaired_chain.res", "yew_chain_gap.scn", "tor_feeds_the_chain.tscn"]:
		if not ResourceLoader.exists(BASE + path): return {}
	return {"shots":[
		{"subject":"node:TheSmithAtTheWall", "framing":"reaction", "axis":Vector3(-.14,0.,1.),
			"distance":1.57, "target_height":0., "include_player":false, "seconds":2.7,
			"caption":"Tor takes up the chain he repaired overnight. His thumb covers the bright side of one link."},
		{"subject":"node:ChainThroughStone", "framing":"insert", "axis":Vector3(-.26,0.,1.),
			"distance":.65, "target_height":0., "elevation_degrees":17., "include_player":false, "seconds":3.4,
			"caption":"Tor feeds the chain through the gap. Two links click over the wedge. He eases his fingers open."}
	]}

static func stage(layer: Node, root: Node3D, shot: int, reduced: bool) -> void:
	if not ResourceLoader.exists(SCENE, "PackedScene"): return
	var packed := load(SCENE) as PackedScene
	var work := packed.instantiate() as Node3D
	root.add_child(work)
	work.call("show_action", shot, reduced, layer.game.audio)

func show_action(shot: int, reduced: bool, audio: Node) -> void:
	fed_index = smith.find_blend_shape_by_name("Feed")
	eased_index = smith.find_blend_shape_by_name("Ease")
	var eyes: Vector3 = smith.mesh.get_meta("eyes")
	var hand: Vector3 = strand.mesh.get_meta("grip")
	var bearing: Vector3 = strand.mesh.get_meta("bearing")
	var draw: Vector3 = strand.mesh.get_meta("feed")
	$TheSmithAtTheWall.position = eyes.lerp(hand, .51)
	$ChainThroughStone.position = (hand + .55*draw).lerp(bearing, .48)
	bearing_sound.position = bearing
	if is_instance_valid(audio): bearing_sound.bus = audio.cue_bus_name
	if reduced:
		_pose(1., 1., false)
	elif shot == 0:
		_pose(0., 0., false)
	else:
		_pose(0., 0., false)
		var motion := create_tween()
		motion.tween_interval(.22)
		motion.tween_method(_advance_feed, 0., 1., 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		motion.tween_interval(.20)
		motion.tween_method(_ease_fingers, 0., 1., .75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _advance_feed(amount: float) -> void:
	_pose(amount, 0., true)

func _ease_fingers(amount: float) -> void:
	_pose(1., amount, false)

func _pose(feed: float, ease: float, audible: bool) -> void:
	# Each adjacent target advances the same physical length around the
	# corner. Straight stock stays in his fingertips until the grip eases.
	var steps := strand.get_blend_shape_count()
	var t := feed*steps
	for i in steps:
		strand.set_blend_shape_value(i, maxf(0., 1.-absf(t-(i+1))))
	if fed_index >= 0:
		smith.set_blend_shape_value(fed_index, feed*(1.-ease) if eased_index >= 0 else feed)
	if eased_index >= 0: smith.set_blend_shape_value(eased_index, ease)
	# Each of the three shirt shapes was fitted to the smith's corresponding
	# posed forearms. Keep both cuffs with the hands, including in a still shot.
	shirt.set_blend_shape_value(0,feed*(1.-ease))
	shirt.set_blend_shape_value(1,ease)
	if audible:
		# Upright links ten and eight meet the polished bearing at s=.507 m.
		if prior_feed < .121 and feed >= .121:
			bearing_sound.pitch_scale = .83
			bearing_sound.play()
		elif prior_feed < .821 and feed >= .821:
			bearing_sound.pitch_scale = .90
			bearing_sound.play()
	prior_feed = feed
