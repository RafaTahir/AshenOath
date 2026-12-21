extends RefCounted
## A repeatable, player-chosen look at Kael's hand in Mira's apothecary.
const Cast = preload("res://scripts/story_cast_profile.gd")
const FieldCast = preload("res://scripts/views/novel/field_cast.gd")
const Mark = preload("res://scripts/views/novel/field_actor_mark.gd")
const Palm = preload("res://scripts/views/novel/kael_uncovered_palm.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const Heat = preload("res://scripts/models/kael_oathfire_mark.gd")
const LAMP := "res://assets/narrative_props/greyfen/mira_examination_lamp.tscn"
const GLOVE := "res://assets/characters/kael_right_glove.res"
const ACTION := preload("res://scripts/models/novel_dialogue_page.gd").PALM_EXAMINATION_ACTION
const LABEL := "Show Mira your right palm"

var host: Node
var hand: Palm
var fresh := false
var reduced := false
var examined_by: FieldCast

static func offered(game: Node, area: Node3D) -> bool:
	return is_instance_valid(area) and game.current_zone_id=="greyfen" and game.story_state.get_flag("novel_done_mira_basin",false)==true \
		and area==Cast.registered_actor(game.zone_root,"mira") and area.is_visible_in_tree() \
		and Palm.available() and ResourceLoader.exists(LAMP,"PackedScene")

static func show_palm(layer: Node, game: Node, area: Node3D) -> void:
	if not is_instance_valid(layer) or not is_instance_valid(area) or not offered(game,area): return
	if game.player.global_position.distance_to(area.global_position)>3.6 or not layer.pending.is_empty(): return
	var scene := new()
	var shot := {"site_arrangement":scene,"subject":"node:KaelsUncoveredPalm","framing":"insert","include_player":true,
		"distance":.44,"elevation_degrees":47.,"seconds":4.0}
	preload("res://scripts/views/novel/cinematic_direction.gd").play_arrangement(layer,game,ACTION,area,shot,"At Mira’s lamp")

func bind_site(game: Node, area: Node3D, shot: Dictionary) -> bool:
	if not offered(game,area): return false
	var medic := area.find_child("CharacterAnimationDriver",true,false)
	if medic==null or not medic.is_valid() or medic.dead or medic.story_dialogue_active or medic.has_active_action(): return false
	host=game
	hand=Palm.new()
	if not hand.fit(game.player):
		hand.free()
		return false
	fresh=Heat.is_fresh(game.story_state,game.day_night)
	var settings: Node=game.input_router.settings_manager
	reduced=settings!=null and bool(settings.settings.get("reduced_motion",false))
	shot.axis=hand.lens
	shot.caption="Mira turns his wrist toward the lamp. Pale, uneven scars cross the heel of his hand."
	if fresh: shot.caption="Mira turns his wrist toward the lamp. The old, pale scars run above the fresh Oathfire burn."
	if fresh and not reduced: shot.caption="Kael draws his hand back, then lets Mira turn it. In the lamplight, pale scars run above the fresh burn."
	return true

func dress(stage: Node3D) -> void:
	var mark := Marker3D.new()
	mark.name="KaelsUncoveredPalm"
	stage.add_child(mark)
	mark.global_position=hand.contact-Vector3.UP*.016
	var board := (load(LAMP) as PackedScene).instantiate() as Node3D
	stage.add_child(board)
	var across := Vector3.UP.cross(hand.lens).normalized()
	var floor_at: float=host.player.global_position.y
	var feet := Vector3(hand.contact.x,floor_at,hand.contact.z)
	board.global_transform=Transform3D(Basis(across,Vector3.UP,hand.lens),feet+Vector3.UP*.80)
	if ResourceLoader.exists(GLOVE,"ArrayMesh"):
		var glove := MeshInstance3D.new()
		glove.mesh=load(GLOVE)
		glove.set_surface_override_material(0,hand.body.get_active_material(2))
		board.get_node("Glove").add_child(glove)
		glove.rotation.y=-.29
	hand.turn=1. if reduced else 0.
	hand.name="KaelAtTheLamp"
	hand.uncover(stage,fresh)
	var supported := _position_mira(stage,feet,across)
	if not reduced:
		var settle := stage.create_tween()
		settle.tween_interval(.35)
		if fresh and supported:
			# Mira leaves her palm open. He draws his fingers in first,
			# then rests the wrist back on her hand of his own accord.
			settle.tween_property(hand,"recoil",1.,.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			settle.tween_interval(.30)
			settle.tween_property(hand,"recoil",0.,.56).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		settle.tween_property(hand,"turn",1.,1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _position_mira(stage: Node3D, feet: Vector3, across: Vector3) -> bool:
	var place := Mark.new()
	place.identity="mira"
	place.role="mira_herbalist"
	place.pose="watch"
	stage.add_child(place)
	place.global_position=feet-hand.lens*.39-across*.10
	place.look_at(feet,Vector3.UP)
	examined_by=FieldCast.new()
	if not examined_by.take(host,stage,place,"mira","mira_herbalist"): return false
	stage.tree_exiting.connect(examined_by.release,CONNECT_ONE_SHOT)
	var support := SupportingHand.new()
	support.patient=hand
	support.rig=examined_by.driver.get_skeleton()
	support.arm=IK.bind_gripping_hand(support.rig,"r",1.)
	support.left_shoulder=support.rig.find_bone("upperarm_l")
	if support.arm.is_empty() or support.left_shoulder<0:
		support.free()
		return false
	support.name="MirasHandUnderHisWrist"
	support.rig.add_child(support)
	stage.tree_exiting.connect(support.finish,CONNECT_ONE_SHOT)
	return true

class SupportingHand extends SkeletonModifier3D:
	var patient: Palm
	var rig: Skeleton3D
	var arm: Dictionary
	var left_shoulder := -1
	func _process_modification() -> void:
		if not is_instance_valid(patient) or patient.is_queued_for_deletion(): return
		var wrist := patient.desired_wrist(patient.turn,patient.recoil*.17)
		var across := (IK.world(rig,arm.upper)-IK.world(rig,left_shoulder)).slide(Vector3.UP).normalized()
		var under := (Vector3.UP-patient.lens*.18).normalized()
		var fingers := (-across+patient.front*.22).slide(under).normalized()
		if fingers.is_zero_approx(): return
		var oriented := Basis(fingers.cross(under),fingers,under)*(arm.frame as Basis).inverse()
		var scale_at_hand := (rig.global_basis*rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
		var contact := wrist.origin-patient.front*.026-under*.030
		var goal := contact-oriented*(scale_at_hand*Vector3(arm.palm))
		IK.solve(rig,arm,goal,across,oriented,across*.50-Vector3.UP*.85,1.)
		IK.close_gripping_fingers(rig,arm,wrist.origin+patient.lens*.019,lerpf(.34,.07,patient.recoil))
	func finish() -> void:
		active=false
		queue_free()
