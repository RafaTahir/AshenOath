extends SceneTree

## Short surviving foot of the inspection ladder. -Z runs away from the worker.
const OUT := "res://assets/narrative_props/greyfen/mill_inspection_ladder.res"
var surface := SurfaceTool.new()
var oak := Color(.305,.235,.159)
var ash := Color(.435,.360,.263)

func _initialize() -> void:
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	wood.vertex_color_is_srgb = true
	wood.roughness = .91
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(wood)
	for side in [-1.,1.]:
		var x := float(side)*.195
		var offset := .045 if side < 0 else -.035
		# The two splits taper into original fibres at different heights.
		var rows := [
			[.315+offset,.061,.057], [.287,.063,.060], [.135,.067,.063],
			[-.15,.067,.064],[-.45,.060,.060],[-.74,.061,.056],
			[-.88+offset,.052,.045],[-.97+offset,.026,.024],[-1.047+offset,.009,.011]]
		_wood(rows, Vector3(x,.032,0), Basis.IDENTITY, oak.lightened(.018 if side > 0 else .0), true)
	for j in range(3):
		var z := [.218,-.201,-.594][j] as float
		# End tenons protrude very slightly. The fore edge of the central rung
		# is at z=-.177 where the surviving tread meets the actual boot.
		_wood([[.225,.038,.039],[.196,.042,.041],[.161,.048,.045],
			[.079,.047,.042],[-.006,.048,.040],[-.112,.048,.041],
			[-.191,.044,.042],[-.223,.035,.038]],
			Vector3(0,.024,z),Basis(Vector3.UP,PI*.5),ash.lightened(float(j)*.015),false)
		for side in [-1.,1.]:
			_peg(float(side)*.195,z,.065)
	var mesh := ArrayMesh.new()
	surface.index()
	surface.commit(mesh)
	mesh.resource_name = "Worn gallery ladder with wedged ash rungs"
	var result := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)
	if result != OK: push_error(error_string(result))
	quit(result)

func _wood(rows: Array, center: Vector3, frame: Basis, base: Color, rail: bool) -> void:
	var sections: Array[PackedVector3Array] = []
	# Extra positions on the upper face carry rubbed high spots and long grain.
	var rim := [Vector2(-.5,-.35),Vector2(-.36,-.5),Vector2(.35,-.5),Vector2(.50,-.32),
		Vector2(.50,.28),Vector2(.38,.47),Vector2(.20,.50),Vector2(.15,.50),
		Vector2(-.19,.50),Vector2(-.23,.50),Vector2(-.38,.47),Vector2(-.50,.30)]
	for j in rows.size():
		var r: Array = rows[j]
		var points := PackedVector3Array()
		for i in rim.size():
			var k: Vector2 = rim[i]
			var grain := .0013*sin(j*1.53+i*1.28)
			var z := float(r[0])
			if rail and j >= rows.size()-2: z -= .018*cos(i*.92+j*.37)
			points.append(center + frame*Vector3(k.x*float(r[1])+grain,
				k.y*float(r[2]), z))
		sections.append(points)
	for j in sections.size()-1:
		for i in rim.size():
			var k := (i+1)%rim.size()
			var tint := base.lightened(.135 if i in [4,5,9] else .050 if i == 7 else 0.)
			if i in [6,8]: tint = tint.darkened(.12 if rail else .09)
			if rail and j >= sections.size()-3: tint = tint.lerp(Color(.57,.452,.299),.38)
			if not rail and j in [3,4] and i in [5,7,9]: tint = tint.lightened(.08)
			var inside := Vector3.ZERO
			for p in sections[j]: inside += p
			for p in sections[j+1]: inside += p
			inside /= float(rim.size()*2)
			_tri(sections[j][i],sections[j][k],sections[j+1][k],inside,tint)
			_tri(sections[j][i],sections[j+1][k],sections[j+1][i],inside,tint)
	for j in [0,sections.size()-1]:
		var section := sections[j] as PackedVector3Array
		var middle := Vector3.ZERO
		for p in section: middle += p
		middle /= float(section.size())
		var inner := middle + frame*Vector3(0,0,-.02 if j == 0 else .02)
		for i in section.size():
			_tri(middle,section[i],section[(i+1)%section.size()],inner,base.lightened(.08+.035*sin(i*2.3)))

func _peg(x: float, z: float, y: float) -> void:
	var c := Vector3(x,y,z)
	for i in 8:
		var a := TAU*float(i)/8.
		var b := a+TAU/8.
		var p := c+Vector3(cos(a)*.008,.0006*sin(a*3.),sin(a)*.009)
		var q := c+Vector3(cos(b)*.008,.0006*sin(b*3.),sin(b)*.009)
		_tri(c,p,q,c-Vector3.UP*.012,Color(.33,.256,.174).lightened(.055*cos(a)))

func _tri(a: Vector3, b: Vector3, c: Vector3, inner: Vector3, tint: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.is_zero_approx(): return
	var front := n.dot((a+b+c)/3.-inner)>0.
	if not front: n = -n
	for p: Vector3 in ([a,c,b] if front else [a,b,c]):
		surface.set_normal(n)
		surface.set_color(tint)
		surface.add_vertex(p)
