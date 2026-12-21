extends SkeletonModifier3D

const Cast = preload("res://scripts/story_cast_profile.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").ROOK_WOODS_TAG

var host: Node
var person: Node3D
var gate: Node3D
var talk: Node
var face: Node
var rig: Skeleton3D
var body: MeshInstance3D
var shoulder := -1
var neck := -1
var head := -1
var left_eye := -1
var right_eye := -1
var elapsed := 0.
var yaw := 0.
var still := false
var last_point := Vector3.INF
var held := false

static func for_page(page: Dictionary, person_: Node3D, settings: Node, prior):
	var game := (page[TAG] as WeakRef).get_ref() as Node
	if not is_instance_valid(game) or game.current_zone_id!="greyfen" or not is_instance_valid(person_):
		if is_instance_valid(prior): prior.retire()
		return null
	var visit=prior
	if is_instance_valid(visit) and (visit.person!=person_ or not visit._owns()):
		visit.retire()
		visit=null
	if visit==null:
		visit=new()
		if not visit._begin(game,person_,settings):
			visit.free()
			return null
	elif page.get("beat")=="toward_the_woods":
		# Even a quick reader sees the answer directed toward the north road.
		visit.elapsed=maxf(.74,visit.elapsed)
	page["dialogue_insert"]=Callable(visit,"compose")
	return visit

func _begin(game: Node, keeper: Node3D, settings: Node) -> bool:
	host=game
	person=keeper
	if Cast.registered_actor(host.zone_root,"rook")!=person: return false
	gate=host.zone_root.find_child("gate_wychwood",true,false) as Node3D
	# The visible gate lantern survives on the seamless map, where the
	# interactive zone trigger can be inactive or absent.
	if gate==null: gate=host.zone_root.find_child("Wychwood Gate Lantern",true,false) as Node3D
	if gate==null: gate=host.zone_root.find_child("WychwoodGateAnchor",true,false) as Node3D
	if gate==null: return false
	talk=person.get_node_or_null("StoryPerformance")
	body=person.find_child("C02_MotionFittedAssembly",true,false) as MeshInstance3D
	if talk==null or not is_instance_valid(talk.face) or body==null or body.skin==null: return false
	face=talk.face
	rig=body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null or not is_instance_valid(face.head_modifier) or face.head_modifier.get_parent()!=rig or not _owns(): return false
	shoulder=rig.find_bone("spine_03")
	neck=rig.find_bone("neck_01")
	head=rig.find_bone("Head")
	left_eye=rig.find_bone("Face_Eye_L")
	right_eye=rig.find_bone("Face_Eye_R")
	if [shoulder,neck,head,left_eye,right_eye].has(-1): return false
	var ahead: Vector3=talk.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var road:=(_woodline()-person.global_position).slide(Vector3.UP).normalized()
	if road.is_zero_approx() or ahead.is_zero_approx(): return false
	yaw=ahead.signed_angle_to(road,Vector3.UP)
	still=settings!=null and bool(settings.settings.get("reduced_motion",false))
	process_mode=Node.PROCESS_MODE_ALWAYS
	name="RookLooksPastKael"
	rig.add_child(self)
	return true

func _woodline() -> Vector3:
	var point:=gate.global_position
	point.y=person.global_position.y+1.9
	return point

func _owns() -> bool:
	return not is_queued_for_deletion() and is_instance_valid(host) and is_instance_valid(host.zone_root) and host.current_zone_id=="greyfen" \
		and is_instance_valid(person) and host.zone_root.is_ancestor_of(person) and is_instance_valid(gate) and host.zone_root.is_ancestor_of(gate) \
		and is_instance_valid(body) and body.is_visible_in_tree() and body.layers!=0 and is_instance_valid(talk) and talk.active \
		and talk.actor==person and talk.listener==host.player and person.get_meta("cast_dialogue_owner",0)==talk.get_instance_id() \
		and is_instance_valid(face) and face.conversation_active and not face.terminal_dead and is_instance_valid(talk.driver) \
		and talk.driver.story_dialogue_active and not talk.driver.distance_suspended and not talk.driver.dead

func _eyes() -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(left_eye).origin.lerp(rig.get_bone_global_pose(right_eye).origin,.5))

func _process(delta: float) -> void:
	if not _owns():
		retire()
		return
	var voice: Dictionary=talk.audio_source.get_dialogue_delivery(false) if is_instance_valid(talk.audio_source) else {}
	if voice.get("pending",false) or voice.get("paused",false): return
	elapsed=minf(3.,elapsed+minf(delta,.12))
	if held and face.attention_mode=="point" and not face.focus_point.is_equal_approx(last_point): return
	if face.attention_mode!="point" and (face.attention_mode!="actor" or face.focus_target!=host.player): return
	if not held and face.attention_mode=="point": return
	var origin:=_eyes()
	var listener: Vector3=host.player.global_position+Vector3.UP*float(host.player.get_meta("cast_eye_height",1.55))
	var toward:=origin.direction_to(listener)
	var road:=origin.direction_to(_woodline())
	var amount:=1. if still else smoothstep(.12,.40,elapsed)
	# Interpolate directions at a fixed distance: a far-away doorway should
	# not pull the pupils across the full distance on the very first frame.
	last_point=origin+toward.slerp(road,amount)*1.9
	held=face.set_focus_point(last_point)

func _turn(joint: int, angle: float) -> void:
	if absf(angle)<.0001: return
	var parent:=(rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis).orthonormalized()
	var delta:=(parent.inverse()*Basis(Vector3.UP,angle)*parent).get_rotation_quaternion()
	rig.set_bone_pose_rotation(joint,delta*rig.get_bone_pose_rotation(joint))

func _process_modification() -> void:
	if not _owns() or not held: return
	if face.attention_mode!="point" or not face.focus_point.is_equal_approx(last_point): return
	# The existing face driver owns both pupils, lids and the spoken mouth.
	# His eyes lead; only a farther look needs the neck and coat shoulder.
	var signed_extra:=signf(yaw)*maxf(0.,absf(yaw)-.20)
	_turn(head,clampf(signed_extra*.31,-.29,.29)*(1. if still else smoothstep(.23,.73,elapsed)))
	_turn(neck,clampf(signed_extra*.27,-.25,.25)*(1. if still else smoothstep(.26,.82,elapsed)))
	_turn(shoulder,clampf(signed_extra*.42,-.43,.43)*(1. if still else smoothstep(.37,1.10,elapsed)))

func compose(camera: Node, subject: Node3D) -> Dictionary:
	if not _owns() or subject!=person: return {}
	var eyes:=_eyes()
	var ahead: Vector3=talk.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var toward:=Basis(Vector3.UP,clampf(yaw*.40,-.40,.40))*ahead
	var focus:=eyes+Vector3.DOWN*.058+toward*.017
	var avoid: Dictionary={}
	avoid[host.player]=.24
	return Frame.compose(host,camera,focus,toward,Vector2(.17,.155),.65,"rook_at_the_north_road",avoid)

func retire() -> void:
	if is_queued_for_deletion(): return
	if held and _owns() and face.attention_mode=="point" and face.focus_point.is_equal_approx(last_point):
		face.set_focus_target(host.player)
	active=false
	set_process(false)
	queue_free()
