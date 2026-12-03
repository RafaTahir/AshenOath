extends SkeletonModifier3D
## Siv's second pail belongs to the registered Rook while the cart is mended.
const Hand = preload("res://scripts/views/character_arm_ik.gd")
const PAIL := "res://assets/narrative_props/greyfen/siv_spare_pail.tscn"

var host: Node
var actor: Node3D
var body: MeshInstance3D
var driver: Node
var rig: Skeleton3D
var pail: MeshInstance3D
var arm: Dictionary
var opposite := -1
var lower_spine := -1
var chest := -1
var carrying_clavicle := -1
var lips: Dictionary[int,Vector3] = {}
var elapsed := 0.0
var still := false
var suspended := true
var water_finish: Array[ShaderMaterial] = []
var last_grip := Vector3.INF
var last_speed := Vector3.ZERO
var slope := Vector3.ZERO
var slope_rate := Vector3.ZERO

static func fit(game: Node, rook: Node3D):
	var surface := rook.find_child("C02_MotionFittedAssembly",true,false) as MeshInstance3D
	if surface==null or surface.skin==null: return null
	var skeleton := surface.get_node_or_null(surface.skeleton) as Skeleton3D
	var performer := rook.find_child("CharacterAnimationDriver",true,false)
	if skeleton==null or performer==null or not performer.is_valid(): return null
	if not ResourceLoader.exists(PAIL,"PackedScene"): return null
	var right := Hand.bind_gripping_hand(skeleton,"r",1.)
	var left := skeleton.find_bone("upperarm_l")
	if right.is_empty() or left<0: return null
	var vessel := (load(PAIL) as PackedScene).instantiate() as MeshInstance3D
	var carry := new()
	carry.name="SivsPailInRooksHand"
	carry.host=game
	carry.actor=rook
	carry.body=surface
	carry.rig=skeleton
	carry.driver=performer
	carry.arm=right
	carry.opposite=left
	carry.lower_spine=skeleton.find_bone("spine_01")
	carry.chest=skeleton.find_bone("spine_03")
	carry.carrying_clavicle=skeleton.find_bone("clavicle_r")
	carry.pail=vessel
	vessel.hide()
	carry.add_child(vessel)
	skeleton.add_child(carry)
	vessel.top_level=true
	vessel.layers=surface.layers
	vessel.visibility_range_end=surface.visibility_range_end
	carry.still=game.input_router.settings_manager!=null and bool(game.input_router.settings_manager.settings.get("reduced_motion",false))
	if not carry.still: carry._fit_water()
	# The corners drop and draw in as the weight comes onto his hand.
	for side: String in ["L","R"]:
		var corner := skeleton.find_bone("Face_Mouth_"+side)
		if corner>=0:
			var inward := -1. if side=="L" else 1.
			carry.lips[corner]=skeleton.get_bone_rest(corner).basis*Vector3(.0016*inward,-.0024,0.)
	carry.update_carry()
	return carry

func update_carry() -> void:
	var other_work := actor.has_meta("cast_work_owner") or actor.has_meta("cast_social_owner")
	suspended=other_work or driver.dead or driver.distance_suspended or driver.has_active_action() or not body.is_visible_in_tree()
	if suspended: pail.hide()

func _process(delta: float) -> void:
	if suspended or not pail.visible:
		last_grip=Vector3.INF
		return
	elapsed=minf(elapsed+delta,3.0)
	if still or delta<=0.: return
	var grip := pail.global_position
	if not last_grip.is_finite() or delta>.12 or grip.distance_squared_to(last_grip)>.12:
		last_grip=grip
		last_speed=Vector3.ZERO
		slope=Vector3.ZERO
		slope_rate=Vector3.ZERO
	else:
		var speed := ((grip-last_grip)/delta).slide(Vector3.UP)
		# Walking, turning and stopping drive the water. A full pail can
		# rise only a few millimetres before the water reaches the lip.
		slope_rate-=((speed-last_speed)*.65).limit_length(.42)
		last_speed=speed
		last_grip=grip
		var steps := maxi(1,ceili(delta/.022))
		var dt := delta/steps
		for i in steps:
			slope_rate-=slope*58.*dt
			slope_rate*=exp(-4.4*dt)
			slope=(slope+slope_rate*dt).limit_length(.064)
	var normal_shift := Vector2(slope.dot(pail.global_basis.x),slope.dot(pail.global_basis.z))
	for finish in water_finish: finish.set_shader_parameter("tilt",normal_shift)

func _fit_water() -> void:
	var wood := pail.mesh as ArrayMesh
	if wood==null: return
	for i in wood.get_surface_count():
		if wood.surface_get_name(i) not in ["water","meniscus"]: continue
		var original := wood.surface_get_material(i) as StandardMaterial3D
		if original==null: continue
		var finish := ShaderMaterial.new()
		finish.shader=preload("res://scripts/views/novel/siv_pail_water.gdshader")
		finish.set_shader_parameter("pigment",original.albedo_color)
		finish.set_shader_parameter("surface_roughness",original.roughness)
		water_finish.append(finish)
		pail.set_surface_override_material(i,finish)

func _process_modification() -> void:
	if suspended or not is_instance_valid(body) or not is_instance_valid(host): return
	var shoulder := Hand.world(rig,arm.upper)
	var across := (shoulder-Hand.world(rig,opposite)).slide(Vector3.UP).normalized()
	var front: Vector3=driver.get_visible_forward().slide(Vector3.UP).slide(across).normalized()
	if front.is_zero_approx() or across.is_zero_approx(): return
	var load_weight := 1. if still else smoothstep(.20,1.18,elapsed)
	if not driver.story_dialogue_active and driver.presentation_state in ["","life:idle"]:
		_bear_weight(across,load_weight)
		shoulder=Hand.world(rig,arm.upper)
	var elbow := Hand.world(rig,arm.lower)
	var reach := elbow.distance_to(shoulder)+elbow.distance_to(Hand.world(rig,arm.hand))
	var center := shoulder+across*.137+front*lerpf(.106,.088,load_weight)-Vector3.UP*reach*lerpf(.80,.88,load_weight)
	var grip := Hand.wrap_hand(rig,arm,center,front,across,front,.012,1.)
	if not grip.is_finite():
		pail.hide()
		return
	# With the bail fore-to-aft, a little wrist turn leaves the water level.
	var forward := front.rotated(Vector3.UP,.07)
	pail.global_transform=Transform3D(Basis(Vector3.UP.cross(forward),Vector3.UP,forward),grip)
	pail.show()
	if driver.story_dialogue_active: return
	var thin := .62 if still else (.28+.72*smoothstep(.22,.82,elapsed))*(1.-.55*smoothstep(1.8,3.,elapsed))
	for corner: int in lips:
		rig.set_bone_pose_position(corner,rig.get_bone_pose_position(corner)+lips[corner]*thin)

func _bear_weight(across: Vector3, weight: float) -> void:
	if weight<=0. or mini(lower_spine,mini(chest,carrying_clavicle))<0: return
	# Leave the pelvis and both boots in the original gait. His ribs shift
	# over the free hip as the full bucket draws down his coat shoulder.
	var roll:=Vector3.UP.cross(across)
	_turn_in_world(lower_spine,roll,-.054*weight)
	_turn_in_world(chest,roll,-.030*weight)
	_turn_in_world(carrying_clavicle,roll,.142*weight)
	# The empty arm comes away from his ribs just enough to balance him.
	# Its ordinary forward swing and elbow bend still come from locomotion.
	_turn_in_world(opposite,roll,.083*weight)

func _turn_in_world(joint: int, axis: Vector3, radians: float) -> void:
	var parent := (rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis).orthonormalized()
	var turn := (parent.inverse()*Basis(axis,radians)*parent).get_rotation_quaternion()
	rig.set_bone_pose_rotation(joint,turn*rig.get_bone_pose_rotation(joint))
