extends RefCounted

const Work = preload("res://scripts/builders/novel/tabletop.gd")
const IRON_GALL := Color("#42352a")
const LATER_INK := Color("#675040")
const OFFICE_RED := Color("#773c36")

static func leaf(root: Node3D, at: Vector3, angle: float) -> Node3D:
	var paper := Work.box(root, at, Vector3(0.36,0.008,0.235), Work.PAPER)
	paper.rotation.y = angle
	return paper

static func inscribe(paper: Node3D, words: String, color: Color) -> Label3D:
	var ink := Label3D.new()
	ink.text = words
	ink.font_size = 40
	ink.pixel_size = 0.00068
	ink.outline_size = 0
	ink.modulate = color
	ink.rotation.x = -PI / 2
	ink.position.y = 0.006
	ink.double_sided = true
	paper.add_child(ink)
	return ink

static func desk(root: Node3D) -> Node3D:
	var board := Node3D.new()
	root.add_child(board)
	board.position.y = 0.68
	Work.box(board, Vector3(0,-0.065,0), Vector3(1.10,0.11,0.59), Work.WOOD)
	for x: float in [-0.44, 0.44]:
		Work.box(board, Vector3(x,-0.38,0), Vector3(0.07,0.62,0.27), Work.WOOD.darkened(0.20))
	return board

static func cemetery_rubbing(board: Node3D) -> void:
	var rubbing := leaf(board, Vector3(0, 0.002, 0), -0.13)
	rubbing.name = "CemeteryRubbing"
	var graphite := SurfaceTool.new()
	graphite.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A charcoal impression has two broken edges where the groove met the paper.
	for segment in 22:
		var a := lerpf(-1.18, 1.18, segment / 22.0)
		var b := lerpf(-1.18, 1.18, (segment + 1) / 22.0)
		for edge in 2:
			if edge == 1 and segment % 6 == 3: continue
			var radius := 0.13 - edge * 0.012
			var width := 0.002 + 0.001 * (segment % 3)
			for point: Vector2 in [Vector2(a,radius), Vector2(b,radius), Vector2(b,radius+width),
					Vector2(a,radius), Vector2(b,radius+width), Vector2(a,radius+width)]:
				graphite.add_vertex(Vector3(sin(point.x)*point.y, 0.006, cos(point.x)*point.y - 0.09))
	var ink := MeshInstance3D.new()
	ink.mesh = graphite.commit()
	var charcoal := StandardMaterial3D.new()
	charcoal.cull_mode = BaseMaterial3D.CULL_DISABLED
	charcoal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	charcoal.albedo_color = Color("#50473a")
	ink.material_override = charcoal
	rubbing.add_child(ink)

static func receipt(root: Node3D) -> void:
	var board := desk(root)
	var original := leaf(board, Vector3(-0.23,0,-0.02),0.04)
	original.name = "ReceiptHand"
	inscribe(original, "Received under sanctuary", IRON_GALL)
	for i in 3:
		Work.box(original,Vector3(-0.088+i*0.034,0.005,0.054),Vector3(0.005,0.002,0.035),IRON_GALL)
	var margin := leaf(board, Vector3(0.15,0.006,0.02),-0.05)
	margin.name = "MarginHand"
	var words := inscribe(margin, "departed under escort", LATER_INK)
	words.rotation.y = 0.11
	var tail := Work.box(margin, Vector3(0.052,0.006,0.047),Vector3(0.12,0.002,0.003),LATER_INK)
	tail.rotation.y = -0.12

static func schedule(root: Node3D) -> void:
	var board := desk(root)
	var schedule_sheet := leaf(board, Vector3(-0.22,0,0.02),0.07)
	schedule_sheet.name = "ScheduleFold"
	inscribe(schedule_sheet, "Place     Time", IRON_GALL)
	Work.box(schedule_sheet,Vector3(0.01,0.006,0.0),Vector3(0.003,0.002,0.21),Work.PAPER.darkened(0.23))
	var ledger := Work.box(board,Vector3(0.22,0.016,-0.02),Vector3(0.40,0.043,0.29),Color("#4b4237"))
	ledger.name = "CrewBook"
	var page := leaf(ledger, Vector3(0,0.026,0),0.02)
	inscribe(page,"Crew copy",IRON_GALL)

static func order(root: Node3D, newer: bool) -> void:
	var board := desk(root)
	var old := leaf(board,Vector3(-0.13,0,0),0.04)
	inscribe(old,"Close the north road",IRON_GALL)
	var date_slip := leaf(board,Vector3(-0.16,0.019,0.15),0.018)
	date_slip.name = "ClosureDate"
	inscribe(date_slip,"Closure · 32 years ago",IRON_GALL)
	var seal := CylinderMesh.new()
	seal.top_radius = 0.032
	seal.bottom_radius = 0.034
	seal.height = 0.012
	seal.radial_segments = 9
	var wax := Work.part(old,seal,Vector3(0.133,0.011,0.071),Color("#534a3e"))
	wax.name = "ClosureSeal"
	if not newer: return
	var letter := leaf(board,Vector3(0.18,0.010,0.025),-0.06)
	inscribe(letter,"Withhold file · Edric",IRON_GALL)
	var later_slip := leaf(board,Vector3(0.24,0.029,0.18),-0.025)
	later_slip.name = "SuppressionDate"
	inscribe(later_slip,"Withheld · 6 years ago",IRON_GALL)
	var thread := Work.box(letter,Vector3(-0.13,0.006,0),Vector3(0.008,0.005,0.23),OFFICE_RED)
	thread.name = "SuppressionSeal"
	Work.part(letter,seal,Vector3(-0.13,0.012,0.067),OFFICE_RED)
