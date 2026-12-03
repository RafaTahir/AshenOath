extends SceneTree
## Bake the pen roll on the outer cover of C09's existing strapped archive book.
## godot --headless --path outputs/AshenOathTheRoadBetweenCrowns --script /absolute/path/to/bake_pens.gd
const SOURCE := "res://assets_external/characters_prepared/characters/ae95719dd448b9118c0d59d7.scn"
const OUTPUT := "res://assets/characters/vales_three_pens.res"
const LEATHER := Color("#82543a")
const LIP := Color("#af8157")
const LINING := Color("#463b33")
var anchor := Vector3.ZERO
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var slots := PackedByteArray()
var current := 0

func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("C09_MotionFittedAssembly",true,false) as MeshInstance3D
	var surface := -1
	for i in body.mesh.get_surface_count():
		var m := body.mesh.surface_get_material(i)
		if m != null and "TailoredPalette" in m.resource_name:
			surface = i
			break
	if surface < 0:
		push_error("C09's strapped pocket ledger is required as the mount.")
		actor.free()
		quit(1)
		return
	# The near cover is 111 mm wide, its upper outer corner next to the
	# pelvis-bound drawer key. Snap to the actual corner on the original board.
	var wanted := Vector3(.1755,1.1355,.1349)
	var nearest := INF
	var arrays := body.mesh.surface_get_arrays(surface)
	var original: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for p in original:
		var d := p.distance_squared_to(wanted)
		if d < nearest:
			nearest = d
			anchor = p
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var pelvis_slot := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"pelvis" or (body.skin.get_bind_name(i) == &"" and body.skin.get_bind_bone(i) == rig.find_bone("pelvis")):
			pelvis_slot = i
			break
	if pelvis_slot < 0 or nearest > .000025:
		push_error("Cannot seat the roll on Vale's original book cover.")
		actor.free()
		quit(1)
		return
	_tailor()
	_pen(1,Vector3(-.015,-.072,.016),Vector3(-.035,.123,.025),.00415,Color("#ac8553"),false)
	_pen(2,Vector3(.007,-.075,.018),Vector3(.010,.106,.030),.00475,Color("#b5a378"),false)
	_pen(3,Vector3(.027,-.073,.017),Vector3(.059,.143,.030),.0044,Color("#c59c62"),true)
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Vale's roll of cut reed pens"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape(&"FirstPenAway")
	mesh.add_blend_shape(&"SecondPenAway")
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in vertices.size():
		bones.append_array(PackedInt32Array([pelvis_slot,0,0,0]))
		weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
	var main := []
	main.resize(Mesh.ARRAY_MAX)
	main[Mesh.ARRAY_VERTEX] = vertices
	main[Mesh.ARRAY_NORMAL] = normals
	main[Mesh.ARRAY_COLOR] = colors
	main[Mesh.ARRAY_BONES] = bones
	main[Mesh.ARRAY_WEIGHTS] = weights
	main[Mesh.ARRAY_INDEX] = indices
	var shapes: Array = []
	for pen in [1,2]:
		var dp := PackedVector3Array()
		var dn := PackedVector3Array()
		dn.resize(vertices.size())
		for i in vertices.size():
			dp.append(anchor+Vector3(.006,-.067,.012)-vertices[i] if slots[i] == pen else Vector3.ZERO)
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = dp
		shape[Mesh.ARRAY_NORMAL] = dn
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,main,shapes)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Oiled leather, waxed thread and cut reed"
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .84
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,mat)
	var result := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	actor.free()
	quit(result)

func _vertex(p: Vector3,n: Vector3,tint: Color) -> int:
	var i := vertices.size()
	vertices.append(anchor+p)
	normals.append(n.normalized())
	colors.append(tint.srgb_to_linear())
	slots.append(current)
	return i

func _quad(ids: Array[int]) -> void:
	var a := ids[0]
	var b := ids[1]
	var c := ids[2]
	if (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).dot(normals[a]+normals[b]+normals[c]) > 0.:
		indices.append_array(PackedInt32Array([a,c,b,a,ids[3],c]))
	else:
		indices.append_array(PackedInt32Array([a,b,c,a,c,ids[3]]))

func _body(t: float, angle: float) -> Vector3:
	# Three channels share a folded back. The lower end is narrower and
	# blunted by the old seam; a scalloped opening leaves each pen separate.
	var x := sin(angle)
	var outward := maxf(cos(angle),0.)
	var channel := cos(x*PI*2.55)
	var width := lerpf(.031,.046,t)
	var z := .014+cos(angle)*lerpf(.009,.015,t)+outward*.0027*channel
	var top := .025+.007*(1.-x*x)+.003*channel
	return Vector3(.006+x*width,lerpf(-.100+.006*x*x,top,t),z)

func _tailor() -> void:
	var count := 36
	var rings: Array[PackedInt32Array] = []
	for t: float in [0.,.035,.085,.47,.89,.958,1.]:
		var row := PackedInt32Array()
		for i in count:
			var a := TAU*i/count
			var p := _body(t,a)
			var norm := (_body(t,a+.007)-_body(t,a-.007)).cross(_body(t+.005,a)-_body(t-.005,a)).normalized()
			var tint := LEATHER.lerp(LIP,.19+.13*cos(a*3.1)+.07*sin(t*20.+a))
			if t < .08: tint = tint.darkened(.22)
			if t > .95: tint = LIP.darkened(.05+.07*cos(a*7.))
			row.append(_vertex(p,norm,tint))
		if not rings.is_empty(): _join(rings.back(),row)
		rings.append(row)
	# An open, turned-in lip: the dark inside is visible in emptied slots.
	var rim: PackedInt32Array = rings.back()
	var inner := PackedInt32Array()
	var deep := PackedInt32Array()
	for i in count:
		var a := TAU*i/count
		var off := Vector3(sin(a)*.0027,0,cos(a)*.002)
		inner.append(_vertex(_body(1.,a)-off,Vector3.UP,LIP))
		deep.append(_vertex(_body(.73,a)-off,-Vector3(sin(a),0,cos(a)),LINING))
	_join(rim,inner)
	_join(inner,deep)
	var bottom := _vertex(Vector3(.006,-.008,.015),Vector3.UP,LINING)
	var sole := _vertex(Vector3(.006,-.100,.014),Vector3.DOWN,LEATHER.darkened(.3))
	for i in count:
		var j := (i+1)%count
		indices.append_array(PackedInt32Array([bottom,deep[i],deep[j],sole,rings[0][j],rings[0][i]]))
	for direction: int in [-1,1]:
		var seam := direction*.94
		for j in 12:
			var t := .10+.065*j
			_thread(_body(t,seam)+Vector3(0,0,.0008),_body(t+.028,seam+.018)+Vector3(0,0,.0008),.00067,Color("#d0b18c"))
	# Two leather tabs physically fold over the edge of the original board.
	for x: float in [-.023,-.005]:
		var spine := [Vector3(x,.005,-.027),Vector3(x,.009,-.012),Vector3(x,.008,.010),Vector3(x,-.015,.032)]
		for j in 3:
			var a: Vector3 = spine[j]
			var b: Vector3 = spine[j+1]
			var n := (Vector3.RIGHT.cross(b-a)).normalized()
			var d := Vector3.RIGHT*.0042
			_quad([_vertex(a-d,n,LEATHER),_vertex(a+d,n,LIP),_vertex(b+d,n,LEATHER),_vertex(b-d,n,LEATHER)])

func _join(a: PackedInt32Array,b: PackedInt32Array) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		_quad([a[i],a[j],b[j],b[i]])

func _thread(a: Vector3,b: Vector3,r: float,tint: Color) -> void:
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.BACK).normalized()
	var other := axis.cross(side)
	var rings: Array[PackedInt32Array] = []
	for point: Vector3 in [a,b]:
		var row := PackedInt32Array()
		for j in 5:
			var n := side*cos(TAU*j/5)+other*sin(TAU*j/5)
			row.append(_vertex(point+n*r,n,tint))
		rings.append(row)
	_join(rings[0],rings[1])

func _pen(slot: int,foot: Vector3,tip: Vector3,radius: float,tint: Color,cut: bool) -> void:
	current = slot
	var axis := foot.direction_to(tip)
	var side := Vector3.RIGHT.slide(axis).normalized()
	var front := side.cross(axis).normalized()
	var count := 12
	var previous := PackedInt32Array()
	for fraction: float in [0.,.50,.608,.616,.638,.646,.86,1.]:
		var row := PackedInt32Array()
		for j in count:
			var a := TAU*j/count
			var outward := side*cos(a)+front*sin(a)
			var rad := radius*(1.-fraction*.10)*(.982+.026*cos(a*3.+slot))
			var joint := fraction >= .616 and fraction < .646
			if joint: rad *= 1.12
			var p := foot.lerp(tip,fraction)+outward*rad
			var pigment := tint.darkened(.07+.09*maxf(sin(7.*a+slot),0.))
			if joint: pigment = pigment.darkened(.18)
			if fraction == 1.:
				if cut:
					# Oblique split writing nib. The high side is pared away and
					# the two tips have a small ink-filled cleft between them.
					p += axis * (-.011-.0105*sin(a))
					if j == 9: p -= axis*.003
					pigment = tint.lerp(Color("#352a24"),.75 if sin(a) < -.32 else .32)
				else:
					p += axis*(.0014*cos(3*a)+.0015*sin(a))
			row.append(_vertex(p,outward,pigment))
		if not previous.is_empty(): _join(previous,row)
		previous = row
	var inner := PackedInt32Array()
	var dark := PackedInt32Array()
	for j in count:
		var rim := vertices[previous[j]]-anchor
		var outward := side*cos(TAU*j/count)+front*sin(TAU*j/count)
		inner.append(_vertex(rim-outward*.00085,axis,tint.lightened(.16)))
		dark.append(_vertex(rim-outward*.00095-axis*.008,-outward,Color("#584635")))
	_join(previous,inner)
	_join(inner,dark)
	var hole := _vertex(tip-axis*(.035 if cut else .011),axis,Color("#3d3025"))
	for j in count:
		indices.append_array(PackedInt32Array([hole,dark[j],dark[(j+1)%count]]))
	current = 0
