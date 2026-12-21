extends SkeletonModifier3D

const IK = preload("res://scripts/views/character_arm_ik.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TOPIC := preload("res://scripts/models/novel_dialogue_page.gd").NESSA_CUP_TOPIC
const LABEL := "Take the cup Nessa offers"
const ART := "res://assets/characters/nessas_cold_cup.res"
const LINE := "Drink. If you put your blood in my stew, I'll put my stew in your wound."

var game: Node
var nessa: Node3D
var talk: Node
var rig: Skeleton3D
var body: MeshInstance3D
var cup: MeshInstance3D
var arm: Dictionary
var turns: Array[Dictionary] = []
var mount: Transform3D
var size: Vector3
var left := -1
var eye := -1
var span := 0.0
var landing := Vector3.INF
var start: Transform3D
var offer: Transform3D
var elapsed := 0.0
var settled := false
var still := false

static func _recorded(state: Node, key: String) -> bool:
	var value: Variant = state.get_flag(key, false)
	return value is bool and value

static func person(regional: Node, id: String) -> Node3D:
	if id != "saga_nessa" or regional.zone != "greyfen": return null
	var state: Node = regional.host.story_state
	var step: Variant = state.get_flag("novel_step_mira_basin", 0)
	var began: bool = (step is int or step is float) and step >= 1
	if not began and not _recorded(state, "novel_done_mira_basin"): return null
	if _recorded(state, "novel_done_mira_fresh_linen") or regional.host.quests.is_completed("main_bell_beneath_greyfen"): return null
	if regional.host.quests.is_active("main_teeth_in_rain") or regional.host.quests.is_completed("main_teeth_in_rain"): return null
	var point: Node3D = regional.points.get(id)
	if not is_instance_valid(point) or not point.is_visible_in_tree(): return null
	var actor := point
	var alias := int(regional.read_tag(point, "saga_actor_instance", 0))
	if alias > 0: actor = instance_from_id(alias) as Node3D if is_instance_id_valid(alias) else null
	if not is_instance_valid(actor) or not actor.is_visible_in_tree() or not regional.host.zone_root.is_ancestor_of(actor): return null
	var registered := preload("res://scripts/story_cast_profile.gd").registered_actor(regional.host.zone_root, id)
	if is_instance_valid(registered) and registered != actor and registered != point: return null
	var animation := actor.find_child("CharacterAnimationDriver", true, false)
	if animation == null or animation.dead or actor.find_child("C11_MotionFittedAssembly",true,false) == null: return null
	return actor

static func open(regional: Node, area: Node3D) -> void:
	var actor := person(regional, str(area.get("interaction_id")))
	if actor == null:
		regional.host._resume_game()
		return
	var host: Node = preload("res://scripts/core/zone_owner.gd").resolve(regional.host)
	var binding := {"actor":weakref(actor), "game":weakref(host)}
	var page := {"speaker":"Nessa", "speaker_id":"saga_nessa", "speaker_actor_id":actor.get_instance_id(),
		"text":LINE,"text_id":"nessa.cold_cup.offer","beat":"offer"}
	var drink := {"speaker":"Narrator","speaker_id":"narrator","text":"The watered beer is cold and sour enough to make your eyes ache.",
		"text_id":"nessa.cold_cup.beer","beat":"beer"}
	page[TOPIC] = binding
	drink[TOPIC] = binding
	regional._open(area, "Nessa’s cup", "", [], "saga_nessa", "", [page, drink])

static func for_page(person_: Node3D, page: Dictionary, settings: Node, prior):
	page.erase("dialogue_insert")
	var binding: Dictionary = page[TOPIC]
	var host := binding.game.get_ref() as Node
	if host == null or host.current_zone_id != "greyfen" or binding.actor.get_ref() != person_:
		if is_instance_valid(prior): prior.retire()
		return null
	if is_instance_valid(prior) and (prior.nessa != person_ or not prior._owned()):
		prior.retire()
		prior = null
	var lease = prior
	if lease == null:
		if page.beat != "offer": return null
		lease = new()
		if not lease._begin(host,person_,settings):
			lease.free()
			return null
	page["dialogue_insert"] = Callable(lease, "compose")
	return lease

func _begin(host: Node, actor: Node3D, settings: Node) -> bool:
	game = host
	nessa = actor
	talk = actor.get_node_or_null("StoryPerformance")
	body = actor.find_child("C11_MotionFittedAssembly",true,false) as MeshInstance3D
	if talk == null or not talk.active or talk.actor != actor or talk.listener != host.player or not ResourceLoader.exists(ART,"ArrayMesh"): return false
	if body == null or body.mesh == null or body.skin == null or not body.is_visible_in_tree() or body.layers == 0: return false
	rig = body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not is_instance_valid(talk.driver) or talk.driver.get_skeleton() != rig or not _owned(): return false
	arm = IK.bind_gripping_hand(rig,"r",1.)
	left = rig.find_bone("upperarm_l")
	eye = rig.find_bone("Face_Eye_R")
	if arm.is_empty() or left < 0 or eye < 0 or _busy(): return false
	var art := load(ART) as ArrayMesh
	if art == null or not _fit(art): return false
	cup = MeshInstance3D.new()
	cup.name = "NessasEarthenwareCup"
	cup.mesh = art
	cup.layers = body.layers
	cup.cast_shadow = body.cast_shadow
	name = "NessaOffersColdWateredBeer"
	process_mode = Node.PROCESS_MODE_ALWAYS
	rig.add_child(self)
	add_child(cup)
	var shoulder := IK.world(rig, arm.upper)
	var elbow := IK.world(rig,arm.lower)
	var wrist := rig.global_transform * rig.get_bone_global_pose(arm.hand)
	span = shoulder.distance_to(elbow) + elbow.distance_to(wrist.origin)
	size = (wrist * mount).basis.get_scale().abs()
	var side := (shoulder-IK.world(rig,left)).slide(Vector3.UP).normalized()
	var front: Vector3 = talk.driver.get_visible_forward().slide(side).slide(Vector3.UP).normalized()
	var x := (-front*.94+side*.34).normalized()
	var basis := Basis(x,Vector3.UP,x.cross(Vector3.UP)).scaled_local(size)
	start = Transform3D(basis, shoulder + (front*.29 + side*.08 - Vector3.UP*.57)*span)
	offer = Transform3D(basis, shoulder + (front*.67 - side*.12 - Vector3.UP*.61)*span)
	landing = _tabletop(shoulder,front)
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	if still: elapsed = 1.25
	cup.global_transform = _path()
	return true

func _fit(art: ArrayMesh) -> bool:
	var skin := body.skin
	var binds := {}
	for i in skin.get_bind_count():
		var id := skin.get_bind_name(i)
		if id == &"" and skin.get_bind_bone(i) >= 0: id = rig.get_bone_name(skin.get_bind_bone(i))
		binds[String(id)] = i
	if not binds.has("hand_r") or not art.has_meta("grip"): return false
	mount = skin.get_bind_pose(binds.hand_r) * Transform3D(Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN),art.get_meta("bind_base"))
	var grip: Dictionary = art.get_meta("grip")
	for row: Dictionary in grip.values():
		for i in row.joints.size():
			var id: String = row.joints[i]
			var bone := rig.find_bone(id)
			if bone < 0 or not binds.has(id): return false
			var inverse := skin.get_bind_pose(binds[id]).basis.orthonormalized()
			var local := rig.get_bone_rest(bone).basis.orthonormalized()*inverse
			var angle := (local*Basis(row.turn[i])*inverse.inverse()).orthonormalized().get_rotation_quaternion()
			turns.append({"bone":bone,"angle":angle})
	return true

func _tabletop(shoulder: Vector3, front: Vector3) -> Vector3:
	# These spots are 17 cm inside the front edge and away from the dough.
	# Only the ordinary supported table with its actual deck qualifies.
	var best := Vector3.INF
	var distance := INF
	for path: String in ["LivingWork_nessa", "LivingWork_nessa_after"]:
		var station := game.zone_root.get_node_or_null(path) as Node3D
		if station == null: continue
		var table := station.get_node_or_null("SupportedWorkTable") as MeshInstance3D
		if table == null or table.mesh == null or not table.is_visible_in_tree() or table.layers == 0: continue
		for side: float in [-.33,.33]:
			var place := station.to_global(Vector3(side,1.0,-.53))
			var wrist := (Transform3D(offer.basis,place)*mount.affine_inverse()).origin
			var d := shoulder.distance_to(wrist)
			if d < span*.93 and d < distance and (place-shoulder).dot(front) > .035:
				distance = d
				best = place
	return best

func _path() -> Transform3D:
	var progress := smoothstep(.05,1.17,elapsed)
	var end := offer.origin if not landing.is_finite() else landing
	var point := start.origin.lerp(end,progress)
	point.y += sin(progress*PI)*.051
	return Transform3D(offer.basis,point)

func _owned() -> bool:
	return not is_queued_for_deletion() and is_instance_valid(game) and game.current_zone_id == "greyfen" \
		and is_instance_valid(nessa) and is_instance_valid(talk) and talk.active and talk.actor == nessa and talk.listener == game.player \
		and nessa.get_meta("cast_dialogue_owner",0) == talk.get_instance_id() and not nessa.has_meta("cast_work_owner") \
		and not nessa.has_meta("cast_cinematic_owner") and is_instance_valid(talk.driver) and talk.driver.story_dialogue_active \
		and not talk.driver.dead and not talk.driver.distance_suspended and is_instance_valid(body) and body.layers != 0 and body.is_visible_in_tree()

func _busy() -> bool:
	for child in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or (socket.bone_idx != int(arm.hand) and socket.bone_name != &"hand_r"): continue
		for held: GeometryInstance3D in socket.find_children("*","GeometryInstance3D",true,false):
			if held.is_visible_in_tree() and held.layers != 0: return true
	return false

func _process(delta: float) -> void:
	if not _owned() or _busy():
		retire()
		return
	var audio: Node = talk.audio_source
	var voice: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if not still and not voice.get("paused",false) and not voice.get("pending",false): elapsed = minf(2.20,elapsed+minf(.1,delta))

func _process_modification() -> void:
	if not _owned() or not is_instance_valid(cup): return
	var release := smoothstep(1.23,1.86,elapsed) if settled else 0.0
	if release >= 1.0: return
	var goal := _path()*mount.affine_inverse()
	var side := (IK.world(rig,arm.upper)-IK.world(rig,left)).slide(Vector3.UP).normalized()
	var resting := IK.world(rig,arm.hand)
	var touch := IK.solve(rig,arm,goal.origin.lerp(resting,release),side,goal.basis.orthonormalized(),Vector3.DOWN*.80+side*.54,1.-release)
	if not touch.is_finite(): return
	for joint: Dictionary in turns:
		var base := rig.get_bone_pose_rotation(joint.bone)
		rig.set_bone_pose_rotation(joint.bone,base.slerp(joint.angle,1.-release))
	if settled: return
	cup.global_transform = rig.global_transform*rig.get_bone_global_pose(arm.hand)*mount
	if landing.is_finite() and elapsed >= 1.17 and cup.global_position.distance_squared_to(landing) < .000081:
		cup.global_transform = Transform3D(offer.basis,landing)
		settled = true

func compose(camera: Node, subject: Node3D) -> Dictionary:
	if subject != nessa or not _owned() or not is_instance_valid(cup): return {}
	var face := IK.world(rig,eye)
	var end := Transform3D(offer.basis,landing) if landing.is_finite() else offer
	var rim := end*Vector3(cup.mesh.get_meta("rim"))
	var focus := face.lerp(rim,.57)
	var forward: Vector3 = talk.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var side := (IK.world(rig,arm.upper)-IK.world(rig,left)).slide(Vector3.UP).normalized()
	var avoid := {}
	avoid[game.player] = .25
	return Frame.compose(game,camera,focus,(forward+side*.27).normalized(),
		Vector2(.30,maxf(.26,absf(face.y-rim.y)*.62)),1.08,"nessa_cup_%d"%nessa.get_instance_id(),avoid)

func retire() -> void:
	if is_queued_for_deletion(): return
	active = false
	set_process(false)
	if is_instance_valid(cup): cup.hide()
	queue_free()
