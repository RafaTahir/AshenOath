extends RefCounted

## Stable identities on actually displayed Painted Crow history rows.
const PREFIX := "scene:painted_crow:"
const SHOTS := {
	"0":[0,"Oren’s painted crow"],
	"oren_beneath_the_wagon":[0,"Oren looks up from the crow"],
	"brams_breakfast":[0,"Bram raises his loaf"],
	"1":[1,"At the washbasin"],
	"orens_thumbnail":[1,"The paint under Oren’s thumbnail"],
	"leaving_the_yard":[1,"Oren waves to the window"],
	"turned_cuff":[1,"Sella turns Oren’s cuff"],
	"porch":[2,"Oren on the shrine porch"],
	"2":[2,"Anwen ties the knot"],
	"shrine_hand":[2,"Anwen’s hand on Sella’s arm"],
	"shrine_sella":[2,"Sella looks up at Anwen"],
	"3":[3,"At the gate"],
	"gate_threads":[3,"Sella tests the two threads"],
	"under_anwens_shawl":[4,"Sella holds Oren on the road"],
	"4":[4,"The mare at the old stones"],
	"keep_it_covered":[4,"Sella covers Oren’s hand"]
}

static func identity(row: Dictionary) -> String:
	if row.get("kind") != "scene" or not row.get("text") is String or str(row.text).strip_edges().is_empty(): return ""
	var source := str(row.get("source_id",""))
	if not source.begins_with(PREFIX): return ""
	var key := source.trim_prefix(PREFIX)
	return key if SHOTS.has(key) else ""

static func reached(state: Node, key: String) -> bool:
	if not SHOTS.has(key) or not is_instance_valid(state): return false
	var edition: Variant = state.get_flag("novel_edition",0)
	if not (edition is int or edition is float) or float(edition)!=1.: return false
	var closed: Variant = state.get_flag("novel_prologue_closed",false)
	if closed is bool and closed: return true
	var cursor: Variant = state.get_flag("novel_prologue_cursor",0)
	if not (cursor is int or cursor is float) or not is_finite(float(cursor)) or float(cursor) != floorf(float(cursor)): return false
	return int(cursor) >= int(SHOTS[key][0]) and int(cursor) <= 4
