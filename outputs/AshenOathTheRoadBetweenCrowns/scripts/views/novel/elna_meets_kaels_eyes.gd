extends Node

## Elna takes a moment after Harl's story, then looks directly at her listener.
## Her existing face driver owns the eyes, head, blink and the speaking jaw.
const SCENE := preload("res://scripts/models/novel_dialogue_page.gd").ELNA_EYELINE_SCENE
const LINE := "You can know that and still hear what I ask next."

var talk: Node
var face: Node
var rig: Skeleton3D
var kael: Node3D
var shoe := -1
var eye := -1
var elapsed := 0.0
var reduced := false
var last_point := Vector3.ZERO
var owns_point := false
var met_eyes := false
var finished := false

static func for_page(page: Dictionary, context: Dictionary, elna: Node3D, speaker: Node3D, listener: Node3D, settings: Node):
	if page.get("scene_id") != SCENE or page.get("speaker_id") != "elna" or page.get("beat") != "line" or page.get("text") != LINE:
		return null
	if context.get("zone_id") != "greyfen" or context.get("actor_id") != SCENE or elna != speaker: return null
	if not is_instance_valid(elna) or not is_instance_valid(listener) or elna.get("interaction_id") != SCENE: return null
	var delivery := elna.get_node_or_null("StoryPerformance")
	if delivery == null or not delivery.active or delivery.listener != listener or elna.get_meta("cast_dialogue_owner",0) != delivery.get_instance_id(): return null
	var native := elna.find_child("C05_MotionFittedAssembly",true,false) as MeshInstance3D
	if native == null or native.layers == 0 or not native.is_visible_in_tree() or not is_instance_valid(delivery.face) or not delivery.face.valid: return null
	var armature := native.get_node_or_null(native.skeleton) as Skeleton3D
	if armature == null or not is_instance_valid(delivery.face.head_modifier) or delivery.face.head_modifier.get_parent() != armature: return null
	var toe := armature.find_bone("ball_l")
	var eye_bone := armature.find_bone("Face_Eye_L")
	if toe < 0 or eye_bone < 0: return null
	var beat := new()
	beat.name = "ElnaMeetsKaelsEyes"
	beat.talk = delivery
	beat.face = delivery.face
	beat.rig = armature
	beat.kael = listener
	beat.shoe = toe
	beat.eye = eye_bone
	beat.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	beat.process_mode = Node.PROCESS_MODE_ALWAYS
	delivery.add_child(beat)
	return beat

func _process(delta: float) -> void:
	if not _owns_face():
		retire()
		return
	var audio: Node = talk.audio_source
	var delivery: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if delivery.get("paused",false) or delivery.get("pending",false): return
	if reduced or elapsed >= 1.28:
		_hand_back()
		finished = true
		set_process(false)
		return
	# Look along the line from her actual eye to her own shoe. The driver's
	# anatomical limits share that steep angle between the eyes and the neck.
	var origin := rig.to_global(rig.get_bone_global_pose(eye).origin)
	var toe := rig.to_global(rig.get_bone_global_pose(shoe).origin)
	var partner := kael.global_position + Vector3.UP * float(kael.get_meta("cast_eye_height",1.55))
	var towards := origin.direction_to(partner)
	var down := origin.direction_to(toe)
	if towards.is_zero_approx() or down.is_zero_approx():
		retire()
		return
	if elapsed >= .74 and not met_eyes:
		met_eyes = true
		if face.expression == "neutral": face.set_expression("resolute")
	var lower := smoothstep(0.0,.24,elapsed) * (1.0-smoothstep(.51,1.18,elapsed))
	last_point = origin + towards.slerp(down,lower) * maxf(.65,origin.distance_to(partner))
	face.set_focus_point(last_point)
	owns_point = true
	elapsed += minf(.10,delta)

func _owns_face() -> bool:
	if finished or not is_instance_valid(talk) or not talk.active or not is_instance_valid(kael) or not is_instance_valid(face) or not is_instance_valid(rig): return false
	if not is_instance_valid(talk.actor) or not talk.actor.is_visible_in_tree() or talk.actor.get_meta("cast_dialogue_owner",0) != talk.get_instance_id(): return false
	if not is_instance_valid(talk.driver) or talk.driver.dead or not talk.driver.story_dialogue_active or not talk.speaking or talk.page_speaker != "elna": return false
	if talk.face != face or face.terminal_dead or not face.conversation_active: return false
	if owns_point: return face.attention_mode == "point" and face.focus_point.is_equal_approx(last_point)
	return face.attention_mode == "actor" and face.focus_target == kael

func _hand_back() -> void:
	# A new page or a routine can already own the face. Restore just our
	# eyeline and leave its current blink, expression and voice amplitude alone.
	if owns_point and is_instance_valid(face) and is_instance_valid(kael) and is_instance_valid(talk) and talk.active \
			and is_instance_valid(talk.actor) and talk.actor.get_meta("cast_dialogue_owner",0) == talk.get_instance_id() \
			and not face.terminal_dead and face.conversation_active and face.attention_mode == "point" and face.focus_point.is_equal_approx(last_point):
		face.set_focus_target(kael)
	owns_point = false

func retire() -> void:
	_hand_back()
	finished = true
	set_process(false)
	queue_free()
