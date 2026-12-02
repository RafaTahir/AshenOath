extends RefCounted

const Seats = preload("res://scripts/builders/novel/returned_listening_stools.gd")
const Paper = preload("res://scripts/builders/novel/tabletop.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const ReadingHand = preload("res://scripts/views/novel/held_reading_hand.gd")

var branch := ""
var stools: Node3D
var hand: ReadingHand

static func passage(state: Node) -> Dictionary:
	var choice := Seats.outcome(state)
	if choice.is_empty() or state.get_flag("novel_step_jem_crumbs", 0) != 1: return {}
	var moment := new()
	moment.branch = choice
	var kept := choice == "dates"
	return {"shots":[{"site_arrangement":moment, "subject":"node:FirstNightClose", "framing":"insert",
		"include_player":kept, "target_height":0.0, "elevation_degrees":46.0 if kept else 22.0,
		"seconds":5.2 if kept else 3.7, "caption":"Her brother died before dawn on the fourth day. Her mother lived two days longer. Kael keeps just those dates." if kept else "Both stools are back on the cart. Kael takes no copy."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "hearthward" or not site.is_visible_in_tree() or str(site.get("interaction_id")) not in ["saga_nera", "saga_maren"]: return false
	# Observe the result at its real dialogue owner. Her station, pose, schedule
	# and the separate terms of her other conversations belong to their own owners.
	if site.get_meta("community_actor_id", "") != "nera" and Cast.registered_actor(game.zone_root, "saga_nera") != site: return false
	if Seats.outcome(game.story_state) != branch: return false
	var size := game.get_viewport().get_visible_rect().size
	var aspect := maxf(0.1, size.x / maxf(1.0, size.y))
	var frame := tan(deg_to_rad(18.5)) * aspect * clampf(1.0 / aspect, 1.0, 1.7)
	if branch == "private":
		stools = Seats.project(game.zone_root, game.story_state)
		if stools == null or not stools.is_visible_in_tree(): return false
		shot.axis = stools.global_basis * Vector3(0.17, 0, -1)
		shot.distance = maxf(1.82, 0.66 / frame)
		return true
	hand = ReadingHand.new()
	if not hand.fit_player(game.player):
		hand.free()
		return false
	shot.axis = hand.lens
	shot.distance = maxf(0.35, 0.112 / frame)
	return true

func dress(stage: Node3D) -> void:
	var aim := Marker3D.new()
	aim.name = "FirstNightClose"
	stage.add_child(aim)
	if branch == "private":
		aim.global_position = stools.to_global(Vector3(0, 0.17, 0))
		return
	# A narrow slip for the two authorized entries. Nera’s page stays with her.
	var slip := Node3D.new()
	slip.name = "DateSlip"
	stage.add_child(slip)
	slip.global_transform = hand.sheet_frame.translated_local(Vector3(-0.005, 0, -0.031))
	Paper.box(slip, Vector3.ZERO, Vector3(0.165, 0.0024, 0.107), Color("#c8baa0"))
	_words(slip, "Fourth day", -0.030)
	_words(slip, "before dawn", -0.013)
	_words(slip, "Two days later", 0.025)
	aim.global_position = slip.to_global(Vector3(0, 0.0013, 0))
	hand.name = "KaelsDateSlipHand"
	hand.mount(stage)

static func _words(parent: Node3D, words: String, z: float) -> void:
	var ink := Label3D.new()
	ink.text = words
	ink.font_size = 36
	ink.pixel_size = 0.00040
	ink.shaded = true
	ink.double_sided = false
	ink.modulate = Color("#423329")
	ink.outline_size = 0
	ink.rotation.x = -PI * 0.5
	ink.position = Vector3(0.004, 0.00155, z)
	parent.add_child(ink)
