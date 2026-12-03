extends SceneTree
## Forge the joined length that actually runs through the yew-wall wedges.
## Four equal advances keep each rigid link round as it passes the bend.
const OUT := "res://assets/narrative_props/greyfen/tors_repaired_chain.res"
const PITCH := .049
const STOCK := .0045
const STRAIGHT := .0135
const LOOP_RADIUS := .0155
const BEND := .22
const RUN := .14
const CROSS_SECTIONS := 9
const ADVANCES := 4
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var poses: Array[Dictionary] = []
var bounds := AABB()

func _initialize() -> void:
	for i in ADVANCES: poses.append({"p": PackedVector3Array(), "n": PackedVector3Array()})
	for link in range(-24, 27): _link(link)
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var blends: Array[Array] = []
	for i in ADVANCES:
		mesh.add_blend_shape("ThroughWedge%d" % (i+1))
		var morph := []
		morph.resize(Mesh.ARRAY_MAX)
		morph[Mesh.ARRAY_VERTEX] = poses[i].p
		morph[Mesh.ARRAY_NORMAL] = poses[i].n
		blends.append(morph)
	var base := []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX] = points
	base[Mesh.ARRAY_NORMAL] = normals
	base[Mesh.ARRAY_COLOR] = colors
	base[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, blends)
	var iron := StandardMaterial3D.new()
	iron.resource_name = "Hammered iron, bright inside the worn links"
	iron.vertex_color_use_as_albedo = true
	iron.vertex_color_is_srgb = true
	iron.metallic = .68
	iron.roughness = .52
	mesh.surface_set_material(0, iron)
	mesh.surface_set_name(0, "Fifty-one individually forged links")
	mesh.resource_name = "Tor's repaired length at the yew"
	mesh.set_meta("grip", Vector3(0., .9255, .189))
	mesh.set_meta("weld", Vector3(-.005, .8945, .1935))
	mesh.set_meta("bearing", Vector3(.453, .890, .055))
	mesh.set_meta("feed", Vector3(RUN, 0., 0.))
	mesh.set_meta("stock", STOCK)
	mesh.custom_aabb = bounds.grow(.002)
	var result := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Forged ", points.size(), " vertices along the smith’s repaired chain: ", error_string(result))
	quit(result)

# The frame slides along true arc length. Tor's working link stays straight
# for the full fourteen-centimetre pull. The course turns into the aperture.
func _frame(s: float, link: int) -> Transform3D:
	var p := Vector3(s, .91, .189)
	var tangent := Vector3.RIGHT
	if s < -.30:
		var d := -.30 - s
		var a := minf(.92, d / .53)
		tangent = Vector3(cos(a), sin(a), 0.)
		p = Vector3(-.30 - .53*sin(a), .91 - .53*(1.-cos(a)), .189) - tangent*maxf(0., d - .53*.92)
	elif s > .25:
		var d := s - .25
		var a := minf(PI*.5, d / BEND)
		tangent = Vector3(cos(a), 0., -sin(a))
		p = Vector3(.25+BEND*sin(a), .91, .189-BEND*(1.-cos(a))) + tangent*maxf(0., d-BEND*PI*.5)
	var up := Vector3.UP.slide(tangent).normalized()
	var roll := PI*.5 if posmod(link, 2) == 1 else 0.
	if absi(link) > 2: roll += .024*sin(link*1.91)
	up = up.rotated(tangent, roll)
	return Transform3D(Basis(tangent, up, tangent.cross(up)), p)

func _link(link: int) -> void:
	var frames: Array[Transform3D] = []
	for i in range(ADVANCES+1): frames.append(_frame(link*PITCH + RUN*i/float(ADVANCES), link))
	var outline: Array[Vector4] = []
	for i in 8:
		var t := i/8.
		outline.append(Vector4(lerpf(-STRAIGHT, STRAIGHT, t), LOOP_RADIUS, 0., 1.))
	for i in 17:
		var a := PI*.5 - PI*i/17.
		outline.append(Vector4(STRAIGHT+LOOP_RADIUS*cos(a), LOOP_RADIUS*sin(a), cos(a), sin(a)))
	for i in 8:
		var t := i/8.
		outline.append(Vector4(lerpf(STRAIGHT, -STRAIGHT, t), -LOOP_RADIUS, 0., -1.))
	for i in 17:
		var a := -PI*.5 - PI*i/17.
		outline.append(Vector4(-STRAIGHT+LOOP_RADIUS*cos(a), LOOP_RADIUS*sin(a), cos(a), sin(a)))
	var first := points.size()
	for i in outline.size():
		var point := outline[i]
		for j in CROSS_SECTIONS:
			var a := TAU*j/CROSS_SECTIONS
			var radial := Vector3(point.z*cos(a), point.w*cos(a), sin(a))
			var scar := 0.
			if link == 0 and point.y < -.014:
				scar = exp(-pow((point.x + .0045 - .0014*sin(a))/.0034, 2.))
			var forge := .026*sin(2.*a+link*.61)*sin(i*.74+link*.2)
			if link == 0 and point.y > .013: forge = 0.
			var local := Vector3(point.x, point.y, 0.) + radial * STOCK*(1.+forge+.22*scar)
			var n := radial.normalized()
			var p := frames[0] * local
			var normal := frames[0].basis * n
			points.append(p)
			normals.append(normal)
			bounds = bounds.expand(p)
			var inner := smoothstep(.45, .98, -cos(a))
			var wear := inner * (.45+.55*absf(point.z))
			var shade := .04*sin(link*1.23 + i*.4 + sin(a))
			var col := Color("#504e4b").lerp(Color("#a19c8c"), .78*wear).lightened(maxf(shade,0.)).darkened(maxf(-shade,0.))
			colors.append(col.lerp(Color("#786557"), scar*.63))
			for phase in ADVANCES:
				var target: Vector3 = frames[phase+1] * local
				var tn: Vector3 = frames[phase+1].basis * n
				poses[phase].p.append(target - p)
				poses[phase].n.append(tn - normal)
				bounds = bounds.expand(target)
			var next_i := (i+1)%outline.size()
			var next_j := (j+1)%CROSS_SECTIONS
			var v := first + i*CROSS_SECTIONS+j
			var w := first + next_i*CROSS_SECTIONS+j
			var x := first + next_i*CROSS_SECTIONS+next_j
			var y := first + i*CROSS_SECTIONS+next_j
			# On the upper straight, the forward and transverse steps have
			# clockwise winding as viewed from outside the link stock.
			indices.append_array(PackedInt32Array([v,w,x,v,x,y]))
