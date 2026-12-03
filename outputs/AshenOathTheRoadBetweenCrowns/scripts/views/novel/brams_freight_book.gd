extends RefCounted

const Table = preload("res://scripts/builders/novel/tabletop.gd")
const WOOD := Color("#372d23")
const PAPER := Color("#aa9470")

## Both the inspection and the shrine use this same double-page spread.
## The inspection owns the upper leaf separately so Kael can lift it.
static func lay(book: Node3D, upper_leaf: Node3D = null) -> Marker3D:
	Table.box(book,Vector3(0,.022,0),Vector3(.68,.045,.57),WOOD.lightened(.11))
	for layer in 5:
		Table.box(book,Vector3(0,.047+layer*.005,0),Vector3(.65,.004,.54),PAPER.darkened(layer*.025))
	Table.box(book,Vector3(0,.072,0),Vector3(.018,.012,.53),PAPER.darkened(.4))
	if upper_leaf != null:
		Table.box(upper_leaf,Vector3(.158,.087,0),Vector3(.30,.006,.52),PAPER.darkened(.22))
	var ink := Label3D.new()
	ink.text = "Lamp oil   2\nBarley   4\nMallet returned"
	ink.font_size = 36
	ink.pixel_size = .00101
	ink.modulate = Color("#392b20")
	ink.outline_size = 0
	ink.position = Vector3(.172,.075,0)
	ink.rotation_degrees.x = -90
	book.add_child(ink)
	for line in 5:
		Table.box(book,Vector3(-.15,.072,-.17+line*.075),Vector3(.22-line*.019,.001,.004),WOOD.lightened(.10))
	var corner := Marker3D.new()
	corner.name = "LowerLeafCorner"
	corner.position = Vector3(.291,.072,.237)
	book.add_child(corner)
	return corner
