extends Node3D

signal frame_changed
signal crow_revealed

const CROW := "res://assets/narrative_props/crow/OrenShrineCrow.tscn"
const WIRE := "res://assets/narrative_props/crow/TwoWireTurns.res"
const FreeCord = preload("res://scripts/views/novel/kael_frees_the_cord.gd")
const CrowEye = preload("res://scripts/views/novel/crow_eye_composition.gd")
const BramRoad = preload("res://scripts/views/novel/bram_at_the_brake.gd")
const Shawl = preload("res://scripts/views/novel/sellas_shawl_inspection.gd")
const WOOD := Color("#372d23")
const PAPER := Color("#aa9470")
const IRON := Color("#605b50")
const RED := Color("#8f3028")
const GREY := Color("#a19b8a")

var _clue: String
var _still: bool
var _manual: bool
var _camera: Camera3D
var _subject: Node3D
var _gesture: Node3D
var _cut: FreeCord
var _showing_cut := false
var _fresh_wood: Node3D
var _move: Tween
var _bram: BramRoad
var _sella: Shawl


func build(clue: String, still: bool, manual := false) -> void:
	_clue = clue
	_still = still
	_manual = manual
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
			_showing_cut = false
			_gesture.visible = step < 2
			_fresh_wood.visible = step > 0
			if is_instance_valid(_cut): _cut.hide()
			if step == 1:
				_cut_thorn()
				return
			if step == 0:
				eye = Vector3(.19,.36,1.60)
				target = Vector3(0,.27,0)
				_turn(FreeCord.HANG,FreeCord.HANG_ANGLES,false)
			else:
				eye = Vector3(-.025,.48,.99)
				target = Vector3(0,.11,0)
				_turn(Vector3(0,.096,0),Vector3(-29,-2,0),true)
		"corpse":
			if _bram != null:
				_bram.visible = step < 2
				_subject.visible = step >= 2
				_gesture.visible = false
				if step < 2:
					_bram.show_beat(step==1,_still or _manual,func() -> void: frame_changed.emit())
					return
				_bram.show_beat(false,true,Callable())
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
	_camera.position = eye
	_camera.look_at(target)

func can_check_bram() -> bool:
	return is_instance_valid(_bram) and is_instance_valid(_bram.hunter)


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
	# Fit the twig through the space bounded by the two native red strands.
	# The parent fraction in this first pose is the hanging, enlarged token.
	var ring_pose := Transform3D(Basis.from_euler(FreeCord.HANG_ANGLES*PI/180.),FreeCord.HANG)
	var eye := ring_pose*(Vector3(.0036,.073,.0)*FreeCord.SCALE)
	var forward := ring_pose.basis.z
	var cut := eye-forward*.090
	var trunk := cut-forward*.081+Vector3(-.062,.007,0)
	_beam(self,Vector3(-.63,.49,-.13),trunk,.028,WOOD.lightened(.12))
	_beam(self,trunk,cut,.010,WOOD)
	_beam(self,trunk,trunk+Vector3(-.11,.10,-.018),.014,WOOD)
	_fresh_wood=_beam(self,cut-forward*.002,cut+forward*.0008,.0092,Color("#a59170"))
	_fresh_wood.hide()
	_gesture.position=cut
	_beam(_gesture,Vector3.ZERO,forward*.119,.0085,WOOD.lightened(.13))
	_beam(_gesture,forward*.101,forward*.133+Vector3(.006,-.018,.009),.0036,WOOD.lightened(.16))
	if ResourceLoader.exists(FreeCord.SCENE,"PackedScene"):
		var insert := load(FreeCord.SCENE) as PackedScene
		if insert != null:
			_cut = insert.instantiate() as FreeCord
			add_child(_cut)
			_cut.bind(cut,_gesture,_subject,_fresh_wood)
			get_viewport().size_changed.connect(_frame_cut)


func _cut_thorn() -> void:
	if not is_instance_valid(_cut) or _subject.get_child_count()==0:
		_settle_crow()
		return
	_showing_cut=true
	_cut.show()
	_cut.frame(_camera,FreeCord.HANG)
	if _still or _manual:
		_cut.still()
		return
	_cut.wind_to(0.)
	_move=create_tween()
	_move.tween_method(_wind_cut,0.,FreeCord.LENGTH,FreeCord.LENGTH)
	_move.tween_callback(_settle_crow)


func showing_cut() -> bool:
	return _showing_cut


func reveal_crow() -> void:
	if not _showing_cut: return
	if _move != null and _move.is_valid(): _move.kill()
	_settle_crow()


func _wind_cut(t: float) -> void:
	_cut.wind_to(t)
	frame_changed.emit()


func _frame_cut() -> void:
	if _showing_cut: _cut.frame(_camera,FreeCord.HANG)


func _settle_crow() -> void:
	_showing_cut=false
	_gesture.hide()
	_fresh_wood.show()
	if is_instance_valid(_cut): _cut.hide()
	_turn(FreeCord.FREE,FreeCord.FREE_ANGLES,false)
	if _subject.get_child_count()>0:
		var keepsake:=_subject.get_child(0) as Node3D
		CrowEye.frame(_camera,keepsake.global_transform)
	else:
		_camera.look_at_from_position(Vector3(.03,.41,1.14),FreeCord.FREE,Vector3.UP)
	frame_changed.emit()
	crow_revealed.emit()


func _lay_ledger() -> void:
	preload("res://scripts/views/novel/brams_freight_book.gd").lay(_subject, _gesture)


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


func _beam(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.height = from.distance_to(to)
	cylinder.top_radius = radius * 0.89
	cylinder.bottom_radius = radius
	cylinder.radial_segments = 6
	cylinder.rings = 0
	var piece := _mesh(parent, cylinder, (from + to) * 0.5, _material(color))
	piece.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	return piece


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
