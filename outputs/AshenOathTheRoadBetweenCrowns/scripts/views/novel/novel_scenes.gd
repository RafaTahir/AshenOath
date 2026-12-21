extends Node

## Installed by the published sector's StoryActivityDirector. Scene progress
## belongs to StoryState so a discarded sector can reconstruct unfinished work.
const StewardVisit = preload("res://scripts/core/novel/vargan_steward_visit.gd")
const Edition = preload("res://scripts/core/novel/novel_campaign.gd")
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const PageKeys = preload("res://scripts/models/novel_dialogue_page.gd")
const VisitHistory = preload("res://scripts/models/novel_visit_history.gd")
var _result_pages: Script:
	get:
		if _result_pages == null: _result_pages = load("res://scripts/views/novel/novel_result_pages.gd")
		return _result_pages
const Tableau = preload("res://scripts/builders/novel/tabletop.gd")
const WestPost = preload("res://scripts/views/novel/west_post_ring.gd")
const LAYER := "NovelScenes"
static var books: Dictionary = {}
var owner_director: Node
var game
var zone: String
var stations: Dictionary = {}
var turns: Dictionary = {}
var pending: Dictionary = {}
var menu: Dictionary = {}
var generation := 0
const Tenant = preload("res://scripts/views/novel/first_tenant_resident.gd")
const FlourLodging = preload("res://scripts/models/flour_store_lodging.gd")
const MillWageMarks = preload("res://scripts/views/novel/mill_wage_marks.gd")
const FlourStoreWindow = preload("res://scripts/views/novel/flour_store_window.gd")
const MiraWindowWash = preload("res://scripts/views/novel/mira_window_wash.gd")
const LocumRoster = preload("res://scripts/builders/novel/mira_locum_roster.gd")
const SpoonCarving = preload("res://scripts/views/novel/spoon_carving_work.gd")
const FlourSlate = preload("res://scripts/builders/novel/rook_flour_slate.gd")
const SouthYardBench = preload("res://scripts/builders/novel/mill_south_yard_bench.gd")
const KitchenWater = preload("res://scripts/builders/novel/kitchen_water_stand.gd")
const KitchenChest = preload("res://scripts/builders/novel/vargan_kitchen_lock.gd")
const NorthCupboard = preload("res://scripts/builders/novel/vargan_north_cupboard.gd")
const NorthDrainClearance = preload("res://scripts/views/novel/north_drain_clearance.gd")
const BramsPurse = preload("res://scripts/views/novel/brams_purse_work.gd")
# These fittings all follow the station's original timer and release on cancel.
const BerasQuestion = preload("res://scripts/views/novel/bera_asks_about_rats.gd")
const RookLoaf = preload("res://scripts/views/novel/rook_offers_the_loaf.gd")
const BrackenParcel = preload("res://scripts/views/novel/bracken_brick_parcel.gd")
const TIMED_STATIONS := {
	BrackenParcel.STATION: BrackenParcel,
	BramsPurse.STATION: BramsPurse,
	"novel_boots_and_supper_1": preload("res://scripts/views/novel/bera_at_nessas.gd"),
	KitchenWater.WATER: KitchenWater, KitchenWater.HOURS: KitchenWater,
	SpoonCarving.STATION: SpoonCarving,
	FlourSlate.STATION: FlourSlate,
	KitchenChest.KEY: KitchenChest, KitchenChest.HINGE: KitchenChest, KitchenChest.COMPARE: KitchenChest,
	MiraWindowWash.STATION: MiraWindowWash, FlourStoreWindow.STATION: FlourStoreWindow,
	SouthYardBench.STATION: SouthYardBench, MillWageMarks.COUNT: MillWageMarks,
	NorthCupboard.STATION: NorthCupboard, NorthDrainClearance.STATION: NorthDrainClearance
}
var station_work
const CabbageUnload = preload("res://scripts/views/novel/gate_cabbage_unload.gd")
var cabbage_unload: CabbageUnload
const GateCart = preload("res://scripts/builders/novel/greyfen_gate_cart.gd")
const RestingPack = preload("res://scripts/views/novel/kael_pack_at_work.gd")
const PALM_EXAMINATION_SCRIPT := "res://scripts/views/novel/mira_examines_kael.gd"
const PIN_DEMONSTRATION_SCRIPT := "res://scripts/views/tor_reads_the_bent_pin.gd"
const BERAS_GAME_SCRIPT := "res://scripts/views/novel/bera_takes_the_beans.gd"
const MUDDY_BOOT_SCRIPT := "res://scripts/views/novel/nessa_sees_the_mud.gd"
const PELLS_CUP_SCRIPT := "res://scripts/views/novel/pell_drinks_half.gd"
const SHRINE_PATIENT_SCRIPT := "res://scripts/views/novel/anwens_first_patient.gd"
const VALE_CUFF_SCRIPT := "res://scripts/views/novel/vale_shows_her_cuff.gd"
const RoadBoots = preload("res://scripts/views/kaels_damp_road_boots.gd")
const Dressing = preload("res://scripts/views/kael_mira_dressing.gd")
var dressed_player: WeakRef
var dressing_stage := -1
var gate_hub_work: GateCart
var cart_pack: RestingPack
const HelmSketchWork = preload("res://scripts/views/novel/helm_sketch_work.gd")
const CoveredStepRehearsal = preload("res://scripts/views/novel/covered_step_rehearsal.gd")
var pan_rehearsal: CoveredStepRehearsal
var helm_sketch_work: HelmSketchWork
var manual_work: Node
var elapsed := 0.0
var work_start := Vector3.ZERO
var refresh_queued := false
var pinned_entry: Dictionary = {}
var board_turn: Dictionary = {}
var alarm_area: Node3D
const ALARM_REST := 1.0
var alarm_count := 0
var alarm_silence := 0.0

static func current(host: Node) -> Node:
	if not is_instance_valid(host.zone_root): return null
	return host.zone_root.get_node_or_null("StoryActivities/" + LAYER)

static func install(director: Node) -> void:
	var host: Node = preload("res://scripts/core/zone_owner.gd").resolve(director.host)
	if director.get_parent() != host.zone_root: return
	if host.story_state.get_flag("novel_edition", 0) != 1:
		if is_instance_valid(host.player) and is_instance_valid(host.player.visual_root):
			Dressing.set_stage(host.player.visual_root, 0)
			RoadBoots.wear(host.player.visual_root, false, host.player)
		return
	var layer: Node = director.get_node_or_null(LAYER)
	if layer == null:
		layer = load("res://scripts/views/novel/novel_scenes.gd").new()
		layer.name = LAYER
		layer.owner_director = director
		layer.game = host
		layer.zone = director.zone
		director.add_child(layer)
		director.host.story_state.changed.connect(layer.schedule_refresh)
		director.host.quests.changed.connect(layer.schedule_refresh)
	layer.refresh()

static func _book(act: int) -> Array:
	if not books.has(act):
		var path := "res://data/novel/act_%d.json" % act
		if not FileAccess.file_exists(path): return []
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary or parsed.get("version") != 1 or not parsed.get("scenes") is Array:
			push_error("Unreadable narrative act: " + path)
			return []
		if act == 1:
			for scene: Dictionary in parsed.scenes:
				if scene.id == "two_pass":
					for beat: Dictionary in scene.beats:
						beat.merge(preload("res://scripts/core/novel/road_account.gd").WITNESS_BEATS.get(beat.actor, {}), true)
		books[act] = parsed.scenes
	return books[act]

const Account = preload("res://scripts/core/novel/chapter_account.gd")

static func journal_stories(state: Node, quests: Node) -> Array[Dictionary]:
	return Account.journal_stories(state,quests,[_book(1),_book(2),_book(3),_book(4)])

static func route(state: Node, objective: String, quests: Node = null, sector: String = "") -> Dictionary:
	if state == null or not objective.begins_with("novel_"): return {}
	var id := objective.trim_prefix("novel_")
	for act in range(1,5):
		for scene: Dictionary in _book(act):
			if str(scene.id) != id: continue
			var index := int(state.get_flag("novel_step_"+id,0))
			if index < 0 or index >= scene.beats.size(): return {}
			var beat := resolve_beat(scene.beats[index],state,quests,id,sector)
			return {"destination_zone":beat.zone,"destination_name":preload("res://scripts/story_route_catalog.gd").zone_name(str(beat.zone)),"next_action":beat.prompt,"purpose":Account.purpose(scene),"target_ids":[beat.get("host_target",beat.get("actor","novel_"+id+"_"+str(index)))],"route_hint":str(beat.get("place",scene.title)),"pinpoint":true}
	return {}

## Return directions come from the same beat that can be performed in the world.
static func optional_visits(state: Node, quests: Node, sector: String) -> Array[Dictionary]:
	var visits: Array[Dictionary] = []
	if state == null or state.get_flag("novel_edition", 0) != 1: return visits
	var started := {}
	var flags: Dictionary = state.flags
	for flag: String in flags:
		if not flag.begins_with("novel_step_"): continue
		var raw_step: Variant = flags[flag]
		if typeof(raw_step) not in [TYPE_FLOAT, TYPE_INT] or int(raw_step) <= 0: continue
		var id := flag.trim_prefix("novel_step_")
		if flags.get("novel_done_" + id, false): continue
		# These have their own work journal or a tracked campaign objective.
		if id in Edition.SEPARATE_ROUTES or not Edition.owning_quest(id).is_empty(): continue
		started[id] = int(raw_step)
	if started.is_empty(): return visits
	for act in range(1, 5):
		for scene: Dictionary in _book(act):
			if not started.has(scene.id): continue
			var entry := _visit_entry(scene, started[scene.id], state, quests, sector)
			started.erase(scene.id)
			if not entry.is_empty(): visits.append(entry)
		if started.is_empty(): break
	return visits

static func _visit_entry(scene: Dictionary, index: int, state: Node, quests: Node, sector: String, published: Node3D = null) -> Dictionary:
	if index <= 0 or index >= scene.beats.size() or not matches_rule(scene.get("when", {}), state, quests): return {}
	var beat := resolve_beat(scene.beats[index], state, quests, str(scene.id), sector, published)
	if not matches_rule(beat.get("when", {}), state, quests): return {}
	var destination := str(beat.zone)
	var place := preload("res://scripts/story_route_catalog.gd").zone_name(destination)
	var subject := str(beat.get("speaker", "")) if beat.has("actor") else str(beat.get("place", ""))
	var target := str(beat.get("host_target", beat.get("actor", "novel_%s_%d" % [scene.id, index])))
	var action := str(beat.prompt)
	var where := str(beat.get("visit_bearing", place if subject.is_empty() or subject == place else subject + " · " + place))
	var labels := {}
	labels[target] = "The work site" if subject.is_empty() else subject
	return {"id":"visit:" + str(scene.id), "title":str(scene.title), "status":"underway", "zone":destination,
		"destination_zone":destination, "target_ids":[target], "target_labels":labels,
		"body":where + "\n" + action.trim_suffix(".") + ".", "action":action, "route_hint":where}

static func history_for_evidence(state: Node, journal_id: String, links: Dictionary) -> String:
	if state == null or links.is_empty() or not journal_id.begins_with("evidence:novel:"): return ""
	var record_id := journal_id.trim_prefix("evidence:")
	var record: Dictionary = state.evidence.get(record_id, {})
	if record.is_empty(): return ""
	if record.has("source_visit"):
		return str(links.get("visit:" + str(record.source_visit), ""))
	# Earlier saves kept the item but omitted its source chapter. Only link a
	# performed beat when its own evidence ID identifies an unambiguous visit.
	var item := record_id.trim_prefix("novel:")
	var found := ""
	var flags: Dictionary = state.flags
	for act in range(1, 5):
		for scene: Dictionary in _book(act):
			var completed := mini(int(flags.get("novel_step_" + str(scene.id), 0)), scene.beats.size())
			for index in completed:
				if not _records_item(scene.beats[index], item): continue
				var visit := "visit:" + str(scene.id)
				if not found.is_empty() and found != visit: return ""
				found = visit
				break
	return str(links.get(found, ""))

static func _records_item(row: Dictionary, item: String) -> bool:
	if row.get("evidence", {}).get("id") == item: return true
	for branch: String in ["variants", "choices"]:
		for option: Dictionary in row.get(branch, []):
			if _records_item(option, item): return true
	return false

func schedule_refresh() -> void:
	if refresh_queued: return
	refresh_queued = true
	call_deferred("refresh")

func refresh() -> void:
	refresh_queued = false
	if not is_inside_tree() or owner_director.get_parent() != game.zone_root: return
	turns.clear()
	pinned_entry = {}
	var pin := preload("res://scripts/models/novel_visit_pin.gd").current(game.story_state)
	var visit_id := str(pin.get("id", "")).trim_prefix("visit:")
	var active: Dictionary = {}
	_refresh_burden()
	_refresh_dressing()
	if zone == "wychwood": BramsPurse.dress_body(BramsPurse.roadside(game.zone_root), game.story_state)
	if zone == "lantern_reach": PageKeys.recollection(BERAS_GAME_SCRIPT).leave_plank(game)
	if zone == "greyfen":
		preload("res://scripts/views/anwen_working_hands.gd").project(game)
		BramsPurse.shrine_table(game)
		preload("res://scripts/views/novel/toma_at_the_latch.gd").project(game)
		preload("res://scripts/views/novel/pell_at_the_fold_window.gd").project(game)
	for act in range(1, 5):
		for scene: Dictionary in _book(act):
			if zone == "bandit_road" and scene.id == "west_relief" and _allows(scene.get("when", {})):
				WestPost.place(game, scene.beats[0])
			if scene.id == visit_id and visit_id not in Edition.SEPARATE_ROUTES and Edition.owning_quest(visit_id).is_empty():
				var step := int(game.story_state.get_flag("novel_step_" + visit_id, 0))
				if not game.story_state.get_flag("novel_done_" + visit_id, false):
					pinned_entry = _visit_entry(scene, step, game.story_state, game.quests, zone, game.zone_root)
			if zone == "greyfen" and scene.id == "boots_and_supper" and BerasQuestion.waiting(game):
				var pot := _station("boots_and_supper", 1, scene.beats[1], str(scene.title))
				if BerasQuestion.with_her_things(pot): active[pot] = true
				continue
			if zone == "greyfen" and scene.id == FlourLodging.SCENE and FlourLodging.offered(game.story_state):
				var shutter := resolve_beat(scene.beats[1], game.story_state, game.quests, FlourLodging.SCENE, zone)
				var door := _station(FlourLodging.SCENE, 1, shutter, str(scene.title))
				active[door] = true
				door.state_label = "Use the room above the flour store"
				if not FlourLodging.settled(game.story_state) and _allows(scene.get("when", {})) and _allows(shutter.get("when", {})):
					turns[FlourLodging.SCENE] = {"scene":scene, "index":1, "beat":shutter}
					door.state_label = "Set the shutter or use the room"
				continue
			if zone == "hearthward" and scene.id == "first_tenant" and Tenant.earned(game.story_state):
				var corner := _station("first_tenant", 0, scene.beats[0], str(scene.title))
				active[corner] = Tenant.project(self, corner, true)
				if int(game.story_state.get_flag("novel_step_first_tenant", 0)) == 0: continue
			if str(scene.id).begins_with("spring_") and preload("res://scripts/campaign_revision.gd").current_cut(game.story_state) and not game.story_state.get_flag("aftermath_walk_completed", false):
				continue
			var quest := Edition.owning_quest(scene.id)
			if not quest.is_empty() and not game.quests.is_active(quest): continue
			var index := int(game.story_state.get_flag("novel_step_" + str(scene.id), 0))
			if index < 0 or index >= scene.beats.size(): continue
			var beat := resolve_beat(scene.beats[index],game.story_state,game.quests,scene.id,zone,game.zone_root)
			if beat.zone != zone or not _allows(scene.get("when", {})) or not _allows(beat.get("when", {})): continue
			var key := str(scene.id)
			turns[key] = {"scene":scene, "index":index, "beat":beat}
			if beat.has("actor"): continue
			var station := _station(key, index, beat)
			if key == "first_tenant" and index == 0: Tenant.project(self, station, false)
			active[station] = true
	preload("res://scripts/builders/novel/working_places.gd").project(self, zone, game.story_state, turns.has("alarm_test"))
	for area: Node3D in stations.values():
		var shown := active.has(area)
		if not shown and area.get("interaction_id") == Tenant.STATION:
			var resident := area.get_node_or_null(Tenant.RESIDENT_PATH) as Tenant
			if resident != null and is_instance_valid(resident.body): resident.cover()
		var enabled := bool(active.get(area, false))
		if area.visible == shown and area.is_interaction_enabled() == enabled: continue
		area.visible = shown
		area.set_interaction_enabled(enabled)
		if not enabled: game._remove_interaction_candidate(area)
	if zone == "greyfen":
		FlourStoreWindow.project(self)
		MiraWindowWash.project(self)
		preload("res://scripts/views/novel/miras_floured_collar.gd").project(self)
		GateCart.project(self)
		CabbageUnload.project_result(self)
		preload("res://scripts/views/novel/rook_at_the_bakehouse.gd").project(self)
	game.interaction_focus_dirty = true
	preload("res://scripts/views/novel/grain_lane_queue.gd").project(self)
	preload("res://scripts/views/novel/field_performances.gd").project(self)
	preload("res://scripts/views/novel/west_bank_encounter.gd").project(self)
	if zone == "hearthward":
		LocumRoster.project(self)
		SpoonCarving.project(self)
		FlourSlate.project(self)
		load("res://scripts/builders/novel/returned_listening_stools.gd").project(game.zone_root, game.story_state)
	if zone == "record_hall":
		KitchenWater.project(self)
		KitchenChest.project(self)
		load("res://scripts/builders/novel/vale_copy_place.gd").project(self)
	if zone == "old_mill":
		SouthYardBench.project(self)
		MillWageMarks.project(self)
	if zone == "vargan_court": NorthDrainClearance.project(self)
	if zone == "bandit_road": load("res://scripts/builders/novel/levy_outward_cart.gd").project(self)

static func resolve_beat(base: Dictionary, state: Node, quests: Node, scene_id: String = "", sector: String = "", source_zone: Node3D = null) -> Dictionary:
	if scene_id == "brush_and_button" and base.get("object") == "linen" and sector == "wychwood" and source_zone != null:
		var pocket := BramsPurse.near_bram(source_zone)
		return base.merged({"at":[pocket.x,pocket.y]}, true)
	if scene_id in StewardVisit.VISITS and base.get("zone") == StewardVisit.APPROACH and base.get("actor") == StewardVisit.STEWARD:
		return StewardVisit.resolve(base, state, sector, source_zone)
	# Fresh journeys walk to Greyfen’s cemetery court. A save in the former
	# standalone sector keeps its original grave, model and receipt.
	if scene_id == "two_doors" and base.has("door_slot") and sector != "cemetery":
		var doors: Array = preload("res://scripts/builders/novel/working_places.gd").COURT_DOORS
		return base.merged({"zone":"greyfen", "at":doors[int(base.door_slot)], "place":"Greyfen cemetery"}, true)
	if scene_id == "willow_frame" and base.zone == "cemetery" and sector != "cemetery":
		return base.merged({"zone":"greyfen", "at":preload("res://scripts/cemetery_staging.gd").WILLOW_FAMILY_GRAVES, "place":"Greyfen cemetery"}, true)
	if scene_id == "graves_in_spring" and base.zone == "cemetery" and sector != "cemetery":
		const GraveSites = preload("res://scripts/cemetery_staging.gd")
		var original: Array = base.at
		var at := [
			original[0] - GraveSites.STANDALONE_FAMILY_GRAVES[0] + GraveSites.WILLOW_FAMILY_GRAVES[0],
			original[1] - GraveSites.STANDALONE_FAMILY_GRAVES[1] + GraveSites.WILLOW_FAMILY_GRAVES[1]
		]
		return base.merged({"zone":"greyfen", "at":at, "place":"Greyfen cemetery"}, true)
	if scene_id == "above_the_flour" and base.has("quiet_result") and FlourStoreWindow.bell_is_quiet(state):
		return base.merged({"result":base.quiet_result}, true)
	for variant: Dictionary in base.get("variants",[]):
		if matches_rule(variant.get("when",{}),state,quests):
			var resolved := base.merged(variant,true)
			resolved["when"] = base.get("when",{})
			return resolved
	return base

func _allows(rule: Dictionary) -> bool:
	return matches_rule(rule,game.story_state,game.quests)

static func matches_rule(rule: Dictionary, state: Node, quests: Node) -> bool:
	if rule.get("before_covenant",false) and str(state.get_flag("final_covenant","")) != "": return false
	if rule.has("stayed_home") and str(rule.stayed_home) in state.get_flag("open_road_named_roster",[]): return false
	var q := str(rule.get("quest",""))
	if q != "" and (quests == null or not (quests.is_active(q) or quests.is_completed(q))): return false
	for closed: String in rule.get("before", []):
		if quests == null or quests.is_completed(closed): return false
	for id: String in rule.get("complete", []):
		if quests == null or not quests.is_completed(id): return false
	for pair: Array in rule.get("objectives", []):
		if quests == null or not quests.is_objective_done(str(pair[0]), str(pair[1])): return false
	for key: String in rule.get("flags", {}):
		if state.get_flag(key, null) != rule.flags[key]: return false
	for key: String in rule.get("unless", {}):
		if state.get_flag(key, null) == rule.unless[key]: return false
	return true

func _station(key: String, index: int, beat: Dictionary, scene_title: String = "") -> Node3D:
	var title := scene_title if not scene_title.is_empty() else str(turns[key].scene.title)
	var id := "novel_" + key + "_" + str(index)
	if stations.has(id):
		var existing: Node3D = stations[id]
		if id == CabbageUnload.STATION and cabbage_unload == null: CabbageUnload.dress(self, existing)
		existing.state_label = _alarm_caption() if alarm_count > 0 and existing == alarm_area else str(beat.prompt)
		existing.display_name = str(beat.get("place", title))
		return existing
	var ground := Vector3(beat.at[0], 0, beat.at[1])
	owner_director._point(game.zone_root, id, str(beat.prompt), ground, "", Color.WHITE)
	var area := game.zone_root.find_child(id, true, false) as Node3D
	area.state_label = str(beat.prompt)
	area.display_name = str(beat.get("place", title))
	area.add_to_group("novel_scene")
	var prop: Node3D
	if id == BrackenParcel.STATION:
		prop = BrackenParcel.dress(area)
	elif id == CabbageUnload.STATION:
		prop = CabbageUnload.dress(self, area)
	elif id == BramsPurse.STATION:
		BramsPurse.dress_body(BramsPurse.roadside(game.zone_root), game.story_state)
	elif id == WestPost.STATION:
		WestPost.place(game, beat)
	elif key == "under_the_bracket" and index == 0:
		prop = Node3D.new()
		prop.name = "Workpiece"
		area.add_child(prop)
		var board := preload("res://scripts/views/novel/helm_sketch_insert.gd").mount(prop)
		if board == null:
			prop.name = "RetiringSketch"
			prop.queue_free()
			prop = Tableau.dress(area, "copy")
	elif id not in [KitchenWater.WATER, KitchenWater.HOURS, LocumRoster.STATION, SpoonCarving.STATION, FlourSlate.STATION, SouthYardBench.STATION, NorthCupboard.STATION, NorthCupboard.DRAIN, KitchenChest.WEEKLY, KitchenChest.KEY, KitchenChest.HINGE, KitchenChest.COMPARE]:
		prop = Tableau.dress(area, str(beat.get("object","")), float(beat.get("height",0)))
	if beat.get("object","") == "bow_rack": preload("res://scripts/views/novel/bow_custody.gd").hang_spare(prop,game.player)
	if id == "novel_boots_and_supper_1":
		preload("res://scripts/views/novel/bera_at_nessas.gd").stand_at(area)
	stations[id] = area
	return area

func _actor_id(area: Node3D) -> String:
	var identity := str(area.get("interaction_id"))
	if identity in ["merrow", "steward_merrow", "vargan_gate_guard"] and StewardVisit.local_speaker(game.zone_root) == area: return StewardVisit.STEWARD
	return "saga_nera" if identity=="saga_maren" else identity

func invitations(area: Node3D, content: Dictionary) -> void:
	var resumed: Array[Dictionary] = []
	var fresh: Array[Dictionary] = []
	var actor := _actor_id(area)
	if zone == StewardVisit.APPROACH and actor == StewardVisit.STEWARD and StewardVisit.local_speaker(game.zone_root) == area:
		# A restored/streamed resident may become available after the first field refresh.
		refresh()
	for key: String in turns:
		var turn: Dictionary = turns[key]
		if str(turn.beat.get("actor", "")) != actor: continue
		var invitation := {"type":"novel_visit","record_in_history":false,"label":turn.beat.prompt,"id":key,"index":turn.index,"source":area.get_instance_id()}
		if key == "hart_invitation":
			content.actions.push_front(invitation)
		elif int(turn.index) > 0:
			resumed.append(invitation)
		else:
			fresh.append(invitation)
	content.actions.append_array(resumed)
	content.actions.append_array(fresh)
	if actor == "rook" and RookLoaf.offered(game, area):
		content.actions.append({"type":RookLoaf.ASK,"label":"Ask about the loaf for the north road","source":area.get_instance_id(),"record_in_history":false})
	if actor=="mira" and PageKeys.recollection(PALM_EXAMINATION_SCRIPT).offered(game,area):
		content.actions.append({"type":PageKeys.PALM_EXAMINATION_ACTION,"label":PageKeys.recollection(PALM_EXAMINATION_SCRIPT).LABEL,"record_in_history":false,"source":area.get_instance_id()})
	if actor == "blacksmith_tor" and PageKeys.recollection(PIN_DEMONSTRATION_SCRIPT).offered(game, area):
		content.actions.append({"type":PageKeys.PIN_DEMONSTRATION_ACTION,"label":"Show me the crack in the pin again","record_in_history":false,"source":area.get_instance_id()})
	if actor == "saga_nessa" and zone == "lantern_reach" and PageKeys.recollection(BERAS_GAME_SCRIPT).can_recall(game.story_state):
		content.actions.append({"type":PageKeys.BERAS_GAME_ACTION,"label":"Remember Bera’s winning move","record_in_history":false,"source":area.get_instance_id()})
	if actor == "saga_nessa" and PageKeys.recollection(MUDDY_BOOT_SCRIPT).at_kitchen(game, area):
		content.actions.push_front({"type":PageKeys.MUDDY_BOOT_ACTION, "label":PageKeys.recollection(MUDDY_BOOT_SCRIPT).LABEL, "record_in_history":false, "source":area.get_instance_id()})
	if actor == "farmer_toma" and zone == "greyfen" and PageKeys.recollection(PELLS_CUP_SCRIPT).can_remember(game.story_state):
		content.actions.append({"type":PageKeys.PELLS_CUP_ACTION,"label":"Remember how Pell took her medicine","record_in_history":false,"source":area.get_instance_id()})
	if actor == "sister_anwen" and zone == "greyfen" and PageKeys.recollection(SHRINE_PATIENT_SCRIPT).can_remember(game, area):
		content.actions.append({"type":PageKeys.SHRINE_PATIENT_ACTION, "label":PageKeys.recollection(SHRINE_PATIENT_SCRIPT).LABEL, "record_in_history":false, "source":area.get_instance_id()})
	if actor == "vargan_record_keeper" and zone == "record_hall" and PageKeys.recollection(VALE_CUFF_SCRIPT).can_revisit(game, area):
		content.actions.append({"type":PageKeys.VALE_CUFF_ACTION, "label":PageKeys.recollection(VALE_CUFF_SCRIPT).LABEL, "record_in_history":false, "source":area.get_instance_id()})

func _valid(key: String, index: int, area: Node3D) -> bool:
	if not is_instance_valid(area) or area.is_queued_for_deletion() or not is_instance_valid(game.player) or not turns.has(key): return false
	if not game.player.can_control or game.player.transition_locked or game.player.health_component.dead: return false
	if game.zone_load_request_pending or not game.pending_player_restore.is_empty() or game._journey_load_pending(): return false
	var turn: Dictionary = turns[key]
	if game.zone_transition_pending or game.current_zone_id != zone or owner_director.get_parent() != game.zone_root or not game.zone_root.is_ancestor_of(area): return false
	var required := Edition.owning_quest(key)
	if not required.is_empty() and not game.quests.is_active(required): return false
	if not area.is_visible_in_tree() or not area.is_interaction_enabled() or game.player.global_position.distance_to(area.global_position) > 3.6 or game._story_has_active_combat(): return false
	if index != int(game.story_state.get_flag("novel_step_"+key,0)) or index != turn.index or not _allows(turn.scene.get("when", {})) or not _allows(turn.beat.get("when", {})): return false
	if resolve_beat(turn.scene.beats[index],game.story_state,game.quests,key,zone,game.zone_root) != turn.beat: return false
	if turn.beat.has("actor"): return _actor_id(area) == str(turn.beat.actor)
	return stations.get("novel_%s_%d"%[key,index]) == area

static func use_station(host: Node, area: Node3D) -> void:
	var layer := current(host)
	if layer == null: return
	if area.get("interaction_id") == BerasQuestion.STATION and host.story_state.get_flag("novel_done_boots_and_supper", false) == true:
		BerasQuestion.listen(layer, area)
		return
	if area.get("interaction_id") == FlourLodging.STATION:
		if not FlourLodging.offered(host.story_state) or layer.stations.get(FlourLodging.STATION) != area or not area.is_interaction_enabled(): return
		if not layer.pending.is_empty() or layer.get_node_or_null("CinematicDirection") != null or not is_instance_valid(host.player) or not host.player.can_control or host.player.transition_locked: return
		var shutter: Dictionary = {}
		if layer._valid(FlourLodging.SCENE, 1, area):
			var turn: Dictionary = layer.turns[FlourLodging.SCENE]
			shutter = {"type":"novel_visit", "id":FlourLodging.SCENE, "index":1, "source":area.get_instance_id(),
				"label":str(turn.beat.prompt), "record_in_history":false}
		layer.owner_director._open_rest(FlourLodging.STATION, shutter)
		return
	if area.get("interaction_id") == Tenant.STATION and Tenant.earned(host.story_state):
		Tenant.look(layer, area)
		return
	for key: String in layer.turns:
		var index := int(layer.turns[key].index)
		if layer.stations.get("novel_%s_%d"%[key,index]) == area:
			layer.activate(key,index,area)
			return

static func choose(host: Node, action: Dictionary) -> void:
	var layer := current(host)
	if str(action.type)==PageKeys.PALM_EXAMINATION_ACTION:
		var source := instance_from_id(int(action.source)) as Node3D
		host._resume_game()
		Callable(PageKeys.recollection(PALM_EXAMINATION_SCRIPT), "show_palm").call_deferred(layer,host,source)
	elif str(action.type) == PageKeys.PIN_DEMONSTRATION_ACTION:
		var source := instance_from_id(int(action.get("source", 0))) as Node3D
		host._resume_game()
		Callable(PageKeys.recollection(PIN_DEMONSTRATION_SCRIPT), "revisit").call_deferred(layer, host, source)
	elif str(action.type) == PageKeys.MUDDY_BOOT_ACTION:
		var source := instance_from_id(int(action.get("source", 0))) as Node3D
		host._resume_game()
		Callable(PageKeys.recollection(MUDDY_BOOT_SCRIPT), "look").call_deferred(layer, host, source)
	elif str(action.type) == PageKeys.BERAS_GAME_ACTION:
		var source := instance_from_id(int(action.get("source", 0))) as Node3D
		host._resume_game()
		_revisit_bera.call_deferred(layer, host, source)
	elif str(action.type) == PageKeys.PELLS_CUP_ACTION:
		var source := instance_from_id(int(action.get("source", 0))) as Node3D
		host._resume_game()
		Callable(PageKeys.recollection(PELLS_CUP_SCRIPT), "remember").call_deferred(layer, host, source)
	elif str(action.type) == PageKeys.SHRINE_PATIENT_ACTION:
		var source := instance_from_id(int(action.get("source", 0))) as Node3D
		host._resume_game()
		Callable(PageKeys.recollection(SHRINE_PATIENT_SCRIPT), "remember").call_deferred(layer, host, source)
	elif str(action.type) == PageKeys.VALE_CUFF_ACTION:
		var source := instance_from_id(int(action.get("source", 0))) as Node3D
		host._resume_game()
		Callable(PageKeys.recollection(VALE_CUFF_SCRIPT), "revisit").call_deferred(layer, host, source)
	elif str(action.type)=="novel_visit":
		host._resume_game()
		if layer != null: layer.activate(str(action.id),int(action.index),instance_from_id(int(action.source)) as Node3D)
	elif layer != null: layer.reply(action)
	else: host._resume_game()

static func _revisit_bera(layer: Node, host: Node, source: Node3D) -> void:
	if not is_instance_valid(source) or not is_instance_valid(layer):
		return
	var packs: Node = host.runtime_packs
	if packs != null and packs.needs_story_pack("novel_greyfen_bera"):
		host.hud.toast("Downloading Bera’s scene…")
		if not await packs.ensure_story_pack("novel_greyfen_bera", func() -> bool:
			return is_instance_valid(source) and source.is_inside_tree() and is_instance_valid(layer) and host.input_router.is_gameplay_context()
		):
			return
	PageKeys.recollection(BERAS_GAME_SCRIPT).revisit(layer, host, source)

const VISIT_ART := {
	"gate_hub": "novel_greyfen_square",
	"chain_wedge": "novel_greyfen_tor",
	"boots_and_supper": "novel_greyfen_bera",
	"three_marks_after_supper": "novel_greyfen_bera",
	"mira_basin": "novel_greyfen_pell",
	"pell_drawing": "novel_greyfen_pell",
	"blanket_count": "novel_greyfen_passenger",
}

var _visit_art_waiting := false

func activate(key: String, index: int, area: Node3D) -> void:
	if not _valid(key,index,area) or not pending.is_empty() or get_node_or_null("CinematicDirection") != null: return
	if _visit_art_waiting:
		return
	var pack := str(VISIT_ART.get(key, ""))
	var packs: Node = game.runtime_packs
	if packs != null and packs.needs_story_pack(pack):
		_visit_art_waiting = true
		game.hud.toast("Downloading this scene…")
		var source_ref: WeakRef = weakref(area)
		var ready: bool = await packs.ensure_story_pack(pack, func() -> bool:
			var target := source_ref.get_ref() as Node3D
			return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(target) and game.input_router.is_gameplay_context() and not game.get_tree().paused and _valid(key, index, target)
		)
		_visit_art_waiting = false
		if not is_instance_valid(area) or not is_inside_tree() or not _valid(key, index, area) or not pending.is_empty() or not game.input_router.is_gameplay_context() or game.get_tree().paused:
			return
		if not ready:
			game.hud.toast("This scene could not download. Use it again to retry.")
			return
	if alarm_count > 0 and area != alarm_area: _clear_alarm()
	generation += 1
	_result_pages.dismiss(self)
	var source: WeakRef = weakref(area)
	var scene_title := str(turns[key].scene.title)
	if not Direction.play(self, key, index, "before", area, _activate_after.bind(key, index, source), scene_title):
		_activate_after(key, index, source)

func _activate_after(key: String, index: int, source: WeakRef) -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(game) or game.get_tree().paused or not game.input_router.is_gameplay_context(): return
	var area := source.get_ref() as Node3D
	if not _valid(key,index,area) or not pending.is_empty(): return
	var beat: Dictionary = turns[key].beat
	var choices: Array = beat.get("choices", [])
	if beat.get("mechanic","") == "alarm":
		_strike(key,index,area)
		return
	if beat.has("actor") or not choices.is_empty():
		var actions: Array[Dictionary] = []
		var offered: Array = []
		for option: Dictionary in choices:
			if _allows(option.get("when",{})): offered.append(option)
		if choices.is_empty(): offered.append({"label":beat.get("reply","Listen"),"result":beat.get("result","")})
		for i in offered.size():
			var reply_action := {"type":"novel_reply","label":offered[i].label,"index":i,"generation":generation,"record_in_history":false}
			var model := preload("res://scripts/story_choice_presenter.gd").describe_novel_option(key, index, offered[i])
			if not model.is_empty():
				reply_action["decision_model"] = model
			actions.append(reply_action)
		actions.append({"type":"close","label":"Leave it for now","record_in_history":false})
		var page := PageKeys.build(turns[key].scene, index, beat, _actor_id(area))
		var content := {"name":turns[key].scene.title,"pages":[page],"actions":actions}
		if beat.has("actor") and page.speaker_id == beat.actor:
			game._stage_dialogue_moment(area)
			preload("res://scripts/story_performance.gd").begin(area,game.player,content,game.story_state)
			if key == "counterpart" and index == 1:
				load("res://scripts/views/novel/merrow_at_the_warrant.gd").bind_page(game, area, page)
			if key == "hart_invitation":
				load("res://scripts/views/novel/hart_on_the_road.gd").bind_page(game, area, page, true)
			if key == "two_pass":
				load("res://scripts/views/novel/cart_witness_prop.gd").prepare(page,area,index,game.hud)
				if index == 0: load("res://scripts/views/novel/tor_at_the_wire.gd").bind_first(game, area, page)
		game.get_tree().paused = true
		game.audio.set_game_paused(true)
		game.hud.show_dialogue(content)
		menu = {"key":key,"index":index,"area":weakref(area),"options":offered,"view":game.hud._dialogue_view_generation}
	else:
		_begin_work(key,index,area,{})

func reply(action: Dictionary) -> void:
	var selected := int(action.get("index",-1))
	if menu.is_empty() or int(action.get("generation",-1)) != generation or game.hud.dialogue_layer.visible or game.hud._dialogue_view_generation != int(menu.view)+1: return
	var request := menu
	menu = {}
	game._resume_game()
	if selected < 0 or selected >= request.options.size(): return
	var area: Node3D = request.area.get_ref()
	var option: Dictionary = request.options[selected]
	if _valid(request.key,request.index,area) and _allows(option.get("when",{})):
		_begin_work(request.key,request.index,area,option)

func _refresh_dressing() -> void:
	if not is_instance_valid(game.player): return
	var visual := game.player.visual_root as Node3D
	if not is_instance_valid(visual): return
	var early_road: bool = (zone in ["greyfen", "wychwood"]
		and not game.quests.is_completed("main_road_of_crows")
		and not game.quests.is_objective_done("main_road_of_crows", "return_village")
		and not game.story_state.get_flag("novel_done_mira_basin", false)
		and game.story_state.get_flag("novel_season", "") != "spring")
	RoadBoots.wear(visual, early_road, game.player)
	var stage := 0
	if game.story_state.get_flag("novel_done_mira_basin", false) and game.story_state.get_flag("novel_season", "") != "spring":
		stage = 2 if game.story_state.get_flag("novel_done_mira_fresh_linen", false) else 1
	if dressing_stage == stage and dressed_player != null and dressed_player.get_ref() == visual: return
	Dressing.set_stage(visual, stage)
	# A streamed player model can finish attaching after the sector. Let
	# the next refresh pick up the fitted sleeve if it was still missing.
	if stage > 0 and not visual.find_child("KaelForearmDressing", true, false): return
	dressed_player = weakref(visual)
	dressing_stage = stage

func _refresh_burden() -> void:
	if not is_instance_valid(game.player): return
	var kind := ""
	var returning := int(game.story_state.get_flag("novel_step_willow_frame",0))
	if returning in [2,3]: kind = "frame"
	if int(game.story_state.get_flag("novel_step_culvert",0)) == 3: kind = "frame"
	if int(game.story_state.get_flag("novel_step_loaded_ground",0)) == 1: kind = "load"
	if zone=="hearthward" and int(game.story_state.get_flag("novel_step_ordinary_freight",0))==1: kind="bedding"
	var prop := game.player.get_node_or_null("NovelBurden") as Node3D
	if prop != null and prop.is_in_group("novel_burden_"+kind): return
	if prop != null:
		game.player.remove_child(prop)
		prop.queue_free()
	if kind.is_empty(): return
	prop = Tableau.dress(game.player,kind)
	prop.name = "NovelBurden"
	prop.add_to_group("novel_burden_"+kind)
	prop.position = Vector3(-0.43,0.72,0.26)
	prop.rotation.z = -0.08

func _alarm_caption() -> String:
	if alarm_count < 3: return "First group · %d of 3. Strike the pan again." % alarm_count
	if alarm_count == 3:
		return "Three blows. Let the note fade." if alarm_silence < ALARM_REST else "Second group ready. Strike the pan."
	return "Second group · %d of 3. Strike the pan again." % (alarm_count - 3)

func _show_alarm_count() -> void:
	var words := _alarm_caption()
	alarm_area.set("prompt", words)
	alarm_area.set("state_label", words)
	game.interaction_focus_dirty = true
	game.hud.set_guidance_hint(words, 4.5)

func _clear_alarm() -> void:
	if is_instance_valid(alarm_area) and turns.has("alarm_test") and turns.alarm_test.index == 2:
		var prompt := str(turns.alarm_test.beat.prompt)
		alarm_area.set("prompt", prompt)
		alarm_area.set("state_label", prompt)
		game.interaction_focus_dirty = true
	alarm_area = null
	alarm_count = 0
	alarm_silence = 0.0

func _strike(key: String, index: int, area: Node3D) -> void:
	if alarm_count > 0 and alarm_area != area: _clear_alarm()
	if alarm_count > 0 and alarm_silence < 0.23: return
	if alarm_count == 3 and alarm_silence < ALARM_REST:
		_show_alarm_count()
		return
	alarm_area = area
	load("res://scripts/builders/novel/household_alarm_pan.gd").strike(self, area)
	alarm_count += 1
	alarm_silence = 0.0
	if alarm_count < 6:
		_show_alarm_count()
		return
	_clear_alarm()
	_begin_work(key, index, area, {})

func _tick_alarm(delta: float) -> void:
	if not _valid("alarm_test", 2, alarm_area):
		_clear_alarm()
		return
	var waiting := alarm_count == 3 and alarm_silence < ALARM_REST
	alarm_silence += delta
	if waiting and alarm_silence >= ALARM_REST: _show_alarm_count()

func _begin_work(key: String, index: int, area: Node3D, option: Dictionary) -> void:
	var beat: Dictionary = turns[key].beat
	if option.get("play","") == "slate":
		board_turn = {"key":key,"index":index,"area":weakref(area),"option":option}
		if not game.minigames.result.is_connected(_board_result): game.minigames.result.connect(_board_result)
		if not game.minigames.closed.is_connected(_board_closed): game.minigames.closed.connect(_board_closed)
		game.minigames.open_game("tic_tac_toe","vale")
		return
	pending = {"key":key,"index":index,"area":weakref(area),"option":option}
	work_start = game.player.global_position
	elapsed = 0.0
	if beat.has("work_steps"):
		manual_work = load("res://scripts/views/novel/field_work.gd").new()
		add_child(manual_work)
		manual_work.begin(self,area,beat)
		return
	if float(beat.get("seconds",0)) <= 0:
		_finish()
		return
	var work_script: Variant = TIMED_STATIONS.get(str(area.get("interaction_id")))
	if work_script != null: station_work = work_script.begin(self, area)
	if key == "gate_hub" and index == 0: cabbage_unload = CabbageUnload.begin(self, area)
	if key == "gate_hub" and index == 1: gate_hub_work = GateCart.begin(self, area)
	if key == "gate_hub" and (cabbage_unload != null or is_instance_valid(gate_hub_work)):
		cart_pack = RestingPack.beside_cart(game)
	if key == "under_the_bracket" and index == 0:
		var settings = game.input_router.settings_manager
		helm_sketch_work = HelmSketchWork.begin(area, settings != null and bool(settings.settings.get("reduced_motion", false)))
	if game.player.animation_driver != null:
		game.player.animation_driver.trigger_action("story_offer",1.0,0.12,false,float(beat.seconds))
	if key == "alarm_test" and index == 0: pan_rehearsal = CoveredStepRehearsal.begin(self, area)
	var words := CoveredStepRehearsal.CAPTION if pan_rehearsal != null else str(beat.get("working", beat.prompt))
	game.hud.quest_panel.begin_timed_work(self, words)

func _board_closed() -> void:
	board_turn = {}

func _board_result(kind: String, outcome: String) -> void:
	if board_turn.is_empty() or kind != "tic_tac_toe" or game.minigames.opponent_id != "vale" or outcome not in ["win","loss","draw"]: return
	var request := board_turn
	board_turn = {}
	var area: Node3D = request.area.get_ref()
	if not _valid(request.key,request.index,area): return
	pending = request
	_finish()

func _physics_process(delta: float) -> void:
	if alarm_count > 0: _tick_alarm(delta)
	if pending.is_empty(): return
	var area: Node3D = pending.area.get_ref()
	if not _valid(pending.key,pending.index,area) or game.player.global_position.distance_to(work_start) > 0.55:
		cancel()
		return
	if manual_work != null: return
	elapsed += delta
	var beat: Dictionary = turns[pending.key].beat
	var duration := float(beat.get("seconds", 0.0))
	var fraction := clampf(elapsed / maxf(duration, 0.001), 0.0, 1.0)
	game.hud.quest_panel.advance_timed_work(self, fraction)
	if is_instance_valid(station_work): station_work.advance(fraction)
	if cabbage_unload != null: cabbage_unload.advance(fraction)
	if is_instance_valid(gate_hub_work): gate_hub_work.advance(fraction)
	if pan_rehearsal != null: pan_rehearsal.advance(elapsed)
	if helm_sketch_work != null: helm_sketch_work.set_progress(fraction)
	if elapsed >= duration: _finish()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_EXIT_TREE, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if is_instance_valid(manual_work) and is_instance_valid(manual_work.controls) and manual_work.controls.keeps_work_on(what): return
		cancel()

func work_is_current(site: Node3D) -> bool:
	return not pending.is_empty() and not get_tree().paused and _valid(pending.key,pending.index,site)

func cancel() -> void:
	if not pending.is_empty() and is_instance_valid(game) and is_instance_valid(game.hud):
		game.hud.quest_panel.end_timed_work(self)
	if is_instance_valid(station_work): station_work.cancel_work()
	station_work = null
	if cabbage_unload != null:
		cabbage_unload.reset()
		cabbage_unload = null
	if is_instance_valid(gate_hub_work): gate_hub_work.cancel_work()
	gate_hub_work = null
	if is_instance_valid(cart_pack): cart_pack.release()
	cart_pack = null
	if pan_rehearsal != null:
		pan_rehearsal.close()
		pan_rehearsal = null
	if helm_sketch_work != null:
		helm_sketch_work.reset()
		helm_sketch_work = null
	if manual_work != null:
		manual_work.close()
		manual_work = null
	if pending.is_empty(): return
	pending = {}
	if is_instance_valid(game) and is_instance_valid(game.player) and game.player.animation_driver != null and game.player.animation_driver.current_state == "story_offer":
		game.player.animation_driver.stop_action("idle",0.12)

func _finish() -> void:
	var request := pending
	var turn: Dictionary = turns[request.key]
	var beat: Dictionary = turn.beat
	var option: Dictionary = request.option
	var completed_unload := cabbage_unload
	cabbage_unload = null
	var resting_pack := cart_pack
	cart_pack = null
	cancel()
	var state = game.story_state
	var spring: bool = option.get("set",{}).get("novel_season") == "spring" and state.get_flag("novel_season","") != "spring"
	state.begin_change()
	game.quests.begin_change()
	var recorded := Edition.record_step(state,game.quests,turn.scene,beat,option,int(request.index))
	var words := ""
	if recorded:
		words = str(option.get("result",beat.get("result","")))
		if request.key == "bracken_brick" and int(request.index) == 0:
			words = load("res://scripts/views/novel/bracken_warm_brick.gd").result(game, request.area.get_ref(), words)
		Account.remember(state,turn.scene,beat,option,words)
		var decision := preload("res://scripts/story_choice_presenter.gd").describe_novel_option(str(turn.scene.id), int(request.index), option)
		if not decision.is_empty():
			state.record_decision(str(decision.decision_id), {
				"label": "%s · %s" % [turn.scene.title, decision.label], "sets_flags": option.get("set", {})
			})
			game.hud.record_novel_choice(str(turn.scene.title), decision)
		elif option.get("label") is String:
			# Listen is the generic advance when the author supplied no reply.
			# Keep it in the raw History without presenting it as a spoken turn.
			var authored_reply: bool = beat.has("reply") or not beat.get("choices", []).is_empty()
			var reply_source := VisitHistory.source(turn.scene, int(request.index), "reply") if authored_reply else ""
			game.hud.text_history.record("Kael", str(option.label), "question", reply_source)
		if spring: game.day_night.set_time(game.day_night.get_time(),int(game.day_night.day_count)+180)
	game.quests.end_change()
	state.end_change()
	if not recorded:
		if is_instance_valid(resting_pack): resting_pack.release()
		if completed_unload != null: completed_unload.reset()
		return
	if completed_unload != null: completed_unload.leave_at_boot(self)
	game.story_save_pending = true
	game.call_deferred("_persist_story_action")
	refresh()
	if request.key == "boots_and_supper" and int(request.index) == 0:
		load("res://scripts/views/novel/rook_boot_polish.gd").present(game, request.area.get_ref())
	if request.key == "mira_basin" and int(request.index) == 0 and is_instance_valid(game.audio):
		var bowl := MiraWindowWash.settled_bowl(game)
		if is_instance_valid(bowl): game.audio.play_cinematic_detail(bowl, "mira_bowl_set_down", bowl.global_position)
	var receipt := {"key":request.key, "scene":turn.scene, "step":int(request.index) + 1, "action":generation, "flags":state.flags, "hint":game.hud.raw_hint}
	if request.key=="mira_basin" and int(request.index)==1 and PageKeys.recollection(PALM_EXAMINATION_SCRIPT).offered(game,request.area.get_ref()):
		receipt["palm_offer"]=true
	if not Direction.play(self, request.key, request.index, "after", request.area.get_ref(), _show_result.bind(receipt, words), str(turn.scene.title)):
		_show_result(receipt, words)

func _show_result(receipt: Dictionary, words: String) -> void:
	if not _result_is_current(receipt): return
	if game.hud.raw_hint != "" and game.hud.raw_hint != receipt.hint: return
	var next: Dictionary = turns.get(receipt.key, {})
	var prompt := str(next.beat.prompt).trim_suffix(".") + "." if next.get("index", -1) == receipt.step else ""
	if prompt.is_empty() and receipt.key == "boots_and_supper" and int(receipt.step) == 2:
		var pot := stations.get(BerasQuestion.STATION) as Node3D
		if pot != null and pot.is_interaction_enabled() and BerasQuestion.waiting(game):
			prompt = "Bera has her bread and broom. You can speak to her before she goes."
	if prompt.is_empty() and receipt.get("palm_offer",false):
		prompt="Speak to Mira again to show her your right palm."
	if prompt.is_empty():
		var visit := _visit_entry(receipt.scene, int(receipt.step), game.story_state, game.quests, zone)
		if not visit.is_empty() and visit.zone != zone:
			prompt = str(visit.route_hint) + " · " + str(visit.action).trim_suffix(".") + "."
	_result_pages.present(self, game.hud, words, prompt, receipt)

func _result_is_current(receipt: Dictionary) -> bool:
	return result_belongs_to_visit(receipt) and not get_tree().paused and game.input_router.is_gameplay_context() and Direction._safe(game) and not game.hud._gameplay_surface_blocked()

func result_belongs_to_visit(receipt: Dictionary) -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(game): return false
	if not is_instance_valid(game.zone_root) or game.zone_root.is_queued_for_deletion() or owner_director.get_parent() != game.zone_root or game.current_zone_id != zone: return false
	# A restore replaces the flag dictionary even if both saves reached this same beat.
	return receipt.action == generation and is_same(receipt.flags, game.story_state.flags) and int(game.story_state.get_flag("novel_step_" + str(receipt.key), 0)) == receipt.step
