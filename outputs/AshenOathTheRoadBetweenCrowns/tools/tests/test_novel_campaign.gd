extends SceneTree

const Quest = preload("res://scripts/quest_manager.gd")
const Story = preload("res://scripts/story_state.gd")
const Atlas = preload("res://scripts/world_sector_manifest.gd")
const Codec = preload("res://scripts/models/save_payload_codec.gd")
const Fields = preload("res://scripts/models/save_payload_fields.gd")
const Novel = preload("res://scripts/core/novel/novel_campaign.gd")
const Scenes = preload("res://scripts/views/novel/novel_scenes.gd")
const Places = preload("res://scripts/builders/novel/working_places.gd")
const Accounts = preload("res://scripts/core/novel/road_account.gd")
const Revision = preload("res://scripts/campaign_revision.gd")
const Journal = preload("res://scripts/story_journal.gd")
const Dialogue = preload("res://scripts/dialogue_manager.gd")
var failures: Array[String] = []
var checks := 0

func expect(truth: bool, description: String) -> void:
	checks += 1
	if not truth:
		failures.append(description)
		push_error(description)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var quests := Quest.new()
	quests.load_quests("res://data/quests.json")
	var state := Story.new()
	state.set_flag("campaign_revision",2)
	state.set_flag("novel_edition",1)
	expect(quests.configure_campaign_revision(2,true),"new edition quest projection")
	var chapters: Dictionary = {0:true}
	var ids: Dictionary = {}
	var options := 0
	var steps := 0
	for act in range(1,5):
		var rows := Scenes._book(act)
		expect(not rows.is_empty(),"mounted act "+str(act))
		for scene: Dictionary in rows:
			expect(not ids.has(scene.id),"unique scene "+scene.id)
			ids[scene.id]=scene
			chapters[int(scene.chapter)]=true
			check_gates(scene.get("when",{}),quests.quest_defs)
			for i in scene.beats.size():
				var beat: Dictionary=scene.beats[i]
				expect(str(beat.zone) in Atlas.all_ids(),"mapped sector "+str(beat.zone))
				expect(beat.has("actor") != beat.has("at"),"one physical or living actor anchor "+scene.id)
				check_gates(beat.get("when",{}),quests.quest_defs)
				for choice: Dictionary in beat.get("choices",[]):
					options += 1
					check_gates(choice.get("when",{}),quests.quest_defs)
				state.set_flag("novel_step_"+str(scene.id),i)
				var route := Scenes.route(state,"novel_"+str(scene.id),quests,beat.zone)
				expect(route.get("next_action")==beat.prompt and route.get("destination_zone")==beat.zone,"guidance "+str(scene.id)+" "+str(i))
				steps += 1
	for door: Dictionary in ids.two_doors.beats:
		var local_door := Scenes.resolve_beat(door, state, quests, "two_doors", "greyfen")
		expect(local_door.zone == "greyfen" and local_door.at != door.at and local_door.work_steps == door.work_steps, "Kael reaches the original burial work in the village court")
		expect(Scenes.resolve_beat(door, state, quests, "two_doors", "cemetery") == door, "An existing standalone save keeps its burial door")
	var grave: Dictionary = ids.willow_frame.beats.back()
	var district := Scenes.resolve_beat(grave, state, quests, "willow_frame", "greyfen")
	expect(district.zone == "greyfen" and district.at == [13.25,8.65] and district.set == grave.set, "Greyfen’s local court receives the original burial receipt")
	expect(Scenes.resolve_beat(grave, state, quests, "willow_frame", "cemetery") == grave, "The standalone composition retains its original grave coordinates")
	expect(Scenes.route(state,"novel_willow_frame",quests,"wychwood").destination_zone == "greyfen", "the road points new journeys to the reachable cemetery district")
	var packs := preload("res://scripts/core/novel/field_pack_requirements.gd")
	for sector: String in ["greyfen", "cemetery"]:
		expect("novel_field_willow" in packs.for_zone(sector,{"novel_edition":1,"novel_step_willow_frame":4},{}), "the grave field art mounts on Continue in " + sector)
	var legacy_flags := {"campaign_revision":2, "novel_edition":1, "novel_step_willow_frame":4}
	var old := {"version":14, "zone":"cemetery", "world_sector":"cemetery", "player_position":[0,1,10], "story_state":{"flags":legacy_flags}, "quests":{"active":{"main_teeth_in_rain":{}}}}
	var restored := Codec.migrate(old)
	expect(restored.world_sector == "greyfen" and restored.world_position == Fields._local_to_world(restored.player_position,"greyfen") and restored.story_state.flags == legacy_flags, "legacy Willow Continue relocates the unfinished work without minting a receipt")
	expect(Codec.migrate(restored).player_position == restored.player_position, "a second Continue retains the new location")
	for flags: Dictionary in [{"campaign_revision":1},{"campaign_revision":2,"novel_edition":1,"novel_step_willow_frame":3},{"campaign_revision":2,"novel_edition":1,"novel_step_willow_frame":5,"novel_oren_buried":true}]:
		old.story_state.flags = flags
		expect(Codec.migrate(old).world_sector == "cemetery", "unrelated cemetery saves preserve their destination")
	var witnesses: Array = ids.two_pass.beats
	expect(str(witnesses[0].line).contains("Feel the second one bite?") and witnesses[0].reply == "Ease the tension and take back the wire", "Tor presents and returns the two-pass wire")
	expect(str(witnesses[1].line).contains("off his fingers") and str(witnesses[1].result).contains("You take the handle"), "Anwen holds and returns the brush")
	expect(chapters.size()==38,"the full literary span is represented")
	for q: String in Novel.REQUIRED:
		var listed: Array=quests.quest_defs[q].objectives.map(func(o):return o.id)
		for id: String in Novel.REQUIRED[q]:
			expect(ids.has(id) and listed.count("novel_"+id)==1,"required scene belongs once to an existing quest: "+id)
	expect(quests.quest_defs.saga_var_q03.title=="Three Marks at the Garden Gate","Toma petitions for the workers")
	expect(quests.configure_campaign_revision(2),"existing expansion remains loadable")
	expect(quests.quest_defs.saga_var_q03.title=="The Prisoner's Garden","older garden account")
	expect(not str(quests.quest_defs.main_ash_at_the_mill.objectives).contains("novel_tor_wrist"),"existing expansion has original objectives")
	expect(quests.configure_campaign_revision(1),"classic edition remains loadable")
	expect(not quests.quest_defs.has("main_empty_tables"),"classic graph preserved")
	for zone: String in Atlas.all_ids():
		var local := Vector3(1.375,1.0,-3.25)
		var a := Fields._local_to_world([local.x,local.y,local.z],zone)
		expect(Atlas.world_to_local(zone,Vector3(a[0],a[1],a[2])).is_equal_approx(local),"save position round-trip "+zone)
	for zone: String in ["assembly","hearthward","lantern_reach"]:
		var legacy := [49.0,1.0,402.0] if zone=="assembly" else [1.0,1.0,2.0]
		var data := {"version":14,"zone":zone,"world_sector":zone,"world_position":legacy,"player_position":[1.0,1.0,2.0],"story_state":{"flags":{"campaign_revision":2}}}
		var decoded := Codec.migrate(data)
		expect(decoded.world_position==Fields._local_to_world(data.player_position,zone),"released save recovery "+zone)
		expect(not Novel.saved_edition(decoded),"migration creates no literary history")
		var distinct := legacy.duplicate()
		distinct[0]+=2.0
		data.world_position=distinct
		expect(Codec.migrate(data).world_position==distinct,"nonmatching coordinates retained "+zone)
	state.set_flag("novel_private_letter","sealed")
	var echo := Story.new()
	echo.load_state(state.save_state())
	expect(echo.get_flag("novel_private_letter")=="sealed","private custody survives save")
	expect(not echo.has_evidence("novel:archive_wire"),"save does not invent a later comparison")
	var first := Accounts.detail(echo,"vargan_wire",{})
	echo.record_evidence("novel:archive_wire",{"kind":"observed"})
	var late := Accounts.detail(echo,"vargan_wire",{})
	expect(first.sections[1].body != late.sections[1].body,"wire interpretation changes only with later proof")
	check_cart_accounts()
	check_working_places()
	check_witness_props()
	check_hart_invitation(ids.hart_invitation)
	for ending: String in ["witness","mercy","duty","ash","concord","open_road"]:
		var spring: Dictionary=ids.get("spring_"+ending,{})
		expect(not spring.is_empty() and spring.when.flags.final_covenant==ending and spring.when.flags.final_choice_completed==true,"spring gates on enacted "+ending)
	print("NOVEL MODEL checks=%d scenes=%d steps=%d choices=%d chapters=%d failures=%d"%[checks,ids.size(),steps,options,chapters.size(),failures.size()])
	state.free()
	echo.free()
	quests.free()
	quit(0 if failures.is_empty() else 1)

func check_gates(gates: Dictionary,defs: Dictionary) -> void:
	for quest: String in gates.get("complete",[])+gates.get("before",[])+([gates.quest] if gates.has("quest") else []):
		expect(defs.has(quest),"existing quest gate "+quest)
	for pair: Array in gates.get("objectives",[]):
		expect(defs.has(pair[0]) and defs[pair[0]].objectives.any(func(o):return o.id==pair[1]),"existing objective "+str(pair))

func check_hart_invitation(scene: Dictionary) -> void:
	var state := Story.new()
	state.set_flag("campaign_revision", Revision.EXPANDED)
	state.set_flag("novel_edition", 1)
	state.set_flag("community_keeper_consent", {"anwen":true, "nera":true, "vale":true})
	state.set_flag("community_route_ready", true)
	state.set_flag("community_refuge_ready", true)
	var quests := Quest.new()
	quests.load_quests("res://data/quests.json")
	quests.configure_campaign_revision(Revision.EXPANDED, true)
	quests.completed["main_ash_at_the_mill"] = true
	for id: String in Revision.NEW_CHAPTERS:
		quests.completed[id] = true
	var dialogue := Dialogue.new()
	dialogue.setup(state, quests)
	dialogue.load_dialogue("res://data/campaign_dialogue.json")
	var content := dialogue.get_dialogue("white_hart")
	var covenants: Array = content.actions.duplicate(true)
	expect(covenants.map(func(action): return action.ending) == ["expose","free","bind","kill","share","depart"], "all six earned covenant choices are offered")
	var layer := Scenes.new()
	var actor := preload("res://scripts/interactable.gd").new()
	actor.setup("white_hart", "dialogue", "")
	layer.invitations(actor, content)
	expect(content.actions == covenants, "unavailable road leaves all Hart choices in order")
	layer.turns[scene.id] = {"beat":scene.beats[0], "index":0}
	actor.setup("mira", "dialogue", "")
	layer.invitations(actor, content)
	expect(content.actions == covenants, "the road is offered only by the living Hart")
	actor.setup("white_hart", "dialogue", "")
	var before := state.save_state()
	layer.invitations(actor, content)
	expect(content.actions[0] == {"type":"novel_visit", "label":scene.beats[0].prompt, "id":scene.id, "index":0, "source":actor.get_instance_id()}, "the optional road precedes a covenant commitment")
	expect(content.actions.slice(1) == covenants and state.save_state() == before, "opening the invitation list preserves every commitment and story receipt")
	layer.turns.clear()
	content = dialogue.get_dialogue("white_hart")
	layer.invitations(actor, content)
	expect(content.actions == covenants, "a consumed invitation leaves the six covenant choices intact")
	actor.free()
	layer.free()
	dialogue.free()
	quests.free()
	state.free()

func check_working_places() -> void:
	var state := Story.new()
	var district := Node3D.new()
	root.add_child(district)
	state.flags = {"novel_step_two_doors": 2}
	Places.project(district, "greyfen", state)
	var first := district.get_node_or_null("WorkAftermath/bram_door") as Node3D
	var second := district.get_node_or_null("WorkAftermath/second_door") as Node3D
	expect(is_instance_valid(first) and first.visible and is_instance_valid(second) and second.visible, "both laid doors show before the burial flag exists")
	expect(not district.has_node("WorkAftermath/family_graves") and not district.has_node("WorkAftermath/bell_home"), "an unfinished burial and unreturned bell leave no props")
	for custody: Variant in [null, false, 1, [], {}, "declined"]:
		state.flags = {"novel_bell_custody": custody, "novel_step_two_doors": 2, "novel_oren_buried": true}
		Places.project(district, "greyfen", state)
		var flowers := district.get_node_or_null("WorkAftermath/family_graves") as Node3D
		expect(is_instance_valid(flowers) and flowers.visible and flowers.position.is_equal_approx(Vector3(13.25,0,8.65)) and flowers.get_child_count() == 3,
			"restored burial places three flowers in Greyfen despite unrelated bell data")
		expect(not district.has_node("WorkAftermath/bell_home"), "an unmatched bell receipt never places a bell")
	expect(is_instance_valid(first) and not first.visible and is_instance_valid(second) and not second.visible, "the burial retires both earlier doors")
	state.flags = {"novel_bell_custody": "returned"}
	Places.project(district, "greyfen", state)
	expect(district.has_node("WorkAftermath/bell_home"), "returned custody restores Elna's bell")
	var assembly := Node3D.new()
	root.add_child(assembly)
	for edition: Variant in [false, "1", 2, 1.5, null]:
		state.flags = {"novel_step_grain_lane": 1, "novel_edition": edition}
		Places.project(assembly, "assembly", state)
		expect(not assembly.has_node("WorkAftermath/grain_by_scales"), "a different or malformed edition does not place the grain")
	state.flags = JSON.parse_string('{"novel_step_grain_lane":1,"novel_edition":1}')
	Places.project(assembly, "assembly", state)
	expect(state.flags.novel_edition is float and assembly.has_node("WorkAftermath/grain_by_scales"), "JSON numeric edition one restores the grain")
	assembly.free()
	district.free()
	state.free()

func check_cart_accounts() -> void:
	var state := Story.new()
	var quests := Quest.new()
	quests.load_quests("res://data/quests.json")
	state.set_flag("novel_edition", 1)
	state.set_flag("campaign_revision", Revision.EXPANDED)
	quests.configure_campaign_revision(Revision.EXPANDED, true)
	quests.start_quest("main_road_of_crows")
	var dialogue := Dialogue.new()
	dialogue.setup(state, quests)
	dialogue.load_dialogue("res://data/campaign_dialogue.json")
	for id: String in Accounts.CART_CLUES:
		expect(Journal.evidence_detail(id, quests, state).is_empty(), "unseen cart clue absent: " + id)
	for id: String in ["sella", "bram", "drag_marks"]:
		quests.complete_evidence("main_road_of_crows", id)
		var record := Journal.evidence_detail(id, quests, state)
		expect(record.get("cart_clue") == Accounts.CART_CLUES[id], "discovered physical detail: " + id)
	state.record_evidence("person:anwen", {"kind": "speaker"})
	var people := Journal.Model._people_entries(Journal.campaign_for(state), quests, state)
	expect(people.any(func(person): return person.id == "person:anwen" and str(person.body).contains("A fine grey thread crossed the red cord")), "Anwen’s journal entry describes the field mark")
	expect(people.any(func(person): return person.id == "person:sella" and str(person.body).contains("A second knot crossed the first.")), "Sella’s journal entry retains the two knots")
	var report: Dictionary = dialogue.get_dialogue("report_decision")
	for page: Dictionary in report.pages:
		Accounts.revise_page(state, page)
	Accounts.finish_report(state, report)
	var transcript: String = JSON.stringify(report.pages)
	expect(transcript.contains(Accounts.REPORT_DETAILS.sella), "Anwen answers the knots Kael brought")
	expect(not transcript.contains(Accounts.REPORT_DETAILS.oren) and not transcript.contains("Vargan wire"), "partial report omits the absent crow and wire")
	expect(not Journal.evidence_detail("sella", quests, state).blocks.any(func(b): return b.kind == "testimony"), "Anwen’s wrapping remains unknown")
	state.set_flag("novel_anwen_admitted", true)
	expect(Journal.evidence_detail("sella", quests, state).blocks.any(func(b): return b.kind == "testimony"), "the later admission is attributed to Anwen")
	quests.complete_evidence("main_road_of_crows", "vargan_wire")
	var wire := Journal.evidence_detail("vargan_wire", quests, state)
	expect(wire.get("cart_clue") == "claw_marks" and wire.title == "Two flat turns", "wire label names only the observed shape")
	state.record_evidence("novel:two_pass", {"kind": "testimony"})
	wire = Journal.evidence_detail("vargan_wire", quests, state)
	expect(wire.blocks.any(func(b): return b.kind == "testimony") and not wire.blocks.any(func(b): return b.id == "stock"), "the smith knows the method before the archive")
	state.record_evidence("novel:archive_wire")
	wire = Journal.evidence_detail("vargan_wire", quests, state)
	expect(wire.blocks.any(func(b): return b.id == "stock"), "the archive comparison is earned separately")
	quests.complete_objective("main_road_of_crows", "speak_anwen")
	quests.complete_objective("main_road_of_crows", "fight_ghoulkin")
	expect(quests.complete_choice("main_road_of_crows", "return_village"), "partial report filed")
	state.set_flag("evidence_report", "private")
	state.record_evidence("oren_token", {"zone": "greyfen", "kind": "fact"})
	expect(Journal.evidence_detail("oren", quests, state).is_empty(), "another zone cannot supply cart provenance")
	state.evidence.erase("oren_token")
	state.record_evidence("oren_token", {"zone": "wychwood", "kind": "fact"})
	var late_pickup := Journal.evidence_detail("oren", quests, state)
	expect(late_pickup.get("cart_clue") == "oren_token", "a later Wychwood pickup can be revisited")
	expect(not quests.is_objective_done("main_road_of_crows", "oren") and quests.is_completed("main_road_of_crows") and state.get_flag("evidence_report") == "private", "late pickup leaves the filed account intact")
	state.set_flag("novel_edition", 0)
	expect(Journal.evidence_detail("oren", quests, state).is_empty(), "legacy editions keep their original discovery rules")
	expect(not Journal.evidence_detail("vargan_wire", quests, state).has("cart_clue"), "earlier editions keep the original detail view")
	dialogue.free()
	quests.free()
	state.free()


class WitnessDriver extends Node:
	var skeleton: Skeleton3D
	func is_valid() -> bool:
		return true

class WitnessHud extends Node:
	signal dialogue_closed

func check_witness_props() -> void:
	var hud := WitnessHud.new()
	root.add_child(hud)
	for index in 2:
		var actor := Node3D.new()
		var driver := WitnessDriver.new()
		driver.name = "CharacterAnimationDriver"
		actor.add_child(driver)
		driver.skeleton = Skeleton3D.new()
		actor.add_child(driver.skeleton)
		var rig := driver.skeleton
		rig.add_bone("hand_r")
		rig.add_bone("middle_01_r")
		rig.set_bone_parent(1, 0)
		rig.set_bone_rest(1, Transform3D(Basis.IDENTITY, Vector3(0, 0.062, 0)))
		rig.reset_bone_poses()
		root.add_child(actor)
		var page: Dictionary = {}
		preload("res://scripts/views/novel/cart_witness_prop.gd").prepare(page, actor, index, hud)
		var socket := rig.get_node_or_null("CartWitnessKeepsake") as BoneAttachment3D
		expect(socket != null and socket.bone_name == &"hand_r", "earned object belongs to the speaker’s right hand")
		if socket != null:
			var props := socket.find_children("*", "MeshInstance3D", true, false)
			expect(props.size() == (1 if index == 0 else 3), "wire or bound brush is visible during the performance")
			expect(page.get("speaker_actor_id") == actor.get_instance_id(), "conversation camera uses the present speaker")
			hud.dialogue_closed.emit()
			expect(socket.is_queued_for_deletion(), "closing or leaving the performance releases the keepsake")
		actor.free()
	hud.free()
