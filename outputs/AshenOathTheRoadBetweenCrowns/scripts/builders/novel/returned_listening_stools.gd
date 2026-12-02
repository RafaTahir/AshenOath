extends RefCounted

const Seating = preload("res://scripts/builders/novel/cinematic_memory_props.gd")
const GROUP := "ReturnedListeningStools"

static func outcome(state: Node) -> String:
	if state.get_flag("novel_done_omitted_return", false) != true or state.get_flag("novel_done_jem_crumbs", false) != true: return ""
	var choice: Variant = state.get_flag("novel_nera_own_words", "")
	return str(choice) if choice in ["private", "dates"] else ""

static func project(zone: Node3D, state: Node) -> Node3D:
	var deck := zone.get_node_or_null("HearthwardCartDeck") as Marker3D
	if deck == null: return null
	var pair := deck.get_node_or_null(GROUP) as Node3D
	if outcome(state) != "private":
		if pair != null: pair.hide()
		return null
	if pair == null:
		pair = Node3D.new()
		pair.name = GROUP
		deck.add_child(pair)
		# Use the very same three-plank seats and splayed legs as the conversation.
		# Seat faces touch the timber so the upturned feet stay inside the cart.
		for sign_side: float in [-1.0, 1.0]:
			var stool := Seating.place_stool(pair, sign_side * 0.305, sign_side * 0.05, sign_side * 0.16)
			stool.name = "LeftStool" if sign_side < 0.0 else "RightStool"
			stool.rotate_object_local(Vector3.RIGHT, PI)
			stool.position.y = 0.471
	pair.show()
	return pair
