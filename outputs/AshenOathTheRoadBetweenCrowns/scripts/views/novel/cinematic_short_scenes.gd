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
	if scene_id == "open_road_ferry":
		return _ferry(beat_index, phase, state)
	var step: int = int(state.get_flag("novel_step_" + scene_id, 0))
	if phase != "after" or step != beat_index + 1: return {}
	if scene_id.begins_with("spring_"):
		var route := scene_id.trim_prefix("spring_")
		if beat_index != 2 or not SPRING.has(route) or state.get_flag("novel_spring_route", "") != route or state.get_flag("novel_season", "") != "spring": return {}
		if state.get_flag("final_covenant", "") != route or state.get_flag("final_choice_completed", false) != true or state.get_flag("novel_done_" + scene_id, false) != true: return {}
		var spring: Array = SPRING[route]
		return {"shots":[_shot("node:" + str(spring[0]), "insert", 3.6, spring[1]), _shot("node:SpringWork", "pair", 3.6, spring[2])]}
	match "%s/%d" % [scene_id, beat_index]:
		"two_doors/1":
			return {"shots":[_shot("node:DoorLatch", "insert", 2.4, "Bram’s latch has left a print in the soil."), _shot("node:BurialDoors", "wide", 4.0, "Beside Sella’s door, the ground stays bare.")]}
		"loaned_bell/0":
			var custody: String = str(state.get_flag("novel_bell_custody", ""))
			if custody not in ["loan", "declined"]: return {}
			var closing := "Elna lets the worn leather pass into Kael’s hand." if custody == "loan" else "Elna closes her hand around the leather again."
			return {"shots":[_shot("node:BellMouth", "insert", 3.3, "Cloth lies against the hollow where the clapper hung."), _shot("actor:widow_elna", "reaction", 3.2, closing)]}
		"tally_house/1":
			if state.get_flag("novel_receipt_copy", "") not in ["traced", "separate"]: return {}
			return {"shots":[_shot("node:ReceiptHand", "insert", 3.3, "The clerk counted the delivery."), _shot("node:MarginHand", "insert", 3.5, "Another hand filled the margin after the ink had dried.")]}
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

static func _ferry(leg: int, phase: String, state: Node) -> Dictionary:
	if phase != "after" or leg not in [1, 2, 3] or state.get_flag("novel_departure_legs", 0) != leg: return {}
	if state.get_flag("final_covenant", "") != "open_road" or state.get_flag("novel_departure_requests_verified", false) != true: return {}
	var arrivals := ["Bera’s four have stepped ashore.", "The ferry comes back with no passengers.", "Siv’s three join the four waiting on the east bank."]
	return {"shots":[_shot("node:LandingMark", "wide", 3.2, arrivals[leg - 1]), _shot(["node:bera", "node:FerryDeck", "node:siv"][leg - 1], "pair", 2.8)]}

static func apply(layer: Node, scene_id: String, beat_index: int, phase: String, shot_index: int, root: Node3D) -> void:
	Props.stage(layer, scene_id, beat_index, phase, shot_index, root)
