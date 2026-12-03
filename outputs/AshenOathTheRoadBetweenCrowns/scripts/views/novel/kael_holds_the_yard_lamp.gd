extends SkeletonModifier3D

const IK = preload("res://scripts/views/character_arm_ik.gd")
const BellGrip = preload("res://scripts/views/novel/elna_bell_grip.gd")
# The grip sits on the downturned outside of the original clay lug.
const HANDLE := Vector3(.066,.036,.001)
const POT := Vector3(.219,.001,-.121)

var player: CharacterBody3D
var rig: Skeleton3D
var work: Node3D
var lamp: MeshInstance3D
var left: Dictionary
var shoulder_r := -1

static func free_hand(kael: CharacterBody3D) -> bool:
	return is_instance_valid(kael) and BellGrip.free_left(kael) and not kael.field_tool_aiming \
		and kael.beam_cast_state == "" and not kael.has_node(^"OpeningWaterCup") \
		and not kael.has_node(^"StoryWorkBundle") and not is_instance_valid(kael.animation_driver.story_prop)

static func begin(kael: CharacterBody3D, leather: Node3D, bowl: MeshInstance3D):
	if not free_hand(kael): return null
	var body := kael.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var skeleton := kael.animation_driver.get_skeleton() as Skeleton3D
	if body == null or skeleton == null or body.get_node_or_null(body.skeleton) != skeleton: return null
	var arm := IK.bind_gripping_hand(skeleton,"l",-1.)
	var other := skeleton.find_bone(&"upperarm_r")
	if arm.is_empty() or other < 0: return null
	var pose = new()
	pose.name = "KaelHoldsTheYardLamp"
	pose.player = kael
	pose.rig = skeleton
	pose.left = arm
	pose.shoulder_r = other
	pose.work = leather
	pose.lamp = bowl
	pose.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(pose)
	return pose

func _process_modification() -> void:
	if not is_instance_valid(work) or not is_instance_valid(lamp) or not free_hand(player): return
	var shoulder := IK.world(rig,left.upper)
	var elbow := IK.world(rig,left.lower)
	var span := shoulder.distance_to(elbow)+elbow.distance_to(IK.world(rig,left.hand))
	var across := shoulder.direction_to(IK.world(rig,shoulder_r)).slide(Vector3.UP).normalized()
	var forward: Vector3 = player.animation_driver.get_visible_forward().slide(Vector3.UP).normalized()
	var toward := (work.global_position-shoulder).slide(Vector3.UP).normalized()
	if toward.is_zero_approx() or across.is_zero_approx() or forward.is_zero_approx(): return
	var right := Vector3.UP.cross(toward).normalized()
	var frame := Basis(right,Vector3.UP,toward)
	var goal := shoulder + toward*span*.63 - Vector3.UP*span*.34 - across*.038
	# Keep the clay upright. Kael carries its weight at the handle; his
	# shoulder remains on his own planted body even at maximum Talk range.
	var at := IK.wrap_hand(rig,left,goal,Vector3.UP,across,forward,.008,.64)
	if at.is_finite():
		lamp.global_transform = Transform3D(frame,at-frame*(POT+HANDLE))
		lamp.show()

func retire() -> void:
	active = false
	if is_instance_valid(lamp): lamp.hide()
	queue_free()
