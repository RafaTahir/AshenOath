extends Node3D

signal frame_changed

const CROW := "res://assets/narrative_props/crow/OrenShrineCrow.tscn"
const WIRE := "res://assets/narrative_props/crow/TwoWireTurns.res"
const BramRoad = preload("res://scripts/views/novel/bram_at_the_brake.gd")
const Shawl = preload("res://scripts/views/novel/sellas_shawl_inspection.gd")
const WOOD := Color("#372d23")
const PAPER := Color("#aa9470")
const IRON := Color("#605b50")
const RED := Color("#8f3028")
const GREY := Color("#a19b8a")

var _clue: String
var _still: bool
var _camera: Camera3D
var _subject: Node3D
var _gesture: Node3D
var _knife: Node3D
var _move: Tween
var _bram: BramRoad
var _sella: Shawl


func build(clue: String, still: bool) -> void:
	_clue = clue
	_still = still
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#17201c")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#c9d7cb")
	world.environment.ambient_light_energy = 0.58
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, -42, 0)
	key.light_color = Color("#f1dbac")
	key.light_energy = 1.15
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 5.0
	add_child(key)
	_camera = Camera3D.new()
	_camera.near = 0.015
	_camera.far = 8
	_camera.fov = 33
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(_camera)
	_camera.make_current()
	_subject = Node3D.new()
	add_child(_subject)
	_gesture = Node3D.new()
	add_child(_gesture)
	match _clue:
		"oren_token": _mount_crow()
		"corpse":
			_lay_ledger()
			_bram = BramRoad.mount(self,_camera)
			if _bram != null: get_viewport().size_changed.connect(_bram.frame)
		"black_feathers": _lay_feathers()
		"sella_shawl": _sella=Shawl.mount(self,_camera)
		"claw_marks": _lay_wire()
		"tracks": _lay_tracks()
	if _clue not in ["tracks","sella_shawl"]:
		_lay_cart_boards()


func compose(step: int) -> void:
	if _move != null and _move.is_valid():
		_move.kill()
	var eye := Vector3(0.28, 0.94, 1.34)
	var target := Vector3(0, 0.03, 0)
	match _clue:
		"sella_shawl":
			if _sella!=null:
				_sella.detail=step>0
				_sella.frame()
				return
		"oren_token":
			_gesture.visible = step < 2
			_knife.hide()
			var positions := [Vector3(0.19, 0.36, 1.60), Vector3(0.03, 0.41, 1.14), Vector3(-0.025, 0.48, 0.99)]
			var rotations := [Vector3(4, 60, -24), Vector3(3, -29, 14), Vector3(-29, -2, 0)]
			eye = positions[step]
			target = Vector3(0, 0.27 - step * 0.08, 0)
			_turn(Vector3(0, 0.19 - step * 0.047, 0), rotations[step], step > 0)
			if step == 1:
				_cut_thorn()
		"corpse":
			if _bram != null:
				_bram.visible = step == 0
				_subject.visible = step != 0
				_gesture.visible = false
				if step == 0:
					_bram.frame()
					return
			eye = Vector3(0.12, 1.23, 1.05)
			_gesture.visible = step == 0
			if step > 0:
				_turn(Vector3.ZERO, Vector3(0, -11, 0), true)
		"black_feathers":
			_gesture.visible = true
			_gesture.position.x = -0.15 if step > 0 else 0
			if step > 0:
				eye = Vector3(0.13, 1.04, 0.86)
		"claw_marks":
			eye = Vector3(0.17, 0.61, 1.44)
			target = Vector3(0, 0.19, 0)
			if step > 0:
				eye = Vector3(-0.11, 0.47, 1.42)
				_turn(Vector3(0, 0.045, 0), Vector3(7, -14, -23), true)
		"tracks":
			eye = Vector3(-0.21, 0.78, 2.65) if step == 0 else Vector3(0.06, 3.6, 2.51)
			target = Vector3(0, 0.01, 0.36 if step == 0 else 0.04)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	if _clue == "oren_token" and step == 1 and _subject.get_child_count() > 0:
		# The recovered token settles into the same framing as Sella’s paint
		# board. Frame its settled pose even while the thorn is being cut.
		var end_pose := Transform3D(Basis.from_euler(Vector3(3, -29, 14) * PI / 180.0), Vector3(0, 0.143, 0))
		var keepsake := _subject.get_child(0) as Node3D
		preload("res://scripts/views/novel/crow_eye_composition.gd").frame(_camera, global_transform * end_pose * keepsake.transform)
		return
	_camera.position = eye
	_camera.look_at(target)


func _turn(position_at_end: Vector3, rotation_at_end: Vector3, animate: bool) -> void:
	if _still or not animate:
		_subject.position = position_at_end
		_subject.rotation_degrees = rotation_at_end
		return
	_move = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_move.tween_property(_subject, "position", position_at_end, 0.44)
	_move.tween_property(_subject, "rotation_degrees", rotation_at_end, 0.44)
	_move.tween_method(func(_fraction: float) -> void: frame_changed.emit(), 0.0, 1.0, 0.44)


func _mount_crow() -> void:
	var keepsake := load(CROW) as PackedScene
	if keepsake != null:
		var brass := keepsake.instantiate() as Node3D
		brass.scale = Vector3.ONE * 3.3
		_subject.add_child(brass)
	_beam(self, Vector3(-0.63, 0.49, -0.13), Vector3(-0.03, 0.47, -0.015), 0.035, WOOD.lightened(0.12))
	_beam(self, Vector3(-0.22, 0.48, -0.055), Vector3(-0.33, 0.58, -0.07), 0.026, WOOD)
	_beam(_gesture, Vector3(-0.03, 0.47, -0.015), Vector3(0.18, 0.43, 0.025), 0.023, WOOD.lightened(0.21))
	_beam(_gesture, Vector3(0.038, 0.45, 0.012), Vector3(0.08, 0.39, 0.17), 0.013, WOOD.lightened(0.15))
	_knife = Node3D.new()
	_knife.position = Vector3(0.75, 0.41, 0.14)
	_knife.rotate_z(-0.56)
	add_child(_knife)
	_knife.hide()
	_box(_knife, Vector3(0.26, 0.044, 0.014), Vector3(-0.13, 0, 0), Color("#77827f"))
	_box(_knife, Vector3(0.24, 0.006, 0.016), Vector3(-0.128, -0.02, 0), Color("#b8bfb0"))
	_beam(_knife, Vector3(0.13, 0, 0), Vector3.ZERO, 0.029, WOOD.darkened(0.20))


func _cut_thorn() -> void:
	if _still:
		_gesture.hide()
		return
	_knife.show()
	_move.tween_property(_knife, "position:x", 0.24, 0.15)
	_move.chain().tween_callback(func() -> void:
		_gesture.hide()
		_knife.hide()
		frame_changed.emit())


func _lay_ledger() -> void:
	_box(_subject, Vector3(0.68, 0.045, 0.57), Vector3(0, 0.022, 0), WOOD.lightened(0.11))
	for layer_index in 5:
		_box(_subject, Vector3(0.65, 0.004, 0.54), Vector3(0, 0.047 + layer_index * 0.005, 0), PAPER.darkened(layer_index * 0.025))
	_box(_subject, Vector3(0.018, 0.012, 0.53), Vector3(0, 0.072, 0), PAPER.darkened(0.4))
	_box(_gesture, Vector3(0.30, 0.006, 0.52), Vector3(0.158, 0.087, 0), PAPER.darkened(0.22))
	var ink := Label3D.new()
	ink.text = "Lamp oil   2\nBarley   4\nMallet returned"
	ink.font_size = 36
	ink.pixel_size = 0.00101
	ink.modulate = Color("#392b20")
	ink.outline_size = 0
	ink.position = Vector3(0.172, 0.075, 0)
	ink.rotation_degrees.x = -90
	_subject.add_child(ink)
	for line in 5:
		_box(_subject, Vector3(0.22 - line * 0.019, 0.001, 0.004), Vector3(-0.15, 0.072, -0.17 + line * 0.075), WOOD.lightened(0.1))


func _lay_feathers() -> void:
	var black := Color("#212924")
	for index in 5:
		var foot := Vector3(-0.17 + index * 0.078, 0.052, 0.11)
		var tip := Vector3(-0.46 + index * 0.24, 0.095, -0.35 + index * 0.038)
		var feather := _gesture if index < 2 else _subject
		_beam(feather, foot, tip, 0.004, PAPER.darkened(0.32))
		var vane := SurfaceTool.new()
		vane.begin(Mesh.PRIMITIVE_TRIANGLES)
		var across := Vector3.UP.cross(tip - foot).normalized()
		for side: float in [-1.0, 1.0]:
			for barb in range(2, 20):
				var fraction := barb / 20.0
				var shaft := foot.lerp(tip, fraction)
				var width := sin(fraction * PI) * (0.051 + 0.007 * side)
				vane.set_normal(Vector3.UP)
				vane.add_vertex(shaft)
				vane.add_vertex(shaft + across * width * side + (tip - foot) * 0.08)
				vane.add_vertex(foot.lerp(tip, fraction + 0.075))
		var material := _material(black.lightened(index * 0.022))
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mesh(feather, vane.commit(), Vector3.ZERO, material)
	_loop(_subject, Vector3(-0.04, 0.085, 0.055), Vector2(0.16, 0.046), RED, 0.007)
	_loop(_subject, Vector3(0.02, 0.106, 0.12), Vector2(0.085, 0.065), GREY, 0.0045)


func _lay_wire() -> void:
	var mesh := load(WIRE) as Mesh
	if mesh != null:
		var wire := _mesh(_subject, mesh, Vector3.ZERO, null)
		wire.scale = Vector3.ONE * 52.0
		wire.rotation_degrees = Vector3(12, 13, 17)
		wire.position = Vector3(0, 0.19, 0) - wire.basis * mesh.get_aabb().get_center()


func _lay_tracks() -> void:
	_box(self, Vector3(4, 0.10, 4.5), Vector3(0, -0.065, 0), Color("#41372c"))
	var dirt := Color("#211d18")
	for side in [-1, 1]:
		var previous := Vector3(0.13 * side, 0, 1.3)
		for index in range(1, 11):
			var bend := sin(index * PI / 10.0)
			var point := Vector3((0.13 + 0.26 * bend * bend) * side, 0, 1.30 - index * 0.25)
			_beam(self, previous, point, 0.031, dirt)
			previous = point
	var stone := SphereMesh.new()
	stone.radial_segments = 7
	stone.rings = 3
	var placed := _mesh(self, stone, Vector3(-0.025, 0.035, 0.03), _material(IRON.darkened(0.19)))
	placed.scale = Vector3(0.36, 0.20, 0.47)
	_box(self, Vector3(0.9, 0.008, 4), Vector3(-1.1, -0.007, -0.2), Color("#252f2c"))


func _lay_cart_boards() -> void:
	for plank in range(-3, 4):
		var base := WOOD.lightened(0.023 * (plank + 3))
		_box(self, Vector3(0.43, 0.08, 3.4), Vector3(plank * 0.438, -0.045, 0), base)
		for grain in 4:
			var z := -1.1 + grain * 0.62
			_box(self, Vector3(0.005, 0.002, 0.83 - grain * 0.13), Vector3(plank * 0.438 - 0.15 + grain * 0.09, -0.003, z), base.darkened(0.24))


func _loop(parent: Node3D, center: Vector3, radius: Vector2, color: Color, width: float) -> void:
	var previous := center + Vector3(radius.x, 0, 0)
	for index in range(1, 17):
		var angle := TAU * index / 16.0
		var point := center + Vector3(cos(angle) * radius.x, sin(angle * 2) * 0.009, sin(angle) * radius.y)
		_beam(parent, previous, point, width, color)
		previous = point


func _beam(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.height = from.distance_to(to)
	cylinder.top_radius = radius * 0.89
	cylinder.bottom_radius = radius
	cylinder.radial_segments = 6
	cylinder.rings = 0
	var piece := _mesh(parent, cylinder, (from + to) * 0.5, _material(color))
	piece.quaternion = Quaternion(Vector3.UP, (to - from).normalized())


func _box(parent: Node3D, size: Vector3, where: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh(parent, box, where, _material(color))


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.84
	return material


func _mesh(parent: Node3D, mesh: Mesh, where: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = where
	parent.add_child(instance)
	return instance
