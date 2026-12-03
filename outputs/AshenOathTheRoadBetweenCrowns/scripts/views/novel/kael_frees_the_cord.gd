extends Node3D

## All points use the inspection's enlarged miniature stage. The glove, grip
## and original crow share one scale. Only the severed thorn comes loose.
const SCENE := "res://assets/narrative_props/wychwood/kael_frees_the_cord.tscn"
const SCALE := 3.3
const HANG := Vector3(0,.19,0)
const FREE := Vector3(0,.143,0)
const HANG_ANGLES := Vector3(4,60,-24)
const FREE_ANGLES := Vector3(3,-29,14)
const HOLD_CUT := .57
const LENGTH := 1.48

@export var p01_palette: ArrayMesh
@onready var hand: MeshInstance3D = $RightHand
var wood := Vector3.ZERO
var contact: Transform3D
var branch: Node3D
var crow: Node3D
var fresh_wood: Node3D

func _ready() -> void:
	var model := hand.mesh as ArrayMesh
	for i in model.get_surface_count():
		var material_id := p01_palette.surface_find_by_name(model.surface_get_name(i))
		if material_id>=0:
			hand.set_surface_override_material(i,p01_palette.surface_get_material(material_id))

func bind(cut: Vector3, twig: Node3D, subject: Node3D, wood_end: Node3D) -> void:
	wood=cut
	branch=twig
	crow=subject
	fresh_wood=wood_end
	var angle:=Basis.from_euler(Vector3(.86,-.17,-.20)).scaled(Vector3.ONE*SCALE)
	var steel: Vector3=hand.mesh.get_meta("wood_contact")
	contact=Transform3D(angle,wood-angle*steel)
	hide()

func wind_to(t: float) -> void:
	# The first part holds the join and the original, unbroken cord in the
	# same picture. The short twig clears the loop before the token settles.
	var arriving:=1.-smoothstep(.03,.55,t)
	var leaving:=smoothstep(.70,1.35,t)
	var parted:=smoothstep(.545,.96,t)
	var settle:=smoothstep(.71,1.37,t)
	var travel:=Vector3(.051,.095,.022)*arriving+Vector3(.19,.071,.13)*leaving
	transform=contact
	position+=travel
	branch.position=wood+Vector3(.024,-.104,-.096)*parted
	branch.rotation=Vector3(-.69,.19,-.53)*parted
	fresh_wood.visible=t>=.545
	crow.position=HANG.lerp(FREE,settle)
	var first:=Basis.from_euler(HANG_ANGLES*PI/180.).get_rotation_quaternion()
	var last:=Basis.from_euler(FREE_ANGLES*PI/180.).get_rotation_quaternion()
	crow.quaternion=first.slerp(last,settle)

func still() -> void:
	transform=contact
	position+=Vector3(.018,.009,.011)
	branch.position=wood+Vector3(.012,-.034,-.044)
	branch.rotation=Vector3(-.28,.08,-.18)
	fresh_wood.show()
	crow.position=HANG+Vector3(0,-.025,0)
	crow.rotation_degrees=HANG_ANGLES+Vector3(.0,-5.,-3.)

func frame(camera: Camera3D, token_at_rest: Vector3) -> void:
	# Anchor the picture on the original cord and the thumb. Include the
	# cuff entrance so the hand reads as Kael reaching from beside the cart.
	var dir:=Vector3(.12,.28,1.).normalized()
	var right:=Vector3.UP.cross(dir).normalized()
	var up:=dir.cross(right)
	var wrist: Vector3=contact*Vector3(hand.mesh.get_meta("wrist"))
	var thumb: Vector3=contact*Vector3(hand.mesh.get_meta("thumb"))
	var little: Vector3=contact*Vector3(hand.mesh.get_meta("pinky"))
	var centre:=wood.lerp(thumb,.53).lerp(token_at_rest,.15)
	var size:=get_viewport().get_visible_rect().size
	var aspect:=maxf(.24,size.x/maxf(size.y,1.))
	camera.keep_aspect=Camera3D.KEEP_WIDTH if aspect<1. else Camera3D.KEEP_HEIGHT
	var span:=tan(deg_to_rad(camera.fov*.5))
	var distance:=.70
	for pt: Vector3 in [wood,wood+Vector3(-.10,0,0),thumb,little,wrist,token_at_rest]:
		var delta:=pt-centre
		var h:float=(absf(delta.dot(right))+.083)/(span*maxf(aspect,1.))
		var v:float=(absf(delta.dot(up))+.077)/(span/minf(aspect,1.))
		distance=maxf(distance,delta.dot(dir)+maxf(h,v))
	camera.look_at_from_position(centre+dir*distance,centre,Vector3.UP)
