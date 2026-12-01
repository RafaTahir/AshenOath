extends "res://tools/verify_novel_field_performances.gd"

const Shorts = preload("res://scripts/views/novel/cinematic_short_scenes.gd")
const Work = preload("res://scripts/builders/novel/working_places.gd")
const CrowEye = preload("res://scripts/views/novel/crow_eye_composition.gd")

class ShortServices extends Services:
	var input_router: Node

func _run() -> void:
	OS.add_logger(error_log)
	game = Game.new()
	game.add_child(game.zone_residency)
	helper = Helper.new()
	story = Story.new()
	root.add_child(helper)
	root.add_child(story)
	game.story_state = story
	game.asset_helper = helper
	services.quests.free()
	services.runtime_packs.free()
	services.free()
	services = ShortServices.new()
	root.add_child(services)
	services.add_child(services.quests)
	services.add_child(services.runtime_packs)
	services.story_state = story
	services.asset_helper = helper
	services.player = Pawn.new()
	root.add_child(services.player)
	_stage_region("greyfen")
	_receipts()
	_check_match()
	await _staging()
	zone.free()
	services.player.free()
	services.free()
	game.free()
	helper.free()
	story.free()
	await _settle(2)
	OS.remove_logger(error_log)
	failures.append_array(error_log.errors)
	print("SHORT CINEMATICS ", JSON.stringify({"checks":checks, "failures":failures}))
	quit(0 if failures.is_empty() else 1)

func _receipts() -> void:
	story.set_flag("novel_step_two_doors", 2)
	_check(Shorts.resolve("two_doors", 1, "after", story).is_empty(), "classic edition retains its presentation")
	story.set_flag("novel_edition", 1)
	_check(Shorts.resolve("two_doors", 1, "before", story).is_empty(), "a door has to be laid first")
	story.set_flag("novel_step_loaned_bell", 1)
	_check(Shorts.resolve("loaned_bell", 0, "after", story).is_empty(), "Elna has not answered")
	for custody: String in ["loan", "declined"]:
		story.set_flag("novel_bell_custody", custody)
		var final_shot: Dictionary = Shorts.resolve("loaned_bell", 0, "after", story).shots.back()
		_check(str(final_shot.caption).contains("Kael") == (custody == "loan"), "ownership in bell cut: " + custody)
	story.set_flag("novel_step_grain_lane", 3)
	for group in range(8):
		var people := ["mira","rook","anwen"]
		var volunteers := 0
		for i in people.size():
			var willing := bool(group & (1 << i))
			volunteers += int(willing)
			story.set_flag("witness_consent_" + str(people[i]), "voluntary" if willing else "refused")
		var shots: Array = Shorts.resolve("grain_lane", 2, "after", story).shots
		_check(shots.size() == maxi(2, volunteers + 1), "assembly projects only volunteers, subset " + str(group))
		var length := 0.0
		for shot: Dictionary in shots: length += float(shot.seconds)
		_check(length >= 5.0 and length <= 12.0, "all hearing cuts stay short")
	story.set_flag("final_covenant", "open_road")
	story.set_flag("novel_departure_requests_verified", true)
	for leg in range(1, 4):
		story.set_flag("novel_departure_legs", leg)
		var cut := Shorts.resolve("open_road_ferry", leg, "after", story)
		_check(cut.shots[0].axis == Vector3(0.25,0,1) and cut.shots[0].subject == "node:LandingMark", "same dock axis, earned ferry leg " + str(leg))
		_check(Shorts.resolve("open_road_ferry", leg % 3 + 1, "after", story).is_empty(), "other ferry legs are absent")
	for route: String in Shorts.SPRING:
		var scene := "spring_" + route
		story.set_flag("final_covenant", route)
		story.set_flag("final_choice_completed", true)
		story.set_flag("novel_step_" + scene, 3)
		story.set_flag("novel_done_" + scene, true)
		story.set_flag("novel_spring_route", route)
		story.set_flag("novel_season", "winter")
		_check(Shorts.resolve(scene, 2, "after", story).is_empty(), "no early spring on " + route)
		story.set_flag("novel_season", "spring")
		var snapshot: Dictionary = story.save_state().duplicate(true)
		_check(Shorts.resolve(scene, 2, "after", story).shots.size() == 2, "earned spring work on " + route)
		_check(snapshot == story.save_state(), "short scene preserves durable state")

func _check_match() -> void:
	var camera := Camera3D.new()
	zone.add_child(camera)
	var poses := [Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(1.8,0.3,0.2)),Transform3D(Basis.from_euler(Vector3(0.089,-0.294,0.124)).scaled(Vector3.ONE * 3.3),Vector3(0.01,1.1,0.1))]
	var prior := Vector2.ZERO
	for i in poses.size():
		var pose: Transform3D = poses[i]
		CrowEye.frame(camera, pose)
		var eye := camera.unproject_position(pose * Vector3(0.012,0.019,0.002))
		if i > 0: _check(eye.distance_to(prior) < 0.1, "the same point of brass matches across two different token transforms")
		prior = eye
	camera.free()

func _staging() -> void:
	var rows := [["two_doors",1,"BurialDoors"],["loaned_bell",0,"BellMouth"],["tally_house",1,"MarginHand"],["rook_schedule",1,"ServingLadle"],["rook_schedule",2,"CrewBook"],["culvert",1,"LineGrip"],["seals",0,"ClosureDate"],["seals",2,"SuppressionDate"],["pear_and_broth",1,"HalfMeasure"],["grain_lane",0,"WitnessChair"],["grain_lane",2,"HearingCopy"],["open_road_ferry",2,"LandingMark"]]
	for row: Array in rows:
		var stage := Node3D.new()
		zone.add_child(stage)
		Shorts.apply(layer, row[0], row[1], "after", 0, stage)
		_check(stage.find_child(row[2],true,false) != null, "authored subject exists: " + str(row[2]))
		if row[2] == "LineGrip" or row[2] == "ServingLadle":
			var id := "FieldActor_culvert_line_second" if row[2] == "LineGrip" else "FieldActor_kitchen_server"
			_check(stage.find_child(id,true,false) != null, "prepared worker at " + str(row[2]))
		stage.free()
		await _settle(2)
	for row: Array in [["greyfen","witness"],["greyfen","mercy"],["hart_glade","duty"],["hart_glade","ash"],["hearthward","concord"],["hearthward","open_road"]]:
		var key := "spring_" + str(row[1])
		for branch: String in Shorts.SPRING:
			story.set_flag("novel_done_spring_" + branch, branch == row[1])
		story.set_flag("final_covenant", row[1])
		story.set_flag("novel_spring_route", row[1])
		Work.project(layer, row[0], story)
		var stage := Node3D.new()
		zone.add_child(stage)
		Shorts.apply(layer, key, 2, "after", 0, stage)
		var spot := stage.find_child(Shorts.SPRING[row[1]][0],true,false) as Node3D
		var outcome := layer.get_node_or_null("WorkAftermath/" + key) as Node3D
		_check(spot != null and outcome != null and spot.global_position.distance_to(outcome.global_position) < 1, "final insert is on the permanent work: " + key)
		stage.free()
		await _settle(2)
