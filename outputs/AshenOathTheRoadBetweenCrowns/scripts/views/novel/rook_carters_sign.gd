extends "res://scripts/views/mira_hand_fit.gd"

## Rook demonstrates a carters’ sign on three pages of his own conversation.
## The dialogue already owns his animation. Only these hands are overridden.
const Cast = preload("res://scripts/story_cast_profile.gd")
const Layout = preload("res://scripts/hud_layout_policy.gd")
const BEATS := ["show","cross","open"]
const TAG := "rook_carters_sign"

var host: Node
var actor: Node3D
var body: MeshInstance3D
var talk: Node
var preferences: Node
var beat: String
var head: int
var zone: Node3D
var digits: Array[Dictionary]=[]
var thumb_joints: Array[Dictionary]=[]
var begin_pose:=Vector3.ZERO
var held_pose:=Vector3.ZERO
var goal_pose:=Vector3.ZERO
var stamp:=0.
var duration:=1.
var left_bias:=0.
var retired:=false

static func bind_pages(topic: Dictionary, game: Node) -> void:
	for entry: Dictionary in topic.get("pages",[]):
		var which:=str(entry.get("beat",""))
		if which in ["why_the_sign","toward_the_woods"]:
			entry["rook_looks_to_wychwood"]=weakref(game)
		if which not in BEATS or entry.get("speaker_id")!="rook": continue
		entry[TAG]={"beat":which,"game":weakref(game)}
		entry.dialogue_insert=_frame.bind(weakref(game))

static func apply_page(person: Node3D, settings: Node, page: Dictionary, previous=null):
	var tag: Dictionary=page.get(TAG,{})
	var ref:=tag.get("game") as WeakRef
	var game:=ref.get_ref() as Node if ref!=null else null
	var which:=str(tag.get("beat",""))
	if not is_instance_valid(person) or game==null or which not in BEATS or page.get("speaker_id")!="rook" \
		or game.current_zone_id!="greyfen" or not is_instance_valid(game.zone_root) or Cast.registered_actor(game.zone_root,"rook")!=person:
		if is_instance_valid(previous): previous.retire()
		return null
	if is_instance_valid(previous) and not previous.retired:
		if previous.actor==person and previous._owns_hands() and previous._empty():
			previous._turn_page(which)
			return previous
		previous.retire()
	var performance:=person.get_node_or_null("StoryPerformance")
	if performance==null or not performance.active or performance.get_instance_id()!=person.get_meta("cast_dialogue_owner",0): return null
	var mesh:=person.find_child("C02_MotionFittedAssembly",true,false) as MeshInstance3D
	var animation: Node=performance.driver
	if mesh==null or mesh.skin==null or mesh.mesh==null or not mesh.is_visible_in_tree() or mesh.layers==0: return null
	if not is_instance_valid(animation) or animation.dead or not animation.story_dialogue_active or animation.distance_suspended: return null
	var sign:=new()
	sign.name="RookShowsTheCartersSign"
	sign.host=game
	sign.zone=game.zone_root
	sign.actor=person
	sign.body=mesh
	sign.talk=performance
	sign.preferences=settings
	if not sign.fit(animation) or mesh.get_node_or_null(mesh.skeleton)!=sign.rig or not sign._empty() or not sign._fingers():
		sign.free()
		return null
	sign.process_mode=Node.PROCESS_MODE_ALWAYS
	sign.rig.add_child(sign)
	person.visibility_changed.connect(sign._visibility)
	mesh.visibility_changed.connect(sign._visibility)
	person.tree_exiting.connect(sign.retire,CONNECT_ONE_SHOT)
	sign._turn_page(which)
	return sign

func _empty() -> bool:
	for kid: Node in rig.get_children():
		var socket:=kid as BoneAttachment3D
		if socket==null or socket.bone_name not in [&"hand_l",&"hand_r"]: continue
		for held: Node in socket.find_children("*","GeometryInstance3D",true,false):
			if held.layers!=0 and held.is_visible_in_tree(): return false
	# Siv's real pail follows Rook's palm through a live modifier and therefore
	# has no ordinary bone socket. Leave this topic as spoken directions when
	# he still has her water, exactly as for other occupied palms.
	return not _carrying_pail()

func _carrying_pail() -> bool:
	var carry:=rig.get_node_or_null("SivsPailInRooksHand")
	if is_instance_valid(carry):
		var pail:=carry.get("pail") as GeometryInstance3D
		return pail!=null and pail.layers!=0 and pail.is_visible_in_tree()
	return false

func _fingers() -> bool:
	head=rig.find_bone("Face_Eye_L")
	if head<0: head=rig.find_bone("Head")
	if head<0: return false
	for arm: Dictionary in arms:
		var suffix: String="_r" if arm.side>0 else "_l"
		var wrist:=rig.get_bone_global_rest(int(arm.hand))
		var palm_frame: Basis=(arm.frame as Basis).inverse()
		for name_: String in ["index","middle","ring","pinky","thumb"]:
			for k in [1,2,3]:
				var bone:=rig.find_bone("%s_0%d%s"%[name_,k,suffix])
				if bone<0: return false
				var local:=rig.get_bone_global_rest(bone).basis.inverse()*wrist.basis
				var twist_axis: Vector3=(local*palm_frame.z*float(arm.side)).normalized()
				var bend_axis: Vector3=(local*palm_frame.y.cross(palm_frame.z*float(arm.side))).normalized()
				var joint:={"bone":bone,"rest":rig.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion(),
					"spread":twist_axis,"bend":bend_axis,"side":arm.side}
				if name_=="thumb":
					joint.angle=deg_to_rad(-11. if k==1 else (-6. if k==2 else 0.))*float(arm.side)
					joint.curl=.035 if k==1 else .085
					thumb_joints.append(joint)
				else:
					var splay: float={"index":-10.,"middle":-3.,"ring":5.,"pinky":13.}[name_]
					joint.angle=deg_to_rad(splay)*float(arm.side) if k==1 else 0.
					# Softer ring and little fingertips keep the sign legible without
					# spreading four unnaturally rigid straight fingers.
					joint.curl=(.065 if name_ in ["ring","pinky"] else .025)*float(k)/2.
					digits.append(joint)
	return true

func _owns_hands() -> bool:
	return not retired and is_instance_valid(host) and is_instance_valid(zone) and host.zone_root==zone and not zone.is_queued_for_deletion() \
		and is_instance_valid(actor) and is_instance_valid(talk) and talk.active and actor.is_visible_in_tree() \
		and actor.get_meta("cast_dialogue_owner",0)==talk.get_instance_id() and is_instance_valid(driver) \
		and driver.story_dialogue_active and not driver.dead and not driver.distance_suspended \
		and is_instance_valid(body) and body.layers!=0 and body.is_visible_in_tree() and is_instance_valid(rig)

func _turn_page(which: String) -> void:
	if which==beat: return
	# Reading quickly continues from the pose that was really displayed.
	# A fresh page opened directly can still demonstrate its whole movement.
	if beat.is_empty():
		match which:
			"cross": held_pose=Vector3(1.,0.,.73)
			"open": held_pose=Vector3(1.,1.,.39)
			_: held_pose=Vector3.ZERO
	begin_pose=held_pose
	beat=which
	stamp=float(talk.elapsed)
	match which:
		"show":
			goal_pose=Vector3(1.,0.,.73)
			duration=.70
		"cross":
			goal_pose=Vector3(1.,1.,.39)
			duration=.82
		"open":
			goal_pose=Vector3(1.,0.,1.)
			duration=1.88

func _visibility() -> void:
	if not is_instance_valid(actor) or not actor.is_visible_in_tree() or not is_instance_valid(body) or not body.is_visible_in_tree(): retire()

func retire() -> void:
	if retired: return
	retired=true
	if get_parent()!=null: name="RetiringRookCartersSign"
	active=false
	if not is_queued_for_deletion(): queue_free()

func _process_modification() -> void:
	if not _owns_hands() or _carrying_pail():
		retire()
		return
	# All movement takes its time from the regular speaking performance,
	# including its actual pauses for history, focus loss or held delivery.
	var reduced:=is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion",false))
	var t:=clampf((float(talk.elapsed)-stamp)/duration,0.,1.)
	held_pose=goal_pose if reduced else begin_pose.lerp(goal_pose,smoothstep(0.,1.,t))
	if beat=="open" and not reduced: left_bias=(1.-cos(TAU*t))*.023
	else: left_bias=0.
	if held_pose.x<=.001: return
	across=(IK.world(rig,arms[1].upper)-IK.world(rig,arms[0].upper)).slide(Vector3.UP).normalized()
	forward=driver.get_visible_forward().slide(Vector3.UP).slide(across).normalized()
	if across.is_zero_approx() or forward.is_zero_approx(): return
	var chest:=IK.world(rig,arms[0].upper).lerp(IK.world(rig,arms[1].upper),.5)
	for arm: Dictionary in arms:
		var side:=float(arm.side)
		var cross_amount:=clampf(held_pose.y+(left_bias if side<0. else -left_bias),0.,1.)
		# Targets are the wrists, not the palms: the forearms make the X.
		# A shallow separation in depth lets one wrist pass in front of the other.
		var wide:=.33 if beat=="open" else .30
		var span:=lerpf(wide,-.065,cross_amount)
		var depth:=.50+cross_amount*(.070 if side<0. else -.028)
		var wrist_at:=chest+(across*side*span+forward*depth-Vector3.UP*(.125+.018*side))*reach
		var along: Vector3=(Vector3.UP - across*side*(.14+.65*cross_amount) + forward*.10).normalized()
		var palm_normal: Vector3=(forward+across*side*.105+Vector3.UP*.035).slide(along).normalized()*side
		var wrist:=Basis(along.cross(palm_normal),along,palm_normal)*(arm.frame as Basis)
		var natural:=IK.world(rig,int(arm.hand))
		var elbow_pole:=across*side*.80+Vector3.DOWN*.84-forward*.12
		IK.solve(rig,arm,natural.lerp(wrist_at,held_pose.x),across,wrist,elbow_pole,held_pose.x)
	for joint: Dictionary in digits: _open_joint(joint)
	for joint: Dictionary in thumb_joints: _open_joint(joint)

func _open_joint(joint: Dictionary) -> void:
	var target: Quaternion=(joint.rest as Quaternion)*Quaternion(joint.spread,float(joint.angle)*held_pose.z)*Quaternion(joint.bend,float(joint.curl))
	var bone:=int(joint.bone)
	rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(target,held_pose.x))

static func _frame(camera_rig: Node, person: Node3D, ref: WeakRef) -> Dictionary:
	var game:=ref.get_ref() as Node
	if not is_instance_valid(game) or not is_instance_valid(person): return {}
	var sign=get_sign(person)
	if sign==null or not sign._owns_hands() or game.zone_root!=sign.zone or not sign._empty(): return {}
	var policy: Dictionary=game.hud.state._layout_policy
	if policy.is_empty(): return {}
	var size: Vector2=policy.canvas_size
	var safe: Rect2=policy.safe_rect
	var panel: Rect2=Layout.dialogue_layout(policy,false,1,4).frame
	var room:=panel.position.y-safe.position.y
	if size.x<1. or size.y<1. or room<size.y*.18: return {}
	var chest:=IK.world(sign.rig,int(sign.arms[0].upper)).lerp(IK.world(sign.rig,int(sign.arms[1].upper)),.5)
	var eyes:=IK.world(sign.rig,int(sign.head))
	var facing: Vector3=sign.driver.get_visible_forward().slide(Vector3.UP).normalized()
	var side: Vector3=sign.across
	var focus: Vector3=chest.lerp(eyes,.21)+facing*(sign.reach*.21)
	var screen_y: float=(safe.position.y+room*.50)/size.y
	var vertical_extent:=maxf(.25,absf(eyes.y-chest.y)*.66+.12)
	var vertical_fit:=vertical_extent/(maxf(.10,room/size.y)*tan(deg_to_rad(21.)))
	var horizontal_fit:=.48/(tan(deg_to_rad(21.))*size.x/size.y)
	var fit_distance:=maxf(vertical_fit,horizontal_fit)
	if fit_distance>3.35: return {}
	var distance:=maxf(fit_distance,1.33)
	for angle: float in [.36,-.41,.59,-.57]:
		var eye: Vector3=focus+(facing+side*angle+Vector3.UP*.10).normalized()*distance
		var player_xz:=Vector2(game.player.global_position.x,game.player.global_position.z)
		var nearest:=Geometry2D.get_closest_point_to_segment(player_xz,Vector2(focus.x,focus.z),Vector2(eye.x,eye.z))
		if player_xz.distance_squared_to(nearest)<.085: continue
		var look: Vector3=(focus-eye).normalized()
		var up:=look.cross(Vector3.UP).normalized().cross(look)
		var aim:=focus-up*(1.-2.*screen_y)*distance*tan(deg_to_rad(21.))
		var safe_eye: Vector3=camera_rig._collide_camera(aim,eye)
		if safe_eye.distance_squared_to(eye)<.004:
			# Same composition through all three pages. The ordinary dialogue
			# renderer restores its own two-shot at the first untagged exchange.
			return {"subject_id":"rook_carters_sign_"+str(person.get_instance_id()),"look":aim,"eye":safe_eye,"fov":42.}
	return {}

static func get_sign(person: Node3D):
	var node:=person.find_child("RookShowsTheCartersSign",true,false)
	return node if is_instance_valid(node) and not node.is_queued_for_deletion() and node.get("retired")==false else null
