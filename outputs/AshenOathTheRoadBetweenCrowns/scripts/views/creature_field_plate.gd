extends RefCounted

const PLATES := {
	"ashwing_bill": {
		"path":"res://assets/characters/ashwing/ash_at_the_bill.png",
		"description":"Two pencil drawings of Ashwing at the Old Mill. The side view shows the swollen folds below its jaw. On the right, a closer view looks across the upper bill at the pale ash crust around its dark nostrils.",
	},
	"bell_hollow": {
		"path":"res://assets/characters/bell_eater/chest_hollow_study.png",
		"description":"Two graphite drawings of the Bell-Eater from the same angle. On the left, the clay chest rests above the bronze bell. On the right, the ribs pull apart around a hollow. The two leather straps sit in the same place.",
	},
	"ditch_hand": {
		"path":"res://assets/characters/wychwood_hunters/ditch_hand_study.png",
		"description":"The ditch Ghoulkin’s right hand in graphite, with a rust-colored wash on the iron around its wrist. Two closer drawings show the extra knuckles folding and a pale split in the ring fingernail.",
	},
	"stalker": {
		"path":"res://assets/characters/wychwood_hunters/stalker_field_sketch.png",
		"description":"Charcoal study of the Wychwood Stalker. A pale fold crosses the socket beneath its left cheek plate.",
	},
	"stalker_foreleg": {
		"path":"res://assets/characters/wychwood_hunters/stalker_foreleg_study.png",
		"description":"Two graphite studies of the Wychwood Stalker. Its relaxed outline stands beside Bram’s wheel. The larger drawing follows the raised plates of its right shoulder down to a backward-bent wrist and long hanging fingers.",
	},
	"raider_bound_foot": {
		"path":"res://assets/characters/wychwood_hunters/raider_bound_foot_study.png",
		"description":"A graphite drawing of the Wychwood Raider turned aside, with freight boards strapped across its chest and face. A larger view shows two ochre hide strips winding around its left ankle and a third crossing the instep.",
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

static func has_foreleg() -> bool:
	return ResourceLoader.exists(PLATES.stalker_foreleg.path)

static func show_stalker(reader: RichTextLabel, button: Button, heading: String, notes: String, foreleg: bool) -> void:
	reader.set_meta("stalker_foreleg_open",foreleg)
	reader.text = heading
	add_to_record(reader,"stalker_foreleg" if foreleg else "stalker")
	if foreleg: reader.add_text("\n\nBeside the cart wheel. The near shoulder lifts first. Follow the bent wrist down to the fingers.")
	reader.add_text("\n\n"+notes)
	button.text = "Study the scarred eye" if foreleg else "Study the raised shoulder"
	button.tooltip_text = button.text
	button.accessibility_name = button.text
	for child in button.get_children():
		if child is Label: child.text = button.text
	reader.scroll_to_line(0)

static func turn_stalker_page(reader: RichTextLabel, button: Button, heading: String, notes: String) -> void:
	show_stalker(reader,button,heading,notes,not bool(reader.get_meta("stalker_foreleg_open",false)))
