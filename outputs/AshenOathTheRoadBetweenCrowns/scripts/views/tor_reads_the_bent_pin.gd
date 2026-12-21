extends RefCounted

## Kael has just returned the spare iron. For this cut the actual forge
## pattern is in Tor's left hand; its peg, sector and save owner stay put.
const Details = preload("res://scripts/greyfen_village_details.gd")
const Pattern = preload("res://scripts/builders/novel/tor_cart_pattern.gd")
const Repair = preload("res://scripts/models/greyfen_cart_repair.gd")
const Cast = preload("res://scripts/views/novel/field_cast.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Hand = preload("res://scripts/views/character_arm_ik.gd")
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const ACTION := preload("res://scripts/models/novel_dialogue_page.gd").PIN_DEMONSTRATION_ACTION

var game: Node
var actor: Node3D
var pattern: MeshInstance3D
var peg: Node3D
var pose: Smith
var focus_side:=Vector3.BACK
var eye_mark:=Vector3(.003,.023,0.)
var nick_mark:=Vector3(.008,-.088,.008)
var still:=false
var claim:=0
var saved:=Transform3D.IDENTITY
var original_top:=false
var lent:=false
var stop: Callable

static func passage(state: Node) -> Dictionary:
	if not Repair.returned_pin(state) or state.get_flag("novel_step_gate_hub",0)!=3: return {}
	return {"shots":[_shot()]}

static func _shot() -> Dictionary:
	return {"site_arrangement":new(),"subject":"node:TorReadsTheIron","framing":"insert",
		"target_height":0.,"include_player":false,"elevation_degrees":6.,"distance":.83,"seconds":3.55,
		"caption":"Tor turns the iron. The crack catches the light just above the bend."}

static func offered(game: Node, person: Node3D) -> bool:
	return is_instance_valid(person) and game.current_zone_id == "greyfen" and Repair.returned_pin(game.story_state) \
		and Cast.resident(game.zone_root, "blacksmith_tor") == person and person.is_visible_in_tree()

static func revisit(layer: Node, game: Node, person: Node3D) -> void:
	if not is_instance_valid(layer) or not offered(game, person) or not person.is_interaction_enabled(): return
	if not is_instance_valid(game.player) or person.global_position.distance_squared_to(game.player.global_position) > 3.6 * 3.6: return
	if not layer.pending.is_empty() or game._story_has_active_combat() or not game.input_router.is_gameplay_context(): return
	if Direction.play_arrangement(layer, game, ACTION, person, _shot(), "The cracked hub"): return
	# His injured wrist or a tool in his hand can rule out the demonstration.
	# The same iron remains within sight on the forge rack.
	var details := Details.current(game)
	if is_instance_valid(details) and not Pattern.present(layer, game, details.props.get("forge_tools")):
		game.hud.toast("Tor nods toward his tools. The bent pin hangs by its eye.", 4.0)

func bind_site(host: Node, site: Node3D, shot: Dictionary) -> bool:
	if host.current_zone_id!="greyfen" or not Repair.returned_pin(host.story_state) or host._story_has_active_combat(): return false
	game=host
	actor=Cast.resident(host.zone_root,"blacksmith_tor")
	if actor!=site or not is_instance_valid(actor) or not actor.is_visible_in_tree() or Presence.has_protected_owner(actor): return false
	if actor.global_position.distance_squared_to(host.player.global_position)>9.: return false
	var details:=Details.current(host)
	if not is_instance_valid(details): return false
	var rack:=details.props.get("forge_tools") as Node3D
	if not is_instance_valid(rack): return false
	Pattern.project(rack,host.story_state)
	pattern=rack.get_node_or_null("HubPinPattern/BentIron") as MeshInstance3D
	if pattern==null or pattern.mesh==null or not pattern.is_visible_in_tree() or pattern.is_queued_for_deletion(): return false
	peg=pattern.get_parent() as Node3D
	eye_mark=pattern.mesh.get_meta("eye",eye_mark)
	nick_mark=pattern.mesh.get_meta("nick",nick_mark)
	pose=Smith.fit(actor)
	if pose==null: return false
	if not Presence.claim(actor,"work",get_instance_id()):
		pose.free()
		pose=null
		return false
	claim=get_instance_id()
	# Approach from his left so the near fingers hold the eye while the
	# nick is completely below the hand and turned towards the lens.
	focus_side=(pose.front()*.61-pose.across()*.79).normalized()
	shot.axis=focus_side
	var settings: Node=host.input_router.settings_manager
	still=settings!=null and settings.settings.get("reduced_motion",false)
	return true

func dress(stage: Node3D) -> void:
	stop=Callable(stage.get_parent(),"skip")
	stage.tree_exiting.connect(_restore,CONNECT_ONE_SHOT)
	actor.tree_exiting.connect(stop,CONNECT_ONE_SHOT|CONNECT_DEFERRED)
	pattern.tree_exiting.connect(stop,CONNECT_ONE_SHOT|CONNECT_DEFERRED)
	saved=pattern.transform
	original_top=pattern.top_level
	lent=true
	pattern.top_level=true
	var aim:=Marker3D.new()
	aim.name="TorReadsTheIron"
	stage.add_child(aim)
	pose.iron=pattern
	pose.pivot=eye_mark+Vector3(-.011,.008,.001)
	pose.nick=nick_mark
	pose.lens=focus_side
	pose.aim=aim
	pose.fraction=.69 if still else 0.
	pose.rig.add_child(pose)
	pose.frame_pin(pose.goal())
	if still: return
	var timer:=Turning.new()
	timer.hand=pose
	stage.add_child(timer)

func _restore() -> void:
	if lent and is_instance_valid(pattern):
		if stop.is_valid() and pattern.tree_exiting.is_connected(stop): pattern.tree_exiting.disconnect(stop)
		if is_instance_valid(peg) and pattern.get_parent()==peg:
			pattern.top_level=original_top
			pattern.transform=saved
	lent=false
	if is_instance_valid(actor):
		if stop.is_valid() and actor.tree_exiting.is_connected(stop): actor.tree_exiting.disconnect(stop)
		Presence.release(actor,"work",claim)
	if is_instance_valid(pose):
		pose.active=false
		if pose.get_parent()==null: pose.free()
		else: pose.queue_free()
	pose=null

class Turning extends Node:
	var hand: Smith
	var elapsed:=0.
	func _process(delta: float) -> void:
		if not is_instance_valid(hand): return
		elapsed=minf(elapsed+delta,3.22)
		hand.fraction=elapsed/3.22
		if elapsed>=3.22: set_process(false)

class Smith extends SkeletonModifier3D:
	var rig: Skeleton3D
	var driver: Node
	var arm: Dictionary
	var shoulder_r:= -1
	var eye:= -1
	var head:= -1
	var tip:= -1
	var mid:= -1
	var thumb:= -1
	var temple: Node3D
	var iron: Node3D
	var aim: Marker3D
	var pivot:=Vector3.ZERO
	var nick:=Vector3.ZERO
	var lens:=Vector3.BACK
	var fraction:=0.
	var pinch_local:=Vector3.ZERO
	var neck_scale:=1.

	static func fit(smith: Node3D):
		var body:=smith.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
		if body==null or body.mesh==null or body.skin==null or not body.is_visible_in_tree() or body.layers==0: return null
		var bones:=body.get_node_or_null(body.skeleton) as Skeleton3D
		var animation:=smith.find_child("CharacterAnimationDriver",true,false)
		if bones==null or not bones.can_process() or animation==null or not animation.is_valid(): return null
		if animation.dead or animation.distance_suspended or animation.story_dialogue_active or animation.has_active_action(): return null
		if animation.novel_injury in [&"novel_tor_braced",&"novel_tor_stiff_wrist"]: return null
		for child: Node in bones.get_children():
			var socket:=child as BoneAttachment3D
			if socket==null or socket.bone_name!=&"hand_l": continue
			for raw: Node in socket.find_children("*","GeometryInstance3D",true,false):
				if raw.is_visible_in_tree() and raw.layers!=0: return null
		var left:=Hand.bind_gripping_hand(bones,"l",-1.)
		if left.is_empty(): return null
		var pose:=Smith.new()
		pose.rig=bones
		pose.driver=animation
		pose.arm=left
		pose.shoulder_r=bones.find_bone("upperarm_r")
		pose.eye=bones.find_bone("Face_Eye_L")
		pose.head=bones.find_bone("Head")
		pose.tip=bones.find_bone("index_03_l")
		pose.mid=bones.find_bone("index_02_l")
		pose.thumb=bones.find_bone("thumb_03_l")
		if mini(mini(pose.tip,pose.mid),mini(mini(pose.thumb,pose.eye),mini(pose.head,pose.shoulder_r)))<0:
			pose.free()
			return null
		var local:=bones.get_bone_global_rest(int(left.hand)).affine_inverse()
		pose.pinch_local=local*bones.get_bone_global_rest(pose.tip).origin.lerp(bones.get_bone_global_rest(pose.thumb).origin,.37)
		var elbow:=Hand.world(bones,int(left.lower))
		var shoulder:=Hand.world(bones,int(left.upper))
		var reach:=shoulder.distance_to(elbow)+elbow.distance_to(Hand.world(bones,int(left.hand)))
		pose.neck_scale=clampf(reach/.62,.78,1.16)
		pose.temple=smith.find_child("TorForgeTemple",true,false) as Node3D
		if pose.across().is_zero_approx() or pose.front().is_zero_approx() or shoulder.distance_to(pose.goal())>reach*.94:
			pose.free()
			return null
		return pose

	func across() -> Vector3:
		return (Hand.world(rig,shoulder_r)-Hand.world(rig,int(arm.upper))).slide(Vector3.UP).normalized()

	func front() -> Vector3:
		return (driver.get_visible_forward() as Vector3).slide(Vector3.UP).slide(across()).normalized()

	func goal() -> Vector3:
		var lift:=smoothstep(.09,.49,fraction)
		var rest:=smoothstep(.80,1.,fraction)
		return Hand.world(rig,eye)+(front()*(.241+.020*lift)-across()*.044-Vector3.UP*(.098-.060*lift+.014*rest))*neck_scale

	func iron_basis() -> Basis:
		var display:=Basis.looking_at(-lens,Vector3.UP)
		var roll:=smoothstep(.23,.74,fraction)
		return display*Basis(Vector3.UP,lerpf(-.59,.22,roll))*Basis(Vector3.BACK,-.22+.065*roll)

	func frame_pin(held: Vector3) -> void:
		if not is_instance_valid(iron) or not is_instance_valid(aim): return
		var facing:=iron_basis()
		iron.global_transform=Transform3D(facing,held-facing*pivot)
		var face:=Hand.world(rig,eye)
		if is_instance_valid(temple) and temple.is_visible_in_tree() and temple.global_position.distance_squared_to(face)<.022:
			face=face.lerp(temple.global_position,.22)
		aim.global_position=iron.to_global(nick).lerp(face,.43)

	func _process_modification() -> void:
		if not is_instance_valid(iron) or not is_instance_valid(aim): return
		var at:=goal()
		var tilt:=smoothstep(.06,.52,fraction)*(1.-.32*smoothstep(.78,1.,fraction))
		var turned:=Quaternion(across(),deg_to_rad(3.9)*tilt)
		var basis: Quaternion=(rig.global_basis*rig.get_bone_global_pose(head).basis).orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(head,(rig.get_bone_pose_rotation(head)*basis.inverse()*turned*basis).normalized())
		var fingers:=(front()*.72+Vector3.UP*.44+across()*.24).normalized()
		var normal:=(-across()*.80+front()*.20).slide(fingers).normalized()
		var wrist:=Basis(fingers.cross(normal),fingers,normal)*(arm.frame as Basis).inverse()
		var scale_at_hand: Vector3=(rig.global_basis*rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
		var wrist_goal:=at-wrist*(scale_at_hand*pinch_local)
		var pole:=-across()*.62+Vector3.DOWN
		var solved:=Hand.solve(rig,arm,wrist_goal,across(),wrist,pole,1.)
		if not solved.is_finite(): return
		Hand.close_gripping_fingers(rig,arm,at,.53)
		var finger:=Hand.world(rig,tip)
		var pad:=finger+(finger-Hand.world(rig,mid)).normalized()*.007
		var pinched:=pad.lerp(Hand.world(rig,thumb),.38)
		frame_pin(pinched)
