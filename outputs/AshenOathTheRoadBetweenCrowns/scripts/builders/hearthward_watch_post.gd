extends Node3D

const Watch = preload("res://scripts/models/hearthward_first_watch.gd")
const Rules = preload("res://scripts/community_campaign.gd")
const Endings = preload("res://scripts/ending_catalog.gd")
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const Text = preload("res://scripts/source_text.gd")
const STATION := "community_aftermath_main_what_we_promise"
const SITE := "HearthwardWatchPost"
const STAIN := Color("#574537")
const OAK := Color("#886a49")
const PALE := Color("#e6d9b8")
const INK := Color("#40382d")
const ROLES := ["care", "logistics", "records"]

var tally: MeshInstance3D
var board: MeshInstance3D
var places: Dictionary = {}

static func project(zone_root: Node3D, work: Node3D, state) -> void:
	var station := zone_root.get_node_or_null(STATION) as Node3D
	if station == null: return
	var post := work.get_node_or_null(SITE)
	var posted := Watch.posted(state)
	var kept := Watch.kept(state)
	if not posted and not kept:
		if is_instance_valid(post): post.hide()
		return
	if post == null:
		post = new()
		post.name = SITE
		work.add_child(post)
		# Offset from the actual Use on the roadward side of the public table.
		# The walkway to the south gate and the place where Kael stands stay clear.
		post.position = work.transform.affine_inverse() * (station.position + Vector3(-1.08, 0, -0.68))
		post.rotation.y = deg_to_rad(57)
		post._build_post()
	post.show()
	post._show_state(state, posted, kept)

func _build_post() -> void:
	var post := _wood(self, "WatchUpright", Vector3(-0.78, 0.88, 0), Vector3(0.15, 1.76, 0.16), OAK)
	# The cut and its pale lip belong to the watch itself, on the front of
	# the upright just outside the public board.
	tally = _wood(post, "FirstWatchNotch", Vector3(0, 0.27, 0.0808), Vector3(0.103, 0.021, 0.003), INK)
	tally.rotation.z = 0.44
	_wood(tally, "CutEdge", Vector3(0, -0.008, 0.002), Vector3(0.101, 0.0055, 0.002), PALE.darkened(0.12))

func _show_state(state, posted: bool, kept: bool) -> void:
	tally.visible = kept
	if board == null and posted: _build_board()
	if board == null: return
	board.visible = posted
	if not posted: return
	for id: String in places:
		var place: Dictionary = places[id]
		var offered := Watch.answer(state, id) == "offered"
		place.slip.visible = offered
		place.open.visible = not offered

func _build_board() -> void:
	var words: Dictionary = Rules.data().get("first_watch_scene", {}).get("board", {})
	board = _wood(self, "PostedRota", Vector3(0, 1.27, 0.109), Vector3(1.47, 0.93, 0.074), STAIN)
	_wood(board, "OtherUpright", Vector3(0.67, -0.40, -0.106), Vector3(0.11, 1.74, 0.15), OAK)
	_wood(board, "BackingCleat", Vector3(-0.025, -0.21, -0.095), Vector3(1.52, 0.082, 0.095), OAK)
	_letter(board, "Heading", Vector3(0, 0.342, 0.0405), _words(words, "heading"), 0.00215, PALE)
	var actors: Dictionary = Rules.data().get("participant_lines", {})
	for row in Endings.CONSENT_GROUPS.size():
		var y := 0.167 - 0.166 * row
		_letter(board, "Duty%d" % row, Vector3(-0.478, y, 0.041), _words(words, ROLES[row]), 0.00147, PALE)
		var group: Array = Endings.CONSENT_GROUPS[row]
		for column in group.size():
			var id := str(group[column])
			var x := -0.025 + 0.46 * column
			_wood(board, "Peg_" + id, Vector3(x, y + 0.046, 0.056), Vector3(0.025, 0.031, 0.043), OAK.lightened(0.30))
			var vacant := _letter(board, "Open_" + id, Vector3(x, y - 0.018, 0.040), _words(words, "vacant"), 0.00150, PALE.darkened(0.18))
			var slip := _wood(board, "Slip_" + id, Vector3(x, y - 0.011, 0.049), Vector3(0.405, 0.099, 0.014), Color("#dac6a0"))
			var name_on_slip := str(actors.get(id, {}).get("name", id.capitalize()))
			_letter(slip, "Name", Vector3(0, 0, 0.009), Text.localize(name_on_slip), 0.00148, INK)
			places[id] = {"slip":slip, "open":vacant}
	_letter(board, "Withdrawal", Vector3(0, -0.353, 0.041), _words(words, "withdrawal"), 0.00143, PALE)

static func coverage(state) -> String:
	var offered := 0
	var total := 0
	for group: Array in Endings.CONSENT_GROUPS:
		for id: String in group:
			total += 1
			if Watch.answer(state, id) == "offered": offered += 1
	if offered == 0: return "open"
	return "covered" if offered == total else "mixed"

static func _words(words: Dictionary, key: String) -> String:
	return Text.localize(str(words.get(key, {}).get("label", "")))

static func _letter(parent: Node3D, id: String, at: Vector3, words: String, pixel: float, tone: Color) -> Label3D:
	var label := Label3D.new()
	label.name = id
	label.position = at
	label.text = words
	label.font_size = 32
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = tone
	label.visibility_range_end = 14.0
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label

static func _wood(parent: Node3D, id: String, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = Craft.box(size)
	part.material_override = Craft.material(color)
	part.position = at
	parent.add_child(part)
	return part
