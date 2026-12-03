extends SkeletonModifier3D

## Runs after the same resident/player rig's native animation. Never takes
## locomotion or moves the root, and never makes a second pair of hands.
const IK = preload("res://scripts/views/character_arm_ik.gd")

var rig: Skeleton3D
var driver: Node
var shoulder_l: int
var shoulder_r: int
var right: Dictionary
var left: Dictionary
var recipient:=false
var update_contact: Callable

static func prepare(actor: Node3D, is_kael: bool):
	if not is_instance_valid(actor) or not actor.is_visible_in_tree(): return null
	var source:=actor.find_child("P01_MotionFittedAssembly" if is_kael else "C05_MotionFittedAssembly",true,false) as MeshInstance3D
	if source==null or source.skin==null or source.mesh==null or not source.is_visible_in_tree(): return null
	var animation: Node=actor.animation_driver if is_kael else actor.find_child("CharacterAnimationDriver",true,false)
	if animation==null or not animation.is_valid() or animation.dead or animation.story_dialogue_active: return null
	if not is_kael and (animation.distance_suspended or animation.has_active_action()): return null
	var skeleton:=source.get_node_or_null(source.skeleton) as Skeleton3D
	if skeleton==null or skeleton!=animation.get_skeleton() or not skeleton.can_process(): return null
	var lhs:=IK.bind_gripping_hand(skeleton,"l",-1.)
	var rhs:=IK.bind_gripping_hand(skeleton,"r",1.)
	if lhs.is_empty() or rhs.is_empty(): return null
	var fitted:=new()
	fitted.rig=skeleton
	fitted.driver=animation
	fitted.right=rhs
	fitted.left=lhs
	fitted.shoulder_l=int(lhs.upper)
	fitted.shoulder_r=int(rhs.upper)
	fitted.recipient=is_kael
	return fitted

static func free_left(player: CharacterBody3D) -> bool:
	var items: Node=player.equipment_loadout
	if not is_instance_valid(items) or items.is_transitioning() or items.bow_drawn or not player.sword_sheathed or player.bow_aiming: return false
	if player.has_node("NovelBurden") or not is_instance_valid(player.animation_driver): return false
	var skeleton:=player.animation_driver.get_skeleton() as Skeleton3D
	if skeleton==null: return false
	for child: Node in skeleton.get_children():
		var socket:=child as BoneAttachment3D
		if socket==null or socket.bone_name!=&"hand_l": continue
		for raw: Node in socket.find_children("*","GeometryInstance3D",true,false):
			if raw.is_visible_in_tree() and raw.layers!=0: return false
	return true

func reach(arm: Dictionary) -> float:
	var elbow:=IK.world(rig,arm.lower)
	return elbow.distance_to(IK.world(rig,arm.upper))+elbow.distance_to(IK.world(rig,arm.hand))

func across() -> Vector3:
	return (IK.world(rig,shoulder_r)-IK.world(rig,shoulder_l)).slide(Vector3.UP).normalized()

func front() -> Vector3:
	return (driver.get_visible_forward() as Vector3).slide(Vector3.UP).slide(across()).normalized()

func _process_modification() -> void:
	if active and is_instance_valid(rig) and update_contact.is_valid():
		update_contact.call(self)

func retire() -> void:
	active=false
	update_contact=Callable()
	if get_parent()==null: free()
	else: queue_free()
