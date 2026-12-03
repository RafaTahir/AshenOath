extends SkeletonModifier3D

## The ditch animal listens with its head before its shoulders come around.
## The navigation and perception owners already record which sounds it heard.
const BODY := "M01_Connected_Anatomy_SkinnedAssembly"
const DURATION := 1.03

var foe: CharacterBody3D
var skin: MeshInstance3D
var rig: Skeleton3D
var settings: Node
var clerk: Node
var neck := -1
var head := -1
var muzzle_axis := Vector3.ZERO
var last_deadline := 0
var last_sound := Vector3.INF
var quiet_time := 2.
var saw_kael := false
var listening := false
var target := Vector3.INF
var elapsed := 0.
var ear_side := 1.


static func install(enemy: CharacterBody3D, preferences: Node) -> void:
	if enemy.enemy_id != "ghoulkin" or enemy.get_meta("wychwood_wave",-1) != 0: return
	var body := enemy.find_child(BODY,true,false) as MeshInstance3D
	if body == null or body.skin == null: return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or skeleton.has_node(^"TheDitchGhoulkinListens"): return
	var throat := skeleton.find_bone(&"neck_01")
	var skull := skeleton.find_bone(&"Head")
	if throat < 0 or skull < 0 or skeleton.get_bone_parent(skull) != throat: return
	# The original M01 mouth and its teeth are on the positive-Z face of
	# the donor surface. Carry that direction into the actual Head bind.
	var local_front := Vector3.ZERO
	for slot in body.skin.get_bind_count():
		var key := body.skin.get_bind_name(slot)
		if key == &"Head" or key == &"" and body.skin.get_bind_bone(slot) == skull:
			local_front = (body.skin.get_bind_pose(slot).basis*Vector3.BACK).normalized()
			break
	if local_front.is_zero_approx(): return
	var pose := new()
	pose.name = "TheDitchGhoulkinListens"
	pose.foe = enemy
	pose.skin = body
	pose.rig = skeleton
	pose.settings = preferences
	pose.neck = throat
	pose.head = skull
	pose.muzzle_axis = local_front
	pose.clerk = skeleton.get_node_or_null(^"ClerksOpenHand")
	skeleton.add_child(pose)
	enemy.connect(&"died",pose._fell,CONNECT_ONE_SHOT)


func _fell(_defeated: Node) -> void:
	active = false


func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(foe) or foe.dead or not is_instance_valid(foe.animation_driver): return
	if not foe.encounter_active:
		target = Vector3.INF
		last_deadline = int(foe.heard_cue_deadline)
		return
	quiet_time = minf(2.,quiet_time+maxf(0.,delta))
	var deadline := int(foe.heard_cue_deadline)
	# Both accepted sounds and accepted bootfalls raise this countdown and
	# set the actual investigation point. Patrol destinations never do.
	var heard: bool = deadline > last_deadline and foe.ambient_state == "investigating" and (foe.ambient_target as Vector3).is_finite()
	last_deadline = deadline
	var first_sight: bool = not saw_kael and foe.can_see_player and (foe.last_known_player_position as Vector3).is_finite()
	if first_sight: saw_kael = true
	if not skin.is_visible_in_tree() or skin.layers == 0 or foe.animation_driver.distance_suspended \
			or foe.pending_attack_time > 0. or foe.native_attack_tail_active or foe.attack_recovery_time > 0. \
			or foe.stagger_time > 0. or foe.hit_flash_time > 0. or foe.animation_driver.has_active_action() \
			or (is_instance_valid(clerk) and float(clerk.time) >= 0.):
		target = Vector3.INF
		return
	var skull := rig.global_transform*rig.get_bone_global_pose(head)
	var nose := (skull.basis*muzzle_axis).normalized()
	var flat := nose.slide(Vector3.UP).normalized()
	if flat.is_zero_approx(): return
	if first_sight and is_instance_valid(foe.player):
		var eyes := clampf(float(foe.player.get_meta("cast_eye_height",1.51)),1.1,1.85)
		_begin(foe.last_known_player_position + Vector3.UP*eyes,false,skull.origin,flat)
	elif heard and not foe.can_see_player:
		var point: Vector3 = foe.ambient_target
		var changed_side := not last_sound.is_finite() or quiet_time >= 1.8
		if not changed_side:
			var old_bearing := (last_sound-skull.origin).slide(Vector3.UP).normalized()
			var new_bearing := (point-skull.origin).slide(Vector3.UP).normalized()
			changed_side = old_bearing.dot(new_bearing) < .89
		quiet_time = 0.
		if changed_side:
			last_sound = point
			_begin(point,true,skull.origin,flat)
	if not target.is_finite(): return
	elapsed += maxf(0.,delta)
	if elapsed >= DURATION:
		target = Vector3.INF
		return
	var wanted := skull.origin.direction_to(target)
	var bearing := wanted.slide(Vector3.UP).normalized()
	if bearing.is_zero_approx(): return
	var reduced := is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	var strength := .57 if reduced else smoothstep(0.,.14,elapsed)*(1.-smoothstep(.52,DURATION,elapsed))
	var side := Vector3.UP.cross(flat).normalized()
	# Only the remaining turn from the animated muzzle is needed; the
	# normal face driver and moving body can already have faced the source.
	var yaw := clampf(flat.signed_angle_to(bearing,Vector3.UP),-.63,.63)
	var pitch := clampf(asin(clampf(nose.y,-1.,1.))-asin(clampf(wanted.y,-1.,1.)),-.17,.22)
	pitch += .045 if listening else -.075
	var roll := ear_side*(.24 if listening else .17)
	var neck_weight := strength * (.93 if reduced else smoothstep(.015,.20,elapsed))
	_turn(neck,Quaternion(Vector3.UP,yaw*.52*neck_weight)*Quaternion(side,pitch*.62*neck_weight))
	_turn(head,Quaternion(Vector3.UP,yaw*.48*strength)*Quaternion(flat,roll*strength)*Quaternion(side,pitch*.38*strength))


func _begin(point: Vector3, by_sound: bool, origin: Vector3, flat: Vector3) -> void:
	var bearing := (point-origin).slide(Vector3.UP).normalized()
	if bearing.is_zero_approx(): return
	var angle := flat.signed_angle_to(bearing,Vector3.UP)
	ear_side = -signf(angle) if absf(angle) > .05 else 1.
	target = point
	listening = by_sound
	elapsed = 0.


func _turn(joint: int, world_turn: Quaternion) -> void:
	var parent := rig.get_bone_parent(joint)
	var parent_axes := (rig.global_basis*rig.get_bone_global_pose(parent).basis).orthonormalized().get_rotation_quaternion()
	var local := parent_axes.inverse()*world_turn*parent_axes
	rig.set_bone_pose_rotation(joint,(local*rig.get_bone_pose_rotation(joint)).normalized())
