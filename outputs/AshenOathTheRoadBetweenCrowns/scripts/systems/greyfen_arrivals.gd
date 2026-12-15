extends Node
## A fresh Web opening can publish the village before the two optional wildlife
## bodies arrive. The eventual actors still belong to the original zone root.
## Continue, road returns and native builds have the full destination closure.

const CLOSEUPS := "novel_greyfen_closeups"
const SPEAKERS := ["widow_elna", "rook", "saga_nessa"]
const CHOIR := "reed_choir"
const PET := "bracken"
const NAME := "GreyfenArrivals"

var host: Node
var pending: Dictionary = {}
var cooldown: Dictionary = {}
var interval := 0.0

static func _owner(game: Node, root: Node3D) -> Node:
	var owner := root.get_node_or_null(NAME)
	if owner == null:
		owner = new()
		owner.name = NAME
		owner.host = game
		root.add_child(owner)
	return owner

static func defer_actor(game: Node, root: Node3D, role: String) -> bool:
	if not OS.has_feature("web") or game.runtime_packs == null:
		return false
	var id: String = game.runtime_packs.actor_pack(role)
	if not game.runtime_packs.needs_story_pack(id):
		return false
	_owner(game, root).pending[id] = role
	return true

static func begin(game: Node) -> void:
	if not OS.has_feature("web") or game.runtime_packs == null or not is_instance_valid(game.zone_root):
		return
	if game.runtime_packs.needs_story_pack(CLOSEUPS):
		_owner(game, game.zone_root).pending[CLOSEUPS] = "closeups"
	var owner: Node = game.zone_root.get_node_or_null(NAME)
	if owner != null:
		owner._request_pending()

func _current() -> bool:
	return not is_queued_for_deletion() and is_instance_valid(host) and not host.resource_shutdown_prepared and host.game_started \
		and host.zone_root == get_parent() and host.current_zone_id == "greyfen" \
		and not host.zone_transition_pending and not host.zone_load_request_pending \
		and not host._journey_load_pending() and not host.neighbor_building \
		and host.opening_startup_metrics.has("first_control_ms") and not host.get_tree().paused

func _request_pending() -> void:
	if not _current():
		return
	var packs: Node = host.runtime_packs
	for id: String in pending:
		if packs.is_ready(id) or cooldown.has(id):
			continue
		var state: String = packs.get_state(id)
		var priority := 20 if pending[id] == CHOIR else (25 if id == CLOSEUPS else 30)
		if state in ["failed", "cancelled"]:
			cooldown[id] = 20.0
			var retry: Array[String] = [id]
			packs._request_required_packs(retry, priority, true)
		elif state in ["", "cached", "cache_skipped"] or bool(packs.requests.get(id, {}).get("cache_only", false)):
			packs.request_pack(id, priority)

func _process(delta: float) -> void:
	if not _current():
		return
	for key: String in cooldown.keys():
		cooldown[key] -= delta
		if cooldown[key] <= 0.0:
			cooldown.erase(key)
	interval -= delta
	if interval > 0.0:
		return
	interval = 0.12
	_request_pending()
	# Attach one complete actor per turn. Nothing publishes from a download
	# callback or into a neighbour's construction context.
	for id: String in pending.keys():
		if not host.runtime_packs.is_ready(id):
			continue
		var root := get_parent() as Node3D
		match str(pending[id]):
			CHOIR:
				if not _install_choir(root):
					interval = 1.0
					continue
			PET:
				load("res://scripts/companion_controller.gd").install(host, root, "greyfen")
			"closeups":
				load("res://scripts/views/novel/pell_at_the_fold_window.gd").project(host)
		pending.erase(id)
		break
	if pending.is_empty():
		set_process(false)
		queue_free()

func _install_choir(root: Node3D) -> bool:
	var daily := root.get_node_or_null("StoryActivities/EverydayLife")
	if not is_instance_valid(daily):
		return false
	var builder := ZoneBuildContext.active_host(host)
	if not is_instance_valid(builder) or builder.context.zone_root != root:
		return false
	builder._build_design_pack_ecology()
	for area: Node in root.get_children():
		if area is Area3D and "interaction_id" in area and area.interaction_id == "design_ecology:reed_choir" and not area.is_queued_for_deletion():
			if area.find_child("CharacterAnimationDriver", true, false) == null:
				return false
			for entry: Dictionary in daily.ecology:
				if entry.actor.get_ref() == area:
					return true
			daily.register_ecology(area)
			return true
	return false
