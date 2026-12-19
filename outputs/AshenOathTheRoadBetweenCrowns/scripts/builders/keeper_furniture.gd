extends RefCounted

const TIMBER := Color(0.26, 0.18, 0.12)

static func partition(host: Node, tray_area: Node3D) -> void:
	# The screen and supported bench give Elna's care a clear location.
	for x: float in [-0.60, 0.60]:
		box(host, tray_area, "ScreenPost", Vector3(x, 0.91, -0.54), Vector3(0.055, 1.82, 0.055), TIMBER)
	box(host, tray_area, "ScreenCrossbar", Vector3(0, 1.79, -0.54), Vector3(1.28, 0.055, 0.055), TIMBER)
	var linen:=preload("res://scripts/builders/weathered_frame.gd").place(tray_area,host.world_materials,str(host.settings.settings.get("quality_preset","balanced")),"care_linen",Vector3.ZERO,{"linen":Color(.72,.74,.77)})
	if linen!=null: linen.name="PrivacyLinen"
	var screen_clearance := StaticBody3D.new()
	screen_clearance.collision_layer = 1 << 6
	screen_clearance.collision_mask = 0
	screen_clearance.position = Vector3(0, 1.02, -0.54)
	var screen_shape := CollisionShape3D.new()
	var screen_box := preload("res://scripts/immutable_collision_shapes.gd").box(Vector3(1.17, 1.42, 0.06))
	screen_shape.shape = screen_box
	screen_clearance.add_child(screen_shape)
	tray_area.add_child(screen_clearance)

static func box(host: Node, parent: Node3D, id: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = id
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = pos
	if color==TIMBER or id=="StoneStep":
		var kind:="timber" if color==TIMBER else "medieval_brick"
		mesh.material_override=host.world_materials.get_material(kind,str(host.settings.settings.get("quality_preset","balanced")),Color("a99478") if color==TIMBER else Color("89867e"),0.,false)
	else:
		mesh.material_override = host._mat(color)
	parent.add_child(mesh)
	return mesh

static func make_cup(host: Node, parent: Node3D, pos: Vector3) -> Node3D:
	var cup := Node3D.new()
	cup.position = pos
	parent.add_child(cup)
	var shell := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.071
	cylinder.bottom_radius = 0.052
	cylinder.height = 0.13
	cylinder.radial_segments = 16
	shell.mesh = cylinder
	shell.position.y = 0.065
	shell.material_override = host._mat(Color(0.47, 0.30, 0.19))
	cup.add_child(shell)
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.061
	disc.bottom_radius = 0.061
	disc.height = 0.002
	disc.radial_segments = 16
	water.mesh = disc
	water.position.y = 0.131
	water.material_override = host._mat(Color(0.14, 0.22, 0.23))
	cup.add_child(water)
	var handle := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.025
	ring.outer_radius = 0.040
	ring.rings = 12
	ring.ring_segments = 8
	handle.mesh = ring
	handle.position = Vector3(0.073, 0.065, 0)
	handle.rotation.x = PI / 2.0
	handle.material_override = shell.material_override
	cup.add_child(handle)
	return cup
