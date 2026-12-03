extends SkeletonModifier3D

## At the shrine Kael asks what to call out for the missing boy. Anwen starts
## to form his name while she is still listening. The speaker keeps the jaw
## for every audible/voiced word of her actual reply.
const TOPIC := "anwen_orens_other_name"
const Cast = preload("res://scripts/story_cast_profile.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const Head = preload("res://scripts/story_head_modifier.gd")

var game: Node
var keeper: Node3D
var talk: Node
var face: MeshInstance3D
var head: Head
var eyes := PackedInt32Array()
var mouth := PackedInt32Array()
var jaw := -1
var elapsed := 0.
var still := false


static func on_page(host: Node, person: Node3D, page: Dictionary) -> void:
	if str(page.get("topic_id","")) != TOPIC or host.current_zone_id != "greyfen": return
	if not is_instance_valid(person) or not person.is_visible_in_tree() or Cast.registered_actor(host.zone_root,"sister_anwen") != person: return
	var performance := person.get_node_or_null("StoryPerformance")
	if performance == null or not performance.active or performance.actor != person or performance.listener != host.player: return
	var model := person.find_child("Anwen_Review_face",true,false) as MeshInstance3D
	if model == null or model.skin == null or not model.is_visible_in_tree() or model.layers == 0: return
	var skeleton := model.get_node_or_null(model.skeleton) as Skeleton3D
	var current := performance.face.head_modifier as Head if is_instance_valid(performance.face) else null
	if skeleton == null or current == null or current.get_parent() != skeleton or not current.has_living_face(): return
	# Both pages share one existing conversation frame. Returning to the
	# questions or advancing past the answer releases it by the normal route.
	page["dialogue_insert"] = _frame.bind(weakref(host),weakref(person),weakref(skeleton))
	var style: Dictionary = page.get("performance",{}).duplicate()
	style["listener_gesture"] = ""
	page["performance"] = style
	if page.get("beat","") != "before_the_name" or page.get("speaker_id","") != "player": return
	var visit := new()
	visit.game = host
	visit.keeper = person
	visit.talk = performance
	visit.face = model
	visit.head = current
	visit.jaw = skeleton.find_bone(&"Face_Jaw")
	for side: String in ["L","R"]:
		visit.eyes.append(skeleton.find_bone("Face_Eye_"+side))
		visit.mouth.append(skeleton.find_bone("Face_Mouth_"+side))
	if visit.jaw < 0 or visit.eyes.has(-1) or visit.mouth.has(-1):
		visit.free()
		return
	visit.still = is_instance_valid(host.settings) and bool(host.settings.settings.get("reduced_motion",false))
	visit.name = "AnwenRemembersTrouble"
	visit.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(visit)
	host.hud.dialogue_speech_interrupted.connect(visit.retire,CONNECT_ONE_SHOT)
	host.hud.dialogue_closed.connect(visit.retire,CONNECT_ONE_SHOT)
	person.tree_exiting.connect(visit.retire,CONNECT_ONE_SHOT)


static func _frame(camera: Node, subject: Node3D, host_ref: WeakRef, keeper_ref: WeakRef, rig_ref: WeakRef) -> Dictionary:
	var host: Node = host_ref.get_ref()
	var person: Node3D = keeper_ref.get_ref()
	var skeleton: Skeleton3D = rig_ref.get_ref()
	if not is_instance_valid(host) or not is_instance_valid(person) or subject != person or not is_instance_valid(skeleton): return {}
	var talk_owner := person.get_node_or_null("StoryPerformance")
	if talk_owner == null or not talk_owner.active or not is_instance_valid(talk_owner.driver): return {}
	var l := skeleton.find_bone(&"Face_Eye_L")
	var r := skeleton.find_bone(&"Face_Eye_R")
	if l < 0 or r < 0: return {}
	var eyes_at := skeleton.to_global((skeleton.get_bone_global_pose(l).origin + skeleton.get_bone_global_pose(r).origin)*.5)
	var forward: Vector3 = talk_owner.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var avoid := {}
	avoid[host.player] = .25
	return Frame.compose(host,camera,eyes_at-Vector3.UP*.049,forward,Vector2(.17,.14),.82,"anwen_recalls_the_name_%d"%person.get_instance_id(),avoid)


func _owns() -> bool:
	return not is_queued_for_deletion() and is_instance_valid(game) and game.current_zone_id == "greyfen" \
		and is_instance_valid(keeper) and keeper.is_visible_in_tree() and is_instance_valid(talk) and talk.active \
		and talk.actor == keeper and talk.listener == game.player and keeper.get_meta("cast_dialogue_owner",0) == talk.get_instance_id() \
		and is_instance_valid(talk.driver) and not talk.driver.dead and not talk.driver.distance_suspended and talk.driver.story_dialogue_active \
		and is_instance_valid(face) and face.is_visible_in_tree() and face.layers != 0 and is_instance_valid(talk.face) \
		and talk.face.conversation_active and not talk.face.terminal_dead and talk.face.head_modifier == head \
		and is_instance_valid(head) and head.active and head.get_parent() == get_parent()


func _process(delta: float) -> void:
	if not _owns() or talk.speaking or talk.page_speaker != "player":
		retire()
		return
	if still: return
	var audio: Node = talk.audio_source
	var delivery: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if delivery.get("paused",false) or delivery.get("pending",false): return
	elapsed = minf(2.,elapsed+minf(.10,delta))


func _process_modification() -> void:
	if not _owns() or talk.speaking or talk.page_speaker != "player": return
	var rig := get_skeleton()
	var prepare := .75 if still else smoothstep(.32,.66,elapsed)*(1.-smoothstep(1.30,1.72,elapsed))
	var open := .55 if still else smoothstep(.58,1.00,elapsed)*(1.-smoothstep(1.18,1.66,elapsed))
	if prepare + open <= .0001: return
	# The two corners gather first. Only then does her lower lip part. This
	# is one interrupted beginning, rather than a second speech animation.
	rig.set_bone_pose_position(jaw,rig.get_bone_pose_position(jaw)+rig.get_bone_rest(jaw).basis*Vector3(0,-.0026*open,.0008*open))
	rig.set_bone_pose_rotation(jaw,rig.get_bone_pose_rotation(jaw)*Quaternion(Vector3.RIGHT,.075*open))
	for i in mouth.size():
		var joint := mouth[i]
		var inward := -.0010 if i == 0 else .0013
		rig.set_bone_pose_position(joint,rig.get_bone_pose_position(joint)+rig.get_bone_rest(joint).basis*Vector3(inward*prepare,-.0016*open,.0013*prepare))
		# Fitted eyes drop briefly with her thought, then return to Kael.
		joint = eyes[i]
		rig.set_bone_pose_rotation(joint,rig.get_bone_pose_rotation(joint)*Quaternion(Vector3.RIGHT,.082*prepare))


func retire() -> void:
	if is_queued_for_deletion(): return
	active = false
	set_process(false)
	queue_free()
