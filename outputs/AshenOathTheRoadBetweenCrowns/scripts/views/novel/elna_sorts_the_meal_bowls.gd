extends RefCounted

const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const Cast = preload("res://scripts/views/novel/field_cast.gd")
const ActorMark = preload("res://scripts/views/novel/field_actor_mark.gd")
const Life = preload("res://scripts/character_life_modifier.gd")
const Hands = preload("res://scripts/views/elna_tests_a_bowl.gd")
const Bowl = preload("res://scripts/builders/lantern_chipped_bowl.gd")
const Rules = preload("res://scripts/community_campaign.gd")
const Text = preload("res://scripts/source_text.gd")
const ACTION := "watch_elna_sort_bowls"
const ROLE := "widow_elna"
const TABLE := ^"CommunityWork/kitchen_places"
const DURATION := 6.20

var cast := Cast.new()
var place: Node3D
var mark: ActorMark
var broken: MeshInstance3D
var usable: Node3D
var original := Transform3D.IDENTITY
var hands: Hands
var life: Life
var life_was_active := false
var held_tool: Node3D
var clock: Node
var still := false
var released := false

static func words(field: String) -> String:
	return Text.localize(str(Rules.data().get("elna_bowls", {}).get(field, "")))

static func available(game, person: Node3D) -> bool:
	if str(game.current_zone_id) != "lantern_reach" or not Rules._true(game.story_state, "community_work:kitchen_places"): return false
	if not is_instance_valid(person) or person.is_queued_for_deletion() or not person.is_visible_in_tree(): return false
	if person.get_meta("community_actor_id", "") != "elna" or not person.is_interaction_enabled(): return false
	var table := game.zone_root.get_node_or_null(TABLE) as Node3D
	return table != null and person.global_position.distance_squared_to(table.global_position) < 64.0 and Cast.resident(game.zone_root, ROLE) == person

static func present(owner: Node, keeper: Node3D = null) -> bool:
	var host: Node = owner.host
	var game: Node = host.coordinator if host is ZoneConstructionApi else host
	if not is_instance_valid(game.zone_root) or owner.get_parent() != game.zone_root: return false
	var elna := keeper if keeper != null else Cast.resident(game.zone_root, ROLE)
	if not available(game, elna): return false
	var table := game.zone_root.get_node_or_null(TABLE) as Node3D
	var view := {"site_arrangement":new(), "subject":"node:ElnaAtTheMealPlaces", "framing":"insert",
		"seconds":DURATION, "caption":words("text"), "distance":1.65, "elevation_degrees":12.,
		"axis":table.global_basis * Vector3(-.38, 0, 1.), "target_height":0., "include_player":false}
	return Direction.play_arrangement(owner, game, "elna_sorts_the_bowls", table, view, words("title"))

func bind_site(game: Node, site: Node3D, _shot: Dictionary) -> bool:
	var keeper := Cast.resident(game.zone_root, ROLE)
	if not available(game, keeper): return false
	place = site
	usable = place.get_node_or_null("MealPlaces/Bowl3") as Node3D
	broken = place.get_node_or_null(NodePath(String(Bowl.NAME))) as MeshInstance3D
	if usable == null or broken == null or broken.mesh == null or not broken.is_visible_in_tree() or not usable.is_visible_in_tree(): return false
	if str(keeper.get_meta("locomotion_owner", "")) not in ["", "greyfen_life"]: return false
	mark = ActorMark.new()
	mark.pose = ""
	mark.position = Vector3(.408, 0, -.490)
	mark.rotation.y = PI
	place.add_child(mark)
	if not cast.take(game, place, mark, ROLE, ROLE):
		mark.free()
		return false
	hands = Hands.fit(keeper, cast.driver.skeleton)
	if hands == null:
		cast.release()
		mark.free()
		return false
	original = usable.transform
	life = cast.driver.life_modifier
	if is_instance_valid(life):
		life_was_active = life.active
		if is_instance_valid(life.tool) and life.tool.visible:
			held_tool = life.tool
			held_tool.hide()
		life.active = false
	still = game.input_router.settings_manager != null and bool(game.input_router.settings_manager.settings.get("reduced_motion", false))
	return true

func dress(stage: Node3D) -> void:
	clock = stage.get_parent()
	var aim := Marker3D.new()
	aim.name = &"ElnaAtTheMealPlaces"
	stage.add_child(aim)
	var eye := cast.actor.global_position + Vector3.UP * Cast.Presence.eye_height(cast.actor)
	aim.global_position = eye.lerp(place.to_global(Vector3(.38, .99, -.185)), .49)
	stage.tree_exiting.connect(_release, CONNECT_ONE_SHOT)
	_pose(.44 if still else 0.)
	var motion := ShotClock.new()
	motion.sample = _tick
	stage.add_child(motion)

func _tick() -> void:
	if released: return
	if not is_instance_valid(cast.actor) or cast.interrupted or not cast.actor.is_visible_in_tree() or not is_instance_valid(cast.driver) or cast.driver.dead:
		clock.skip()
		return
	if not still and not clock.paused:
		_pose(clampf(float(clock.elapsed) / DURATION, 0., 1.))

func _pose(t: float) -> void:
	# Her near hand lifts the bowl from the table. The opposite forefinger
	# tests the rim, stops at the raw chip, then goes to the usable place.
	var lift := smoothstep(0., .24, t)
	var reject := smoothstep(.48, .78, t)
	var raised := lift * (1. - reject)
	var test := smoothstep(.20, .43, t)
	var leave_chip := smoothstep(.43, .49, t)
	var turn := lerpf(-.30 * raised, PI, reject)
	var center := Vector3(.42, .84, -.205).lerp(Vector3(.385, 1.21, -.268), raised).lerp(Bowl.REST, reject)
	# Bottom of the physical foot or lip (whichever is lower through the
	# turn) meets the tabletop; no part of the rim passes through the wood.
	var sine := absf(sin(turn))
	center.y += maxf(.053 * sine, Bowl.RADIUS * sine - Bowl.HEIGHT * cos(turn))
	broken.transform = Transform3D(Basis(Vector3.RIGHT, turn), center)
	var chip := Bowl.rim(lerpf(Bowl.CHIP - .80, Bowl.CHIP + .03, test))
	var withdrawn := broken.to_global(chip) + Vector3.UP * (.002 + .037 * leave_chip)
	var guide := smoothstep(.60, .81, t)
	var slide := smoothstep(.80, .94, t)
	usable.transform = original
	usable.position.z -= .066 * guide * (1. - slide)
	var safe_rim := usable.to_global(Vector3(-.103, .100, -.101))
	hands.fingertip = withdrawn.lerp(safe_rim, guide) + Vector3.UP * (.060 * sin(PI * guide) + .035 * smoothstep(.95, 1., t))
	var heel := broken.to_global(Vector3(.066, .024, -.019))
	hands.cradle = heel.lerp(place.to_global(Vector3(.56, .93, -.29)), smoothstep(.74, .91, t))
	hands.forward = place.global_basis.z.slide(Vector3.UP).normalized()
	hands.gaze = withdrawn.lerp(safe_rim, guide)
	hands.effort = 1. - raised

func _release() -> void:
	if released: return
	released = true
	if is_instance_valid(hands):
		hands.active = false
		hands.queue_free()
	if is_instance_valid(life):
		life.active = life_was_active
		if is_instance_valid(held_tool) and life.tool == held_tool and not cast.interrupted: held_tool.show()
	if is_instance_valid(usable): usable.transform = original
	if is_instance_valid(broken): broken.transform = Bowl.resting()
	cast.release()
	if is_instance_valid(mark): mark.queue_free()

class ShotClock extends Node:
	var sample: Callable
	func _process(_delta: float) -> void:
		if sample.is_valid(): sample.call()
