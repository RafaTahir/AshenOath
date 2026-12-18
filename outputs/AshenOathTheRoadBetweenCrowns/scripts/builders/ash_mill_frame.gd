extends RefCounted

const AshMill = preload("res://assets_external/environment/village/AshMill_Authored.res")

static func build(context: ZoneBuildContext) -> void:
	# This is the walkable floor terminating the ramp. The prop reservation
	# filter may drop a decorative object intersecting the route, never a floor.
	var platform:=StaticBody3D.new()
	platform.name="AshMillFoundation"
	platform.position=Vector3(-5.2,.24,-5.4)
	preload("res://scripts/builders/marsh_footing.gd").classify(context,platform,"timber")
	var support:=CollisionShape3D.new()
	support.shape=preload("res://scripts/immutable_collision_shapes.gd").box(Vector3(8.8,.48,5.6))
	platform.add_child(support)
	context.add_node(platform)
	# Keep the orbit camera in the room. Use just the roof pitch and top
	# of the side walls, with no gameplay collider across the open yard.
	var lintels:=StaticBody3D.new()
	lintels.name="MillHeadroom"
	lintels.collision_layer=1<<6
	lintels.collision_mask=0
	_camera_box(lintels,Vector3(-7.41,3.47,-5.25),Vector3(4.73,.24,6.0),.337)
	_camera_box(lintels,Vector3(-5.18,2.785,-2.60),Vector3(8.64,.24,.19))
	for x in [-9.15,-1.25]:
		_camera_box(lintels,Vector3(x,2.85,-5.25),Vector3(.42,.48,5.31))
	context.add_node(lintels)
	context.make_collision_box("AshMillBackWall", Vector3(-5.2, 1.45, -7.85), Vector3(8.1, 2.45, 0.42))
	context.make_collision_box("AshMillLeftWall", Vector3(-9.15, 1.45, -5.25), Vector3(0.42, 2.45, 5.2))
	context.make_collision_box("AshMillRightWall", Vector3(-1.25, 1.45, -5.25), Vector3(0.42, 2.45, 5.2))
	context.make_collision_box("AshMillDoor", Vector3(-5.2, 0.85, -7.64), Vector3(1.20, 1.70, 0.12))
	context.make_light("AshMillForgeGlow", Vector3(-5.2, 1.5, -7.15), Color(0.72, 0.22, 0.08), 1.1)

static func furnish(context: ZoneBuildContext) -> void:
	# The baked shell fits the unchanged three collision walls. Its front and
	# burned eastern roof stay open for clue access and Ashwing combat framing.
	var mill := MeshInstance3D.new()
	mill.name = "AshMillAuthoredShell"
	mill.mesh = AshMill
	mill.position = Vector3(-5.2, 0, -5.25)
	var stone := context.make_world_material("medieval_brick").duplicate() as StandardMaterial3D
	stone.vertex_color_use_as_albedo = true
	mill.set_surface_override_material(0, stone)
	mill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	context.add_node(mill)
	context.dress_structure(context.zone_root,"mill_bay")
	context.dress_structure(context.zone_root,"granary",Vector3.ZERO,{},27.)
	context.make_collision_box("StoneHopper",Vector3(-8.23,1.415,-6.12), Vector3(1.19,1.86,1.22))
	context.make_collision_box("WageRack",Vector3(-2.8,.69,-4.), Vector3(.734,.42,.486))
	var wheel_source := load("res://assets_external/environment_prepared/living_world/ash_mill_wheel.scn") as PackedScene
	if wheel_source == null:
		push_error("Required supported Ash Mill wheel is unavailable")
	else:
		var wheel := wheel_source.instantiate() as Node3D
		wheel.name = "AshMillSupportedWheel"
		wheel.position = mill.position
		context.add_node(wheel)
		preload("res://scripts/views/mill_race.gd").fit(context,wheel)
	for pos in [Vector3(-8.65, 0.49, -3.35), Vector3(-1.65, 0.49, -3.55)]:
		context.make_loose_role("barrel", pos, Vector3.ONE * 0.62, 0.0)
	context.make_loose_role("crate", Vector3(-7.75, 0.49, -3.35), Vector3.ONE * 0.48, 8.0)

static func _camera_box(frame: StaticBody3D, centre: Vector3, size: Vector3, angle: float = 0.) -> void:
	var support:=CollisionShape3D.new()
	support.position=centre
	support.rotation.z=angle
	support.shape=preload("res://scripts/immutable_collision_shapes.gd").box(size)
	frame.add_child(support)
