extends Node3D

signal reached_the_stones

const BASE := "res://assets/narrative_props/prologue/"
const SCENE := BASE+"sella_and_oren_on_the_road.tscn"
const CAPTION := "“Are we in trouble?” Oren asks. Sella puts an arm around him. “I’m cross about the paint.” He leans against her."
const FOLLOW := "Follow the mare"
const DURATION := 5.4

@onready var boy: MeshInstance3D = $Oren
@onready var mother: MeshInstance3D = $Sella
@onready var parcel: Node3D = $Oren/Crow
@onready var cart: Node3D = $WagonFromYard/Cart
@onready var camera: Camera3D = $Shot
var screen: SubViewport
var start := Vector3.ZERO
var advance := false
var child_hold := -1
var mother_hold := -1
var around_his_back := -1
var shiver := -1
var left_wheel: Node3D
var right_wheel: Node3D
var wheel_radius := .4
var framed := false
var ride: Tween
var distance_on_road := 0.
var cloth_back := 0.
var palm := Vector3.ZERO
var palm_held := Vector3.ZERO
var palm_shiver := Vector3.ZERO
var palm_normal := Vector3.UP
var held_normal := Vector3.UP

static func available() -> bool:
	return ResourceLoader.exists(BASE+"oren_under_anwens_shawl.res","ArrayMesh") and ResourceLoader.exists(BASE+"sella_holds_oren.res","ArrayMesh") and ResourceLoader.exists(SCENE,"PackedScene")

func begin(view: SubViewport, reduced: bool, automatic: bool) -> void:
	screen = view
	advance = automatic and not reduced
	# This is Bram's loaded wagon. Its original bed, salt barrels and axle
	# travel together after leaving the rented room and its window behind.
	cart.reparent(self,false)
	$WagonFromYard.free()
	var seat := cart.get_node("Seat") as Marker3D
	var edge := cart.get_node("BoardEdge") as Marker3D
	var slope := atan2(seat.position.y-edge.position.y,seat.position.z-edge.position.z)
	boy.reparent(cart,false)
	boy.basis = Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,slope)
	boy.position = edge.position-boy.basis*Vector3(boy.mesh.get_meta("board_edge"))
	boy.position.x = seat.position.x-(boy.basis*Vector3(boy.mesh.get_meta("seat"))).x
	mother.reparent(cart,false)
	mother.transform = boy.transform.translated_local(mother.mesh.get_meta("child_offset"))
	_dress_sella()
	var wrapping := parcel.get_node("FoldedGreyCloth") as MeshInstance3D
	cloth_back = (wrapping.transform*wrapping.get_aabb()).position.z
	palm = boy.mesh.get_meta("palm")
	palm_held = boy.mesh.get_meta("palm_held")
	palm_shiver = boy.mesh.get_meta("palm_shiver")
	palm_normal = boy.mesh.get_meta("palm_out")
	held_normal = boy.mesh.get_meta("palm_out_held")
	child_hold = boy.find_blend_shape_by_name(&"HoldClose")
	mother_hold = mother.find_blend_shape_by_name(&"HoldClose")
	around_his_back = mother.find_blend_shape_by_name(&"AroundHisBack")
	shiver = boy.find_blend_shape_by_name(&"Shiver")
	left_wheel = cart.get_node("LeftWheel")
	right_wheel = cart.get_node("RightWheel")
	wheel_radius = cart.get_meta("wheel_radius")
	start = cart.position
	if reduced:
		_pose(1.,0.,0.,0.)
		return
	_tick(0.)
	ride = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	ride.tween_method(_tick,0.,DURATION,DURATION)
	if advance: ride.tween_callback(_reach_stones)

func hold_view() -> void:
	advance = false

func _reach_stones() -> void:
	if advance: reached_the_stones.emit()

func prefer_still(reduced: bool) -> void:
	if reduced and ride != null and ride.is_running():
		ride.kill()
		_pose(1.,0.,0.,distance_on_road)

func _dress_sella() -> void:
	var original := load(BASE+"sella_on_the_tailboard.res") as ArrayMesh
	var dress := mother.mesh as ArrayMesh
	if original == null or dress == null: return
	for i in dress.get_surface_count():
		var surface := original.surface_find_by_name(dress.surface_get_name(i))
		if surface >= 0: mother.set_surface_override_material(i,original.surface_get_material(surface))

func _tick(seconds: float) -> void:
	# Two uneven catches of the shoulders, then the weight settles into
	# Sella's arm. Her arm and the yielding wool use one contact fraction.
	var first := smoothstep(.39,.55,seconds)*(1.-smoothstep(.55,.84,seconds))
	var second := smoothstep(.88,1.05,seconds)*(1.-smoothstep(1.05,1.37,seconds))*.63
	var lift := smoothstep(1.16,2.29,seconds)
	var hold := smoothstep(2.29,3.64,seconds)
	_pose(hold,lift*(1.-hold),(first+second)*(1.-hold),.37*seconds/DURATION)

func _pose(hold: float, lifted: float, chill: float, travelled: float) -> void:
	boy.set_blend_shape_value(child_hold,hold)
	boy.set_blend_shape_value(shiver,chill)
	mother.set_blend_shape_value(mother_hold,hold)
	mother.set_blend_shape_value(around_his_back,lifted)
	distance_on_road = travelled
	# Carry the same closed grey wrapping Sella just checked at the gate.
	# Both relative shape offsets come from the skin beneath its back face.
	var contact := palm.lerp(palm_held,hold)+(palm_shiver-palm)*chill
	var up := palm_normal.slerp(held_normal,hold).normalized()
	var across := Vector3.RIGHT.slide(up).normalized()
	parcel.transform = Transform3D(Basis(across,up.cross(across),up),contact-up*cloth_back)
	var previous := cart.global_position
	cart.position = start+Vector3.BACK*travelled
	var roll := travelled/wheel_radius
	left_wheel.rotation.x = roll
	right_wheel.rotation.x = roll
	if framed: camera.global_position += cart.global_position-previous
	else: frame()
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE

func frame() -> void:
	if not is_instance_valid(screen): return
	var size := screen.get_visible_rect().size
	if size.x < 1. or size.y < 1.: return
	var eyes := boy.to_global(boy.mesh.get_meta("eyes"))
	var settled := boy.to_global(boy.mesh.get_meta("eyes_held"))
	var mother_eyes := mother.to_global(mother.mesh.get_meta("eyes"))
	var nearer := mother.to_global(mother.mesh.get_meta("eyes_held"))
	var hand := mother.to_global(mother.mesh.get_meta("palm_held"))
	var focus := eyes.lerp(settled,.5).lerp(mother_eyes.lerp(nearer,.5),.48).lerp(hand,.22)
	var direction := (boy.global_basis*Vector3(-.23,.105,1.)).normalized()
	var right := Vector3.UP.cross(direction).normalized()
	var up := direction.cross(right).normalized()
	var aspect := size.x/size.y
	camera.keep_aspect = Camera3D.KEEP_WIDTH if aspect < 1. else Camera3D.KEEP_HEIGHT
	var span := tan(deg_to_rad(camera.fov*.5))
	var distance := .98
	for mark: Vector3 in [eyes,settled,mother_eyes,nearer,hand,boy.to_global(boy.mesh.get_meta("palm"))]:
		var offset := mark-focus
		var horiz := (absf(offset.dot(right))+.100)/(span*maxf(aspect,1.))
		var vert := (absf(offset.dot(up))+.125)/(span/minf(aspect,1.))
		distance = maxf(distance,offset.dot(direction)+maxf(horiz,vert))
	camera.look_at_from_position(focus+direction*distance,focus,Vector3.UP)
	framed = true
