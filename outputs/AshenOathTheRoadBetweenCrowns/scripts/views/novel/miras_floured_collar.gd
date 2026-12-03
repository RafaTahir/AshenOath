extends RefCounted

const Apron = preload("res://scripts/mira_stillroom_apron.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")
var wearer: Node3D
var dust: MeshInstance3D
var eyes: PackedInt32Array
var rig: Skeleton3D
var face: Node
var cloth_at: Vector3
var attention := {}
var earlier_expression := ""
var claimed := false

static func project(layer: Node) -> void:
	var mira := Cast.registered_actor(layer.game.zone_root,"mira")
	var visible_now: bool = layer.turns.has("mira_basin")
	var mark := Apron.collar_flour(mira,visible_now)
	if mark == null: return
	mark.set_meta("at_the_basin",visible_now)
	if not mark.has_meta("stitch_direction"): mark.visible = visible_now

static func prepare(mira: Node3D, driver: Node, hands: Vector3) -> Dictionary:
	var mark := Apron.collar_flour(mira,true)
	if mark == null: return {}
	var frame := new()
	frame.wearer = mira
	frame.dust = mark
	frame.rig = mark.get_node_or_null(mark.skeleton) as Skeleton3D
	if frame.rig == null: return {}
	frame.eyes = PackedInt32Array([frame.rig.find_bone("Face_Eye_L"),frame.rig.find_bone("Face_Eye_R")])
	if frame.eyes.has(-1): return {}
	frame.cloth_at = hands
	var forward: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var right := forward.cross(Vector3.UP)
	return {"site_arrangement":frame,"subject":"node:MiraAboveHerCollar","framing":"reaction",
		"axis":(forward+right*.28).normalized(),"distance":.78,"target_height":0.,"include_player":false,
		"seconds":2.95,"caption":"There’s flour caught in Mira’s collar. The corner of her mouth lifts as she looks down at her work."}

## The closely framed blouse is still the travelling C03 mesh. Hold this
## mark across cuts, even if finishing the task has already retired the basin.
func hold(direction: Node) -> void:
	if not is_instance_valid(dust): return
	var owner_id := direction.get_instance_id()
	if dust.get_meta("stitch_direction",0) == owner_id: return
	dust.set_meta("stitch_direction",owner_id)
	dust.show()
	direction.tree_exiting.connect(_put_away.bind(owner_id),CONNECT_ONE_SHOT)

func _put_away(owner_id: int) -> void:
	if is_instance_valid(dust) and dust.get_meta("stitch_direction",0) == owner_id:
		dust.remove_meta("stitch_direction")
		dust.visible = bool(dust.get_meta("at_the_basin",false))

func _pin() -> Vector3:
	var mark: Dictionary = dust.mesh.get_meta("flour_pin")
	var point: Vector3 = mark.point
	var mixed := Vector3.ZERO
	var skin := dust.skin
	for i in 4:
		if mark.weights[i] <= 0.: continue
		var bind: int = mark.bones[i]
		var bone := rig.find_bone(skin.get_bind_name(bind))
		if bone < 0: bone = skin.get_bind_bone(bind)
		if bone < 0: return dust.to_global(point)
		mixed += float(mark.weights[i])*(rig.get_bone_global_pose(bone)*(skin.get_bind_pose(bind)*point))
	return rig.to_global(mixed)

func dress(stage: Node3D) -> void:
	if not is_instance_valid(wearer) or not is_instance_valid(dust) or not is_instance_valid(rig): return
	hold(stage.get_parent())
	var focus := Marker3D.new()
	focus.name = "MiraAboveHerCollar"
	stage.add_child(focus)
	var gaze := rig.to_global(rig.get_bone_global_pose(eyes[0]).origin.lerp(rig.get_bone_global_pose(eyes[1]).origin,.5))
	focus.global_position = gaze.lerp(_pin(),.54)
	if Presence.has_protected_owner(wearer) or not Presence.claim(wearer,"work",get_instance_id()): return
	claimed = true
	wearer.set_meta("cast_work_cancel",Callable(stage.get_parent(),"skip"))
	stage.tree_exiting.connect(_release,CONNECT_ONE_SHOT)
	face = wearer.find_child("CharacterFaceDriver",true,false)
	if not is_instance_valid(face) or not face.valid or face.terminal_dead or face.conversation_active or face.attention_mode == "sleep": return
	attention = face.capture_attention()
	earlier_expression = face.expression
	face.set_focus_point(cloth_at)
	face.set_expression("wry")

func _release() -> void:
	if is_instance_valid(face) and not attention.is_empty() and not face.terminal_dead and not face.conversation_active:
		if face.attention_mode == "point" and face.focus_point.is_equal_approx(cloth_at):
			if face.expression == "wry": face.set_expression(earlier_expression)
			face.restore_attention(attention)
	if claimed and is_instance_valid(wearer): Presence.release(wearer,"work",get_instance_id())
	claimed = false
