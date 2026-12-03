extends RefCounted

## A real, completed wrapping. Only the companion already on this patch of road
## can answer it. A parcel on its own is still a complete act of preparation.
const Parcel = preload("res://scripts/views/novel/bracken_brick_parcel.gd")
const SoleFit = preload("res://scripts/views/bracken_settles_to_rest.gd")
const Surface = preload("res://scripts/spatial_surface_contract.gd")
const ART := "res://assets/companions/bracken_parcel_blink.res"
const SITE := "novel_bracken_brick_0"
const AIM := "WarmLinenAtTheRoadside"
const PARCEL_ONLY := "The warm brick is wrapped in linen, ready for Bracken’s basket."

var actor: CharacterBody3D
var rig: Skeleton3D
var body: MeshInstance3D
var eyelid: ArrayMesh
var weight: Weight
var blink: MeshInstance3D
var support: HindFoot
var head_index := -1
var head_bind := Transform3D.IDENTITY
var still := false
var parcel_at := Vector3.ZERO
var camera_axis := Vector3.BACK
var aim := Vector3.ZERO

static func passage() -> Dictionary:
	return {"shots":[{"site_arrangement":new(), "subject":"node:"+AIM, "framing":"insert",
		"seconds":3.65, "target_height":0., "include_player":false,
		"distance":.49, "elevation_degrees":26., "caption":PARCEL_ONLY}]}

static func result(game: Node, site: Node3D, authored: String) -> String:
	return authored if _nearby(game, site) != null else PARCEL_ONLY

static func _nearby(game: Node, site: Node3D) -> CharacterBody3D:
	if not is_instance_valid(site) or game.current_zone_id!="greyfen" or site.get("interaction_id")!=SITE: return null
	if not Engine.is_in_physics_frame() or not is_instance_valid(game.spatial_service) or not is_instance_valid(game.player): return null
	if not game.quests.is_objective_done("side_bracken_rescue","release_strap"): return null
	var animal = game.zone_root.get_node_or_null("Bracken")
	if not is_instance_valid(animal) or animal.zone_id!="greyfen" or animal.placement_pending or animal.sheltering: return null
	if not animal.is_visible_in_tree() or not is_instance_valid(animal.visual) or not animal.visual.is_visible_in_tree(): return null
	var visible_body:=animal.visual.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	if visible_body==null or visible_body.mesh==null or visible_body.skin==null or not visible_body.is_visible_in_tree() or visible_body.layers==0: return null
	if animal.care_kind!="" or animal.trial_direction.is_finite() or animal.scent_remaining>0.: return null
	if not animal.is_on_floor() or animal.global_position.distance_to(site.global_position)>3.1 or animal.global_position.distance_to(game.player.global_position)>3.0: return null
	if absf(animal.global_position.y-site.global_position.y)>.24 or game.spatial_service.bank_for(animal.global_position)!=game.spatial_service.bank_for(site.global_position): return null
	if not animal._scent_line_clear(animal.global_position+Vector3.UP*.38,site.global_position+Vector3.UP*.28): return null
	return animal

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id!="greyfen" or site.get("interaction_id")!=SITE or not Engine.is_in_physics_frame(): return false
	if int(game.story_state.get_flag("novel_step_bracken_brick",0))!=1 or game.story_state.get_flag("novel_done_bracken_brick",false)==true: return false
	if game.player.global_position.distance_to(site.global_position)>3.3: return false
	var settings: Node = game.input_router.settings_manager
	still = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	actor = _nearby(game,site)
	var original = game.zone_root.get_node_or_null("Bracken")
	if is_instance_valid(original) and original.is_visible_in_tree() and (original.care_kind!="" or original.trial_direction.is_finite() or original.scent_remaining>0.): return false
	var exclude: Array[RID] = [game.player.get_rid()]
	if is_instance_valid(actor): exclude.append(actor.get_rid())
	var space := site.get_world_3d().direct_space_state
	var ground := _floor(space,site.global_position,exclude)
	if not ground.is_finite(): return false
	camera_axis = (game.player.global_position-site.global_position).slide(Vector3.UP).normalized()
	if camera_axis.is_zero_approx(): camera_axis=Vector3.BACK
	parcel_at=ground
	aim=parcel_at+Vector3.UP*.045
	if is_instance_valid(actor) and _fit():
		var eye := _eye()
		var pad := rig.to_global(support.sole(2))
		var good := rig.to_global(support.sole(3))
		var outside := (pad-good).slide(Vector3.UP).normalized()
		var forward := (eye-pad).slide(Vector3.UP).slide(outside).normalized()
		if not outside.is_zero_approx() and not forward.is_zero_approx():
			var landing := _floor(space,pad+outside*.105+forward*.072,exclude)
			if landing.is_finite() and absf(landing.y-actor.global_position.y)<.14:
				parcel_at=landing
				camera_axis=(outside*.78+forward*.62).normalized()
				aim=eye.lerp(parcel_at+Vector3.UP*.05,.51)
				shot.distance=clampf(eye.distance_to(parcel_at)*1.62,.88,1.58)
				shot.elevation_degrees=14.
				shot.caption="Bracken lifts the sore hind foot. His weight shifts onto the other side. One eye blinks at the warm parcel."
				shot.axis=camera_axis
				return true
	# The lens stays at the wrapping place when there is no available animal.
	actor=null
	support=null
	shot.axis=camera_axis
	return true

func _floor(space: PhysicsDirectSpaceState3D, p: Vector3, excluded: Array[RID]) -> Vector3:
	var hit := Surface.support_hit(space,p+Vector3.UP*.43,p-Vector3.UP*.45,excluded)
	return hit.position if not hit.is_empty() and hit.normal.y>.86 else Vector3.INF

func _fit() -> bool:
	body=actor.visual.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	if body==null or body.mesh==null or body.skin==null or not body.is_visible_in_tree() or body.layers==0: return false
	rig=body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null or not ResourceLoader.exists(ART,"ArrayMesh"): return false
	eyelid=load(ART) as ArrayMesh
	if eyelid==null or eyelid.get_blend_shape_count()!=4 or not eyelid.has_meta("pupil"): return false
	head_index=rig.find_bone("Head")
	var slot:int=eyelid.get_meta("head_bind",-1)
	if head_index<0 or slot<0 or slot>=body.skin.get_bind_count(): return false
	if body.skin.get_bind_name(slot)!=&"Head" and (body.skin.get_bind_name(slot)!=&"" or body.skin.get_bind_bone(slot)!=head_index): return false
	head_bind=body.skin.get_bind_pose(slot)
	support=HindFoot.new()
	return support.fit(rig,actor.visual)

func _eye() -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(head_index)*head_bind*(eyelid.get_meta("pupil") as Vector3))

func dress(stage: Node3D) -> void:
	var mark:=Marker3D.new()
	mark.name=AIM
	stage.add_child(mark)
	mark.global_position=aim
	var parcel:=Parcel.place(stage)
	parcel.global_position=parcel_at
	parcel.global_rotation=Vector3(0.,atan2(camera_axis.x,camera_axis.z)-.18,0.)
	if not is_instance_valid(actor): return
	blink=MeshInstance3D.new()
	blink.name="LidAtTheWarmParcel"
	blink.mesh=eyelid
	blink.skin=body.skin
	blink.layers=body.layers
	blink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blink.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	blink.set_surface_override_material(0,body.get_active_material(0))
	blink.hide()
	body.add_child(blink)
	blink.skeleton=blink.get_path_to(rig)
	weight=Weight.new()
	weight.name="RestingTheCaughtHindFoot"
	weight.support=support
	weight.amount=1. if still else 0.
	rig.add_child(weight)
	stage.tree_exiting.connect(_release,CONNECT_ONE_SHOT)
	var clock:=CareClock.new()
	clock.pose=weight
	clock.actor=actor
	clock.lid=blink
	clock.host=stage.get_parent()
	clock.still=still
	stage.add_child(clock)
	clock.show_eye(.58 if still else 0.)

func _release() -> void:
	if is_instance_valid(weight):
		weight.active=false
		weight.queue_free()
	if is_instance_valid(blink):
		blink.hide()
		blink.queue_free()
	weight=null
	blink=null

class HindFoot extends SoleFit:
	func sole(i: int) -> Vector3:
		return rig.get_bone_global_pose(shins[i])*pads[i]

	func shift(amount: float) -> void:
		if amount<=.00001: return
		for i in 4: planted[i]=sole(i)
		var up:=(rig.global_basis.inverse()*Vector3.UP).normalized()
		var outside:=(planted[2]-planted[3]).slide(up).normalized()
		if outside.is_zero_approx(): return
		var forward:=outside.cross(up).normalized()
		var parent_frame:=rig.get_bone_global_pose(rig.get_bone_parent(body)).basis
		# Draw the belly over the other hock; retain each of the three loaded soles.
		var lean:=(-outside*.061-up*.027)*amount
		rig.set_bone_pose_position(body,rig.get_bone_pose_position(body)+parent_frame.inverse()*lean)
		_rotate(body,Quaternion(forward,.054*amount))
		for i in 4:
			var target:=planted[i]
			if i==2: target+=(up*.101-outside*.015+forward*.026)*amount
			_fold_leg(i,target)
		# The parcel is on this flank. Keep the opposite eye and jaw at rest.
		_rotate(head,Quaternion(up,.125*amount)*Quaternion(outside,.103*amount))

class Weight extends SkeletonModifier3D:
	var support: HindFoot
	var amount:=0.
	func _process_modification() -> void:
		if support!=null: support.shift(amount)

class CareClock extends Node:
	var pose: Weight
	var lid: MeshInstance3D
	var actor: Node3D
	var host: Node
	var still:=false
	var elapsed:=0.

	func _process(delta: float) -> void:
		if not is_instance_valid(actor) or not actor.is_visible_in_tree() or not is_instance_valid(lid) or actor.sheltering or actor.care_kind!="" or actor.trial_direction.is_finite():
			set_process(false)
			if is_instance_valid(host): host.skip()
			return
		if still or elapsed>=3.60: return
		elapsed=minf(3.60,elapsed+delta)
		pose.amount=smoothstep(.08,1.22,elapsed)*(1.-.73*smoothstep(2.90,3.60,elapsed))
		# One closing and one slower reopening; no loop during player-paced dwell.
		var blink_amount:=smoothstep(1.37,1.54,elapsed)*(1.-smoothstep(1.64,1.90,elapsed))
		show_eye(blink_amount)

	func show_eye(amount: float) -> void:
		var phase:=4.*clampf(amount,0.,1.)
		for j in 4: lid.set_blend_shape_value(j,maxf(0.,1.-absf(phase-float(j+1))))
		lid.visible=amount>.0001
