extends Node3D

const Joinery = preload("res://scripts/prop_craft_geometry.gd")
const HOUSE := "DressedVillageHouse_SpawnFrame"
const DISPLAY := "FlourStoreLoftShutter"
const OPEN_GAP := 0.157
const FINGER_GAP := 0.021
const LEFT_EYE := Vector3(-0.32, 0.127, -0.093)
const RIGHT_EYE := Vector3(0.30, 0.206, -0.093)
const GRIP_Y := -1.08

var sash: Node3D
var grip: MeshInstance3D
var run: MeshInstance3D
var drop: MeshInstance3D
var end_of_light: Marker3D

static func fit(house: Node3D):
	if not is_instance_valid(house) or house.name != HOUSE: return null
	var native := house.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if native == null or native.mesh == null: return null
	var view = house.get_node_or_null(DISPLAY)
	if view != null: return view
	view = new()
	view.name = DISPLAY
	# The actual store house has a plaster gable from 2.18 m to 3.25 m.
	# The small loft opening fits below its right rake, clear of the middle post.
	view.position = Vector3(0.62, 2.48, -1.82)
	house.add_child(view)
	view._build()
	return view

func _build() -> void:
	var frame := Joinery.material(Color("#584839"))
	var plank := Joinery.material(Color("#78664e"))
	var iron := Joinery.material(Color("#49443d"), "iron")
	var twine := Joinery.material(Color("#9b896a"), "cloth")
	# A recessed pane supplies the light. Its visible width comes from the
	# actual overlap of opaque boards; nothing lights up when the work commits.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#b8ae8c")
	glass.roughness = 0.74
	glass.emission_enabled = true
	glass.emission = Color("#af9f7c")
	glass.emission_energy_multiplier = 0.27
	_piece(self, "LoftLight", Vector3(0, 0, -0.019), Vector3(0.56, 0.32, 0.018), glass)
	for side: float in [-1.0, 1.0]:
		_piece(self, "WindowJamb", Vector3(side * 0.298, 0, -0.023), Vector3(0.036, 0.395, 0.042), frame)
	_piece(self, "WindowHead", Vector3(0, 0.184, -0.032), Vector3(0.64, 0.048, 0.066), frame)
	_piece(self, "WindowSill", Vector3(0, -0.184, -0.038), Vector3(0.66, 0.048, 0.088), frame)
	for edge: float in [-1.0, 1.0]:
		_piece(self, "Runner", Vector3(0.073, edge * 0.167, -0.062), Vector3(0.78, 0.018, 0.033), iron)
	var fixed := Node3D.new()
	fixed.name = "FastShutter"
	add_child(fixed)
	fixed.position.x = -0.28
	_leaf(fixed, plank, frame)
	sash = Node3D.new()
	sash.name = "RunningShutter"
	add_child(sash)
	_leaf(sash, plank, frame)
	_piece(sash, "CordPin", Vector3(0.053, 0.127, -0.089), Vector3(0.032, 0.027, 0.034), iron)
	var high_eye := Vector3(LEFT_EYE.x, RIGHT_EYE.y, RIGHT_EYE.z)
	for at: Vector3 in [LEFT_EYE, high_eye, RIGHT_EYE]:
		_piece(self, "Guide", at + Vector3.BACK * 0.011, Vector3(0.030, 0.027, 0.040), iron)
	_line("Return", LEFT_EYE, high_eye, twine)
	_line("HeaderCord", high_eye, RIGHT_EYE, twine)
	run = _line("ShutterCord", LEFT_EYE, LEFT_EYE + Vector3.RIGHT, twine)
	drop = _line("PullCord", RIGHT_EYE, RIGHT_EYE + Vector3.DOWN, twine)
	grip = _piece(self, "WoodenToggle", Vector3.ZERO, Vector3(0.103, 0.023, 0.027), frame)
	_piece(self, "Cleat", Vector3(RIGHT_EYE.x, GRIP_Y - OPEN_GAP + FINGER_GAP - 0.024, -0.065), Vector3(0.12, 0.023, 0.087), iron)
	end_of_light = Marker3D.new()
	end_of_light.name = "FingerWidth"
	add_child(end_of_light)
	end_of_light.position = Vector3(FINGER_GAP * 0.5, 0.007, -0.065)
	set_draw(0.0)

func _leaf(parent: Node3D, plank: Material, frame: Material) -> void:
	for i in 3:
		_piece(parent, "Board", Vector3((float(i) + 0.5) * 0.28 / 3.0, 0, -0.049), Vector3(0.28 / 3.0, 0.331, 0.030), plank)
	for at: float in [-0.109, 0.097]:
		_piece(parent, "Batten", Vector3(0.141, at, -0.068), Vector3(0.27, 0.025, 0.019), frame)

func set_draw(amount: float) -> void:
	var gap := lerpf(OPEN_GAP, FINGER_GAP, clampf(amount, 0.0, 1.0))
	sash.position.x = gap
	var knot := RIGHT_EYE + Vector3.UP * (GRIP_Y - RIGHT_EYE.y - OPEN_GAP + gap)
	grip.position = knot
	_span(run, LEFT_EYE, Vector3(gap + 0.053, LEFT_EYE.y, LEFT_EYE.z))
	_span(drop, RIGHT_EYE, knot)

func _line(title: String, a: Vector3, b: Vector3, material: Material) -> MeshInstance3D:
	var cord := _piece(self, title, Vector3.ZERO, Vector3.ONE, material)
	_span(cord, a, b)
	return cord

static func _span(cord: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var delta := b - a
	var alignment := Basis(Quaternion(Vector3.UP, delta.normalized()))
	cord.transform = Transform3D(alignment * Basis.from_scale(Vector3(0.008, delta.length(), 0.008)), (a + b) * 0.5)

static func _piece(parent: Node3D, title: String, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = title
	visual.mesh = Joinery.box(size)
	visual.material_override = material
	parent.add_child(visual, true)
	visual.position = at
	return visual
