extends "res://scripts/views/mira_hand_fit.gd"

const Contacts = preload("res://scripts/views/novel/nera_wet_hand_contacts.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")

var person: Node3D
var body: MeshInstance3D
var delivery: Node
var reduced := false
var elapsed := 0.0
var retired := false
var palm: Array
var knuckles: Array
var heel: Array
var tips: Array[Array] = []
var droplets: Array[MeshInstance3D] = []
var released := [false,false]
var release_at := PackedVector3Array([Vector3.ZERO,Vector3.ZERO])
static var water: SphereMesh


static func begin(actor: Node3D, speech: Node, source: MeshInstance3D, still: bool):
	if not is_instance_valid(actor) or not is_instance_valid(source) or source.skin == null or source.layers == 0 or not source.is_visible_in_tree(): return null
	var pose = new()
	pose.name = "NeraDriesHerHands"
	pose.person = actor
	pose.body = source
	pose.delivery = speech
	pose.reduced = still
	if not is_instance_valid(speech.driver) or not pose.fit(speech.driver) or source.get_node_or_null(source.skeleton) != pose.rig or not pose._free() or not pose._bind_contacts():
		pose.free()
		return null
	pose.process_mode = Node.PROCESS_MODE_ALWAYS
	pose.rig.add_child(pose)
	pose._make_water()
	source.visibility_changed.connect(pose._visibility)
	return pose


func _free() -> bool:
	if person.get_meta("cast_work_owner",0) or person.get_meta("cast_social_owner",0): return false
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or socket.bone_name not in [&"hand_l",&"hand_r"]: continue
		for prop: GeometryInstance3D in socket.find_children("*","GeometryInstance3D",true,false):
			if prop.is_visible_in_tree() and prop.layers != 0: return false
	return true


func _skin_contact(source: Array) -> Array:
	var result := []
	for row: Array in source:
		var bone := rig.find_bone(row[0])
		if bone < 0: return []
		result.append([bone,row[1],row[2],row[3],row[4]])
	return result


func _bind_contacts() -> bool:
	palm = _skin_contact(Contacts.PALM)
	knuckles = _skin_contact(Contacts.KNUCKLES)
	heel = _skin_contact(Contacts.HEEL)
	tips.append(_skin_contact(Contacts.INDEX))
	tips.append(_skin_contact(Contacts.RING))
	return not (palm.is_empty() or knuckles.is_empty() or heel.is_empty() or tips[0].is_empty() or tips[1].is_empty())


func _skin(mark: Array) -> Transform3D:
	var pos := Vector3.ZERO
	var up := Vector3.ZERO
	var front := Vector3.ZERO
	for row: Array in mark:
		var bone := rig.global_transform*rig.get_bone_global_pose(int(row[0]))
		var weight := float(row[1])
		pos += (bone*Vector3(row[2]))*weight
		up += (bone.basis.inverse().transposed()*Vector3(row[3])).normalized()*weight
		front += (bone.basis*Vector3(row[4])).normalized()*weight
	up = up.normalized()
	front = front.slide(up).normalized()
	return Transform3D(Basis(up.cross(front),up,front),pos)


func _make_water() -> void:
	if water == null:
		water = SphereMesh.new()
		water.radial_segments = 8
		water.rings = 3
		water.radius = .0021
		water.height = .0053
		var wet := StandardMaterial3D.new()
		wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wet.albedo_color = Color(.65,.74,.76,.64)
		wet.roughness = .08
		wet.metallic_specular = .84
		water.material = wet
	for i in 2:
		var bead := MeshInstance3D.new()
		bead.name = "WaterAtIndex" if i == 0 else "WaterAtRing"
		bead.mesh = water
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bead.top_level = true
		bead.hide()
		add_child(bead)
		droplets.append(bead)


func _center() -> Vector3:
	var shoulders := IK.world(rig,arms[0].upper).lerp(IK.world(rig,arms[1].upper),.50)
	return shoulders + (forward*.54 - Vector3.UP*.43 - across*.035)*reach


func compose(camera: Node, game: Node) -> Dictionary:
	if retired or not is_instance_valid(game) or not _free(): return {}
	var clear := {}
	clear[game.player] = .20
	return Frame.compose(game,camera,_center()+Vector3.UP*.015,
		(forward+across*.28+Vector3.UP*.75).normalized(),Vector2(.20,.144),.58,
		"nera_after_the_pump_%d"%person.get_instance_id(),clear)


func _arm_to(arm: Dictionary, mark: Array, target: Vector3, up: Vector3, along: Vector3, amount: float) -> void:
	up = up.normalized()
	along = along.slide(up).normalized()
	var wanted := Basis(up.cross(along),up,along)
	var original_hand := rig.global_transform*rig.get_bone_global_pose(arm.hand)
	var original_mark := _skin(mark)
	var frame := original_hand.basis.orthonormalized().inverse()*original_mark.basis
	var wrist := wanted*frame.inverse()
	var grip := original_hand.affine_inverse()*original_mark.origin
	var destination := target - wrist*(original_hand.basis.get_scale().abs()*grip)
	var side := float(arm.side)
	IK.solve(rig,arm,original_hand.origin.lerp(destination,amount),across,wrist,across*side*.64-Vector3.UP*.80,amount)


func _process_modification() -> void:
	if retired: return
	if not is_instance_valid(delivery) or not delivery.active or not is_instance_valid(person) or person.get_meta("cast_dialogue_owner",0) != delivery.get_instance_id() or not is_instance_valid(body) or not body.is_visible_in_tree() or body.layers == 0 or not is_instance_valid(driver) or driver.dead or driver.distance_suspended or not _free():
		retire()
		return
	var t := 1.15 if reduced else elapsed
	var lifting := 1.0 if reduced else smoothstep(0.0,.43,t)
	var release_hand := 0.0 if reduced else smoothstep(1.59,2.55,t)
	var weight := lifting
	if weight < .001: return
	for arm: Dictionary in arms:
		for digit: Dictionary in arm.fingers:
			var bend := (.23 if digit.digit in ["ring","pinky"] else .085) + .085*release_hand
			var target: Quaternion = digit.rest*Quaternion(digit.axis,bend)
			rig.set_bone_pose_rotation(digit.bone,rig.get_bone_pose_rotation(digit.bone).slerp(target,weight))
	var turn := smoothstep(.52,1.50,t)
	var left_up := (Vector3.UP*.78 + forward*.40 + across*lerpf(.27,.64,turn)).normalized()
	var fingers := (forward*.84 + across*.35 - Vector3.UP*.20).normalized()
	_arm_to(arms[0],palm,_center()-Vector3.UP*.042*release_hand,left_up,fingers,weight)
	# The heel travels across the actual palm to the base of the index and
	# middle fingers. Both sampled locations follow the left wrist's roll.
	var first := _skin(palm)
	var last := _skin(knuckles)
	var contact := first.origin.lerp(last.origin,turn)
	var normal := first.basis.y.lerp(last.basis.y,turn).normalized()
	var clearance := .0012 + (1.0-smoothstep(.25,.66,t))*.037 + release_hand*.007
	# Leave the hands loose at her waist while the player reads the line.
	var held := contact + normal*clearance + (across*.065-Vector3.UP*.026)*release_hand
	_arm_to(arms[1],heel,held,-normal,forward*.62-across*.75-Vector3.UP*.03,weight)
	for i in droplets.size(): _water_on_finger(i,t)


func _water_on_finger(i: int, t: float) -> void:
	var bead := droplets[i]
	var start := 1.32 if i == 0 else 1.58
	var from_skin := _skin(tips[i])
	var at := from_skin.origin + from_skin.basis.y*.0011 - Vector3.UP*.0012
	if not reduced and t >= start:
		if not released[i]:
			released[i] = true
			release_at[i] = at
		var falling := t-start
		if falling > .155:
			bead.hide()
			return
		at = release_at[i] + Vector3.DOWN*(.08*falling+4.6*falling*falling)
	bead.global_position = at
	bead.scale = Vector3.ONE*(.75 if i == 0 else 1.0)
	bead.visible = t >= .26


func _visibility() -> void:
	if not is_instance_valid(body) or not body.is_visible_in_tree(): retire()

func retire() -> void:
	if retired: return
	retired = true
	active = false
	for bead: MeshInstance3D in droplets: bead.hide()
	queue_free()
