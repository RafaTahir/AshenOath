extends RefCounted
## One indexed skin per wing. All quills keep their lengths as the wrist opens.
## The second relative shape yields the outer vanes during the recovery stroke.
var folded := PackedVector3Array()
var opened := PackedVector3Array()
var flexed := PackedVector3Array()
var colours := PackedColorArray()
var indices := PackedInt32Array()
var side: float

func cut(hand: float, shoulder: Array, finish: Material) -> ArrayMesh:
	side = hand
	folded = shoulder[Mesh.ARRAY_VERTEX]
	opened = folded.duplicate()
	flexed = folded.duplicate()
	colours = shoulder[Mesh.ARRAY_COLOR]
	indices = shoulder[Mesh.ARRAY_INDEX]
	_arm()
	for row in 3:
		var count: int = [8, 7, 5][row]
		for j in count:
			_vane(row, float(j) / (count - 1))
	var normals := _normals(folded)
	var arrays := _arrays(folded, normals)
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var open_normals := _normals(opened)
	var full := _difference(opened, folded, open_normals, normals)
	var recoil := _difference(flexed, opened, _normals(flexed), open_normals)
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape(&"SpreadPrimaries")
	mesh.add_blend_shape(&"YieldingTips")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [full, recoil])
	mesh.surface_set_material(0, finish)
	return mesh

func _arm() -> void:
	# From shoulder to wrist: the bow of the leading edge over short coverts.
	var start := folded.size()
	for i in 9:
		var span := i / 8.
		for j in 5:
			var chord := j / 4.
			var arch := sin(PI * span)
			var rest := Vector3(side*(.003+.012*arch+.012*chord),.018-.055*chord-.012*span,
					.033-.132*span-.050*chord)
			var wide := Vector3(side*(.002+.152*span),.019+.015*arch-.025*chord,
					.025+.022*arch-.015*span-(.097+.018*arch)*chord)
			var colour := Color("#38414c").lightened(.034*sin(PI*chord)+.015*arch)
			_vertex(rest, wide, wide+Vector3(0,.007*span*span*chord,0), colour)
	_grid(start, 9, 5, side > 0.)

func _vane(row: int, f: float) -> void:
	var root: Vector3
	var tip: Vector3
	var wrist: Vector3
	var out: Vector3
	var width: float
	var colour: Color
	var lift: float
	match row:
		0:
			root = Vector3(side*(.004+.008*f),.010-.046*f,-.014-.017*f)
			tip = Vector3(side*(.005+.041*f),-.011-.059*f,-.244+.103*f)
			wrist = Vector3(side*(.157-.038*f),.014-.014*f,.016-.050*f)
			out = Vector3(side*(1.-.39*f),-.035-.07*f,.025-.87*f)
			width = .014-.003*f
			colour = Color("#364051").lerp(Color("#424749"), f)
			lift = .042-.023*f
		1:
			root = Vector3(side*.018,.028-.041*f,.010-.019*f)
			tip = Vector3(side*(.020+.024*f),.005-.064*f,-.147+.048*f)
			wrist = Vector3(side*(.135-.121*f),.017-.003*f,.005+.016*f)
			out = Vector3(side*(.35-.25*f),-.04,-1.)
			width = .015
			colour = Color("#3b424a").lerp(Color("#47494a"),f*.35)
			lift = .017-.009*f
		_:
			root = Vector3(side*.016,.030-.029*f,.018)
			tip = Vector3(side*(.027+.016*f),.012-.054*f,-.074+.027*f)
			wrist = Vector3(side*(.141-.128*f),.022+.002*f,.023+.011*f)
			out = Vector3(side*(.52-.30*f),-.09,-1.)
			width = .015
			colour = Color("#404752")
			lift = .007
	var length := root.distance_to(tip)
	var axis := root.direction_to(tip)
	var rest_normal := Vector3(side*.80,.35,.03).slide(axis).normalized()
	var wide_axis := out.normalized()
	var wide_normal := Vector3.UP.slide(wide_axis).normalized()
	var rest_side := axis.cross(rest_normal).normalized()
	var wide_side := wide_axis.cross(wide_normal).normalized()
	var first := folded.size()
	for k in 9:
		var t := k / 8.
		var w := width * pow(maxf(.007, sin(PI*pow(t,.76))), .62)
		var camber := width * .29 * sin(PI*t)
		for q: float in [-.83, 0., 1.]:
			var ridge := camber + (w*.17 if q==0. else 0.)
			var rest := root+axis*(length*t)+rest_side*(w*q)+rest_normal*ridge
			var wide := wrist+wide_axis*(length*t)+wide_side*(w*q)+wide_normal*ridge
			var yielding := wide+Vector3(-side*.20*lift, lift, -.34*lift)*t*t*t
			_vertex(rest, wide, yielding, colour.lightened(.032 if q==0. else .005))
	_grid(first, 9, 3, false)

func _vertex(rest: Vector3, wide: Vector3, yield_tip: Vector3, colour: Color) -> void:
	folded.append(rest)
	opened.append(wide)
	flexed.append(yield_tip)
	colours.append(colour.srgb_to_linear())

func _grid(start: int, rows: int, columns: int, reverse: bool) -> void:
	for i in range(rows-1):
		for j in range(columns-1):
			var a := start+i*columns+j
			var b := a+columns
			if reverse: indices.append_array([a,b+1,b,a,a+1,b+1])
			else: indices.append_array([a,b,b+1,a,b+1,a+1])

func _normals(points: PackedVector3Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var n := (points[c]-points[a]).cross(points[b]-points[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size(): normals[i] = normals[i].normalized()
	return normals

func _difference(to: PackedVector3Array, from: PackedVector3Array, target_normals: PackedVector3Array,
		start_normals: PackedVector3Array) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in to.size():
		points.append(to[i]-from[i])
		normals.append(target_normals[i]-start_normals[i])
	return _arrays(points, normals)

func _arrays(points: PackedVector3Array, normals: PackedVector3Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	return arrays
