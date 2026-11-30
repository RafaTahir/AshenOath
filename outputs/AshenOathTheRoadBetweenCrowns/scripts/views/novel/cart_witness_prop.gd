extends RefCounted

const WIRE := "res://assets/narrative_props/crow/TwoWireTurns.res"
const Tableau = preload("res://scripts/builders/novel/tabletop.gd")

## The close framing and gesture use the ordinary conversation camera and its
## Reduced Motion policy. Only the present witness can hold the recovered object.
static func prepare(page: Dictionary, actor: Node3D, index: int, hud: Node) -> void:
	var smith := index == 0
	page.speaker_actor_id = actor.get_instance_id()
	page.performance = {
		"framing": "authored_close",
		"gesture": "explain" if smith else "remember",
		"emotion": "neutral" if smith else "grieving",
		"reaction_delay": 0.24 if smith else 0.75
	}
	var driver := actor.find_child("CharacterAnimationDriver", true, false)
	if driver == null or not driver.is_valid(): return
	var rig: Skeleton3D = driver.skeleton
	var hand := rig.find_bone("hand_r")
	var fingers := rig.find_bone("middle_01_r")
	if hand < 0 or fingers < 0: return
	var hand_pose := rig.get_bone_global_pose(hand)
	var size := (rig.global_basis * hand_pose.basis).get_scale().abs()
	if minf(size.x, minf(size.y, size.z)) < 0.001: return
	var socket := BoneAttachment3D.new()
	socket.name = "CartWitnessKeepsake"
	socket.bone_name = &"hand_r"
	rig.add_child(socket)
	var grip := Node3D.new()
	socket.add_child(grip)
	grip.position = (hand_pose.affine_inverse() * rig.get_bone_global_pose(fingers).origin) * 0.72
	grip.scale = Vector3.ONE / size
	if smith:
		_place_wire(grip)
	else:
		_place_brush(grip)
	hud.dialogue_closed.connect(socket.queue_free, CONNECT_ONE_SHOT)

static func _place_wire(grip: Node3D) -> void:
	if not ResourceLoader.exists(WIRE): return
	var mesh := load(WIRE) as ArrayMesh
	if mesh == null: return
	var metal := MeshInstance3D.new()
	metal.mesh = mesh
	grip.add_child(metal)
	# This mesh was authored in place around the crow's wrapping. Put an
	# actual turn against Tor's thumb rather than attaching its token origin.
	var bounds := mesh.get_aabb()
	var scale_factor := 0.040 / maxf(bounds.get_longest_axis_size(), 0.001)
	metal.rotation = Vector3(-0.32, 0.0, 0.40)
	metal.scale = Vector3.ONE * scale_factor
	metal.position = metal.basis * (Vector3.RIGHT * bounds.size.x * 0.5 - bounds.get_center())

static func _place_brush(grip: Node3D) -> void:
	# Hair bound to a slender feather shaft, with cart black still on the tip.
	grip.rotation.z = -1.1
	var shaft := CylinderMesh.new()
	shaft.height = 0.14
	shaft.top_radius = 0.002
	shaft.bottom_radius = 0.004
	shaft.radial_segments = 8
	Tableau.part(grip, shaft, Vector3(0, 0.018, 0), Color("#a18960"))
	var hair := CylinderMesh.new()
	hair.height = 0.039
	hair.top_radius = 0.001
	hair.bottom_radius = 0.009
	hair.radial_segments = 8
	Tableau.part(grip, hair, Vector3(0, 0.101, 0), Color("#24221d"))
	var binding := CylinderMesh.new()
	binding.height = 0.011
	binding.top_radius = 0.009
	binding.bottom_radius = 0.007
	binding.radial_segments = 8
	Tableau.part(grip, binding, Vector3(0, 0.081, 0), Color("#85725a"))
