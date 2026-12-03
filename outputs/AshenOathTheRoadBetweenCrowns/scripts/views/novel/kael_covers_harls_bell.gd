extends RefCounted

const Grip = preload("res://scripts/views/novel/elna_bell_grip.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const Props = preload("res://scripts/views/novel/cinematic_short_props.gd")
const Table = preload("res://scripts/builders/novel/tabletop.gd")
const FOLD := &"AroundHarlsBell"
const PALM := Vector3(-.040,.008,-.043)

var kael: CharacterBody3D
var cloak: MeshInstance3D
var still := false
var fold_index := -1
var binds := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var cast_pose := Transform3D.IDENTITY

static func passage() -> Dictionary:
	return {"shots":[{"subject":"node:BellAgainstHisRibs","framing":"insert","seconds":3.35,
		"include_player":true,"distance":.67,"elevation_degrees":9.0,"site_arrangement":new(),
		"caption":"Kael draws his cloak over Harl’s bell and holds it against his ribs."}]}

func bind_site(game: Node, _site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "cemetery" or game.story_state.get_flag("novel_bell_custody","") != "loan": return false
	kael = game.player
	if not Grip.free_left(kael) or Table.keepsake("elna_bell") == null: return false
	cloak = kael.find_child("TravellingCloak",true,false) as MeshInstance3D
	if cloak == null or not cloak.is_visible_in_tree() or cloak.skin == null: return false
	var cloth := cloak.mesh as ArrayMesh
	if cloth == null or not cloth.has_meta("bell_ties"): return false
	fold_index = cloak.find_blend_shape_by_name(FOLD)
	if fold_index < 0: return false
	var hand := Grip.prepare(kael,true) as Grip
	if hand == null: return false
	var ties: Dictionary = cloth.get_meta("bell_ties")
	for slot in cloak.skin.get_bind_count():
		var bone_name := String(cloak.skin.get_bind_name(slot))
		if not ties.has(bone_name): continue
		var bone := hand.rig.find_bone(bone_name)
		if bone < 0: continue
		binds.append(slot)
		bones.append(bone)
		weights.append(float(ties[bone_name]))
	var x: Vector3 = cloth.get_meta("bell_cross")
	var y: Vector3 = cloth.get_meta("bell_axis")
	cast_pose = Transform3D(Basis(x,y,x.cross(y)).orthonormalized(),cloth.get_meta("bell_mouth"))
	shot.axis = (hand.front()*.73-hand.across()*.84).normalized()
	hand.free()
	var settings: Node = game.input_router.settings_manager
	still = settings != null and settings.settings.get("reduced_motion",false)
	return not binds.is_empty() and binds.size() == ties.size()

func dress(stage: Node3D) -> void:
	var hold := Grip.prepare(kael,true) as Grip
	if hold == null: return
	var bell := Props.borrowed_bell()
	if bell == null:
		hold.free()
		return
	stage.add_child(bell)
	var mark := Marker3D.new()
	mark.name = "BellAgainstHisRibs"
	stage.add_child(mark)
	# Use the director's clock so manual captions, pause and Reduced Motion
	# keep the same relationship between the fingers, the iron and the cloth.
	var director := stage.get_parent()
	var original := cloak.get_blend_shape_value(fold_index)
	hold.update_contact = _hold_bell.bind(bell,mark,director)
	hold.rig.add_child(hold)
	_hold_bell(hold,bell,mark,director,false)
	stage.tree_exiting.connect(_release.bind(hold,original),CONNECT_ONE_SHOT)

func _hold_bell(hand: Grip, bell: Node3D, mark: Marker3D, director: Node, move_hand := true) -> void:
	if not is_instance_valid(bell) or not is_instance_valid(cloak) or not bell.is_inside_tree(): return
	var center := Vector3.ZERO
	var shaft := Vector3.ZERO
	var crosswise := Vector3.ZERO
	for i in binds.size():
		var skin_pose := hand.rig.global_transform * hand.rig.get_bone_global_pose(bones[i]) * cloak.skin.get_bind_pose(binds[i]) * cast_pose
		center += skin_pose.origin * weights[i]
		shaft += skin_pose.basis.y * weights[i]
		crosswise += skin_pose.basis.x * weights[i]
	var frame := Basis(crosswise.normalized(),shaft.normalized(),crosswise.cross(shaft).normalized()).orthonormalized()
	var gather := 1.0 if still else smoothstep(.34,2.24,director.elapsed)
	var tuck := 1.0 if still else smoothstep(.66,2.52,director.elapsed)
	var show := hand.front()*.119 - hand.across()*.055 + Vector3.DOWN*.083
	var desired := center + show*(1.-gather)
	if move_hand:
		var held := IK.wrap_hand(hand.rig,hand.left,desired+frame*PALM,frame.x,hand.across(),hand.front(),.021,lerpf(.50,.77,tuck))
		if held.is_finite(): desired = held - frame*PALM
	bell.global_transform = Transform3D(frame,desired)
	cloak.set_blend_shape_value(fold_index,tuck)
	mark.global_position = center + show*.37 + Vector3.UP*.022

func _release(hand: Grip, original: float) -> void:
	if is_instance_valid(cloak): cloak.set_blend_shape_value(fold_index,original)
	if is_instance_valid(hand): hand.retire()
