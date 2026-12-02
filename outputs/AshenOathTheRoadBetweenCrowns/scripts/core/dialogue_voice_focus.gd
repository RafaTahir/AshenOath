extends RefCounted

## Platforms can report application and main-window focus independently.
## When both arrive, each matching return releases only its own hold.
var enabled := true
var _application_away := false
var _window_away := false
var held: bool:
	get: return enabled and (_application_away or _window_away)

func observe(what: int) -> bool:
	var previous := held
	match what:
		Node.NOTIFICATION_APPLICATION_FOCUS_OUT: _application_away = true
		Node.NOTIFICATION_APPLICATION_FOCUS_IN: _application_away = false
		Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT: _window_away = true
		Node.NOTIFICATION_WM_WINDOW_FOCUS_IN: _window_away = false
		_: return false
	return held != previous
