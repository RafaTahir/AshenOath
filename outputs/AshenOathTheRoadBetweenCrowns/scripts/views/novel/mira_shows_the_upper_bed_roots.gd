extends "res://scripts/views/mira_hand_fit.gd"

const Cast = preload("res://scripts/story_cast_profile.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const PAGE := "visit:two_root_beds:1:line:"
const ROOTS := "res://assets/narrative_props/greyfen/miras_two_upper_bed_roots.tscn"

var host: Node
var mira: Node3D
var talk: Node
var skin: MeshInstance3D
var sample_roots: MeshInstance3D
var fingertip_earth: MeshInstance3D
var arm: Dictionary
var wrist_point: Vector3
var palm_frame: Basis
var bindings: Array[Dictionary] = []
var hand_name: StringName
var reduced := false
var started := 0.0
var retired := false


static func show_page(game: Node, actor: Node3D, page: Dictionary) -> void:
	if page.get("speaker_id") != "mira" or not str(page.get("text_id","")).begins_with(PAGE): return
	if game.current_zone_id != "greyfen" or not is_instance_valid(actor) or Cast.registered_actor(game.zone_root,"mira") != actor: return
	var speech := actor.get_node_or_null("StoryPerformance")
	if speech == null or not speech.active or speech.listener != game.player or actor.get_meta("cast_dialogue_owner",0) != speech.get_instance_id(): return
	var body := actor.find_child("C03_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or not body.is_visible_in_tree() or body.layers == 0: return
	var animation: Node = speech.driver
	if not is_instance_valid(animation) or animation.dead or animation.distance_suspended or not animation.story_dialogue_active: return
	var art := load(ROOTS) as PackedScene if ResourceLoader.exists(ROOTS,"PackedScene") else null
	if art == null: return
	var prop := art.instantiate() as MeshInstance3D
	if prop == null or prop.mesh == null:
		if is_instance_valid(prop): prop.free()
		return
	var hands = new()
	hands.name = "MiraShowsTheUpperBedRoots"
	hands.host = game
	hands.mira = actor
	hands.skin = body
	hands.talk = speech
	hands.sample_roots = prop
	if not hands.fit(animation) or body.get_node_or_null(body.skeleton) != hands.rig or not hands._choose_palm():
		prop.free()
		hands.free()
		return
	hands.reduced = is_instance_valid(game.settings) and bool(game.settings.settings.get("reduced_motion",false))
	hands.started = float(speech.elapsed)
	hands.process_mode = Node.PROCESS_MODE_ALWAYS
	prop.hide()
	hands.add_child(prop)
	hands.rig.add_child(hands)
	hands._fit_earth()
	var performance: Dictionary = page.get("performance",{}).duplicate()
	performance["gesture"] = ""
	performance.erase("body_gesture")
	page["performance"] = performance
	page["dialogue_insert"] = Callable(hands,"compose")
	game.hud.dialogue_closed.connect(hands.retire,CONNECT_ONE_SHOT)
	game.hud.dialogue_speech_interrupted.connect(hands.retire,CONNECT_ONE_SHOT)
	actor.tree_exiting.connect(hands.retire,CONNECT_ONE_SHOT)
	actor.visibility_changed.connect(hands._visibility_changed)
	body.visibility_changed.connect(hands._visibility_changed)


func _choose_palm() -> bool:
	for i in arms.size():
		var side := "l" if i == 0 else "r"
		hand_name = StringName("hand_" + side)
		if _occupied(): continue
		var art := sample_roots.mesh
		if not art.has_meta(side+"_weights"): continue
		arm = arms[i]
		wrist_point = art.get_meta(side+"_palm")
		var up: Vector3 = art.get_meta(side+"_out")
		var distal: Vector3 = art.get_meta(side+"_fingers")
		distal = distal.slide(up).normalized()
		palm_frame = Basis(up.cross(distal),up,distal)
		for mark: Dictionary in art.get_meta(side+"_weights"):
			var bone := rig.find_bone(mark.bone)
			if bone < 0: return false
			var binding := mark.duplicate()
			binding.bone = bone
			bindings.append(binding)
		return not bindings.is_empty()
	return false


# The root basket brings both variants with it. Bind only the hand that
# actually took the roots, using this C03 instance's original skin matrices.
func _fit_earth() -> void:
	var bank := sample_roots.get_meta(&"fingertip_earth", null) as Resource
	if bank == null or not bank.has_meta(hand_name): return
	var mesh := bank.get_meta(hand_name) as ArrayMesh
	if mesh == null: return
	var palette: PackedStringArray = mesh.get_meta(&"finger_binds")
	var original := skin.skin
	var fitted := Skin.new()
	var slots := {}
	for i in original.get_bind_count():
		var label := original.get_bind_name(i)
		if label == &"":
			var bone := original.get_bind_bone(i)
			if bone < 0 or bone >= rig.get_bone_count(): continue
			label = rig.get_bone_name(bone)
		slots[label] = i
	for label: String in palette:
		var key := StringName(label)
		if not slots.has(key) or rig.find_bone(key) < 0: return
		fitted.add_named_bind(key, original.get_bind_pose(slots[key]))
	fingertip_earth = MeshInstance3D.new()
	fingertip_earth.name = "EarthFromTheUpperBed"
	fingertip_earth.hide()
	fingertip_earth.mesh = mesh
	fingertip_earth.skin = fitted
	fingertip_earth.layers = skin.layers
	fingertip_earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fingertip_earth.visibility_range_begin = skin.visibility_range_begin
	fingertip_earth.visibility_range_end = skin.visibility_range_end
	fingertip_earth.visibility_range_begin_margin = skin.visibility_range_begin_margin
	fingertip_earth.visibility_range_end_margin = skin.visibility_range_end_margin
	fingertip_earth.visibility_range_fade_mode = skin.visibility_range_fade_mode
	fingertip_earth.custom_aabb = skin.custom_aabb if skin.custom_aabb.has_volume() else skin.get_aabb()
	skin.add_child(fingertip_earth)
	fingertip_earth.skeleton = fingertip_earth.get_path_to(rig)


func _occupied() -> bool:
	for child: Node in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or socket.bone_name != hand_name: continue
		for item: GeometryInstance3D in socket.find_children("*","GeometryInstance3D",true,false):
			if item.layers != 0 and item.is_visible_in_tree(): return true
	return false


func _owns() -> bool:
	return not retired and is_instance_valid(host) and host.current_zone_id == "greyfen" and is_instance_valid(mira) and is_instance_valid(host.zone_root) and host.zone_root.is_ancestor_of(mira) \
		and is_instance_valid(talk) and talk.active and talk.listener == host.player and mira.is_visible_in_tree() \
		and mira.get_meta("cast_dialogue_owner",0) == talk.get_instance_id() and is_instance_valid(skin) and skin.layers != 0 and skin.is_visible_in_tree() \
		and is_instance_valid(driver) and driver.story_dialogue_active and not driver.dead and not driver.distance_suspended


func _target(lift: float) -> Vector3:
	var shoulder := IK.world(rig,arm.upper)
	return shoulder + reach*(forward*lerpf(.46,.57,lift) - Vector3.UP*lerpf(.48,.29,lift) - across*arm.side*.16)


func compose(camera: Node, person: Node3D) -> Dictionary:
	if person != mira or not _owns(): return {}
	var avoid := {}
	avoid[host.player] = .19
	# Look onto the palm from her fingertips. The hand comes to rest here
	# while she speaks; the same camera also fits its lower, initial hold.
	var along := (forward - across*float(arm.side)*.42).normalized()
	return Frame.compose(host,camera,_target(.75) + along*.016,(forward + Vector3.UP*1.26 + across*float(arm.side)*.27).normalized(),
		Vector2(.132,.107),.40,"miras_upper_bed_roots_%d" % mira.get_instance_id(),avoid)


func _process_modification() -> void:
	if not _owns() or _occupied():
		retire()
		return
	var lift := 1.0 if reduced else smoothstep(.10,.97,float(talk.elapsed)-started)
	var up := (Vector3.UP + forward*lerpf(.12,.35,lift)).normalized()
	var distal := (forward - across*float(arm.side)*.42).slide(up).normalized()
	var wrist := Basis(up.cross(distal),up,distal)*palm_frame.inverse()
	var scale_at_hand := (rig.global_basis*rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	var goal := _target(lift)-wrist*(wrist_point*scale_at_hand)
	var pole: Vector3 = across*float(arm.side)*.58-Vector3.UP*.81
	if not IK.solve(rig,arm,goal,across,wrist,pole,1.0).is_finite():
		retire()
		return
	for finger: Dictionary in arm.fingers:
		# The two short roots lie across the open hand. The outside fingers
		# cup them gently; Mira does not pinch a stem or pass a dose to Kael.
		var bend := .21 if finger.digit in ["ring","pinky"] else .105
		rig.set_bone_pose_rotation(finger.bone,finger.rest*Quaternion(finger.axis,bend))
	var touch := Vector3.ZERO
	var out := Vector3.ZERO
	var along := Vector3.ZERO
	for binding: Dictionary in bindings:
		var pose := rig.global_transform*rig.get_bone_global_pose(binding.bone)
		var weight := float(binding.weight)
		touch += (pose*Vector3(binding.pos))*weight
		out += (pose.basis.inverse().transposed()*Vector3(binding.out)).normalized()*weight
		along += (pose.basis*Vector3(binding.distal)).normalized()*weight
	out = out.normalized()
	along = along.slide(out).normalized()
	if out.is_zero_approx() or along.is_zero_approx():
		retire()
		return
	sample_roots.global_transform = Transform3D(Basis(out.cross(along),out,along),touch)
	sample_roots.show()
	if is_instance_valid(fingertip_earth):
		fingertip_earth.layers = skin.layers
		fingertip_earth.show()


func _visibility_changed() -> void:
	if not _owns(): retire()

func retire() -> void:
	if retired: return
	retired = true
	active = false
	if is_instance_valid(sample_roots): sample_roots.hide()
	_clear_earth()
	queue_free()

func _clear_earth() -> void:
	if is_instance_valid(fingertip_earth):
		fingertip_earth.hide()
		fingertip_earth.queue_free()
	fingertip_earth = null

func _exit_tree() -> void:
	_clear_earth()
