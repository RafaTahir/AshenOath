extends Node3D

signal covered

const BASE := "res://assets/narrative_props/prologue/"
const SCENE := BASE+"sella_covers_orens_hand.tscn"
const CAPTION := "Oren lifts the corner of Anwen’s shawl. “Mam, do you think it’ll dry?” Sella pulls the wool back over his hand. “Keep it covered.”"
const DURATION := 5.2
const OLD_WRAP := "res://assets/narrative_props/crow/OldWrapping.res"
const SELLA_PALETTE := BASE+"sella_on_the_tailboard.res"

@onready var boy: MeshInstance3D = $Oren
@onready var mother: MeshInstance3D = $Sella
@onready var hands: MeshInstance3D = $MovingWool
@onready var parcel: Node3D = $Parcel
@onready var wrapping: MeshInstance3D = $Parcel/FoldedGreyCloth
@onready var token: Node3D = $Parcel/OrenShrineCrow
@onready var camera: Camera3D = $Shot

var screen: SubViewport
var motion: Tween
var elapsed := 0.
var finished := false
var shapes := PackedInt32Array()

static func available() -> bool:
	return ResourceLoader.exists(SCENE,"PackedScene") and ResourceLoader.exists(BASE+"hands_at_the_shawl.res","ArrayMesh") and ResourceLoader.exists(BASE+"grey_crow_wrapping_parted.res","ArrayMesh")

func begin(view: SubViewport,reduced: bool) -> void:
	screen = view
	# The previous ride used these very same boards and the youngster's held
	# palm. Keep the stopped wheels, sleeves, and package where they came to rest.
	var cart: Node3D = $WagonFromYard/Cart
	cart.reparent(self,false)
	$WagonFromYard.free()
	var seat := cart.get_node("Seat") as Marker3D
	var edge := cart.get_node("BoardEdge") as Marker3D
	boy.reparent(cart,false)
	var slope := atan2(seat.position.y-edge.position.y,seat.position.z-edge.position.z)
	boy.basis = Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,slope)
	boy.position = edge.position-boy.basis*Vector3(boy.mesh.get_meta("board_edge"))
	boy.position.x=seat.position.x-(boy.basis*Vector3(boy.mesh.get_meta("seat"))).x
	mother.reparent(cart,false)
	mother.transform = boy.transform.translated_local(mother.mesh.get_meta("child_offset"))
	hands.reparent(boy,false)
	parcel.reparent(boy,false)
	boy.set_blend_shape_value(boy.find_blend_shape_by_name(&"HoldClose"),1.)
	mother.set_blend_shape_value(mother.find_blend_shape_by_name(&"HoldClose"),1.)
	_bind_clothes()
	var original := load(OLD_WRAP) as ArrayMesh
	for s in original.get_surface_count():
		wrapping.set_surface_override_material(s,original.surface_get_material(s))
	var palm: Vector3 = boy.mesh.get_meta("palm_held")
	var up: Vector3 = Vector3(boy.mesh.get_meta("palm_out_held")).normalized()
	var across := Vector3.RIGHT.slide(up).normalized()
	parcel.transform = Transform3D(Basis(across,up.cross(across),up),palm-up*original.get_aabb().position.z)
	token.rotation.z = float(wrapping.mesh.get_meta("inside_turn"))
	for name_key: StringName in [&"LiftCorner",&"TakeCorner",&"KeepCovered"]:
		shapes.append(hands.find_blend_shape_by_name(name_key))
	frame()
	if reduced:
		_pose(0.,1.,0.)
		return
	_tick(0.)
	motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motion.tween_method(_tick,0.,DURATION,DURATION)
	motion.tween_callback(_settled)

func _bind_clothes() -> void:
	var sella_materials := load(SELLA_PALETTE) as ArrayMesh
	var boy_materials := boy.mesh as ArrayMesh
	var sella_mesh := mother.mesh as ArrayMesh
	for i in sella_mesh.get_surface_count():
		var slot := sella_materials.surface_find_by_name(sella_mesh.surface_get_name(i))
		if slot>=0: mother.set_surface_override_material(i,sella_materials.surface_get_material(slot))
	# Draw a single set of hands and sleeves. Untouched hair, trousers, seated
	# skirt and faces keep their original held pose and their original palette.
	var hidden := StandardMaterial3D.new()
	hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hidden.albedo_color = Color(0.,0.,0.,0.)
	hidden.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var moving := hands.mesh as ArrayMesh
	for s in moving.get_surface_count():
		var key := moving.surface_get_name(s)
		var is_boy := key.begins_with("boy_")
		var name_key := key.trim_prefix("boy_") if is_boy else key.trim_prefix("mother_")
		var figure := boy if is_boy else mother
		var material_source := boy_materials if is_boy else sella_materials
		var figure_mesh := figure.mesh as ArrayMesh
		var index := figure_mesh.surface_find_by_name(name_key)
		var finish := material_source.surface_find_by_name(name_key)
		if index>=0 and finish>=0:
			hands.set_surface_override_material(s,material_source.surface_get_material(finish))
			figure.set_surface_override_material(index,hidden)

func _tick(seconds: float) -> void:
	elapsed=seconds
	var lift := smoothstep(.24,1.22,seconds)
	var take := smoothstep(1.65,2.43,seconds)
	var fold := smoothstep(2.52,3.55,seconds)
	_pose(lift*(1.-take),take*(1.-fold),fold)

func _pose(lift: float,take: float,fold: float) -> void:
	hands.set_blend_shape_value(shapes[0],lift)
	hands.set_blend_shape_value(shapes[1],take)
	hands.set_blend_shape_value(shapes[2],fold)
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE

func _settled() -> void:
	if finished: return
	finished=true
	covered.emit()

func prefer_still(reduced: bool = true) -> void:
	if not reduced or motion == null or not motion.is_running(): return
	motion.kill()
	if elapsed<2.52: _pose(0.,1.,0.)
	else: _pose(0.,0.,1.)

func frame() -> void:
	if not is_instance_valid(screen) or not is_instance_valid(token): return
	var size := screen.get_visible_rect().size
	if size.x<=0. or size.y<=0.: return
	var eye := token.to_global(wrapping.mesh.get_meta("eye"))
	var direction := (parcel.global_basis*Vector3(wrapping.mesh.get_meta("view_from"))).normalized()
	var aspect := size.x/size.y
	camera.keep_aspect = Camera3D.KEEP_WIDTH if aspect<1. else Camera3D.KEEP_HEIGHT
	var aim := eye.lerp(boy.to_global(Vector3(.055,.380,.160)),.57)
	var distance := .355
	# Put the lens on the ray through the actual paint, even when the focus
	# point is composed a little to the side to make room for the mother's cuff.
	camera.look_at_from_position(eye+direction*distance,aim,-boy.global_basis.z.normalized())
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE
