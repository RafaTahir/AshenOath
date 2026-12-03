extends "res://scripts/views/mira_hand_fit.gd"

const Cast = preload("res://scripts/story_cast_profile.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := &"toma_recognizes_bracken"
const QUESTION := "toma.fold.pells_hearthscale"
const REPLY := "toma.fold.bracken_is_working"
const WATCH := ^"HearthscaleInSight"

var host: Node
var toma: Node3D
var talk: Node
var companion: Node3D
var hound_rig: Skeleton3D
var head_bone := -1
var eye_bone := -1
var hand: Dictionary = {}
var started := 0.0
var answering := false
var first_amount := 0.0
var amount := 0.0
var reduced := false
var watching := false
var last_point := Vector3.ZERO

static func install(game: Node, father: Node3D) -> void:
	if not is_instance_valid(father) or father.has_node(WATCH): return
	var sight := Sight.new()
	sight.name = "HearthscaleInSight"
	sight.host = game
	sight.father = father
	father.add_child(sight)

static func bind_greeting(game: Node, father: Node3D, scene: Dictionary) -> void:
	if game.current_zone_id != "greyfen" or scene.get("scene_id") != "farmer_toma" or not is_instance_valid(father): return
	if Cast.registered_actor(game.zone_root,"farmer_toma") != father or not game.quests.is_active("main_names_they_burned"): return
	var sight := father.get_node_or_null(WATCH) as Sight
	if sight == null or not sight.recent(): return
	for row: Dictionary in game.hud.text_history.entries:
		if row.get("source_id") == REPLY: return
	var pages: Array = scene.get("pages",[])
	if pages.is_empty(): return
	var binding := {"host":weakref(game),"actor":weakref(father),"companion":weakref(sight.creature)}
	var direction := {"emotion":"warmth","listener_emotion":"warmth","framing":"authored_two_shot","gesture":"","listener_gesture":""}
	var question := {"speaker":"Toma","speaker_id":"farmer_toma","speaker_actor_id":father.get_instance_id(),
		"scene_id":"farmer_toma","text":"Pell’s asking for her hearthscale back.","text_id":QUESTION,"line_id":QUESTION,"performance":direction}
	var reply := {"speaker":"Kael","speaker_id":"player","scene_id":"farmer_toma","text":"Tell her he’s working.",
		"text_id":REPLY,"line_id":REPLY,"performance":direction}
	question[TAG] = binding
	reply[TAG] = binding
	pages.push_front(reply)
	pages.push_front(question)

class Sight extends Node:
	var host: Node
	var father: Node3D
	var creature: Variant
	var head: Skeleton3D
	var hound_skin: MeshInstance3D
	var head_idx := -1
	var eye: Skeleton3D
	var eye_idx := -1
	var remaining := 0.0
	var witnessed := -1000
	var position_when_seen := Vector3.ZERO

	func recent() -> bool:
		return Engine.get_physics_frames() - witnessed <= 15 and is_instance_valid(creature) and creature.is_visible_in_tree() \
			and is_instance_valid(hound_skin) and hound_skin.is_visible_in_tree() and hound_skin.layers != 0 \
			and creature.get_parent() == host.zone_root and creature.global_position.distance_squared_to(position_when_seen) < .09 \
			and creature.adopted and not creature.placement_pending and not creature.sheltering and creature.care_kind == "" \
			and creature.scent_remaining <= 0 and not creature.trial_direction.is_finite() and creature.command == "follow"

	func _physics_process(delta: float) -> void:
		remaining -= delta
		if remaining > 0.: return
		remaining = .14
		witnessed = -1000
		if not is_instance_valid(host) or not is_instance_valid(host.player) or host.current_zone_id != "greyfen": return
		if not father.is_visible_in_tree() or father.global_position.distance_squared_to(host.player.global_position) > 15.2: return
		if not host.quests.is_active("main_names_they_burned") or host.story_state.get_flag("bracken_home","") != "adopted": return
		var bracken: Variant = host.zone_root.get_node_or_null("Bracken")
		if not bracken is CharacterBody3D or not bracken.is_visible_in_tree() or bracken.placement_pending or bracken.sheltering or bracken.command != "follow": return
		if bracken.care_kind != "" or bracken.trial_direction.is_finite() or bracken.scent_remaining > 0.: return
		if father.global_position.distance_squared_to(bracken.global_position) > 17.6 or absf(father.global_position.y-bracken.global_position.y) > .7: return
		if not is_instance_valid(eye):
			var skin := father.find_child("C06_MotionFittedAssembly",true,false) as MeshInstance3D
			eye = skin.get_node_or_null(skin.skeleton) as Skeleton3D if skin != null else null
			eye_idx = eye.find_bone("Face_Eye_R") if eye != null else -1
		if bracken != creature or not is_instance_valid(head):
			creature = bracken
			hound_skin = bracken.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
			head = hound_skin.get_node_or_null(hound_skin.skeleton) as Skeleton3D if hound_skin != null else null
			head_idx = head.find_bone("Head") if head != null else -1
		if not is_instance_valid(hound_skin) or not hound_skin.is_visible_in_tree() or hound_skin.layers == 0: return
		if eye_idx < 0 or head_idx < 0 or not head.is_visible_in_tree() or not eye.is_visible_in_tree(): return
		var origin := eye.to_global(eye.get_bone_global_pose(eye_idx).origin)
		var mark := head.to_global(head.get_bone_global_pose(head_idx).origin)
		var forward := origin.direction_to(host.player.global_position+Vector3.UP*1.45).slide(Vector3.UP).normalized()
		if forward.dot(origin.direction_to(mark).slide(Vector3.UP).normalized()) < -.09: return
		# Use the previous physics sample when Use arrives on the input thread.
		# An animal behind the wall or across the water cannot prompt this line.
		if is_instance_valid(host.spatial_service) and host.spatial_service.bank_for(father.global_position) != host.spatial_service.bank_for(bracken.global_position): return
		if not bracken._scent_line_clear(origin,mark): return
		witnessed = Engine.get_physics_frames()
		position_when_seen = creature.global_position

static func for_page(father: Node3D, page: Dictionary, settings: Node, previous):
	page.erase("dialogue_insert")
	var binding: Dictionary = page[TAG]
	var game := binding.host.get_ref() as Node
	var dog := binding.companion.get_ref() as Node3D
	if not is_instance_valid(game) or not is_instance_valid(dog) or binding.actor.get_ref() != father:
		if is_instance_valid(previous): previous.retire()
		return null
	if is_instance_valid(previous) and (previous.toma != father or not previous.owned()):
		previous.retire()
		previous = null
	var pose = previous
	if pose == null:
		if page.get("line_id") != QUESTION: return null
		pose = new()
		if not pose._begin(game,father,dog,settings):
			pose.free()
			return null
	if page.get("line_id") == REPLY and not pose.answering:
		pose._give_gaze_back()
		pose.answering = true
		pose.first_amount = pose.amount
		pose.started = float(pose.talk.elapsed)
	page.dialogue_insert = Callable(pose,"compose")
	return pose

func _begin(game: Node, father: Node3D, bracken: Node3D, settings: Node) -> bool:
	host = game
	toma = father
	companion = bracken
	talk = father.get_node_or_null("StoryPerformance")
	var sight := father.get_node_or_null(WATCH) as Sight
	if sight == null or sight.creature != bracken or not is_instance_valid(sight.head): return false
	if not is_instance_valid(talk) or not talk.active or talk.actor != father or talk.listener != game.player: return false
	if not is_instance_valid(talk.driver) or talk.driver.dead or not talk.driver.story_dialogue_active or not fit(talk.driver) or rig != sight.eye: return false
	hound_rig = sight.head
	head_bone = sight.head_idx
	eye_bone = sight.eye_idx
	for candidate: Dictionary in [arms[1],arms[0]]:
		if _free(candidate):
			hand = candidate
			break
	if hand.is_empty(): return false
	reduced = settings != null and bool(settings.settings.get("reduced_motion",false))
	started = float(talk.elapsed)
	name = "TomaGreetsPellsHearthscale"
	process_mode = Node.PROCESS_MODE_ALWAYS
	rig.add_child(self)
	return true

func _free(candidate: Dictionary) -> bool:
	for child in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or (socket.bone_idx != int(candidate.hand) and socket.bone_name != rig.get_bone_name(candidate.hand)): continue
		for prop: GeometryInstance3D in socket.find_children("*","GeometryInstance3D",true,false):
			if prop.layers != 0 and prop.is_visible_in_tree(): return false
	return true

func owned() -> bool:
	return not is_queued_for_deletion() and is_instance_valid(toma) and is_instance_valid(host) and host.current_zone_id == "greyfen" \
		and is_instance_valid(talk) and talk.active and talk.actor == toma and talk.listener == host.player and talk.driver == driver \
		and toma.get_meta("cast_dialogue_owner",0) == talk.get_instance_id() and not toma.has_meta("cast_work_owner") \
		and driver.story_dialogue_active and not driver.dead and not driver.distance_suspended and rig.is_visible_in_tree() \
		and is_instance_valid(hound_rig) and hound_rig.is_visible_in_tree() and is_instance_valid(companion) and companion.get_parent() == host.zone_root

func _process_modification() -> void:
	if not owned() or not _free(hand):
		retire()
		return
	var t := maxf(0.,float(talk.elapsed)-started)
	if answering:
		amount = 0.0 if reduced else first_amount*(1.-smoothstep(.0,.46,t))
	else:
		amount = 1.0 if reduced else smoothstep(.09,.72,t)*(1.-.19*smoothstep(1.35,2.04,t))
	if not answering and talk.speaking and is_instance_valid(talk.face) and talk.face.focus_target == host.player and (reduced or t > .08):
		last_point = IK.world(hound_rig,head_bone)
		watching = talk.face.set_focus_point(last_point)
	if amount < .001: return
	var sign_side := float(hand.side)
	var lateral := across*sign_side
	var shoulder := IK.world(rig,hand.upper)
	var normal := (forward*.91+lateral*.19).normalized()
	var fingers := (Vector3.UP + lateral*.21 + forward*.08).normalized()
	var palm := normal.slide(fingers).normalized()*sign_side
	var wrist := Basis(fingers.cross(palm),fingers,palm)*(hand.frame as Basis)
	var lifted := shoulder + (lateral*.31+forward*.56+Vector3.UP*.07)*reach
	var natural := IK.world(rig,hand.hand)
	IK.solve(rig,hand,natural.lerp(lifted,amount),across,wrist,lateral*.72-Vector3.UP*.68,amount)
	for joint: Dictionary in hand.fingers:
		var spread := .19 if joint.digit in ["pinky","ring"] else .11
		var open := (joint.rest as Quaternion)*Quaternion(joint.axis,float(joint.angle)*spread)
		var current := rig.get_bone_pose_rotation(joint.bone)
		rig.set_bone_pose_rotation(joint.bone,current.slerp(open,amount))

func compose(camera: Node, subject: Node3D) -> Dictionary:
	if subject != toma or not owned(): return {}
	var face := IK.world(rig,eye_bone)
	var creature := IK.world(hound_rig,head_bone)
	var focus := face
	var half := Vector2(.36,.29)
	var distance := 1.25
	if face.distance_to(creature) < 1.78:
		focus = face.lerp(creature,.47)
		half = Vector2(maxf(.35,face.slide(Vector3.UP).distance_to(creature.slide(Vector3.UP))*.51+.17),
			maxf(.33,absf(face.y-creature.y)*.53+.14))
		distance = 1.6
	else:
		focus += across*float(hand.side)*.13 - Vector3.UP*.125
	var avoid := {}
	avoid[host.player] = .25
	return Frame.compose(host,camera,focus,(forward+across*float(hand.side)*.32).normalized(),half,distance,
		"toma_and_the_hearthscale_%d"%toma.get_instance_id(),avoid)

func _give_gaze_back() -> void:
	if watching and is_instance_valid(talk) and is_instance_valid(talk.face) and talk.face.attention_mode == "point" \
			and talk.face.focus_point.is_equal_approx(last_point) and is_instance_valid(host) and is_instance_valid(host.player) and talk.active \
			and is_instance_valid(toma) and toma.get_meta("cast_dialogue_owner",0) == talk.get_instance_id() and talk.face.conversation_active:
		talk.face.set_focus_target(host.player)
	watching = false

func retire() -> void:
	if is_queued_for_deletion(): return
	_give_gaze_back()
	active = false
	queue_free()

func _exit_tree() -> void:
	_give_gaze_back()
