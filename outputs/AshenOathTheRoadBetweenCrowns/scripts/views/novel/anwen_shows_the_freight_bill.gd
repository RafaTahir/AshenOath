extends SkeletonModifier3D

const IK = preload("res://scripts/views/character_arm_ik.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").ANWEN_FREIGHT_TAG
const ART := "res://assets/characters/anwens_freight_bill.res"
const ROAD := "main_road_of_crows"
const ADDED := "sister_anwen.freight_addition"

var host: Node
var actor: Node3D
var talk: Node
var rig: Skeleton3D
var skin: MeshInstance3D
var sheet: MeshInstance3D
var arm: Dictionary
var index := PackedInt32Array()
var thumb := PackedInt32Array()
var fingers := PackedInt32Array()
var held_fingers: Array[Quaternion] = []
var index_pad := Vector3.ZERO
var thumb_pad := Vector3.ZERO
var grip := Vector3.ZERO
var eye := -1
var other_shoulder := -1
var studied := false
var settled := false
var elapsed := 0.

static func bind_account(game: Node, keeper: Node3D, scene: Dictionary) -> void:
	if game.current_zone_id != "greyfen" or not is_instance_valid(keeper) or Cast.registered_actor(game.zone_root,"sister_anwen") != keeper: return
	if game.story_state.get_flag("novel_edition",0) != 1 or game.quests.is_completed(ROAD) or game.quests.is_objective_done(ROAD,"fight_ghoulkin"): return
	var pages: Array = scene.get("pages",[])
	for page: Dictionary in pages:
		if page.get("line_id") == ADDED: return
	for i in pages.size():
		var name_page: Dictionary = pages[i]
		if name_page.get("line_id") != "sister_anwen.names" or i+1 >= pages.size(): continue
		if pages[i+1].get("line_id") != "sister_anwen.north_road": continue
		name_page[TAG] = weakref(game)
		var words := "Salt, fittings, bundles of shrine feathers. At the foot of the bill, a different hand has added one sack of recovered metal. There’s no signature."
		var detail := {"scene_id":"sister_anwen", "speaker":"Narrator", "speaker_id":"narrator", "text":words,
			"line_id":ADDED, "text_id":ADDED, "performance":{"framing":"authored_close","gesture":""}}
		detail[TAG] = weakref(game)
		pages.insert(i+1,detail)
		return

static func for_page(page: Dictionary, person: Node3D, settings: Node, prior):
	var game := (page[TAG] as WeakRef).get_ref() as Node
	if not is_instance_valid(game) or not is_instance_valid(person): return null
	if is_instance_valid(prior) and (prior.actor != person or not prior._owns()):
		prior.retire()
		prior = null
	var visit = prior
	if visit == null:
		visit = new()
		if not visit._mount(game,person,settings):
			visit.free()
			return null
	visit.studied = page.get("line_id") == ADDED
	page["dialogue_insert"] = Callable(visit,"compose")
	return visit

func _mount(game: Node, person: Node3D, settings: Node) -> bool:
	host = game
	actor = person
	talk = actor.get_node_or_null("StoryPerformance")
	skin = actor.find_child("C01_MotionFittedAssembly",true,false) as MeshInstance3D
	if skin == null: skin = actor.find_child("Anwen_Review_body",true,false) as MeshInstance3D
	if not _owns() or not ResourceLoader.exists(ART,"ArrayMesh"): return false
	rig = skin.get_node_or_null(skin.skeleton) as Skeleton3D
	if rig == null or talk.driver.get_skeleton() != rig: return false
	arm = IK.bind_gripping_hand(rig,"l",-1.)
	other_shoulder = rig.find_bone("upperarm_r")
	eye = rig.find_bone("Face_Eye_L")
	if arm.is_empty() or other_shoulder < 0 or eye < 0 or _busy(): return false
	for digit in ["index","thumb","middle","ring","pinky"]:
		for j in [1,2,3]:
			var id := rig.find_bone("%s_0%d_l" % [digit,j])
			if id < 0: return false
			fingers.append(id)
			if digit == "index": index.append(id)
			elif digit == "thumb": thumb.append(id)
	var mesh := load(ART) as ArrayMesh
	if mesh == null or not mesh.has_meta("thumb_pad") or not mesh.has_meta("index_pad"): return false
	index_pad = mesh.get_meta("index_pad")
	thumb_pad = mesh.get_meta("thumb_pad")
	grip = mesh.get_meta("paper_grip")
	sheet = MeshInstance3D.new()
	sheet.name = "BramsFreightBill"
	sheet.mesh = mesh
	sheet.layers = skin.layers
	sheet.cast_shadow = skin.cast_shadow
	settled = settings != null and bool(settings.settings.get("reduced_motion",false))
	name = "AnwenShowsTheFreightBill"
	process_mode = Node.PROCESS_MODE_ALWAYS
	rig.add_child(self)
	add_child(sheet)
	sheet.global_transform = _presentation(1. if settled else 0.)
	return true

func _owns() -> bool:
	return not is_queued_for_deletion() and is_instance_valid(host) and is_instance_valid(actor) and host.current_zone_id=="greyfen" \
		and is_instance_valid(talk) and talk.active and talk.actor==actor and talk.listener==host.player \
		and actor.get_meta("cast_dialogue_owner",0)==talk.get_instance_id() and not actor.has_meta("cast_work_owner") \
		and not actor.has_meta("cast_cinematic_owner") and is_instance_valid(talk.driver) and talk.driver.story_dialogue_active \
		and not talk.driver.dead and not talk.driver.distance_suspended and is_instance_valid(skin) and skin.skin!=null and skin.layers!=0 and skin.is_visible_in_tree()

func _busy() -> bool:
	for node in rig.get_children():
		var socket := node as BoneAttachment3D
		if socket==null or (socket.bone_name!=&"hand_l" and socket.bone_idx!=int(arm.hand)): continue
		for item: GeometryInstance3D in socket.find_children("*","GeometryInstance3D",true,false):
			if item.layers!=0 and item.is_visible_in_tree(): return true
	return false

func _presentation(lift: float) -> Transform3D:
	var shoulder := IK.world(rig,arm.upper)
	var across := (shoulder-IK.world(rig,other_shoulder)).slide(Vector3.UP).normalized()
	var front: Vector3 = talk.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var normal := (front + Vector3.UP*lerpf(.76,.35,lift) + across*.1).normalized()
	var x := Vector3.UP.cross(normal).normalized()
	var plane := Basis(x,normal.cross(x),normal)
	var length := shoulder.distance_to(IK.world(rig,arm.lower)) + IK.world(rig,arm.lower).distance_to(IK.world(rig,arm.hand))
	var at := shoulder + length*(front*lerpf(.42,.63,lift) - across*.09 - Vector3.UP*lerpf(.67,.43,lift))
	return Transform3D(plane,at-plane*grip)

func _process(delta: float) -> void:
	if not _owns() or _busy():
		retire()
		return
	var delivery: Dictionary = talk.audio_source.get_dialogue_delivery(false) if is_instance_valid(talk.audio_source) else {}
	if not settled and not delivery.get("paused",false) and not delivery.get("pending",false):
		elapsed = minf(2.,elapsed+minf(delta,.1))

func _contact(joint: int, offset: Vector3) -> Vector3:
	return rig.global_transform * (rig.get_bone_global_pose(joint) * offset)

func _bend(chain: PackedInt32Array, pad: Vector3, target: Vector3) -> void:
	for pass_index in 3:
		for k in [2,1,0]:
			var bone := chain[k]
			var joint := IK.world(rig,bone)
			var actual := _contact(chain[2],pad)
			if actual.distance_squared_to(target)<.00000018: return
			var a := joint.direction_to(actual)
			var b := joint.direction_to(target)
			if a.is_zero_approx() or b.is_zero_approx(): continue
			var arc := Quaternion(a,b)
			var limit := lerpf(.28,.45,float(k)/2.)
			if arc.get_angle()>limit: arc=Quaternion.IDENTITY.slerp(arc,limit/arc.get_angle())
			var parent := (rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis).orthonormalized()
			var turn := (parent.inverse()*Basis(arc)*parent).get_rotation_quaternion()
			rig.set_bone_pose_rotation(bone,turn*rig.get_bone_pose_rotation(bone))

func _process_modification() -> void:
	if not _owns() or not is_instance_valid(sheet): return
	var lift := 1. if settled else smoothstep(.08,1.25,elapsed)
	var pose := _presentation(lift)
	var at := pose*grip
	var side := (IK.world(rig,arm.upper)-IK.world(rig,other_shoulder)).slide(Vector3.UP).normalized()
	var along := (Vector3.UP*.50 - side*.78 - pose.basis.z*.13).normalized()
	var dorsal := pose.basis.z.slide(along).normalized()
	var wrist := Basis(along.cross(dorsal),along,dorsal)*(arm.frame as Basis).inverse()
	var scale_at_wrist := (rig.global_basis*rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	var goal := at - wrist*(scale_at_wrist*Vector3(arm.palm)*1.32)
	if not IK.solve(rig,arm,goal,-side,wrist,Vector3.DOWN+side*.65,1.).is_finite(): return
	if held_fingers.is_empty():
		IK.close_gripping_fingers(rig,arm,at,.38)
		# Capture a comfortable grip in wrist space. The paper and these
		# fingers then move together through both pages of the conversation.
		var joint_contact := _contact(index[2],index_pad).lerp(_contact(thumb[2],thumb_pad),.36)
		_bend(index,index_pad,joint_contact-pose.basis.z*.00014)
		_bend(thumb,thumb_pad,_contact(index[2],index_pad)+pose.basis.z*.00028)
		for bone in fingers: held_fingers.append(rig.get_bone_pose_rotation(bone))
	else:
		for k in fingers.size(): rig.set_bone_pose_rotation(fingers[k],held_fingers[k])
	var pinched := _contact(index[2],index_pad).lerp(_contact(thumb[2],thumb_pad),.5)
	sheet.global_transform = Transform3D(pose.basis,pinched-pose.basis*grip)
	sheet.set_blend_shape_value(0,1. if settled else smoothstep(.38,1.70,elapsed))

func compose(camera: Node, subject: Node3D) -> Dictionary:
	if actor!=subject or not _owns(): return {}
	var pose := _presentation(1.)
	var avoid := {}
	avoid[host.player] = .22
	var face := IK.world(rig,eye)
	if studied:
		return Frame.compose(host,camera,pose.origin,pose.basis.z,Vector2(.136,.093),.45,"anwen_freight_ink",avoid)
	return Frame.compose(host,camera,face.lerp(pose.origin,.52),pose.basis.z,Vector2(.26,maxf(.25,absf(face.y-pose.origin.y)*.64)),.94,"anwen_freight_and_face",avoid)

func retire() -> void:
	if is_queued_for_deletion(): return
	active = false
	set_process(false)
	if is_instance_valid(sheet): sheet.hide()
	queue_free()
