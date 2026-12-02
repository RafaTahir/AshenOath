extends RefCounted

const BOARD := "res://assets/narrative_props/undercroft/HelmSketchBoard.tscn"
const PICTURE := "res://assets/narrative_props/undercroft/helm_sketch.png"
const RECORD := "novel:helm_star"

var board_transform := Transform3D.IDENTITY

static func mount(parent: Node3D) -> Node3D:
	if not ResourceLoader.exists(BOARD): return null
	var prefab := load(BOARD) as PackedScene
	if prefab == null: return null
	var board := prefab.instantiate() as Node3D
	parent.add_child(board)
	return board

static func passage(state: Node) -> Dictionary:
	if not state.has_evidence(RECORD) or state.get_flag("novel_done_felt_under_iron", false) != true: return {}
	return {"shots":[{"site_arrangement":new(), "subject":"node:HelmSketchPage", "framing":"insert",
		"target_height":0.0, "distance":0.71, "elevation_degrees":59.0, "seconds":4.3,
		"caption":"Kael draws the dent in the rim. In the margin he copies the five uneven points."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "undercroft" or site.get("interaction_id") != "novel_under_the_bracket_0": return false
	var board := site.get_node_or_null("Workpiece/SketchBoard") as Node3D
	if board == null or not board.has_node("WritingBoard/Paper/Drawing"): return false
	board_transform = board.global_transform
	shot.axis = board.global_basis * Vector3.BACK
	return true

func dress(stage: Node3D) -> void:
	var board := mount(stage)
	if board == null: return
	board.global_transform = board_transform
	var leaf := board.get_node("WritingBoard/Paper/Drawing") as MeshInstance3D
	leaf.name = "HelmSketchPage"
	leaf.show()

static func add_to_record(reader: RichTextLabel) -> void:
	if not ResourceLoader.exists(PICTURE): return
	var picture := load(PICTURE) as Texture2D
	if picture == null: return
	reader.add_text("\n\n")
	reader.add_image(picture, 95, 0, Color.WHITE, INLINE_ALIGNMENT_CENTER, Rect2(), null, false,
		"Kael’s drawing of the dented rim, its five uneven points, the lamp bracket and the broken buckle.", true)
