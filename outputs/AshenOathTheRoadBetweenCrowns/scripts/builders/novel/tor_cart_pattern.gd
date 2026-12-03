extends RefCounted

const Work = preload("res://scripts/builders/novel/tabletop.gd")
const Repair = preload("res://scripts/models/greyfen_cart_repair.gd")
const Cinema = preload("res://scripts/views/novel/cinematic_direction.gd")
const BENT_IRON := "res://assets/narrative_props/greyfen/tor_bent_linchpin.tscn"

static func project(rack: Node3D, state) -> void:
	if not is_instance_valid(rack): return
	var pattern := rack.get_node_or_null("HubPinPattern") as Node3D
	var earned := Repair.returned_pin(state)
	if pattern != null:
		pattern.visible = earned
		return
	if not earned: return
	pattern = Node3D.new()
	pattern.name = "HubPinPattern"
	rack.add_child(pattern)
	pattern.position = Vector3(0.32, 0.59, 0.025)
	# The board and peg sit next to the three existing tools.
	Work.box(pattern, Vector3(-0.11, -0.02, -0.06), Vector3(0.47, 0.16, 0.045), Work.WOOD)
	Work.box(pattern, Vector3(0, 0.035, -0.02), Vector3(0.012, 0.012, 0.067), Work.IRON)
	var resource := load(BENT_IRON) as PackedScene if ResourceLoader.exists(BENT_IRON, "PackedScene") else null
	if resource != null:
		pattern.add_child(resource.instantiate())
		return
	var bent_iron := Node3D.new()
	bent_iron.name = "BentIron"
	pattern.add_child(bent_iron)
	var iron := Color("#5e6058")
	var eye := TorusMesh.new()
	eye.inner_radius = 0.012
	eye.outer_radius = 0.021
	eye.rings = 16
	eye.ring_segments = 8
	var head := Work.part(bent_iron, eye, Vector3(0.003, 0.023, 0.0), iron)
	head.rotation.x = PI * 0.5
	var shaft := Work.box(bent_iron, Vector3(0.004, -0.041, 0.0), Vector3(0.016, 0.098, 0.017), iron)
	shaft.rotation.z = 0.07
	var bend := Work.box(bent_iron, Vector3(0.021, -0.120, 0.002), Vector3(0.015, 0.067, 0.016), iron)
	bend.rotation.z = 0.42
	var nick := Work.box(bent_iron, Vector3(0.008, -0.088, 0.009), Vector3(0.012, 0.002, 0.002), Color("#373932"))
	nick.rotation.z = -0.24

static func present(owner: Node3D, game: Node, rack: Node3D) -> bool:
	if not Repair.returned_pin(game.story_state) or not is_instance_valid(rack): return false
	project(rack, game.story_state)
	var pin := rack.get_node_or_null("HubPinPattern/BentIron") as Node3D
	if not is_instance_valid(pin) or not pin.is_visible_in_tree() or game.player.global_position.distance_to(pin.global_position) > 5.0: return false
	var shot := {"subject":"site", "framing":"insert", "target_height":-0.045, "distance":0.49,
		"axis":pin.global_basis * Vector3(0.24, 0.0, 1.0), "elevation_degrees":12.0,
		"seconds":3.25, "caption":"The pin bends just above its point. Tor has hung it by the eye."}
	if not pin.has_node("Nick"):
		return Cinema.look_at_landmark(owner, game, "greyfen_cart_pin", pin, shot, "Tor’s cart pattern")
	var nick := {"subject":"part:Nick", "framing":"insert", "target_height":0.0, "distance":0.25,
		"axis":pin.global_basis * Vector3(-0.20, 0.0, 1.0), "elevation_degrees":7.0,
		"seconds":2.4, "caption":"One edge of the crack has rubbed bright. The other still holds scale."}
	return Cinema.play_landmark_sequence(owner, game, "greyfen_cart_pin", 0, pin, [shot, nick], "Tor’s cart pattern")
