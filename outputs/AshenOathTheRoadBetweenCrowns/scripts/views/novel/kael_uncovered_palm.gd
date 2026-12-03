extends SkeletonModifier3D

const IK = preload("res://scripts/views/character_arm_ik.gd")
const ART := "res://assets/characters/"
const BARE_BODY := ART+"kael_hand_exam_body.res"
const HAND := ART+"kael_uncovered_right_hand.res"
const SCARS := ART+"kael_oath_scars.res"
const HEAT := ART+"kael_oath_heat_mark.res"

var rig: Skeleton3D
var body: MeshInstance3D
var arm: Dictionary
var across := Vector3.ZERO
var front := Vector3.ZERO
var lens := Vector3.ZERO
var contact := Vector3.ZERO
var wrist_center := Vector3.ZERO
var resting := Basis.IDENTITY
var local_palm := Vector3.ZERO
var local_axes := Basis.IDENTITY
var fingers: Array[Dictionary] = []
var turn := 0.
var recoil := 0.
var original: Mesh
var uncovered: ArrayMesh
var overrides: Array[Material] = []
var expressions := PackedFloat32Array()
var layers_before := {}
var additions: Array[MeshInstance3D] = []

static func available() -> bool:
	for path in [BARE_BODY,HAND,SCARS,HEAT]:
		if not ResourceLoader.exists(path,"ArrayMesh"): return false
	return true

func fit(player: Node) -> bool:
	var driver: Node=player.animation_driver
	if driver==null or not driver.is_valid() or driver.dead or driver.has_active_action(): return false
	body=driver.character_root.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	rig=driver.get_skeleton() as Skeleton3D
	if body==null or body.mesh==null or body.skin==null or rig==null: return false
	arm=IK.bind_gripping_hand(rig,"r",1.)
	var opposite := rig.find_bone("upperarm_l")
	if arm.is_empty() or opposite<0: return false
	var marks := load(SCARS) as ArrayMesh
	uncovered=load(BARE_BODY) as ArrayMesh
	if marks==null or uncovered==null or uncovered.get_surface_count()!=body.mesh.get_surface_count(): return false
	var pad_out: Vector3=marks.get_meta("palm_out")
	local_palm=marks.get_meta("palm_center")
	var along := (Vector3(arm.palm)).slide(pad_out).normalized()
	if along.is_zero_approx() or pad_out.is_zero_approx(): return false
	local_axes=Basis(along.cross(pad_out).normalized(),along,pad_out.normalized())
	var shoulder := IK.world(rig,arm.upper)
	var elbow := IK.world(rig,arm.lower)
	var reach := elbow.distance_to(shoulder)+elbow.distance_to(IK.world(rig,arm.hand))
	across=(shoulder-IK.world(rig,opposite)).slide(Vector3.UP).normalized()
	front=driver.get_visible_forward().slide(Vector3.UP).slide(across).normalized()
	if reach<.25 or front.is_zero_approx() or across.is_zero_approx(): return false
	lens=(across*.85+front*.52).normalized()
	contact=shoulder+front*reach*.49+across*reach*.15-Vector3.UP*reach*.66
	resting=rig.get_bone_global_rest(arm.hand).basis
	for digit in ["index","middle","ring","pinky","thumb"]:
		for k in range(1,4):
			var i := rig.find_bone("%s_0%d_r"%[digit,k])
			if i<0: continue
			var axis := (rig.get_bone_global_rest(i).basis.inverse()*resting*along.cross(pad_out)).normalized()
			var angle := .055 if digit in ["index","thumb"] else (.12 if digit=="middle" else .18)
			var guard: float = {"thumb":.14,"index":.26,"middle":.43,"ring":.47,"pinky":.39}[digit]
			fingers.append({"bone":i,"base":rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion(),
				"axis":axis,"bend":angle*(.65 if k==3 else 1.),"guard":guard*(.72 if k==3 else 1.)})
	wrist_center=desired_wrist(1.).origin
	return true

func desired_wrist(fraction: float, withdrawal: float = 0.) -> Transform3D:
	# Roll around the forearm, opening the palm toward the lamp.
	var palm_out := (Vector3.UP*lerpf(.91,.65,fraction)+lens*lerpf(.40,.76,fraction)).normalized()
	palm_out = palm_out.rotated(front,-.38*withdrawal*signf(front.cross(palm_out).dot(lens)))
	var fingertips := (front*.96-across*.23).slide(palm_out).normalized()
	var basis := Basis(fingertips.cross(palm_out),fingertips,palm_out)*local_axes.inverse()
	var scale_at_hand := (rig.global_basis*rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	var back := (-front*.067 + across*.019 + Vector3.UP*.033)*smoothstep(.10,1.,withdrawal)
	return Transform3D(basis,contact+back-basis*(scale_at_hand*local_palm))

func uncover(stage: Node3D, fresh: bool) -> void:
	original=body.mesh
	for i in original.get_surface_count(): overrides.append(body.get_surface_override_material(i))
	for i in body.get_blend_shape_count(): expressions.append(body.get_blend_shape_value(i))
	var original_materials: Array[Material]=[]
	for i in original.get_surface_count(): original_materials.append(body.get_active_material(i))
	body.mesh=uncovered
	for i in original_materials.size(): body.set_surface_override_material(i,original_materials[i])
	for i in mini(expressions.size(),body.get_blend_shape_count()): body.set_blend_shape_value(i,expressions[i])
	_piece(HAND,original_materials[3])
	_piece(SCARS)
	if fresh: _piece(HEAT)
	# A weapon already drawn stays in the player's loadout during the close shot.
	for socket in rig.get_children():
		if not socket is BoneAttachment3D or socket.bone_name not in [&"hand_r",&"hand_l"]: continue
		for item in socket.find_children("*","GeometryInstance3D",true,false):
			var gear := item as GeometryInstance3D
			if gear.layers!=0 and gear.is_visible_in_tree():
				layers_before[gear]=gear.layers
				gear.layers=0
	rig.add_child(self)
	stage.tree_exiting.connect(cover,CONNECT_ONE_SHOT)

func _piece(path: String, finish: Material=null) -> void:
	var ink := MeshInstance3D.new()
	ink.mesh=load(path) as ArrayMesh
	ink.skin=body.skin
	ink.layers=body.layers
	ink.cast_shadow=body.cast_shadow
	ink.custom_aabb=body.get_aabb()
	if finish!=null: ink.set_surface_override_material(0,finish)
	body.add_child(ink)
	ink.skeleton=ink.get_path_to(rig)
	additions.append(ink)

func _process_modification() -> void:
	var wrist := desired_wrist(turn,recoil)
	IK.solve(rig,arm,wrist.origin,across,wrist.basis,across*.62-Vector3.UP*.77,1.)
	for finger in fingers:
		var angle: float = finger.bend + finger.guard*smoothstep(0.,.76,recoil)
		rig.set_bone_pose_rotation(finger.bone,finger.base*Quaternion(finger.axis,angle))

func cover() -> void:
	active=false
	for piece in additions:
		if is_instance_valid(piece):
			piece.hide()
			piece.queue_free()
	for item in layers_before:
		if is_instance_valid(item) and item.layers==0: item.layers=layers_before[item]
	if is_instance_valid(body) and original!=null and body.mesh==uncovered:
		body.mesh=original
		for i in overrides.size(): body.set_surface_override_material(i,overrides[i])
		for i in expressions.size(): body.set_blend_shape_value(i,expressions[i])
	queue_free()
