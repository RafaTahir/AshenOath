extends SceneTree

## Take the closed sallet from the same M04 assembly worn by the guard.
## Its five uneven scratches lie on the deformed iron at the edge of a dent.
const SOURCE := "res://assets_external/characters_prepared/monsters/5da1537a47b82ffbd14adf0d.scn"
var points := PackedVector3Array()
var faces := PackedInt32Array()
var origin := Vector3.ZERO
var box: AABB

func _initialize() -> void:
	var original := load(SOURCE) as PackedScene
	if original == null:
		quit(1)
		return
	var figure := original.instantiate()
	var plate := figure.find_child("M04_FittedArmourAssembly", true, false) as MeshInstance3D
	var output := OS.get_cmdline_user_args()
	var ok := plate != null and not output.is_empty() and bake(plate, output[0])
	figure.free()
	quit(0 if ok else 1)

func bake(plate: MeshInstance3D, destination: String) -> bool:
	var shell := plate.mesh.surface_get_arrays(0)
	points = shell[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = shell[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = shell[Mesh.ARRAY_WEIGHTS]
	var triangles: PackedInt32Array = shell[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = shell[Mesh.ARRAY_TEX_UV]
	var authored_normals: PackedVector3Array = shell[Mesh.ARRAY_NORMAL]
	var head := -1
	for i in plate.skin.get_bind_count():
		if str(plate.skin.get_bind_name(i)).to_lower() == "head": head = i
	if head < 0: return false
	var stride := bones.size() / points.size()
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var b := triangles[i + 1]
		var c := triangles[i + 2]
		if bones[a * stride] != head or bones[b * stride] != head or bones[c * stride] != head: continue
		if minf(weights[a * stride], minf(weights[b * stride], weights[c * stride])) < .999: continue
		if faces.is_empty(): box = AABB(points[a], Vector3.ZERO)
		for vertex: int in [a, b, c]:
			box = box.expand(points[vertex])
			faces.append(vertex)
	if faces.is_empty(): return false
	origin = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var steel := StandardMaterial3D.new()
	steel.resource_name = "Dark hammered sallet"
	steel.albedo_color = Color("#646768")
	steel.metallic = .59
	steel.roughness = .72
	steel.vertex_color_use_as_albedo = true
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	sheet.set_material(steel)
	var iron_normals := {}
	for vertex in faces:
		var position := points[vertex]
		var variation := .89 + .08 * sin(position.y * 180.0 + position.x * 74.0) * sin(position.z * 208.0)
		sheet.set_color(Color(variation, variation, variation * .98))
		sheet.set_uv(uv[vertex])
		if not iron_normals.has(vertex):
			iron_normals[vertex] = _hammered_normal(position, authored_normals[vertex])
		sheet.set_normal(iron_normals[vertex])
		sheet.add_vertex(_dent(position) - origin)
	sheet.index()
	var helmet := sheet.commit()
	var scar := SurfaceTool.new()
	scar.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges := StandardMaterial3D.new()
	edges.resource_name = "Old burr and dark score in the iron"
	edges.vertex_color_use_as_albedo = true
	edges.cull_mode = BaseMaterial3D.CULL_DISABLED
	edges.metallic = .53
	edges.roughness = .61
	scar.set_material(edges)
	var half := box.size.x * .5
	var center := Vector2(origin.x + half * .31, box.position.y + box.size.y * .26)
	var scrape := PackedVector2Array([Vector2(-.009, -.006), Vector2(.000, .014), Vector2(.009, -.009), Vector2(-.012, .006), Vector2(.013, .005), Vector2(-.010, -.007)])
	var star := _on_iron(center)
	if not star.is_finite(): return false
	for segment in range(1, scrape.size()):
		var first := center + scrape[segment - 1]
		var last := center + scrape[segment]
		var width := first.direction_to(last).orthogonal() * (.00063 if segment % 2 == 0 else .00049)
		for j in range(6):
			var from := first.lerp(last, j / 6.0)
			var to := first.lerp(last, (j + 1) / 6.0)
			_score(scar, from, to, width)
	scar.commit(helmet)
	helmet.resource_name = "Halvern's dented sallet, with a child's star"
	helmet.set_meta("scratched_star", star - origin)
	return ResourceSaver.save(helmet, destination, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES) == OK

func _dent(p: Vector3) -> Vector3:
	var relative := p - box.position
	var width := (relative.x / box.size.x - .65) / .18
	var height := (relative.y / box.size.y - .20) / .13
	var front := smoothstep(.5, .92, relative.z / box.size.z)
	return p - Vector3(.0017, -.002, .008) * exp(-width * width - height * height) * front

func _hammered_normal(at: Vector3, n: Vector3) -> Vector3:
	# Retain the original crease at the lip while the broad inward hollow
	# turns the lantern highlight around the child's mark.
	var e := .0003
	var across := (_dent(at + Vector3.RIGHT * e) - _dent(at - Vector3.RIGHT * e)) / (e * 2)
	var up := (_dent(at + Vector3.UP * e) - _dent(at - Vector3.UP * e)) / (e * 2)
	var depth := (_dent(at + Vector3.BACK * e) - _dent(at - Vector3.BACK * e)) / (e * 2)
	return (Basis(across, up, depth).inverse().transposed() * n).normalized()

func _on_iron(at: Vector2) -> Vector3:
	var best := Vector3.INF
	for i in range(0, faces.size(), 3):
		var a := points[faces[i]]
		var b := points[faces[i + 1]]
		var c := points[faces[i + 2]]
		var ab := Vector2(b.x - a.x, b.y - a.y)
		var ac := Vector2(c.x - a.x, c.y - a.y)
		var area := ab.cross(ac)
		if absf(area) < .000000001: continue
		var delta := at - Vector2(a.x, a.y)
		var u := delta.cross(ac) / area
		var v := ab.cross(delta) / area
		if u < 0 or v < 0 or u + v > 1.0: continue
		var point := _dent(a) * (1.0 - u - v) + _dent(b) * u + _dent(c) * v
		if not best.is_finite() or point.z > best.z: best = point
	return best

func _score(sheet: SurfaceTool, from: Vector2, to: Vector2, width: Vector2) -> void:
	var one := PackedVector3Array()
	var two := PackedVector3Array()
	for span: float in [-1.0, 0.0, .65]:
		var a := _on_iron(from + width * span)
		var b := _on_iron(to + width * span)
		if not a.is_finite() or not b.is_finite(): return
		var lift := Vector3.BACK * (.00025 if span == 0.0 else .00034)
		one.append(a + lift - origin)
		two.append(b + lift - origin)
	for side in 2:
		var shade := Color("#363b3c") if side == 0 else Color("#9b9c93")
		var normal := (two[side] - one[side]).cross(one[side + 1] - one[side]).normalized()
		if normal.z < 0: normal = -normal
		for pt: Vector3 in [one[side], two[side], one[side + 1], one[side + 1], two[side], two[side + 1]]:
			sheet.set_color(shade)
			sheet.set_normal(normal)
			sheet.add_vertex(pt)
