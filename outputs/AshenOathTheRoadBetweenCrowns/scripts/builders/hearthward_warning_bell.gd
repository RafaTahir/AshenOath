extends "res://scripts/builders/novel/community_work_geometry.gd"

const Held = preload("res://scripts/held_prop_geometry.gd")
const CONTACT := 0.34

static func fit(host: Object, assembly: Node3D) -> void:
	for x: float in [-0.5, 0.5]:
		_box(host, assembly, Vector3(x, 1, 0), Vector3(0.1, 2, 0.1), WOOD)
	_box(host, assembly, Vector3(0, 1.95, 0), Vector3(1.1, 0.12, 0.12), WOOD)
	var yoke := Node3D.new()
	yoke.name = "BellYoke"
	yoke.position.y = 1.9
	assembly.add_child(yoke)
	_box(host, yoke, Vector3(0.09, -0.045, 0), Vector3(0.48, 0.07, 0.09), WOOD)
	var shell := _mesh(host, yoke, Held.vessel(0.25, 0.115, 0.38, 0.018, 24), Vector3(0, -0.27, 0), IRON)
	shell.rotation.x = PI
	var clapper := Node3D.new()
	clapper.name = "Clapper"
	yoke.add_child(clapper)
	_box(host, clapper, Vector3(0, -0.21, 0), Vector3(0.027, 0.36, 0.027), IRON)
	var ball := SphereMesh.new()
	ball.radius = 0.065
	ball.height = 0.13
	ball.radial_segments = 12
	ball.rings = 6
	_mesh(host, clapper, ball, Vector3(0, -0.435, 0), IRON.lightened(0.14))
	var cord := Node3D.new()
	cord.name = "PullCord"
	cord.position = Vector3(0.30, -0.05, 0.02)
	yoke.add_child(cord)
	_box(host, cord, Vector3(0, -0.49, 0), Vector3(0.019, 0.98, 0.019), LINEN)
	_box(host, cord, Vector3(0, -0.99, 0), Vector3(0.15, 0.035, 0.034), WOOD)

static func start(game) -> Dictionary:
	var yoke := game.zone_root.get_node_or_null("CommunityWork/promise_alarm/BellYoke") as Node3D
	if not is_instance_valid(yoke): return {}
	var settings = game.input_router.settings_manager
	return {"yoke":weakref(yoke), "still":settings != null and bool(settings.settings.get("reduced_motion", false)), "struck":false}

static func advance(game, motion: Dictionary, fraction: float) -> bool:
	var yoke := motion.yoke.get_ref() as Node3D
	if not is_instance_valid(yoke): return false
	var progress := clampf(fraction, 0.0, 1.0)
	if not bool(motion.still):
		var swing := smoothstep(0.06, CONTACT, progress)
		if progress > CONTACT:
			var tail := (progress - CONTACT) / (1.0 - CONTACT)
			swing = cos(tail * TAU * 1.6) * pow(1.0 - tail, 2.0)
		yoke.rotation.z = -0.20 * swing
		yoke.get_node("PullCord").rotation.z = 0.18 * swing
		yoke.get_node("Clapper").rotation.z = 0.44 * swing
	if bool(motion.struck) or progress < CONTACT: return false
	motion.struck = true
	game.audio.play_cinematic_detail(yoke, "shrine_bell", yoke.global_position)
	return true

static func release(motion: Dictionary) -> void:
	var yoke := motion.yoke.get_ref() as Node3D
	if not is_instance_valid(yoke): return
	yoke.rotation.z = 0.0
	yoke.get_node("PullCord").rotation.z = 0.0
	yoke.get_node("Clapper").rotation.z = 0.0
