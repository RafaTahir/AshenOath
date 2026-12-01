extends "res://tools/verify_community_world_input.gd"

const GUARDIAN_CHOICES := {
	"relocated": "Move its protection path beyond the farms",
	"supervised": "Keep it at the fold under a disclosed village watch",
	"killed": "End the dangerous guardian",
}

const WILLOW_GRIPS := {
	"novel_willow_frame_0": "Weight the tree side",
	"novel_willow_frame_1": "Match the two heels",
	"novel_willow_frame_2": "Square to the bank",
	"novel_willow_frame_3": "Turn along the jamb",
}

## A directed beat can bracket either a choice or the physical work itself.
## Let real-time shots finish before trying the next normal game input.
func _watch_direction() -> void:
	var limit := Time.get_ticks_msec() + 90000
	var last_shot := -1
	var last_elapsed := -1.0
	while is_instance_valid(game.zone_root):
		var director: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes/CinematicDirection")
		if director == null: return
		# A low-frame-rate capture can take longer than wall-clock playback.
		# Time out a stalled shot while allowing a progressing shot to finish.
		if director.shot_index != last_shot or director.elapsed > last_elapsed + 0.1:
			last_shot = director.shot_index
			last_elapsed = director.elapsed
			limit = Time.get_ticks_msec() + 90000
		elif Time.get_ticks_msec() >= limit:
			_fail("Cinematic did not release input")
			return
		await process_frame

## Read-only observations after continuing an explicitly labelled boundary journey.
## Story progression is earned through physical movement, normal Use and dialogue.
func _ready(expected: String) -> void:
	if not failures.is_empty(): return
	var deadline := Time.get_ticks_msec()+600000
	var sample := 0
	while Time.get_ticks_msec()<deadline:
		if game.game_started and str(game.current_zone_id)==expected and not game.zone_transition_pending and not game.zone_load_request_pending and not game._journey_load_pending() and game.pending_player_restore.is_empty() and is_instance_valid(game.player) and game.player.can_control and not paused:
			await _frames(8)
			return
		if Time.get_ticks_msec()>=sample:
			sample=Time.get_ticks_msec()+20000
			print("NOVEL ARRIVAL ",expected," ",game.world_transition.snapshot()," game_started=",game.game_started," paused=",paused," menu=",game.hud.active_menu," frames=",game.zone_transition_frames," transition=",game.zone_transition_pending," restore=",game.journey_continuity.restore_request().get("phase","")," control=",game.player.can_control if is_instance_valid(game.player) else false)
		await process_frame
	_fail("No playable arrival at "+expected)

func _interact(id: String) -> void:
	if not failures.is_empty(): return
	var area := game.zone_root.find_child(id.replace(":","_"),true,false) as Node3D
	if area==null or not area.is_visible_in_tree():
		_fail("No visible action "+id)
		return
	var approaches: Array[Vector3]=[]
	for i in range(8):
		var angle := TAU*i/8
		var point := _ground_point(area.global_position+Vector3(sin(angle),0,cos(angle))*1.05)
		if point.is_finite() and not game.spatial_service.is_position_occupied(point,0.36,1.65):
			approaches.append(point)
	var origin: Vector3 = game.player.global_position
	approaches.sort_custom(func(first: Vector3, second: Vector3) -> bool: return origin.distance_squared_to(first)<origin.distance_squared_to(second))
	if origin.distance_to(area.global_position)<3.0: approaches.push_front(origin)
	if id == "novel_willow_frame_1":
		# From the southeast bank the shoe and the nearby water-edge prints
		# have distinct displayed prompts, even with the shoulder camera.
		var bank := _ground_point(area.global_position + Vector3(.53,0,-.39))
		if bank.is_finite() and not game.spatial_service.is_position_occupied(bank,.36,1.65):
			approaches.push_front(bank)
	var selected := ""
	for point: Vector3 in approaches:
		if game.player.global_position.distance_to(point)>0.38:
			var path := _live_route(point)
			if path.is_empty(): continue
			for waypoint: Vector3 in path:
				await _walk_direct(waypoint)
				if not failures.is_empty(): return
		await _face(area.global_position)
		var look_until := Time.get_ticks_msec()+1400
		while game.active_interactable!=area and Time.get_ticks_msec()<look_until: await process_frame
		if game.active_interactable==area:
			print("NOVEL INPUT ", id)
			await _tap(KEY_E)
			await _frames(6)
			await _watch_direction()
			await _use_willow_grip(id)
			# A resident can cross the prompt as Use is pressed. Walk to the
			# next clear approach if the report choice never took input.
			if id == "novel_omitted_return_1" and not game.hud.dialogue_layer.visible and not paused and game.player.can_control and int(game.story_state.get_flag("novel_step_omitted_return", 0)) == 1:
				selected = str(game.active_interactable)
				continue
			return
		selected = str(game.active_interactable)
	_fail("No clear displayed approach to "+id+"; last focus "+selected)

func _use_willow_grip(id: String) -> void:
	if not WILLOW_GRIPS.has(id): return
	var layer: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if layer == null or not is_instance_valid(layer.manual_work): return
	var buttons: Dictionary = layer.manual_work.controls.buttons
	for side: String in ["left", "right"]:
		var choice: Button = buttons[side]
		if choice.is_visible_in_tree() and choice.text.ends_with(WILLOW_GRIPS[id]):
			await _tap(KEY_A if side == "left" else KEY_D)
			await _tap(KEY_E)
			await _watch_direction()
			return
	_fail("The Willow work did not offer its visible grip: " + WILLOW_GRIPS[id])

func _walk_direct(target: Vector3, stop_zone: String="") -> void:
	if not failures.is_empty(): return
	var deadline := Time.get_ticks_msec()+150000
	var distance := INF
	var stagnant_ticks := 0
	while Time.get_ticks_msec()<deadline:
		if stop_zone!="" and (game.current_zone_id!=stop_zone or game.zone_transition_pending): break
		var offset: Vector3 = target-game.player.global_position
		offset.y = 0
		if offset.length() < 0.36: break
		if paused or not game.player.can_control:
			_fail("Walking lost input ownership in "+str(game.hud.active_menu))
			break
		if offset.length()+0.035 < distance:
			distance = offset.length()
			stagnant_ticks = 0
		else: stagnant_ticks += 2
		if stagnant_ticks > 240: break
		var direction := offset.normalized()
		var forward: float = direction.dot(game.camera_rig.get_flat_forward())
		var right: float = direction.dot(game.camera_rig.get_flat_right())
		_key(KEY_W, forward>0.38)
		_key(KEY_S, forward< -0.38)
		_key(KEY_D, right>0.38)
		_key(KEY_A, right< -0.38)
		await physics_frame
		await physics_frame
	if Time.get_ticks_msec()>=deadline or stagnant_ticks>240:
		var blockers: Array[String]=[]
		for index in game.player.get_slide_collision_count():
			var collision: KinematicCollision3D = game.player.get_slide_collision(index)
			if collision.get_collider() is Node3D: blockers.append("%s at %s normal %s"%[collision.get_collider().get_path(),collision.get_collider().global_position,collision.get_normal()])
		_fail("Walk to %s stopped at %s; velocity %s; colliders %s; menu %s"%[target,game.player.global_position,game.player.velocity,blockers,game.hud.active_menu])
	await _release()

func _initialize() -> void:
	output = OS.get_environment("ASHEN_NOVEL_EVIDENCE")
	case_id = output.get_file()
	var scene_key := str(FileAccess.get_file_as_string(output.path_join("scene.txt"))).strip_edges()
	var guardian := scene_key.trim_prefix("black_dog_") if scene_key.begins_with("black_dog_") else ""
	if guardian in GUARDIAN_CHOICES or guardian in ["legacy_spared", "legacy_hidden", "legacy_killed", "legacy_conflict"]:
		scene_key = "black_dog"
	var willow_boundary := str({"willow_graves_greyfen":"greyfen", "willow_graves_legacy":"greyfen"}.get(scene_key,""))
	if not willow_boundary.is_empty(): scene_key = "willow_frame"
	if output.is_empty() or scene_key not in ["black_dog","willow_frame","tor_wrist","seals","dry_floor","spring_open_road","old_gate_memory","omitted_return","siv_crossing"] or DisplayServer.get_name().to_lower()=="headless":
		quit(2)
		return
	start_ms = Time.get_ticks_msec()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	topology = load("res://scripts/world_sector_manifest.gd")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child.call_deferred(game)
	await _frames(8)
	var deadline := Time.get_ticks_msec()+420000
	while Time.get_ticks_msec()<deadline:
		var available := false
		for control: Button in root.find_children("*","Button",true,false):
			if control.is_visible_in_tree() and not control.disabled and control.text.begins_with("Continue"):
				available=true
				break
		if available or game.startup_prepare_failed: break
		await process_frame
	await _button("Continue")
	region = {"black_dog":"greyfen","willow_frame":"wychwood","siv_crossing":"lantern_reach","tor_wrist":"old_mill","seals":"record_hall","dry_floor":"hearthward","spring_open_road":"hearthward","old_gate_memory":"hart_glade","omitted_return":"hearthward"}[scene_key]
	if not willow_boundary.is_empty(): region = willow_boundary
	await _ready(region)
	report_extra={"seed":"synthetic_boundary","scene":scene_key,"full_campaign_proof":false}
	if not failures.is_empty():
		await _finish()
		return
	if scene_key == "black_dog":
		await _guardian_report(guardian)
		await _finish()
		return
	var story=game.story_state
	_check(story.get_flag("novel_edition",0)==1,"New literary edition loaded")
	if scene_key=="siv_crossing":
		await _evacuate()
		await _finish()
		return
	var layer: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if scene_key=="old_gate_memory" and layer!=null:
		_check(not layer.turns.has(scene_key) and not game.quests.is_objective_done("main_hart_remembers","hear_testimony"),"Arrival alone grants no memory")
		await _interact("white_hart")
		await _dialogue_button("Show me the road as it was")
		await _dialogue_button("Step onto the old road")
		var until := Time.get_ticks_msec()+15000
		while not layer.turns.has(scene_key) and Time.get_ticks_msec()<until and failures.is_empty(): await process_frame
		_check(story.get_flag("novel_hart_showed_road",false),"The living Hart opened the road")
	if layer==null or not layer.turns.has(scene_key):
		_fail("Required scene absent on actual restored sector: "+scene_key)
		await _finish()
		return
	var sequence: Array=layer.turns[scene_key].scene.beats
	var original_day := int(game.day_night.day_count)
	for index in range(int(story.get_flag("novel_step_"+scene_key,0)),sequence.size()):
		if not failures.is_empty(): break
		var beat_zone: String = preload("res://scripts/views/novel/novel_scenes.gd").resolve_beat(sequence[index], story, game.quests, scene_key, region).zone
		if beat_zone != region:
			# The bearers continue across actual sector boundaries.
			await _cross_boundary(beat_zone)
			region = beat_zone
		await _interact("novel_%s_%d"%[scene_key,index])
		if sequence[index].has("choices"):
			var choice_index := -1 if scene_key=="omitted_return" else 0
			await _dialogue_button(sequence[index].choices[choice_index].label)
		var limit := Time.get_ticks_msec()+60000
		var retried := false
		while failures.is_empty() and int(story.get_flag("novel_step_"+scene_key,0))==index and Time.get_ticks_msec()<limit:
			# A displayed Use can arrive during the last input-blocked arrival frame.
			# Retry once only while the original physical action is still idle.
			if not retried and Time.get_ticks_msec()>limit-56000 and not sequence[index].has("choices"):
				var model: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
				var site: Node3D = model.stations.get("novel_%s_%d"%[scene_key,index]) if model != null else null
				if model != null and site != null and game.active_interactable == site and model.pending.is_empty() and model.get_node_or_null("CinematicDirection") == null and game.hud.active_menu == "" and model._valid(scene_key,index,site):
					retried = true
					await _tap(KEY_E)
					await _watch_direction()
					await _use_willow_grip("novel_%s_%d" % [scene_key,index])
			await process_frame
		_check(int(story.get_flag("novel_step_"+scene_key,0))==index+1,"Earned "+str(sequence[index].prompt))
		await _frames(2)
		await _watch_direction()
		if failures.is_empty() and (index == 0 or (scene_key == "willow_frame" and index == 3)):
			await _save_reload(scene_key + ("_at_porch" if index == 3 else "_in_progress"))
			story=game.story_state
			_check(int(story.get_flag("novel_step_"+scene_key,0))==index+1,"Continue restored the next physical step")
	if failures.is_empty():
		_check(bool(story.get_flag("novel_done_"+scene_key,false)),"Reached the scene consequence")
		if scene_key=="willow_frame":
			_check(story.get_flag("novel_oren_buried",false) and game.quests.is_objective_done("main_teeth_in_rain","novel_willow_frame"),"The graves return the original completed burial")
			await _save_reload("willow_graves_completed")
			var restored: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
			var flowers := restored.get_node_or_null("WorkAftermath/family_graves") as Node3D if restored != null else null
			var grave_at: Array = preload("res://scripts/cemetery_staging.gd").WILLOW_FAMILY_GRAVES
			var at_grave := is_instance_valid(flowers) and flowers.is_visible_in_tree() and flowers.global_position.is_equal_approx(Vector3(grave_at[0],0,grave_at[1]))
			_check(game.current_zone_id == "greyfen" and at_grave and flowers.get_child_count() == 3, "The three flowers remain at Greyfen’s reachable family graves after Continue")
			_check(restored != null and not restored.turns.has("willow_frame") and int(game.story_state.get_flag("novel_step_willow_frame",0)) == 5,"Continue leaves the burial receipt complete and prevents a second action")
		if scene_key=="omitted_return": _check(story.get_flag("novel_kael_correction","")=="declined","The refusal survived the protected record handover")
		if scene_key=="old_gate_memory":
			_check(game.quests.is_objective_done("main_hart_remembers","hear_testimony") and str(story.get_flag("final_covenant",""))=="","The testimony leaves every covenant open")
			_check(story.get_flag("novel_hart_question","")=="escort","The Hart answered within its own witnessed history")
		if scene_key=="spring_open_road": _check(int(game.day_night.day_count)==original_day+180,"Explicit spring visit advanced 180 days once")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(output.path_join(scene_key+".png"))==OK,"Recorded the playable scene")
	await _finish()

func _evacuate() -> void:
	var story: Node = game.story_state
	if not story.get_flag("open_road_load_carried",false):
		await _operation("departure_load","open_road_load_carried",18)
	var start_leg := int(story.get_flag("novel_departure_legs",0))
	report_extra["starting_ferry_leg"]=start_leg
	for trip in range(start_leg,3):
		if not failures.is_empty(): return
		if trip==2 and not story.get_flag("novel_departure_second_rescue",false):
			_check(not story.get_flag("novel_bank_cleared",false),"The empty return leaves a live danger on the west bank")
			await _interact("novel_river_pan_0")
			await _wait_flag("novel_done_river_pan",true,12)
			var actor_deadline := Time.get_ticks_msec()+9000
			while get_first_node_in_group("novel_shed_stalker")==null and Time.get_ticks_msec()<actor_deadline and failures.is_empty(): await process_frame
			var creature := get_first_node_in_group("novel_shed_stalker") as Node3D
			_check(is_instance_valid(creature) and creature.is_visible_in_tree() and creature.is_encounter_active(),"The Stalker is present and can act")
			if is_instance_valid(creature):
				await _face(creature.global_position)
				await _snapshot("stalker_at_the_shed")
			await _walk_to(game.zone_root.to_global(Vector3(2.8,0,-3.3)))
			await _wait_flag("novel_bank_cleared",true,35)
			await _operation("departure_second_rescue","novel_departure_second_rescue",18)
		await _interact("community:departure_return_ferry" if trip==1 else "community:ferry")
		if failures.is_empty() and trip==0:
			await _seconds(2.4)
			await _snapshot("bera_aboard")
		var due := Time.get_ticks_msec()+35000
		while failures.is_empty() and int(story.get_flag("novel_departure_legs",0))<=trip and Time.get_ticks_msec()<due: await process_frame
		_check(int(story.get_flag("novel_departure_legs",0))==trip+1,"Physical ferry completed leg "+str(trip+1))
		if trip==0 and failures.is_empty():
			await _save_reload("bera_on_east_bank")
			story=game.story_state
			_check(int(story.get_flag("novel_departure_legs",0))==1,"Continue preserves Bera’s crossing")
	await _operation("departure_delivery","open_road_route_delivered",20)
	if failures.is_empty():
		var manifest: Dictionary = preload("res://scripts/community_ending.gd").departure_manifest(story)
		_check(manifest.arrived_passengers==7,"Both families landed with all seven people")
		_check(story.get_flag("novel_departure_bow_lost",false),"The river kept the hunting bow")
		_check(not game.player.equipment_loadout.bow_available,"Kael cannot draw the lost bow")
		await _snapshot("seven_on_the_east_bank")
		await _interact("novel_borrowed_bow_0")
		await _wait_flag("novel_departure_spare_bow",true,12)
		_check(game.player.equipment_loadout.bow_available,"Kael can equip a replacement after collecting it")

func _guardian_report(case_plan: String) -> void:
	var story = game.story_state
	var legacy := case_plan.begins_with("legacy_")
	var expected: String = {"legacy_conflict": "supervised", "legacy_spared": "", "legacy_hidden": "", "legacy_killed": "killed"}.get(case_plan, case_plan)
	var fate := "killed" if expected == "killed" else "spared"
	if case_plan in ["legacy_hidden", "legacy_conflict"]: fate = "hidden"
	report_extra["guardian_case"] = case_plan
	if not legacy:
		_check(game.quests.is_objective_done("side_black_dog", "find_dog") and not game.quests.is_completed("side_black_dog"), "Toma's report is still open after the investigation")
		_guardian_props("")
		await _interact("farmer_toma")
		await _dialogue_button(GUARDIAN_CHOICES[case_plan])
		await _frames(12)
	_check(str(story.get_flag("black_dog_fate", "")) == fate, "Toma's recorded fate is preserved")
	_check(game.quests.is_completed("side_black_dog"), "The Black Dog report is complete")
	_check(str(story.get_flag("guardian_plan", "")) == ("" if case_plan == "legacy_killed" else expected), "The recorded guardian plan was preserved")
	_guardian_props(expected)
	if failures.is_empty() and not expected.is_empty():
		var outside := expected == "relocated"
		var stance := Vector3(11, 0, -12.05) if outside else Vector3(11, 0, -11.8)
		await _walk_to(stance)
		await _face(Vector3(11.8, 0, -14.3) if outside else Vector3(13.7, 0, -11.8))
		await _frames(18)
		await _snapshot("farm_lane_" + case_plan)
		var lane_zoom := float(game.camera_rig.distance)
		await _look_at_guardian_place(Vector3(12.6, 0.88, -14.3) if outside else Vector3(13.8, 0.87, -11.8))
		var camera := root.get_camera_3d()
		var focus := game.zone_root.find_child("GuardianGrave" if expected == "killed" else "GuardianWaterBowl", true, false) as Node3D
		if focus != null:
			var point := focus.global_position + Vector3.UP * 0.15
			_check(camera.is_position_in_frustum(point), "The bowl or grave falls within the playable camera")
			await _snapshot("guardian_" + case_plan, {"subject_position": str(point), "viewport_point": str(camera.unproject_position(point))})
		if not failures.is_empty(): return
		if outside:
			await _guardian_zoom(lane_zoom)
			await _face(Vector3(11.8, 0, -14.3))
	elif failures.is_empty():
		await _snapshot("guardian_" + case_plan)
	if legacy or not failures.is_empty(): return
	if expected == "relocated":
		await _cross_boundary("wychwood")
		await _cross_boundary("greyfen")
		if not failures.is_empty(): return
		_guardian_props(expected)
		await _snapshot("returned_to_greyfen")
	await _save_reload("guardian_" + expected)
	_guardian_props(expected)
	_check(str(story.get_flag("guardian_plan", "")) == expected and str(story.get_flag("black_dog_fate", "")) == fate and game.quests.is_completed("side_black_dog"), "Continue retained Toma's decision")

func _look_at_guardian_place(point: Vector3) -> void:
	# Use the player's normal close-view control to read the sign and see the pan below it.
	await _guardian_zoom(0.0)
	_check(game.camera_rig.is_first_person(), "The normal mouse wheel reached the close view")
	if not failures.is_empty(): return
	await _face(point)
	var rig = game.camera_rig
	var direction := root.get_camera_3d().global_position.direction_to(point)
	var desired_pitch := asin(direction.y)
	var look := InputEventMouseMotion.new()
	look.device = 0
	look.relative = Vector2(0, (desired_pitch - float(rig.pitch)) / float(rig.sensitivity) * (1.0 if rig.invert_y else -1.0))
	look.screen_relative = look.relative
	Input.parse_input_event(look)
	input_events += 1
	mouse_events += 1
	await _frames(8)

func _guardian_zoom(distance: float) -> void:
	for index in range(16):
		var delta := distance - float(game.camera_rig.distance)
		if absf(delta) <= (0.05 if distance == 0.0 else 0.33): return
		var wheel := InputEventMouseButton.new()
		wheel.device = 0
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP if delta < 0.0 else MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		Input.parse_input_event(wheel)
		input_events += 1
		mouse_events += 1
		await process_frame
		await process_frame

func _guardian_props(plan: String) -> void:
	var expected := {
		"GuardianWaterBowl": plan in ["relocated", "supervised"],
		"GuardianBoundarySign": plan == "relocated",
		"GuardianBoundaryPostLeft": plan == "relocated",
		"GuardianBoundaryPostRight": plan == "relocated",
		"GuardianWatchSign": plan == "supervised",
		"GuardianGrave": plan == "killed",
		"GuardianMarker": plan == "killed",
	}
	for id: String in expected:
		var nodes: Array[Node] = game.zone_root.find_children(id, "Node3D", true, false)
		_check(nodes.size() == (1 if expected[id] else 0), "Greyfen projects the expected count of " + id + " for plan '" + plan + "'")
