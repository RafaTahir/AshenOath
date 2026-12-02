extends SkeletonModifier3D

const IK = preload("res://scripts/views/character_arm_ik.gd")

var actor: CharacterBody3D
var contact: Marker3D
var arm: Dictionary
var weight := 1.0

## Layer a light touch on the ordinary story-offer animation only where Kael's
## own free arm can reach. The player and both rescued workers retain their feet.
static func fit(player: CharacterBody3D, point: Marker3D):
	if not is_instance_valid(player) or not is_instance_valid(player.animation_driver) or not is_instance_valid(point): return null
	if player.equipment_loadout.is_drawn() or player.equipment_loadout.is_transitioning(): return null
	var rig: Skeleton3D = player.animation_driver.get_skeleton()
	if not is_instance_valid(rig): return null
	var best := INF
	var chain := {}
	for suffix: String in ["r", "l"]:
		var upper := rig.find_bone("upperarm_" + suffix)
		var lower := rig.find_bone("lowerarm_" + suffix)
		var hand := rig.find_bone("hand_" + suffix)
		var middle := rig.find_bone("middle_01_" + suffix)
		if mini(mini(upper, lower), mini(hand, middle)) < 0: continue
		var shoulder := IK.world(rig, upper)
		var elbow := IK.world(rig, lower)
		var length := shoulder.distance_to(elbow) + elbow.distance_to(IK.world(rig, hand))
		var distance := shoulder.distance_to(point.global_position)
		if distance >= best or distance > length + 0.15: continue
		best = distance
		chain = {"upper":upper, "lower":lower, "hand":hand, "middle":middle, "length":length, "side":1.0 if suffix == "r" else -1.0}
	if chain.is_empty(): return null
	var modifier := new()
	modifier.name = "SouthYardCupReach"
	modifier.actor = player
	modifier.contact = point
	modifier.arm = chain
	rig.add_child(modifier)
	return modifier

func _process_modification() -> void:
	if not is_instance_valid(actor) or not is_instance_valid(contact) or not contact.is_visible_in_tree() or weight <= 0.001: return
	if actor.equipment_loadout.is_drawn() or actor.equipment_loadout.is_transitioning() or actor.health_component.dead: return
	var rig := get_skeleton()
	if rig == null: return
	var wrist := IK.world(rig, arm.hand)
	var knuckle := IK.world(rig, arm.middle)
	var goal := contact.global_position - (knuckle - wrist) * 0.73
	var shoulder := IK.world(rig, arm.upper)
	var distance := shoulder.distance_to(goal)
	if distance >= float(arm.length) + 0.005: return
	var forward: Vector3 = actor.animation_driver.get_visible_forward().slide(Vector3.UP).normalized()
	if forward.dot((goal - shoulder).slide(Vector3.UP)) < -0.06: return
	var right := forward.cross(Vector3.UP)
	var blend := weight * (1.0 - smoothstep(float(arm.length) - 0.045, float(arm.length), distance))
	if blend <= 0.001: return
	IK.solve(rig, arm, wrist.lerp(goal, blend), right, null, Vector3.DOWN + right * float(arm.side) * 0.45, 0.0)
