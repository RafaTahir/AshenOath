extends "res://scripts/views/novel/rook_carters_sign.gd"

## Rook is standing on the lane. One passing gesture under his own chin shows
## what Oren added to the picture; the wagon and the living mare stay elsewhere.
const TOPIC := "rook_orens_wagon_sign"
const PICTURE := "res://assets/narrative_props/greyfen/orens_bearded_mare.webp"
# Original C02_PrivateAnatomyAtlas chin and C02_Regular_Male index pad in
# mesh bind space. Retain the slight movement of the chin with his speech.
const CHIN := Vector3(.00001735,1.58683968,.08168316)
const CHIN_WEIGHTS := {&"Head":.5956942, &"neck_01":.2535831, &"Face_Jaw":.1507227}
const PAD := Vector3(-.88446963,1.43604791,-.03339656)
var chin_binds: Array[Dictionary] = []
var finger := -1
var distal_pad := Vector3.ZERO
var right: Dictionary
var phalanges: Array[Dictionary] = []

static func show_page(game: Node, person: Node3D, page: Dictionary) -> void:
	if page.get("topic_id") != TOPIC or page.get("speaker_id") != "rook": return
	if not is_instance_valid(person) or not person.is_visible_in_tree() or game.current_zone_id != "greyfen": return
	if Cast.registered_actor(game.zone_root, "rook") != person: return
	if page.get("beat") == "three_villages":
		SignMemory.show_picture(game,person)
		return
	if page.get("beat") != "beard": return
	var performance := person.get_node_or_null("StoryPerformance")
	var native := person.find_child("C02_MotionFittedAssembly",true,false) as MeshInstance3D
	if performance == null or not performance.active or performance.get_instance_id() != person.get_meta("cast_dialogue_owner",0): return
	if native == null or native.skin == null or native.layers == 0 or not native.is_visible_in_tree(): return
	var motion = new()
	motion.name = "RookTracesTheMaresBeard"
	motion.host = game
	motion.actor = person
	motion.body = native
	motion.zone = game.zone_root
	motion.preferences = game.settings
	motion.talk = performance
	if not is_instance_valid(performance.driver) or not motion.fit(performance.driver) or native.get_node_or_null(native.skeleton) != motion.rig or not motion._owns_hands() or not motion._empty() or not motion._fit_chin():
		motion.free()
		return
	var direction: Dictionary = page.get("performance",{}).duplicate()
	direction.gesture = ""
	direction.erase("body_gesture")
	direction.framing = "authored_close"
	page.performance = direction
	motion.stamp = float(performance.elapsed)
	motion.process_mode = Node.PROCESS_MODE_ALWAYS
	motion.rig.add_child(motion)
	game.hud.dialogue_speech_interrupted.connect(motion.retire,CONNECT_ONE_SHOT)
	game.hud.dialogue_closed.connect(motion.retire,CONNECT_ONE_SHOT)
	person.tree_exiting.connect(motion.retire,CONNECT_ONE_SHOT)
	person.visibility_changed.connect(motion._visibility)
	native.visibility_changed.connect(motion._visibility)

func _fit_chin() -> bool:
	for i in body.skin.get_bind_count():
		var key := body.skin.get_bind_name(i)
		var joint := rig.find_bone(key)
		if joint < 0: continue
		if CHIN_WEIGHTS.has(key):
			chin_binds.append({"bone":joint,"point":body.skin.get_bind_pose(i)*CHIN,"weight":CHIN_WEIGHTS[key]})
		elif key == &"index_03_r":
			finger = joint
			distal_pad = body.skin.get_bind_pose(i)*PAD
	if chin_binds.size() != CHIN_WEIGHTS.size() or finger < 0: return false
	right = arms[1]
	var wrist := rig.get_bone_global_rest(int(right.hand))
	var palm: Basis = (right.frame as Basis).inverse()
	for digit: String in ["index","middle","ring","pinky"]:
		for number in range(1,4):
			var bone := rig.find_bone("%s_0%d_r" % [digit,number])
			if bone < 0: return false
			var axis := (rig.get_bone_global_rest(bone).basis.inverse()*wrist.basis*palm.y.cross(palm.z)).normalized()
			var curl := .08 if digit=="index" else (.48 if digit=="middle" else .64)
			phalanges.append({"bone":bone,"axis":axis,"rest":rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion(),"curl":curl})
	return true

func _process_modification() -> void:
	if not _owns_hands() or not _empty():
		retire()
		return
	var t := maxf(0.,float(talk.elapsed)-stamp)
	var still := is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion",false))
	var amount := 1. if still else smoothstep(.05,.76,t)*(1.-smoothstep(1.64,2.35,t))
	if amount < .001: return
	var stroke := .43 if still else smoothstep(.77,1.59,t)
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var side_axis := (IK.world(rig,int(arms[1].upper))-IK.world(rig,int(arms[0].upper))).slide(Vector3.UP).normalized()
	if front.is_zero_approx() or side_axis.is_zero_approx(): return
	var chin := Vector3.ZERO
	for pin: Dictionary in chin_binds:
		chin += (rig.get_bone_global_pose(int(pin.bone))*Vector3(pin.point))*float(pin.weight)
	chin = rig.to_global(chin)
	for joint: Dictionary in phalanges:
		var bone := int(joint.bone)
		var native: Quaternion = joint.rest
		var target := native*Quaternion(Vector3(joint.axis),float(joint.curl))
		rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(target,amount))
	var hand := int(right.hand)
	var wrist_pose := rig.get_bone_global_pose(hand)
	var tip := wrist_pose.affine_inverse()*(rig.get_bone_global_pose(finger)*distal_pad)
	var along := (Vector3.UP*.85-side_axis*.42-front*.22).normalized()
	var palm := (-front+side_axis*.10).slide(along).normalized()
	var wrist := Basis(along.cross(palm),along,palm)*(right.frame as Basis)
	# The finger starts just clear of the speaking chin and describes the
	# taper of a beard in the air. Rook is remembering the painted animal.
	var point := chin + front*.036 + side_axis*lerpf(.025,-.008,stroke)-Vector3.UP*lerpf(.012,.083,stroke)
	var native_scale := (rig.global_basis*wrist_pose.basis).get_scale().abs()
	var goal := point-wrist*(native_scale*tip)
	var shoulder := IK.world(rig,int(right.upper))
	if shoulder.distance_to(goal) > reach+.012: return
	var natural := IK.world(rig,hand)
	IK.solve(rig,right,natural.lerp(goal,amount),side_axis,wrist,side_axis*.59-Vector3.UP*.85,amount)

func retire() -> void:
	if retired: return
	retired = true
	active = false
	if not is_queued_for_deletion(): queue_free()


class SignMemory extends TextureRect:
	var panel: Control
	var hud: Node
	var retired := false

	static func show_picture(game: Node, person: Node3D) -> void:
		if not ResourceLoader.exists(PICTURE,"Texture2D"): return
		var texture_ := load(PICTURE) as Texture2D
		var dialogue := game.hud.dialogue_layer as Control
		if texture_ == null or not is_instance_valid(dialogue) or not dialogue.is_visible_in_tree(): return
		var sign := SignMemory.new()
		sign.name = "TheSignRookRemembers"
		sign.hud = game.hud
		sign.panel = dialogue
		sign.texture = texture_
		sign.accessibility_name = "Rook remembers Bram’s painted wagon sign. A crooked black beard hangs from the mare’s chin."
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sign.focus_mode = Control.FOCUS_NONE
		sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var canvas := dialogue.get_parent()
		canvas.add_child(sign)
		canvas.move_child(sign,dialogue.get_index())
		game.hud.dialogue_closed.connect(sign.retire,CONNECT_ONE_SHOT)
		game.hud.dialogue_speech_interrupted.connect(sign.retire,CONNECT_ONE_SHOT)
		person.tree_exiting.connect(sign.retire,CONNECT_ONE_SHOT)
		dialogue.item_rect_changed.connect(sign.fit)
		dialogue.visibility_changed.connect(sign.fit)
		sign.get_viewport().size_changed.connect(sign.fit)
		sign.fit()

	func fit() -> void:
		if retired or not is_instance_valid(panel): return
		var viewport_rect := get_viewport().get_visible_rect()
		var safe: Rect2 = hud.state._layout_policy.get("safe_rect",viewport_rect)
		var room := clampf(panel.get_global_rect().position.y-safe.position.y,0.,safe.size.y)
		visible = panel.is_visible_in_tree() and room >= 45.
		if not visible: return
		var width := minf(safe.size.x*.86,minf(room*1.65,475.))
		size = Vector2(width, width*float(texture.get_height())/texture.get_width())
		# With space, keep Rook on camera beside the recollection. On short
		# screens the painting uses only the clear strip above the dialogue.
		var wide := safe.size.x>=740. and safe.size.x>2.25*width
		var x := safe.position.x+safe.size.x*(.055 if wide else .5)
		global_position = Vector2(x if wide else x-width*.5,safe.position.y+(room-size.y)*.5)

	func retire() -> void:
		if retired: return
		retired=true
		hide()
		queue_free()
