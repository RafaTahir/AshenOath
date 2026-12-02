extends RefCounted

const SCENE := "above_the_flour"
const STATION := "novel_above_the_flour_1"
const ROOM := "A room above the flour store"

## The first receipt is carrying up the spare blanket. The shutter is a later action.
static func offered(state: Node) -> bool:
	return _step(state) >= 1

static func settled(state: Node) -> bool:
	return _step(state) >= 2

static func _step(state: Node) -> int:
	if state == null: return 0
	var edition: Variant = state.get_flag("novel_edition", 0)
	if typeof(edition) not in [TYPE_INT, TYPE_FLOAT] or float(edition) != 1.0: return 0
	var done: Variant = state.get_flag("novel_done_above_the_flour", false)
	if typeof(done) == TYPE_BOOL and done: return 2
	var step: Variant = state.get_flag("novel_step_above_the_flour", 0)
	if typeof(step) not in [TYPE_INT, TYPE_FLOAT]: return 0
	return clampi(int(step), 0, 2)

static func journal_entry() -> Dictionary:
	return {"id":"preparation:flour_store_lodging", "title":ROOM,
		"body":"Nessa offered you the bed by the window. Use the flour-store door on Greyfen’s cart road to rest for half an hour, until morning or until evening.",
		"zone":"greyfen", "destination_zone":"greyfen", "target_ids":[STATION],
		"target_labels":{STATION:"The flour-store door"}}
