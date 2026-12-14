extends "res://scripts/interactable.gd"

const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const STATION := "children_and_the_square_hen"
const LABEL := "Watch the children bargain with the hen"
const HEN := "res://assets/narrative_props/greyfen/greyfen_square_hen.tscn"
const CHILDREN := "res://assets/narrative_props/greyfen/bench_hen_children.tscn"
const EDGE := Vector3(.96, 0., 1.10)
const PERCH := Vector3(.48, 0., .11)
const CLEAR_OF_LEGS := Vector3(.62, 0., .47)
const FAR_SIDE := Vector3(1.88, 0., .95)
const FACING := .30
const OFFER_SECONDS := 3.90

var game: Node
var cast: Node3D
var children: Node3D
var hen: Node3D
var crumb: MeshInstance3D
var crumb_at_hand := Transform3D.IDENTITY
var landing := Vector3(.72,.008,.65)
var watching := false
var escaped := false
var settled := false
var reduced := false
var next_look := 0.
var idle_clock := 0.
var idle_sample := 0.

static func install(host: Node, bench: Node3D) -> void:
	if not is_instance_valid(bench) or bench.has_node(STATION): return
	if not bench.has_node("shrine_prayer_VisibleProp") or not bench.has_node("ShrineBenchSupports"): return
	var site := new()
	site.setup(STATION, "field_observation", LABEL)
	site.game = host
	site.position = EDGE
	site.display_name = "The children and the square hen"
	site.build_collision(.57)
	site.set_meta("interaction_anchor", Vector3(0., .69, 0.))
	site.set_meta("interaction_reach", 1.9)
	site.hide()
	site.set_interaction_enabled(false)
	bench.add_child(site)
	host._connect_interactable(site, bench.get_parent())

func get_context_prompt() -> String:
	return LABEL

func get_prompt_model() -> Dictionary:
	var model := super.get_prompt_model()
	model.verb = "Watch"
	model.subject = "The children and the square hen"
	return model

func _in_square() -> bool:
	if not is_instance_valid(game) or game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(self): return false
	if not is_instance_valid(game.player) or not is_instance_valid(game.day_night): return false
	if game.day_night.current_phase == "night" or game.day_night.current_weather == "storm": return false
	if game.story_state.get_flag("final_choice_completed", false) or game.story_state.get_flag("open_road_relocation_started", false): return false
	return game.story_state.get_flag("novel_edition", 0) != 1 or game.story_state.get_flag("novel_prologue_closed", false)

func _process(delta: float) -> void:
	if watching: return
	next_look -= delta
	if next_look <= 0.:
		next_look = .42
		var nearby: bool = _in_square() and game.player.global_position.distance_squared_to(global_position) < 19.*19.
		if not nearby:
			hide()
			set_interaction_enabled(false)
			if (escaped or settled) and is_instance_valid(cast): _home()
			return
		if cast == null and not _mount(): return
		show()
		reduced = game.settings != null and bool(game.settings.settings.get("reduced_motion", false))
		if (escaped or settled) and game.player.global_position.distance_squared_to(global_position) > 7.5*7.5:
			var camera := get_viewport().get_camera_3d()
			if camera == null or not camera.is_position_in_frustum(hen.global_position + Vector3.UP*.20): _home()
		set_interaction_enabled(not escaped)
	if not visible or cast == null or escaped or settled: return
	# Leave room for the player to walk up and observe the exchange. Small,
	# infrequent head movements also read from the normal third-person view.
	idle_clock = fmod(idle_clock + delta, 9.4)
	idle_sample -= delta
	if idle_sample > 0.: return
	idle_sample = .40 if reduced else .07
	var glance := sin(clampf((idle_clock - 3.) / 2.2, 0., 1.)*PI)
	var amount := .22 if reduced else .035 + glance*.22
	children.set_progress(amount, reduced)
	hen.set_progress(amount, reduced)

func _mount() -> bool:
	if game.runtime_packs != null and not game.runtime_packs.square_art_ready(): return false
	if not ResourceLoader.exists(HEN, "PackedScene") or not ResourceLoader.exists(CHILDREN, "PackedScene"): return false
	var bird := load(HEN) as PackedScene
	var pair := load(CHILDREN) as PackedScene
	if bird == null or pair == null: return false
	cast = Node3D.new()
	cast.position = -EDGE
	add_child(cast)
	children = pair.instantiate() as Node3D
	hen = bird.instantiate() as Node3D
	cast.add_child(children)
	cast.add_child(hen)
	var focus := Marker3D.new()
	focus.name = "UnderTheBench"
	cast.add_child(focus)
	focus.position = Vector3(.23,.45,.30)
	crumb = children.get_node_or_null("OfferedCrumb/BreadCrumb") as MeshInstance3D
	if crumb != null:
		crumb_at_hand = crumb.transform
		var body := hen as MeshInstance3D
		var marks: PackedVector3Array = body.mesh.get_meta("crumb_grip", body.mesh.get_meta("beak", PackedVector3Array()))
		var peck := body.find_blend_shape_by_name("Peck")
		if peck >= 0 and peck+1 < marks.size():
			landing = CLEAR_OF_LEGS + Basis(Vector3.UP, FACING)*marks[peck+1]
			landing.y = maxf(.001, -crumb.get_aabb().position.y)
	_home()
	return true

func _home() -> void:
	hen.position = PERCH
	hen.rotation.y = FACING
	hen.set_progress(0., reduced)
	children.set_progress(0.,reduced)
	if is_instance_valid(crumb):
		crumb.top_level = false
		crumb.transform = crumb_at_hand
		crumb.show()
	escaped = false
	settled = false
	idle_clock = 0.

func look(host: Node) -> void:
	if host != game or not _in_square() or not is_interaction_enabled() or watching or cast == null: return
	if game.player.global_position.distance_to(global_position) > 2.8 or not game.input_router.is_gameplay_context(): return
	var novel: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if novel != null and not novel.pending.is_empty(): return
	var later: bool = game.quests.is_completed("main_road_of_crows") or game.quests.is_objective_done("main_road_of_crows","return_village")
	var direction := Exchange.new()
	direction.site = self
	direction.later = later
	var text := "One child holds out a crumb. The hen takes it, tips her beak up and swallows. Both children are still waiting."
	if reduced: text = "The hen has the bread in her beak. Both children are still waiting."
	if later: text = "The hen gets the crumb and slips past the outstretched hands. “She’s got away again!”"
	var shot := {"site_arrangement":direction,"subject":"node:UnderTheBench","framing":"pair","include_player":false,
		"axis":get_parent_node_3d().global_basis * Vector3(.22,0,1.).normalized(),"distance":2.92,"target_height":0.,
		"elevation_degrees":7.,"seconds":OFFER_SECONDS+1.75,"caption":text}
	Director.play_arrangement(novel if novel != null else self, game, STATION, self, shot, "Under the square bench")

class Exchange extends RefCounted:
	var site: Node3D
	var later := false
	var dropped := false
	var taken := false
	var swallowed := false
	var from_hand := Vector3.ZERO
	var got_away := false
	var last_footfall := Vector3.INF
	var run_distance := 0.

	func _corner() -> Vector3:
		return site.CLEAR_OF_LEGS+Vector3(sin(site.FACING),0,cos(site.FACING))*.34

	func bind_site(host: Node, subject: Node3D, _shot: Dictionary) -> bool:
		if subject != site or not site.is_visible_in_tree() or site.escaped or site.watching or host != site.game: return false
		if site.settled: site._home()
		site.watching = true
		return true

	func dress(stage: Node3D) -> void:
		stage.tree_exiting.connect(_leave, CONNECT_ONE_SHOT)
		if site.reduced:
			site.children.set_progress(.70, true)
			site.hen.position = site.FAR_SIDE if later else site.CLEAR_OF_LEGS
			if later:
				var toward:Vector3=site.FAR_SIDE-_corner()
				site.hen.rotation.y=atan2(toward.x,toward.z)
			site.hen.set_progress(.76, true, true)
			_drop(.99)
			_take_bread(0.)
			got_away = later
			return
		var movement := stage.create_tween()
		movement.tween_interval(.20)
		movement.tween_method(_offer, 0., 1., site.OFFER_SECONDS)
		if later: movement.tween_method(_run, 0., 1., 1.36)

	func _drop(t: float) -> void:
		if not is_instance_valid(site.crumb) or t < .44 or taken: return
		if not dropped:
			from_hand = site.cast.to_local(site.crumb.global_position)
			site.crumb.top_level = true
			dropped = true
		var across := clampf((t-.44)/.22, 0., 1.)
		var landing: Vector3 = site.landing
		var at := from_hand.lerp(landing, across)
		at.y = lerpf(from_hand.y, landing.y, across*across)
		site.crumb.global_position = site.cast.to_global(at)

	func _offer(t: float) -> void:
		if not is_instance_valid(site) or not is_instance_valid(site.hen): return
		site.children.set_progress(t)
		_drop(t)
		site.hen.position = site.PERCH.lerp(site.CLEAR_OF_LEGS, smoothstep(.21,.54,t))
		if t > .21 and t < .54:
			site.hen.set_escape(site.PERCH.distance_to(site.hen.position), false)
		elif t >= .54:
			# Reach the fallen bread with the real peck pose, after both
			# planted feet have come out from the underside of the bench.
			var peck := remap(t,.54,1.,.26,1.)
			site.hen.set_progress(peck, false, true)
			if peck >= .495: _take_bread(smoothstep(.78,.85,peck))
		else:
			site.hen.set_progress(t, false)

	func _take_bread(inward: float) -> void:
		if not dropped or swallowed or not is_instance_valid(site.crumb): return
		taken = true
		var grip: Vector3 = site.hen.crumb_grip
		var inside: Vector3 = site.hen.mouth
		var center: Vector3 = site.crumb.get_aabb().get_center()
		site.crumb.global_position = site.hen.to_global(grip.lerp(inside,inward)) - site.crumb.global_basis*center
		if inward >= .999:
			swallowed = true
			site.crumb.hide()

	func _run(t: float) -> void:
		# Leave along the direction her toes already point, then round the
		# child's reaching hand. Both the foot cycle and yaw follow the bend.
		var start:Vector3=site.CLEAR_OF_LEGS
		var end:Vector3=site.FAR_SIDE
		var corner:=_corner()
		var u:=smoothstep(0.,1.,t)
		var near_side:=start.lerp(corner,u)
		var far_side:=corner.lerp(end,u)
		var step:=near_side.lerp(far_side,u)
		if not last_footfall.is_finite(): last_footfall=start
		run_distance+=last_footfall.distance_to(step)
		last_footfall=step
		site.hen.position=step
		var toward:=far_side-near_side
		site.hen.rotation.y=atan2(toward.x,toward.z)
		var open:=smoothstep(.02,.25,t)*(1.-smoothstep(.35,.75,t))
		site.hen.set_escape(run_distance,false,open)
		got_away = t >= .98

	func _leave() -> void:
		if not is_instance_valid(site): return
		site.watching = false
		# Hand back a settled street. A skip during the toss must not leave
		# the bread hanging in the lane or the hen balanced mid-stride.
		if dropped: _drop(1.)
		if got_away:
			site.escaped = true
			site.hen.set_progress(.90, site.reduced, taken and not swallowed)
			site.set_interaction_enabled(false)
		elif dropped or site.reduced:
			site.settled = true
			site.children.set_progress(.78,site.reduced)
			site.hen.set_progress(.85, site.reduced, taken and not swallowed)
		else:
			site._home()
		if taken and not swallowed: _take_bread(0.)
