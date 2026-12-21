extends Node

const Rain = preload("res://scripts/views/white_hart_rain.gd")
const Bow = preload("res://scripts/views/hart_hears_the_glade.gd")
const Frame = preload("res://scripts/views/dialogue_detail_frame.gd")
const TAG := preload("res://scripts/models/novel_dialogue_page.gd").HART_ROAD_TAG
const TOPIC := "hart_still_hears"
const BEAT := "hart.recollects"
const LENGTH := 3.2

var game: Node
var area: Node3D
var deer: Node3D
var tine: Marker3D
var muzzle: Marker3D
var pose: Node
var invitation := false
var elapsed := 0.0
var dropped := false
var bowed := false
var reduced := false

static func witness(game_host: Node, speaker: Node3D) -> Node3D:
	if not is_instance_valid(game_host) or game_host.current_zone_id != "hart_glade" or not is_instance_valid(speaker): return null
	if speaker.get("interaction_id") != "white_hart" or not game_host.zone_root.is_ancestor_of(speaker): return null
	if str(game_host.story_state.get_flag("final_covenant", "")) != "" or bool(game_host.story_state.get_flag("final_choice_completed", false)): return null
	var display := game_host.zone_root.get_node_or_null("WhiteHartWitnessDisplay") as Node3D
	if display == null or not display.is_visible_in_tree() or display.global_position.distance_squared_to(speaker.global_position) > 4.0: return null
	return display

static func bind_page(host: Node, speaker: Node3D, page: Dictionary, ask: bool) -> void:
	if witness(host, speaker) == null: return
	page[TAG] = weakref(host)
	page["hart_offers_road"] = ask
	page["speaker_actor_id"] = speaker.get_instance_id()

static func bind_conversation(host: Node, speaker: Node3D, scene: Dictionary) -> void:
	for page: Dictionary in scene.get("pages", []):
		if page.get("speaker_id") != "white_hart": continue
		if page.get("topic_id") == TOPIC and page.get("beat") == BEAT:
			bind_page(host, speaker, page, true)
		elif page.get("scene_id") == "white_hart" and page.get("beat") == "greeting":
			bind_page(host, speaker, page, false)

static func for_page(page: Dictionary, actor: Node3D, settings: Node):
	var binding := page[TAG] as WeakRef
	var host := binding.get_ref() as Node
	var display := witness(host, actor)
	if display == null or Rain.attach(display) == null: return null
	var visit := new()
	visit.game = host
	visit.area = actor
	visit.deer = display
	visit.tine = Rain.marker(display, &"Tine")
	visit.muzzle = Rain.marker(display, &"Muzzle")
	if visit.tine == null or visit.muzzle == null:
		Rain.rest(display)
		visit.free()
		return null
	visit.invitation = bool(page.hart_offers_road)
	visit.reduced = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	visit.process_mode = Node.PROCESS_MODE_ALWAYS
	display.add_child(visit)
	if visit.invitation:
		visit.pose = Bow.begin(display, settings)
		if is_instance_valid(visit.pose):
			Rain.begin_turn(display)
			visit.pose.set_progress(1.0 if visit.reduced else 0.0)
			if visit.reduced: Rain.drop(display, true)
	visit.set_process(visit.invitation and is_instance_valid(visit.pose) and not visit.reduced)
	page["dialogue_insert"] = Callable(visit, "compose")
	return visit

func _process(delta: float) -> void:
	if witness(game, area) != deer or not is_instance_valid(pose) or pose.is_queued_for_deletion():
		retire()
		return
	var audio: Node = game.audio
	var voice: Dictionary = audio.get_dialogue_delivery(false) if is_instance_valid(audio) else {}
	if voice.get("paused", false) or voice.get("pending", false): return
	elapsed = minf(LENGTH, elapsed + minf(.12,delta))
	var progress := elapsed / LENGTH
	pose.set_progress(progress)
	if not dropped and progress >= .26:
		dropped = true
		Rain.drop(deer, false)
	if dropped:
		Rain.advance_drop(deer, maxf(0.0, elapsed - LENGTH*.26))
	if not bowed and progress >= .64:
		bowed = true
		if is_instance_valid(game.camera_rig): game.camera_rig.frame_dialogue_insert(area, Callable(self, "compose"))
	if elapsed >= LENGTH: set_process(false)

func compose(camera: Node, actor: Node3D) -> Dictionary:
	if actor != area or witness(game, area) != deer or not is_instance_valid(muzzle) or not is_instance_valid(tine): return {}
	var branch := tine.global_position
	var nose := muzzle.global_position
	var projected := (game.player.global_position as Vector3) - nose
	var outward := projected.slide(Vector3.UP).normalized()
	if outward.is_zero_approx(): return {}
	var side := outward.cross(Vector3.UP).normalized()
	var clearance := {}
	clearance[game.player] = .21
	var key := "greeting"
	var focus := branch.lerp(nose,.56)
	var span := maxf(.18,branch.distance_to(nose))
	var bounds := Vector2(span*.70+.13,span*.55+.13)
	if invitation and not bowed:
		key = "tine"
		focus = branch - Vector3.UP*.055
		bounds = Vector2(.11,.12)
	elif invitation:
		key = "muzzle"
		focus = nose.lerp(branch,.28)
		bounds = Vector2(span*.56+.085,span*.45+.09)
	var direction := (outward + side*.59 + Vector3.UP*.14).normalized()
	return Frame.compose(game, camera, focus, direction, bounds, .42, "hart_%s_%d" % [key, deer.get_instance_id()], clearance)

func _settle() -> void:
	if is_instance_valid(pose): pose.retire()
	pose = null
	if is_instance_valid(deer): Rain.rest(deer)
	deer = null

func retire() -> void:
	if is_queued_for_deletion(): return
	_settle()
	set_process(false)
	queue_free()

func _exit_tree() -> void:
	_settle()
