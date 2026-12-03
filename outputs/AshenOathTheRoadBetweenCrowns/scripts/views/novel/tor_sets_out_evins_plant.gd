extends Node3D

const BASE := "res://assets/narrative_props/greyfen/"
const SCENE := BASE + "tor_sets_out_evins_plant.tscn"
const ORIGINAL_STEP := ^"OpeningCareScene/opening_cup_pickup/StoneStep"
const CARE_OFFSET := Vector3(-.85, 0., 1.4)
const STEP_BEARING := PI*.5

@onready var smith: MeshInstance3D = $Tor
@onready var vessel: MeshInstance3D = $EvinsPlant
@onready var substitute: MeshInstance3D = $WornShrineStep
var lowered := -1
var open := -1
var turned := -1
var held: Vector3
var seated: Vector3


static func passage() -> Dictionary:
	for path: String in ["tor_sets_out_evins_plant.res", "evins_dead_plant.res", "evins_doorstep.res", "tor_sets_out_evins_plant.tscn"]:
		if not ResourceLoader.exists(BASE + path): return {}
	return {"shots":[
		{"subject":"node:ThePotInTheLight","framing":"insert","axis":Vector3(1.,0.,-.32),
			"target_height":0., "distance":.79, "elevation_degrees":13., "include_player":false, "seconds":3.8,
			"caption":"Tor sets Evin’s dead plant outside in the light, its stalk still tied to a little support. “Won’t bring it back,” he says."},
		{"subject":"node:TorBesideTheStep","framing":"reaction","axis":Vector3(1.,0.,-.41),
			"target_height":0., "distance":1.50, "elevation_degrees":7., "include_player":false, "seconds":3.7,
			"caption":"“I know,” Anwen says. Tor draws his hands back from the rim. “The pot’s sound. Somebody might use it.”"}
	]}


static func stage(layer: Node, root: Node3D, shot: int, reduced: bool) -> void:
	if not ResourceLoader.exists(SCENE,"PackedScene"): return
	var packed := load(SCENE) as PackedScene
	if packed == null: return
	var zone := layer.game.zone_root as Node3D
	if not is_instance_valid(zone): return
	var work: Variant = packed.instantiate()
	root.add_child(work)
	var stone := zone.get_node_or_null(ORIGINAL_STEP) as MeshInstance3D
	var usable := is_instance_valid(stone) and stone.is_visible_in_tree() and stone.mesh != null
	if usable:
		# Use the same physical surface that held the waiting water cup. The
		# pot stands 159 mm to its side and never borrows the cup or its state.
		var box := stone.get_aabb()
		work.global_transform = Transform3D(Basis(Vector3.UP,STEP_BEARING), stone.to_global(Vector3(0.,box.end.y,0.)) - Vector3.UP*.200)
	else:
		var anchor := zone.find_child("AnwenAnchor",true,false) as Node3D
		var place := anchor.to_global(CARE_OFFSET) if is_instance_valid(anchor) else zone.to_global(Vector3(2.,0.,-5.)+CARE_OFFSET)
		work.global_transform = Transform3D(Basis(Vector3.UP,STEP_BEARING),place)
	work.show_setting(shot,reduced,usable)


func show_setting(shot: int, reduced: bool, original_step: bool) -> void:
	substitute.visible = not original_step
	# His final glance is northeast, toward the keeper’s ordinary shrine mark.
	# Keep the physical step on its original east/west axis in both editions.
	substitute.rotation.y = -STEP_BEARING
	lowered = smith.find_blend_shape_by_name(&"SetDown")
	open = smith.find_blend_shape_by_name(&"LetGo")
	turned = smith.find_blend_shape_by_name(&"LooksOver")
	held = smith.mesh.get_meta("pot_held")
	seated = smith.mesh.get_meta("pot_seated")
	var twine: Vector3 = vessel.mesh.get_meta("tie")
	var rim: Vector3 = vessel.mesh.get_meta("rim")
	var eye: Vector3 = smith.mesh.get_meta("eyes_noticed")
	$ThePotInTheLight.position = held.lerp(seated,.63) + twine.lerp(rim,.43)
	$TorBesideTheStep.position = eye.lerp(seated+twine,.37)
	if reduced:
		_pose(1.,1.,1.)
	elif shot == 0:
		_pose(0.,0.,0.)
		var movement := create_tween()
		movement.tween_interval(.31)
		movement.tween_method(_lower,0.,1.,1.66).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_pose(1.,0.,0.)
		var movement := create_tween()
		movement.tween_interval(.14)
		movement.tween_method(_let_go,0.,1.,.80).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		movement.tween_interval(.24)
		movement.tween_method(_notice,0.,1.,.80).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _lower(t: float) -> void:
	_pose(t,0.,0.)


func _let_go(t: float) -> void:
	_pose(1.,t,0.)


func _notice(t: float) -> void:
	_pose(1.,1.,t)


func _pose(down: float, release: float, glance: float) -> void:
	if lowered >= 0: smith.set_blend_shape_value(lowered,down*(1.-release))
	if open >= 0: smith.set_blend_shape_value(open,release*(1.-glance))
	if turned >= 0: smith.set_blend_shape_value(turned,glance)
	vessel.position = held.lerp(seated,down)
