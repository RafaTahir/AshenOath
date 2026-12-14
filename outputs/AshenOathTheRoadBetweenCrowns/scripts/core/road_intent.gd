extends RefCounted
## Rank the accessible physical connectors. A tracked route is a preference,
## never a command to ignore the player's heading or enter a closed road.
const Sectors = preload("res://scripts/world_sector_manifest.gd")
const Resources = preload("res://scripts/core/route_destination_resources.gd")
const NEAR := 9.0
const LEAD_SECONDS := 2.5
const SWITCH_MARGIN := 3.0
const SWITCH_SECONDS := 0.40

const Distance = preload("res://scripts/core/route_distance.gd")
var _legs: Dictionary = {}
var challenger := ""
var elapsed := 0.0
var reason := ""
var anticipate := false

func invalidate() -> void:
	_legs.clear()

func reset() -> void:
	challenger = ""
	elapsed = 0.0
	anticipate = false

func choose(host: Node, keep: String, interval: float) -> Dictionary:
	var source := str(host.current_zone_id)
	var goal := ""
	if host.quest_presentation != null:
		goal = host.quest_presentation.get_destination_zone()
	var next_road := goal
	if goal != "" and goal != source:
		var shortest := 1000
		var near := INF
		for leg in Sectors.connections(source,host.story_state):
			if not Sectors.edge_available(leg,host.quests,host.story_state): continue
			var key := source + "|" + str(leg.target) + "|" + goal
			if not _legs.has(key): _legs[key] = Distance.steps_to(str(leg.target),goal,source,host.quests,host.story_state)
			var steps := int(_legs[key])
			if steps < 0: continue
			var reach := Resources.distance_to(leg,host.player.position)
			if steps < shortest or (steps == shortest and reach < near):
				shortest = steps
				near = reach
				next_road = str(leg.target)
	var first: bool = source == "greyfen" and host.quests.is_active("main_road_of_crows")
	var position: Vector3 = host.player.position
	var velocity: Vector3 = host.player.velocity.slide(Vector3.UP)
	var best: Dictionary = {}
	var retained: Dictionary = {}
	var score := INF
	var prior := INF
	var nearest := INF
	for edge in Sectors.connections(source,host.story_state):
		if not Sectors.edge_available(edge,host.quests,host.story_state): continue
		var distance := Resources.distance_to(edge,position)
		var direction := (Sectors.connector_points(edge)[0]-position).slide(Vector3.UP).normalized()
		var advance := clampf(velocity.dot(direction)*LEAD_SECONDS, -5.0, 13.0)
		var value := distance - advance
		if edge.target == next_road: value -= 5.0
		if first and edge.target == "wychwood" and velocity.length_squared() < 0.25:
			value -= 10.0
		if distance <= NEAR: value = distance - 30.0
		if edge.target == keep:
			retained = edge
			prior = value
		if value < score:
			best = edge
			score = value
			nearest = distance
	if best.is_empty():
		reset()
		return {}
	if not retained.is_empty() and best.target != keep and nearest > NEAR:
		if prior - score < SWITCH_MARGIN:
			challenger = ""
			elapsed = 0.0
		else:
			if challenger != best.target:
				challenger = best.target
				elapsed = 0.0
			elapsed += interval
		if elapsed < SWITCH_SECONDS:
			reason = "retained_preparation"
			return retained
	reset()
	reason = "route_and_heading"
	# Only one prepared root. Slow devices keep the same art and start their
	# selected route sooner instead of building more worlds concurrently.
	anticipate = (first and best.target == "wychwood") or best.target == next_road or score <= 23.0
	return best
