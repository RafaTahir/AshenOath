extends RefCounted

const FLAG := "journal_pinned_visit"

static func current(state: Node) -> Dictionary:
	if state == null: return {}
	var value: Variant = state.get_flag(FLAG, {})
	if not value is Dictionary or not value.get("id") is String or not value.get("title") is String: return {}
	if not str(value.id).begins_with("visit:") or str(value.title).is_empty(): return {}
	return value

static func keep(state: Node, visit: Dictionary) -> void:
	state.set_flag(FLAG, {"id":str(visit.id), "title":str(visit.title)})

static func release(state: Node, id: String) -> bool:
	if current(state).get("id", "") != id: return false
	state.set_flag(FLAG, {})
	return true
