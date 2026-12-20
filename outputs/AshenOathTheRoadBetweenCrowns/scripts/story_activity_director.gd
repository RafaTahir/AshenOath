extends Node

## Short, saved work in the places the story changes. Progress is in StoryState;
## a cached sector can be discarded without losing a carried sack or a promise.
const NameBoard = preload("res://scripts/models/woodland_name_board.gd")
const BoardScene = preload("res://scripts/views/deep_wood_name_board.gd")
const MillYard = preload("res://scripts/views/mill_yard_arrival.gd")
const MillRoute = preload("res://scripts/models/mill_escape_route.gd")
const KitchenReturn = preload("res://scripts/views/greyfen_kitchen_return.gd")
const GreyfenRelief = preload("res://scripts/models/greyfen_relief.gd")
const HouseholdBaskets = preload("res://scripts/views/greyfen_household_baskets.gd")
const Interactable = preload("res://scripts/interactable.gd")
const SennCheckpoint = preload("res://scripts/models/senn_checkpoint.gd")
const LAYER := "StoryActivities"
const WAYPOINTS := {
	"greyfen": ["Greyfen common kitchen", Vector3(-1, 1, 7.6)],
	"deep_wood": ["Deep Wood waystone", Vector3(0, 1, 11)],
	"old_mill": ["The mill south yard", Vector3(0, 1, 10)],
	"bandit_road": ["The old checkpoint", Vector3(0, 1, 11)],
	"vargan_approach": ["Vargan's outer road", Vector3(0, 1, 11)]
}
const REST_PLACES := {
	"greyfen": {"id": "shrine_prayer", "name": "The shrine bench", "position": Vector3(8, 0, -6.2)},
	"wychwood": {"id": "rest_wychwood", "name": "The southern deadfall", "position": Vector3(-4.9, 0, 11)},
	"old_mill": {"id":"rest_mill", "name":"The workers' dry bench", "position":Vector3(-5.6,0,11)},
	"vargan_approach": {"id":"rest_castle", "name":"The waiting bench", "position":Vector3(-4.4,0,9.5)},
	"ruins": {"id":"rest_ruins", "name":"The stoneworker's resting stone", "position":Vector3(-2.4,0,5.6)},
	"bandit_road": {"id": "rest_long_road", "name": "The old supply cart", "position": Vector3(-8, 0, 5.6)},
	"lantern_reach": {"id":"rest_lantern", "name":"The landing shelter bench", "position":Vector3(-9,0,4)},
	"hearthward": {"id":"rest_hearthward", "name":"The refuge shelter bench", "position":Vector3(-9,0,4)}
}
const REST_SECONDS := 4.0
const REST_MINUTES := 30.0
const RestTime = preload("res://scripts/models/rest_time_choice.gd")
const FlourLodging = preload("res://scripts/models/flour_store_lodging.gd")
var _flour_room: Script:
	get:
		if _flour_room == null:
			_flour_room = load("res://scripts/views/novel/flour_store_room.gd")
		return _flour_room
const APPROACH_SIGNS := {
	"bell_eater":{"zone":"cemetery", "position":Vector3(-5,0,7), "prompt":"Inspect the clapper scar beside the disturbed graves", "title":"A bell dragged across the graves", "observation":"The clapper has struck the stone three times along one arc. Burial thread runs from the disturbed earth toward the chapel. This is a physical trace, not Harl speaking from his grave.", "advice":"Watch the clapper lift. The existing mourning stones interrupt the wave; the return swing leaves time to act."},
	"bog_wretch":{"zone":"wychwood", "position":Vector3(7.7,0,-2.2), "prompt":"Inspect the tracks at the water's edge", "title":"A territory along the water", "observation":"Deep prints turn along the wet edge rather than following the dry work trail. Displaced silt has caught on the screen. These marks describe a creature's movement, not proof that the whole forest is hostile.", "advice":"Keep firm ground at your back and watch the first committed approach. Moon Oil is optional preparation; the existing memory-core resolutions are unchanged."},
	"rootbound_colossus":{"zone":"deep_wood", "position":Vector3(-5,0,7), "prompt":"Inspect the root scar at the guardian's boundary", "title":"Roots bending toward a guarded place", "observation":"The thick roots bend inward around a sheltered board. Outside their marked reach the ordinary path continues. The scar shows a boundary, not a reason to attack everything in the wood.", "advice":"Enter deliberately. Follow the root channels away from the protected record; a committed strike and Oathfire reveal different existing openings."},
	"ashwing":{"zone":"old_mill", "position":Vector3(5.3,0,8), "prompt":"Inspect ash caught on the mill yard's windward post", "title":"Ash crossing the grain wind", "observation":"Ash coats the windward face above clean sacks. A broad wing scrape ends near the hauling rope. The crew's escape channel lies below that plume; it is not the same job as deciding the mill's future.", "advice":"Check the sluice and the workers' exit. Watch the shoulder before the breath; move across the plume, not straight back along it."},
	"halvern_boss":{"zone":"undercroft", "position":Vector3(-4,0,8), "prompt":"Inspect the repeated blade marks before the empty gate", "title":"A guard repeated at an empty gate", "observation":"The same blade arc has cut the stone repeatedly. It stops short of the gate, as if holding one command in place. A repeated movement cannot establish everything a dead soldier knew.", "advice":"Keep the copied order available. His raised guard offers the existing hearing through a clean parry or presentation of the command; ordinary combat remains possible."},
	"white_hart_avatar":{"zone":"hart_glade", "position":Vector3(-7,0,8), "prompt":"Inspect the hoofprints entering the glade", "title":"Measured steps into the glade", "observation":"Hoofprints enter slowly and turn where the sightline opens. The marks establish an approach, not consent to a covenant. Only a direct encounter can supply the Hart's account.", "advice":"Approach the actual witness without raising a weapon. Hear the costs of the existing four resolutions; no preparation item or optional quest is an ending key."}
}
const FRIEND_TASKS := {
	"mira_garden": {"actor": "mira", "person": "mira", "position": Vector3(-7.7, 0, -2.8), "prompt": "Sort the drying stems beside Mira's herb beds", "invitation": "Could you use a hand with the herbs?", "result": "The sound stems are separated from the damp ones. Mira's patients will not inherit a spoiled bundle.", "acknowledgement": "The stems you sorted dried cleanly. Two households needed them that evening."},
	"rook_stool": {"actor": "rook", "person": "rook", "position": Vector3(-6.8, 0, 11.5), "prompt": "Brace the loose stool at the common table", "invitation": "That stool has a short leg.", "result": "The stool sits square. Rook can lose a wager without losing his seat.", "acknowledgement": "The stool hasn't moved an inch. My luck, unfortunately, remains as it was."},
	"tor_hinge": {"actor": "blacksmith_tor", "person": "tor", "position": Vector3(10.4, 0, -2.2), "prompt": "Hold the hinge against Tor's bench", "invitation": "Need a hand with that hinge?", "result": "The hinge turns freely. Tor sets it aside for a household door.", "acknowledgement": "That hinge is working in Elna's door. No one notices a good hinge. That's the point."},
	"anwen_shrine": {"actor": "sister_anwen", "person": "anwen", "position": Vector3(7, 0, -6.1), "prompt": "Fold the loose shrine cloths", "invitation": "Let me help put the shrine in order.", "result": "The cloths are folded. The names remain exactly where they were.", "acknowledgement": "You put the cloths in order without moving a single name. Thank you."}
}
var host
var zone := ""
var worker_group: Node3D
var escort_target := MillRoute.YARD
var worker_station: Area3D
var escort_tick := 0.0
var worker_drivers: Array[Node] = []
var worker_bodies: Array[Node3D] = []
var escort_speed := 0.0
var escort_waiting_for_player := false
var rest_area: WeakRef
var rest_elapsed := 0.0
var rest_start := Vector3.ZERO
var rest_started := false
var rest_minutes := REST_MINUTES
var _rest_clock: Node
var friend_work := ""
var friend_work_elapsed := 0.0
var friend_work_start := Vector3.ZERO
var friend_gesture_started := false
var community: RefCounted

static func personal_scenes(game, actor_id: String) -> Array[Dictionary]:
	var scenes: Array[Dictionary] = []
	var state = game.story_state
	var partner: String = state.commitment_partner()
	if preload("res://scripts/greyfen_gathering.gd").active(game) and preload("res://scripts/greyfen_gathering.gd").VOICES.has(actor_id):
		scenes.append({"id":"lr_gather_" + actor_id, "label":"Share a quiet moment at the gathering."})
	if str(game.current_zone_id) == "greyfen" and partner != "":
		if actor_id == "rook" and str(state.get_flag("lr_friend_rook_stool", "")) == "completed" and str(state.get_flag("lr_confidence_rook", "")) != partner:
			scenes.append({"id":"lr_rook_confidence", "label":"Tell Rook about your commitment, privately."})
		if actor_id == "sister_anwen" and str(state.get_flag("lr_friend_anwen_shrine", "")).begins_with("completed") and str(state.get_flag("lr_confidence_anwen", "")) != partner:
			scenes.append({"id":"lr_anwen_confidence", "label":"Tell Anwen about your commitment, privately."})
	if actor_id == "notice_board" and str(game.current_zone_id) == "greyfen" and (bool(state.get_flag("chapel_names_read", false)) or str(state.get_flag("names_policy", "")) != "") and state.get_flag("lr_vale_letter_reply", null) == null:
		scenes.append({"id":"lr_vale_letter", "label":"Read the record keeper's letter."})
	if actor_id == "vargan_record_keeper" and str(game.current_zone_id) == "record_hall":
		if state.get_flag("lr_vale_archive", null) == null:
			scenes.append({"id":"lr_vale_archive", "label":"Who is this folded page for?"})
		elif state.get_flag("lr_vale_personal", null) == null:
			scenes.append({"id":"lr_vale_personal", "label":"What do you want beyond keeping the record?"})
		if str(state.get_flag("lr_vale_personal", "")) == "interest" and bool(state.get_flag("vargan_ledger_choice_made", false)):
			if state.get_flag("lr_vale_terms", null) == null:
				scenes.append({"id":"lr_vale_vulnerable", "label":"The ledger is settled. What happens to you now?"})
			elif str(state.get_flag("lr_vale_terms", "")) == "questioned":
				scenes.append({"id":"lr_vale_boundary", "label":"I want to answer what you said about leaving."})
			elif str(state.get_flag("lr_vale_terms", "")) in ["respected", "reconsidered"] and state.get_flag("lr_vale_commitment_answer", null) == null:
				scenes.append({"id":"lr_vale_existing_promise" if partner != "" and partner != "vale" else "lr_vale_commitment", "label":"There is one promise I do want to make."})
		if state.commitment_partner() == "vale":
			scenes.append({"id":"lr_vale_end", "label":"We need to talk about our commitment."})
		if bool(state.get_flag("renewal_stopped", false)) and str(state.get_flag("lr_vale_personal", "")) in ["interest", "friendship", "ended"] and state.get_flag("lr_vale_future", null) == null:
			scenes.append({"id":"lr_vale_future", "label":"Have you thought about that open window?"})
	if actor_id == "mira" and str(game.current_zone_id) == "greyfen":
		if state.get_flag("relief_deliveries_completed", false) == true:
			scenes.append(KitchenReturn.offer())
		if str(state.get_flag("evidence_report", "")) != "" and state.get_flag("lr_mira_supplies", null) == null:
			scenes.append({"id":"lr_mira_supplies", "label":"How are your patients managing?"})
		if bool(state.get_flag("mira_truth_known", false)) and state.get_flag("lr_mira_supplies", null) != null and state.get_flag("lr_mira_personal", null) == null:
			scenes.append({"id":"lr_mira_personal", "label":"Can we talk about something besides the road?"})
		if str(state.get_flag("lr_mira_personal", "")) == "interest":
			if state.get_flag("lr_mira_truth_talk", null) == null:
				scenes.append({"id":"lr_mira_truth_talk", "label":"What would an honest life together mean?"})
			elif str(state.get_flag("lr_mira_truth_talk", "")) == "disagreed" and state.get_flag("lr_mira_reconciled", null) == null:
				if str(state.get_flag("mira_truth", "")) in ["confessed", "destroyed"] or (bool(state.get_flag("mill_workers_rescued", false)) and bool(state.get_flag("mill_records_saved", false))):
					scenes.append({"id":"lr_mira_reconcile", "label":"About the truth, and what happened afterward."})
				else:
					scenes.append({"id":"lr_mira_boundary", "label":"About what you asked of me."})
			elif str(state.get_flag("lr_mira_truth_talk", "")) == "agreed" or str(state.get_flag("lr_mira_reconciled", "")) == "acknowledged":
				if state.get_flag("lr_mira_commitment_answer", null) == null:
					scenes.append({"id":"lr_mira_existing_promise" if partner != "" and partner != "mira" else "lr_mira_commitment", "label":"I want to answer you plainly."})
		if state.commitment_partner() == "mira" and state.get_flag("lr_mira_quiet", null) == null:
			scenes.append({"id":"lr_mira_quiet", "label":"Could we have those ten quiet minutes?"})
		if state.commitment_partner() == "mira":
			scenes.append({"id":"lr_mira_end", "label":"We need to talk about our commitment."})
	return scenes

static func add_personal_invitation(game, area: Node3D, content: Dictionary) -> void:
	if area.get("interaction_id") == "sister_anwen":
		preload("res://scripts/views/novel/anwen_counts_the_silver.gd").invite(game, area, content)
	var novel: Node = preload("res://scripts/views/novel/novel_scenes.gd").current(game)
	if novel != null: novel.invitations(area,content)
	elif area.get("interaction_id") == "sister_anwen":
		var patient = preload("res://scripts/views/novel/anwens_first_patient.gd")
		if patient.can_remember(game, area):
			content.actions.append({"type":patient.ACTION, "label":patient.LABEL, "record_in_history":false, "source":area.get_instance_id()})
	if str(game.current_zone_id) == "greyfen" and str(area.get("interaction_id")) == "mira":
		content["actions"].append({"type":"greyfen_detail_action", "operation":"preparation", "label":"What should I understand before preparing?"})
	var recovery_key := "evidence_report" if str(area.get("interaction_id")) == "notice_board" else ("iron_fate" if str(area.get("interaction_id")) == "blacksmith_tor" else "")
	var was_resolved: bool = game.quests.is_completed("side_iron_remembers") if recovery_key == "iron_fate" else game.quests.is_completed("main_road_of_crows") or game.quests.is_objective_done("main_road_of_crows", "return_village")
	if recovery_key != "" and was_resolved and bool(game.story_state.get_flag(recovery_key + "_confirmation_needed", false)):
		content["pages"].append({"speaker":"Surviving account", "text":"The old object record obscured this decision. Confirm what you actually chose; this grants no supplies, standing or reward. You may leave it unknown."})
		for value: String in game.story_state.GREYFEN_DECISIONS[recovery_key]:
			var words := {"private":"I reported privately.", "public":"I reported publicly.", "retained":"I kept the report to myself.", "memorial":"The iron went to the memorial.", "tools":"The iron became tools.", "surrendered":"I surrendered the iron."}
			content["actions"].append({"type":"greyfen_restore_choice", "label":words[value], "key":recovery_key, "value":value})
	for entry: Dictionary in personal_scenes(game, str(area.get("interaction_id"))):
		content["actions"].append({"type":"living_road_scene", "label":entry.label, "scene_id":entry.id, "actor_instance":area.get_instance_id()})

static func personal_scene(game, action: Dictionary) -> void:
	game._resume_game()
	var actor := instance_from_id(int(action.get("actor_instance", 0))) as Node3D
	if not is_instance_valid(actor) or not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(actor) or not actor.is_visible_in_tree() or actor.global_position.distance_to(game.player.global_position) > 4.0 or _danger_near(game):
		return
	for entry: Dictionary in personal_scenes(game, str(actor.get("interaction_id"))):
		if str(entry.id) != str(action.get("scene_id", "")):
			continue
		if str(entry.id) == "lr_vale_letter" and not bool(game.story_state.get_flag("lr_vale_letter_read", false)):
			game.story_state.set_flag("lr_vale_letter_read", true)
			game.story_save_pending = true
			game.call_deferred("_persist_story_action")
		var content: Dictionary = preload("res://scripts/greyfen_gathering.gd").conversation(game, str(entry.id).trim_prefix("lr_gather_")) if str(entry.id).begins_with("lr_gather_") else game.dialogue.get_dialogue(str(entry.id))
		if str(entry.id) == KitchenReturn.FINISH:
			KitchenReturn.speak_later(game, actor, content)
			return
		if str(entry.id) in ["lr_rook_confidence", "lr_anwen_confidence"]:
			var person := "rook" if str(entry.id) == "lr_rook_confidence" else "anwen"
			var partner: String = game.story_state.commitment_partner()
			content["pages"].insert(0, {"speaker":"Kael", "speaker_id":"player", "text":partner.capitalize() + " and I have made a commitment. I wanted to tell a friend, not the village."})
			game.story_state.begin_change()
			game.story_state.set_flag("lr_confidence_" + person, partner)
			game.story_state.record_relationship_event({"id":"lr." + person + ".confidence." + partner, "actor":person, "kind":"friendship", "text":"Kael chose to tell " + person.capitalize() + " about his commitment to " + partner.capitalize() + ", privately.", "acknowledgement":"What you told me stays between us. You can have company without being made into a story."})
			game.story_state.end_change()
			game.story_save_pending = true
			game.call_deferred("_persist_story_action")
		game._stage_dialogue_moment(actor)
		if str(entry.id) != "lr_vale_letter":
			preload("res://scripts/story_performance.gd").begin(actor, game.player, content, game.story_state)
		game.get_tree().paused = true
		game.audio.set_game_paused(true)
		game.hud.show_dialogue(content)
		return

static func add_friend_invitation(game, area: Node3D, content: Dictionary) -> void:
	if str(game.current_zone_id) != "greyfen":
		return
	for id: String in FRIEND_TASKS:
		var task: Dictionary = FRIEND_TASKS[id]
		if str(area.get("interaction_id")) != str(task.actor):
			continue
		if id == "anwen_shrine" and str(game.story_state.get_flag("evidence_report", "")) == "":
			continue
		var state := str(game.story_state.get_flag("lr_friend_" + id, ""))
		if state in ["", "accepted", "worked"]:
			var label := str(task.invitation) if state == "" else ("About the work we finished." if state == "worked" else "Where did you need a hand?")
			content["actions"].append({"type": "friend_scene", "label": label, "friend_task": id, "actor_instance": area.get_instance_id()})

static func friend_scene(game, action: Dictionary) -> void:
	game._resume_game()
	var director: Node = game.zone_root.get_node_or_null(LAYER) if is_instance_valid(game.zone_root) else null
	var actor := instance_from_id(int(action.get("actor_instance", 0))) as Node3D
	if director != null:
		director._open_friend_scene(str(action.get("friend_task", "")), actor)

static func rest_action(game, action: Dictionary) -> void:
	var director: Node = game.zone_root.get_node_or_null(LAYER) if is_instance_valid(game.zone_root) else null
	game._resume_game()
	if director != null:
		director._choose_rest(action)

static func install(game, root: Node3D, zone_id: String, phase: int = -1) -> void:
	if root == null or root != game.zone_root:
		return
	var director = root.get_node_or_null(LAYER)
	if director == null:
		director = load("res://scripts/story_activity_director.gd").new()
		director.name = LAYER
		director.host = game
		director.zone = zone_id
		root.add_child(director)
		director._build(root)
	if phase <= 0 and community_zone(zone_id) and director.community == null and preload("res://scripts/campaign_revision.gd").from_state(game.story_state) == 2:
		# The destination pack has mounted before its published activity owner.
		director.community = load("res://scripts/community_activity.gd").new()
		director.community.configure(director)
	if phase <= 0: director.refresh()
	if phase in [-1, 1]: preload("res://scripts/saga_activities.gd").install(game, director, zone_id)
	if phase in [-1, 2]: load("res://scripts/everyday_life.gd").install(game, director)
	if phase in [-1, 3] and zone_id == "greyfen":
		preload("res://scripts/opening_care_scene.gd").install(game, root)
		preload("res://scripts/greyfen_archery_range.gd").install(game)
		preload("res://scripts/bracken_field_trial.gd").install(game)
		preload("res://scripts/greyfen_gathering.gd").install(game)
		preload("res://scripts/greyfen_village_details.gd").install(game)

static func community_zone(zone_id: String) -> bool:
	return zone_id in ["lantern_reach", "hearthward"]

static func handle_community(game, area) -> bool:
	if area == null or not (area.has_meta("community_action") or area.has_meta("community_actor_id")): return false
	var owner: Node = game.zone_root.get_node_or_null(LAYER) if is_instance_valid(game.zone_root) else null
	if owner != null and owner.community != null: owner.community.activate(area)
	return true

static func choose_community(game, action: Dictionary) -> void:
	var owner: Node = game.zone_root.get_node_or_null(LAYER) if is_instance_valid(game.zone_root) else null
	if owner != null and owner.community != null: owner.community.choose(action)
	else: game._resume_game()

static func handle(game, area) -> void:
	if str(area.interaction_id) == "harls_boot_laces" and area.has_method("look"):
		area.look(game)
		return
	if str(area.interaction_id) == "brams_cart_mare" and area.has_method("visit"):
		area.visit(game)
		return
	if str(area.interaction_id) == "wychwood_axle_ring":
		preload("res://scripts/views/monster_road_signs_view.gd").open_road_sign(game, area)
		return
	if area.is_in_group("novel_scene"):
		preload("res://scripts/views/novel/novel_scenes.gd").use_station(game,area)
		return
	if handle_community(game, area): return
	if area.has_meta("everyday_action"):
		var everyday: Node = game.zone_root.get_node_or_null("StoryActivities/EverydayLife")
		if everyday != null: everyday.activate(area)
		return
	if area.has_meta("design_ecology"):
		var sighting: Dictionary = area.get_meta("design_ecology")
		var observed: bool = game.story_state.evidence.has(str(area.interaction_id))
		game.audio.set_game_paused(true)
		game.get_tree().paused = true
		game.hud.show_dialogue({"name":sighting.title, "pages":[{"speaker":"Kael's field notes", "speaker_id":"narrator", "text":str(sighting.observation) + "\n\n" + str(sighting.connection) if observed else "Keep a little distance and watch it work. There is no account to write yet."}], "actions":preload("res://scripts/views/gallows_weaver_working_strand.gd").field_note_actions(area, observed)})
		return
	if str(area.interaction_id).begins_with("greyfen_detail:"):
		var details: Node = preload("res://scripts/greyfen_village_details.gd").current(game)
		if details != null: details.activate(str(area.interaction_id))
		return
	if str(area.interaction_id).begins_with("opening_"):
		var opening: Node = game.zone_root.get_node_or_null("OpeningCareScene")
		if opening != null:
			opening.activate(str(area.interaction_id))
		return
	if area.has_meta("story_encounter_owner"):
		var actor = instance_from_id(int(area.get_meta("story_encounter_owner")))
		if actor != null and is_instance_valid(actor):
			var encounter = actor.get_node_or_null("StoryEncounterPreparation")
			if encounter != null:
				encounter.interact(str(area.interaction_id))
		return
	var director = game.zone_root.get_node_or_null(LAYER)
	if director != null:
		director.activate(str(area.interaction_id))

static func travel(game, action: Dictionary) -> void:
	var destination := str(action.get("destination", ""))
	if not WAYPOINTS.has(destination) or not bool(game.story_state.get_flag("waypost_" + destination, false)):
		game.hud.toast("Walk this road once before using its waypost.")
		return
	var unavailable_reason: String = _travel_unavailable_reason(game)
	if unavailable_reason != "":
		game.hud.toast(unavailable_reason)
		return
	game.get_tree().paused = false
	game.audio.set_game_paused(false)
	game.hud.hide_menus()
	game.active_interactable = null
	game._load_zone_after_runtime_pack(destination, WAYPOINTS[destination][1])
	game.story_save_pending = true

static func get_started_work(state, zone_id: String, quests = null) -> Array[Dictionary]:
	var work := _regional_work(state, zone_id, quests)
	for visit: Dictionary in preload("res://scripts/views/novel/novel_scenes.gd").optional_visits(state, quests, zone_id):
		if visit.zone == zone_id: work.append(visit)
	return work

static func _regional_work(state, zone_id: String, quests) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state == null:
		return result
	if zone_id == "greyfen":
		var hub := preload("res://scripts/models/greyfen_cart_repair.gd").journal_entry(state, quests)
		if hub.get("status") == "underway": result.append(hub)
		for id: String in FRIEND_TASKS:
			if str(state.get_flag("lr_friend_" + id, "")) == "accepted":
				result.append({"id":"lr_" + id, "title":str(FRIEND_TASKS[id].prompt), "action":str(FRIEND_TASKS[id].prompt), "target_ids":["lr_work_" + id], "destination_zone":"greyfen"})
		if bool(state.get_flag("opening_cup_carried", false)) and not bool(state.get_flag("opening_cup_delivered", false)) and not bool(state.get_flag("opening_cup_returned", false)):
			var care := preload("res://scripts/models/opening_care_guidance.gd").describe(state, quests)
			result.append({"id":"opening_water", "title":"The cup from Anwen’s step", "action":str(care.get("next_step", "Set the cup on the linen-covered tray at Greyfen’s shrine.")), "target_ids":["opening_cup_deliver"], "destination_zone":"greyfen"})
		if bool(state.get_flag("cart_sack_carried", false)) and not bool(state.get_flag("cart_helped", false)):
			result.append({"id":"cart_flour", "title":"Carry the flour to the common kitchen", "action":"Set Rook's flour on the kitchen table beside the well", "target_ids":["cart_kitchen_delivery"], "destination_zone":"greyfen"})
		var relief := GreyfenRelief.describe(state)
		if relief.carried > 0:
			result.push_front({"id":"household_shares", "title":relief.title, "action":relief.next_action, "target_ids":relief.target_ids, "destination_zone":"greyfen"})
		elif relief.report_pending:
			result.append({"id":"household_shares", "title":"Optional · return the empty baskets", "action":relief.next_action, "target_ids":[GreyfenRelief.LEDGER], "destination_zone":"greyfen"})
		if bool(state.get_flag("road_tools_taken", false)) and not bool(state.get_flag("road_repaired", false)):
			result.append({"id":"road_drain", "title":"Clear the drain with Tor's spade", "action":"Clear the blocked drain beside the loose road boards", "target_ids":["road_drain_work"], "destination_zone":"greyfen"})
	elif zone_id == "old_mill" and not bool(state.get_flag("mill_workers_rescued", false)):
		if bool(state.get_flag("mill_escort_started", false)):
			result.append(MillRoute.work(state))
		elif bool(state.get_flag("mill_escape_route_open", false)):
			result.append({"id":"mill_workers", "title":"Call the workers to the open channel", "action":"Return to the waiting workers and lead them to clean air", "target_ids":["mill_workers"], "destination_zone":"old_mill"})
	elif zone_id == "lantern_reach":
		var meal := preload("res://scripts/models/lantern_first_meal.gd").journal_entry(state, quests)
		if not meal.is_empty() and meal.status != "completed" and not meal.target_ids.is_empty():
			result.append(meal)
		var freight := preload("res://scripts/models/lantern_first_load.gd").journal_entry(state, quests)
		if not freight.is_empty() and freight.status != "completed" and not freight.target_ids.is_empty():
			result.append(freight)
	elif zone_id == "hearthward":
		var welcome := preload("res://scripts/models/hearthward_refuge.gd").journal_entry(state, quests)
		if not welcome.is_empty() and welcome.status != "completed" and not welcome.target_ids.is_empty():
			result.append(welcome)
		var watch := preload("res://scripts/models/hearthward_first_watch.gd").journal_entry(state, quests)
		if not watch.is_empty() and watch.status != "completed" and not watch.target_ids.is_empty():
			result.append(watch)
	elif zone_id == "deep_wood" and NameBoard.condition(state) == "broken":
		result.append(NameBoard.waiting_work())
	return result

static func get_waypost_model(game) -> Dictionary:
	var routes: Array[Dictionary] = []
	if game == null or game.story_state == null:
		return {"current_zone":"", "routes":routes, "available":false, "reason":"The road is still settling."}
	var current_zone: String = str(game.current_zone_id)
	var reason: String = _travel_unavailable_reason(game)
	var has_return := false
	var visits := preload("res://scripts/views/novel/novel_scenes.gd").optional_visits(game.story_state, game.quests, current_zone)
	for raw_destination in WAYPOINTS:
		var destination: String = str(raw_destination)
		if not bool(game.story_state.get_flag("waypost_" + destination, false)):
			continue
		var here: bool = destination == current_zone
		var work := _regional_work(game.story_state, destination, game.quests)
		for visit: Dictionary in visits:
			if visit.zone == destination: work.append(visit)
		var available: bool = not here and reason == ""
		if not here:
			has_return = true
		routes.append({"destination":destination, "name":str(WAYPOINTS[destination][0]), "current":here, "available":available, "reason":"You are here" if here else reason, "work_count":work.size(), "started_work":work, "status":"Here" if here else "Available" if available else "Remembered"})
	if reason == "" and not has_return:
		reason = "No other waypost is marked yet. Read the signs on the roads you visit."
	return {"current_zone":current_zone, "routes":routes, "available":reason == "" and has_return, "reason":reason}

static func _travel_unavailable_reason(game) -> String:
	if game.player == null or game.zone_transition_pending or game.zone_load_request_pending:
		return "The road is still settling. Finish arriving before travelling."
	if str(game.pending_ending) != "":
		if preload("res://scripts/covenant_resolution.gd").relocation_pending(game.story_state):
			return "Walk the prepared route with the households and bring them to the refuge before using a waypost."
		return "Carry out the chosen covenant before leaving the glade."
	if not _travel_open(game):
		return "Safe return routes open after the Deep Wood account is settled. Your marked wayposts are kept."
	if _danger_near(game):
		return "Finish the nearby encounter before travelling. Your marked roads are kept."
	return ""

static func _travel_open(game) -> bool:
	return bool(game.story_state.get_flag("rootbound_colossus_defeated", false)) or str(game.story_state.get_flag("names_policy", "")) != "" or bool(game.story_state.get_flag("final_choice_completed", false))

static func _danger_near(game) -> bool:
	if game.player == null or (game.pending_ending != "" and not preload("res://scripts/covenant_resolution.gd").relocation_pending(game.story_state)) or game.zone_transition_pending or game.zone_load_request_pending:
		return true
	for enemy in game.active_enemies:
		if is_instance_valid(enemy) and not enemy.dead and enemy.encounter_active and not bool(enemy.get_meta("story_surrender_protected", false)) and enemy.global_position.distance_to(game.player.global_position) < 13.0:
			return true
	return false

func _build(root: Node3D) -> void:
	preload("res://scripts/views/monster_road_signs_view.gd").mount(self, root)
	if zone == "greyfen":
		_point(root, "lr_gathering", "Room at the common table", Vector3(-5.4, 0, 10.5), "ROOM FOR COMPANY", Color(0.59, 0.65, 0.61))
		for id: String in FRIEND_TASKS:
			var task: Dictionary = FRIEND_TASKS[id]
			var area = Interactable.new()
			area.setup("lr_work_" + id, "story_activity", str(task.prompt))
			area.position = task.position
			area.build_collision(0.8)
			root.add_child(area)
			area.add_to_group("story_activity")
			host._connect_interactable(area)
	if REST_PLACES.has(zone) and zone != "greyfen":
		# These interaction areas use the existing deadfall/cart; no duplicate prop
		# or collision is placed across the road.
		var place: Dictionary = REST_PLACES[zone]
		var area = Interactable.new()
		area.setup(str(place.id), "story_activity", "Rest by " + str(place.name).to_lower())
		area.position = place.position
		area.build_collision(1.1)
		root.add_child(area)
		area.add_to_group("story_activity")
		host._connect_interactable(area)
	if WAYPOINTS.has(zone):
		_point(root, "story_waypost", "Read the waypost: discovered roads", WAYPOINTS[zone][1] + Vector3(-1.8, -1, 0), "ROADS ALREADY WALKED", Color(0.48, 0.40, 0.24))
	match zone:
		"greyfen":
			_point(root, "cart_kitchen_delivery", "Set Rook's flour in the common kitchen", Vector3(-4.6, 0, 1.8), "COMMON KITCHEN", Color(0.62, 0.54, 0.35))
			_point(root, "road_drain_work", "Clear the roadside drain with Tor's spade", Vector3(3.4, 0, 6.5), "ROAD DRAIN", Color(0.38, 0.44, 0.37))
			_point(root, "relief_house_west", "Leave a share for the western households", Vector3(-9.0, 0, 3.5), "WAITING HOUSEHOLDS", Color(0.62, 0.54, 0.35))
			_point(root, "relief_house_east", "Leave a share for the eastern households", Vector3(7.3, 0, 3.5), "WAITING HOUSEHOLDS", Color(0.62, 0.54, 0.35))
			_point(root, "aftermath_names", "Return to the names with Anwen", Vector3(6.9, 0, -4.2), "WHAT THE NAMES REQUIRE", Color(0.67, 0.65, 0.46))
			_point(root, "aftermath_work", "Help Tor and Rook make tomorrow possible", Vector3(6.2, 0, 1.0), "THE NEXT DAY'S WORK", Color(0.44, 0.50, 0.38))
			_point(root, "aftermath_road", "Meet the road beyond the kitchen", Vector3(-1.5, 0, 7.0), "THE ROAD GOES ON", Color(0.65, 0.60, 0.44))
		"old_mill":
			_point(root, "mill_sluice", "Open the mill's escape channel", Vector3(-1.8, 0, -0.4), "SLUICE / WORKERS' EXIT", Color(0.30, 0.51, 0.55))
			_point(root, "mill_workers", "Call the trapped mill workers to the channel", Vector3(-4.4, 0, -2.1), "WORKERS WAITING", Color(0.68, 0.58, 0.35))
			_point(root, "mill_record_chest", "Move the wage records above the waterline", Vector3(-2.8, 0.48, -4.0), "WAGES AND HOUSEHOLD SHARES", Color(0.71, 0.65, 0.46))
			_point(root, "mill_ground_perch", "Drop the rotten perch with its hauling rope", Vector3(8.0, 0, -1.4), "PERCH HAULING ROPE", Color(0.54, 0.37, 0.23))
			_build_workers(root)
		"deep_wood":
			_point(root, "root_testimony", "Lift the name-board out of the roots", Vector3(-2.6, 0, -6.7), "THE NAME-BOARD", Color(0.65, 0.58, 0.36))
		"vargan_approach":
			_point(root, "vargan_service_shortcut", "Follow the documented service passage", Vector3(-6.0, 0, -5.0), "RECORD KEEPERS' PASSAGE", Color(0.52, 0.48, 0.40))
		"bandit_road":
			_point(root, "senn_guard_stand_down", "Offer Senn's abandoned soldiers a way to stand down", Vector3(2.0, 0, 4.5), "THE SOLDIERS AT THE ROAD", Color(0.58, 0.52, 0.36))

func refresh() -> void:
	if host == null or host.zone_root == null or zone != str(host.current_zone_id):
		return
	var relief := GreyfenRelief.describe(host.story_state) if zone == "greyfen" else {}
	for area in get_tree().get_nodes_in_group("story_activity"):
		if not host.zone_root.is_ancestor_of(area):
			continue
		if area.has_meta("community_action") or area.is_in_group("novel_scene"): continue
		var id := str(area.interaction_id)
		var enabled := true
		if id.begins_with("lr_work_"):
			enabled = str(host.story_state.get_flag("lr_friend_" + id.trim_prefix("lr_work_"), "")) == "accepted"
		match id:
			"cart_kitchen_delivery": enabled = _flag("cart_sack_carried") and not _flag("cart_helped")
			"road_drain_work": enabled = _flag("road_tools_taken") and not _flag("road_repaired")
			"relief_house_west", "relief_house_east":
				var west := id == GreyfenRelief.WEST
				var delivered := bool(relief.get("west_delivered" if west else "east_delivered", false))
				enabled = delivered or id in relief.get("target_ids", [])
				if enabled:
					var doorstep := "western doorstep" if west else "eastern doorstep"
					area.prompt = ("Inspect the bowl at the " if delivered else "Leave a share at the ") + doorstep
					area.display_name = area.prompt
					var sign := area.get_node_or_null("InteractionWorldLabel") as Label3D
					if sign != null: sign.text = doorstep.to_upper()
			"aftermath_names": enabled = _flag("final_choice_completed") and not _flag("aftermath_names_returned")
			"aftermath_work": enabled = _flag("aftermath_names_returned") and not _flag("aftermath_work_promised")
			"aftermath_road": enabled = _flag("aftermath_work_promised")
			"mill_workers":
				enabled = not _flag("mill_workers_rescued")
				area.prompt = "Walk with the workers to the south yard" if _flag("mill_escort_started") else "Call the trapped mill workers to the channel"
				area.display_name = "The two mill workers"
				var sign := area.get_node_or_null("InteractionWorldLabel") as Label3D
				if sign != null: sign.text = "MILL WORKERS"
			"mill_sluice": enabled = not _flag("mill_ventilation_open")
			"mill_record_chest": enabled = not _flag("mill_records_saved")
			"mill_ground_perch": enabled = not _flag("ashwing_perch_grounded") and not _flag("ashwing_defeated")
			"root_testimony":
				var form := NameBoard.condition(host.story_state)
				enabled = form in ["bound", "broken"] or _flag("rootbound_colossus_defeated")
				area.prompt = NameBoard.prompt(form)
				area.display_name = area.prompt
			"senn_guard_stand_down":
				enabled = SennCheckpoint.pending(host.story_state, host.quests)
				if enabled:
					area.prompt = SennCheckpoint.prompt(SennCheckpoint.proof(host.story_state, host.quests))
					area.display_name = area.prompt
		area.visible = enabled
		area.set_interaction_enabled(enabled)
		if not enabled:
			host._remove_interaction_candidate(area)
	if is_instance_valid(worker_group) and _flag("mill_workers_rescued"):
		MillYard.settle(worker_group, worker_bodies, worker_drivers, _flag("ashwing_defeated"))
	host.interaction_focus_dirty = true
	var saga := get_node_or_null("SixWorldStories")
	if saga != null:
		saga.refresh()
	if community != null: community.refresh()
	preload("res://scripts/views/novel/novel_scenes.gd").install(self)

func activate(id: String) -> void:
	if id.begins_with("approach_"):
		var creature := id.trim_prefix("approach_")
		var sign: Dictionary = APPROACH_SIGNS.get(creature, {})
		var area := host.zone_root.find_child(id, true, false) as Node3D
		if sign.is_empty() or str(sign.zone) != zone or not is_instance_valid(area) or not area.is_visible_in_tree() or not area.is_interaction_enabled() or not is_instance_valid(host.player) or not host.player.can_control or area.global_position.distance_to(host.player.global_position) > 3.2 or host._story_has_active_combat():
			return
		host.story_state.record_evidence("saga_approach:" + creature, {"zone":zone, "kind":"observed", "title":sign.title, "text":sign.observation, "advice":sign.advice})
		host.story_save_pending = true
		host.call_deferred("_persist_story_action")
		host.get_tree().paused = true
		host.audio.set_game_paused(true)
		host.hud.show_dialogue({"name":sign.title, "pages":[{"speaker":"Observed traces", "speaker_id":"narrator", "text":str(sign.observation) + "\n\nPractical inference: " + str(sign.advice)}], "actions":[{"type":"close", "label":"Return to the path"}]})
		return
	if id.begins_with("saga_") or id.begins_with("side_escort_"):
		var saga := get_node_or_null("SixWorldStories")
		if saga != null:
			saga.activate(id)
		return
	if id == "lr_gathering":
		preload("res://scripts/greyfen_gathering.gd").open_invitation(host)
		return
	if id.begins_with("lr_trial"):
		var trial: Node = host.zone_root.get_node_or_null("BrackenFieldTrial")
		if trial != null:
			trial.activate(id)
		return
	if id == "lr_archery":
		var range_node: Node = host.zone_root.get_node_or_null("GreyfenArcheryRange")
		if range_node != null:
			range_node.open_menu()
		return
	if id.begins_with("lr_work_"):
		_begin_friend_work(id.trim_prefix("lr_work_"))
		return
	if REST_PLACES.has(zone) and id == str(REST_PLACES[zone].id):
		_open_rest(id)
		return
	match id:
		"story_waypost":
			if not _flag("waypost_" + zone):
				_commit({"waypost_" + zone: true}, "This waypost is remembered. The sign now lists the roads you have marked.")
			_open_waypost()
		"greyfen_cart_work":
			if _flag("cart_helped"):
				_scene("work_cart_return")
			elif not _flag("cart_sack_carried"):
				_commit({"cart_sack_carried": true}, "Rook braces the wheel. Carry the flour to the common kitchen beside the well.")
			else:
				host.hud.set_guidance_hint("Set the flour on the common kitchen table near the well.", 7.0)
		"cart_kitchen_delivery":
			if _flag("cart_sack_carried") and not _flag("cart_helped"):
				_commit({"cart_helped": true, "cart_sack_carried": false}, "Flour reaches the kitchen. Rook can lift the empty cart; three households will eat tonight.")
				_scene("work_cart_finish")
		"greyfen_road_work":
			if _flag("road_repaired"):
				_scene("work_road_return")
			else:
				_commit({"road_tools_taken": true}, "Take Tor's spade to the blocked drain beside the loose boards.")
		"road_drain_work":
			if _flag("road_tools_taken") and not _flag("road_repaired"):
				_commit({"road_repaired": true, "road_tools_taken": false}, "Mud drains away. Kael seats the boards while Tor drives the last peg. The kitchen cart has a road.")
				_scene("work_road_finish")
		"greyfen_relief_board":
			var relief := GreyfenRelief.describe(host.story_state)
			if relief.report_pending:
				_commit({"relief_kitchen_report_pending": false, "relief_kitchen_reported": true}, "Both empty baskets are back at the common kitchen.")
				_scene("work_relief_finish")
			elif relief.completed:
				_scene("work_relief_return")
			elif relief.can_collect:
				host.story_state.set_flag("relief_shares_carried", true)
				_announce_change(str(GreyfenRelief.describe(host.story_state).summary))
			else:
				host.hud.toast(str(relief.summary))
				host.hud.set_guidance_hint(str(relief.summary), 8.0)
		"relief_house_west", "relief_house_east":
			var relief := GreyfenRelief.describe(host.story_state)
			if id in relief.target_ids:
				var side := "relief_west_delivered" if id == GreyfenRelief.WEST else "relief_east_delivered"
				if relief.carried == 1:
					_commit({side: true, "relief_shares_carried": false, "relief_deliveries_completed": true,
						"assembly_relief_ready": true, "relief_kitchen_report_pending": true},
						"Both shares delivered. The assembly has food. Bring the empty baskets back to the kitchen when you wish.")
				else:
					host.story_state.set_flag(side, true)
					_announce_change(str(GreyfenRelief.describe(host.story_state).summary))
					HouseholdBaskets.present_doorstep(self, id, true)
			elif bool(relief.west_delivered if id == GreyfenRelief.WEST else relief.east_delivered):
				if not HouseholdBaskets.present_doorstep(self, id):
					host.hud.toast("The western household has its share." if id == GreyfenRelief.WEST else "The eastern household has its share.")
		"mill_sluice":
			_commit({"mill_ventilation_open": true, "mill_escape_route_open": true}, "The sluice opens. Water strips the dust from the channel. Call the workers out and stay near them until they reach the south yard.")
		"mill_workers":
			if not _flag("mill_escape_route_open"):
				host.hud.toast("The exit is choked with dust. Open the marked sluice first.")
			elif MillRoute.underway(host.story_state):
				host.hud.set_guidance_hint(MillRoute.directions(host.story_state), 5.0)
			elif not _flag("mill_workers_rescued"):
				_commit({"mill_escort_started": true}, "The workers follow the channel. Stay within a few paces; they stop if you leave them behind.")
		"mill_record_chest":
			_commit({"mill_records_saved": true}, "The wage chest is above the floodline. Whatever happens to the mill, the workers' shares can be proved.")
		"mill_ground_perch":
			_commit({"ashwing_perch_grounded": true}, "The hauling rope brings the rotten beam down. Ashwing loses its perch and is forced to recover on the ground.")
			for enemy in host.active_enemies:
				if is_instance_valid(enemy) and enemy.enemy_id == "ashwing" and not enemy.dead:
					enemy.interrupt_boss_windup("perch_grounded")
					enemy.stagger(4.0)
					enemy.attack_cooldown = maxf(enemy.attack_cooldown, 4.5)
		"root_testimony":
			var form := NameBoard.condition(host.story_state)
			if form in ["whole", "fragments"]:
				if not BoardScene.present(self):
					host.hud.toast("The whole name-board lies in dry cloth." if form == "whole" else "The cloth holds the surviving pieces of the name-board.")
				return
			var broken := form == "broken"
			host.story_state.begin_change()
			if broken:
				host.story_state.set_flag("root_testimony_recovered", true)
				host.story_state.record_evidence("fragmented_name_board", {"kind": "fact", "zone": zone, "title": "Fragments of the damaged name-board"})
			else:
				host.story_state.set_flag("root_testimony_protected", true)
				host.story_state.record_evidence("protected_name_board", {"kind": "fact", "zone": zone, "title": "A name-board lifted out of the binding"})
			host.story_state.end_change()
			_announce_change("The broken board yields several names. Its surviving pieces are wrapped in dry cloth." if broken else "The name-board is lifted into dry cloth. Redirect the marked roots to expose the heart without sacrificing this testimony.")
			BoardScene.present(self)
		"vargan_service_shortcut":
			if not host.story_state.has_evidence("vargan_ledger") and not _flag("command_proof_recovered") and not host.quests.is_objective_done("main_blood_under_stone", "recover_ledger"):
				host.hud.toast("The passage lock bears the record keeper's seal. Find the command ledger inside Vargan first.")
			elif not _danger_near(host):
				_commit({"vargan_service_passage_known": true}, "The documented service passage leads directly to the record hall.")
				host._load_zone_after_runtime_pack("record_hall", Vector3(0, 1, 11))
		"senn_guard_stand_down":
			if zone != "bandit_road" or not SennCheckpoint.pending(host.story_state, host.quests): return
			var basis := SennCheckpoint.proof(host.story_state, host.quests)
			if basis.is_empty():
				var terms := SennCheckpoint.terms(host.story_state, host.quests)
				if _flag(SennCheckpoint.TERMS):
					host.hud.toast(terms)
					host.hud.set_guidance_hint(terms, 8.0)
				else:
					_commit({SennCheckpoint.TERMS:true}, terms)
			else:
				host.story_state.begin_change()
				host.quests.begin_change()
				host.story_state.set_flag("senn_guards_stood_down", true)
				host.story_state.set_flag("senn_stand_down_basis", basis)
				host.story_state.set_flag("senn_ready_to_testify", true)
				preload("res://scripts/saga_encounters.gd").stand_down_guards(host)
				host.quests.complete_objective("main_soldier_without_banner", "senn_confrontation")
				host.quests.end_change()
				host.story_state.end_change()
				_announce_change("The checkpoint is open. Senn waits at the command table.")
				_scene("soldiers_stand_down")
		"aftermath_names":
			if _flag("final_choice_completed"):
				_commit({"aftermath_names_returned": true}, "The account returns to the village that must live with it.")
				_scene("aftermath_names_" + str(host.story_state.get_flag("final_covenant", "witness")))
		"aftermath_work":
			if _flag("aftermath_names_returned"):
				_commit({"aftermath_work_promised": true}, "Kael takes a place at the workbench. A promise becomes an ordinary task.")
				_scene("aftermath_work_" + str(host.story_state.get_flag("final_covenant", "witness")))
		"aftermath_road":
			if _flag("aftermath_work_promised"):
				_commit({"aftermath_walk_completed": true, "aftermath_epilogue_pending": true}, "The road remains open. You can keep visiting Greyfen and the places you changed.")
				_scene("aftermath_road_" + str(host.story_state.get_flag("final_covenant", "witness")))
	refresh()

func _open_waypost() -> void:
	var model: Dictionary = get_waypost_model(host)
	var actions: Array = []
	var sections: Array[String] = []
	var marked: Array[String] = []
	var reason := str(model.get("reason", ""))
	if not reason.is_empty():
		sections.append(reason)
	for route: Dictionary in model.get("routes", []):
		var label := str(route.name)
		var next_steps: Array[String] = []
		for task: Dictionary in route.started_work:
			var step := str(task.get("action", "")).strip_edges()
			if step.is_empty(): step = str(task.get("title", "")).strip_edges()
			if not step.is_empty():
				if route.current and is_instance_valid(host.quest_hud_coordinator):
					var hours: String = host.quest_hud_coordinator.off_shift_bearing(host, task)
					if not hours.is_empty(): step += "\n  " + hours
				next_steps.append("• " + step)
		var heading := label + " (here)" if route.current else label
		if not next_steps.is_empty():
			sections.append(heading + "\n" + "\n".join(next_steps))
		elif route.current:
			sections.append(heading)
		elif not route.available:
			marked.append(label)
		# Routes with no waiting work already appear on their travel buttons.
		if route.available:
			actions.append({"type":"story_travel", "label":"Return to " + label, "destination":str(route.destination)})
	if not marked.is_empty():
		sections.append("Marked roads · " + ", ".join(marked))
	host.get_tree().paused = true
	host.audio.set_game_paused(true)
	host.hud.show_dialogue({"name":"The roads already walked", "pages":[{"speaker":"The waypost", "speaker_id":"narrator", "text":"\n\n".join(sections)}], "actions":actions})

func _scene(id: String) -> void:
	var content: Dictionary = host.dialogue.get_dialogue(id)
	if id in [KitchenReturn.FINISH, KitchenReturn.REREAD]:
		KitchenReturn.at_ledger(self, host, content, id)
		return
	var community_scene := str(content.get("source_tag","")) == "campaign_revision_2"
	var present: Dictionary = {}
	if community_scene:
		for actor_id: String in content.get("required_actors",[]):
			var actor := preload("res://scripts/story_cast_profile.gd").registered_actor(host.zone_root,actor_id)
			if not is_instance_valid(actor) or not actor.is_visible_in_tree() or actor.global_position.distance_to(host.player.global_position)>12.0: continue
			if actor.has_method("is_interaction_enabled") and not actor.is_interaction_enabled(): continue
			var driver := actor.find_child("CharacterAnimationDriver",true,false)
			if driver != null and driver.get("dead") == true: continue
			present[actor_id]=actor
		content = community_aftermath_projection(content,present.keys())
		for page: Dictionary in content.get("pages",[]):
			var identity := preload("res://scripts/story_cast_profile.gd").canonical_identity(str(page.get("speaker_id","")))
			if present.has(identity): page["speaker_actor_id"] = present[identity].get_instance_id()
	if id.begins_with("aftermath_") and _flag("final_choice_completed"):
		content = content.duplicate(true)
		var pages: Array = content.get("pages", [])
		var remembered: Array[String] = []
		for prefix: String in preload("res://scripts/saga_catalog.gd").WORLDS:
			var quest_id := "saga_" + prefix + "_q05"
			if host.quests.is_completed(quest_id):
				remembered.append(preload("res://scripts/saga_catalog.gd").aftermath(quest_id, str(host.story_state.get_flag(quest_id + "_outcome", ""))))
		if not remembered.is_empty():
			pages.append({"speaker":"The places you returned to", "speaker_id":"narrator", "text":"\n\n".join(remembered), "performance":{"framing":"two_shot", "emotion":"neutral"}})
		if host.quests.is_completed("side_escort_04"):
			pages.append({"speaker":"The relief crossing", "speaker_id":"narrator", "text":"Nera led the relief travelers across. Kael stayed through the last load. That present act and the abandoned escort remain different roads; nobody has recorded forgiveness on Nera's behalf."})
		content["pages"] = pages
	var scene_actor: Node3D
	if id == "soldiers_stand_down":
		var guards := preload("res://scripts/views/senn_guard_speaker.gd")
		scene_actor = guards.local_speaker(host)
		content = guards.project(content, scene_actor, str(host.story_state.get_flag("senn_stand_down_basis", "")))
	elif community_scene:
		scene_actor = present.get(str(content.get("primary_actor", "")))
	else:
		var actor_id := "sister_anwen" if id.begins_with("aftermath_names_") else "blacksmith_tor" if id.begins_with("aftermath_work_") or id.begins_with("work_road_") else "rook"
		scene_actor = host.zone_root.find_child(actor_id, true, false) as Node3D
	if is_instance_valid(scene_actor):
		host._stage_dialogue_moment(scene_actor)
		if community_scene or id == "soldiers_stand_down":
			preload("res://scripts/story_performance.gd").begin(scene_actor, host.player, content, host.story_state)
		if id == "soldiers_stand_down": load("res://scripts/views/soldier_lowers_his_sword.gd").bind(host, scene_actor, content)
	host.get_tree().paused = true
	host.audio.set_game_paused(true)
	host.hud.show_dialogue(host._prepare_dialogue_presence(content))

static func community_aftermath_projection(content: Dictionary, present: Array) -> Dictionary:
	if str(content.get("source_tag","")) != "campaign_revision_2": return content
	for actor_id: String in content.get("required_actors",[]):
		if actor_id in present: continue
		# A missing person did not make a recording or give testimony. Present the
		# authored public work itself, without borrowing the absent person's words.
		var projected := content.duplicate(true)
		projected["pages"] = content.get("unattended_pages",[]).duplicate(true)
		projected["greeting"] = ""
		projected["lines"] = []
		projected["primary_actor"] = ""
		projected["fallback_text"] = str(projected.pages[0].get("text","")) if not projected.pages.is_empty() else ""
		return projected
	return content

func _commit(flags: Dictionary, cue: String) -> void:
	host.story_state.begin_change()
	for key in flags:
		host.story_state.set_flag(str(key), flags[key])
	host.story_state.end_change()
	_announce_change(cue)

func _announce_change(cue: String) -> void:
	host.hud.toast(cue)
	host.hud.set_guidance_hint(cue, 8.0)
	host.story_save_pending = true
	host.call_deferred("_persist_story_action")
	preload("res://scripts/story_world_director.gd").refresh(host)

func _flag(id: String) -> bool:
	return bool(host.story_state.get_flag(id, false))

func _open_friend_scene(id: String, actor: Node3D) -> void:
	if zone != "greyfen" or not FRIEND_TASKS.has(id) or not is_instance_valid(actor) or not host.zone_root.is_ancestor_of(actor) or not actor.is_visible_in_tree() or str(actor.get("interaction_id")) != str(FRIEND_TASKS[id].actor) or actor.global_position.distance_to(host.player.global_position) > 4.0 or _danger_near(host):
		return
	if id == "anwen_shrine" and str(host.story_state.get_flag("evidence_report", "")) == "":
		return
	var state := str(host.story_state.get_flag("lr_friend_" + id, ""))
	if state not in ["", "accepted", "worked"]:
		return
	var scene := "lr_" + id + ("_done" if state == "worked" else "_offer")
	var content: Dictionary = host.dialogue.get_dialogue(scene)
	if state == "accepted":
		content["pages"] = [{"speaker": str(content.name), "speaker_id": str(FRIEND_TASKS[id].actor), "text": str(FRIEND_TASKS[id].prompt) + ". There's no hurry."}]
		content["actions"] = []
	host._stage_dialogue_moment(actor)
	preload("res://scripts/story_performance.gd").begin(actor, host.player, content, host.story_state)
	host.get_tree().paused = true
	host.audio.set_game_paused(true)
	host.hud.show_dialogue(host._prepare_dialogue_presence(content))

func _begin_friend_work(id: String) -> void:
	if not FRIEND_TASKS.has(id) or zone != "greyfen" or str(host.story_state.get_flag("lr_friend_" + id, "")) != "accepted":
		return
	var area := host.zone_root.find_child("lr_work_" + id, true, false) as Node3D
	var reason := _rest_unavailable(area)
	if reason != "":
		host.hud.toast(reason)
		return
	_cancel_friend_work()
	_cancel_rest()
	friend_work = id
	friend_work_start = host.player.global_position
	host.player._request_equipment(host.player.weapon_mode, host.player.get_selected_blade_id(), false)
	host.hud.toast(str(FRIEND_TASKS[id].prompt) + ".")

func _tick_friend_work(delta: float) -> void:
	if friend_work == "":
		return
	var area := host.zone_root.find_child("lr_work_" + friend_work, true, false) as Node3D
	if _rest_unavailable(area) != "" or host.player.global_position.distance_to(friend_work_start) > 0.3 or not host.player.can_control or host.player.transition_locked:
		_cancel_friend_work()
		return
	if host.player.equipment_loadout.is_transitioning():
		if friend_gesture_started:
			_cancel_friend_work()
		return
	if host.player.equipment_loadout.is_drawn():
		_cancel_friend_work()
		return
	if not friend_gesture_started:
		friend_gesture_started = true
		var offset: Vector3 = area.global_position - host.player.global_position
		if Vector2(offset.x, offset.z).length_squared() > 0.01:
			host.player.rotation.y = atan2(-offset.x, -offset.z)
		if host.player.animation_driver != null:
			host.player.animation_driver.trigger_action("story_offer", 1.0, 0.15, false, 3.0)
	friend_work_elapsed += delta
	if friend_work_elapsed < 3.0:
		return
	var id := friend_work
	var task: Dictionary = FRIEND_TASKS[id]
	_cancel_friend_work()
	host.story_state.begin_change()
	host.story_state.set_flag("lr_friend_" + id, "worked")
	host.story_state.record_relationship_event({"id": "lr." + id + ".help", "actor": task.person, "kind": "help", "text": task.result, "acknowledgement": task.acknowledgement})
	host.story_state.end_change()
	host.audio.play_event("cloth_wind", 0.015)
	host.hud.toast(str(task.result))
	host.story_save_pending = true
	host.call_deferred("_persist_story_action")
	refresh()
	var actor := host.zone_root.find_child(str(task.actor), true, false) as Node3D
	if is_instance_valid(actor) and actor.is_visible_in_tree() and actor.global_position.distance_to(host.player.global_position) <= 4.0:
		_open_friend_scene(id, actor)

func _cancel_friend_work() -> void:
	if friend_gesture_started and host != null and is_instance_valid(host.player) and host.player.animation_driver != null and host.player.animation_driver.current_state == "story_offer":
		host.player.animation_driver.stop_action("idle", 0.12)
	friend_work = ""
	friend_work_elapsed = 0.0
	friend_gesture_started = false

func is_rest_place(area: Node3D) -> bool:
	if not is_instance_valid(area) or area.is_queued_for_deletion() or get_parent() != host.zone_root or not host.zone_root.is_ancestor_of(area):
		return false
	var id := str(area.get("interaction_id"))
	if id == FlourLodging.STATION:
		return zone == "greyfen" and area.is_in_group("novel_scene") and area.is_interaction_enabled() and FlourLodging.offered(host.story_state)
	return REST_PLACES.has(zone) and id == str(REST_PLACES[zone].id)

func _rest_unavailable(area: Node3D) -> String:
	if not is_instance_valid(area) or not is_instance_valid(host.player) or get_parent() != host.zone_root or zone != str(host.current_zone_id):
		return "This resting place is no longer within reach."
	if area.get("interaction_id") == FlourLodging.STATION and not is_rest_place(area):
		return "This resting place is no longer within reach."
	if not host.zone_root.is_ancestor_of(area) or not area.is_visible_in_tree() or host.player.global_position.distance_to(area.global_position) > 2.8:
		return "Stay beside the resting place."
	if host._journey_load_pending() or host.zone_transition_pending or host.zone_load_request_pending or host.story_action_in_progress or not host.pending_player_restore.is_empty() or (str(host.pending_ending) != "" and not (preload("res://scripts/covenant_resolution.gd").relocation_pending(host.story_state) and area.has_meta("community_action"))):
		return "Finish the current journey or conversation first."
	if host.day_night == null or host.day_night.time_locked:
		return "There is no time to stop during this part of the story."
	if _danger_near(host) or float(host.player.health_component.health) <= 0.0 or float(host.player.attack_anim_time) > 0.0 or float(host.player.hurt_react_time) > 0.0 or str(host.player.beam_cast_state) != "":
		return "Find quiet before resting."
	if not host.player.is_on_floor() or host.spatial_service == null or not host.spatial_service.is_walkable_position(host.player.global_position, 0.4, host.spatial_service.bank_for(host.player.global_position)):
		return "Find firm ground beside the resting place."
	return ""

func _open_rest(id: String, shutter_action: Dictionary = {}) -> void:
	var area := host.zone_root.find_child(id, true, false) as Node3D
	if not is_rest_place(area): return
	var lodging := id == FlourLodging.STATION
	var can_look: bool = lodging and _flour_room.available(self, area)
	var reason := _rest_unavailable(area)
	if reason != "":
		# The shutters are field work. A locked clock or lack of a resting seat
		# must not prevent a valid original action from reaching its own timer.
		if lodging and (not shutter_action.is_empty() or can_look):
			var visits: Array = []
			if not shutter_action.is_empty(): visits.append(shutter_action)
			if can_look: visits.append(_flour_room.action(area))
			visits.append({"type":"close", "label":"Keep moving", "record_in_history":false})
			_show_rest_choices(FlourLodging.ROOM, "The bed by the window is yours. " + reason, visits)
		else:
			host.hud.toast(reason)
		return
	_cancel_rest()
	var title := FlourLodging.ROOM if lodging else str(REST_PLACES[zone].name)
	var words := "The wood holds a little warmth. There is room here to set the road down for half an hour."
	if lodging:
		words = "Nessa offered you the bed by the window. Choose how long to stay."
	elif zone == "wychwood":
		words = "Beyond the fallen trunk, leaves turn in a wind too slight to feel. The path is quiet for now."
	elif zone == "bandit_road":
		words = "Someone has swept the broken grain from the cart. A dry wheel-rut offers shelter from the wind."
	var actions: Array = []
	for entry in [["rest", "Rest for half an hour"], ["prepare", "Lay out supplies"], ["leave", "Keep moving"]]:
		actions.append({"type": "rest_place", "label": entry[1], "operation": entry[0], "rest_actor_instance": area.get_instance_id(), "rest_id": id})
	for option in [["morning", "Wait until morning"], ["evening", "Wait until evening"]]:
		actions.insert(actions.size() - 1, {"type":"rest_place", "label":option[1], "operation":option[0], "rest_actor_instance":area.get_instance_id(), "rest_id":id})
	if zone == "hearthward" and not preload("res://scripts/community_campaign.gd").presence_schedule(zone, host.story_state).is_empty():
		actions.insert(actions.size() - 1, {"type":"rest_place", "label":"Read the visiting hours", "operation":"visit_hours",
			"record_in_history":false, "rest_actor_instance":area.get_instance_id(), "rest_id":id})
	RestTime.label_choices(actions, host.day_night, REST_MINUTES)
	if zone in ["hearthward", "lantern_reach"]:
		load("res://scripts/views/novel/community_conversation.gd").label_pinned_wait(host, actions)
	var everyday: Node = preload("res://scripts/everyday_life.gd").current(host)
	if everyday != null: words += "\n\n" + everyday.append_rest_actions(area, actions)
	if can_look: actions.insert(1, _flour_room.action(area))
	if not shutter_action.is_empty(): actions.push_front(shutter_action)
	_show_rest_choices(title, words, actions)

func _show_rest_choices(title: String, words: String, actions: Array, narrated_source: String = "") -> void:
	host.get_tree().paused = true
	host.audio.set_game_paused(true)
	var page := {"speaker":title, "speaker_id":"narrator", "text":words, "record_in_history":title != FlourLodging.ROOM}
	if not narrated_source.is_empty():
		page.merge({"speaker":"Narrator", "text_id":narrated_source, "record_in_history":true}, true)
	host.hud.show_dialogue({"name":title, "pages":[page], "actions":actions})

func _choose_rest(action: Dictionary) -> void:
	var area := instance_from_id(int(action.get("rest_actor_instance", 0))) as Node3D
	if not is_rest_place(area) or str(action.get("rest_id", "")) != str(area.get("interaction_id")): return
	if str(action.get("operation", "")) == "leave":
		return
	if action.get("operation") == "look_in_loft":
		_flour_room.look(self, area)
		return
	var reason := _rest_unavailable(area)
	if reason != "":
		host.hud.toast(reason)
		return
	if str(action.get("operation", "")) in ["visit_hours", "back_to_bench"]:
		var id := str(REST_PLACES[zone].id)
		if zone != "hearthward" or area != host.zone_root.find_child(id, true, false): return
		if action.operation == "back_to_bench":
			_open_rest(id)
			return
		var hours: String = load("res://scripts/views/novel/community_conversation.gd").shift_text(host, zone, true)
		host.get_tree().paused = true
		host.audio.set_game_paused(true)
		host.hud.show_dialogue({"name":"Visiting hours", "pages":[{"speaker":"Hearthward", "speaker_id":"system", "text":hours, "read_only":true, "record_in_history":false}],
			"actions":[{"type":"rest_place", "label":"Back to the bench", "operation":"back_to_bench", "record_in_history":false, "rest_actor_instance":area.get_instance_id(), "rest_id":id},
				{"type":"close", "label":"Keep moving", "record_in_history":false}]})
		return
	if str(action.get("operation", "")) == "prepare":
		host.get_tree().paused = true
		host.audio.set_game_paused(true)
		host._update_preparation_context()
		host.hud.show_inventory(host.inventory, host.quests, host.story_state, host.progression, "preparation")
		return
	if str(action.get("operation", "")) not in ["rest", "morning", "evening"]:
		return
	var target: Dictionary = action.get("rest_time", {})
	if target.is_empty():
		target = RestTime.project(host.day_night, str(action.operation), REST_MINUTES)
	if not host.day_night.begin_rest_wait(self, target):
		host.hud.toast("The time has changed. Choose a new rest time.")
		return
	_rest_clock = host.day_night
	rest_minutes = float(target.duration)
	_cancel_friend_work()
	rest_area = weakref(area)
	rest_elapsed = 0.0
	rest_started = false
	rest_start = host.player.global_position
	host.player._request_equipment(host.player.weapon_mode, host.player.get_selected_blade_id(), false)
	host.hud.toast("Kael lets the road fall quiet.")

func _tick_rest(delta: float) -> void:
	if rest_area == null:
		return
	if not is_instance_valid(_rest_clock) or _rest_clock != host.day_night or not _rest_clock.owns_rest_wait(self):
		_cancel_rest()
		return
	var area := rest_area.get_ref() as Node3D
	if _rest_unavailable(area) != "" or host.player.global_position.distance_to(rest_start) > 0.3 or not host.player.can_control or host.player.transition_locked:
		_cancel_rest()
		return
	if host.player.equipment_loadout.is_transitioning():
		if rest_started:
			_cancel_rest()
		return
	if host.player.equipment_loadout.is_drawn():
		_cancel_rest()
		return
	rest_started = true
	rest_elapsed += delta
	if rest_elapsed < REST_SECONDS:
		return
	var id := str(area.get("interaction_id"))
	var clock := _rest_clock
	var completed: bool = clock.finish_rest_wait(self)
	_cancel_rest()
	if not completed: return
	var event := "quiet"
	if host.story_state.has_heard_testimony():
		event = "after_testimony"
	elif str(host.story_state.get_flag("evidence_report", "")) != "":
		event = "after_report"
	var record := {"id": id, "zone": zone, "day": clock.day_count, "minutes": clock.get_time(), "event": event}
	host.story_state.begin_change()
	host.story_state.set_flag("last_rest", record)
	var reaction := "Half an hour passes. Kael folds the spare blanket by the window." if id == FlourLodging.STATION else _rest_reaction(event)
	if not is_equal_approx(rest_minutes,REST_MINUTES): reaction=reaction.replace("Half an hour passes.","Time passes.")
	host.story_state.end_change()
	host.hud.toast(reaction)
	host.story_save_pending = true
	host.call_deferred("_persist_story_action")

func _rest_reaction(event: String) -> String:
	var companion := host.zone_root.get_node_or_null("Bracken") as Node3D
	if is_instance_valid(companion) and companion.is_visible_in_tree() and _flag("bracken_rescued") and companion.global_position.distance_to(host.player.global_position) < 4.0:
		if event == "after_testimony":
			host.story_state.remember_companion_event("rest_after_testimony", zone)
		if zone == "greyfen" and _flag("bell_eater_defeated"):
			return "Bracken rests his head on your boot. Beyond the bench, the bell is quiet; the shrine's unfinished work still belongs to people."
		if zone == "wychwood" and _flag("rootbound_colossus_defeated"):
			return "At the deadfall, Bracken noses the wind from the deeper wood. The shaking has stopped. You share the quiet without pretending the scars have gone."
		if zone == "bandit_road" and str(host.story_state.get_flag("senn_fate", "")) != "":
			return "Bracken settles beside the old supply cart. The captain's fate is settled; keeping this road safe is still living work."
		return "Half an hour passes. Bracken keeps you company, his attention still on the road."
	if zone == "greyfen":
		for actor_id in ["sister_anwen", "mira", "rook", "blacksmith_tor"]:
			var actor := host.zone_root.find_child(actor_id, true, false) as Node3D
			if not is_instance_valid(actor) or not actor.is_visible_in_tree() or actor.global_position.distance_to(host.player.global_position) > 5.0:
				continue
			var key: String = "rest_reaction_%s_%s" % [actor_id, event]
			if _flag(key):
				continue
			host.story_state.set_flag(key, true)
			match actor_id:
				"sister_anwen": return "Half an hour passes. Near Anwen, even the names feel less heavy for a moment." if event != "quiet" else "Half an hour passes. Anwen shares the quiet without asking anything of you."
				"mira": return "Half an hour passes. Mira catches your eye and sets her work aside for a moment."
				"rook": return "Half an hour passes. Rook rests his hands on the cart. For once, neither of you has to lift anything."
				"blacksmith_tor": return "Half an hour passes. Tor turns a cooled hinge over in his hand, companionably silent."
	return "Half an hour passes. Kael catches his breath. The road is still there."

func _cancel_rest() -> void:
	if is_instance_valid(_rest_clock): _rest_clock.cancel_rest_wait(self)
	_rest_clock = null
	rest_area = null
	rest_elapsed = 0.0
	rest_started = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_rest()
		_cancel_friend_work()
		if community != null:
			if is_instance_valid(community.ferry_controls) and community.ferry_controls.keeps_work_on(what): return
			community.cancel(what != NOTIFICATION_PAUSED)

func _physics_process(delta: float) -> void:
	delta = preload("res://scripts/systems/character_motion_step.gd").simulation_delta(delta)
	if host == null or host.current_zone_id != zone or host.player == null:
		_cancel_rest()
		_cancel_friend_work()
		if community != null: community.cancel()
		return
	_tick_rest(delta)
	_tick_friend_work(delta)
	if community != null: community.tick(delta)
	escort_tick += delta
	if escort_tick >= 0.1:
		escort_tick = 0.0
		_refresh_carried_bundle()
	if zone != "old_mill" or worker_group == null or not _flag("mill_escort_started") or _flag("mill_workers_rescued"):
		escort_speed = 0.0
		_worker_motion(Vector3.ZERO, delta)
		return
	var live: Node = preload("res://scripts/core/zone_owner.gd").resolve(host)
	if not is_instance_valid(live) or get_parent() != live.zone_root: return
	var was_waiting := escort_waiting_for_player
	var player_distance: float = worker_group.global_position.distance_to(host.player.global_position)
	if player_distance > 6.5:
		escort_waiting_for_player = true
	elif player_distance < 5.5:
		escort_waiting_for_player = false
	if escort_waiting_for_player != was_waiting:
		host.hud.set_guidance_hint(MillRoute.WAIT if escort_waiting_for_player else "Both workers are moving again. Stay alongside them.", 4.0)
	var offset: Vector3 = escort_target - worker_group.position
	offset.y = 0.0
	var distance: float = offset.length()
	var desired_speed: float = 0.0 if escort_waiting_for_player else minf(1.55, sqrt(2.0 * 3.6 * maxf(distance - 0.10, 0.0)))
	escort_speed = move_toward(escort_speed, desired_speed, (3.6 if desired_speed < escort_speed else 2.8) * delta)
	var before: Vector3 = worker_group.global_position
	worker_group.position += offset.normalized() * minf(escort_speed * delta, distance)
	if is_instance_valid(worker_station): worker_station.position = worker_group.position + Vector3(0.35, 0, 0)
	_worker_motion((worker_group.global_position - before) / maxf(delta, 0.001), delta)
	if worker_group.position.distance_to(escort_target) <= 0.2:
		host.story_state.begin_change()
		host.story_state.set_flag("mill_workers_rescued", true)
		host.story_state.set_flag("mill_escort_started", false)
		host.story_state.set_flag("mill_escort_progress", 1.0)
		host.story_state.record_evidence("mill_worker_account", {"kind":"testimony", "zone":zone, "title":"The mill workers reached the south yard alive"})
		host.story_state.end_change()
		_announce_change("Both workers reach clean air. They will bring their own wage accounts to Greyfen.")
		refresh()
		escort_speed = 0.0
		_worker_motion(Vector3.ZERO, delta)
		MillYard.present(self, worker_group, worker_bodies, escort_target)
	else:
		# Lightweight progress for ordinary autosaves; no disk write every frame.
		var progress := clampf(1.0 - worker_group.position.distance_to(escort_target) / MillRoute.START.distance_to(escort_target), 0.0, 0.98)
		host.story_state.flags["mill_escort_progress"] = progress

func _build_workers(root: Node3D) -> void:
	worker_group = Node3D.new()
	worker_group.name = "MillWorkersOnTheEscapeRoute"
	root.add_child(worker_group)
	worker_station = root.get_node_or_null(NodePath(MillRoute.STATION)) as Area3D
	var start := MillRoute.START
	worker_group.position = start.lerp(escort_target, 1.0 if _flag("mill_workers_rescued") else clampf(float(host.story_state.get_flag("mill_escort_progress", 0.0)), 0.0, 1.0))
	if is_instance_valid(worker_station) and MillRoute.underway(host.story_state):
		worker_station.position = worker_group.position + Vector3(0.35, 0, 0)
	for index in range(2):
		var worker = host._make_role_visual("blacksmith_tor" if index == 0 else "saga_nessa", "characters", Vector3.ONE)
		if worker != null:
			# Actor facing belongs to a wrapper. Keep the imported body's grounding
			# and source-forward correction intact beneath it.
			var body := Node3D.new()
			body.name = "MillWorkerBody%d" % index
			body.position = Vector3(float(index) * 0.7, 0, 0)
			var route_direction: Vector3 = (escort_target - start).normalized()
			body.rotation.y = atan2(-route_direction.x, -route_direction.z)
			body.set_meta("locomotion_owner", "mill_escort")
			worker.set_meta("locomotion_owner", "mill_escort")
			worker_group.add_child(body)
			body.add_child(worker)
			worker_bodies.append(body)
			host._configure_npc_animation(worker, "blacksmith_tor" if index == 0 else "saga_nessa")
			var driver = worker.get_node_or_null("CharacterAnimationDriver")
			if driver != null:
				driver.set_update_rate_hz(30.0)
				worker_drivers.append(driver)
			continue
		push_error("Required mill worker body is unavailable; refusing proxy anatomy")
	_label(worker_group, "MILL WORKERS\nStay nearby to lead them to clean air", Vector3(0.35, 2.05, 0))
	load("res://scripts/views/mill_worker_braces_the_ladder.gd").install(root,worker_group,host.story_state)

func _worker_motion(world_velocity: Vector3, delta: float = 0.016667) -> void:
	if _flag("mill_workers_rescued"):
		return
	if world_velocity.length_squared() > 0.001:
		var wanted_yaw: float = atan2(-world_velocity.x, -world_velocity.z)
		for body: Node3D in worker_bodies:
			if MillYard.owns_motion(body):
				body.global_rotation.y = lerp_angle(body.global_rotation.y, wanted_yaw, 1.0 - exp(-7.0 * delta))
	for driver in worker_drivers:
		if is_instance_valid(driver) and MillYard.owns_motion(driver.character_root):
			if driver.distance_suspended: driver.set_distance_suspended(false)
			driver.set_locomotion_motion(world_velocity, true)

func _refresh_carried_bundle() -> void:
	var game: Node = preload("res://scripts/core/zone_owner.gd").resolve(host)
	if not is_instance_valid(game) or game.zone_root != get_parent() or not is_instance_valid(game.player): return
	var carried := _flag("cart_sack_carried") or _flag("community_route_load_carried") or _flag("open_road_load_carried")
	preload("res://scripts/views/greyfen_relief_carriers.gd").sync(game.player, game.story_state, carried)
	var bundle = host.player.get_node_or_null("StoryWorkBundle")
	if not carried:
		if bundle != null:
			bundle.queue_free()
		return
	if bundle != null:
		return
	var mesh := MeshInstance3D.new()
	mesh.name = "StoryWorkBundle"
	var sack := CylinderMesh.new()
	sack.top_radius = 0.13
	sack.bottom_radius = 0.25
	sack.height = 0.52
	sack.radial_segments = 8
	mesh.mesh = sack
	mesh.position = Vector3(-0.30, 0.90, 0.24)
	mesh.rotation_degrees.z = -14.0
	mesh.material_override = host._mat(Color(0.57, 0.47, 0.29))
	host.player.add_child(mesh)

func _point(root: Node3D, id: String, prompt: String, pos: Vector3, title: String, color: Color) -> void:
	if root.find_child(id, true, false) != null:
		return
	var area = Interactable.new()
	area.setup(id, "story_activity", prompt)
	var safe_position := pos
	var river := preload("res://scripts/spatial_surface_contract.gd").river_center(str(host.current_zone_id))
	if river < 999.0 and absf(pos.z - river) < 2.8:
		# Activity stations must be usable from dry ground, even when an older
		# authored coordinate predates the widened river and safety rails.
		safe_position.z = river + (-2.9 if pos.z < river else 2.9)
	area.position = safe_position if id == "mill_record_chest" else preload("res://scripts/builders/activity_sites.gd").anchor(zone,id,host.river_safe_position(safe_position,.8))
	area.build_collision(1.1)
	root.add_child(area)
	area.add_to_group("story_activity")
	# The authored village/mill props own these actions; no duplicate marker cube.
	area.set_meta("external_story_visual", id)
	_label(area, title, Vector3(0, 1.25, 0))
	host._connect_interactable(area)

func _label(parent: Node3D, words: String, pos: Vector3) -> void:
	var label := Label3D.new()
	label.name = "InteractionWorldLabel"
	label.text = words
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 22
	label.pixel_size = 0.003
	label.outline_size = 2
	label.modulate = Color(0.91, 0.85, 0.66)
	label.visibility_range_end = 6.0
	label.visible = false
	parent.add_child(label)
