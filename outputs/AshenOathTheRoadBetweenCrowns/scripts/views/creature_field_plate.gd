extends RefCounted

const PLATES := {
	"ditch_hand": {
		"path":"res://assets/characters/wychwood_hunters/ditch_hand_study.png",
		"description":"The ditch Ghoulkin’s right hand in graphite, with a rust-colored wash on the iron around its wrist. A second drawing shows the extra knuckle folding in each of its two longest fingers.",
	},
	"stalker": {
		"path":"res://assets/characters/wychwood_hunters/stalker_field_sketch.png",
		"description":"Charcoal study of the Wychwood Stalker. A pale fold crosses the socket beneath its left cheek plate.",
	},
	"fallen_fork": {
		"path":"res://assets/characters/bog_wretch/fallen_fork_study.png",
		"description":"An olive-green impression of the Bog Wretch’s fallen weed and the silt beneath it. A larger study to the right shows the fork splitting into two unequal ends.",
	},
}

static func add_to_record(reader: RichTextLabel, id: String) -> void:
	var plate: Dictionary = PLATES.get(id, {})
	if plate.is_empty() or not ResourceLoader.exists(plate.path): return
	var image := load(plate.path) as Texture2D
	if image == null: return
	reader.add_text("\n\n")
	reader.add_image(image, 92, 0, Color.WHITE, INLINE_ALIGNMENT_CENTER, Rect2(), null, false,
			plate.description, true)
