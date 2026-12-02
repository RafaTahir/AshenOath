extends RefCounted

const Craft = preload("res://scripts/prop_craft_geometry.gd")
const SKIN := Color("#c7b89b")
const INK := Color("#45382d")
const ADDITION := Color("#705747")

## One unfolded, pocket-sized office sheet. The ruling remains visible
## right across the empty space for persons, including on a still frame.
static func dress(sheet: Node3D) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges := [-0.137, -0.047, 0.045, 0.137]
	var relief := [0.000, 0.0028, 0.0005, 0.0018]
	for i in 3:
		var left := float(edges[i])
		var right := float(edges[i + 1])
		var a := Vector3(left, relief[i], -0.093)
		var b := Vector3(right, relief[i + 1], -0.093 + (0.004 if i == 2 else 0.0))
		var c := Vector3(right, relief[i + 1], 0.094 - (0.004 if i == 2 else 0.0))
		var d := Vector3(left, relief[i], 0.094 - (0.003 if i == 0 else 0.0))
		for p: Vector3 in [a, b, c, a, c, d]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(p)
	var paper := MeshInstance3D.new()
	paper.name = "WornOfficeCopy"
	paper.mesh = tool.commit()
	var material := Craft.material(SKIN, "cloth").duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	paper.material_override = material
	sheet.add_child(paper)
	# Pale hinges and worn ends of the folds carry through the uninked field.
	_stroke(sheet, Vector2(-0.047, -0.091), Vector2(-0.047, 0.091), 0.0015, SKIN.lightened(0.17))
	_stroke(sheet, Vector2(0.045, -0.091), Vector2(0.045, 0.091), 0.0011, SKIN.darkened(0.13))
	_words(sheet, "HOLD UNAPPROVED GRAIN AND RECORDS", Vector2(0, -0.071), 0.00023)
	_words(sheet, "Time", Vector2(-0.097, -0.035), 0.00029)
	_words(sheet, "Place", Vector2(0.029, -0.035), 0.00029)
	# Neat reed strokes convey entries without inventing a time or a location.
	_hand(sheet, Vector2(-0.076, -0.034), [0.013, 0.010, 0.018], ADDITION)
	_hand(sheet, Vector2(0.052, -0.034), [0.009, 0.019, 0.011], ADDITION)
	_stroke(sheet, Vector2(-0.119, -0.014), Vector2(0.118, -0.014), 0.00085, INK)
	_words(sheet, "Expected persons", Vector2(-0.073, 0.012), 0.00030)
	_stroke(sheet, Vector2(-0.117, 0.041), Vector2(0.117, 0.041), 0.00085, INK)
	_hand(sheet, Vector2(0.041, 0.071), [0.020, 0.008, 0.012, 0.017], INK)

static func _words(sheet: Node3D, words: String, at: Vector2, pixel: float) -> void:
	var ink := Label3D.new()
	ink.text = words
	ink.pixel_size = pixel
	ink.font_size = 34
	ink.outline_size = 0
	ink.shaded = true
	ink.modulate = INK
	ink.double_sided = false
	ink.rotation.x = -PI * 0.5
	ink.position = Vector3(at.x, 0.0038, at.y)
	sheet.add_child(ink)

static func _hand(sheet: Node3D, at: Vector2, lengths: Array, color: Color) -> void:
	var x := at.x
	for i in lengths.size():
		var span := float(lengths[i])
		var crest := Vector2(x + span * 0.19, at.y - 0.0027 - 0.0007 * (i % 2))
		var foot := Vector2(x + span * 0.32, at.y + 0.001)
		_stroke(sheet, Vector2(x, at.y), crest, 0.0008, color)
		_stroke(sheet, crest, foot, 0.0018, color)
		_stroke(sheet, foot, Vector2(x + span, at.y - 0.0007), 0.001, color)
		x += span + 0.002

static func _stroke(sheet: Node3D, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var mark := MeshInstance3D.new()
	mark.mesh = Craft.box(Vector3(a.distance_to(b), 0.00045, width))
	mark.material_override = Craft.material(color, "cloth")
	mark.position = Vector3((a.x + b.x) * 0.5, 0.0033, (a.y + b.y) * 0.5)
	mark.rotation.y = -a.direction_to(b).angle()
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.add_child(mark)
