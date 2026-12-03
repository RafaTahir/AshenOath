extends SkeletonModifier3D

## Additive, temporary motion on the live companion's own retained M13 skeleton.
## Jaw and sole contacts below are points on its bind mesh, in source coordinates.
const BODY_MESH := "M13_CompiledPrivateBody"
const MUZZLE := Vector3(.06135796,.34769660,.72007630)
const MUZZLE_JOINTS := {"Jaw":.59644216,"Head":.36672014,"Body":.03683769}
const PAD := Vector3(.65925790,.04721797,-.30288872)
var rig: Skeleton3D
var body: CharacterBody3D
var skin: Skin
var head: int
var thigh: int
var ankle: int
var pad_bind: int
var side: float
var forward: Vector3
var outside: Vector3
var push_direction: Vector3
var look_lift:=0.
var kick:=0.
var pad_advance:=0.
var muzzle_slots: Array[Vector2i]=[]

static func at_fork(game: Node, site: Node3D, actor: Variant):
	if actor==null or game.story_state.get_flag("bracken_home","")!="adopted" or not actor.adopted: return null
	if actor.zone_id!="deep_wood" or actor.get_parent()!=game.zone_root or actor.placement_pending or actor.sheltering: return null
	if actor.command not in ["wait","follow"] or not is_instance_valid(actor.visual) or not actor.visual.is_visible_in_tree(): return null
	if actor.global_position.distance_to(site.global_position)>3.2 or actor.global_position.distance_to(game.player.global_position)>2.85: return null
	if absf(actor.global_position.y-site.global_position.y)>.20 or not actor.is_on_floor(): return null
	if not Engine.is_in_physics_frame() or not is_instance_valid(game.spatial_service): return null
	if game.spatial_service.bank_for(actor.global_position)!=game.spatial_service.bank_for(site.global_position): return null
	if not actor._scent_line_clear(actor.global_position+Vector3.UP*.38,site.global_position+Vector3.UP*.30): return null
	var mesh:=actor.visual.find_child(BODY_MESH,true,false) as MeshInstance3D
	if mesh==null or mesh.mesh==null or mesh.skin==null or not mesh.is_visible_in_tree() or mesh.layers==0: return null
	var skeleton:=mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	if skeleton==null: return null
	var moment:=new()
	moment.rig=skeleton
	moment.skin=mesh.skin
	moment.body=actor
	if moment._fit(game.player.global_position): return moment
	moment.free()
	return null

func _fit(kael: Vector3) -> bool:
	for label: String in MUZZLE_JOINTS:
		var bone:=rig.find_bone(label)
		var bind:=_slot(bone)
		if bind<0: return false
		muzzle_slots.append(Vector2i(bone,bind))
	head=rig.find_bone("Head")
	var right:=_hind("Hind1",1)
	var left:=_hind("Hind-1",1)
	var rb:=_slot(right)
	var lb:=_slot(left)
	if rb<0 or lb<0: return false
	var a:=_point(right,rb,PAD)
	var b:=_point(left,lb,Vector3(-PAD.x,PAD.y,PAD.z))
	side=1. if a.distance_squared_to(kael)<=b.distance_squared_to(kael) else -1.
	outside=((a-b)*side).slide(Vector3.UP).normalized()
	ankle=right if side>0. else left
	pad_bind=rb if side>0. else lb
	thigh=_hind("Hind1" if side>0. else "Hind-1",0)
	forward=(muzzle()-(a+b)*.5).slide(Vector3.UP).normalized()
	return head>=0 and thigh>=0 and not outside.is_zero_approx() and not forward.is_zero_approx()

func _hind(prefix: String, number: int) -> int:
	var bone:=rig.find_bone(prefix+"_"+str(number))
	return rig.find_bone(prefix+"."+str(number)) if bone<0 else bone

func _slot(bone: int) -> int:
	if bone<0: return -1
	for i in skin.get_bind_count():
		if skin.get_bind_name(i)==rig.get_bone_name(bone) or (skin.get_bind_name(i)==&"" and skin.get_bind_bone(i)==bone): return i
	return -1

func _point(bone: int, binding: int, p: Vector3) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(bone)*skin.get_bind_pose(binding)*p)

func muzzle() -> Vector3:
	var p:=Vector3.ZERO
	for pair: Vector2i in muzzle_slots:
		p+=_point(pair.x,pair.y,MUZZLE)*float(MUZZLE_JOINTS[String(rig.get_bone_name(pair.x))])
	return p

func pad() -> Vector3:
	return _point(ankle,pad_bind,Vector3(side*PAD.x,PAD.y,PAD.z))

func _process_modification() -> void:
	if not is_instance_valid(rig) or not is_instance_valid(body): return
	var across:=forward.cross(Vector3.UP).normalized()
	_turn(head,Quaternion(across,.20*look_lift)*Quaternion(Vector3.UP,-side*.055*look_lift))
	if kick<=0.: return
	var before:=pad()
	# Aim the real hind pad toward the load irrespective of the companion's
	# facing on arrival; none of these joints are the gameplay root.
	var axis:=Vector3.DOWN.cross(push_direction).normalized()
	_turn(thigh,Quaternion(axis,.31*kick))
	_turn(ankle,Quaternion(axis,.18*kick))
	pad_advance=maxf(pad_advance,(pad()-before).dot(push_direction))

func _turn(bone: int, world_turn: Quaternion) -> void:
	var frame: Quaternion=(rig.global_basis*rig.get_bone_global_pose(bone).basis).orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone,(rig.get_bone_pose_rotation(bone)*frame.inverse()*world_turn*frame).normalized())
