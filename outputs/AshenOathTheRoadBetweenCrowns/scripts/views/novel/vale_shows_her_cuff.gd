extends RefCounted

## The Record Hall owns Vale and her clothes. This borrows one idle arm for
## the existing visit, and can show the same surviving fold when Kael returns.
const Cuff = preload("res://scripts/views/vale_torn_cuff.gd")
const Ink = preload("res://scripts/views/vale_archive_ink.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const Shot = preload("res://scripts/views/novel/cinematic_shot.gd")
const HandFit = preload("res://scripts/views/mira_hand_fit.gd")
const ACTION := preload("res://scripts/models/novel_dialogue_page.gd").VALE_CUFF_ACTION
const LABEL := "Look at Vale’s turned cuff"
const VALE := "vargan_record_keeper"

var moment := ""
var answer := ""
var keeper: Node3D
var cuff: Marker3D
var move: SleeveTurn
var focus := Vector3.ZERO
var portrait := {}
var direction: Node
var still := false

static func _known(state: Node) -> bool:
	return state.get_flag("novel_vale_splinter", "") in ["asked","light"] \
		and (state.get_flag("novel_done_vale_splinter", false) or int(state.get_flag("novel_step_vale_splinter",0)) >= 1)

static func _real_keeper(game: Node, site: Node3D) -> bool:
	return is_instance_valid(game) and game.current_zone_id == "record_hall" and is_instance_valid(game.zone_root) \
		and is_instance_valid(site) and not site.is_queued_for_deletion() and site.is_visible_in_tree() \
		and site == Cast.registered_actor(game.zone_root, VALE) and site.get("interaction_id") == VALE

static func can_revisit(game: Node, site: Node3D) -> bool:
	if not _real_keeper(game,site) or not _known(game.story_state) or not is_instance_valid(game.player): return false
	if not site.is_interaction_enabled() or site.global_position.distance_squared_to(game.player.global_position) > 3.6*3.6: return false
	# Use the current garment. A later court visit may lack the old cheek
	# stain; neither the dialogue invitation nor the wrist view needs it.
	return is_instance_valid(Cuff.project(site, game.story_state))

static func revisit(layer: Node, game: Node, site: Node3D) -> void:
	if not can_revisit(game,site) or not game.input_router.is_gameplay_context() or game.get_tree().paused: return
	if not is_instance_valid(layer) or not layer.pending.is_empty() or game._story_has_active_combat(): return
	var entry := passage(game.story_state, "revisit")
	if not entry.is_empty() and not Direction.play_landmark_sequence(layer,game,ACTION,0,site,entry.shots,""):
		game.hud.toast("Vale’s cuff is turned back. The torn edge still shows.",4.)

static func passage(state: Node, phase: String) -> Dictionary:
	if not is_instance_valid(state) or state.get_flag("novel_edition",0) != 1: return {}
	var decision := str(state.get_flag("novel_vale_splinter",""))
	if phase == "before":
		if decision != "" or state.get_flag("novel_done_vale_splinter",false) or int(state.get_flag("novel_step_vale_splinter",0)) != 0: return {}
	elif phase not in ["after","revisit"] or not _known(state): return {}
	elif phase == "after" and int(state.get_flag("novel_step_vale_splinter",0)) != 1: return {}
	var visit := new()
	visit.moment = phase
	visit.answer = decision
	var words := "Vale shows Kael the tear in her dark cuff. They had to move half the shelves."
	if phase == "after":
		words = "“Now,” Vale says. The split still shows in her turned cuff." if decision == "asked" else "In the light, the torn edge still shows inside Vale’s turned cuff."
	elif phase == "revisit":
		words = "The dark cloth is turned back. The torn edge still shows inside the fold."
	return {"shots":[{"site_arrangement":visit, "subject":"node:ValesSleeveFocus", "framing":"insert",
		"include_player":false, "target_height":0., "seconds":3.1 if phase == "before" else 3.55, "caption":words}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if not _real_keeper(game,site) or Presence.has_protected_owner(site) or site.has_meta("cast_social_owner"): return false
	var animation := site.find_child("CharacterAnimationDriver",true,false)
	if animation == null or not animation.is_valid() or animation.dead or animation.distance_suspended or animation.story_dialogue_active or animation.has_active_action(): return false
	cuff = Cuff.project(site,game.story_state)
	if not is_instance_valid(cuff):
		# Preserve the previous, genuine “Now” reaction if the optional
		# garment is unavailable. The other outcomes keep their normal text.
		if moment != "after" or answer != "asked": return false
		shot.subject = "actor:" + VALE
		shot.framing = "reaction"
		shot.distance = 1.46
		shot.gesture = "nod"
		shot.caption = "“Now,” Vale says."
		return Shot.prepare_speaker_reaction(game.zone_root,site,shot)
	var rig := animation.get_skeleton() as Skeleton3D
	if rig == null or not site.is_ancestor_of(cuff): return false
	var front: Vector3 = animation.get_visible_forward().slide(Vector3.UP).normalized()
	var outside := cuff.global_basis.z.normalized()
	var axis := (outside.slide(Vector3.UP) + front*.15).normalized()
	if axis.is_zero_approx(): axis = front
	if axis.is_zero_approx(): return false
	var elevation := clampf(rad_to_deg(asin(clampf(outside.y,-1.,1.))),-18.,40.)
	# This real wrist is the whole subject; nearby tools retain their hands.
	move = SleeveTurn.new()
	if not move.prepare(animation,cuff,axis):
		move.free()
		move = null
	if not Presence.claim(site,"work",get_instance_id()):
		if move != null: move.free()
		return false
	keeper = site
	var settings: Node = game.input_router.settings_manager
	still = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	focus = cuff.global_position + (move.shift*.48 if move != null else Vector3.ZERO)
	shot.axis = axis
	shot.elevation_degrees = maxf(0., elevation)
	shot.distance = .31 if move != null else .29
	var ink := Ink.marker(site) as Marker3D
	if moment != "before":
		if not still and (is_instance_valid(ink) or (moment == "after" and answer == "asked")):
			portrait = _portrait(site,rig,ink,front)
		elif still and is_instance_valid(ink) and moment != "revisit":
			# A single still can hold both actual marks when the side of the
			# sleeve and the marked cheek face the same way. The optional
			# later look always returns close to the cuff for a detailed view.
			var cheek_normal := ink.global_basis.z.normalized()
			var same_side := (outside*.57 + cheek_normal*.43 + front*.12).slide(Vector3.UP).normalized()
			var delta := ink.global_position-focus
			var screen := game.get_viewport().get_visible_rect().size
			var aspect := maxf(.1,screen.x/maxf(1.,screen.y))
			var half_fov := tan(deg_to_rad(18.5))
			var height := (absf(delta.y)*.55+.075)/(half_fov*.77)
			var width := (absf(delta.dot(same_side.cross(Vector3.UP)))*.55+.07)/(half_fov*aspect)
			var distance := maxf(.44,maxf(height,width))
			if same_side.dot(outside) > .21 and same_side.dot(cheek_normal) > .22 and distance <= 1.8:
				focus = focus.lerp(ink.global_position,.47)
				shot.axis = same_side
				shot.distance = distance / (minf(1.7,1./aspect) if aspect < 1. else 1.)
				shot.elevation_degrees = 7.
				shot.caption += " Ink marks her cheek."
	return true

func _portrait(site: Node3D, rig: Skeleton3D, ink: Marker3D, front: Vector3) -> Dictionary:
	var eye := rig.find_bone("Face_Eye_L")
	if eye < 0: eye = rig.find_bone("Head")
	if eye < 0: return {}
	var point := rig.to_global(rig.get_bone_global_pose(eye).origin)
	var axis := front
	var caption := ""
	if is_instance_valid(ink):
		point = ink.global_position.lerp(point,.29)
		axis = (ink.global_basis.z.slide(Vector3.UP).normalized()+front*.43).normalized()
		caption = "Ink marks Vale’s cheek."
	var framing := {"subject":"actor:"+VALE,"framing":"reaction","include_player":false,"distance":.68,
		"target_height":point.y-site.global_position.y,"axis":axis,"seconds":2.25,"caption":caption}
	if moment == "after" and answer == "asked":
		framing.gesture = "nod"
	elif is_instance_valid(ink):
		framing.subject = "part:"+str(site.get_path_to(ink))
		framing.target_height = 0.
		framing.framing = "insert"
		framing.elevation_degrees = 3.
		framing.distance = .56
	return framing

func followup_shots() -> Array:
	return [] if portrait.is_empty() else [portrait]

func dress(stage: Node3D) -> void:
	if not is_instance_valid(keeper): return
	direction = stage.get_parent()
	stage.tree_exiting.connect(_release,CONNECT_ONE_SHOT)
	keeper.tree_exiting.connect(_interrupt,CONNECT_ONE_SHOT)
	keeper.visibility_changed.connect(_visible)
	cuff.visibility_changed.connect(_visible)
	keeper.set_meta("cast_work_cancel", _interrupt)
	var mark := Marker3D.new()
	mark.name = "ValesSleeveFocus"
	stage.add_child(mark)
	mark.global_position = focus
	if move != null:
		move.name = "ValeShowsTheSplitSeam"
		move.portion = .83 if still else .10
		move.rig.add_child(move)
		if not still:
			var clock := stage.create_tween()
			clock.tween_interval(.10)
			clock.tween_method(move.set_portion,.10,.95,.82).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			clock.tween_interval(.78)
			clock.tween_method(move.set_portion,.95,.63,.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _visible() -> void:
	if not is_instance_valid(cuff) or not cuff.is_visible_in_tree() or not is_instance_valid(keeper) or not keeper.is_visible_in_tree(): _interrupt()

func _interrupt() -> void:
	if is_instance_valid(direction) and not direction.is_queued_for_deletion(): direction.skip()

func _release() -> void:
	if is_instance_valid(move):
		move.active = false
		move.queue_free()
	if is_instance_valid(keeper):
		if keeper.visibility_changed.is_connected(_visible): keeper.visibility_changed.disconnect(_visible)
		if keeper.tree_exiting.is_connected(_interrupt): keeper.tree_exiting.disconnect(_interrupt)
		Presence.release(keeper,"work",get_instance_id())
	if is_instance_valid(cuff) and cuff.visibility_changed.is_connected(_visible): cuff.visibility_changed.disconnect(_visible)
	direction = null

class SleeveTurn extends HandFit:
	var arm: Dictionary
	var marker: Marker3D
	var shift := Vector3.ZERO
	var angle := 0.
	var portion := 0.

	func prepare(anim: Node, cuff_mark: Marker3D, outward: Vector3) -> bool:
		if not fit(anim): return false
		marker = cuff_mark
		var shortest := INF
		for candidate: Dictionary in arms:
			var wrist := IK.world(rig, int(candidate.hand))
			var elbow := IK.world(rig, int(candidate.lower))
			var closest := Geometry3D.get_closest_point_to_segment(marker.global_position,elbow,wrist)
			var dist := closest.distance_squared_to(marker.global_position)
			if dist < shortest:
				arm = candidate
				shortest = dist
		if arm.is_empty() or shortest > .14*.14 or has_tool(): return false
		var forearm := IK.world(rig,int(arm.lower)).direction_to(IK.world(rig,int(arm.hand)))
		var face_out := marker.global_basis.z.slide(forearm).normalized()
		var toward := (outward+Vector3.UP*.38+forward*.25).slide(forearm).normalized()
		if not face_out.is_zero_approx() and not toward.is_zero_approx(): angle = clampf(face_out.signed_angle_to(toward,forearm),-.20,.20)
		shift = Vector3.UP*.063+forward*.024+across*float(arm.side)*.012
		return true

	func has_tool() -> bool:
		var bone_name := rig.get_bone_name(int(arm.hand))
		for child in rig.get_children():
			var socket := child as BoneAttachment3D
			if socket == null or (socket.bone_name != bone_name and socket.bone_idx != int(arm.hand)): continue
			for visual in socket.find_children("*","GeometryInstance3D",true,false):
				if visual.is_visible_in_tree() and visual.layers != 0: return true
		return false

	func set_portion(value: float) -> void:
		portion = value

	func _process_modification() -> void:
		if not is_instance_valid(marker) or not marker.is_visible_in_tree() or not is_instance_valid(driver) or driver.dead or driver.story_dialogue_active or has_tool(): return
		var wrist := IK.world(rig,int(arm.hand))
		var shoulder := IK.world(rig,int(arm.upper))
		var elbow := IK.world(rig,int(arm.lower))
		var pole := elbow-shoulder+across*float(arm.side)*.027
		IK.solve(rig,arm,wrist+shift*portion,across,null,pole,1.)
		var direction_to_hand := IK.world(rig,int(arm.lower)).direction_to(IK.world(rig,int(arm.hand)))
		if direction_to_hand.is_zero_approx() or absf(angle) < .0001: return
		var parent := rig.get_bone_parent(int(arm.lower))
		var basis := (rig.global_basis*rig.get_bone_global_pose(parent).basis).orthonormalized()
		var turn := Quaternion((basis.inverse()*direction_to_hand).normalized(),angle*portion)
		rig.set_bone_pose_rotation(int(arm.lower),turn*rig.get_bone_pose_rotation(int(arm.lower)))
