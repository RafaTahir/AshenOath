extends RefCounted

# Seen from the village path (-Z), the shelf's two supports are at the back (+Z).
# Facing the shelf, the player's left is +X. Save indices always run from -X to +X.
const ORDER := [2, 1, 0, 5, 4, 3]
const NAMES := ["Front right", "Front center", "Front left", "Back right", "Back center", "Back left"]

static func position_name(slot: int) -> String:
	return str(NAMES[slot]) if slot >= 0 and slot < NAMES.size() else ""

static func offset(slot: int, height: float) -> Vector3:
	return Vector3((slot % 3 - 1) * 0.48, height, -0.12 if slot < 3 else 0.12)

static func placements(story) -> Dictionary:
	var placed: Variant = story.get_flag("everyday_display", {})
	return placed if placed is Dictionary else {}

static func gift_at(placed: Dictionary, slot: int) -> String:
	var value: Variant = placed.get(str(slot), placed.get(slot, ""))
	return value if value is String else ""

static func displayed_slot(placed: Dictionary, favour_id: String) -> int:
	if not favour_id.is_empty():
		for slot in NAMES.size():
			if gift_at(placed, slot) == favour_id: return slot
	return -1

static func earned_gifts(content: Dictionary, story) -> Dictionary:
	var earned := {}
	for favour: Dictionary in content.get("favours", []):
		var id := str(favour.id)
		if bool(story.get_flag("everyday_favour:" + id, false)): earned[id] = favour
	return earned

static func visible_gift(placed: Dictionary, earned: Dictionary, slot: int) -> String:
	var id := gift_at(placed, slot)
	return id if earned.has(id) and displayed_slot(placed, id) == slot else ""

static func rearranged(placed: Dictionary, slot: int, gift: String) -> Dictionary:
	var next := placed.duplicate()
	for index in NAMES.size():
		if index == slot or (not gift.is_empty() and gift_at(placed, index) == gift):
			next.erase(index)
			next.erase(str(index))
	if not gift.is_empty(): next[str(slot)] = gift
	return next
