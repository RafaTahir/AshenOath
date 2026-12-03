extends SkeletonModifier3D

## The surviving soldier keeps his original blade, grip and location. The
## right arm finds the road once the actual checkpoint surrender is earned.
const IK = preload("res://scripts/views/character_arm_ik.gd")
const Floor = preload("res://scripts/spatial_surface_contract.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const ART := "res://assets/characters/roadbound_blade_point.res"
const SOLDIER := "res://assets/characters/roadbound_retainer.res"
const LABEL := &"SoldierLowersHisSword"
var game: Node
var soldier: CharacterBody3D
var rig: Skeleton3D
var driver: Node
var talk: Node
var mud: MeshInstance3D
var arm: Dictionary
var head := -1
var tip: Vector3
var flat: Vector3
var place: Vector3
var forward: Vector3
var right: Vector3
var grounded := false
var passed_greeting := false
var still := false
var entered := 0.


static func bind(host: Node, person: Node3D, scene: Dictionary) -> void:
	var guard := person as CharacterBody3D
	if guard == null or not guard.resolved_nonlethal or guard.dead or guard.get_meta(&"senn_guard",false) != true: return
	if host.current_zone_id != "bandit_road" or not host.story_state.get_flag("senn_guards_stood_down",false): return
	var actor := guard.find_child("M04_FittedArmourAssembly",true,false) as MeshInstance3D
	var talk_node := guard.get_node_or_null(^"StoryPerformance")
	if actor == null or actor.mesh == null or actor.mesh.resource_path != SOLDIER or actor.skin == null: return
	if talk_node == null or not talk_node.active or not is_instance_valid(talk_node.driver): return
	var skeleton_node := actor.get_node_or_null(actor.skeleton) as Skeleton3D
	if skeleton_node == null or skeleton_node != talk_node.driver.get_skeleton() or skeleton_node.has_node(NodePath(LABEL)): return
	if not ResourceLoader.exists(ART,"ArrayMesh"): return
	var art := load(ART) as ArrayMesh
	if art == null or not art.has_meta(&"hand_tip"): return
	var slot := actor.mesh.get_surface_count()-1
	var source := actor.mesh as ArrayMesh
	var hand_bind := int(art.get_meta(&"hand_bind",-1))
	if source == null or slot < 0 or source.surface_get_name(slot) != "NativeHandEquipment" or source.surface_get_array_len(slot) != int(art.get_meta(&"equipment_vertices",-1)): return
	if hand_bind < 0 or hand_bind >= actor.skin.get_bind_count() or actor.skin.get_bind_name(hand_bind) != &"hand_r": return
	var pose := new()
	pose.name = LABEL
	pose.game = host
	pose.soldier = guard
	pose.rig = skeleton_node
	pose.driver = talk_node.driver
	pose.talk = talk_node
	pose.arm = IK.bind_gripping_hand(skeleton_node, "r", 1.)
	pose.head = skeleton_node.find_bone(&"Head")
	pose.tip = art.get_meta(&"hand_tip")
	pose.flat = art.get_meta(&"hand_flat")
	pose.entered = talk_node.elapsed
	pose.still = is_instance_valid(host.input_router) and bool(host.input_router.settings_manager.settings.get("reduced_motion",false))
	if pose.arm.is_empty() or pose.tip.length() < .3 or not pose._seat_tip():
		pose.free()
		return
	pose.mud = MeshInstance3D.new()
	pose.mud.name = &"RoadEarthAtTheSwordPoint"
	pose.mud.mesh = art
	pose.mud.skin = actor.skin
	pose.mud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pose.mud.lod_bias = actor.lod_bias
	pose.mud.layers = actor.layers
	pose.mud.visibility_range_begin = actor.visibility_range_begin
	pose.mud.visibility_range_end = actor.visibility_range_end
	pose.mud.visibility_range_begin_margin = actor.visibility_range_begin_margin
	pose.mud.visibility_range_end_margin = actor.visibility_range_end_margin
	pose.mud.visibility_range_fade_mode = actor.visibility_range_fade_mode
	pose.mud.custom_aabb = actor.custom_aabb if actor.custom_aabb.has_volume() else actor.get_aabb()
	pose.mud.hide()
	actor.add_child(pose.mud)
	pose.mud.skeleton = pose.mud.get_path_to(skeleton_node)
	skeleton_node.add_child(pose)
	var pages: Array = scene.get("pages",[])
	if not pages.is_empty():
		# The initial narrator page inherits the actual conversation focus.
		pages[0].dialogue_insert = pose.compose


func _seat_tip() -> bool:
	var offset: Vector3 = game.player.global_position - soldier.global_position
	forward = offset.slide(Vector3.UP).normalized()
	if forward.is_zero_approx(): forward = driver.get_visible_forward()
	if forward.is_zero_approx(): return false
	right = forward.cross(Vector3.UP).normalized()
	var world := soldier.get_world_3d()
	if world == null: return false
	var feet := soldier.global_position
	for landing: Vector2 in [Vector2(.37,.58),Vector2(.47,.39),Vector2(.30,.43)]:
		var target := feet + right*landing.x + forward*landing.y
		var hit := Floor.support_hit(world.direct_space_state, target+Vector3.UP*.46,target-Vector3.UP*1.25,[soldier.get_rid(),game.player.get_rid()],game.zone_root)
		if hit.is_empty() or not hit.collider is StaticBody3D or Vector3(hit.normal).y < .89: continue
		var position_: Vector3 = hit.position
		if absf(position_.y-feet.y) > .24: continue
		if Vector2(position_.x-game.player.global_position.x,position_.z-game.player.global_position.z).length_squared() < .24: continue
		place = position_ - Vector3(hit.normal)*.006
		if not _landing().is_empty(): return true
	return false


func _landing() -> Dictionary:
	var wrist := rig.global_transform * rig.get_bone_global_pose(int(arm.hand))
	var shoulder := IK.world(rig,int(arm.upper))
	var elbow := IK.world(rig,int(arm.lower))
	var first := shoulder.distance_to(elbow)
	var second := elbow.distance_to(wrist.origin)
	var blade := wrist.basis.get_scale().abs()*tip
	var length := blade.length()
	var span := place.distance_to(shoulder)
	if span < .15 or length < .20: return {}
	var low := maxf(absf(span-length)+.004,absf(first-second)+.012)
	var high := minf(span+length-.005,first+second-.009)
	if low >= high: return {}
	# Choose the wrist on the intersection of the reachable arm sphere
	# and the actual blade-tip sphere. This also works when he sits back.
	var reach := clampf((first+second)*.88,low,high)
	var up := place.direction_to(shoulder)
	var along := (length*length+span*span-reach*reach)/(2.*span)
	var natural := shoulder - Vector3.UP*reach + right*.07 - forward*.04
	var radial := (natural-place).slide(up).normalized()
	if radial.is_zero_approx(): radial = right.slide(up).normalized()
	var goal := place + up*along + radial*sqrt(maxf(0.,length*length-along*along))
	var section := blade.normalized()
	var broad := flat.slide(section).normalized()
	var to := goal.direction_to(place)
	var face := (-right+forward*.24).slide(to).normalized()
	if broad.is_zero_approx() or face.is_zero_approx(): return {}
	var turn := Basis(face,to.cross(face),to) * Basis(broad,section.cross(broad),section).transposed()
	return {"wrist":goal,"turn":turn}


func _process_modification_with_delta(_delta: float) -> void:
	if not is_instance_valid(soldier) or not soldier.resolved_nonlethal or soldier.encounter_active or soldier.dead:
		active = false
		if is_instance_valid(mud): mud.hide()
		return
	if not soldier.is_visible_in_tree(): return
	var rest := _landing()
	if rest.is_empty(): return
	var clock := 2.
	var opening := false
	if is_instance_valid(talk) and talk.active:
		clock = maxf(0.,float(talk.elapsed)-entered)
		opening = str(talk.page_speaker) in ["","narrator","the_soldiers_at_the_road"]
		# A later narrated last page cannot restart the first glance.
		if not opening: passed_greeting = true
		opening = opening and not passed_greeting
	else: passed_greeting = true
	var travel := 1. if still or passed_greeting else smoothstep(.14,1.32,clock)
	var wrist := rig.global_transform * rig.get_bone_global_pose(int(arm.hand))
	var direction: Basis = wrist.basis.orthonormalized().slerp(rest.turn,travel)
	var target: Vector3 = wrist.origin.lerp(rest.wrist,travel)
	var pole := (IK.world(rig,int(arm.lower))-IK.world(rig,int(arm.upper))).normalized().lerp(right*.59-Vector3.UP*.8-forward*.16,travel)
	var moved := IK.solve(rig,arm,target,right,direction,pole,1.)
	if not moved.is_finite(): return
	if travel >= .999 and not grounded:
		var actual := (rig.global_transform*rig.get_bone_global_pose(int(arm.hand)))*tip
		if actual.distance_squared_to(place) < .000225:
			grounded = true
			mud.show()
	if opening and head >= 0:
		_watch(travel*(1. if still else smoothstep(.10,.64,clock)))


func _watch(weight: float) -> void:
	if weight <= .001: return
	var face := (rig.global_transform*rig.get_bone_global_pose(head)).origin
	var to := face.direction_to(place)
	var bend := Quaternion(forward,to)
	var amount := minf(.22,bend.get_angle())*weight
	if amount < .001: return
	var parent := rig.get_bone_parent(head)
	var frame := (rig.global_basis*rig.get_bone_global_pose(parent).basis).orthonormalized()
	var turn := (frame.inverse()*Basis(Quaternion(bend.get_axis(),amount))*frame).get_rotation_quaternion()
	rig.set_bone_pose_rotation(head,turn*rig.get_bone_pose_rotation(head))


func compose(camera: Node,person: Node3D) -> Dictionary:
	if person != soldier or not soldier.resolved_nonlethal or not is_instance_valid(talk) or not talk.active: return {}
	var eye := IK.world(rig,head) if head>=0 else IK.world(rig,int(arm.upper))+Vector3.UP*.20
	var focus := eye.lerp(place,.53)
	var avoid := {game.player:.25}
	return Frame.compose(game,camera,focus,(forward*.69+right*.80+Vector3.UP*.12).normalized(),
			Vector2(.55,absf(eye.y-place.y)*.55+.09),1.55,"checkpoint_soldier_lowers_sword",avoid)


func _exit_tree() -> void:
	if is_instance_valid(mud) and not mud.is_queued_for_deletion(): mud.queue_free()
