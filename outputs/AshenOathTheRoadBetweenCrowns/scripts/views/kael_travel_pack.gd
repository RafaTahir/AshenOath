extends MeshInstance3D
## Kael’s one travel pack. The fitted presentation stays on the actual native player.
## A station may borrow it on a particular floor marker until completion, cancellation, or exit.

const WORN := "res://assets/characters/kael_travel_pack.res"
const GROUNDED := "res://assets/characters/kael_travel_pack_ground.res"
const INSTANCE := "TravellingPack"
const BODY := "P01_MotionFittedAssembly"

var _place: Node3D
var _resting: MeshInstance3D
var _traveller: CharacterBody3D
var _rig: Skeleton3D
var _pelvis := -1
var _sampled := false
var _last_hip := 0.
var _last_velocity := Vector3.ZERO
var _last_front := Vector3.ZERO
var _load := Vector2.ZERO
var _rate := Vector2.ZERO

static func attach(visual_root: Node3D) -> void:
	if not is_instance_valid(visual_root): return
	var body:=visual_root.find_child(BODY,true,false) as MeshInstance3D
	if body==null or body.skin==null or body.has_node(INSTANCE): return
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null or not ResourceLoader.exists(WORN,"ArrayMesh"): return
	var worn:=load(WORN) as ArrayMesh
	if worn==null: return
	var pack:=new()
	pack.name=INSTANCE
	pack.mesh=worn
	pack.skin=body.skin
	pack.layers=body.layers
	pack.cast_shadow=body.cast_shadow
	pack.lod_bias=body.lod_bias
	pack.visibility_range_begin=body.visibility_range_begin
	pack.visibility_range_end=body.visibility_range_end
	pack.visibility_range_begin_margin=body.visibility_range_begin_margin
	pack.visibility_range_end_margin=body.visibility_range_end_margin
	pack.visibility_range_fade_mode=body.visibility_range_fade_mode
	pack.custom_aabb=body.get_aabb().merge(worn.get_aabb()).grow(.045)
	body.add_child(pack)
	pack.skeleton=pack.get_path_to(rig)
	pack._traveller=visual_root.get_parent() as CharacterBody3D
	pack._rig=rig
	pack._pelvis=rig.find_bone("pelvis")
	pack.set_physics_process(pack._traveller!=null and pack._pelvis>=0 and worn.get_blend_shape_count()==2)
	preload("res://scripts/views/kael_pack_strap_pose.gd").fit(pack._traveller,pack,rig)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_traveller) or not is_inside_tree() or not is_visible_in_tree(): return
	var router: Node = _traveller.input_source
	var settings: Node = router.settings_manager if is_instance_valid(router) else null
	var driver: Node = _traveller.animation_driver
	if not _traveller.can_control or driver==null or delta<=0. or delta>.1 or (settings!=null and settings.settings.get("reduced_motion",false)):
		_quiet_load()
		return
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	if front.is_zero_approx(): return
	var velocity := _traveller.get_real_velocity().slide(Vector3.UP)
	var hip := _rig.to_global(_rig.get_bone_global_pose(_pelvis).origin).y-_traveller.global_position.y
	var target := Vector2.ZERO
	if _sampled:
		# The hip rises over a planted foot before the suspended weight catches
		# up. Turns and stops travel along the two tabs across the bag.
		var acceleration := (velocity-_last_velocity)/delta
		var across := (global_basis*Vector3(-.78,0,-.63)).slide(Vector3.UP).normalized()
		target.x = clampf((hip-_last_hip)/delta*1.65+velocity.length()*.032,-.74,1.)
		target.y = clampf(-acceleration.dot(across)*.071-_last_front.signed_angle_to(front,Vector3.UP)/delta*velocity.length()*.063,-1.,1.)
	_sampled=true
	_last_hip=hip
	_last_velocity=velocity
	_last_front=front
	# Integrate the short, damped swing at the same rate on slow frames.
	var steps := maxi(1,ceili(delta/.012))
	var dt := delta/steps
	for i in steps:
		_rate+=(target-_load)*102.*dt
		_rate*=exp(-11.2*dt)
		_load=(_load+_rate*dt).clamp(Vector2(-.8,-1.),Vector2.ONE)
	set_blend_shape_value(0,_load.x)
	set_blend_shape_value(1,_load.y)

func _quiet_load() -> void:
	_sampled=false
	_rate=Vector2.ZERO
	if _load!=Vector2.ZERO:
		_load=Vector2.ZERO
		set_blend_shape_value(0,0.)
		set_blend_shape_value(1,0.)

static func set_down(kael: CharacterBody3D, floor_anchor: Node3D) -> bool:
	if not is_instance_valid(kael) or not is_instance_valid(floor_anchor) or not floor_anchor.is_inside_tree() or floor_anchor.is_queued_for_deletion(): return false
	if not kael.is_inside_tree() or kael.get_world_3d()!=floor_anchor.get_world_3d(): return false
	var pack: Variant = _carried(kael)
	if pack==null: return false
	return pack._leave_at(floor_anchor)

static func pick_up(kael: CharacterBody3D, floor_anchor: Node3D) -> void:
	if not is_instance_valid(kael) or not is_instance_valid(floor_anchor): return
	var pack: Variant = _carried(kael)
	if pack!=null and pack._place==floor_anchor: pack._release()

static func _carried(kael: CharacterBody3D) -> Node:
	var rig_body:=kael.find_child(BODY,true,false) as MeshInstance3D
	if rig_body==null: return null
	var pack:=rig_body.get_node_or_null(NodePath(INSTANCE))
	return pack if pack!=null and pack.has_method(&"_leave_at") else null

func _leave_at(anchor: Node3D) -> bool:
	if is_instance_valid(_resting) and is_instance_valid(_place): return _place==anchor
	if not ResourceLoader.exists(GROUNDED,"ArrayMesh"): return false
	var model:=load(GROUNDED) as ArrayMesh
	if model==null: return false
	_place=anchor
	_quiet_load()
	_resting=MeshInstance3D.new()
	_resting.name="KaelsGroundedPack"
	_resting.mesh=model
	_resting.layers=layers
	_resting.material_overlay=material_overlay
	_place.add_child(_resting)
	_place.tree_exiting.connect(_release,CONNECT_ONE_SHOT)
	visible=false
	return true

func _release() -> void:
	if is_instance_valid(_place) and _place.tree_exiting.is_connected(_release):
		_place.tree_exiting.disconnect(_release)
	if is_instance_valid(_resting) and not _resting.is_queued_for_deletion():
		_resting.visible=false
		_resting.queue_free()
	_resting=null
	_place=null
	visible=true

func _exit_tree() -> void:
	_release()
