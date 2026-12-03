class_name DialogueRuntimeCoordinator
extends RefCounted

const StoryPerformance = preload("res://scripts/story_performance.gd")
const DialoguePage = preload("res://scripts/views/dialogue_page_performance.gd")
const MiraHands = preload("res://scripts/views/mira_salve_hands.gd")
const YardBuckle = preload("res://scripts/views/novel/neras_yard_buckle.gd")
const NessaCup = preload("res://scripts/views/novel/nessas_cold_cup.gd")
const NessaHands = preload("res://scripts/views/nessa_short_measure.gd")
const RookSign = preload("res://scripts/views/novel/rook_carters_sign.gd")
const RookWoods = preload("res://scripts/views/novel/rook_looks_to_wychwood.gd")
const RookLedger = preload("res://scripts/views/novel/rook_reaches_for_brams_ledger.gd")
const TomaBracken = preload("res://scripts/views/novel/toma_greets_bracken.gd")
const TomaLatch = preload("res://scripts/views/novel/toma_at_the_latch.gd")
const AnwenReport = preload("res://scripts/views/novel/anwen_hears_the_report.gd")
const AnwenFreight = preload("res://scripts/views/novel/anwen_shows_the_freight_bill.gd")
const AnwenThread = preload("res://scripts/views/novel/anwen_caught_thread.gd")
const ElnaEyeline = preload("res://scripts/views/novel/elna_meets_kaels_eyes.gd")
const NeraLine = preload("res://scripts/views/novel/nera_steadies_her_line.gd")
const NeraRecognition = preload("res://scripts/views/novel/nera_recognizes_kael.gd")
const SennAccount = preload("res://scripts/views/novel/senn_began_the_account.gd")
const SennWatch = preload("res://scripts/views/novel/senn_at_the_west_post.gd")
const EdricAdmission = preload("res://scripts/views/novel/edrics_admission.gd")
const HalvernYard = preload("res://scripts/views/novel/halvern_remembers_the_yard.gd")
const MerrowWarrant = preload("res://scripts/views/novel/merrow_at_the_warrant.gd")
const HartRoad = preload("res://scripts/views/novel/hart_on_the_road.gd")
const TorWireLesson = preload("res://scripts/views/novel/tor_at_the_wire.gd")
const PLAYER_SPEAKERS = DialoguePage.PLAYER_SPEAKERS

var _focus_actor: WeakRef
var _locked_actor: WeakRef
var _topic_generation: int = 0
var _topic_context: Dictionary = {}
var _turns: Array[Tween] = []
var _camera: WeakRef
var _page_actor: WeakRef
var _supporting_actors: Array[WeakRef] = []
var _salve: MiraHands
var _yard_buckle: YardBuckle
var _cold_cup: NessaCup
var _shortfall: NessaHands
var _carters_sign: RookSign
var _ledger_reaction: RookLedger
var _toma_greeting: TomaBracken
var _fold_gesture: TomaLatch
var _report_reaction: AnwenReport
var _woods_look: RookWoods
var _freight_bill: AnwenFreight
var _keeper_hand: AnwenThread
var _hearth_eyeline: ElnaEyeline
var _recognition: NeraRecognition
var _nera_line: NeraLine
var _senn_account: SennAccount
var _senn_watch: SennWatch
var _edric_admission: EdricAdmission
var _halvern_yard: HalvernYard
var _tor_wire: TorWireLesson
var _hart_road: HartRoad
var _merrow_warrant: MerrowWarrant

func get_focus_actor() -> Node3D:
	return _focus_actor.get_ref() as Node3D if _focus_actor != null else null

func get_page_actor() -> Node3D:
	var actor := _page_actor.get_ref() as Node3D if _page_actor != null else null
	return actor if is_instance_valid(actor) else get_focus_actor()

func stage(area: Node3D, player: Node3D, camera_rig: Node, _validate_position: Callable) -> void:
	release(player)
	if not is_instance_valid(player) or not is_instance_valid(area):
		return
	_camera = weakref(camera_rig) if is_instance_valid(camera_rig) else null
	_focus_actor = weakref(area)
	_set_player_pose(player, true)
	if area.find_child("CharacterAnimationDriver", true, false) != null:
		_locked_actor = weakref(area)
		_set_speaker_pose(area, true)
	_face_pair(area, player)
	# Preserve both people's positions. The camera owns close framing; starting
	# a conversation must never teleport Kael away from an approaching walker.
	player.set("velocity", Vector3.ZERO)
	_frame_camera(camera_rig, area)

func bind_topic_context(actor_id: String, zone_id: String) -> String:
	_invalidate_topic_context()
	var actor: Node3D = get_focus_actor()
	if actor_id == "" or zone_id == "" or not _topic_actor_available(actor, actor_id):
		return ""
	var context_id: String = "conversation:%d:%d" % [_topic_generation, actor.get_instance_id()]
	_topic_context = {"context_id": context_id, "actor_id": actor_id, "zone_id": zone_id}
	return context_id

func get_topic_context(context_id: String) -> Dictionary:
	if context_id == "" or str(_topic_context.get("context_id", "")) != context_id:
		return {}
	var actor: Node3D = get_focus_actor()
	if not _topic_actor_available(actor, str(_topic_context.get("actor_id", ""))):
		_invalidate_topic_context()
		return {}
	return _topic_context.duplicate(true)

func _topic_actor_available(actor: Node3D, actor_id: String) -> bool:
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_inside_tree() or not actor.is_visible_in_tree():
		return false
	if not actor.has_method("is_interaction_enabled") or not bool(actor.call("is_interaction_enabled")):
		return false
	return str(actor.get("interaction_id")) == actor_id and str(actor.get("interaction_type")) == "dialogue"

func _invalidate_topic_context() -> void:
	_topic_generation += 1
	_topic_context.clear()

func _supported_step(player: Node3D, candidate: Vector3) -> Variant:
	return DialoguePage.supported_step(player, candidate)

func refresh_page(player: Node3D, camera_rig: Node, page: Dictionary = {}, settings: Node = null) -> void:
	_release_merrow_warrant()
	_release_hart_road()
	_release_senn_account()
	_release_halvern_yard()
	var leaving_hands := is_instance_valid(_nera_line) or _has_hand_performance() or is_instance_valid(_hearth_eyeline) or is_instance_valid(_recognition) or is_instance_valid(_senn_watch)
	_release_recognition()
	_release_hearth_eyeline()
	_release_hands()
	var previous_actor := get_page_actor()
	var speaker_id := str(page.get("speaker_id", "")).to_lower()
	var actor := previous_actor if speaker_id in DialoguePage.PLAYER_SPEAKERS or speaker_id in ["narrator", ""] else get_focus_actor()
	var speaker := DialoguePage.visible_actor(page)
	if is_instance_valid(speaker):
		actor = speaker
		if actor != get_focus_actor() and not _supporting_actor_known(actor):
			_supporting_actors.append(weakref(actor))
			_set_speaker_pose(actor, true)
			StoryPerformance.begin(actor, player)
	_page_actor = weakref(actor) if is_instance_valid(actor) else null
	if not is_instance_valid(player) or not is_instance_valid(actor):
		_release_yard_buckle()
		_release_tor_wire()
		_release_edric_admission()
		_release_senn_watch()
		_release_carters_sign()
		_release_woods_look()
		_release_ledger_reaction()
		_release_fold_gesture()
		_release_toma_greeting()
		_release_keeper_hand()
		_release_report_reaction()
		_release_freight_bill()
		_release_cold_cup()
		return
	if actor != previous_actor:
		_face_pair(actor, player)
	var framing := str(page.get("performance", {}).get("framing", "speaker"))
	if leaving_hands and framing not in ["authored_close", "authored_two_shot"]:
		framing = "authored_two_shot"
	if page.get("topic_id") == "rook_carters_sign" and actor == get_focus_actor() and _topic_context.get("zone_id") == "greyfen" and _topic_context.get("actor_id") == "rook":
		_carters_sign = RookSign.apply_page(actor, settings, page, _carters_sign)
	else:
		_release_carters_sign()
	if page.get("topic_id") == RookLedger.TOPIC and actor == get_focus_actor() and _topic_context.get("zone_id") == "greyfen" and _topic_context.get("actor_id") == "rook":
		_ledger_reaction = RookLedger.apply_page(actor, settings, page, _ledger_reaction)
	else:
		_release_ledger_reaction()
	if page.has(RookWoods.TAG) and actor == get_focus_actor() and _topic_context.get("actor_id") == "rook":
		_woods_look = RookWoods.for_page(page,actor,settings,_woods_look)
		if is_instance_valid(_woods_look): framing = "authored_close"
	else:
		_release_woods_look()
	if page.has(TomaBracken.TAG) and actor == get_focus_actor():
		_toma_greeting = TomaBracken.for_page(actor, page, settings, _toma_greeting)
		if is_instance_valid(_toma_greeting): framing = "authored_two_shot"
	else:
		_release_toma_greeting()
	if page.get("topic_id") == TomaLatch.TOPIC and actor == get_focus_actor() and _topic_context.get("zone_id") == "greyfen" and _topic_context.get("actor_id") == "farmer_toma":
		_fold_gesture = TomaLatch.apply_page(actor, settings, page, _fold_gesture)
	else:
		_release_fold_gesture()
	if page.has(YardBuckle.TOPIC) and actor == get_focus_actor():
		_yard_buckle = YardBuckle.for_page(actor,page,settings,_yard_buckle)
	else:
		_release_yard_buckle()
	if page.has(NessaCup.TOPIC) and actor == get_focus_actor():
		_cold_cup = NessaCup.for_page(actor, page, settings, _cold_cup)
		if is_instance_valid(_cold_cup): framing = "authored_close"
	else:
		_release_cold_cup()
	if page.has(AnwenFreight.TAG) and actor == get_focus_actor():
		_freight_bill = AnwenFreight.for_page(page, actor, settings, _freight_bill)
		if is_instance_valid(_freight_bill): framing = "authored_close"
	else:
		_release_freight_bill()
	if page.has(AnwenReport.TAG) and actor == get_focus_actor():
		_report_reaction = AnwenReport.for_page(page, actor, player, settings, _report_reaction)
		if is_instance_valid(_report_reaction): framing = "authored_close"
	else:
		_release_report_reaction()
	if page.get("topic_id") == "anwen_caught_thread" and actor == get_focus_actor() and _topic_context.get("zone_id") == "greyfen" and _topic_context.get("actor_id") == "sister_anwen":
		_keeper_hand = AnwenThread.apply_page(actor, settings, page, _keeper_hand)
	else:
		_release_keeper_hand()
	if actor == get_focus_actor() and _topic_context.get("zone_id") == "greyfen" and _topic_context.get("actor_id") == "mira" and MiraHands.matches(page):
		var hands := MiraHands.new()
		if hands.begin(actor, settings):
			_salve = hands
			framing = "authored_close"
		else:
			hands.free()
	elif actor == speaker and speaker_id == "saga_nessa" and page.get("nessa_short_measure", false):
		var count := NessaHands.new()
		if count.begin(actor, settings):
			_shortfall = count
			framing = "authored_close"
		else:
			count.free()
	if page.get("scene_id") == ElnaEyeline.SCENE:
		_hearth_eyeline = ElnaEyeline.for_page(page, _topic_context, get_focus_actor(), speaker, player, settings)
		if is_instance_valid(_hearth_eyeline): framing = "authored_close"
	if page.has(NeraRecognition.TAG) and actor == get_focus_actor():
		page.erase("dialogue_insert")
		_recognition = NeraRecognition.for_page(page, actor, player, settings)
		if is_instance_valid(_recognition): framing = "authored_close"
	if page.has("nera_lift_line") and actor == get_focus_actor() and actor == speaker:
		var host := (page.nera_lift_line as WeakRef).get_ref() as Node
		if is_instance_valid(host) and is_instance_valid(host.zone_root) and host.zone_root.is_ancestor_of(actor):
			_nera_line = NeraLine.begin(actor, settings)
			if is_instance_valid(_nera_line):
				page["dialogue_insert"] = _nera_line.compose.bind(host, bool(page.get("nera_mended_sleeve",false)))
				framing = "authored_close"
	if page.has(SennWatch.TAG) and actor == get_focus_actor():
		_senn_watch = SennWatch.for_page(page, actor, player, settings, _senn_watch)
		if is_instance_valid(_senn_watch): framing = "authored_close"
	else:
		_release_senn_watch()
	if page.has(SennAccount.TAG) and actor == get_focus_actor():
		_senn_account = SennAccount.for_page(page, actor, settings)
	if page.has(EdricAdmission.TAG) and actor == get_focus_actor():
		_edric_admission = EdricAdmission.for_page(page, actor, settings, _edric_admission)
	else:
		_release_edric_admission()
	if page.has(TorWireLesson.TAG) and actor == get_focus_actor():
		_tor_wire = TorWireLesson.for_page(page, actor, settings, _tor_wire)
	else:
		_release_tor_wire()
	if page.has(MerrowWarrant.TAG) and actor == get_focus_actor():
		_merrow_warrant = MerrowWarrant.for_page(page, actor, settings)
	if page.has(HartRoad.TAG) and actor == get_focus_actor():
		_hart_road = HartRoad.for_page(page, actor, settings)
	if page.has(HalvernYard.TAG) and actor == get_focus_actor():
		_halvern_yard = HalvernYard.for_page(page, actor, settings)
	var insert: Callable = page.get("dialogue_insert", Callable())
	if insert.is_valid() and is_instance_valid(camera_rig) and camera_rig.has_method("frame_dialogue_insert") and camera_rig.frame_dialogue_insert(actor, insert): return
	if camera_rig != null and camera_rig.has_method("frame_dialogue_beat"):
		camera_rig.call("frame_dialogue_beat", actor, str(page.get("speaker_id", "")), framing)
	else:
		_frame_camera(camera_rig, actor)

func present_page(player: Node3D, page: Dictionary, audio: Node) -> void:
	var holds_detail := is_instance_valid(_yard_buckle) or is_instance_valid(_freight_bill) or is_instance_valid(_cold_cup) or is_instance_valid(_nera_line) or is_instance_valid(_tor_wire) or (is_instance_valid(_merrow_warrant) and is_instance_valid(_merrow_warrant.fingers))
	if holds_detail or (is_instance_valid(_halvern_yard) and is_instance_valid(_halvern_yard.gesture)) or (is_instance_valid(_senn_account) and is_instance_valid(_senn_account.gesture)):
		page = page.duplicate(true)
		page.performance.gesture = ""
		page.performance.erase("body_gesture")
	if is_instance_valid(_edric_admission) and page.get("speaker_id") == "edric":
		page = page.duplicate(true)
		page.performance.gesture = ""
		page.performance.emotion = "neutral"
		page.performance.erase("body_gesture")
	if _has_hand_performance() or is_instance_valid(_hearth_eyeline):
		page = page.duplicate(true)
		page.performance.gesture = ""
		if is_instance_valid(_hearth_eyeline): page.performance.emotion = "resolute" if _hearth_eyeline.reduced else "neutral"
	DialoguePage.present(player, get_focus_actor(), get_page_actor(), _supporting_actors, page, audio)

func _has_hand_performance() -> bool:
	return is_instance_valid(_salve) or is_instance_valid(_shortfall) or is_instance_valid(_carters_sign) or is_instance_valid(_fold_gesture) or is_instance_valid(_keeper_hand) or is_instance_valid(_ledger_reaction)

func _release_recognition() -> void:
	if is_instance_valid(_recognition): _recognition.retire()
	_recognition = null

func _release_senn_account() -> void:
	if is_instance_valid(_senn_account): _senn_account.retire()
	_senn_account = null

func _release_senn_watch() -> void:
	if is_instance_valid(_senn_watch): _senn_watch.retire()
	_senn_watch = null

func _release_merrow_warrant() -> void:
	if is_instance_valid(_merrow_warrant): _merrow_warrant.retire()
	_merrow_warrant = null

func _release_hart_road() -> void:
	if is_instance_valid(_hart_road): _hart_road.retire()
	_hart_road = null

func _release_tor_wire() -> void:
	if is_instance_valid(_tor_wire): _tor_wire.retire()
	_tor_wire = null

func _release_edric_admission() -> void:
	if is_instance_valid(_edric_admission): _edric_admission.retire()
	_edric_admission = null

func _release_halvern_yard() -> void:
	if is_instance_valid(_halvern_yard): _halvern_yard.retire()
	_halvern_yard = null

func _release_hearth_eyeline() -> void:
	if is_instance_valid(_hearth_eyeline): _hearth_eyeline.retire()
	_hearth_eyeline = null

func _release_ledger_reaction() -> void:
	if is_instance_valid(_ledger_reaction): _ledger_reaction.retire()
	_ledger_reaction = null

func _release_yard_buckle() -> void:
	if is_instance_valid(_yard_buckle): _yard_buckle.retire()
	_yard_buckle = null

func _release_cold_cup() -> void:
	if is_instance_valid(_cold_cup): _cold_cup.retire()
	_cold_cup = null

func _release_report_reaction() -> void:
	if is_instance_valid(_report_reaction): _report_reaction.retire()
	_report_reaction = null

func _release_freight_bill() -> void:
	if is_instance_valid(_freight_bill): _freight_bill.retire()
	_freight_bill = null

func _release_keeper_hand() -> void:
	if is_instance_valid(_keeper_hand): _keeper_hand.retire()
	_keeper_hand = null

func _release_toma_greeting() -> void:
	if is_instance_valid(_toma_greeting): _toma_greeting.retire()
	_toma_greeting = null

func _release_fold_gesture() -> void:
	if is_instance_valid(_fold_gesture): _fold_gesture.retire()
	_fold_gesture = null

func _release_hands() -> void:
	if is_instance_valid(_nera_line): _nera_line.retire()
	_nera_line = null
	if is_instance_valid(_salve): _salve.retire()
	if is_instance_valid(_shortfall): _shortfall.retire()
	_salve = null
	_shortfall = null

func _release_carters_sign() -> void:
	if is_instance_valid(_carters_sign): _carters_sign.retire()
	_carters_sign = null

func _release_woods_look() -> void:
	if is_instance_valid(_woods_look): _woods_look.retire()
	_woods_look = null

func face_actor(actor: Node3D, player: Node3D) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(player):
		return
	var to_player := player.global_position - actor.global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.01:
		actor.global_rotation.y = atan2(-to_player.x, -to_player.z) + (PI if bool(actor.get_meta("source_forward_positive_z", false)) else 0.0)

func release(player: Node3D) -> void:
	_release_yard_buckle()
	_release_woods_look()
	_release_freight_bill()
	_release_toma_greeting()
	_release_cold_cup()
	_release_report_reaction()
	_release_merrow_warrant()
	_release_hart_road()
	_release_senn_account()
	_release_tor_wire()
	_release_halvern_yard()
	_release_edric_admission()
	_release_senn_watch()
	_release_recognition()
	_release_hearth_eyeline()
	_release_hands()
	_release_carters_sign()
	_release_ledger_reaction()
	_release_fold_gesture()
	_release_keeper_hand()
	for ref: WeakRef in _supporting_actors:
		var supporting: Node3D = ref.get_ref() as Node3D
		if is_instance_valid(supporting):
			StoryPerformance.finish_actor(supporting)
			_set_speaker_pose(supporting, false)
	_supporting_actors.clear()
	_page_actor = null
	var camera: Node = _camera.get_ref() if _camera != null else null
	if is_instance_valid(camera) and camera.has_method("release_dialogue_frame"):
		camera.release_dialogue_frame()
	_camera = null
	for turn: Tween in _turns:
		if turn != null and turn.is_valid(): turn.kill()
	_turns.clear()
	StoryPerformance.finish_actor(get_focus_actor())
	StoryPerformance.finish_actor(player)
	_invalidate_topic_context()
	_focus_actor = null
	_set_player_pose(player, false)
	var actor := _locked_actor.get_ref() as Node3D if _locked_actor != null else null
	if is_instance_valid(actor):
		_set_speaker_pose(actor, false)
	_locked_actor = null

func _supporting_actor_known(actor: Node3D) -> bool:
	for ref: WeakRef in _supporting_actors:
		if ref.get_ref() == actor:
			return true
	return false

func _face_pair(actor: Node3D, player: Node3D) -> void:
	for turn: Tween in _turns:
		if turn != null and turn.is_valid(): turn.kill()
	_turns.clear()
	_turn_toward(player, actor.global_position)
	if actor.find_child("CharacterAnimationDriver", true, false) != null:
		_turn_toward(actor, player.global_position)

func _turn_toward(body: Node3D, point: Vector3) -> void:
	var offset := point - body.global_position
	offset.y = 0.0
	if offset.length_squared() < 0.01: return
	var yaw := atan2(-offset.x, -offset.z)
	# Direct imported NPCs advertise their convention, as NpcAmbient does.
	if bool(body.get_meta("source_forward_positive_z", false)):
		yaw += PI
	var difference := wrapf(yaw - body.global_rotation.y, -PI, PI)
	var turn := body.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	turn.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_property(body, "global_rotation:y", body.global_rotation.y + difference, clampf(absf(difference) / 2.8, 0.18, 0.65))
	_turns.append(turn)

func _frame_camera(camera_rig: Node, actor: Node3D) -> void:
	if is_instance_valid(camera_rig) and camera_rig.has_method("frame_dialogue_target"):
		camera_rig.frame_dialogue_target(actor)

func _set_player_pose(player: Node3D, active: bool) -> void:
	if not is_instance_valid(player):
		return
	var driver = player.get("animation_driver")
	if is_instance_valid(driver) and driver.has_method("set_dialogue_pose"):
		driver.set_dialogue_pose(active)

func _set_speaker_pose(actor: Node3D, active: bool) -> void:
	actor.set_meta("dialogue_facing_lock", active)
	var driver := actor.find_child("CharacterAnimationDriver", true, false)
	if active and driver != null and driver.has_method("set_working"):
		actor.set_meta("conversation_previous_work", str(driver.get("presentation_state")) == "work")
		driver.set_working(false)
	if driver != null and driver.has_method("set_dialogue_pose"):
		driver.set_dialogue_pose(active)
	if not active and driver != null and bool(actor.get_meta("conversation_previous_work", false)):
		driver.set_working(true)
	if not active: actor.remove_meta("conversation_previous_work")
