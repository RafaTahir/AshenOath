extends RefCounted

const Rules = preload("res://scripts/community_campaign.gd")
const Ending = preload("res://scripts/community_ending.gd")
const FERRY_PATH := "CommunityWork/PublicRoute_ferry/Ferry"
const PASSENGER_SEATS := [Vector3(-0.42,0.25,-0.43), Vector3(0.25,0.25,-0.43), Vector3(-0.42,0.25,0.43), Vector3(0.25,0.25,0.43)]
const FerryLine = preload("res://scripts/core/novel/ferry_line.gd")
const Grandchildren = preload("res://scripts/views/novel/bera_grandchildren.gd")
const Siv = preload("res://scripts/views/novel/siv_crossing.gd")
const WorkControls = preload("res://scripts/views/novel/field_work_controls.gd")
var ferry_line: FerryLine
var ferry_controls: WorkControls
var ferry_yaw := 0.0
var ferry_words := ""
var cohort: Node3D
var director: Node
var game
var zone := ""
var cohort_drivers: Array[Node] = []
var rescue_cast: Node3D
var rescue_visuals: Dictionary = {}

func _ferry_landing(dock: String) -> Vector3:
	return game.zone_root.to_global(Vector3(10.5 if dock=="east" else 3.0,0.02,1.5))

func _novel_rescue_active() -> bool:
	return Ending.novel_departure(game.story_state) and Ending.journey_open(game.story_state)

func _refresh_rescue_cast() -> void:
	var state = game.story_state
	var delivered := Rules._true(state,"open_road_route_delivered")
	var visible := Rules._true(state,"open_road_relocation_started") and ((zone=="lantern_reach" and not delivered) or (zone=="hearthward" and delivered))
	if not visible:
		if is_instance_valid(rescue_cast): rescue_cast.queue_free()
		rescue_cast = null
		return
	var manifest := Ending.departure_manifest(state)
	if manifest.is_empty(): return
	if not is_instance_valid(rescue_cast):
		rescue_cast = Node3D.new()
		rescue_cast.name = "OpenRoadRescue"
		game.zone_root.add_child(rescue_cast)
		for group: Dictionary in manifest.groups:
			var household := Node3D.new()
			household.name = str(group.id)
			rescue_cast.add_child(household)
			for index: int in group.members.size():
				var id := str(group.members[index])
				var role := "villager_human" if id == "siv_father" else "villager_female_human"
				var height := 1.0
				match id:
					"bera_child_1": height = 0.68
					"bera_child_2": height = 0.56
				_add_rescue_actor(household,id,str(group.labels[index]),role,height)
		if zone == "lantern_reach": _add_rescue_actor(rescue_cast,"ferryman","Ferryman","villager_human")
	var boat := game.zone_root.get_node_or_null(FERRY_PATH) as Node3D
	if boat != null and boat.is_in_group("open_road_in_transit"): return
	for group: Dictionary in manifest.groups:
		var household := rescue_cast.get_node(str(group.id)) as Node3D
		var bera := str(group.id) == "bera"
		if zone == "hearthward":
			household.position = Vector3(-8.8,0,3.0) if bera else Vector3(-7.0,0,3.0)
		elif bool(group.arrived):
			household.position = Vector3(11.2,0,-1.3 if bera else 1.1)
		else:
			household.position = Vector3(1.9,0,1.1 if bera else -1.5)
		for index: int in household.get_child_count():
			household.get_child(index).position = Vector3((index % 2)*0.72,0,0.65 if index >= 2 else 0.0)
		if bera: Grandchildren.stand_together(household)
		else: Siv.stand_with_father(household, zone == "lantern_reach" and not Rules._true(state, "novel_departure_upstream_guide_lost"))
	var ferryman := rescue_cast.get_node_or_null("ferryman") as Node3D
	if ferryman != null:
		var dock := Ending.departure_dock(state)
		ferryman.position = Vector3(10.4 if dock=="east" else 2.6,0,-0.45)
		if ferryman.has_meta("outboard_yaw"):
			ferryman.rotation.y = float(ferryman.get_meta("outboard_yaw"))

func _add_rescue_actor(parent: Node3D, id: String, label_text: String, role: String, height: float = 1.0) -> void:
	var ferryman := id == "ferryman"
	var child := id if id in [Grandchildren.OLDER,Grandchildren.YOUNGER] else ""
	var pose_key := id if ferryman or not child.is_empty() else role
	var visual: PackedScene = Siv.figure() if id == "siv" else null
	if visual == null and not rescue_visuals.has(pose_key):
		var sleeve := Grandchildren.sleeve_height(parent,height) if id == Grandchildren.YOUNGER else 0.0
		rescue_visuals[pose_key] = load("res://scripts/community_presentation.gd").rescue_passenger_visual(game, role, ferryman, child, sleeve)
	if visual == null: visual = rescue_visuals[pose_key]
	if visual == null: return
	var body := Node3D.new()
	body.name = id
	body.rotation.y = -PI/2.0
	body.scale = Vector3.ONE * height
	parent.add_child(body)
	var pose := visual.instantiate() as Node3D
	body.add_child(pose)
	if id == "bera":
		preload("res://scripts/views/novel/bera_pale_headcloth.gd").attach(body, pose)
	if id == "siv_father" and pose.has_meta(Siv.SHOULDERS):
		body.set_meta(Siv.SHOULDERS, pose.get_meta(Siv.SHOULDERS))
	for key: String in ["sleeve","pinch","forward"]:
		if pose.has_meta(key): body.set_meta(key,pose.get_meta(key))
	if ferryman and pose.has_meta("outboard_yaw"):
		body.rotation.y = float(pose.get_meta("outboard_yaw"))
		body.set_meta("outboard_yaw", body.rotation.y)
	var label := Label3D.new()
	label.text = label_text
	label.position.y = 1.92
	label.font_size = 21
	label.pixel_size = 0.0035
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 7.0
	body.add_child(label)

func _rescue_cast_ready() -> bool:
	if not is_instance_valid(rescue_cast): return false
	for group: Dictionary in Ending.NOVEL_GROUPS:
		var household := rescue_cast.get_node_or_null(str(group.id))
		if household == null or household.get_child_count() != int(group.passengers): return false
	return zone != "lantern_reach" or rescue_cast.has_node("ferryman")

func _place_rescue_aboard(boat: Node3D, leg: Dictionary) -> void:
	var ferryman := rescue_cast.get_node("ferryman") as Node3D
	ferryman.global_position = boat.to_global(Vector3(-0.72,0.25,0))
	if ferryman.has_meta("outboard_yaw"):
		ferryman.global_rotation.y = boat.global_rotation.y + float(ferryman.get_meta("outboard_yaw"))
	if int(leg.passengers) == 0: return
	var household := rescue_cast.get_node(str(leg.group)) as Node3D
	household.global_position = boat.global_position
	for index: int in household.get_child_count():
		household.get_child(index).position = PASSENGER_SEATS[index]
	if leg.group == "bera": Grandchildren.stand_together(household)
	elif leg.group == "siv": Siv.stand_with_father(household, false)

func _passage_safe() -> bool:
	return is_instance_valid(game.player) and game.player.can_control and not game.player.transition_locked and float(game.player.health_component.health)>0 and float(game.player.hurt_react_time)<=0 and not game._journey_load_pending() and not game.zone_transition_pending and not game.zone_load_request_pending and game.pending_player_restore.is_empty() and not director._danger_near(game)

static func _position(value: Array) -> Vector3:
	return Vector3(float(value[0]),float(value[1]),float(value[2]))

func _cohort_motion(velocity: Vector3) -> void:
	for driver: Node in cohort_drivers:
		if is_instance_valid(driver): driver.set_locomotion_motion(velocity,true)

func _present_rescue_landing(leg: int) -> void:
	if leg not in [1, 2, 3]: return
	var layer := game.zone_root.get_node_or_null("StoryActivities/NovelScenes") as Node
	var ferry := game.zone_root.get_node_or_null(FERRY_PATH) as Node3D
	if layer != null and ferry != null:
		preload("res://scripts/views/novel/cinematic_direction.gd").play(layer, "open_road_ferry", leg, "after", ferry, Callable(), "The ferry crossing")

func _line_caption() -> void:
	if not is_instance_valid(ferry_controls): return
	var words := ferry_line.cue()
	if ferry_line.mistake: words = "The lighter swings. " + words
	if words != ferry_words:
		ferry_words = words
		ferry_controls.show_step(words,"Pay out","Take up","Make fast" if ferry_line.span == FerryLine.SPANS else "Steady")

func _refresh_cohort() -> void:
	var state=game.story_state
	var visible := Ending.departing(state) and Rules._true(state,"open_road_relocation_started") and ((zone=="lantern_reach" and not Rules._true(state,"open_road_route_delivered")) or (zone=="hearthward" and Rules._true(state,"open_road_route_delivered")))
	if not visible:
		if is_instance_valid(cohort): cohort.queue_free()
		cohort=null; cohort_drivers.clear()
		return
	if not is_instance_valid(cohort):
		cohort=Node3D.new(); cohort.name="OpenRoadHouseholds"
		game.zone_root.add_child(cohort)
		for index in range(2):
			var role := "villager_human" if index==0 else "villager_female_human"
			var visual=game._make_role_visual(role,"characters",Vector3.ONE)
			if visual==null:
				push_error("Required relocated household visual is unavailable: "+role)
				continue
			var body := Node3D.new()
			body.name=Ending.HOUSEHOLDS[index]; body.position.z=-.36 if index==0 else .36
			body.rotation.y=-PI/2.0
			game.player.write_presentation_tag(body, &"locomotion_owner", "community_activity")
			cohort.add_child(body); body.add_child(visual)
			game.player.write_presentation_tag(visual, &"locomotion_owner", "community_activity")
			game._configure_npc_animation(visual,role)
			var driver=visual.get_node_or_null("CharacterAnimationDriver")
			if driver!=null: driver.set_update_rate_hz(30); cohort_drivers.append(driver)
	var progress := clampf(float(state.get_flag("open_road_crossing_progress",0.0)),0.0,1.0)
	cohort.position=Vector3(-8.4,0,3.4) if zone=="hearthward" else Vector3(lerpf(3.0,10.5,progress),.185,0)
	if zone=="lantern_reach" and str(state.get_flag("community_route",""))=="ferry": cohort.position=Vector3(10.8,0,-1.5) if progress>=1.0 else Vector3(2,0,0)
	for index in cohort.get_child_count(): cohort.get_child(index).position=Vector3(0,0,-.36 if index==0 else .36)
	_cohort_motion(Vector3.ZERO)

func _cohort_ready() -> bool:
	if not is_instance_valid(cohort) or cohort.get_child_count() != 2 or cohort_drivers.size() != 2:
		return false
	for body: Node3D in cohort.get_children():
		if not body.is_visible_in_tree(): return false
	for driver: Node in cohort_drivers:
		if not is_instance_valid(driver) or not driver.is_valid(): return false
	return true
