extends RefCounted

const Craft = preload("res://scripts/prop_craft_geometry.gd")
# Longitudinal stations of the split blank. The bowl veers off the handle
# and the near lip falls below its hollow at the deepest cross-grain cut.
const LENGTHS := [-0.053, -0.044, -0.033, -0.019, -0.005, 0.009, 0.026, 0.041, 0.061, 0.091, 0.123, 0.151, 0.158]
const WIDTHS := [0.004, 0.017, 0.028, 0.033, 0.032, 0.026, 0.017, 0.010, 0.009, 0.008, 0.009, 0.010, 0.005]
static var _wood: ArrayMesh
static var _curl: ArrayMesh
static var _blade: ArrayMesh

static func spoon() -> ArrayMesh:
	if _wood != null: return _wood
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in LENGTHS.size() - 1:
		for j in 8:
			var a := _point(i, j, true)
			var b := _point(i + 1, j, true)
			var c := _point(i + 1, j + 1, true)
			var d := _point(i, j + 1, true)
			_quad(tool, a, b, c, d, Vector3.UP)
			var lower_a := _point(i, j, false)
			var lower_b := _point(i + 1, j, false)
			var lower_c := _point(i + 1, j + 1, false)
			var lower_d := _point(i, j + 1, false)
			_quad(tool, lower_a, lower_b, lower_c, lower_d, Vector3.DOWN)
			if j == 0: _quad(tool, a, b, lower_b, lower_a, Vector3.FORWARD)
			if j == 7: _quad(tool, d, c, lower_c, lower_d, Vector3.BACK)
			if i == 0: _quad(tool, a, d, lower_d, lower_a, Vector3.LEFT)
			if i == LENGTHS.size() - 2: _quad(tool, b, c, lower_c, lower_b, Vector3.RIGHT)
	tool.index()
	_wood = tool.commit()
	return _wood

static func _point(i: int, j: int, upper: bool) -> Vector3:
	var x := float(LENGTHS[i])
	var u := float(j - 4) / 4.0
	var hollow := exp(-pow((x + 0.018) / 0.032, 2.0))
	var z := u * float(WIDTHS[i]) + 0.004 * hollow
	var y := lerpf(0.013, 0.008, hollow) + 0.019 * hollow * u * u
	# A narrow runout in the forward rim leaves one side too low for soup.
	y -= 0.024 * exp(-pow((x + 0.018) / 0.019, 2.0)) * pow(maxf(u, 0.0), 2.5)
	y = maxf(0.004, y)
	if not upper: y = maxf(0.0003, y - lerpf(0.006, 0.010, 1.0 - absf(u)))
	return Vector3(x, y, z)

static func shaving() -> ArrayMesh:
	if _curl != null: return _curl
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var t0 := float(i) / 18.0
		var t1 := float(i + 1) / 18.0
		var a := _ribbon(t0, -1)
		var b := _ribbon(t0, 1)
		var c := _ribbon(t1, 1)
		var d := _ribbon(t1, -1)
		var normal := (b-a).cross(c-a).normalized()
		_quad(tool, a, b, c, d, normal)
		_quad(tool, a, b, c, d, -normal)
	tool.index()
	_curl = tool.commit()
	return _curl

static func _ribbon(t: float, side: int) -> Vector3:
	var angle := t * TAU * 1.12
	var r := lerpf(0.0065, 0.009, t)
	var width := lerpf(0.0006, 0.0043, sin(t * PI))
	return Vector3((t - 0.5) * 0.009 + side * width, 0.009 - r * cos(angle), r * sin(angle) + 0.007 * t)

static func knife_edge() -> ArrayMesh:
	if _blade != null: return _blade
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3.ZERO
	var heel := Vector3(0.047, 0.001, 0.0)
	var spine := Vector3(0.047, 0.012, -0.002)
	var reverse := spine + Vector3(0, 0, 0.003)
	Craft._triangle(tool, tip, heel, spine, Vector3.FORWARD)
	Craft._triangle(tool, tip, heel, reverse, Vector3.BACK)
	Craft._triangle(tool, tip, spine, reverse, Vector3.UP)
	Craft._triangle(tool, heel, spine, reverse, Vector3.RIGHT)
	tool.index()
	_blade = tool.commit()
	return _blade

static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.dot(hint) < 0.0: normal = -normal
	Craft._quad(tool, [a, b, c, d], normal)
