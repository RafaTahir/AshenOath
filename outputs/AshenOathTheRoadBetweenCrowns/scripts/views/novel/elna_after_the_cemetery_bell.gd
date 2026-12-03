extends Node

## The shipping Greyfen fight physically evacuates Elna. Only that real
## witness can recover on the path when the bell falls silent.
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Pose = preload("res://scripts/views/novel/elna_rests_her_hands.gd")
const ELNA_WORDS := "I wanted to leave a bell beside my husband."
const TOR_WORDS := "We’ll need to change how we do that."

var game: Node
var zone: Node3D
var elna: Node3D
var elna_pose: Pose
var tor_pose: Pose
var elapsed := 0.
var waiting := 0.
var next_look := 0.
var reply_at := -1.
var laugh_at := 4.4
var spoken := false
var answered := false
var noticed_laugh := false
var ended := false


static func evacuated(host: Node) -> Node3D:
	if not is_instance_valid(host) or host.current_zone_id != "greyfen" or not is_instance_valid(host.zone_root): return null
	var woman := Cast.registered_actor(host.zone_root,"widow_elna")
	if not is_instance_valid(woman) or not bool(woman.get_meta("bell_eater_evacuated",false)): return null
	return woman


static func after_silence(host: Node, woman: Node3D) -> void:
	if not is_instance_valid(woman) or not is_instance_valid(host.zone_root) or not host.zone_root.is_ancestor_of(woman): return
	if host.story_state.get_flag("bell_eater_defeated",false) != true or host.zone_root.has_node("AfterTheCemeteryBell"): return
	var scene := new()
	scene.name = "AfterTheCemeteryBell"
	scene.game=host
	scene.zone=host.zone_root
	scene.elna=woman
	host.zone_root.add_child(scene)


func _physics_process(delta: float) -> void:
	if ended: return
	if not is_instance_valid(game) or not is_instance_valid(zone) or game.zone_root!=zone or not is_instance_valid(elna) or not zone.is_ancestor_of(elna) or game.current_zone_id!="greyfen" or game.zone_transition_pending or not is_instance_valid(game.player) or game.player.health_component.dead:
		_finish()
		return
	if not is_instance_valid(elna_pose):
		if spoken or waiting>12. or not game.input_router.is_gameplay_context():
			_finish()
			return
		waiting += delta
		if waiting<next_look: return
		next_look = waiting+.20
		if game._story_has_active_combat() or elna.global_position.distance_squared_to(game.player.global_position)>90.25: return
		if not game.hud.ambient_subtitle_available(get_instance_id()) or not Presence.can_see(elna,game.player,9.5,true): return
		elna_pose = Pose.take(elna,true,_still()) as Pose
		if elna_pose == null: return
		return
	if not elna_pose.owns_body() or not game.input_router.is_gameplay_context() or game._story_has_active_combat() or elna.global_position.distance_squared_to(game.player.global_position)>144.:
		_finish()
		return
	elapsed += delta
	if not spoken and elapsed>=.88:
		spoken = true
		var words_end := elapsed+_line(elna,"widow_elna","Elna",ELNA_WORDS,3.05,0)
		reply_at = words_end+.20
		laugh_at = reply_at+.13
	if spoken and not answered and elapsed>=reply_at:
		answered = true
		# Tor usually stays at the forge. Let him answer only if his actual
		# day's route has brought him beside her with an unobstructed sightline.
		var smith := Cast.registered_actor(zone,"blacksmith_tor")
		if is_instance_valid(smith) and Presence.can_see(smith,elna,4.75,true) and Presence.can_see(smith,game.player,9.5,true):
			tor_pose = Pose.take(smith,false,_still()) as Pose
			if tor_pose != null:
				tor_pose.other = elna
				laugh_at = elapsed+_line(smith,"blacksmith_tor","Tor",TOR_WORDS,2.65,1)+.10
	if is_instance_valid(tor_pose):
		if not tor_pose.owns_body():
			tor_pose.retire()
			tor_pose = null
		else:
			tor_pose.t = elapsed-reply_at
			tor_pose.laugh_at = laugh_at-reply_at
	elna_pose.t = elapsed
	elna_pose.laugh_at = laugh_at
	if answered and not noticed_laugh and elapsed>=laugh_at+.15:
		noticed_laugh = true
		var words := "[Elna begins to laugh. Tor answers with a startled snort.]" if is_instance_valid(tor_pose) else "[Elna catches her breath and laughs.]"
		game.hud.show_ambient_subtitle(get_instance_id(),"",words,2.30)
	if noticed_laugh and elapsed>=laugh_at+2.48: _finish()


func _line(actor: Node3D, id: String, label: String, words: String, delay: float, turn: int) -> float:
	var duration := delay
	if is_instance_valid(game.audio):
		duration = maxf(duration,game.audio.play_nearby_speech(id,words,actor,"after_the_cemetery_bell",get_instance_id())+.18)
	if game.hud.show_ambient_subtitle(get_instance_id(),label,words,duration):
		game.hud.text_history.record(label,words,"speech","world:after_the_cemetery_bell:turn:%d" % turn)
	return duration


func _still() -> bool:
	var settings: Node = game.input_router.settings_manager
	return is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))


func _finish() -> void:
	if ended: return
	ended = true
	set_physics_process(false)
	_release()
	queue_free()


func _release() -> void:
	if is_instance_valid(elna_pose): elna_pose.retire()
	if is_instance_valid(tor_pose): tor_pose.retire()
	elna_pose=null
	tor_pose=null
	if is_instance_valid(game):
		if is_instance_valid(game.hud): game.hud.clear_ambient_subtitle(get_instance_id())
		if is_instance_valid(game.audio): game.audio.stop_world_reply(get_instance_id(),is_instance_valid(game.input_router) and game.input_router.is_gameplay_context())


func _exit_tree() -> void:
	if not ended:
		ended=true
		_release()
		queue_free()
