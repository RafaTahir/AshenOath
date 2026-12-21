extends "res://scripts/views/mira_hand_fit.gd"

const Recognition = preload("res://scripts/views/novel/nera_recognizes_kael.gd")
const Contacts = preload("res://scripts/views/novel/nera_wet_hand_contacts.gd")
const Pinch = preload("res://scripts/views/novel/neras_closed_sleeve_fit.gd")
const LampHand = preload("res://scripts/views/novel/kael_holds_the_yard_lamp.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const ART := "res://assets/narrative_props/greyfen/neras_buckle_work.tscn"
const TOPIC := preload("res://scripts/models/novel_dialogue_page.gd").YARD_BUCKLE_TOPIC
const LABEL := "Hold the lamp for Nera"
const LINES := [
	["Nera","I need two sound hands. You’re down to half of one."],
	["Kael","I can hold the lamp."],
	["Narrator","She considered him, then nodded toward the hook. He took the lamp and held it where she could see. For a while there was only the needle moving through leather."],
	["Nera","I didn’t come here for you."],
	["Kael","I know."],
	["Nera","I’m going north when the load is ready. People are waiting for it. Some of them have already been moved twice. If you’re going to keep this road useful, we can use the same stretch. If you’re going to ask me to make you feel better, find another yard."],
	["Kael","The woods are worse off the cart track. But the old walking path is passable. I can look at it before you take a load."],
	["Nera","Look with me. I need to know what you call passable."],
]
var game: Node
var nera: Node3D
var speech: Node
var body: MeshInstance3D
var kit: Node3D
var strap: MeshInstance3D
var needle: MeshInstance3D
var lamp: MeshInstance3D
var bearer: LampHand
var palm: Array
var turns: Array[Dictionary] = []
var pinch_pads: Array[Dictionary] = []
var thread_segments: Array[MeshInstance3D] = []
var elapsed := 0.
var still := false
var last_stitch := false
static var cord: CylinderMesh

static func person(regional: Node, id: String) -> Node3D:
	if id != "saga_maren" or regional.zone != "greyfen": return null
	var host: Node = regional.host
	var counted: Variant = host.story_state.get_flag("novel_done_blanket_count",false)
	if not (counted is bool and counted) or not host.quests.is_active("main_teeth_in_rain"): return null
	var location: Dictionary = regional.Catalog.person_location(id,host.quests,host.story_state)
	if location.zone != "greyfen" or location.site != "arrivals" or host.quests.is_completed("side_escort_01"): return null
	if host._story_has_active_combat() or not LampHand.free_hand(host.player): return null
	var actor := Recognition.resident(regional,id)
	var yard: Vector3 = host.zone_root.to_global(regional.Catalog.SITES.greyfen.arrivals)
	if actor == null or actor.global_position.slide(Vector3.UP).distance_squared_to(yard.slide(Vector3.UP)) > 4.5*4.5: return null
	return actor

static func open(regional: Node, area: Node3D) -> void:
	var actor := person(regional,str(area.get("interaction_id")))
	if actor == null:
		regional.host._resume_game()
		return
	var host: Node = preload("res://scripts/core/zone_owner.gd").resolve(regional.host)
	var pages: Array = []
	for i in LINES.size():
		var name_: String = LINES[i][0]
		var page := {"speaker":name_, "text":LINES[i][1], "speaker_id":{"Nera":"saga_maren","Kael":"player","Narrator":"narrator"}[name_],
			"text_id":"nera.buckle.%d"%i}
		if name_ == "Nera": page.speaker_actor_id = actor.get_instance_id()
		if i >= 2: page[TOPIC] = {"actor":weakref(actor),"game":weakref(host),"page":i}
		pages.append(page)
	regional._open(area,"The buckle by lamplight","",[],"saga_maren","",pages)

static func for_page(person_: Node3D, page: Dictionary, settings: Node, previous):
	page.erase("dialogue_insert")
	var info: Dictionary = page[TOPIC]
	var host := info.game.get_ref() as Node
	if not is_instance_valid(host) or host.current_zone_id != "greyfen" or info.actor.get_ref() != person_:
		if is_instance_valid(previous): previous.retire()
		return null
	var lease = previous
	if is_instance_valid(lease) and (lease.nera != person_ or not lease._owned()):
		lease.retire()
		lease = null
	if lease == null:
		if int(info.page) != 2: return null
		lease = new()
		if not lease._begin(host,person_,settings):
			lease.retire()
			return null
	if int(info.page) == 7:
		lease.last_stitch = true
		lease.elapsed = 0.
	if int(info.page) in [2,7]: page.dialogue_insert = Callable(lease,"compose")
	return lease

func _begin(host: Node, actor: Node3D, settings: Node) -> bool:
	game = host
	nera = actor
	speech = actor.get_node_or_null("StoryPerformance")
	body = actor.find_child("C12_MotionFittedAssembly",true,false) as MeshInstance3D
	if not is_instance_valid(speech) or not speech.active or body == null or body.skin == null: return false
	if not is_instance_valid(speech.driver) or not fit(speech.driver) or body.get_node_or_null(body.skeleton) != rig: return false
	if not _owned() or not _bind_contacts() or not ResourceLoader.exists(ART,"PackedScene"): return false
	var packed := load(ART) as PackedScene
	if packed == null: return false
	kit = packed.instantiate() as Node3D
	if kit == null: return false
	name = "NeraMendsTheBuckle"
	process_mode = Node.PROCESS_MODE_ALWAYS
	rig.add_child(self)
	add_child(kit)
	strap = kit.get_node("Strap")
	needle = kit.get_node("Needle")
	lamp = kit.get_node("Lamp")
	for part: MeshInstance3D in [strap,needle,lamp]:
		part.layers = body.layers
		part.hide()
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	_make_thread()
	strap.global_transform = Transform3D(_surface(),_center())
	bearer = LampHand.begin(host.player,strap,lamp)
	return is_instance_valid(bearer)

func _owned() -> bool:
	if is_queued_for_deletion() or not is_instance_valid(nera) or not is_instance_valid(game) or game.current_zone_id != "greyfen": return false
	if not is_instance_valid(body) or not body.is_visible_in_tree() or body.layers == 0 or not is_instance_valid(speech) or not speech.active: return false
	if speech.actor != nera or speech.listener != game.player or nera.get_meta("cast_dialogue_owner",0) != speech.get_instance_id(): return false
	if nera.get_meta("cast_work_owner",0) or nera.get_meta("cast_social_owner",0) or nera.get_meta("cast_cinematic_owner",0): return false
	if not is_instance_valid(driver) or driver.dead or driver.distance_suspended or not LampHand.free_hand(game.player): return false
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or socket.bone_name not in [&"hand_l",&"hand_r"]: continue
		for obj: GeometryInstance3D in socket.find_children("*","GeometryInstance3D",true,false):
			if obj.layers != 0 and obj.is_visible_in_tree(): return false
	return true

func _bind_contacts() -> bool:
	for row: Array in Contacts.PALM:
		var bone := rig.find_bone(row[0])
		if bone < 0: return false
		palm.append([bone,row[1],row[2],row[3],row[4]])
	for key: StringName in Pinch.TURNS:
		var bone := rig.find_bone(key)
		if bone < 0: return false
		var spin: Vector3 = Pinch.TURNS[key]
		turns.append({"bone":bone,"rotation":rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion()*Quaternion(spin.normalized(),spin.length())})
	for key: StringName in [&"thumb_03_r",&"index_03_r"]:
		var bone := rig.find_bone(key)
		var slot := -1
		for i in body.skin.get_bind_count():
			var bound := body.skin.get_bind_name(i)
			if bound == key or bound == &"" and body.skin.get_bind_bone(i) == bone:
				slot = i
				break
		if bone < 0 or slot < 0: return false
		pinch_pads.append({"bone":bone,"local":body.skin.get_bind_pose(slot)*(Pinch.PADS[key] as Vector3)})
	return true

func _center() -> Vector3:
	var shoulders := IK.world(rig,arms[0].upper).lerp(IK.world(rig,arms[1].upper),.5)
	return shoulders + (forward*.57-Vector3.UP*.49-across*.055)*reach

func _surface() -> Basis:
	var out := (forward*.58+Vector3.UP*.82).normalized()
	var x := across.slide(out).normalized()
	return Basis(x,out.cross(x),out)

func _palm() -> Transform3D:
	var at := Vector3.ZERO
	var up := Vector3.ZERO
	var tip := Vector3.ZERO
	for row: Array in palm:
		var joint := rig.global_transform*rig.get_bone_global_pose(row[0])
		at += joint*(row[2] as Vector3)*float(row[1])
		up += (joint.basis.inverse().transposed()*(row[3] as Vector3)).normalized()*float(row[1])
		tip += joint.basis*(row[4] as Vector3)*float(row[1])
	up = up.normalized()
	tip = tip.slide(up).normalized()
	return Transform3D(Basis(up.cross(tip),up,tip),at)

func _pad(index: int) -> Vector3:
	var row: Dictionary = pinch_pads[index]
	return rig.to_global(rig.get_bone_global_pose(row.bone)*(row.local as Vector3))

func _move_contact(arm: Dictionary, mark: Transform3D, goal: Transform3D) -> void:
	var wrist := rig.global_transform*rig.get_bone_global_pose(arm.hand)
	var rest := wrist.affine_inverse()*mark
	var facing := goal.basis*rest.basis.orthonormalized().inverse()
	var offset := facing*(rest.origin*wrist.basis.get_scale().abs())
	IK.solve(rig,arm,goal.origin-offset,across,facing,across*float(arm.side)*.68-Vector3.UP*.77,1.)

func _process(delta: float) -> void:
	if not _owned():
		retire()
		return
	var audio: Node = speech.audio_source
	var voice: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if not still and not voice.get("paused",false) and not voice.get("pending",false): elapsed = minf(3.,elapsed+minf(.1,delta))

func _process_modification() -> void:
	if not is_instance_valid(kit) or not _owned(): return
	var face := _surface()
	var at := _center()
	for arm: Dictionary in arms:
		for digit: Dictionary in arm.fingers:
			var curl := .23 if arm.side < 0 else .39
			rig.set_bone_pose_rotation(digit.bone,digit.rest*Quaternion(digit.axis,curl*digit.angle))
	for row: Dictionary in turns: rig.set_bone_pose_rotation(row.bone,row.rotation)
	var along := face.x
	var up := face.z
	var seat := Vector3(-.035,-.004,-.0064)
	_move_contact(arms[0],_palm(),Transform3D(Basis(up.cross(along),up,along),at+face*seat))
	# The strap rests on the actual weighted C12 palm, including animation
	# movement and size. The last empty puncture stays clear of her fingers.
	var supported := _palm()
	at = supported.origin-face*seat
	strap.global_transform = Transform3D(face,at)
	strap.show()
	var slide := (face.z+face.x*.39+face.y*.14).normalized()
	var t := (2.20 if last_stitch else 1.17) if still else elapsed
	var travel := lerpf(.059,.012,smoothstep(.07,.87,t))
	travel = lerpf(travel,.071 if not last_stitch else .105,smoothstep(1.03,2.36,t))
	var direction := face.y.slide(slide).normalized()
	var target := at+slide*travel
	var thumb := _pad(0)
	var index := _pad(1)
	var pinchnormal := index.direction_to(thumb)
	var wrist := rig.global_transform*rig.get_bone_global_pose(arms[1].hand)
	var lengthwise := (wrist.basis*(rig.get_bone_global_rest(arms[1].hand).basis.inverse()*Pinch.UP)).slide(pinchnormal).normalized()
	if pinchnormal.is_zero_approx() or lengthwise.is_zero_approx(): return
	var live := Basis(lengthwise.cross(pinchnormal),lengthwise,pinchnormal)
	var goal := Basis(slide.cross(direction),slide,direction)
	_move_contact(arms[1],Transform3D(live,(thumb+index)*.5),Transform3D(goal,target))
	var contact := (_pad(0)+_pad(1))*.5
	var x := direction.cross(slide).normalized()
	needle.global_transform = Transform3D(Basis(x,slide.cross(x),slide),contact)
	needle.show()
	_draw_thread(at,needle.to_global(Vector3(0,.0002,.016)),face,travel)

func _make_thread() -> void:
	if cord == null:
		cord = CylinderMesh.new()
		cord.top_radius = .00062
		cord.bottom_radius = .00062
		cord.height = 1.
		cord.radial_segments = 6
		cord.rings = 0
		cord.cap_bottom = false
		cord.cap_top = false
		var wax := StandardMaterial3D.new()
		wax.albedo_color = Color("#d7bb87")
		wax.roughness = .79
		cord.material = wax
	for i in 8:
		var leg := MeshInstance3D.new()
		leg.mesh = cord
		leg.layers = body.layers
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kit.add_child(leg)
		leg.hide()
		thread_segments.append(leg)

func _draw_thread(hole: Vector3, eye: Vector3, face: Basis, travel: float) -> void:
	var start := hole-face.x*.006+face.z*.0008
	var last := start
	for i in thread_segments.size():
		var t := float(i+1)/thread_segments.size()
		var bow := sin(t*PI)*maxf(.004,.086-travel)
		var next := start.lerp(eye,t)+(face.y*-.66+face.z*.42-face.x*.37)*bow
		var along := last.direction_to(next)
		var right := face.x.slide(along).normalized()
		var leg := thread_segments[i]
		if not right.is_zero_approx() and not along.is_zero_approx():
			leg.global_transform = Transform3D(Basis(right,along*last.distance_to(next),right.cross(along)),last.lerp(next,.5))
			leg.show()
		else: leg.hide()
		last = next

func compose(camera: Node, actor: Node3D) -> Dictionary:
	if actor != nera or not _owned(): return {}
	var clearance := {}
	clearance[game.player] = .22
	return Frame.compose(game,camera,_center()+across*.015,(_surface().z+forward*.23+across*.20).normalized(),
		Vector2(.155,.10),.46,"neras_yard_buckle_%d"%actor.get_instance_id(),clearance,across)

func retire() -> void:
	if is_queued_for_deletion(): return
	active = false
	set_process(false)
	if is_instance_valid(bearer): bearer.retire()
	if is_instance_valid(kit): kit.hide()
	queue_free()
