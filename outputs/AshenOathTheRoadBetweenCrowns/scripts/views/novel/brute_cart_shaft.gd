extends SkeletonModifier3D
## The road Brute carries a piece of Bram's wagon to the wheel ruts. His
## ordinary left-handed windup begins when he lets the old timber fall.
const Hand = preload("res://scripts/views/character_arm_ik.gd")
const WOOD := "res://assets/characters/wychwood_broken_shaft.res"

var brute: CharacterBody3D
var rig: Skeleton3D
var arm: Dictionary
var left_shoulder := -1
var shaft: MeshInstance3D
var delivered := false

static func install(actor: CharacterBody3D, skeleton: Skeleton3D, body: MeshInstance3D) -> void:
	if skeleton.has_node("CarryBramCartShaft") or not ResourceLoader.exists(WOOD,"ArrayMesh"): return
	var right := Hand.bind_gripping_hand(skeleton,"r",1.)
	var left := skeleton.find_bone("upperarm_l")
	if right.is_empty() or left<0: return
	var carry := new()
	carry.name="CarryBramCartShaft"
	carry.brute=actor
	carry.rig=skeleton
	carry.arm=right
	carry.left_shoulder=left
	carry.shaft=MeshInstance3D.new()
	carry.shaft.name="BrokenWagonShaft"
	carry.shaft.mesh=load(WOOD)
	carry.shaft.layers=body.layers
	carry.shaft.hide()
	carry.add_child(carry.shaft)
	skeleton.add_child(carry)
	carry.shaft.top_level=true
	actor.windup_started.connect(carry._let_go,CONNECT_ONE_SHOT)
	actor.died.connect(carry._let_go,CONNECT_ONE_SHOT)

func _process_modification() -> void:
	if delivered or not brute.encounter_active or brute.dead or not brute.is_visible_in_tree(): return
	if not bool(brute.read_presentation_tag(brute,"progression_opening_wave",false)): return
	var driver: Node=brute.animation_driver
	if driver==null or driver.distance_suspended: return
	var across := (Hand.world(rig,arm.upper)-Hand.world(rig,left_shoulder)).slide(Vector3.UP).normalized()
	var front: Vector3=driver.get_visible_forward().slide(Vector3.UP).slide(across).normalized()
	if front.is_zero_approx() or across.is_zero_approx(): return
	# Carry the long splinter behind the body. The readable attack stays on
	# the other side; this hand follows the original walk and shoulder roll.
	var along := (-front*.82+across*.29-Vector3.UP*.34).normalized()
	var palm := (-across+front*.14).slide(along).normalized()
	var wrist := Basis(along,palm.cross(along),palm)*(arm.frame as Basis).inverse()
	var parent := (rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(arm.hand)).basis).orthonormalized()
	var size := (rig.global_basis*rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	rig.set_bone_pose_rotation(arm.hand,(parent.inverse()*wrist).get_rotation_quaternion())
	var radius := float(shaft.mesh.get_meta("grip_radius",.03))
	var grip := Hand.world(rig,arm.hand)+wrist*(size*Vector3(arm.palm))+radius*palm
	Hand.close_gripping_fingers(rig,arm,grip+along*.032-palm*.010,.87)
	var side := Vector3.UP.cross(along).normalized()
	shaft.global_transform=Transform3D(Basis(side,along.cross(side),along),grip)
	shaft.show()

func _let_go(_enemy: Node) -> void:
	if delivered: return
	delivered=true
	active=false
	if not is_instance_valid(shaft) or not shaft.visible: return
	var floor_root := brute.get_parent_node_3d()
	if floor_root==null: return
	var lifted := shaft.global_transform
	var base := brute.global_position
	var forward := lifted.basis.z.slide(Vector3.UP).normalized()
	var fall := lifted.origin+forward*.075
	var exclude: Array[RID]=[brute.get_rid()]
	if is_instance_valid(brute.player): exclude.append(brute.player.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(fall+Vector3.UP*.12,Vector3(fall.x,minf(base.y,fall.y)-2.,fall.z),1,exclude)
	var below := brute.get_world_3d().direct_space_state.intersect_ray(ray)
	if below.is_empty():
		shaft.hide()
		return
	var up: Vector3=below.normal
	var axis := forward.slide(up).normalized()
	if axis.is_zero_approx(): axis=Vector3.BACK.slide(up).normalized()
	var flat := Basis(up.cross(axis).normalized(),up,axis)
	var resting_pose: Transform3D=shaft.mesh.get_meta("ground_transform",Transform3D.IDENTITY)
	var ground := Transform3D(flat,Vector3(below.position))*resting_pose
	shaft.reparent(floor_root)
	shaft.top_level=false
	shaft.global_transform=lifted
	var item := shaft
	var rest := floor_root.global_transform.affine_inverse()*ground
	var start := item.transform
	var router: Node=brute.player.input_source if is_instance_valid(brute.player) else null
	var reduced: bool=router!=null and router.settings_manager!=null and bool(router.settings_manager.settings.get("reduced_motion",false))
	if reduced:
		item.transform=rest
		return
	# Rest where he actually let go. The timber is scenery and inherits the
	# encounter sector's pause and lifetime while he continues fighting.
	var landing := item.create_tween()
	var seconds := clampf(sqrt(2.*maxf(.01,lifted.origin.y-ground.origin.y)/9.81),.18,.70)
	landing.tween_method(func(t: float) -> void:
		var pose := start.interpolate_with(rest,smoothstep(0.,1.,t))
		pose.origin=start.origin.lerp(rest.origin,t*t)
		item.transform=pose,0.,1.,seconds)
