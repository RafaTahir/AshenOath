extends RefCounted

const PAPER := "res://assets/characters/wychwood_hunters/stalker_field_sketch.png"

static func add_to_record(reader: RichTextLabel) -> void:
	if not ResourceLoader.exists(PAPER): return
	var sketch := load(PAPER) as Texture2D
	if sketch == null: return
	reader.add_text("\n\n")
	reader.add_image(sketch, 92, 0, Color.WHITE, INLINE_ALIGNMENT_CENTER, Rect2(), null, false,
		"Charcoal study of the Wychwood Stalker. A pale fold crosses the socket beneath its left cheek plate.", true)
