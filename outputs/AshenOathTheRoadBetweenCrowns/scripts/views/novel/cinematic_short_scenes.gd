extends RefCounted

## These are cuts on an existing interaction. A camera never discovers a fact,
## accepts a loan, records a passenger, or speaks for a prospective witness.
const Props = preload("res://scripts/views/novel/cinematic_short_props.gd")
const SPRING := {
	"witness": ["ThumbWear", "The corner has worn through where people turn the public copy.", "A blank claim lies within reach of the next reader."],
	"mercy": ["PacketFold", "The household’s statement stays folded.", "Its keeper writes the access terms on the outside."],
	"duty": ["WatchBowl", "The bowl sits inside the watch line.", "Kael can reach his meal without leaving the post."],
	"ash": ["CleanSeed", "Ash lies in the hollows. Clean seed catches on the ridge.", "Two thin rows have come up."],
	"concord": ["ShiftSlip", "One name is crossed through on the living rota.", "The keeper can go to bed. Kael has this turn."],
	"open_road": ["ChairJoint", "The new peg sits flush against the leg.", "Siv’s father leans back. The chair holds."]
}

static func _shot(subject: String, framing: String, seconds: float, caption: String = "") -> Dictionary:
	var shot := {"subject":subject, "framing":framing, "seconds":seconds, "caption":caption}
	if framing == "insert":
		shot.axis = Vector3.BACK
		shot.distance = 0.45 if subject in ["node:BellMouth", "node:ChairJoint", "node:CleanSeed", "node:ThumbWear"] else 0.62
	if subject in ["node:LandingMark", "node:bera", "node:FerryDeck", "node:siv"]:
		shot.axis = Vector3(0.25, 0.0, 1.0)
		shot.target_height = 1.02 if subject in ["node:bera", "node:siv"] else 0.0
	if subject in ["node:SpringWork", "node:CrewBook", "node:WitnessChair", "node:HalfMeasure", "node:bera", "node:siv", "node:FerryDeck"]:
		shot.include_player = false
	match subject:
		"node:BurialDoors":
			shot.distance = 2.8
			shot.axis = Vector3(0.18, 0, 1)
		"node:HalfMeasure":
			shot.distance = 1.58
			shot.axis = Vector3(-0.24, 0, 1)
		"node:GrainLane", "node:WitnessChair":
			shot.distance = 2.8
			shot.target_height = 0.15 if subject == "node:GrainLane" else 0.62
			shot.axis = Vector3(-0.42, 0, 1)
		"node:LineGrip", "node:ServingLadle":
			shot.distance = 1.12
		"node:SpringWork":
			shot.axis = Vector3(1, 0, -1)
			shot.distance = 2.2
			shot.target_height = 0.50
		"node:CrewBook":
			shot.distance = 1.75
			shot.axis = Vector3(0.23, 0, 1)
	if subject.begins_with("node:witness_"): shot.target_height = 1.38
	return shot

static func resolve(scene_id: String, beat_index: int, phase: String, state: Node) -> Dictionary:
	if state == null or state.get_flag("novel_edition", 0) != 1: return {}
	if scene_id == "vale_splinter" and beat_index == 0:
		return preload("res://scripts/views/novel/vale_shows_her_cuff.gd").passage(state, phase)
	if scene_id == "open_road_ferry":
		return _ferry(beat_index, phase, state)
	if scene_id == "bakery_copy" and beat_index == 0 and phase == "before":
		return preload("res://scripts/views/novel/rook_at_the_bakehouse.gd").passage()
	var step: int = int(state.get_flag("novel_step_" + scene_id, 0))
	if scene_id == "west_relief" and beat_index == 0 and phase == "before" and step == 0:
		return preload("res://scripts/views/novel/west_post_ring.gd").passage()
	if scene_id == "boots_and_supper" and beat_index == 1 and phase == "before" and step == 1:
		return preload("res://scripts/views/novel/bera_at_nessas.gd").passage(state)
	if scene_id == "mira_basin" and beat_index == 0 and phase == "before" and step == 0:
		return preload("res://scripts/views/novel/pell_fever_bed.gd").passage(state)
	if scene_id == "pell_drawing" and beat_index == 0 and phase == "before" and step == 0:
		return preload("res://scripts/views/novel/pell_kitchen_insert.gd").passage(state)
	if scene_id == "weather_paragraph" and beat_index == 1 and phase == "before" and step == 1:
		return preload("res://scripts/views/novel/senn_account_hand.gd").passage(state)
	if scene_id == "weekly_count" and beat_index == 1 and phase == "before" and step == 1:
		if state.get_flag("novel_done_weekly_count", false) or state.has_evidence("novel:refusal_glimpse"): return {}
		return preload("res://scripts/views/novel/weekly_count_insert.gd").passage()
	if scene_id == "levy_inventory" and beat_index == 1 and phase == "before" and step == 1:
		if state.get_flag("novel_levy_listed", false) != false or state.get_flag("novel_done_levy_inventory", false) != false: return {}
		return preload("res://scripts/views/novel/levy_tally_insert.gd").passage()
	if phase != "after" or step != beat_index + 1: return {}
	if scene_id == "loaded_ground" and beat_index == 0:
		return preload("res://scripts/views/novel/bracken_at_the_fork.gd").passage()
	if scene_id == "pell_drawing" and beat_index == 0:
		return preload("res://scripts/views/novel/pell_drinks_half.gd").after_drawing(state)
	if scene_id == "brush_and_button" and beat_index == 0:
		return preload("res://scripts/views/novel/brams_purse_work.gd").passage(state)
	if scene_id == "coast_money" and beat_index == 0:
		return preload("res://scripts/builders/novel/mira_locum_roster.gd").passage()
	if scene_id == "wooden_spoon" and beat_index == 0:
		return preload("res://scripts/views/novel/spoon_carving_work.gd").passage(state)
	if scene_id == "kitchen_water" and beat_index == 1:
		return preload("res://scripts/builders/novel/kitchen_water_stand.gd").passage()
	if scene_id == "cold_hands" and beat_index == 1:
		return preload("res://scripts/builders/novel/rook_flour_slate.gd").passage(state)
	if scene_id == "jem_crumbs" and beat_index == 0:
		return preload("res://scripts/views/novel/first_night_afterword.gd").passage(state)
	if scene_id == "counterpart" and beat_index == 1:
		return preload("res://scripts/views/novel/warrant_counterpart_insert.gd").passage(state)
	if scene_id == "north_drain" and beat_index == 1:
		return preload("res://scripts/views/novel/north_drain_insert.gd").passage(state)
	if scene_id == "north_drain" and beat_index == 2:
		return preload("res://scripts/views/novel/vale_copy_place_insert.gd").passage(state)
	if scene_id == "workers_count" and beat_index == 1:
		return preload("res://scripts/views/novel/mill_wage_count_insert.gd").passage(state)
	if scene_id == "above_the_flour" and beat_index == 1:
		return preload("res://scripts/views/novel/flour_store_window_insert.gd").passage(state)
	if scene_id == "mira_basin" and beat_index == 1:
		return preload("res://scripts/views/novel/mira_basin_stitch.gd").passage(state)
	if scene_id == "mira_fresh_linen" and beat_index == 0:
		return preload("res://scripts/views/novel/mira_checks_the_dressing.gd").passage(state)
	if scene_id == "three_marks_after_supper" and beat_index == 0:
		return preload("res://scripts/views/novel/bera_takes_the_beans.gd").passage(state)
	if scene_id == "under_the_bracket" and beat_index == 0:
		return preload("res://scripts/views/novel/helm_sketch_insert.gd").passage(state)
	if scene_id == "gate_hub" and beat_index == 2:
		return preload("res://scripts/views/tor_reads_the_bent_pin.gd").passage(state)
	if scene_id == "gate_hub" and beat_index == 0:
		return preload("res://scripts/views/novel/siv_checks_her_nail.gd").passage()
	if scene_id == "gate_hub" and beat_index == 1:
		return preload("res://scripts/views/novel/greyfen_gate_hub_insert.gd").passage(state)
	if scene_id == "alarm_test" and beat_index == 2:
		return preload("res://scripts/views/novel/covered_step_pan_insert.gd").passage(state)
	if scene_id == "first_tenant" and beat_index == 0:
		return preload("res://scripts/views/novel/first_tenant_reveal.gd").passage(state)
	if scene_id == "elna_ring" and beat_index == 0:
		return preload("res://scripts/views/novel/elna_ring_insert.gd").passage(state)
	if scene_id == "twenty_nine" and beat_index == 0:
		return preload("res://scripts/views/novel/nera_account_shot.gd").resolve(state)
	if scene_id == "graves_in_spring": return _spring_graves(beat_index, state)
	if scene_id.begins_with("spring_"):
		var route := scene_id.trim_prefix("spring_")
		if beat_index != 2 or not SPRING.has(route) or state.get_flag("novel_spring_route", "") != route or state.get_flag("novel_season", "") != "spring": return {}
		if state.get_flag("final_covenant", "") != route or state.get_flag("final_choice_completed", false) != true or state.get_flag("novel_done_" + scene_id, false) != true: return {}
		var spring: Array = SPRING[route]
		return {"shots":[_shot("node:" + str(spring[0]), "insert", 3.6, spring[1]), _shot("node:SpringWork", "pair", 3.6, spring[2])]}
	match "%s/%d" % [scene_id, beat_index]:
		"short_track/1":
			if state.get_flag("novel_done_short_track", false) != true or not state.has_evidence("novel:small_prints"): return {}
			var trail := _shot("node:SmallHeels", "insert", 3.2, "Small heels, then water.")
			trail.axis = Vector3(-0.52, 0, 1)
			trail.distance = 1.26
			var last := _shot("node:LastHeel", "insert", 3.4, "Kael steps back. The last print stays whole.")
			last.axis = Vector3(-0.40, 0, 1)
			last.distance = 0.63
			return {"shots":[trail, last]}
		"levy_inventory/2":
			if state.get_flag("novel_levy_listed", false) != true or state.get_flag("novel_done_levy_inventory", false) != true: return {}
			return preload("res://scripts/views/novel/barley_handoff.gd").passage()
		"bracken_brick/0":
			return preload("res://scripts/views/novel/bracken_warm_brick.gd").passage()
		"bracken_brick/1":
			if state.get_flag("novel_done_bracken_brick", false) != true: return {}
			var care := _shot("node:BasketByTheRut", "insert", 5.0, "There is heat beneath the blanket and no strap to catch a hind foot.")
			care.axis = Vector3(0.12, 0.0, 1.0)
			care.distance = 1.62
			care.site_arrangement = preload("res://scripts/views/novel/bracken_at_the_basket.gd").new()
			return {"shots":[care]}
		"two_doors/1":
			var latch := _shot("node:DoorLatch", "insert", 2.4, "Bram’s latch has left a print in the soil.")
			var space := _shot("node:BurialDoors", "wide", 4.0, "Beside Sella’s door, the ground stays bare.")
			if not ResourceLoader.exists("res://assets/narrative_props/greyfen/carter_lifts_his_cap.res", "ArrayMesh"):
				return {"shots":[latch, space]}
			var carter := _shot("node:TheCartersCap", "reaction", 3.35, "The carter from the gate takes off his cap. For a moment he holds it out. Then he presses it against his stomach.")
			carter.axis = Vector3(.45, 0., 1.)
			carter.distance = 1.30
			carter.target_height = 0.
			carter.include_player = false
			return {"shots":[latch, carter, space]}
		"chain_wedge/0":
			return preload("res://scripts/views/novel/tor_feeds_the_chain.gd").passage()
		"chain_wedge/1":
			return preload("res://scripts/views/novel/tor_lets_go_of_the_chain.gd").passage() if preload("res://scripts/views/novel/tor_lets_go_of_the_chain.gd").earned(state) else {}
		"chain_wedge/2":
			if not state.get_flag("novel_done_chain_wedge",false): return {}
			return preload("res://scripts/views/novel/tor_sets_out_evins_plant.gd").passage()
		"blanket_count/0":
			return preload("res://scripts/views/novel/passenger_keeps_his_pot.gd").passage()
		"loaned_bell/0":
			var custody: String = str(state.get_flag("novel_bell_custody", ""))
			if custody not in ["loan", "declined"]: return {}
			var closing := "Elna lets the worn leather pass into Kael’s hand." if custody == "loan" else "Elna closes her hand around the leather again."
			return Props.bell_passage(custody, _shot("node:BellMouth", "insert", 3.3, "Cloth lies against the hollow where the clapper hung."), _shot("actor:widow_elna", "reaction", 3.2, closing))
		"loaned_bell/1":
			if state.get_flag("novel_bell_custody","") != "loan" or not state.get_flag("novel_done_loaned_bell",false): return {}
			return preload("res://scripts/views/novel/kael_covers_harls_bell.gd").passage()
		"bell_return/0":
			if state.get_flag("novel_bell_custody", "") != "returned": return {}
			var returned := _shot("node:ReturnedBellHanger", "insert", 3.2, "The worn leather takes the weight. Harl’s bell hangs quiet.")
			returned.axis = Vector3(0.23, 0, 1)
			returned.target_height = -0.065
			returned.distance = 0.40
			var shots: Array = [returned]
			if int(state.get_flag("novel_step_loaned_bell", 0)) >= 2:
				shots.append(_shot("node:CemeteryRubbing", "insert", 2.8, "Kael keeps the charcoal arc from the cemetery."))
			return {"shots": shots}
		"tally_house/1":
			if state.get_flag("novel_receipt_copy", "") not in ["traced", "separate"]: return {}
			return {"shots":[_shot("node:ReceiptHand", "insert", 3.3, "The clerk counted the delivery."), _shot("node:MarginHand", "insert", 3.5, "Another hand filled the margin after the ink had dried.")]}
		"freight_sill/1":
			var saved := str(state.get_flag("novel_freight_saved", ""))
			var lost := str(state.get_flag("novel_freight_lost", ""))
			if not ((saved == "medicine" and lost == "tools") or (saved == "tools" and lost == "medicine")): return {}
			var slipping := "The tool chest slips from the sill." if lost == "tools" else "The medicine chest slips from the sill."
			var sill := _shot("node:YieldingSill", "insert", 3.0, slipping)
			sill.axis = Vector3(0.16, 0, 1)
			sill.distance = 2.60
			sill.cue = "wood_contact"
			var kept := "The jars stay dry. Tor must borrow tools for the repair." if saved == "medicine" else "The planes and augers stay dry. Mira will stretch the clean stores."
			var cargo := _shot("node:SafeCargo", "insert", 3.3, kept)
			cargo.axis = Vector3(-0.12, 0, 1)
			cargo.distance = 0.86
			return {"shots":[sill, cargo]}
		"rook_schedule/1":
			if state.get_flag("novel_rook_disclosed", false) != true: return {}
			return {"shots":[_shot("actor:rook", "reaction", 2.8, "Rook has told them when he sent it."), _shot("node:ServingLadle", "insert", 3.5, "The ladle keeps going. There are people still waiting to eat.")]}
		"rook_schedule/2":
			if state.get_flag("novel_crew_briefed", false) != true: return {}
			return {"shots":[_shot("node:ScheduleFold", "insert", 3.2, "Only times and places on this copy."), _shot("node:CrewBook", "pair", 3.2, "The crew gets the schedule back.")]}
		"culvert/1":
			if state.get_flag("novel_rook_ribs", false) != true: return {}
			return {"shots":[_shot("node:LineGrip", "insert", 2.6, "The hauling line runs through one grip and catches in the next."), _shot("actor:rook", "reaction", 3.4, "Rook holds his ribs. The patrolman is clear.")]}
		"seals/0":
			return {"shots":[_shot("node:ClosureSeal", "insert", 3.0, "Thirty-two years ago."), _shot("node:ClosureDate", "insert", 3.3, "The office seal is on the old closure order. Edric was a child.")]}
		"seals/2":
			return {"shots":[_shot("node:SuppressionSeal", "insert", 3.0, "The red office thread lies over a different fold."), _shot("node:SuppressionDate", "insert", 3.5, "Six years ago. Edric put his own name to keeping the file closed.")]}
		"pear_and_broth/1":
			return {"shots":[_shot("node:CorrectedSlip", "insert", 3.2, "The transposed number has been put right."), _shot("node:HalfMeasure", "pair", 3.6, "At the next hatch the clerk is still issuing half measures.")]}
		"dry_floor/2":
			var cloth := str(state.get_flag("novel_sailcloth", ""))
			if state.get_flag("novel_first_beds", false) != true or cloth not in ["roof", "privacy"]: return {}
			var borrowed := cloth == "roof"
			var screen := _shot("node:BorrowedScreenHinge" if borrowed else "node:SailclothMend", "insert", 3.7,
				"The sailcloth went on the roof. A borrowed screen stands beside the bed." if borrowed else "The sailcloth divides the room. An old mend puckers at the stitches.")
			screen.axis = Vector3(1.0, 0, 0.34)
			screen.distance = 1.70
			var bedside := _shot("node:ShelterPillowCup", "insert", 2.9, "The cup is within reach of the pillow.")
			bedside.axis = Vector3(0.83, 0, 0.66)
			bedside.distance = 0.90
			return {"shots":[screen, bedside]}
		"grain_lane/0":
			return {"shots":[_shot("node:GrainLane", "wide", 3.8, "The way to the scales is open."), _shot("node:WitnessChair", "pair", 3.0, "Someone takes their flour and walks past the chair.")]}
		"grain_lane/2":
			var last := _shot("node:WitnessChair", "pair", 3.0, "Elna’s place stays empty.")
			var shots: Array = [last]
			for row: Array in [["mira", "witness_-7"], ["rook", "witness_-3"], ["anwen", "witness_3"]]:
				if state.get_flag("witness_consent_" + str(row[0]), "") == "voluntary":
					shots.append(_shot("node:" + str(row[1]), "reaction", 2.4, str(row[0]).capitalize() + " came to give an account."))
			if shots.size() == 1:
				shots.append(_shot("node:HearingCopy", "insert", 3.2, "The written record can be heard on its own."))
			return {"shots":shots}
	return {}

## Both cuts follow a completed action. Kael sees the prologue's scratched
## letters only after the player turns the cord. Tucking the linen is separate.
static func _spring_graves(beat: int, state: Node) -> Dictionary:
	if state.get_flag("novel_oren_buried", false) != true or state.get_flag("novel_season", "") != "spring": return {}
	if beat == 0:
		var cord := _shot("node:SpringCordKnot", "insert", 2.5, "The cord has faded.")
		cord.distance = 0.27
		cord.axis = Vector3(0.14, 0.0, 1.0)
		var letters := _shot("node:SpringCrowLetters", "insert", 3.6, "Beneath the black bird the letters remain. AVEL.")
		letters.distance = 0.25
		letters.opening_fov_offset = 3.5
		letters.axis = Vector3(0.02, 0.0, 1.0)
		return {"shots":[cord, letters]}
	if beat != 1 or state.get_flag("novel_done_graves_in_spring", false) != true: return {}
	var family := _shot("node:SpringFamilyFlowers", "wide", 4.3, "Bram Kett. Sella Vey. Oren. The three graves have different patches of sun.")
	family.axis = Vector3(0.12, 0.0, 1.0)
	family.distance = 2.1
	var smallest := _shot("node:SpringLastFlower", "insert", 3.8, "You stay until the shadow clears the smallest.")
	if str(state.get_flag("bog_core_fate", "")) == "returned":
		smallest.caption = "You stay until the shadow clears the smallest. A seam in the turf marks where the fragment rests."
		smallest.seconds = 5.6
	smallest.axis = family.axis
	smallest.distance = 0.68
	return {"shots":[family, smallest]}

static func _ferry(leg: int, phase: String, state: Node) -> Dictionary:
	if phase != "after" or leg not in [1, 2, 3] or state.get_flag("novel_departure_legs", 0) != leg: return {}
	if state.get_flag("final_covenant", "") != "open_road" or state.get_flag("novel_departure_requests_verified", false) != true: return {}
	var arrivals := ["Bera’s four have stepped ashore.", "The ferry comes back with no passengers.", "Siv’s three join the four waiting on the east bank."]
	return {"shots":[_shot("node:LandingMark", "wide", 3.2, arrivals[leg - 1]), _shot(["node:bera", "node:FerryDeck", "node:siv"][leg - 1], "pair", 2.8)]}

static func apply(layer: Node, scene_id: String, beat_index: int, phase: String, shot_index: int, root: Node3D) -> void:
	if scene_id == "short_track":
		preload("res://scripts/views/novel/cinematic_short_track.gd").dress(layer, root)
		return
	Props.stage(layer, scene_id, beat_index, phase, shot_index, root)
