extends RefCounted
## Owns the field panel's focus pause, never a menu or a journey transition.
var held := false
var focused := true
var window_focused := true
var suspended := false
var _paused_audio := false

func foreground() -> bool:
	return focused and window_focused and not suspended

func observe(what: int, game: Node) -> void:
	match what:
		Node.NOTIFICATION_APPLICATION_FOCUS_OUT: focused = false
		Node.NOTIFICATION_APPLICATION_FOCUS_IN: focused = true
		Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT: window_focused = false
		Node.NOTIFICATION_WM_WINDOW_FOCUS_IN: window_focused = true
		Node.NOTIFICATION_APPLICATION_PAUSED: suspended = true
		Node.NOTIFICATION_APPLICATION_RESUMED: suspended = false
		_: return
	if foreground() or held or game.get_tree().paused: return
	var manager: Node = game.input_router.settings_manager
	if manager != null and not bool(manager.settings.get("pause_on_focus_loss", true)): return
	if has_other_owner(game): return
	# Mark ownership before synchronous SceneTree pause notifications reach the station.
	held = true
	if is_instance_valid(game.audio) and not bool(game.audio.get("game_paused")):
		_paused_audio = true
		game.audio.set_game_paused(true)
	game.get_tree().paused = true

func release(game: Node) -> void:
	if not held: return
	held = false
	if is_instance_valid(game) and game.is_inside_tree() and not has_other_owner(game):
		if game.get_tree().paused: game.get_tree().paused = false
		if _paused_audio and is_instance_valid(game.audio): game.audio.set_game_paused(false)
	_paused_audio = false

func has_other_owner(game: Node) -> bool:
	if not is_instance_valid(game.input_router): return true
	var context: String = game.input_router.get_context()
	return context not in ["field_work", "gameplay", "transition"] or bool(game.get("paused_by_menu")) or (is_instance_valid(game.hud) and game.hud._gameplay_surface_blocked())
