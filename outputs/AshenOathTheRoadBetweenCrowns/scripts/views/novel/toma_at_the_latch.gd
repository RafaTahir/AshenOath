extends "res://scripts/views/mira_hand_fit.gd"

## An optional answer from the registered father at the fold. When he is
## standing on the farm lane, only his second gesture belongs to his hands.
const Cast = preload("res://scripts/story_cast_profile.gd")
const Layout = preload("res://scripts/hud_layout_policy.gd")
const PROP := "res://assets/narrative_props/greyfen/toma_fold_latch.tscn"
const HOUSE := ^"DressedVillageHouse_ShrineFrame"
const DISPLAY := ^"FoldKitchenLatch"
const FIT := &"TomaByTheFoldDoor"
const TOPIC := "toma_about_the_fold"

var actor: Node3D
var body: MeshInstance3D
var host: Node
var talk: Node
var settings_owner: Node
var latch: MeshInstance3D
var mark: Marker3D
var hand: Dictionary = {}
var tip := -1
var knuckle := -1
var fingertip := Vector3.ZERO
var eye := -1
var page_beat := ""
var started := 0.0
var lifted := false
var retired := false

static func project(game: Node) -> MeshInstance3D:
	if game == null or game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root): return null
	var house := game.zone_root.get_node_or_null(HOUSE) as Node3D
	if house == null: return null
	var existing := house.get_node_or_null(DISPLAY) as MeshInstance3D
	if existing != null: return existing
	var shell := house.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if shell == null or shell.mesh == null or not ResourceLoader.exists(PROP,"PackedScene"): return null
	var packed := load(PROP) as PackedScene
	if packed == null: return null
	var hardware := packed.instantiate() as MeshInstance3D
	if hardware == null or hardware.mesh == null: return null
	# Door_1_Flat's lower outside leaf ends at z=-1.929m. This backplate
	# beds into the timber; the nose runs right into the existing frame.
	hardware.position = Vector3(0.263,1.066,-1.936)
	hardware.rotation.y = PI
	house.add_child(hardware)
	return hardware

static func bind_pages(topic: Dictionary, game: Node) -> void:
	project(game)
	for page: Dictionary in topic.get("pages",[]):
		var beat := str(page.get("beat",""))
		if not beat in ["paint","arms"] or page.get("speaker_id") != "farmer_toma": continue
		page[TOPIC] = weakref(game)
		page.dialogue_insert = _frame.bind(weakref(game),beat)

static func apply_page(person: Node3D, preferences: Node, page: Dictionary, previous=null):
	var ref := page.get(TOPIC) as WeakRef
	var game := ref.get_ref() as Node if ref != null else null
	var beat := str(page.get("beat",""))
	if is_instance_valid(previous):
		if game != null and previous.host == game and previous.actor == person and previous.page_beat == beat and previous.valid_now(): return previous
		previous.retire()
	if game == null or not is_instance_valid(person) or not beat in ["paint","arms"] or page.get("speaker_id")!="farmer_toma": return null
	if game.current_zone_id!="greyfen" or Cast.registered_actor(game.zone_root,"farmer_toma")!=person: return null
	var performance := person.get_node_or_null("StoryPerformance")
	if performance == null or not performance.active or person.get_meta("cast_dialogue_owner",0)!=performance.get_instance_id(): return null
	var skin := person.find_child("C06_MotionFittedAssembly",true,false) as MeshInstance3D
	var animator: Node = performance.driver
	if skin == null or skin.skin == null or skin.mesh == null or skin.layers == 0 or not skin.is_visible_in_tree(): return null
	if not is_instance_valid(animator) or not animator.is_valid() or animator.dead or animator.distance_suspended: return null
	var pose := new()
	pose.host = game
	pose.actor = person
	pose.body = skin
	pose.talk = performance
	pose.settings_owner = preferences
	pose.page_beat = beat
	pose.started = float(performance.elapsed)
	if not pose.fit(animator) or pose.rig != skin.get_node_or_null(skin.skeleton) or not pose._fit_gesture():
		pose.free()
		return null
	pose.name = FIT
	pose.process_mode = Node.PROCESS_MODE_ALWAYS
	pose.rig.add_child(pose)
	person.tree_exiting.connect(pose.retire,CONNECT_ONE_SHOT)
	person.visibility_changed.connect(pose._visibility)
	skin.visibility_changed.connect(pose._visibility)
	return pose

func _fit_gesture() -> bool:
	eye = rig.find_bone("Face_Eye_L")
	if eye < 0: eye = rig.find_bone("Head")
	if eye < 0: return false
	if page_beat == "arms":
		return _free_arm("l") and _free_arm("r")
	latch = project(host)
	if latch == null or latch.layers == 0 or not latch.is_visible_in_tree(): return false
	mark = latch.get_node_or_null("LoosePaintEdge") as Marker3D
	if mark == null: return false
	var outside := latch.global_basis.z.normalized()
	var face_to_latch := (mark.global_position-actor.global_position).slide(Vector3.UP)
	if face_to_latch.is_zero_approx() or face_to_latch.normalized().dot(forward) < 0.15: return false
	var near := INF
	for arm: Dictionary in arms:
		var suffix := "l" if float(arm.side)<0.0 else "r"
		if not _free_arm(suffix): continue
		var shoulder := IK.world(rig,int(arm.upper))
		var distance := shoulder.distance_to(mark.global_position)
		if (shoulder-mark.global_position).dot(outside)<0.07 or distance>reach*1.03 or distance>=near: continue
		var finger := rig.find_bone("index_03_"+suffix)
		var middle := rig.find_bone("index_02_"+suffix)
		if mini(finger,middle)<0: continue
		var wrist := rig.get_bone_global_rest(int(arm.hand))
		var third := rig.get_bone_global_rest(finger).origin
		var axis := rig.get_bone_global_rest(middle).origin.direction_to(third)
		var hand_size := (rig.global_basis*wrist.basis).get_scale().abs()
		var pad := wrist.affine_inverse()*third+(wrist.basis.inverse()*axis).normalized()*(0.006/maxf(.01,hand_size.y))
		var target := _picking_basis(arm)
		var wrist_goal := mark.global_position-target*(hand_size*pad)
		if shoulder.distance_to(wrist_goal)>reach*.965: continue
		hand = arm
		tip = finger
		knuckle = middle
		fingertip = pad
		near = distance
	return not hand.is_empty()

func _free_arm(suffix: String) -> bool:
	for node: Node in rig.get_children():
		var socket := node as BoneAttachment3D
		if socket == null or socket.bone_name!=StringName("hand_"+suffix): continue
		for geometry: Node in socket.find_children("*","GeometryInstance3D",true,false):
			if geometry.layers!=0 and geometry.is_visible_in_tree(): return false
	return true

func valid_now() -> bool:
	return not retired and is_instance_valid(host) and host.current_zone_id=="greyfen" and is_instance_valid(host.zone_root) \
		and is_instance_valid(actor) and host.zone_root.is_ancestor_of(actor) and actor.is_visible_in_tree() \
		and is_instance_valid(talk) and talk.active and actor.get_meta("cast_dialogue_owner",0)==talk.get_instance_id() \
		and is_instance_valid(body) and body.layers!=0 and body.is_visible_in_tree() and is_instance_valid(driver) \
		and driver.story_dialogue_active and not driver.dead and not driver.distance_suspended

func _visibility() -> void:
	if not valid_now(): retire()

func retire() -> void:
	if retired: return
	retired = true
	active = false
	if lifted and is_instance_valid(latch): latch.set_blend_shape_value(0,0.0)
	if get_parent()!=null: name="RetiringFoldGesture"
	queue_free()

func _exit_tree() -> void:
	if lifted and is_instance_valid(latch): latch.set_blend_shape_value(0,0.0)

func _process_modification() -> void:
	if not valid_now():
		retire()
		return
	var reduced := is_instance_valid(settings_owner) and bool(settings_owner.settings.get("reduced_motion",false))
	var t := maxf(0.0,float(talk.elapsed)-started)
	if page_beat=="arms":
		_hold_then_lower(t,reduced)
	elif is_instance_valid(mark) and mark.is_visible_in_tree():
		_pick(t,reduced)
	else:
		retire()

func _hold_then_lower(t: float,reduced: bool) -> void:
	# Toma remembers hearing Pell, without claiming he saw how she was held.
	# Empty palms rise side by side, then his two elbows settle back down.
	var raised := 1.0 if reduced else smoothstep(0.03,.72,t) * (1.0-smoothstep(1.28,2.45,t))
	if raised<=0.001: return
	for arm: Dictionary in arms:
		var side := float(arm.side)
		var goal := IK.world(rig,int(arm.upper)) + (across*side*.13+forward*(.57+.035*side)-Vector3.UP*(.41-.023*side))*reach
		var lengthwise := (forward+across*side*.22+Vector3.UP*.11).normalized()
		var normal := (Vector3.UP-across*side*.16).slide(lengthwise).normalized()*side
		var wrist := Basis(lengthwise.cross(normal),lengthwise,normal)*(arm.frame as Basis)
		var natural := IK.world(rig,int(arm.hand))
		IK.solve(rig,arm,natural.lerp(goal,raised),across,wrist,across*side*.80-Vector3.UP,raised)
		for joint: Dictionary in arm.fingers:
			var bone := int(joint.bone)
			var keep := (joint.rest as Quaternion)*Quaternion(joint.axis,float(joint.angle)*.27)
			rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(keep,raised))

func _picking_basis(arm: Dictionary) -> Basis:
	var face := latch.global_basis.z.normalized()
	var side := float(arm.side)
	var lengthwise := (-face*.50+Vector3.UP*.80+latch.global_basis.x*.16*side).normalized()
	var palm := (-face*.94-Vector3.UP*.28).slide(lengthwise).normalized()*side
	return Basis(lengthwise.cross(palm),lengthwise,palm)*(arm.frame as Basis)

func _pick(t: float,reduced: bool) -> void:
	var extend := 1.0 if reduced else smoothstep(0.06,.83,t)*(1.0-smoothstep(1.94,2.61,t))
	var pluck := .72 if reduced else smoothstep(.91,1.40,t)*(1.0-smoothstep(1.58,1.95,t))
	if extend<.001:
		if lifted: latch.set_blend_shape_value(0,0.0)
		return
	var wrist := _picking_basis(hand)
	var scale_at := (rig.global_basis*rig.get_bone_global_pose(int(hand.hand)).basis).get_scale().abs()
	var original := mark.global_position
	var pull := latch.to_global(Vector3(.020,.043,.014)+Vector3(0,.0007,.0036)*pluck)
	var target := pull - wrist*(scale_at*fingertip)
	var shoulder := IK.world(rig,int(hand.upper))
	if shoulder.distance_to(target)>reach*.985:
		retire()
		return
	var hand_at := IK.world(rig,int(hand.hand))
	IK.solve(rig,hand,hand_at.lerp(target,extend),across,wrist,across*float(hand.side)*.64-Vector3.UP,extend)
	for finger: Dictionary in hand.fingers:
		var weight := 0.0 if finger.digit=="index" else .32
		var local := (finger.rest as Quaternion)*Quaternion(finger.axis,float(finger.angle)*weight)
		rig.set_bone_pose_rotation(finger.bone,rig.get_bone_pose_rotation(finger.bone).slerp(local,extend))
	var digit := IK.world(rig,tip)
	var actual := digit+IK.world(rig,knuckle).direction_to(digit)*.006
	if actual.distance_to(original)<.014 and extend>.92:
		latch.set_blend_shape_value(0,pluck)
		lifted = true
	elif lifted:
		latch.set_blend_shape_value(0,0.0)

static func _frame(camera: Node,person: Node3D,reference: WeakRef,beat: String) -> Dictionary:
	var game := reference.get_ref() as Node
	if game==null or game.current_zone_id!="greyfen" or not is_instance_valid(person) or not person.is_visible_in_tree(): return {}
	if Cast.registered_actor(game.zone_root,"farmer_toma")!=person or not is_instance_valid(game.player): return {}
	var focus := Vector3.ZERO
	var outward := Vector3.ZERO
	var distance := .52
	var width := 38.
	var key := "fold_door"
	if beat=="paint":
		var hardware := project(game)
		if hardware==null or not hardware.is_visible_in_tree(): return {}
		var flake := hardware.get_node_or_null("LoosePaintEdge") as Marker3D
		if flake==null: return {}
		focus = flake.global_position.lerp(hardware.global_position,.35)
		outward = hardware.global_basis.z.normalized()
	else:
		var pose = person.find_child(str(FIT),true,false)
		if not is_instance_valid(pose) or not pose.valid_now(): return {}
		var shoulders := IK.world(pose.rig,int(pose.arms[0].upper)).lerp(IK.world(pose.rig,int(pose.arms[1].upper)),.5)
		var gaze := IK.world(pose.rig,int(pose.eye))
		focus = shoulders.lerp(gaze,.06)+pose.forward*(pose.reach*.20)-Vector3.UP*.042
		outward = pose.forward
		distance = 1.70
		width = 43.0
		key = "toma_at_the_fold"
	var layout: Dictionary = game.hud.state._layout_policy
	if layout.is_empty(): return {}
	var canvas: Vector2 = layout.canvas_size
	var safe: Rect2 = layout.safe_rect
	var bounds: Rect2 = Layout.dialogue_layout(layout,false,1,4).frame
	if minf(canvas.x,canvas.y)<=0.0: return {}
	var room := bounds.position.y-safe.position.y
	if room<canvas.y*.18: return {}
	var vertical_tan := tan(deg_to_rad(width*.5))
	var extent := .095 if beat=="paint" else .30
	distance = maxf(distance,extent/(vertical_tan*room/canvas.y))
	distance = maxf(distance,(.18 if beat=="paint" else .49)*canvas.y/(canvas.x*vertical_tan))
	var y := (safe.position.y+room*.50)/canvas.y
	var side := outward.cross(Vector3.UP).normalized()
	var player_xz := Vector2(game.player.global_position.x,game.player.global_position.z)
	var actor_xz := Vector2(person.global_position.x,person.global_position.z)
	for theta: float in [.31,-.40,.64,-.71]:
		var eye_at := focus+(outward+side*theta+Vector3.UP*.12).normalized()*distance
		var start := Vector2(focus.x,focus.z)
		var end := Vector2(eye_at.x,eye_at.z)
		if Geometry2D.get_closest_point_to_segment(player_xz,start,end).distance_squared_to(player_xz)<.074: continue
		if beat=="paint" and Geometry2D.get_closest_point_to_segment(actor_xz,start,end).distance_squared_to(actor_xz)<.068: continue
		var direction := eye_at.direction_to(focus)
		var up := direction.cross(Vector3.UP).normalized().cross(direction)
		var aim := focus-up*(1.-2.*y)*distance*vertical_tan
		var actual: Vector3=camera._collide_camera(aim,eye_at)
		if actual.distance_squared_to(eye_at)<.004:
			return {"eye":actual,"look":aim,"fov":width,"subject_id":key+str(person.get_instance_id())}
	return {}
