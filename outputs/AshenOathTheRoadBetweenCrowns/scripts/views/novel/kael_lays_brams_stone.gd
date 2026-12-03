extends SkeletonModifier3D
## Lower the original P01 right hand from a planted crouch. All skeletal
## changes belong to this modifier, and the one pebble belongs to the site.
const IK = preload("res://scripts/views/character_arm_ik.gd")

var rig: Skeleton3D
var player: CharacterBody3D
var pebble: MeshInstance3D
var film: Node
var resting: Transform3D
var local_rest: Transform3D
var feet: Array[Dictionary] = []
var arm: Dictionary
var spine := PackedInt32Array()
var near_boot := Vector3.ZERO
var forward := Vector3.ZERO
var across := Vector3.ZERO
var size_ratio := 1.
var span := 0.
var stopped := false
var seated := false

static func prepare(host: Node, item: MeshInstance3D):
	var p: CharacterBody3D = host.player
	var driver: Node = p.animation_driver
	if not is_instance_valid(driver) or not is_instance_valid(driver.character_root) or not p.is_on_floor(): return null
	var body := driver.character_root.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null or body.layers==0 or not body.is_visible_in_tree(): return null
	if driver.dead or driver.distance_suspended or driver.has_active_action() or driver.story_dialogue_active or driver.presentation_state!="" or is_instance_valid(driver.story_prop): return null
	if is_instance_valid(driver.life_modifier) and (driver.life_modifier.carried_activity!="" or driver.life_modifier.activity_prop!=""): return null
	if p.equipment_loadout.is_drawn() or p.equipment_loadout.is_transitioning() or p.attack_anim_time>0. or p.companion_gesture_time>0. or p.hurt_react_time>0. or p.dodge_time>0.: return null
	if p.bow_aiming or p.field_tool_aiming or p.beam_cast_state!="" or p.is_bow_training_active() or p.has_node(^"NovelBurden") or p.has_node(^"StoryWorkBundle"): return null
	var effect := new()
	effect.player=p
	effect.pebble=item
	effect.rig=body.get_node_or_null(body.skeleton) as Skeleton3D
	if effect.rig==null or effect.rig!=driver.get_skeleton() or not effect._bind():
		effect.free()
		return null
	return effect

func _bind() -> bool:
	arm=IK.bind_gripping_hand(rig,"r",1.)
	if arm.is_empty(): return false
	for name_: String in ["pelvis","spine_01","spine_02","spine_03","neck_01"]:
		var j:=rig.find_bone(name_)
		if j<0: return false
		spine.append(j)
	var other:=rig.find_bone("upperarm_l")
	if other<0: return false
	across=(IK.world(rig,arm.upper)-IK.world(rig,other)).slide(Vector3.UP).normalized()
	forward=Vector3.UP.cross(across).normalized()
	var shoulders: Vector3=IK.world(rig,arm.upper)
	var elbow:=IK.world(rig,arm.lower)
	span=shoulders.distance_to(elbow)+elbow.distance_to(IK.world(rig,arm.hand))
	size_ratio=span/.4914
	resting=pebble.global_transform
	local_rest=pebble.transform
	near_boot=player.global_position
	var delta:=resting.origin-near_boot
	# Do not drag Kael around the body, stretch his arm, or animate a
	# reverse-facing wrist when the player activated the wider Use area.
	if delta.dot(forward)<.04*size_ratio or delta.dot(forward)>.72*size_ratio or absf(delta.dot(across)-.09*size_ratio)>.32*size_ratio: return false
	for side: String in ["r","l"]:
		var leg:={"side":1. if side=="r" else -1.}
		for names: Array in [["upper","thigh_"],["lower","calf_"],["hand","foot_"]]:
			var j:=rig.find_bone(str(names[1])+side)
			if j<0: return false
			leg[names[0]]=j
		leg.boot=rig.global_transform*rig.get_bone_global_pose(leg.hand)
		feet.append(leg)
	return true

func start(director: Node, stage: Node3D) -> void:
	film=director
	name="KaelLaysBramsStone"
	rig.add_child(self)
	stage.tree_exiting.connect(retire,CONNECT_ONE_SHOT)

func _process_modification() -> void:
	if stopped or not is_instance_valid(pebble) or not is_instance_valid(film): return
	if player.equipment_loadout.is_drawn() or player.hurt_react_time>0. or near_boot.distance_squared_to(player.global_position)>.025:
		retire()
		return
	var t:=clampf(float(film.elapsed)/3.35,0.,1.)
	var lower:=smoothstep(.11,.62,t)
	var away:=smoothstep(.64,.91,t)
	# The cut finds him on his heels. As he lets the stone down, the knees
	# take the weight; both original boot transforms stay on their ground.
	_crouch(lerpf(.385,.258,lower)+.071*away)
	var point:=resting.origin+Vector3.UP*(.162*(1.-lower)+.041)+across*(.014*(1.-lower))
	var hand_target:=point+Vector3.UP*(.115*away)-forward*(.049*away)
	var down:=Vector3.DOWN
	var width:=(-across).slide(down).normalized()
	var desired:=Basis(width,down.cross(width),down)*Basis(arm.frame).inverse()
	var current:=rig.global_transform*rig.get_bone_global_pose(arm.hand)
	var palm_local: Vector3=arm.palm
	var offset: Vector3=desired*(current.basis.get_scale().abs()*palm_local)
	var wrist_goal:=hand_target-offset
	var shoulder:=IK.world(rig,arm.upper)
	var flat:=(shoulder-wrist_goal).slide(Vector3.UP).length_squared()
	var allowance:=sqrt(maxf(0.,pow(span-.012*size_ratio,2.)-flat))
	var settle:=clampf(shoulder.y-wrist_goal.y-allowance,0.,.095*size_ratio)
	if settle>0.: _set_seat(IK.world(rig,spine[0])-Vector3.UP*settle)
	_plant()
	var wrist:=IK.solve(rig,arm,wrist_goal,across,desired,across*.81+Vector3.DOWN*.35,1.)
	if not wrist.is_finite(): return
	var actual:=wrist+offset
	var pressure:=1.-smoothstep(.60,.80,t)
	if pressure>.01: IK.close_gripping_fingers(rig,arm,actual+width*.032-forward*.006-Vector3.UP*.007,.60*pressure)
	# The edge stays against his palm until ground contact. When his real
	# arm cannot meet the final few centimetres, the scene only shows the
	# settled stone; no prop sweeps from a distant wrist to the man's head.
	if t<.63 and not seated:
		var carried:=actual-Vector3.UP*.041
		if carried.distance_to(point-Vector3.UP*.041)<.037*size_ratio:
			pebble.global_position=carried.lerp(resting.origin,smoothstep(.54,.62,t))
		else:
			seated=true
			pebble.transform=local_rest
	elif not seated:
		seated=true
		pebble.transform=local_rest

func _crouch(height: float) -> void:
	_set_seat(near_boot-forward*.047*size_ratio+Vector3.UP*height*size_ratio)
	for i in 4:
		var from:=IK.world(rig,spine[i]).direction_to(IK.world(rig,spine[i+1]))
		if from.is_zero_approx(): continue
		var pitch:=deg_to_rad(37.+10.*i)
		var to:=Vector3.UP*cos(pitch)+forward*sin(pitch)
		var frame_basis:=rig.global_basis
		var joint_parent:=rig.get_bone_parent(spine[i])
		if joint_parent>=0: frame_basis*=rig.get_bone_global_pose(joint_parent).basis
		frame_basis=frame_basis.orthonormalized()
		var turn:=frame_basis.inverse()*Basis(Quaternion(from,to))*frame_basis
		rig.set_bone_pose_rotation(spine[i],turn.get_rotation_quaternion()*rig.get_bone_pose_rotation(spine[i]))

func _set_seat(seat: Vector3) -> void:
	var hip:=spine[0]
	var parent:=rig.get_bone_parent(hip)
	var frame:=rig.global_transform
	if parent>=0: frame*=rig.get_bone_global_pose(parent)
	rig.set_bone_pose_position(hip,frame.affine_inverse()*seat)

func _plant() -> void:
	for leg in feet:
		var boot: Transform3D=leg.boot
		IK.solve(rig,leg,boot.origin,across,boot.basis.orthonormalized(),forward*.80+across*float(leg.side)*.57,1.)

func retire() -> void:
	if stopped: return
	stopped=true
	active=false
	if is_instance_valid(pebble) and pebble.is_inside_tree(): pebble.transform=local_rest
	queue_free()
