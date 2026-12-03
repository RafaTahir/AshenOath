extends SkeletonModifier3D

## One share stays on Kael's actual finger until the torn end meets the lip.
## Bracken can hold it there; only the existing inventory owner starts a bite.
const ART := "res://assets/companions/brackens_travel_crust.res"
var companion: CharacterBody3D
var game: Node
var rig: Skeleton3D
var jaw := -1
var head := -1
var native_jaw := Transform3D.IDENTITY
var fit := {}
var target: Marker3D
var bread: MeshInstance3D
var grip := Vector3.ZERO
var secured := false
var committed := false
var ended := false
var age := 0.
var last_frame := -1

static func begin(body: CharacterBody3D) -> Node:
	if not is_instance_valid(body.visual) or not body.adopted or body.care_kind != "feed" or not body.care_started: return null
	var mesh := body.visual.find_child("M13_CompiledPrivateBody", true, false) as MeshInstance3D
	if mesh == null or mesh.skin == null or not ResourceLoader.exists(ART, "ArrayMesh"): return null
	var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	if skeleton == null: return null
	var original := load(ART) as ArrayMesh
	if original == null or not original.has_meta("lip"): return null
	var view := new()
	view.companion = body
	view.game = body.game
	view.rig = skeleton
	view.head = skeleton.find_bone(&"Head")
	view.jaw = skeleton.find_bone(&"Jaw")
	for key: StringName in original.get_meta("lip"):
		var joint := skeleton.find_bone(key)
		if joint < 0: view.free(); return null
		view.fit[joint] = original.get_meta("lip")[key]
	var has_bind := false
	for i in mesh.skin.get_bind_count():
		if mesh.skin.get_bind_name(i) == &"Jaw" or (mesh.skin.get_bind_name(i) == &"" and mesh.skin.get_bind_bone(i) == view.jaw):
			view.native_jaw = mesh.skin.get_bind_pose(i)
			has_bind = true
			break
	if not has_bind or view.fit.is_empty() or view.head<0 or view.jaw<0: view.free(); return null
	view.name = "BrackenTakesTheCrust"
	skeleton.add_child(view)
	view.grip = original.get_meta("grip")
	view.target = Marker3D.new()
	view.target.name = "FingerUnderTheCrust"
	view.add_child(view.target)
	view.bread = MeshInstance3D.new()
	view.bread.name = "TheOfferedCrust"
	view.bread.mesh = original
	view.bread.layers = mesh.layers
	view.bread.hide()
	view.add_child(view.bread)
	view._seat_target()
	return view

func _lip_pose() -> Transform3D:
	var p := Vector3.ZERO
	for joint: int in fit:
		var row: Dictionary = fit[joint]
		p += (rig.get_bone_global_pose(joint)*Vector3(row.offset))*float(row.weight)
	var frame := rig.global_transform*rig.get_bone_global_pose(jaw)*native_jaw
	var outward := frame.basis.z.normalized()
	var up := Vector3.UP.slide(outward).normalized()
	return Transform3D(Basis(up.cross(outward).normalized(),up,outward),rig.to_global(p))

func _seat_target() -> Transform3D:
	var lip := _lip_pose()
	target.global_transform = Transform3D(lip.basis,lip*grip)
	return lip

func accept_serving() -> void:
	if ended: return
	committed = true
	age = 0.
	# Unreachable stances retain the game's ordinary completed feeding.
	# Only a morsel that physically met the lips travels with the mouth.
	if not secured: bread.hide()

func _process_modification() -> void:
	if ended: return
	if not _available(): retire(); return
	var settings: Node = game.input_router.settings_manager
	var still: bool = settings != null and settings.settings.get("reduced_motion",false)
	var t := clampf(float(companion.care_elapsed)/maxf(.05,float(companion.care_duration)),0.,1.)
	var jaw_angle := 0.
	var head_angle := 0.
	if committed:
		if last_frame != Engine.get_process_frames():
			last_frame = Engine.get_process_frames()
			age += get_process_delta_time()
		if age >= 1.18: retire(); return
		if not still:
			# One distinct bite followed by a smaller closing movement.
			jaw_angle = .16*sin(PI*clampf(age/.49,0.,1.)) + .086*sin(PI*clampf((age-.52)/.39,0.,1.))
			head_angle = .035*sin(PI*clampf(age/.93,0.,1.))
	else:
		var invite := smoothstep(.10,.44,t)
		head_angle = .055*invite if still else .105*invite-.031*smoothstep(.50,.78,t)
		jaw_angle = .033*invite if still else .10*invite-.057*smoothstep(.53,.75,t)
	_turn(head,head_angle)
	_turn(jaw,jaw_angle)
	var lip := _seat_target()
	if committed:
		if secured:
			var swallow := 0. if still else smoothstep(.16,.76,age)
			var deep := lip.basis.z*(.061*swallow)
			var length := 1.-.36*swallow
			bread.global_transform = Transform3D(lip.basis*Basis.from_scale(Vector3(1.,1.,length)),lip.origin-deep)
			bread.visible = age < (.56 if still else .8)
		return
	if secured:
		bread.global_transform = lip
		return
	var hand: Node = game.player.player_equipment_pose_view.bracken_hand
	if not is_instance_valid(hand) or hand.is_queued_for_deletion():
		bread.hide()
		return
	var pad: Vector3 = hand.contact_point()
	if not pad.is_finite(): bread.hide(); return
	var hand_basis: Basis = hand.crust_basis()
	var offered := hand_basis.slerp(lip.basis, smoothstep(.10,.43,t)).orthonormalized()
	var supported := Transform3D(offered,pad-offered*grip)
	bread.global_transform = supported
	bread.show()
	if t>.42 and t<.81 and hand.at_contact() and supported.origin.distance_squared_to(lip.origin)<.00020:
		secured = true
		bread.global_transform = lip

func _turn(joint: int, pitch: float) -> void:
	if is_zero_approx(pitch): return
	var frame := (rig.global_basis*rig.get_bone_global_pose(joint).basis).orthonormalized()
	var right := frame.inverse()*(-companion.global_basis.x.normalized())
	var local := rig.get_bone_pose_rotation(joint)
	rig.set_bone_pose_rotation(joint,(local*Quaternion(right,pitch)).normalized())

func _available() -> bool:
	if not is_instance_valid(companion) or not companion.is_visible_in_tree() or not companion.adopted or companion.placement_pending or companion.sheltering: return false
	if not is_instance_valid(game) or game.zone_root!=companion.get_parent() or game.zone_transition_pending or not game.game_started: return false
	if not is_instance_valid(game.player) or not game.player.can_control or not game.input_router.is_gameplay_context() or not companion.threats.is_empty(): return false
	if not committed: return companion.care_started and companion.care_kind=="feed"
	return companion.care_kind=="" and not game.player.equipment_loadout.is_drawn() and not companion.trial_direction.is_finite() and companion.scent_remaining<=0. and not game._story_has_active_combat()

func retire() -> void:
	if ended: return
	ended = true
	active = false
	if is_instance_valid(bread): bread.hide()
	queue_free()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_inside_tree(): retire()
