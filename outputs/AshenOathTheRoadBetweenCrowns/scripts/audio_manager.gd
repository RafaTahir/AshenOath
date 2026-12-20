extends Node
signal perception_cue(position: Vector3, radius: float, danger: bool)

const PreparedAudioCatalog = preload("res://scripts/prepared_audio_catalog.gd")
var prepared_audio = PreparedAudioCatalog.new()
# Disabled only by the deterministic offline bank builder and equivalence test.
var use_prepared_audio := true

var sounds = {}
var recorded_variants = {}
var voices = {}
var voice_texts = {}
var music = {}
var ambient_streams = {}
var streamed_audio_zone := ""
var streamed_music_states: Dictionary = {}
const SHARED_MUSIC := ["main_menu"]
const AUTHORIZED_ARRANGEMENTS := {"greyfen_explore":"greyfen_belonging", "wychwood_tension":"road_uncertainty", "ghoulkin_combat":"hold_the_road"}
var prepared_audio_zone := ""
var voice_pack_owner: Node
var prepared_music_states: Dictionary = {}
var prepared_encounter_state := ""
const AUTHORED_AMBIENCE := {
	"greyfen": "greyfen_air.ogg",
	"wychwood": "wychwood_air.ogg",
	"deep_wood": "wychwood_air.ogg",
	"marsh_crossing": "marsh_water.ogg",
	"cemetery": "castle_wind.ogg",
	"chapel": "castle_wind.ogg",
	"vargan_approach": "castle_wind.ogg",
	"vargan_court": "castle_wind.ogg",
	"record_hall": "record_hall_air.ogg",
	"undercroft": "record_hall_air.ogg",
	"assembly": "castle_wind.ogg",
	"hart_glade": "wychwood_air.ogg",
}
var bus_name = "Master"
var cue_bus_name := ""
var music_bus_name := ""
var voice_bus_name := ""
var narrative_revision := "road-renewal-1"
var approved_voice_revisions: Dictionary = {}
var mix_levels: Dictionary = {"music": 0.8, "sfx": 1.0, "voice": 1.0}
var ambient_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var nearby_performance: AudioStreamPlayer3D
var nearby_performance_owner := 0
var nearby_performance_left := 0.0

func play_table_performance(owner_id:int,actor:Node3D) -> void:
	stop_table_performance(nearby_performance_owner)
	prewarm_music_state("greyfen_explore")
	if not music.has("greyfen_explore") or not is_instance_valid(actor):return
	nearby_performance=AudioStreamPlayer3D.new()
	nearby_performance.stream=music.greyfen_explore
	nearby_performance.bus=music_bus_name
	nearby_performance.max_distance=15.0
	nearby_performance.unit_size=4.0
	nearby_performance.volume_db=-15.0
	add_child(nearby_performance)
	nearby_performance.global_position=actor.global_position+Vector3.UP
	nearby_performance_owner=owner_id
	nearby_performance_left=18.0
	if is_instance_valid(music_player):music_player.stream_paused=true
	nearby_performance.play()

func stop_table_performance(owner_id:int) -> void:
	if owner_id!=nearby_performance_owner:return
	if is_instance_valid(nearby_performance):
		nearby_performance.stop()
		nearby_performance.queue_free()
	nearby_performance=null
	nearby_performance_owner=0
	nearby_performance_left=0.0
	if is_instance_valid(music_player):music_player.stream_paused=game_paused and not dialogue_active
var voice_player: AudioStreamPlayer
var idle_voice_players: Array[AudioStreamPlayer] = []
var retiring_voice_players: Dictionary = {}
var idle_nearby_voice_player: AudioStreamPlayer3D
var nearby_voice_player: AudioStreamPlayer3D
var nearby_voice_actor: WeakRef
var nearby_reply_owner := 0
var nearby_voice_face: Node
var nearby_voice_entry: Dictionary = {}
var browser_voice_fallback_enabled := false
var development_voice_stubs_enabled := false
var current_ambient_zone = ""
var requested_ambient_zone := ""
var ambient_accent_time = 0.0
var music_state = ""
var requested_music_state := ""
var browser_audio_recover_callback: JavaScriptObject
var last_browser_audio_status := ""
var audio_recovery_pending := false
var _voice_queue: Array = []
var pending_dialogue_voice := ""
var pending_dialogue_delay := 0.0
var master_volume_linear = 0.85
var transient_players: Array[AudioStreamPlayer] = []
var spatial_players: Array[AudioStreamPlayer3D] = []
var active_cue_order: Array[Node] = []
var ambient_players: Array[AudioStreamPlayer] = []
var ambient_transition_tween: Tween
var transient_pool_cursor := 0
var music_transition_generation := 0
var music_request_generation := 0
var music_transition_tween: Tween
var ambient_accents_enabled := true
var game_paused := false
var event_cooldowns: Dictionary = {}
const TRANSIENT_POOL_SIZE := 8
const SPATIAL_POOL_SIZE := 4
const MUSIC_GROUP := "ashen_oath_music_players"
const WORLD_AUDIO_EVENTS := [
	"step", "step_road", "step_forest", "step_mud", "step_stone", "step_wood",
	"swing", "heavy", "hit", "light_hit", "heavy_hit", "hurt", "enemy_windup",
	"flesh_contact", "arrow_contact", "wood_contact", "stone_contact", "foliage_contact",
	"ghoulkin_idle", "ghoulkin_lunge", "block", "parry", "stagger", "death",
	"bomb", "potion", "boss", "reveal", "victory", "victory_return_cue",
	"return_report", "tracks_found", "shrine_hum", "shrine_candle", "shrine_bell",
	"oathfire_sheathe", "oathfire_charge", "oathfire_release", "village_life",
	"village_crow", "cloth_wind", "wychwood_drop", "wychwood_tension",
	"river_current", "forge_hammer", "forest_breath", "stone_room",
	"portal_ash", "portal_ready", "portal_travel", "portal_error", "record_page"
]
var opening_soundscape_zone := ""
var opening_soundscape_listener: Node3D
var opening_soundscape_anchors: Dictionary = {}
var opening_soundscape_quality := "balanced"
var generated_library_ready := false
var recorded_library_ready := false
var recorded_requests: Dictionary = {}
var voice_library_ready := false
var audio_bootstrap_started := false
var runtime_file_assets_available := true
var owned_timers: Array[Timer] = []
var dialogue_active := false
var dialogue_review_paused := false
var dialogue_focus := preload("res://scripts/core/dialogue_voice_focus.gd").new()
var dialogue_duck := 0.0
var ambient_conversation := false
var revised_voice_entries: Dictionary = {}
var voice_index := preload("res://scripts/core/indexed_voice_takes.gd").new()
var indexed_recent: Array[String] = []
var dialogue_voice_keys: Dictionary = {}
var generated_current_recordings_allowed := false
var revised_voice_cache_order: Array[String] = []
var story_music_override := ""
const STORY_SCORE_PATH := "res://assets_external/audio/story_score/"
const STORY_SCORE_STATES := ["story_road", "story_names", "story_renewal", "ending_witness", "ending_mercy", "ending_duty", "ending_ash", "ending_concord", "ending_open_road"]

func _process(delta: float) -> void:
	if pending_dialogue_voice != "" and dialogue_active and not _voice_playback_paused():
		pending_dialogue_delay -= delta
		if pending_dialogue_delay <= 0.0:
			var voice_id := pending_dialogue_voice
			pending_dialogue_voice = ""
			_play_voice_now(voice_id)
	_update_nearby_voice()
	if is_instance_valid(nearby_performance):
		nearby_performance.stream_paused=game_paused
		if not game_paused:
			nearby_performance_left-=delta
			if nearby_performance_left<=0.0:stop_table_performance(nearby_performance_owner)
	var duck_target := 1.0 if dialogue_active or (voice_player != null and voice_player.playing) else (0.45 if ambient_conversation or is_instance_valid(nearby_voice_player) else 0.0)
	var previous_duck := dialogue_duck
	dialogue_duck = move_toward(dialogue_duck, duck_target, delta * (6.0 if duck_target > dialogue_duck else 1.8))
	if not is_equal_approx(previous_duck, dialogue_duck):
		_update_dialogue_mix()
	if ambient_player != null and ambient_player.stream != null and not ambient_player.playing:
		if not game_paused or dialogue_active:
			ambient_player.play()
	if music_player != null and music_player.stream != null and not music_player.playing:
		if not game_paused or dialogue_active:
			music_player.play()
	if not _voice_playback_paused() and not _voice_queue.is_empty() and (not is_instance_valid(voice_player) or not voice_player.playing):
		_play_next_voice()
	if game_paused or current_ambient_zone == "" or not ambient_accents_enabled:
		return
	ambient_accent_time -= delta
	if ambient_accent_time <= 0.0:
		_play_ambient_accent()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	prepared_audio.failures_changed.connect(_publish_audio_status)
	if OS.has_feature("web"):
		browser_audio_recover_callback = JavaScriptBridge.create_callback(_on_browser_audio_recover)
		JavaScriptBridge.get_interface("window").__ashenOathRecoverAudio = browser_audio_recover_callback
	# The production Web PCK deliberately excludes the recorded audio library.
	# Keep the menu on generated cues until RuntimePackManager mounts audio.pck;
	# probing those paths before the mount produces real browser resource errors.
	runtime_file_assets_available = not OS.has_feature("web")
	# Keep the critical boot path limited to menu feedback and one menu music
	# state. Combat, campaign music, recorded cues, and scratch voice assets are
	# prepared after the menu is visible so Web startup is not held by audio that
	# cannot affect the first frame.
	_build_menu_library()
	_build_music_state("main_menu")
	cue_bus_name = "AshenCues_%d" % get_instance_id()
	var cue_bus_index := AudioServer.get_bus_count()
	# Godot 4.6 Web add_bus normalizes append to -1, which reorders its sample
	# buses and can disconnect Master. Growing the bus count preserves indices.
	AudioServer.set_bus_count(cue_bus_index + 1)
	AudioServer.set_bus_name(cue_bus_index, cue_bus_name)
	AudioServer.set_bus_send(cue_bus_index, bus_name)
	var cue_limiter := AudioEffectHardLimiter.new()
	cue_limiter.ceiling_db = -3.0
	AudioServer.add_bus_effect(cue_bus_index, cue_limiter)
	music_bus_name = _create_mix_bus("Music")
	voice_bus_name = _create_mix_bus("Voice")
	apply_mix_settings({})
	for index in range(TRANSIENT_POOL_SIZE):
		var pooled := AudioStreamPlayer.new()
		pooled.name = "TransientCue%02d" % index
		pooled.bus = cue_bus_name
		add_child(pooled)
		transient_players.append(pooled)
	set_master_volume(master_volume_linear)
	call_deferred("_bootstrap_audio_after_menu")
	_publish_audio_status()

func bind_runtime_packs(packs: Node) -> void:
	voice_pack_owner = packs
	if not packs.is_connected("pack_mounted", _on_audio_pack_mounted):
		packs.connect("pack_mounted", _on_audio_pack_mounted)
	# A resumed/embedded pack may already be ready before services are wired.
	for id in ["opening", "adjacent", "campaign", "audio"]:
		if bool(packs.call("is_ready", id)):
			_on_audio_pack_mounted(id, "")

func _on_audio_pack_mounted(pack_id: String, _path: String) -> void:
	if pack_id in ["living_cast_voice", "community_voice"]:
		# This pack owns only its exact voices. It must not mark the unrelated
		# historical audio pack ready or eagerly decode its missing cue library.
		return
	if pack_id not in ["opening", "adjacent", "campaign", "audio"]:
		return
	prepared_audio.mark_pack_available(pack_id)
	if pack_id == "audio":
		set_runtime_file_assets_available(true)
	_queue_audio_recovery()

func _on_browser_audio_recover(_arguments: Array) -> void:
	_queue_audio_recovery()

func _queue_audio_recovery() -> void:
	if audio_recovery_pending:
		return
	audio_recovery_pending = true
	call_deferred("_recover_audio_resources")

func _recover_audio_resources() -> void:
	audio_recovery_pending = false
	if not is_inside_tree():
		return
	prepared_audio.recover_catalog()
	for failure: Dictionary in prepared_audio.failures.values():
		prepared_audio.stream(str(failure.category), str(failure.id))
	_build_menu_library()
	if requested_music_state != "":
		set_music_state(requested_music_state)
	if requested_ambient_zone != "":
		var stream := _ambient_stream(requested_ambient_zone)
		if stream != null and (not is_instance_valid(ambient_player) or ambient_player.stream != stream):
			_crossfade_ambient(requested_ambient_zone, stream)
	# Restore the saved mix, never force a deliberately muted channel on.
	set_master_volume(master_volume_linear)
	apply_mix_settings({})
	_publish_audio_status()

func _publish_audio_status() -> void:
	if not OS.has_feature("web") or not is_inside_tree():
		return
	var status := JSON.stringify({
		"master_muted": master_volume_linear <= 0.001,
		"game_paused": game_paused,
		"resource_errors": prepared_audio.failures.values(),
	})
	if status == last_browser_audio_status:
		return
	last_browser_audio_status = status
	JavaScriptBridge.eval("window.__ashenOathAudioReport && window.__ashenOathAudioReport(%s);" % status, true)

func _bootstrap_audio_after_menu() -> void:
	if audio_bootstrap_started:
		return
	audio_bootstrap_started = true
	# Give the Web shell and Godot menu one frame to become interactive before
	# loading the non-critical audio libraries. Missing cues remain subtitle-safe
	# while this deferred work is in progress.
	await get_tree().process_frame
	await get_tree().process_frame
	_build_library()
	_build_recorded_library()
	_build_voice_library()
	_prewarm_common_cues()

func wait_until_ready() -> void:
	# Tests and systems that require registered voice/recorded cues can await the
	# same deferred boundary used by the menu boot path. This keeps lazy startup
	# honest without forcing every caller to duplicate frame timing assumptions.
	while not (generated_library_ready and recorded_library_ready and voice_library_ready):
		await get_tree().process_frame

func prewarm_campaign_music() -> void:
	# Campaign music stays lazy during the menu boot path. Callers that are
	# explicitly validating or preparing a full campaign can opt into building
	# the complete state table without making every launch pay that cost.
	for state_id in [
		"main_menu", "greyfen_explore", "shrine_anwen", "wychwood_tension",
		"ghoulkin_combat", "deep_wood", "ash_mill", "marsh_crossing",
		"bandit_road", "castle_silence", "record_hall", "undercroft",
		"assembly", "hart_glade", "boss_bell_eater", "boss_rootbound_colossus",
		"boss_ashwing", "boss_halvern_boss", "boss_white_hart_avatar"
	]:
		_build_music_state(state_id)

func prewarm_music_state(state_id: String) -> void:
	# A region can prepare one predictable encounter cue while its arrival is
	# still transition-locked. This keeps lazy stream synthesis out of the
	# first combat frame without pulling the complete campaign music table into
	# startup memory.
	var normalized := state_id.strip_edges().to_lower()
	prepared_encounter_state = normalized
	if normalized.is_empty():
		return
	if not music.has(normalized):
		_build_music_state(normalized)
	_prune_inactive_region_streams()

func prepare_destination(zone_id: String, state: Node = null) -> void:
	if prepared_audio_zone != zone_id:
		prepared_encounter_state = ""
	prepared_audio_zone = zone_id
	prepared_music_states.clear()
	for id in [music_state_for_zone(zone_id), _story_music_state(state, zone_id)]:
		if id == "":
			continue
		prepared_music_states[id] = true
		if not music.has(id):
			_build_music_state(id)
	_ambient_stream(zone_id)
	_prune_inactive_region_streams()

func prepare_streamed_destination(zone_id: String, stage: int, state: Node = null) -> void:
	if streamed_audio_zone != zone_id:
		streamed_music_states.clear()
		streamed_audio_zone = zone_id
	if stage < 2:
		var id := music_state_for_zone(zone_id) if stage == 0 else _story_music_state(state,zone_id)
		if not id.is_empty():
			streamed_music_states[id] = true
			if not music.has(id): _build_music_state(id)
	else:
		_ambient_stream(zone_id)
	_prune_inactive_region_streams()

func release_streamed_destination(zone_id: String) -> void:
	if streamed_audio_zone != zone_id: return
	streamed_audio_zone = ""; streamed_music_states.clear()
	_prune_inactive_region_streams()

func _prune_inactive_region_streams() -> void:
	# Players retain both sides of a crossfade. Retirement never stops playback,
	# evicts voices or clears shared event cues.
	var retained: Dictionary = {}
	if is_inside_tree():
		for player in get_tree().get_nodes_in_group(MUSIC_GROUP):
			if is_instance_valid(player) and player.get_parent() == self and player.stream != null:
				retained[player.stream.get_instance_id()] = true
	for player in ambient_players:
		if is_instance_valid(player) and player.stream != null:
			retained[player.stream.get_instance_id()] = true
	for id in music.keys():
		var stream: AudioStream = music[id]
		if id not in SHARED_MUSIC and not prepared_music_states.has(id) and not streamed_music_states.has(id) and id != prepared_encounter_state \
				and (stream == null or not retained.has(stream.get_instance_id())):
			music.erase(id)
	for zone_id in ambient_streams.keys():
		var stream: AudioStream = ambient_streams[zone_id]
		if zone_id not in ["greyfen", "wychwood", prepared_audio_zone, streamed_audio_zone] \
				and (stream == null or not retained.has(stream.get_instance_id())):
			ambient_streams.erase(zone_id)

func _build_menu_library() -> void:
	if use_prepared_audio:
		for id in ["ui", "menu_hover", "menu_click"]:
			_prepare_event(id)
		return
	sounds["ui"] = _tone(660.0, 0.055, 0.20)
	sounds["menu_hover"] = _tone_mix([392.0, 588.0], 0.060, 0.085, 32.0, 0.006)
	sounds["menu_click"] = _tone_mix([196.0, 392.0, 587.0], 0.110, 0.105, 24.0, 0.010)

func _exit_tree() -> void:
	if browser_audio_recover_callback != null:
		JavaScriptBridge.get_interface("window").__ashenOathRecoverAudio = null
		browser_audio_recover_callback = null
	# Release generated streams before Godot tears down the audio server. This
	# keeps short headless/Web startup checks from retaining the menu stream.
	_cancel_owned_timers()
	if music_transition_tween != null and music_transition_tween.is_valid():
		music_transition_tween.kill()
	if ambient_transition_tween != null and ambient_transition_tween.is_valid():
		ambient_transition_tween.kill()
	for player in transient_players:
		_release_player(player)
	for player in spatial_players:
		_release_player(player)
	for player in ambient_players:
		_release_player(player)
	for player in get_children():
		if player is AudioStreamPlayer and player.is_in_group(MUSIC_GROUP):
			_release_player(player)
	_release_player(ambient_player)
	_release_player(music_player)
	_release_player(voice_player)
	for player in idle_voice_players:
		_release_player(player)
	for player in retiring_voice_players:
		var release: Tween = retiring_voice_players[player]
		if release != null and release.is_valid():
			release.kill()
		_release_player(player)
	idle_voice_players.clear()
	retiring_voice_players.clear()
	_release_player(nearby_voice_player)
	_release_player(idle_nearby_voice_player)
	transient_players.clear()
	spatial_players.clear()
	active_cue_order.clear()
	ambient_players.clear()
	ambient_player = null
	music_player = null
	voice_player = null
	_voice_queue.clear()
	sounds.clear()
	recorded_variants.clear()
	voices.clear()
	voice_texts.clear()
	music.clear()
	ambient_streams.clear()
	var cue_bus_index := AudioServer.get_bus_index(cue_bus_name)
	if cue_bus_index > 0:
		AudioServer.remove_bus(cue_bus_index)
	for owned_bus in [music_bus_name, voice_bus_name]:
		var index := AudioServer.get_bus_index(owned_bus)
		if index > 0:
			AudioServer.remove_bus(index)

func _create_mix_bus(label: String) -> String:
	var name := "Ashen%s_%d" % [label, get_instance_id()]
	var index := AudioServer.get_bus_count()
	AudioServer.set_bus_count(index + 1)
	AudioServer.set_bus_name(index, name)
	AudioServer.set_bus_send(index, bus_name)
	return name

func apply_mix_settings(current: Dictionary) -> void:
	dialogue_focus.enabled = bool(current.get("pause_on_focus_loss", dialogue_focus.enabled))
	_sync_voice_pause()
	for channel in ["music", "sfx", "voice"]:
		mix_levels[channel] = clampf(float(current.get(channel + "_volume", mix_levels[channel])), 0.0, 1.0)
		var target_bus := str({"music":music_bus_name, "sfx":cue_bus_name, "voice":voice_bus_name}[channel])
		var index := AudioServer.get_bus_index(target_bus)
		if index >= 0:
			var level := float(mix_levels[channel])
			AudioServer.set_bus_mute(index, level <= 0.001)
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, 0.001)))
	_update_dialogue_mix()
	_publish_audio_status()

func _update_dialogue_mix() -> void:
	# Dialogue owns the foreground, including subtitle-only passages. Mix
	# ducking leaves user channel levels authoritative and releases gently.
	for entry in [[music_bus_name, "music", 8.0], [cue_bus_name, "sfx", 5.0]]:
		var index := AudioServer.get_bus_index(str(entry[0]))
		if index >= 0:
			var level := float(mix_levels.get(str(entry[1]), 1.0))
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, 0.001)) - dialogue_duck * float(entry[2]))

func set_dialogue_active(active: bool) -> void:
	if active and dialogue_active:
		return
	dialogue_active = active
	if not active:
		stop_voice()
	set_game_paused(game_paused)

func set_dialogue_review_paused(review_open: bool) -> void:
	# Keep the same stream and playback position while the player consults
	# earlier words. Closing History must not trigger a new page performance.
	dialogue_review_paused = review_open and dialogue_active
	_sync_voice_pause()

func _voice_playback_paused() -> bool:
	return dialogue_review_paused or (dialogue_focus.held if dialogue_active else game_paused)

func _notification(what: int) -> void:
	if dialogue_focus != null and dialogue_focus.observe(what): _sync_voice_pause()

func _sync_voice_pause() -> void:
	if is_instance_valid(voice_player):
		voice_player.stream_paused = _voice_playback_paused()
	for player in spatial_players:
		if player.stream != null and player.stream.resource_name in WychwoodSounds.ROAD_KNOCKS:
			if dialogue_active: player.stream_paused = _voice_playback_paused()
			else: player.stop()

func play_dialogue_page(page: Dictionary) -> void:
	stop_voice()
	set_dialogue_active(true)
	for player in spatial_players:
		if player.stream != null and player.stream.resource_name in WychwoodSounds.ROAD_KNOCKS: player.stop()
	for strike: Dictionary in page.get("road_knocks", []):
		play_wychwood_dialogue_knock(str(strike.id), strike.source, strike.listener)
	_build_voice_library()
	var speaker := str(page.get("speaker_id", "")).strip_edges()
	var text := str(page.get("text", "")).strip_edges()
	if text.is_empty() or speaker.is_empty(): return
	var authored_line := not str(page.get("line_id", "")).is_empty()
	var id := str(page.get("voice_take", "")) if authored_line else _find_voice_take(speaker, text, str(page.get("scene_id", "")))
	if id.is_empty() or not _load_voice_entry(id):
		return
	var entry: Dictionary = revised_voice_entries[id]
	if authored_line and str(entry.get("scene", "")) != str(page.get("scene_id", "")): return
	# Match current content exactly. A reused page/voice ID cannot play lines
	# left over from the previous campaign or a different speaker.
	if str(entry.get("text", "")).strip_edges() != text or not _same_voice_speaker(str(entry.get("speaker_id", "")), speaker):
		return
	if _prepare_revised_voice(id):
		pending_dialogue_voice = id
		pending_dialogue_delay = clampf(float(page.get("performance", {}).get("reaction_delay", 0.18)), 0.08, 0.45)

func _find_voice_take(speaker: String, text: String, scene: String) -> String:
	if voice_index.ranges.is_empty():
		return str(dialogue_voice_keys.get(_exact_voice_key(speaker, text), ""))
	for id: String in voice_index.candidates(_canonical_voice_speaker(speaker), text, scene):
		if _load_voice_entry(id): return id
	return ""

func _load_voice_entry(id: String) -> bool:
	if revised_voice_entries.has(id): return true
	var entry := voice_index.read_take(id)
	if entry.is_empty(): return false
	_register_revised_voice_entry(id, entry)
	if not revised_voice_entries.has(id): return false
	indexed_recent.append(id)
	if indexed_recent.size() > 8:
		revised_voice_entries.erase(indexed_recent.pop_front())
	return true

func _prepare_revised_voice(id: String) -> bool:
	if not _load_voice_entry(id):
		return false
	var entry: Dictionary = revised_voice_entries[id]
	var path := str(entry.get("path", entry.get("audio_path", "")))
	if not voices.has(id):
		if not ResourceLoader.exists(path):
			_request_deferred_voice(path)
			return false
		var stream := _load_audio_stream(path)
		if stream == null:
			return false
		stream.set_meta("narrative_revision", narrative_revision)
		stream.set_meta("production_mode", str(entry.get("production_mode", "recorded")))
		voices[id] = stream
		revised_voice_cache_order.append(id)
		while revised_voice_cache_order.size() > 6:
			var retired: String = revised_voice_cache_order.pop_front()
			if retired != id:
				voices.erase(retired)
	return _has_production_voice(id)

func _deferred_voice_pack(path: String) -> String:
	if path.begins_with("res://assets_external/audio/voices/community/"): return "community_voice"
	if path.begins_with("res://assets_external/audio/voices/living_cast/"): return "living_cast_voice"
	return ""

func _request_deferred_voice(path: String) -> void:
	if not is_instance_valid(voice_pack_owner): return
	var pack := _deferred_voice_pack(path)
	if pack.is_empty() or voice_pack_owner.get_pack(pack).is_empty(): return
	# A missing recording stays subtitle-only. Mounting never replays an old
	# page, and a failed optional download is left to the existing Retry owner.
	if str(voice_pack_owner.get_state(pack)).is_empty(): voice_pack_owner.request_pack(pack, 30)

func play_nearby_speech(speaker: String, text: String, actor: Node3D, scene: String = "", reply_owner: int = 0) -> float:
	if dialogue_active or game_paused or is_instance_valid(nearby_voice_player) or (is_instance_valid(voice_player) and voice_player.playing) or not is_instance_valid(actor):
		return 0.0
	_build_voice_library()
	var words := text.strip_edges()
	var id := _find_voice_take(speaker, words, scene)
	if id.is_empty() or not _load_voice_entry(id): return 0.0
	var entry: Dictionary = revised_voice_entries[id]
	if str(entry.get("text", "")).strip_edges() != words or not _same_voice_speaker(str(entry.get("speaker_id", "")), speaker): return 0.0
	if not _prepare_revised_voice(id): return 0.0
	var stream := voices[id] as AudioStream
	if stream == null or stream.get_meta("development_voice_stub", false) or stream.get_meta("scratch_voice", false): return 0.0
	nearby_voice_entry = entry
	nearby_reply_owner = reply_owner
	nearby_voice_actor = weakref(actor)
	nearby_voice_face = actor.find_child("CharacterFaceDriver", true, false)
	nearby_voice_player = idle_nearby_voice_player
	idle_nearby_voice_player = null
	if nearby_voice_player == null:
		nearby_voice_player = AudioStreamPlayer3D.new()
		add_child(nearby_voice_player)
		nearby_voice_player.finished.connect(_stop_nearby_voice)
	nearby_voice_player.stop()
	nearby_voice_player.stream_paused = false
	nearby_voice_player.pitch_scale = 1.0
	nearby_voice_player.bus = voice_bus_name if voice_bus_name != "" else bus_name
	nearby_voice_player.stream = stream
	nearby_voice_player.volume_db = _volume_for("voice") - 3.0
	nearby_voice_player.unit_size = 3.0
	nearby_voice_player.max_distance = 11.0
	nearby_voice_player.global_position = actor.global_position + Vector3.UP * 1.5
	nearby_voice_player.play()
	return maxf(stream.get_length(), float(entry.get("duration_seconds", 0.0)))

func set_ambient_conversation(active: bool) -> void:
	ambient_conversation = active

func _update_nearby_voice() -> void:
	if not is_instance_valid(nearby_voice_player): return
	var actor := nearby_voice_actor.get_ref() as Node3D if nearby_voice_actor != null else null
	if not is_instance_valid(actor) or not actor.is_visible_in_tree() or dialogue_active:
		_stop_nearby_voice()
		return
	nearby_voice_player.stream_paused = game_paused
	nearby_voice_player.global_position = actor.global_position + Vector3.UP * 1.5
	if is_instance_valid(nearby_voice_face):
		nearby_voice_face.set_speech_amount(0.0 if game_paused else _speech_amplitude(nearby_voice_entry, nearby_voice_player.get_playback_position()))

func stop_nearby_speech(actor: Node3D, reset_face: bool = true) -> void:
	if nearby_voice_actor != null and nearby_voice_actor.get_ref() == actor:
		_stop_nearby_voice(reset_face)

func stop_world_reply(owner_id: int, reset_face: bool) -> void:
	if owner_id != 0 and nearby_reply_owner == owner_id:
		_stop_nearby_voice(reset_face)

func _stop_nearby_voice(reset_face: bool = true) -> void:
	# A new presentation owner may already be driving the actor's mouth.
	if reset_face and is_instance_valid(nearby_voice_face): nearby_voice_face.set_speech_amount(0.0)
	nearby_voice_face = null
	nearby_reply_owner = 0
	nearby_voice_actor = null
	nearby_voice_entry = {}
	if is_instance_valid(nearby_voice_player):
		nearby_voice_player.stop()
		nearby_voice_player.stream = null
		nearby_voice_player.stream_paused = false
		idle_nearby_voice_player = nearby_voice_player
	nearby_voice_player = null

func set_narrative_revision(revision: String) -> void:
	if narrative_revision != revision:
		stop_voice()
		for id: String in revised_voice_cache_order:
			voices.erase(id)
		revised_voice_cache_order.clear()
		voice_library_ready = false
	narrative_revision = revision
	browser_voice_fallback_enabled = false

func set_story_context(state, zone_id: String, preserve_foreground: bool = false) -> void:
	if state == null:
		return
	var previous := story_music_override
	story_music_override = _story_music_state(state, zone_id)
	# Updating a relationship or quest must not replace an active combat cue.
	if preserve_foreground or music_state.begins_with("boss_") or music_state == "ghoulkin_combat":
		return
	if not story_music_override.is_empty():
		set_music_state(story_music_override)
	elif previous != "":
		set_music_state(music_state_for_zone(zone_id))

func _story_music_state(state: Node, zone_id: String) -> String:
	if state == null:
		return ""
	var ending := str(state.get_flag("final_covenant", ""))
	ending = preload("res://scripts/ending_catalog.gd").covenant(ending)
	if zone_id in ["greyfen", "assembly", "hart_glade"] and bool(state.get_flag("final_choice_completed", false)) and ending != "":
		return "ending_" + ending
	elif zone_id == "greyfen" and bool(state.get_flag("renewal_announced", false)):
		return "story_road" if bool(state.get_flag("renewal_stopped", false)) else "story_renewal"
	elif zone_id in ["record_hall", "assembly", "cemetery", "chapel"]:
		return "story_names"
	elif zone_id == "greyfen" and bool(state.get_flag("cart_helped", false)):
		return "story_road"
	return ""

func _create_owned_timer(seconds: float, ignore_time_scale: bool = false) -> Timer:
	var timer := Timer.new()
	timer.name = "AudioOwnedTimer_%d" % owned_timers.size()
	timer.one_shot = true
	timer.wait_time = maxf(seconds, 0.001)
	timer.ignore_time_scale = ignore_time_scale
	add_child(timer)
	owned_timers.append(timer)
	timer.timeout.connect(func():
		owned_timers.erase(timer)
		if is_instance_valid(timer):
			timer.queue_free()
	)
	timer.start()
	return timer

func _cancel_owned_timers() -> void:
	for timer in owned_timers.duplicate():
		if timer != null and is_instance_valid(timer):
			timer.stop()
			timer.queue_free()
	owned_timers.clear()

func _release_player(player: Node) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.stop()
	player.stream_paused = false
	player.stream = null

func _prewarm_common_cues() -> void:
	for id: String in ["cloth_wind", "village_life", "village_crow", "ghoulkin_idle"]:
		_prepare_event(id)

func set_master_volume(linear_volume: float) -> void:
	master_volume_linear = clamp(linear_volume, 0.0, 1.0)
	var bus_index = AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	if master_volume_linear <= 0.001:
		AudioServer.set_bus_mute(bus_index, true)
	else:
		AudioServer.set_bus_mute(bus_index, false)
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(master_volume_linear))
	_publish_audio_status()

func set_ambient_accents_enabled(enabled: bool) -> void:
	ambient_accents_enabled = enabled

func set_game_paused(paused: bool) -> void:
	var entering_pause := paused and not game_paused
	game_paused = paused
	if entering_pause:
		# Environmental and combat one-shots belong to the world timeline. Stop
		# them at the pause edge so a menu/dialogue cannot finish with a stale hit,
		# forge, or river cue after the player resumes.
		_stop_transient_cues()
	for player in ambient_players:
		if is_instance_valid(player):
			player.stream_paused = paused and not dialogue_active
	for player in get_tree().get_nodes_in_group(MUSIC_GROUP):
		if is_instance_valid(player) and player.get_parent() == self:
			player.stream_paused = not dialogue_active and (paused or (player == music_player and is_instance_valid(nearby_performance)))
	_sync_voice_pause()
	_publish_audio_status()

func prewarm_opening_audio() -> void:
	prepared_audio.mark_pack_available("opening")
	refresh_runtime_assets()
	# Opening/shared cues are prepared at the existing locked arrival boundary.
	# Campaign music and regional recordings remain demand-owned.
	for id: String in prepared_audio.entries.get("cues", {}):
		if id != "record_page":
			_prepare_event(id)
	for state_id in ["greyfen_explore"]:
		if not music.has(state_id):
			_build_music_state(state_id)
	for zone_id in ["greyfen"]:
		if not ambient_streams.has(zone_id):
			ambient_streams[zone_id] = _ambient_stream(zone_id)

func refresh_runtime_assets() -> void:
	# The recorded audio pack can mount after AudioManager._ready(). Rebuild
	# only the file-backed libraries so menu tones and active players remain
	# stable while newly mounted variants become available.
	if not runtime_file_assets_available:
		recorded_library_ready = true
		return
	var previously_requested: Array = recorded_requests.keys()
	recorded_requests.clear()
	recorded_library_ready = false
	_build_recorded_library()
	for event_name: String in previously_requested:
		_prepare_recorded_event(event_name)
	if not voice_library_ready:
		_build_voice_library()
	elif narrative_revision.is_empty():
		_load_scratch_voice_library()
	for state_id in STORY_SCORE_STATES:
		if music.has(state_id):
			music.erase(state_id)
	ambient_streams.clear()
	if ambient_player != null and current_ambient_zone != "":
		var active_stream := _ambient_stream(current_ambient_zone)
		if active_stream != null and active_stream != ambient_player.stream:
			_crossfade_ambient(current_ambient_zone, active_stream)

func set_runtime_file_assets_available(available: bool) -> void:
	if runtime_file_assets_available == available and available:
		return
	runtime_file_assets_available = available
	if available:
		refresh_runtime_assets()

func play_event(event_name: String, pitch_variation: float = 0.06) -> void:
	_play_event_internal(event_name, pitch_variation, 1.0)

func play_fall_cue() -> void:
	# The defeat screen opens after the world has stopped its transient cues.
	_play_event_internal("hurt", 0.0, 0.78, true)

func _play_event_internal(event_name: String, pitch_variation: float, volume_scale: float, menu_owned: bool = false) -> void:
	if game_paused and not menu_owned and event_name in WORLD_AUDIO_EVENTS:
		return
	_prepare_event(event_name)
	if not sounds.has(event_name) and not recorded_variants.has(event_name):
		return
	var player := _available_transient_player()
	player.stream = _event_stream(event_name)
	if player.stream == null:
		return
	player.volume_db = _volume_for(event_name) + linear_to_db(clampf(volume_scale, 0.05, 1.0)) + randf_range(-1.2, 0.8)
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()
	_track_cue(player)

func play_event_limited(event_name: String, cooldown_seconds: float, pitch_variation: float = 0.06) -> void:
	var now := Time.get_ticks_usec()
	if now < int(event_cooldowns.get(event_name, 0)):
		return
	event_cooldowns[event_name] = now + int(maxf(cooldown_seconds, 0.0) * 1000000.0)
	play_event(event_name, pitch_variation)

const WychwoodSounds := preload("res://scripts/core/wychwood_sounds.gd")

func play_wychwood_dialogue_knock(id: String, point: Vector3, listener: Vector3) -> void:
	if dialogue_active and not _voice_playback_paused() and id in WychwoodSounds.ROAD_KNOCKS:
		play_spatial_event(id, point, listener, 24.0, 0.0, 0.0)
		# A 3D player's playback starts on its next physics update. History can
		# open before that first tick, while there is no playback to pause yet.
		if not get_tree().physics_frame.is_connected(_sync_voice_pause):
			get_tree().physics_frame.connect(_sync_voice_pause, CONNECT_ONE_SHOT | CONNECT_DEFERRED)

func play_spatial_event(event_name: String, source_position: Vector3, listener_position: Vector3, max_distance: float = 16.0, cooldown_seconds: float = 5.0, pitch_variation: float = 0.05) -> void:
	if max_distance <= 0.0 or (game_paused and not (dialogue_active and event_name in WychwoodSounds.ROAD_KNOCKS)):
		return
	var distance := source_position.distance_to(listener_position)
	if distance > max_distance:
		return
	var now := Time.get_ticks_usec()
	if now < int(event_cooldowns.get(event_name, 0)):
		return
	var stream := _event_stream(event_name)
	if stream == null:
		return
	event_cooldowns[event_name] = now + int(maxf(cooldown_seconds, 0.0) * 1000000.0)
	var attenuation := clampf(1.0 - distance / max_distance, 0.14, 1.0)
	var player := _available_spatial_player()
	player.global_position = source_position
	player.stream = stream
	# Keep Kael-relative range/gain while the real camera listener supplies pan.
	player.volume_db = _volume_for(event_name) + linear_to_db(attenuation)
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()
	_track_cue(player)
	if event_name in ["enemy_windup", "ghoulkin_lunge", "heavy_hit", "light_hit", "shrine_bell", "wychwood_drop"] or WychwoodSounds.WINDUPS.find_key(event_name) != null or WychwoodSounds.CONTACT_STREAMS.has(event_name):
		perception_cue.emit(source_position, minf(max_distance, 9.0), event_name in ["ghoulkin_lunge", "heavy_hit", "light_hit"] or WychwoodSounds.CONTACT_STREAMS.has(event_name))

func play_cinematic_detail(stage: Node3D, event_name: String, source_position: Vector3, max_distance: float = 24.0) -> void:
	if not is_instance_valid(stage) or not stage.is_inside_tree():
		return
	var stream := _event_stream(event_name)
	if stream == null:
		return
	# The active camera listens from the shot. Pausing or removing the stage
	# also pauses or stops this sound, including authored looping ambience.
	var detail := AudioStreamPlayer3D.new()
	detail.bus = cue_bus_name
	detail.stream = stream
	detail.volume_db = _volume_for(event_name)
	detail.unit_size = 3.5
	detail.max_db = 0.0
	detail.max_distance = max_distance
	detail.attenuation_filter_cutoff_hz = 20500.0
	stage.add_child(detail)
	detail.global_position = source_position
	detail.finished.connect(detail.queue_free)
	detail.play()

func enemy_event_name(enemy_id: String, phase: String) -> String:
	if WychwoodSounds.WINDUPS.has(enemy_id):
		return WychwoodSounds.event_for(enemy_id, phase)
	if enemy_id in ["ghoulkin", "bell_eater"]:
		return {"windup": "enemy_windup", "hit": "stagger", "death": "death", "attack": "ghoulkin_lunge"}.get(phase, "")
	if enemy_id == "rootbound_colossus":
		return {"windup": "wychwood_drop", "hit": "heavy_hit", "death": "wychwood_drop", "attack": "heavy_hit"}.get(phase, "")
	# Until an approved voice exists, armor, cloth and contact carry the event;
	# human, drake and Hart opponents must not inherit a Ghoulkin vocal.
	return {"windup": "cloth_wind", "hit": "light_hit", "death": "village_life", "attack": "light_hit"}.get(phase, "")

func play_enemy_event(enemy_id: String, phase: String, source_position: Vector3, listener_position: Vector3) -> void:
	var event_name := enemy_event_name(enemy_id, phase)
	if event_name.is_empty():
		return
	var cooldown := 0.28 if phase == "windup" else 0.065
	play_spatial_event(event_name, source_position, listener_position, 18.0, cooldown, 0.02)

func _available_spatial_player() -> AudioStreamPlayer3D:
	for player in spatial_players:
		if not player.playing:
			return player
	if spatial_players.size() < SPATIAL_POOL_SIZE:
		var player := AudioStreamPlayer3D.new()
		player.name = "LandmarkCue%02d" % spatial_players.size()
		player.bus = cue_bus_name
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.attenuation_filter_cutoff_hz = 20500.0
		add_child(player)
		spatial_players.append(player)
		return player
	var oldest := spatial_players[0]
	for active in active_cue_order:
		if active is AudioStreamPlayer3D:
			oldest = active
			break
	oldest.stop()
	return oldest

func _track_cue(player: Node) -> void:
	active_cue_order.erase(player)
	active_cue_order = active_cue_order.filter(func(cue: Node) -> bool: return is_instance_valid(cue) and cue.playing)
	active_cue_order.append(player)
	if active_cue_order.size() > TRANSIENT_POOL_SIZE:
		active_cue_order.pop_front().stop()

func _stop_transient_cues() -> void:
	for player in transient_players:
		player.stop()
	for player in spatial_players:
		player.stop()
	active_cue_order.clear()

func has_opening_soundscape(zone_id: String) -> bool:
	return not get_opening_soundscape_profile(zone_id).is_empty()

func get_opening_soundscape_profile(zone_id: String) -> Array:
	return preload("res://scripts/core/regional_ambient_profile.gd").for_zone(zone_id)

func configure_opening_soundscape(zone_id: String, listener: Node3D, anchors: Dictionary, quality: String = "balanced") -> void:
	opening_soundscape_zone = zone_id
	opening_soundscape_listener = listener
	opening_soundscape_anchors = anchors.duplicate()
	opening_soundscape_quality = quality

func tick_opening_soundscape(zone_id: String, listener: Node3D, anchors: Dictionary, quality: String = "balanced") -> void:
	if game_paused or listener == null or not is_instance_valid(listener) or not listener.is_inside_tree():
		return
	configure_opening_soundscape(zone_id, listener, anchors, quality)
	var candidates: Array[Dictionary] = []
	for entry in get_opening_soundscape_profile(zone_id):
		var source_key := str(entry.get("source", "listener"))
		var source_value: Variant = anchors.get(source_key, listener.global_position)
		if not source_value is Vector3:
			source_value = listener.global_position
		var source_position: Vector3 = source_value
		var max_distance := float(entry.get("range", 14.0))
		if source_position.distance_to(listener.global_position) <= max_distance:
			candidates.append({"entry": entry, "source": source_position})
	if candidates.is_empty():
		return
	# One short accent per tick keeps the opening soundscape legible and cheap.
	var selected: Dictionary = candidates[randi() % candidates.size()]
	var selected_entry: Dictionary = selected.get("entry", {})
	play_spatial_event(
		str(selected_entry.get("event", "cloth_wind")),
		selected.get("source", listener.global_position),
		listener.global_position,
		float(selected_entry.get("range", 14.0)),
		float(selected_entry.get("cooldown", 5.0)),
		float(selected_entry.get("pitch", 0.05))
	)

func _available_transient_player() -> AudioStreamPlayer:
	for player in transient_players:
		if not player.playing:
			return player
	var player: AudioStreamPlayer = transient_players[transient_pool_cursor % transient_players.size()]
	transient_pool_cursor = (transient_pool_cursor + 1) % transient_players.size()
	player.stop()
	return player

func has_recorded_event(event_name: String) -> bool:
	_prepare_recorded_event(event_name)
	return recorded_variants.has(event_name) and not recorded_variants[event_name].is_empty()

func _prepare_event(event_name: String) -> void:
	if use_prepared_audio and not sounds.has(event_name):
		var stream: AudioStream = prepared_audio.stream("cues", event_name)
		if stream != null:
			sounds[event_name] = stream
	_prepare_recorded_event(event_name)

func _event_stream(event_name: String) -> AudioStream:
	if event_name == "mira_bowl_set_down": return preload("res://scripts/core/mira_bowl_sound.gd").on_sill()
	if event_name == "household_pan_rehearsal": return preload("res://scripts/core/household_pan_sound.gd").rehearsal()
	if event_name == "household_pan_strike": return preload("res://scripts/core/household_pan_sound.gd").stream()
	event_name = str(WychwoodSounds.CONTACT_STREAMS.get(event_name, event_name))
	_prepare_event(event_name)
	if has_recorded_event(event_name):
		var variants: Array = recorded_variants[event_name]
		return variants[randi() % variants.size()] as AudioStream
	# Audio is non-blocking presentation. A cue may arrive during the deferred
	# bootstrap; silently skipping it is preferable to rebuilding the entire
	# library inside an interaction or combat frame.
	return sounds.get(event_name) as AudioStream

func has_voice(voice_id: String) -> bool:
	return _has_production_voice(voice_id)

func play_voice(voice_id: String) -> void:
	stop_voice()
	if _has_production_voice(voice_id):
		_play_voice_now(voice_id)
		return
	if browser_voice_fallback_enabled and _speak_voice_id(voice_id):
		return

func _play_voice_now(voice_id: String) -> void:
	if not _has_production_voice(voice_id):
		return
	voice_player = _acquire_voice_player()
	voice_player.bus = voice_bus_name if voice_bus_name != "" else bus_name
	voice_player.stream = voices[voice_id]
	voice_player.set_meta("voice_id", voice_id)
	voice_player.volume_db = _volume_for("voice")
	voice_player.play()
	_sync_voice_pause()

func _acquire_voice_player() -> AudioStreamPlayer:
	var player: AudioStreamPlayer
	if not idle_voice_players.is_empty():
		player = idle_voice_players.pop_back()
	else:
		player = AudioStreamPlayer.new()
		add_child(player)
		player.finished.connect(_voice_finished.bind(player))
	player.stop()
	player.stream_paused = false
	player.pitch_scale = 1.0
	return player

func _voice_finished(player: AudioStreamPlayer) -> void:
	if voice_player != player:
		return
	voice_player = null
	_retire_voice_player(player)
	if not _voice_playback_paused() and not _voice_queue.is_empty():
		_play_next_voice()

func _retire_voice_player(player: AudioStreamPlayer) -> void:
	if not is_instance_valid(player):
		return
	if retiring_voice_players.has(player):
		retiring_voice_players.erase(player)
	player.stop()
	player.stream_paused = false
	player.stream = null
	player.pitch_scale = 1.0
	player.set_meta("voice_id", "")
	if idle_voice_players.size() < 2:
		idle_voice_players.append(player)
	else:
		player.queue_free()

func play_voice_sequence(voice_ids: Array) -> void:
	stop_voice()
	_voice_queue.clear()
	for voice_id in voice_ids:
		var id = str(voice_id)
		if _has_production_voice(id):
			_voice_queue.append(id)
	if not _voice_queue.is_empty():
		_play_next_voice()
	elif browser_voice_fallback_enabled:
		var text_parts: Array = []
		for voice_id in voice_ids:
			var id = str(voice_id)
			if voice_texts.has(id):
				text_parts.append(str(voice_texts[id]))
		_speak_text(text_parts, str(voice_ids[0]) if voice_ids.size() > 0 else "voice_sequence")

func set_browser_voice_fallback_enabled(enabled: bool) -> void:
	# Revised dialogue is subtitle-first until an explicitly matching performance exists.
	browser_voice_fallback_enabled = enabled and narrative_revision == ""

func _has_production_voice(voice_id: String) -> bool:
	if not voices.has(voice_id):
		return false
	var stream := voices[voice_id] as AudioStream
	if stream == null:
		return false
	var revision := str(stream.get_meta("narrative_revision", approved_voice_revisions.get(voice_id, "")))
	if narrative_revision != "" and revision != narrative_revision:
		return false
	if development_voice_stubs_enabled:
		return true
	# Scratch WAVs and generated tone placeholders are development material. Do
	# not silently ship them as if they were finished acting.
	return not bool(stream.get_meta("development_voice_stub", false)) and not bool(stream.get_meta("scratch_voice", false))

func get_dialogue_delivery(measure_speech: bool = true) -> Dictionary:
	if _voice_playback_paused():
		return {"playing": false, "paused": true, "amplitude": 0.0}
	if not measure_speech or not is_instance_valid(voice_player) or not voice_player.playing:
		return {"playing": false, "pending": pending_dialogue_voice != "", "amplitude": 0.0}
	var entry: Dictionary = revised_voice_entries.get(str(voice_player.get_meta("voice_id", "")), {})
	return {"playing": true, "speaker_id": str(entry.get("speaker_id", "")), "amplitude": _speech_amplitude(entry, voice_player.get_playback_position())}

func _speech_amplitude(entry: Dictionary, position_seconds: float) -> float:
	var envelope: Array = entry.get("speech_envelope", [])
	var cursor: float = position_seconds * float(entry.get("speech_envelope_hz", 30.0))
	var amplitude := 0.0
	if not envelope.is_empty():
		var index := clampi(int(cursor), 0, envelope.size() - 1)
		amplitude = lerpf(float(envelope[index]), float(envelope[mini(index + 1, envelope.size() - 1)]), fmod(cursor, 1.0))
	return amplitude

func stop_voice() -> void:
	pending_dialogue_voice = ""
	pending_dialogue_delay = 0.0
	_stop_nearby_voice()
	dialogue_review_paused = false
	_voice_queue.clear()
	_stop_browser_speech()
	if voice_player != null:
		var retiring := voice_player
		voice_player = null
		if retiring.playing and not retiring.stream_paused:
			var release := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			retiring_voice_players[retiring] = release
			release.tween_property(retiring, "volume_db", -60.0, 0.035)
			release.tween_callback(func():
				if retiring_voice_players.has(retiring):
					_retire_voice_player(retiring)
			)
		else:
			_retire_voice_player(retiring)

# A long stereo sample is expanded to several full-length buffers at registration
# on Web. Keep short cues on the browser's low-latency sample path, and mix
# the original long, looping recordings incrementally through the same buses.
static func _bind_loop(player: AudioStreamPlayer, stream: AudioStream) -> void:
	if OS.has_feature("web") and stream != null and stream.get_length() >= 12.0:
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.stream = stream

func set_music_state(state_id: String) -> void:
	if state_id.begins_with("boss_") or state_id=="ghoulkin_combat":stop_table_performance(nearby_performance_owner)
	if state_id == "record_hall":
		_prepare_event("record_page")
	if story_music_override != "" and state_id in ["greyfen_explore", "shrine_anwen", "return_report", "castle_silence", "record_hall", "assembly", "hart_glade"]:
		state_id = story_music_override
	if state_id != requested_music_state:
		music_request_generation += 1
	requested_music_state = state_id
	if music.has(state_id) and music[state_id] == null:
		music.erase(state_id)
	if not music.has(state_id):
		_build_music_state(state_id)
	if not music.has(state_id):
		return
	if state_id == music_state and is_instance_valid(music_player) and music_player.stream == music[state_id]:
		return
	if music_transition_tween != null and music_transition_tween.is_valid():
		music_transition_tween.kill()
	_cleanup_stale_music_players(music_player)
	print("AUDIO: music_state_%s" % state_id)
	music_state = state_id
	music_transition_generation += 1
	var previous := music_player
	var incoming := AudioStreamPlayer.new()
	incoming.name = "CampaignMusic_%s" % state_id
	incoming.bus = music_bus_name if music_bus_name != "" else bus_name
	_bind_loop(incoming, music[state_id])
	incoming.volume_db = -52.0
	incoming.add_to_group(MUSIC_GROUP)
	add_child(incoming)
	incoming.play()
	incoming.stream_paused = game_paused and not dialogue_active
	music_player = incoming
	var generation := music_transition_generation
	music_transition_tween = create_tween()
	music_transition_tween.set_parallel(true)
	music_transition_tween.tween_property(incoming, "volume_db", _music_volume_for(state_id), 0.85)
	if previous != null and is_instance_valid(previous):
		music_transition_tween.tween_property(previous, "volume_db", -52.0, 0.72)
		music_transition_tween.chain().tween_callback(func():
			if generation != music_transition_generation:
				return
			if is_instance_valid(previous) and previous != music_player:
				_release_player(previous)
				previous.queue_free()
		)
	music_transition_tween.finished.connect(_prune_inactive_region_streams)
	_prune_inactive_region_streams()

func _cleanup_stale_music_players(keep: AudioStreamPlayer) -> void:
	for node in get_tree().get_nodes_in_group(MUSIC_GROUP):
		if node == keep or node.get_parent() != self:
			continue
		if node is AudioStreamPlayer and is_instance_valid(node):
			_release_player(node)
			node.queue_free()

func music_player_count() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group(MUSIC_GROUP):
		if node is AudioStreamPlayer and is_instance_valid(node) and node.get_parent() == self:
			count += 1
	return count

func music_state_for_zone(zone_id: String) -> String:
	var states := {
		"greyfen": "greyfen_explore",
		"wychwood": "wychwood_tension",
		"deep_wood": "deep_wood",
		"old_mill": "ash_mill",
		"burned_farmstead": "ash_mill",
		"marsh_crossing": "marsh_crossing",
		"bandit_road": "bandit_road",
		"vargan_approach": "castle_silence",
		"vargan_court": "castle_silence",
		"record_hall": "record_hall",
		"undercroft": "undercroft",
		"assembly": "assembly",
		"hart_glade": "hart_glade",
		"ruins": "hart_glade",
	}
	return str(states.get(zone_id, "greyfen_explore"))

func play_music_cue(cue_id: String, next_state: String = "") -> void:
	print("AUDIO: music_cue_%s" % cue_id)
	_prepare_event(cue_id)
	if sounds.has(cue_id):
		play_event(cue_id, 0.015)
	if next_state != "":
		music_request_generation += 1
		var request := music_request_generation
		var timer := _create_owned_timer(0.7)
		timer.timeout.connect(func():
			if music_request_generation == request:
				set_music_state(next_state)
		)

func play_footstep(zone_id: String, on_road: bool, surface: String = "") -> void:
	var event_name := "step_road" if on_road else "step_forest"
	match surface:
		"mud": event_name = "step_mud"
		"stone": event_name = "step_stone"
		"wood": event_name = "step_wood"
		"forest": event_name = "step_forest"
		"road": event_name = "step_road"
		_:
			if zone_id == "wychwood":
				event_name = "step_forest" if not on_road else "step_mud"
	play_event_limited(event_name, 0.055, 0.11)

func play_ambient(zone_id: String, preserve_foreground: bool = false) -> void:
	var changing_zone := requested_ambient_zone != zone_id
	requested_ambient_zone = zone_id
	if changing_zone and not preserve_foreground:
		_stop_transient_cues()
		stop_voice()
	var stream := _ambient_stream(zone_id)
	if stream == null:
		# Remember the requested region, but do not publish a null-stream player.
		return
	if current_ambient_zone == zone_id and is_instance_valid(ambient_player) and ambient_player.stream == stream:
		return
	_crossfade_ambient(zone_id, stream)

func _crossfade_ambient(zone_id: String, stream: AudioStream) -> void:
	if ambient_transition_tween != null and ambient_transition_tween.is_valid():
		ambient_transition_tween.kill()
	var previous := ambient_player
	for old in ambient_players.duplicate():
		if old != previous:
			_release_player(old)
			old.queue_free()
			ambient_players.erase(old)
	var incoming := AudioStreamPlayer.new()
	incoming.name = "RegionAmbience_" + zone_id
	incoming.bus = cue_bus_name if cue_bus_name != "" else bus_name
	_bind_loop(incoming, stream)
	incoming.volume_db = -52.0
	add_child(incoming)
	ambient_players.append(incoming)
	ambient_player = incoming
	current_ambient_zone = zone_id
	ambient_accent_time = randf_range(3.5, 7.0)
	incoming.play()
	incoming.stream_paused = game_paused and not dialogue_active
	ambient_transition_tween = create_tween().set_parallel(true)
	ambient_transition_tween.tween_property(incoming, "volume_db", -30.0 if zone_id == "greyfen" else -26.5, 0.85)
	if is_instance_valid(previous):
		ambient_transition_tween.tween_property(previous, "volume_db", -52.0, 0.72)
		ambient_transition_tween.chain().tween_callback(func():
			if is_instance_valid(previous) and previous != ambient_player:
				_release_player(previous)
				ambient_players.erase(previous)
				previous.queue_free()
		)
	ambient_transition_tween.finished.connect(_prune_inactive_region_streams)
	_prune_inactive_region_streams()

func stop_zone_audio() -> void:
	music_request_generation += 1
	_stop_transient_cues()
	if ambient_transition_tween != null and ambient_transition_tween.is_valid():
		ambient_transition_tween.kill()
	for player in ambient_players:
		_release_player(player)
		if is_instance_valid(player):
			player.queue_free()
	ambient_players.clear()
	ambient_player = null
	current_ambient_zone = ""
	requested_ambient_zone = ""
	prepared_audio_zone = ""
	prepared_music_states.clear()
	prepared_encounter_state = ""
	_prune_inactive_region_streams()
	event_cooldowns.clear()

func _play_next_voice() -> void:
	if _voice_queue.is_empty():
		return
	var next_id = str(_voice_queue.pop_front())
	if voice_player != null:
		_retire_voice_player(voice_player)
		voice_player = null
	_play_voice_now(next_id)

func _build_library() -> void:
	if generated_library_ready:
		return
	generated_library_ready = true
	if use_prepared_audio:
		return
	sounds["ui"] = _tone(660.0, 0.055, 0.20)
	sounds["menu_hover"] = _tone_mix([392.0, 588.0], 0.060, 0.085, 32.0, 0.006)
	sounds["menu_click"] = _tone_mix([196.0, 392.0, 587.0], 0.110, 0.105, 24.0, 0.010)
	sounds["step"] = _footstep(0.045, 0.09, 82.0)
	sounds["step_road"] = _footstep(0.050, 0.11, 118.0)
	sounds["step_forest"] = _footstep(0.060, 0.08, 64.0)
	sounds["step_mud"] = _footstep(0.070, 0.10, 54.0)
	sounds["step_stone"] = _footstep(0.045, 0.095, 146.0)
	sounds["step_wood"] = _footstep(0.052, 0.085, 94.0)
	sounds["swing"] = _tone_mix([180.0, 238.0], 0.105, 0.17, 74.0, 0.05)
	sounds["heavy"] = _tone_mix([105.0, 154.0], 0.18, 0.24, 42.0, 0.07)
	sounds["hit"] = _impact(0.095, 0.30, 150.0)
	sounds["light_hit"] = _impact(0.080, 0.22, 190.0)
	sounds["heavy_hit"] = _impact(0.145, 0.36, 92.0)
	sounds["hurt"] = _tone_mix([92.0, 138.0], 0.18, 0.18, -28.0, 0.05)
	sounds["enemy_windup"] = _tone_mix([104.0, 142.0], 0.34, 0.15, -74.0, 0.045)
	sounds["ghoulkin_idle"] = _tone_mix([54.0, 81.0], 0.42, 0.085, -12.0, 0.055)
	sounds["ghoulkin_lunge"] = _impact(0.13, 0.25, 82.0)
	sounds["block"] = _tone_mix([230.0, 360.0], 0.105, 0.17, -115.0, 0.04)
	sounds["parry"] = _tone_mix([640.0, 920.0], 0.16, 0.16, 260.0, 0.025)
	sounds["stagger"] = _impact(0.13, 0.25, 72.0)
	sounds["death"] = _tone_mix([72.0, 47.0], 0.46, 0.19, -38.0, 0.065)
	sounds["bomb"] = _impact(0.24, 0.42, 70.0)
	sounds["potion"] = _tone_mix([360.0, 520.0], 0.20, 0.14, 80.0, 0.015)
	sounds["quest"] = _tone_mix([410.0, 615.0], 0.22, 0.12, 120.0, 0.01)
	sounds["boss"] = _tone_mix([56.0, 72.0], 0.52, 0.22, -16.0, 0.05)
	sounds["reveal"] = _tone_mix([166.0, 102.0], 0.44, 0.13, -80.0, 0.045)
	sounds["victory"] = _tone_mix([196.0, 294.0, 392.0], 0.58, 0.13, 28.0, 0.018)
	sounds["victory_return_cue"] = _tone_mix([174.0, 261.0, 349.0, 523.0], 0.92, 0.105, 18.0, 0.012)
	sounds["return_report"] = _tone_mix([220.0, 330.0, 440.0], 0.46, 0.12, 34.0, 0.012)
	sounds["tracks_found"] = _tone_mix([138.0, 206.0], 0.34, 0.11, -34.0, 0.035)
	sounds["shrine_hum"] = _tone_mix([96.0, 192.0, 288.0], 0.95, 0.060, 1.0, 0.010)
	sounds["shrine_candle"] = _tone_mix([132.0, 264.0], 0.36, 0.045, 3.0, 0.040)
	sounds["shrine_bell"] = _tone_mix([294.0, 440.0], 0.62, 0.075, -8.0, 0.008)
	sounds["oathfire_sheathe"] = _tone_mix([180.0,240.0],0.16,0.10,70.0,0.025)
	sounds["oathfire_charge"] = _tone_mix([110.0,220.0,440.0],0.72,0.12,180.0,0.035)
	sounds["oathfire_release"] = _tone_mix([92.0,184.0,368.0,736.0],0.44,0.24,-80.0,0.055)
	sounds["village_life"] = _tone_mix([128.0, 171.0], 0.28, 0.055, 14.0, 0.030)
	sounds["village_crow"] = _tone_mix([690.0, 510.0], 0.18, 0.065, -250.0, 0.018)
	sounds["cloth_wind"] = _noise(0.32, 0.055)
	sounds["wychwood_drop"] = _tone_mix([62.0, 48.0], 0.40, 0.10, -36.0, 0.020)
	sounds["wychwood_tension"] = _tone_mix([62.0, 86.0, 129.0], 0.78, 0.085, -22.0, 0.052)
	sounds["river_current"] = _tone_mix([42.0, 63.0, 94.0], 0.52, 0.105, 3.0, 0.028)
	sounds["forge_hammer"] = _impact(0.095, 0.18, 182.0)
	sounds["forest_breath"] = _tone_mix([38.0, 57.0, 76.0], 0.46, 0.060, -8.0, 0.020)
	sounds["stone_room"] = _tone_mix([44.0, 66.0, 99.0], 0.42, 0.050, -4.0, 0.012)
	sounds["portal_ash"] = _noise(0.28, 0.045)
	sounds["portal_ready"] = _tone_mix([196.0, 294.0, 441.0], 0.32, 0.11, 54.0, 0.008)
	sounds["portal_travel"] = _tone_mix([92.0, 184.0, 368.0], 0.38, 0.16, 96.0, 0.014)
	sounds["portal_error"] = _tone_mix([72.0, 54.0], 0.24, 0.10, -28.0, 0.012)

const RECORDED_RPG := {
	"wood_contact":["creak1.ogg", "creak2.ogg"], "stone_contact":["footstep00.ogg", "footstep01.ogg"], "foliage_contact":["cloth1.ogg", "cloth2.ogg"],
	"step_road": ["footstep00.ogg", "footstep01.ogg", "footstep02.ogg", "footstep03.ogg"],
	"step_forest": ["footstep04.ogg", "footstep05.ogg", "footstep06.ogg"],
	"step_mud": ["footstep07.ogg", "footstep08.ogg", "footstep09.ogg"],
	"step_stone": ["footstep00.ogg", "footstep01.ogg", "footstep02.ogg", "footstep03.ogg"],
	"swing": ["knifeSlice.ogg", "knifeSlice2.ogg"], "heavy": ["drawKnife2.ogg", "drawKnife3.ogg"],
	"light_hit": ["metalClick.ogg", "metalPot2.ogg"], "heavy_hit": ["metalPot1.ogg", "metalPot3.ogg"],
	"block": ["metalClick.ogg", "metalLatch.ogg"], "parry": ["metalLatch.ogg", "metalPot2.ogg"],
	"oathfire_sheathe": ["drawKnife1.ogg"], "cloth_wind": ["cloth1.ogg", "cloth2.ogg", "cloth3.ogg"],
	"village_life": ["creak1.ogg", "creak2.ogg"],
}
const RECORDED_AUTHORED := {
	"reed_choir_call": "reed_choir_call.ogg", "inkblind_brush": "inkblind_brush.ogg",
	"flesh_contact":"flesh_cut.ogg", "arrow_contact":"arrow_pierce.ogg", "wood_contact":"forest_twigs.ogg",
	"step_wood": "wood_step.ogg", "light_hit": "sword_clash_light.ogg", "heavy_hit": "sword_clash_heavy.ogg",
	"parry": "sword_clash_light.ogg", "oathfire_sheathe": "sword_sheathe.ogg",
	"forge_hammer": "forge_hammer.ogg", "river_current": "river_current.ogg", "record_page": "record_page.ogg",
	"village_crow": "village_crow.ogg", "ghoulkin_idle": "ghoul_breath.ogg", "enemy_windup": "ghoul_breath.ogg",
	"ghoulkin_lunge": "ghoul_attack.ogg", "stagger": "ghoul_hit.ogg", "death": "ghoul_death.ogg",
	"oathfire_charge": "oathfire_charge.ogg", "oathfire_release": "oathfire_release.ogg",
	"shrine_candle": "candle_light.ogg", "potion": "potion_uncork.ogg", "wychwood_drop": "forest_twigs.ogg",
}

func _build_recorded_library() -> void:
	# Registration is cheap; decoding belongs to menu/opening/region preparation.
	recorded_library_ready = true

func _prepare_recorded_event(event_name: String) -> void:
	if not runtime_file_assets_available or recorded_requests.has(event_name):
		return
	recorded_requests[event_name] = true
	var variants: Array = []
	if RECORDED_RPG.has(event_name):
		variants = _load_streams("res://assets_external/audio/rpg/", RECORDED_RPG[event_name])
	if RECORDED_AUTHORED.has(event_name):
		var authored := _load_audio_stream("res://assets_external/audio/authored/" + str(RECORDED_AUTHORED[event_name]))
		if authored != null:
			variants = [authored]
	var ui_path := str({"menu_hover": "rollover2.wav", "menu_click": "click3.wav"}.get(event_name, ""))
	if ui_path != "":
		var ui := _load_audio_stream("res://assets_external/audio/ui/" + ui_path)
		if ui != null:
			variants = [ui]
	if not variants.is_empty():
		recorded_variants[event_name] = variants

func _load_streams(root_path: String, file_names: Array) -> Array:
	var streams: Array = []
	for file_name in file_names:
		var stream := _load_audio_stream(root_path + str(file_name))
		if stream != null:
			streams.append(stream)
	return streams

func _load_audio_stream(path: String) -> AudioStream:
	# Split Web packs are mounted after the base PCK. Avoid invoking load() for
	# an optional stream that is not present in the currently mounted pack;
	# this keeps packed startup free of false missing-resource errors.
	if not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as AudioStream

func _build_voice_library() -> void:
	if voice_library_ready:
		return
	voice_library_ready = true
	approved_voice_revisions.clear()
	revised_voice_entries.clear()
	dialogue_voice_keys.clear()
	generated_current_recordings_allowed = false
	if not narrative_revision.is_empty() and voice_index.open_index():
		generated_current_recordings_allowed = voice_index.generated_allowed
		return
	if FileAccess.file_exists("res://voice_production_manifest.json"):
		var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://voice_production_manifest.json"))
		if typeof(manifest) == TYPE_DICTIONARY:
			generated_current_recordings_allowed = bool(manifest.get("allow_generated_current_recordings", false))
			var entries = manifest.get("lines", [])
			if typeof(entries) == TYPE_ARRAY:
				for entry in entries:
					if typeof(entry) == TYPE_DICTIONARY:
						approved_voice_revisions[str(entry.get("id", ""))] = str(entry.get("narrative_revision", ""))
						_register_revised_voice_entry(str(entry.get("id", "")), entry)
			elif typeof(entries) == TYPE_DICTIONARY:
				for id in entries:
					if typeof(entries[id]) == TYPE_DICTIONARY:
						approved_voice_revisions[str(id)] = str(entries[id].get("narrative_revision", ""))
						_register_revised_voice_entry(str(id), entries[id])
	if narrative_revision != "":
		# Missing, stale or unlisted performances leave subtitles authoritative.
		return
	voice_texts["voice_sister_anwen_test"] = "Sister Anwen: The road remembers every oath broken upon it."
	voice_texts["voice_player_test"] = "Player: Then I will hear what the dead have to say."
	voice_texts["voice_sister_anwen_greeting_01"] = "Keep your blade low in Greyfen, hunter. Fear already has hands around every throat here."
	voice_texts["voice_sister_anwen_road_warning_01"] = "The old road has taken three men and returned none whole. That is not hunger. Hunger is honest."
	voice_texts["voice_sister_anwen_wychwood_warning_01"] = "Look for the cart, the clawed mud, and the black feathers. If you find them together, come back before you chase the dark farther."
	voice_texts["voice_sister_anwen_report_01"] = "Then it was called here. Greyfen owes you coin, and more truth than I can bear tonight."
	voice_texts["voice_player_accept_contract_01"] = "I'll take the road."
	voice_texts["voice_player_clue_observation_01"] = "These tracks were dragged through blood."
	voice_texts["voice_player_ghoulkin_death_01"] = "That thing was not hunting alone."
	voice_texts["voice_player_return_report_01"] = "Back to Greyfen. Anwen needs to hear this."
	voices["voice_sister_anwen_greeting_01"] = _voice_stub([146.0, 174.0, 130.0], 1.15, 0.060)
	voices["voice_sister_anwen_road_warning_01"] = _voice_stub([132.0, 121.0, 154.0, 118.0], 1.35, 0.056)
	voices["voice_sister_anwen_wychwood_warning_01"] = _voice_stub([116.0, 138.0, 104.0, 126.0], 1.45, 0.054)
	voices["voice_sister_anwen_report_01"] = _voice_stub([128.0, 108.0, 145.0, 96.0], 1.30, 0.058)
	voices["voice_player_accept_contract_01"] = _voice_stub([96.0, 111.0, 90.0], 0.82, 0.070)
	voices["voice_player_clue_observation_01"] = _voice_stub([88.0, 102.0, 80.0], 0.95, 0.062)
	voices["voice_player_ghoulkin_death_01"] = _voice_stub([82.0, 74.0, 101.0], 1.05, 0.068)
	voices["voice_player_return_report_01"] = _voice_stub([92.0, 108.0, 86.0], 0.96, 0.064)
	voices["voice_sister_anwen_test"] = _voice_stub([146.0, 172.0, 122.0, 158.0], 1.45, 0.085)
	voices["voice_player_test"] = _voice_stub([92.0, 110.0, 84.0, 104.0], 1.20, 0.090)
	var campaign_lines := {
		"voice_senn_confession":"I barred the road. Halvern refused. They hanged him before dawn.",
		"voice_halvern_witness":"Do not call me loyal. I obeyed until obedience became murder.",
		"voice_edric_ledger":"I inherited the proof, then chose every morning not to open it.",
		"voice_anwen_confession":"The shrine taught Greyfen how to forget. I kept that teaching alive.",
		"voice_mira_ash":"Medicine made the knowing useful. It did not make it clean.",
		"voice_rook_road":"Roads do not lie. People redraw them until they do.",
		"voice_kael_names":"Bram. Sella. Oren. These names are not weapons.",
		"voice_hart_choice":"Ask which debt you are willing to carry awake.",
		"voice_kael_witness":"The dead were denied names. Tonight Greyfen will hear them.",
		"voice_kael_mercy":"Truth without mercy makes another road of bodies.",
		"voice_kael_duty":"No one else inherits this chain. It ends with me.",
		"voice_kael_ash":"A witness can die. What it witnessed cannot.",
		"voice_elna_bell":"My Harl is dead, but the bell still knows his hand.",
		"voice_tor_iron":"Iron remembers the shape of every fire.",
		"voice_oren_thread":"The thread is small enough for a child to trust.",
		"voice_sella_record":"Sella carried flour, needles, and a letter she never sent."
	}
	for voice_id in campaign_lines:
		voice_texts[voice_id] = campaign_lines[voice_id]
		voices[voice_id] = _voice_stub([102.0, 118.0, 94.0], 1.05, 0.055)
	if runtime_file_assets_available:
		_load_scratch_voice_library()

func _load_scratch_voice_library() -> void:
	if not runtime_file_assets_available:
		return
	var root_path := "res://assets_external/audio/voices/scratch/"
	for voice_id in voice_texts.keys():
		var path := root_path + str(voice_id) + ".wav"
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				stream.set_meta("scratch_voice_path", path)
				stream.set_meta("scratch_voice", true)
				voices[voice_id] = stream

func _canonical_voice_speaker(speaker: String) -> String:
	return preload("res://scripts/core/indexed_voice_takes.gd").canonical_speaker(speaker)

func _same_voice_speaker(first: String, second: String) -> bool:
	return not first.strip_edges().is_empty() and _canonical_voice_speaker(first) == _canonical_voice_speaker(second)

func _exact_voice_key(speaker: String, text: String) -> String:
	return (_canonical_voice_speaker(speaker) + "|" + text).sha256_text()

func _register_revised_voice_entry(id: String, entry: Dictionary) -> void:
	if id == "" or str(entry.get("narrative_revision", "")) != narrative_revision:
		return
	var authored := bool(entry.get("human_reviewed", false)) and str(entry.get("status", "")) not in ["scratch", "draft"]
	var generated_current := generated_current_recordings_allowed and str(entry.get("production_mode", "")) == "generated" and str(entry.get("review_status", "")) in ["not_performed_user_requested", "pending_listening_review"]
	if not authored and not generated_current:
		return
	var path := str(entry.get("path", entry.get("audio_path", "")))
	if not path.begins_with("res://assets_external/audio/voices/"):
		return
	var speaker := str(entry.get("speaker_id", "")).strip_edges()
	var text := str(entry.get("text", "")).strip_edges()
	if text == "" or speaker == "":
		return
	var text_hash := str(entry.get("text_sha256", text.sha256_text()))
	if text_hash != text.sha256_text():
		return
	revised_voice_entries[id] = entry.duplicate()
	dialogue_voice_keys[_exact_voice_key(speaker, text)] = id

func _build_music_library() -> void:
	for state_id in ["main_menu", "greyfen_explore", "shrine_anwen", "wychwood_tension", "ghoulkin_combat", "return_report", "castle_silence", "deep_wood", "ash_mill", "marsh_crossing", "bandit_road", "record_hall", "undercroft", "assembly", "hart_glade", "boss_bell_eater", "boss_rootbound_colossus", "boss_ashwing", "boss_halvern_boss", "boss_white_hart_avatar"]:
		_build_music_state(state_id)

func _build_music_state(state_id: String) -> void:
	if not use_prepared_audio and AUTHORIZED_ARRANGEMENTS.has(state_id):
		var source := "res://assets_external/audio/story_score/arrangements/%s.ogg" % str(AUTHORIZED_ARRANGEMENTS[state_id])
		var arrangement := load(source) as AudioStreamOggVorbis
		if arrangement == null:
			push_error("Approved production music cannot be built: " + source)
			return
		arrangement.loop = true
		music[state_id] = arrangement
		return
	if state_id in STORY_SCORE_STATES:
		var stream: AudioStream = null
		if runtime_file_assets_available:
			var path := STORY_SCORE_PATH + state_id + ".wav"
			if ResourceLoader.exists(path):
				stream = _load_audio_stream(path)
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		if stream != null:
			music[state_id] = stream
		else:
			var fallback := str({"story_road":"greyfen_explore", "story_names":"record_hall", "story_renewal":"undercroft", "ending_witness":"assembly", "ending_mercy":"hart_glade", "ending_duty":"shrine_anwen", "ending_ash":"castle_silence", "ending_concord":"assembly", "ending_open_road":"hart_glade"}.get(state_id, "greyfen_explore"))
			var fallback_stream: AudioStream = prepared_audio.stream("music", fallback)
			if fallback_stream != null:
				music[state_id] = fallback_stream
		return
	if use_prepared_audio:
		var stream: AudioStream = prepared_audio.stream("music", state_id)
		if stream != null:
			music[state_id] = stream
		return
	match state_id:
		"main_menu": music[state_id] = _music_loop([55.0, 82.0, 110.0, 165.0], 6.4, 0.050, 0.016)
		"greyfen_explore": music[state_id] = _music_loop([73.0, 110.0, 146.0], 6.0, 0.060, 0.012)
		"shrine_anwen": music[state_id] = _music_loop([88.0, 132.0, 176.0, 264.0], 5.6, 0.052, 0.008)
		"wychwood_tension": music[state_id] = _music_loop([46.0, 69.0, 92.0], 6.2, 0.070, 0.020)
		"ghoulkin_combat": music[state_id] = _music_loop([54.0, 81.0, 108.0, 162.0], 3.8, 0.095, 0.018)
		"return_report": music[state_id] = _music_loop([66.0, 99.0, 148.0], 5.2, 0.056, 0.010)
		"castle_silence": music[state_id] = _music_loop([49.0, 73.5, 98.0, 147.0], 6.6, 0.048, 0.009)
		"deep_wood": music[state_id] = _music_loop([41.0, 61.5, 82.0, 123.0], 6.8, 0.052, 0.014)
		"ash_mill": music[state_id] = _music_loop([58.0, 87.0, 116.0], 6.4, 0.050, 0.011)
		"marsh_crossing": music[state_id] = _music_loop([43.0, 64.5, 96.0], 7.0, 0.046, 0.018)
		"bandit_road": music[state_id] = _music_loop([62.0, 93.0, 124.0, 186.0], 5.8, 0.056, 0.012)
		"record_hall": music[state_id] = _music_loop([52.0, 78.0, 104.0, 156.0], 7.2, 0.043, 0.008)
		"undercroft": music[state_id] = _music_loop([38.0, 57.0, 76.0], 7.4, 0.050, 0.016)
		"assembly": music[state_id] = _music_loop([69.0, 103.5, 138.0, 207.0], 6.6, 0.048, 0.007)
		"hart_glade": music[state_id] = _music_loop([77.0, 115.5, 154.0, 231.0], 7.2, 0.052, 0.010)
		"boss_bell_eater": music[state_id] = _music_loop([43.0, 57.0, 86.0, 129.0], 4.1, 0.108, 0.024)
		"boss_rootbound_colossus": music[state_id] = _music_loop([38.0, 51.0, 76.0, 114.0], 4.8, 0.102, 0.030)
		"boss_ashwing": music[state_id] = _music_loop([49.0, 73.0, 98.0, 147.0], 3.9, 0.112, 0.026)
		"boss_halvern_boss": music[state_id] = _music_loop([61.0, 91.0, 122.0, 183.0], 4.4, 0.088, 0.012)
		"boss_white_hart_avatar": music[state_id] = _music_loop([55.0, 82.0, 110.0, 165.0], 5.0, 0.082, 0.020)

func _ambient_stream(zone_id: String) -> AudioStream:
	if not ambient_streams.has(zone_id) or ambient_streams[zone_id] == null:
		var stream: AudioStream = null
		if runtime_file_assets_available and AUTHORED_AMBIENCE.has(zone_id):
			stream = _load_audio_stream("res://assets_external/audio/authored/" + str(AUTHORED_AMBIENCE[zone_id]))
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
		ambient_streams[zone_id] = stream if stream != null else _build_ambient_stream(zone_id)
	return ambient_streams[zone_id] as AudioStream

func _build_ambient_stream(zone_id: String) -> AudioStreamWAV:
	if use_prepared_audio:
		var stream: AudioStream = prepared_audio.stream("ambience", zone_id)
		return stream as AudioStreamWAV if stream != null else prepared_audio.stream("ambience", "default") as AudioStreamWAV
	if zone_id == "greyfen":
		return _ambient_mix([86.0, 146.0, 213.0], 2.6, 0.026, 0.0)
	if zone_id == "wychwood":
		return _ambient_mix([46.0, 73.0, 111.0], 3.0, 0.030, 0.0)
	if zone_id in ["deep_wood", "marsh_crossing"]:
		return _ambient_mix([38.0, 57.0, 91.0], 3.2, 0.026, 0.008)
	if zone_id in ["cemetery", "chapel"]:
		return _ambient_mix([42.0, 63.0, 94.0], 3.5, 0.023, 0.004)
	if zone_id in ["vargan_approach", "vargan_court", "record_hall", "undercroft"]:
		return _ambient_mix([44.0, 66.0, 99.0], 3.0, 0.022, 0.004)
	if zone_id == "hart_glade":
		return _ambient_mix([52.0, 78.0, 117.0], 3.4, 0.024, 0.003)
	return _ambient_mix([70.0], 2.2, 0.030, 0.0)

func _volume_for(event_name: String) -> float:
	if event_name == "voice":
		return -5.0
	if event_name.begins_with("step"):
		return -19.0
	if event_name == "ui":
		return -12.0
	if event_name == "menu_hover":
		return -24.0
	if event_name == "menu_click":
		return -17.0
	if event_name == "boss":
		return -7.0
	if event_name in ["shrine_hum", "shrine_candle", "cloth_wind", "village_crow", "village_life", "forest_breath", "stone_room"]:
		return -21.0
	if event_name in ["river_current", "forge_hammer", "portal_ash"]:
		return -19.5
	if event_name in ["record_page", "mira_bowl_set_down"]:
		return -21.0
	if event_name == "shrine_bell":
		return -18.0
	if event_name in ["portal_ready", "portal_travel", "portal_error"]:
		return -15.5
	if event_name in ["wychwood_tension", "wychwood_drop", "tracks_found", "return_report", "victory_return_cue"]:
		return -13.0
	if event_name == "ghoulkin_idle":
		return -16.0
	if event_name in ["enemy_windup", "death", "victory", "heavy_hit"]:
		return -10.5
	return -9.0

func _music_volume_for(state_id: String) -> float:
	if state_id.begins_with("boss_"):
		return -12.5
	if state_id == "ghoulkin_combat":
		return -11.0
	if state_id == "shrine_anwen":
		return -17.0
	if state_id == "wychwood_tension":
		return -14.0
	if state_id == "return_report":
		return -15.0
	if state_id == "main_menu":
		return -18.0
	if state_id in ["record_hall", "undercroft"]:
		return -18.0
	if state_id in ["assembly", "hart_glade"]:
		return -15.5
	return -16.0

func _speak_voice_id(voice_id: String) -> bool:
	if not voice_texts.has(voice_id):
		return false
	return _speak_text([str(voice_texts[voice_id])], voice_id)

func _speak_text(text_parts: Array, debug_id: String) -> bool:
	if text_parts.is_empty():
		return false
	var text = ""
	for part in text_parts:
		if text != "":
			text += " "
		text += str(part)
	if not OS.has_feature("web"):
		print("AUDIO: browser_speech_unavailable_%s" % debug_id)
		return false
	var escaped_text = JSON.stringify(text)
	var volume = clamp(master_volume_linear, 0.0, 1.0)
	var feminine = debug_id.contains("sister") or debug_id.contains("anwen") or debug_id.contains("mira") or debug_id.contains("elna")
	var pitch = 0.84 if feminine else (0.89 if debug_id.contains("hart") else 0.94)
	var rate = 0.88 if feminine else (0.82 if debug_id.contains("hart") else 0.94)
	var js = """
(function() {
	if (!('speechSynthesis' in window) || typeof SpeechSynthesisUtterance === 'undefined') {
		return false;
	}
	window.speechSynthesis.cancel();
	var utterance = new SpeechSynthesisUtterance(%s);
	utterance.volume = %f;
	utterance.pitch = %f;
	utterance.rate = %f;
	var voices = window.speechSynthesis.getVoices();
	var feminine = %s;
	var preferred = voices.filter(function(v) {
		return /^en(-|_)/i.test(v.lang) && feminine === /(female|susan|samantha|hazel|zira|aria|google uk english female)/i.test(v.name);
	});
	if (preferred.length > 0) {
		utterance.voice = preferred[0];
	}
	window.speechSynthesis.speak(utterance);
	return true;
})()
""" % [escaped_text, volume, pitch, rate, "true" if feminine else "false"]
	var spoken = JavaScriptBridge.eval(js, true)
	if bool(spoken):
		print("AUDIO: %s" % debug_id)
		return true
	print("AUDIO: browser_speech_failed_%s" % debug_id)
	return false

func _stop_browser_speech() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("if ('speechSynthesis' in window) { window.speechSynthesis.cancel(); }", false)

func _play_ambient_accent() -> void:
	if current_ambient_zone == "greyfen":
		var roll = randf()
		if roll > 0.72:
			play_event_limited("village_crow", 14.0, 0.08)
		elif roll > 0.38:
			play_event("village_life", 0.05)
		else:
			play_event("cloth_wind", 0.04)
		ambient_accent_time = randf_range(6.5, 12.5)
	elif current_ambient_zone == "wychwood":
		play_event_limited("ghoulkin_idle" if randf() > 0.62 else "cloth_wind", 0.35, 0.05)
		ambient_accent_time = randf_range(5.0, 9.0)
	elif current_ambient_zone in ["cemetery", "chapel"]:
		if randf() > 0.78:
			play_event_limited("shrine_bell", 0.45, 0.04)
		else:
			play_event_limited("shrine_candle" if randf() > 0.45 else "cloth_wind", 0.25, 0.04)
		ambient_accent_time = randf_range(6.5, 12.0)
	elif current_ambient_zone in ["record_hall", "undercroft"]:
		play_event_limited("wychwood_drop" if randf() > 0.58 else "cloth_wind", 0.30, 0.04)
		ambient_accent_time = randf_range(7.0, 13.0)
	elif current_ambient_zone in ["vargan_approach", "vargan_court", "assembly"]:
		play_event_limited("cloth_wind", 0.25, 0.04)
		ambient_accent_time = randf_range(8.0, 14.0)
	elif current_ambient_zone == "hart_glade":
		play_event_limited("shrine_hum" if randf() > 0.64 else "cloth_wind", 0.30, 0.03)
		ambient_accent_time = randf_range(8.0, 15.0)
	else:
		ambient_accent_time = randf_range(8.0, 14.0)

func _tone(freq: float, seconds: float, amp: float, sweep: float = 0.0) -> AudioStreamWAV:
	var mix_rate = 11025
	var frames = int(seconds * mix_rate)
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t = float(i) / float(mix_rate)
		var env = 1.0 - float(i) / float(max(frames, 1))
		var current = freq + sweep * t
		var sample = int(sin(TAU * current * t) * amp * env * 32767.0)
		data.encode_s16(i * 2, sample)
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	stream.set_meta("development_voice_stub", true)
	return stream

func _noise(seconds: float, amp: float) -> AudioStreamWAV:
	var mix_rate = 11025
	var frames = int(seconds * mix_rate)
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var env = 1.0 - float(i) / float(max(frames, 1))
		var sample = int(randf_range(-1.0, 1.0) * amp * env * 32767.0)
		data.encode_s16(i * 2, sample)
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream

func _tone_mix(freqs: Array, seconds: float, amp: float, sweep: float = 0.0, noise_amp: float = 0.0) -> AudioStreamWAV:
	var mix_rate = 11025
	var frames = int(seconds * mix_rate)
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t = float(i) / float(mix_rate)
		var env = pow(1.0 - float(i) / float(max(frames, 1)), 1.35)
		var sample_value = 0.0
		for j in range(freqs.size()):
			var current = float(freqs[j]) + sweep * t * (1.0 + 0.18 * float(j))
			sample_value += sin(TAU * current * t) / float(max(freqs.size(), 1))
		sample_value = sample_value * amp
		if noise_amp > 0.0:
			sample_value += randf_range(-noise_amp, noise_amp)
		data.encode_s16(i * 2, int(clamp(sample_value * env, -1.0, 1.0) * 32767.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream

func _footstep(seconds: float, amp: float, thud_freq: float) -> AudioStreamWAV:
	var mix_rate = 11025
	var frames = int(seconds * mix_rate)
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t = float(i) / float(mix_rate)
		var env = pow(1.0 - float(i) / float(max(frames, 1)), 2.4)
		var thud = sin(TAU * thud_freq * t) * amp
		var grit = randf_range(-amp * 0.55, amp * 0.55)
		data.encode_s16(i * 2, int(clamp((thud + grit) * env, -1.0, 1.0) * 32767.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream

func _impact(seconds: float, amp: float, thud_freq: float) -> AudioStreamWAV:
	var mix_rate = 11025
	var frames = int(seconds * mix_rate)
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t = float(i) / float(mix_rate)
		var env = pow(1.0 - float(i) / float(max(frames, 1)), 1.8)
		var thud = sin(TAU * thud_freq * t) * amp
		var crack = randf_range(-amp, amp) * 0.45
		data.encode_s16(i * 2, int(clamp((thud + crack) * env, -1.0, 1.0) * 32767.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream

func _ambient_mix(freqs: Array, seconds: float, tone_amp: float, noise_amp: float) -> AudioStreamWAV:
	var mix_rate = 11025
	var frames = int(seconds * mix_rate)
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t = float(i) / float(mix_rate)
		var slow_env = 0.72 + 0.28 * sin(TAU * 0.23 * t)
		var sample_value = 0.0
		for j in range(freqs.size()):
			sample_value += sin(TAU * float(freqs[j]) * t) / float(max(freqs.size(), 1))
		# White-noise samples in this continuous stream were heard as static.
		var drift = sin(TAU * 0.37 * t) * noise_amp * 0.18
		sample_value = sample_value * tone_amp * slow_env + drift
		data.encode_s16(i * 2, int(clamp(sample_value, -1.0, 1.0) * 32767.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream

func _voice_stub(freqs: Array, seconds: float, amp: float) -> AudioStreamWAV:
	# Subtitles and browser speech are authoritative. Keep a tiny silent fallback
	# instead of synthesizing seconds of placeholder speech during startup.
	var mix_rate = 11025
	var data = PackedByteArray([0, 0])
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream

func _music_loop(freqs: Array, seconds: float, tone_amp: float, noise_amp: float) -> AudioStreamWAV:
	var mix_rate = 11025
	var frames = int(seconds * mix_rate)
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t = float(i) / float(mix_rate)
		var slow = 0.64 + 0.36 * sin(TAU * 0.17 * t)
		var pulse = 0.82 + 0.18 * max(0.0, sin(TAU * 0.72 * t))
		var sample_value = 0.0
		for j in range(freqs.size()):
			sample_value += sin(TAU * float(freqs[j]) * t) / float(max(freqs.size(), 1))
		var drift = sin(TAU * 0.19 * t) * noise_amp * 0.16
		sample_value = sample_value * tone_amp * slow * pulse + drift
		data.encode_s16(i * 2, int(clamp(sample_value, -1.0, 1.0) * 32767.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream
