extends SkeletonModifier3D
## A single road-call performance on the actual M19. Investigate and Idle
## keep their original animation clocks; this pose only owns the road answer.
const ART := "res://assets/characters/wychwood_raider_road_answer.res"
const SOCKET := &"RaiderAtTheRoadCall"

var raider: Node3D
var preferences: Node
var passage: Animation
var joints := PackedInt32Array()
var head := -1
var offered := 0.
var elapsed := 0.
var entrance := 0.
var accepted := false
var look_yaw := 0.

static func show_answer(host: Node, enemy: Node3D, granted: bool) -> void:
	var body := enemy.find_child("M19_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null: return
	var act := rig.get_node_or_null(NodePath(SOCKET))
	if act == null:
		if not ResourceLoader.exists(ART, "Animation"): return
		var clip := load(ART) as Animation
		if clip == null: return
		var motion := new()
		for i in clip.get_track_count():
			var joint := rig.find_bone(clip.track_get_path(i).get_subname(0))
			if joint < 0:
				motion.free()
				return
			motion.joints.append(joint)
		motion.head = rig.find_bone("Head")
		motion.raider = enemy
		motion.preferences = host.get("settings")
		motion.passage = clip
		motion.offered = float(clip.get_meta("offered"))
		motion.name = SOCKET
		rig.add_child(motion)
		act = motion
	if granted and not act.accepted:
		act.accepted = true
		act.elapsed = 0.

func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(raider) or raider.dead or (accepted and not raider.resolved_nonlethal) or (not accepted and not raider.surrender_offer):
		active = false
		queue_free()
		return
	if not raider.is_visible_in_tree(): return
	var rig := get_skeleton()
	var still := is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false))
	var dt := maxf(0., delta)
	entrance = minf(.22, entrance + dt)
	var weight := 1. if still else smoothstep(0., .22, entrance)
	var endpoint := passage.length - offered if accepted else offered
	elapsed = endpoint if still else minf(endpoint, elapsed + dt)
	var time := offered + elapsed if accepted else elapsed
	for i in joints.size():
		var joint := joints[i]
		var target := passage.rotation_track_interpolate(i, time)
		rig.set_bone_pose_rotation(joint, rig.get_bone_pose_rotation(joint).slerp(target, weight))
	# His feet stay where he placed them. Only his eyes and board follow Kael
	# a short way as he passes the opening, through the original head joint.
	if accepted and not still and elapsed > .84 and head >= 0 and is_instance_valid(raider.player):
		var toward: Vector3 = rig.to_local(raider.player.global_position) - rig.get_bone_global_pose(head).origin
		var target := clampf(atan2(toward.x, toward.z), -.48, .48) if toward.length_squared() < 81. else 0.
		look_yaw = move_toward(look_yaw, target, .67 * dt)
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(head)).basis.orthonormalized()
		var aim := parent.inverse() * Basis(Vector3.UP, look_yaw) * parent
		rig.set_bone_pose_rotation(head, aim.get_rotation_quaternion() * rig.get_bone_pose_rotation(head))
