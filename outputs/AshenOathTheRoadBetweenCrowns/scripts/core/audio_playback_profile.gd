extends RefCounted

# A long stereo sample is expanded to several full-length buffers at registration
# on Web. Keep short cues on the browser's low-latency sample path, and mix
# the original long, looping recordings incrementally through the same buses.
static func make_loop(label: String, output_bus: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = label
	player.bus = output_bus
	if OS.has_feature("web") and stream != null and stream.get_length() >= 12.0:
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.stream = stream
	player.volume_db = -52.0
	return player

static func event_db(event_name: String) -> float:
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

static func music_db(state_id: String) -> float:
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
