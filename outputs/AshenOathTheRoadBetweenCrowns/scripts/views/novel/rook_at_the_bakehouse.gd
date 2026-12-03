extends Timer

const Flour = preload("res://scripts/views/rook_bakehouse_flour.gd")
const Fingers = preload("res://scripts/views/novel/rook_holds_his_fingers_clear.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const SCENE := "bakery_copy"
const WATCH := ^"RookAtTheBakehouse"
var game: Node
var place: Node3D
var worker: Node3D
var workday := -1

static func project(layer: Node) -> void:
	var watch := layer.get_node_or_null(WATCH)
	var turn: Dictionary = layer.turns.get(SCENE, {})
	if turn.is_empty():
		if is_instance_valid(watch): watch.finish()
		return
	var station := layer.stations.get("novel_bakery_copy_%d" % int(turn.index)) as Node3D
	if not is_instance_valid(station): return
	if int(turn.index) == 0: Fingers.fit_table(station)
	if watch == null:
		watch = new()
		watch.name = "RookAtTheBakehouse"
		watch.game = layer.game
		watch.wait_time = 1.0
		layer.add_child(watch)
		watch.timeout.connect(watch.update_worker)
		watch.start()
	watch.place = station
	watch.update_worker()

func update_worker() -> void:
	if not is_instance_valid(game) or not is_instance_valid(place) or game.current_zone_id != "greyfen" or not game.zone_root.is_ancestor_of(place):
		finish()
		return
	var resident := Cast.registered_actor(game.zone_root, "rook")
	if resident != worker:
		_clean()
		worker = resident
	if not is_instance_valid(worker) or not worker.is_visible_in_tree(): return
	var day := int(game.day_night.day_count)
	if workday >= 0 and workday != day:
		Flour.set_dusted(worker, false)
		workday = -1
	if worker.global_position.distance_squared_to(place.global_position) <= 3.25 * 3.25:
		# The dust stays in his curls as he carries a sack out of the kitchen.
		# Reapplying here also catches a streamed replacement of his live groom.
		Flour.set_dusted(worker, true)
		workday = day

func _clean() -> void:
	if is_instance_valid(worker): Flour.set_dusted(worker, false)
	worker = null
	workday = -1

func finish() -> void:
	if is_queued_for_deletion(): return
	stop()
	_clean()
	name = "LeavingBakehouse"
	queue_free()

func _exit_tree() -> void:
	_clean()

class CopyingScene extends RefCounted:
	var dust: Marker3D
	var fingers: Fingers
	var reduced := false

	func bind_site(host: Node, site: Node3D, shot: Dictionary) -> bool:
		if host.current_zone_id != "greyfen" or site.get("interaction_id") != "novel_bakery_copy_0": return false
		var rook := Cast.registered_actor(host.zone_root, "rook")
		if not is_instance_valid(rook) or not rook.is_visible_in_tree() or rook.global_position.distance_squared_to(site.global_position) > 3.25 * 3.25: return false
		var driver := rook.find_child("CharacterAnimationDriver",true,false)
		if not is_instance_valid(driver) or not driver.is_valid() or driver.dead or driver.has_active_action() or driver.story_dialogue_active: return false
		var face := rook.find_child("CharacterFaceDriver",true,false)
		if is_instance_valid(face) and face.attention_mode == "sleep": return false
		Flour.set_dusted(rook, true)
		dust = Flour.marker(rook)
		if not is_instance_valid(dust): return false
		var outward := dust.global_basis.z.slide(Vector3.UP).normalized()
		var forward: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
		shot.axis = (forward + outward * .7).normalized()
		var part := rook.find_child("BakehouseFlour", true, false) as MeshInstance3D
		if part == null or not part.mesh is ArrayMesh: return true
		fingers = Fingers.fit_hand(rook, driver, site, part.mesh)
		if fingers != null:
			var prefs: Node = host.input_router.settings_manager
			reduced = is_instance_valid(prefs) and bool(prefs.settings.get("reduced_motion", false))
			var sweep := dust.global_position.distance_to(fingers.target)
			shot.distance = clampf(sweep * 1.75 + .24, 1.06, 1.88)
			# The nearer left hand stays in front of his shirt, the darker
			# background to the flour; his crown stays in the same frame.
			shot.axis = (forward * .88 - fingers.across * .57).normalized()
			if fingers.above_paper:
				shot.caption = "Rook holds two floury fingers clear of the pages. “You look honest,” Kael says. “That’s the flour. It wears off.”"
			else:
				shot.caption = "Rook lifts two floury fingers. “You look honest,” Kael says. “That’s the flour. It wears off.”"
		return true

	func dress(stage: Node3D) -> void:
		if not is_instance_valid(dust): return
		var mark := Marker3D.new()
		mark.name = "FlourInRooksCurls"
		stage.add_child(mark)
		mark.global_position = dust.global_position - Vector3.UP * .064
		if is_instance_valid(fingers):
			var hand := fingers.target
			if fingers.start(stage, reduced):
				mark.global_position = dust.global_position.lerp(hand, .48)

static func passage() -> Dictionary:
	return {"shots":[{"site_arrangement":CopyingScene.new(), "subject":"node:FlourInRooksCurls",
		"framing":"reaction", "include_player":false, "target_height":0.0, "distance":.91, "seconds":3.8,
		"caption":"“You look honest,” Kael says. Rook answers, “That’s the flour. It wears off.”"}]}
