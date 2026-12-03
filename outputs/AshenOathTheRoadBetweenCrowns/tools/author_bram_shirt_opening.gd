extends RefCounted

## A slanted opening on the carter's shirt, cut and stitched across the
## same triangles in both his breakfast pose and his final pose by the axle.
const ATLAS := "res://assets_external/characters_universal/runtime/Villager_Male_Atlas.png"
const POS := Vector2(.076, 1.284)
var sources: Array
var points: PackedVector3Array
var normals: PackedVector3Array
var triangles := PackedInt32Array()
var image: Image
var tool := SurfaceTool.new()
var incomplete := false
var wet := false

static func bake_into(figure: ArrayMesh, source: Array, posed: PackedVector3Array, posed_normals: PackedVector3Array, wet_shirt := false) -> void:
	var maker := new()
	maker.sources = source
	maker.points = posed
	maker.normals = posed_normals
	maker.wet = wet_shirt
	maker.image = Image.load_from_file(ProjectSettings.globalize_path(ATLAS))
	maker._gather()
	maker._sew(figure)

func _gather() -> void:
	var rest: PackedVector3Array = sources[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = sources[Mesh.ARRAY_INDEX]
	for i in range(0, faces.size(), 3):
		var a := rest[faces[i]]
		var b := rest[faces[i+1]]
		var c := rest[faces[i+2]]
		if maxf(a.x,maxf(b.x,c.x)) < POS.x-.064 or minf(a.x,minf(b.x,c.x)) > POS.x+.064: continue
		if maxf(a.y,maxf(b.y,c.y)) < POS.y-.045 or minf(a.y,minf(b.y,c.y)) > POS.y+.045: continue
		triangles.append_array(faces.slice(i,i+3))

func _hit(xy: Vector2) -> Dictionary:
	var rest: PackedVector3Array = sources[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = sources[Mesh.ARRAY_TEX_UV]
	var found := {}
	var depth := -INF
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var b := triangles[i+1]
		var c := triangles[i+2]
		var ab := Vector2(rest[b].x-rest[a].x, rest[b].y-rest[a].y)
		var ac := Vector2(rest[c].x-rest[a].x, rest[c].y-rest[a].y)
		var det := ab.cross(ac)
		if absf(det) < 1.e-10: continue
		var off := xy - Vector2(rest[a].x,rest[a].y)
		var u := off.cross(ac)/det
		var v := ab.cross(off)/det
		var w := 1.-u-v
		if minf(u,minf(v,w)) < -.00002: continue
		var z := w*rest[a].z + u*rest[b].z + v*rest[c].z
		if z <= depth: continue
		depth = z
		var uv := uvs[a]*w + uvs[b]*u + uvs[c]*v
		var cloth := image.get_pixel(clampi(int(uv.x*image.get_width()),0,image.get_width()-1),clampi(int(uv.y*image.get_height()),0,image.get_height()-1))
		found = {"p":points[a]*w + points[b]*u + points[c]*v, "n":(normals[a]*w + normals[b]*u + normals[c]*v).normalized(), "cloth":cloth}
	if found.is_empty(): incomplete = true
	return found

func _seam(t: float) -> Vector2:
	return POS + Vector2(.108*(t-.5), .032*(t-.5) - .005*sin(PI*t))

func _sew(figure: ArrayMesh) -> void:
	var middle := _hit(_seam(.50))
	var left := _hit(_seam(.10))
	var right := _hit(_seam(.90))
	if middle.is_empty() or left.is_empty() or right.is_empty():
		push_error("Bram's chest is missing its shirt opening")
		return
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index := 0
	# From the shirt front to its raised edge and the turned-back inner
	# facing. Cut the opening across the nap, with the free end worn pale.
	var rows := [-.011,-.006,-.0025,-.0009,.0009,.0035,.007,.0095]
	for row in rows.size():
		for col in 33:
			var t := col / 32.
			var arch := pow(maxf(0.,sin(PI*t)),.68)
			var h := _hit(_seam(t) + Vector2(0,rows[row]*(.22+.78*arch)))
			if h.is_empty(): return
			var fiber := .023 * sin(col*2.95 + row*.84)
			var rise: float = [.0004,.0026,.0052,.0057,.001,.004,.002,.0004][row]
			var color: Color = h.cloth
			if row in [3,4]: color = color.darkened(.53)
			if row in [2,5]: color = color.lightened(.08)
			if wet: color = color.darkened(.13 + .045*arch)
			tool.set_color(color.lightened(maxf(0.,fiber)).darkened(maxf(0.,-fiber)))
			tool.set_normal(h.n)
			tool.add_vertex(h.p+h.n*(.00032+rise*arch))
			if row>0 and col>0:
				for n: int in [index-34,index-1,index,index-34,index,index-33]: tool.add_index(n)
			index += 1
	for i in 10:
		var t := .045 + i*.100
		for row in 4:
			for col in 3:
				var lift := sin(PI*row/3.)
				var h := _hit(_seam(t+.032*row/3.) + Vector2(0,-.008 + (col-1)*.00065))
				if h.is_empty(): return
				var thread: Color = h.cloth.lerp(Color("#a59877"),.43 if not wet else .28)
				tool.set_color(thread.darkened(.12 if col != 1 else 0.))
				tool.set_normal(h.n)
				tool.add_vertex(h.p+h.n*(.003+lift*.001))
				if row>0 and col>0:
					for n: int in [index-4,index-1,index,index-4,index,index-3]: tool.add_index(n)
				index += 1
	if incomplete: return
	var m := StandardMaterial3D.new()
	m.resource_name = "Carter’s turned shirt facing"
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = .87 if wet else .96
	tool.set_material(m)
	tool.commit(figure)
	figure.surface_set_name(figure.get_surface_count()-1,"BramShirtOpening")
	var outward: Vector3 = middle.n
	var along := (Vector3(right.p)-Vector3(left.p)).slide(outward).normalized()
	var up := outward.cross(along).normalized()
	var seat := Transform3D(Basis(along,up,outward), middle.p + outward*.004)
	figure.set_meta("purse_opening",seat)
	print("Bram's ", "road" if wet else "breakfast", " shirt opening ", seat)
