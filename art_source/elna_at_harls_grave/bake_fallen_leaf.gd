extends SceneTree

## One dry leaf from the herb border. Its origin is the point Elna grips.
const OUTPUT := "res://assets/narrative_props/greyfen/elna_fallen_leaf.res"
const RINGS := 24
const COLUMNS := 8
var blade := SurfaceTool.new()
var veins := SurfaceTool.new()

func _initialize() -> void:
	for layer: SurfaceTool in [blade, veins]: layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in RINGS:
		for column in COLUMNS:
			var t := float(step)/RINGS
			var next_t := float(step+1)/RINGS
			var u := -1.+2.*column/COLUMNS
			var next_u := -1.+2.*(column+1)/COLUMNS
			_triangle(blade, _surface(t,u), _surface(next_t,u), _surface(t,next_u), _pigment(t,u))
			_triangle(blade, _surface(next_t,u), _surface(next_t,next_u), _surface(t,next_u), _pigment(next_t,next_u))
	var rib := PackedVector3Array([Vector3.ZERO, Vector3(.005,.0009,-.0004)])
	for index in 25: rib.append(_surface(float(index)/24., 0.) + Vector3.UP*.00036)
	_twig(rib, .00091, Color("#927448"))
	for side in [-1.,1.]:
		for branch in 6:
			var t := .105 + branch*.123 + (.027 if side>0. else 0.)
			var line := PackedVector3Array()
			for index in 7:
				var f := float(index)/6.
				line.append(_surface(t+.126*f, side*(.04+.87*f)) + Vector3.UP*.00024)
			_twig(line, .00033, Color("#8e724c"))
	var mesh := ArrayMesh.new()
	for layer: SurfaceTool in [blade,veins]:
		layer.generate_normals()
		layer.index()
		layer.commit(mesh)
	for i in 2:
		var m := StandardMaterial3D.new()
		m.resource_name = "Rolled winter leaf" if i==0 else "Dry ribs and stalk"
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = .94
		m.metallic_specular = .18
		mesh.surface_set_material(i,m)
	mesh.resource_name = "The leaf among Harl’s winter herbs"
	var err := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Built Elna’s winter leaf, ",error_string(err))
	quit(err)

func _surface(t: float,u: float) -> Vector3:
	var w := .0179*pow(maxf(.006,sin(t*PI)),.8)*(1.08-.31*t)
	var edge := pow(absf(u), 4.)
	var tooth := .00084*(.5+.5*cos(TAU*t*12.))*edge*sin(t*PI)
	var worn := exp(-pow((t-.702)/.041,2.))*.0051 if u<0. else 0.
	var z := .0043*sin(t*PI*1.3)+(w-tooth-worn*edge)*u
	var roll := absf(u)*(.002+.0039*t) + u*.0024*cos(PI*t*1.7)
	var y := .0007 + .0048*sin(t*PI)-.003*t*t + roll*sin(t*PI)
	return Vector3(.0093+.071*t+.00075*edge*sin(t*TAU*8.),y,z)

func _pigment(t: float,u: float) -> Color:
	var fade := .47+.18*sin(t*39.+u*3.2)+.085*cos(u*14.-t*19.)
	var ochre := Color("#9b754c").lerp(Color("#65503b"),clampf(fade,0.,1.))
	return ochre.darkened(.27*pow(absf(u),3.)+.11*t*t)

func _triangle(layer: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	layer.set_color(tint)
	layer.add_vertex(a)
	layer.add_vertex(b)
	layer.add_vertex(c)

func _twig(points: PackedVector3Array, radius: float, color: Color) -> void:
	var previous := PackedVector3Array()
	for i in points.size():
		var tangent := (points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]).normalized()
		var side := tangent.cross(Vector3.UP).normalized()
		var upward := side.cross(tangent)
		var ring := PackedVector3Array()
		for j in 5:
			var a := TAU*j/5.
			ring.append(points[i]+(side*cos(a)+upward*sin(a))*radius*lerpf(1.,.17,float(i)/(points.size()-1)))
		if not previous.is_empty():
			for j in 5:
				var k := (j+1)%5
				_triangle(veins,previous[j],ring[j],ring[k],color)
				_triangle(veins,previous[j],ring[k],previous[k],color)
		previous = ring
