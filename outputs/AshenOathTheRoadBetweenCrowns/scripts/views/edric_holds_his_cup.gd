extends SkeletonModifier3D
## One grip on a real cup, on the speaking C08's existing right hand.

const ART := "res://assets/characters/edric/edrics_drinking_cup.res"
const LABEL := &"EdricHoldingHisCup"
const IK = preload("res://scripts/views/character_arm_ik.gd")
const Layout = preload("res://scripts/hud_layout_policy.gd")

var actor: Node3D
var talk: Node
var driver: Node
var body: MeshInstance3D
var rig: Skeleton3D
var preferences: Node
var arm: Dictionary
var cup: MeshInstance3D
var mount := Transform3D.IDENTITY
var shoulder_l := -1
var arm_span := 0.0
var size_in_world := Vector3.ONE
var fingers: Array[Dictionary] = []
var pads := {}
var marks := {}
var stage := &""
var stamp := 0.0
var pressure := 0.0
var on_entry := 0.0
var pending_voice := false
var retired := false

static func apply_page(person: Node3D, settings: Node, page: Dictionary, previous = null):
	var part := StringName(page.get("edric_cup", &""))
	if part not in [&"admission", &"hold"] or page.get("read_only", false) or page.get("scene_id") != "edric_campaign" or not is_instance_valid(person) or person.get("interaction_id") != "edric_campaign":
		if is_instance_valid(previous): previous.retire()
		return null
	if is_instance_valid(previous):
		if previous.actor == person and previous._owns_hand() and not previous._busy():
			previous._page(part)
			return previous
		previous.retire()
	var performance := person.get_node_or_null(^"StoryPerformance")
	var native := person.find_child("C08_MotionFittedAssembly", true, false) as MeshInstance3D
	if performance == null or not performance.active or person.get_meta("cast_dialogue_owner",0) != performance.get_instance_id(): return null
	if native == null or native.skin == null or native.mesh == null or not native.is_visible_in_tree() or native.layers == 0: return null
	var animation: Node = performance.driver
	if not is_instance_valid(animation) or animation.dead or not animation.story_dialogue_active or animation.distance_suspended: return null
	var skeleton := animation.get_skeleton() as Skeleton3D
	if skeleton == null or native.get_node_or_null(native.skeleton) != skeleton or not ResourceLoader.exists(ART, "ArrayMesh"): return null
	var art := load(ART) as ArrayMesh
	if art == null or not art.has_meta("grasp"): return null
	var lease := new()
	lease.name = LABEL
	lease.actor = person
	lease.talk = performance
	lease.driver = animation
	lease.body = native
	lease.rig = skeleton
	lease.preferences = settings
	if not lease._fit(art) or lease._busy():
		lease.free()
		return null
	lease.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(lease)
	lease._seat(art)
	lease._page(part)
	person.tree_exiting.connect(lease.retire, CONNECT_ONE_SHOT)
	native.visibility_changed.connect(lease._visibility)
	return lease

func _fit(art: ArrayMesh) -> bool:
	arm = IK.bind_gripping_hand(rig,"r",1.)
	shoulder_l = rig.find_bone("upperarm_l")
	if arm.is_empty() or shoulder_l < 0: return false
	var binds := {}
	for i in body.skin.get_bind_count():
		var name_in_skin := body.skin.get_bind_name(i)
		if name_in_skin == &"" and body.skin.get_bind_bone(i) >= 0:
			name_in_skin = rig.get_bone_name(body.skin.get_bind_bone(i))
		binds[String(name_in_skin)] = i
	if not binds.has("hand_r"): return false
	# The cup was fitted in the original C08 mesh bind frame. Convert each
	# authored finger rotation through this instance's actual imported skin.
	var hand_inverse := body.skin.get_bind_pose(binds["hand_r"])
	mount = hand_inverse * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), art.get_meta("bind_base"))
	var wrist := rig.global_transform * rig.get_bone_global_pose(arm.hand)
	size_in_world = (wrist * mount).basis.get_scale().abs()
	var elbow := IK.world(rig, arm.lower)
	arm_span = elbow.distance_to(IK.world(rig,arm.upper)) + elbow.distance_to(wrist.origin)
	if arm_span < .25: return false
	var grasp: Dictionary = art.get_meta("grasp")
	for digit: String in grasp:
		var data: Dictionary = grasp[digit]
		for k in data.joints.size():
			var joint_name: String = data.joints[k]
			var bone := rig.find_bone(joint_name)
			if bone < 0 or not binds.has(joint_name): return false
			var inverse := body.skin.get_bind_pose(binds[joint_name]).basis.orthonormalized()
			var local := rig.get_bone_rest(bone).basis.orthonormalized()*inverse
			fingers.append({"bone":bone, "hold":(local*Basis(data.hold[k])*inverse.inverse()).orthonormalized().get_rotation_quaternion(),
				"tight":(local*Basis(data.tight[k])*inverse.inverse()).orthonormalized().get_rotation_quaternion()})
		if digit not in ["index", "thumb"]: continue
		var samples: Array[Dictionary] = []
		for bind: Array in data.binds:
			var bone := rig.find_bone(String(bind[0]))
			if bone < 0 or not binds.has(String(bind[0])): return false
			samples.append({"bone":bone, "weight":float(bind[1]), "point":body.skin.get_bind_pose(binds[String(bind[0])])*Vector3(data.point)})
		pads[&"ThumbContact" if digit == "thumb" else &"FingerContact"] = samples
	return true

func _seat(art: ArrayMesh) -> void:
	cup = MeshInstance3D.new()
	cup.name = "EdricDrinkingCup"
	cup.mesh = art
	cup.layers = body.layers
	cup.cast_shadow = body.cast_shadow
	add_child(cup)
	cup.global_transform = _placement()
	for part: StringName in [&"CupSeam", &"CupRim", &"FingerContact", &"ThumbContact"]:
		var pin := Marker3D.new()
		pin.name = part
		cup.add_child(pin)
		# The admission may request its framing before the next skeleton pass.
		# Provide the same fitted relaxed landmarks immediately.
		pin.position = art.get_meta(part)
		marks[part] = pin

func _placement() -> Transform3D:
	var shoulder := IK.world(rig, arm.upper)
	var side := (shoulder-IK.world(rig,shoulder_l)).slide(Vector3.UP).normalized()
	var front: Vector3 = driver.get_visible_forward().slide(side).normalized()
	var x := (-front*.92 + side*.31).normalized()
	var axes := Basis(x, Vector3.UP, x.cross(Vector3.UP)).scaled_local(size_in_world)
	var base := shoulder + (front*.56 - Vector3.UP*.58 - side*.09)*arm_span
	return Transform3D(axes,base)

func _page(which: StringName) -> void:
	if which == stage: return
	stage = which
	on_entry = pressure
	stamp = float(talk.elapsed)
	pending_voice = stage == &"admission"

func _process_modification() -> void:
	if not _owns_hand() or _busy():
		retire()
		return
	if pending_voice:
		var sound: Node = talk.audio_source
		var delivery: Dictionary = sound.get_dialogue_delivery(false) if is_instance_valid(sound) else {}
		if delivery.get("pending",false) or delivery.get("paused",false): stamp = float(talk.elapsed)
		else: pending_voice = false
	var t := maxf(0.,float(talk.elapsed)-stamp)
	var still := is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion",false))
	if stage == &"admission":
		var squeeze := smoothstep(.25,1.10,t)*(1.-smoothstep(1.68,2.78,t))
		pressure = .84 if still else lerpf(on_entry, squeeze, smoothstep(0.,.24,t))
	else:
		pressure = 0. if still else on_entry*(1.-smoothstep(0.,.32,t))
	var destination := _placement() * mount.affine_inverse()
	var across := (IK.world(rig,arm.upper)-IK.world(rig,shoulder_l)).slide(Vector3.UP).normalized()
	var solved := IK.solve(rig,arm,destination.origin,across,destination.basis.orthonormalized(),Vector3.DOWN*.84+across*.51,1.)
	if not solved.is_finite():
		retire()
		return
	for joint: Dictionary in fingers:
		var held: Quaternion = joint.hold
		rig.set_bone_pose_rotation(joint.bone,held.slerp(joint.tight,pressure))
	cup.global_transform = rig.global_transform * rig.get_bone_global_pose(arm.hand) * mount
	for part: StringName in pads:
		var sample := Vector3.ZERO
		for item: Dictionary in pads[part]:
			sample += (rig.get_bone_global_pose(item.bone)*Vector3(item.point))*float(item.weight)
		(marks[part] as Marker3D).global_position = rig.to_global(sample)

func _owns_hand() -> bool:
	return not retired and is_instance_valid(actor) and actor.is_visible_in_tree() and not actor.is_queued_for_deletion() \
		and is_instance_valid(talk) and talk.active and actor.get_meta("cast_dialogue_owner",0)==talk.get_instance_id() \
		and is_instance_valid(driver) and not driver.dead and driver.story_dialogue_active and not driver.distance_suspended \
		and is_instance_valid(body) and body.layers!=0 and body.is_visible_in_tree() and is_instance_valid(cup) \
		and not actor.has_meta("cast_work_owner") and not actor.has_meta("cast_cinematic_owner")

func _busy() -> bool:
	for child in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or (socket.bone_idx != int(arm.hand) and socket.bone_name != &"hand_r"): continue
		for object in socket.find_children("*","GeometryInstance3D",true,false):
			if object.is_visible_in_tree() and object.layers != 0: return true
	return false

func marker(part: StringName) -> Marker3D:
	return marks.get(part) as Marker3D if _owns_hand() else null

func _visibility() -> void:
	if not _owns_hand(): retire()

func retire() -> void:
	if retired: return
	retired = true
	active = false
	if is_instance_valid(cup): cup.hide()
	if is_inside_tree(): name = "RetiringEdricCup"
	queue_free()

static func frame(camera_rig: Node, person: Node3D, game_ref: WeakRef) -> Dictionary:
	var host := game_ref.get_ref() as Node
	if host==null or not is_instance_valid(host.player) or not is_instance_valid(person) or host.current_zone_id!="record_hall": return {}
	var lease = person.find_child(str(LABEL),true,false)
	if lease==null or not lease._owns_hand() or lease.stage!=&"admission": return {}
	var policy: Dictionary = host.hud.state._layout_policy
	if policy.is_empty(): return {}
	var canvas: Vector2 = policy.canvas_size
	var safe: Rect2 = policy.safe_rect
	var room: float = Layout.dialogue_layout(policy,false,1,4).frame.position.y-safe.position.y
	if canvas.x < 1. or canvas.y < 1. or room < canvas.y*.18: return {}
	var base: Vector3 = lease.cup.global_position
	var thumb: Vector3 = lease.marks[&"ThumbContact"].global_position
	var pad: Vector3 = lease.marks[&"FingerContact"].global_position
	var seam: Vector3 = lease.marks[&"CupSeam"].global_position
	var rim: Vector3 = lease.marks[&"CupRim"].global_position
	var aim := seam.lerp(pad,.36).lerp(base,.33)
	var face_dir: Vector3 = lease.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var side := face_dir.cross(Vector3.UP).normalized()
	var player_plan := Vector2(host.player.global_position.x,host.player.global_position.z)
	var tangent := tan(deg_to_rad(17.))
	var screen_y := (safe.position.y+room*.50)/canvas.y
	for offset: float in [.68,.88,.45,-.25]:
		var axis := (face_dir+side*offset+Vector3.UP*.33).normalized()
		var right := Vector3.UP.cross(axis).normalized()
		var up := axis.cross(right).normalized()
		var dist := .32
		for p: Vector3 in [thumb,pad,seam,rim,base]:
			var v := p-aim
			var x := (absf(v.dot(right))+.042)/(canvas.x/canvas.y*tangent)
			var y := (absf(v.dot(up))+.032)/(room/canvas.y*tangent)
			dist = maxf(dist,v.dot(axis)+maxf(x,y))
		var at := aim + axis*dist
		var projected := Geometry2D.get_closest_point_to_segment(player_plan,Vector2(aim.x,aim.z),Vector2(at.x,at.z))
		if projected.distance_squared_to(player_plan) < .09: continue
		var look := aim - up*(1.-2.*screen_y)*dist*tangent
		var safe_eye: Vector3 = camera_rig._collide_camera(look,at)
		if safe_eye.distance_squared_to(at) < .0016:
			return {"subject_id":"edric_cup_%d"%person.get_instance_id(),"eye":safe_eye,"look":look,"fov":34.}
	return {}
