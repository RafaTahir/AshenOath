extends SceneTree

## Bake Rook's scratched scrap, a kitchen stool and the two sorts of counters.
## The scene's origin is the existing trestle surface. +Z is Bera's side.
const OUT := "res://assets/narrative_props/greyfen/bera_three_marks"
const HALF := Vector2(0.164, 0.146)
const TOP := 0.020
const STEP := 0.077
var surface: SurfaceTool
var substrate: StandardMaterial3D
var counters: StandardMaterial3D

func _initialize() -> void:
	substrate = StandardMaterial3D.new()
	substrate.resource_name = "Split and rubbed kitchen timber"
	substrate.vertex_color_use_as_albedo = true
	substrate.vertex_color_is_srgb = true
	substrate.roughness = 0.87
	substrate.albedo_texture = _woodgrain()
	counters = StandardMaterial3D.new()
	counters.resource_name = "River chalk and dried field beans"
	counters.vertex_color_use_as_albedo = true
	counters.vertex_color_is_srgb = true
	counters.roughness = 0.71
	var fixed := ArrayMesh.new()
	fixed.resource_name = "A scratched three by three plank at the next table"
	_begin(substrate)
	_plank()
	_stool()
	_finish(fixed, "Riven plank and low stool")
	_begin(counters)
	_stone(Vector3(-0.078, TOP+0.0028, 0.079), Vector3(0.0168,0.0065,0.0127), 0.71)
	_stone(Vector3(-0.002, TOP+0.0035,-0.073), Vector3(0.0146,0.0061,0.0158), 2.26)
	_finish(fixed, "Two pale river pebbles")
	var bean := ArrayMesh.new()
	bean.resource_name = "A dark field bean with its pale hilum"
	_begin(counters)
	_field_bean()
	_finish(bean, "Dried testa and hilum")
	var err := ResourceSaver.save(fixed, OUT+".res", ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
	if err == OK: err = ResourceSaver.save(bean, OUT+"_bean.res", ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error("Could not bake the Three Marks pieces: " + error_string(err))
	quit(err)

func _begin(mat: Material) -> void:
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(mat)

func _finish(mesh: ArrayMesh, name_: String) -> void:
	surface.index()
	var index := mesh.get_surface_count()
	surface.commit(mesh)
	mesh.surface_set_name(index, name_)

func _woodgrain() -> PortableCompressedTexture2D:
	var image := Image.create_empty(384, 256, false, Image.FORMAT_RGB8)
	var cathedrals := FastNoiseLite.new()
	cathedrals.seed = 17114
	cathedrals.frequency = 0.055
	var flecks := FastNoiseLite.new()
	flecks.seed = 8753
	flecks.frequency = 0.58
	for y in image.get_height():
		for x in image.get_width():
			var direction := float(y)+1.8*sin(x*0.013+y*0.034)+2.6*cathedrals.get_noise_2d(x*0.24,y)
			var knot := Vector2((x-278.0)*0.26, y-37.0).length()
			direction += sin(knot*0.32)*2.8*exp(-knot*0.065)
			var winter := pow(0.5+0.5*sin(direction*1.57+cathedrals.get_noise_2d(x*0.1,direction)*7.0), 7.0)
			var stripe := cathedrals.get_noise_2d(x*0.18,direction*2.1)
			var pore := flecks.get_noise_2d(x*0.27,y*1.4)
			var wear := 0.035*exp(-pow((x-181.)/138.,2.)-pow((y-162.)/81.,2.))
			var value := 0.80 - 0.076*winter + 0.065*stripe + 0.026*pore + wear
			image.set_pixel(x,y,Color(value,value*0.986,value*0.95))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture

func _v(p: Vector3, n: Vector3, tint: Color, uv: Vector2) -> void:
	surface.set_normal(n.normalized())
	surface.set_uv(uv)
	surface.set_color(tint)
	surface.add_vertex(p)

func _uv(p: Vector3, normal: Vector3) -> Vector2:
	if absf(normal.y)>0.48: return Vector2(p.x / 0.331 + 0.5,p.z / 0.291 + 0.5)
	if absf(normal.x)>0.70: return Vector2(p.z*3.7+0.55,p.y*3.4+0.34)
	return Vector2(p.x*3.4+0.5,p.y*3.4+0.4)

func _face(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var cross := (b-a).cross(c-a)
	if cross.length_squared()<1.0e-19: return
	var n := cross.normalized()
	if n.dot(normal) < 0.0: n = -n
	_v(a,n,ca,_uv(a,n))
	if cross.dot(n) > 0.0:
		_v(c,n,cc,_uv(c,n))
		_v(b,n,cb,_uv(b,n))
	else:
		_v(b,n,cb,_uv(b,n))
		_v(c,n,cc,_uv(c,n))

func _flat(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
	_face(a,b,c,normal,color,color,color)
	_face(a,c,d,normal,color,color,color)

func _cuts(limit: float) -> Array[float]:
	var values: Array[float] = [-limit,-limit+0.0023,-0.128,-0.116,-0.102,-0.08,0.0,0.079,0.103,0.115,0.128,limit-0.0023,limit]
	for mark: float in [-STEP*0.5, STEP*0.5]:
		for shoulder: float in [-0.0031,-0.0016,0.0,0.0008,0.0024]: values.append(mark+shoulder)
	values.sort()
	return values

func _score(a: float,t: float,start: float,end: float) -> float:
	var weight := smoothstep(start,start+0.017,t)*(1.0-smoothstep(end-0.014,end,t))
	# One side of a knife cut is pushed down. Its lifted lip catches light.
	if a < -0.0031 or a > 0.0024: return 0.0
	if a < 0.0: return lerpf(0.0,1.0,smoothstep(-0.0027,0.0,a))*weight
	return (1.0-smoothstep(0.0,0.0021,a))*weight

func _top_point(x: float,z: float) -> Dictionary:
	var d := STEP*0.5
	var first := _score(x+d, z,-0.126,0.118)
	var second := _score(x-d,z,-0.118,0.125)
	var third := _score(z+d,x,-0.134,0.116)
	var fourth := _score(z-d,x,-0.119,0.130)
	var score := maxf(maxf(first,second), maxf(third,fourth))
	var warp_x := (0.00065*sin(22.0*z+1.1)+z*0.007) * (1.0-clampf(absf(x)/HALF.x,0.,1.))
	var warp_z := (0.00050*sin(19.0*x-0.3)-x*0.006) * (1.0-clampf(absf(z)/HALF.y,0.,1.))
	var z_edge := smoothstep(HALF.y-0.0023,HALF.y,absf(z))
	var x_edge := smoothstep(HALF.x-0.0023,HALF.x,absf(x))
	# Worn wane and one shallow notch in the end grain leave an irregular
	# edge instead of a cubical board pretending to be broken timber.
	var notch := 0.0044*exp(-pow((z+0.079)/0.017,2.0))
	var rim_x := -signf(x)*x_edge*(0.0006+0.0011*sin(z*85.)+notch)
	var rim_z := z_edge*(0.0006*cos(x*46.)-0.0004*sin(x*102.))
	var height := TOP - 0.00195*score - 0.0018*maxf(z_edge,x_edge)
	var face := Color("#bda27f").lerp(Color("#594735"),0.76*score)
	if absf(score-0.5)<0.22: face = face.lightened(0.12*(0.72-score))
	return {"p":Vector3(x+warp_x+rim_x,height,z+warp_z+rim_z),"c":face}

func _plank() -> void:
	var xs := _cuts(HALF.x)
	var zs := _cuts(HALF.y)
	var top: Array = []
	for z: float in zs:
		var row: Array[Dictionary] = []
		for x: float in xs: row.append(_top_point(x,z))
		top.append(row)
	for j in range(zs.size()-1):
		for i in range(xs.size()-1):
			var a: Dictionary = top[j][i]
			var b: Dictionary = top[j][i+1]
			var c: Dictionary = top[j+1][i+1]
			var e: Dictionary = top[j+1][i]
			_face(a.p,b.p,c.p,Vector3.UP,a.c,b.c,c.c)
			_face(a.p,c.p,e.p,Vector3.UP,a.c,c.c,e.c)
	var border: Array[Vector3] = []
	for i in xs.size(): border.append(top[0][i].p)
	for j in range(1,zs.size()): border.append(top[j][-1].p)
	for i in range(xs.size()-2,-1,-1): border.append(top[-1][i].p)
	for j in range(zs.size()-2,0,-1): border.append(top[j][0].p)
	for i in border.size():
		var a := border[i]
		var b := border[(i+1)%border.size()]
		var down_a := Vector3(a.x*0.993,0.0005,a.z*0.992)
		var down_b := Vector3(b.x*0.993,0.0005,b.z*0.992)
		var outer := Vector3(a.x+b.x,0.0,a.z+b.z).normalized()
		var end := absf(b.z-a.z)>absf(b.x-a.x)
		_flat(a,b,down_b,down_a,outer,Color("#937958") if end else Color("#ab8e68"))
		_face(down_a,down_b,Vector3(0,0.0005,0),Vector3.DOWN,Color("#8c7457"),Color("#8c7457"),Color("#8c7457"))
	# Old knife scores sit at the fringe, distinctly thinner than the game.
	_scar(Vector2(-0.153,0.092),Vector2(-0.110,0.073),0.00065)
	_scar(Vector2(0.108,-0.117),Vector2(0.147,-0.131),0.00046)
	_scar(Vector2(-0.136,-0.113),Vector2(-0.091,-0.132),0.00043)

func _scar(start: Vector2, end: Vector2, width: float) -> void:
	var side := (end-start).normalized().orthogonal()*width
	var a := Vector3(start.x,TOP+0.00012,start.y)
	var b := Vector3(end.x,TOP+0.00012,end.y)
	var mid := a.lerp(b,0.55)
	var rib := Vector3(side.x,0,side.y)
	_face(a,mid+rib,b,Vector3.UP,Color("#a58e6e"),Color("#776047"),Color("#ab9575"))
	_face(a,b,mid-rib,Vector3.UP,Color("#a58e6e"),Color("#ab9575"),Color("#cdb595"))

func _beam(a: Vector3, b: Vector3, width: float, depth: float, wood: Color) -> void:
	var up := a.direction_to(b)
	var east := Vector3.RIGHT.slide(up)
	if east.length_squared()<0.001: east = Vector3.UP.slide(up)
	east = east.normalized()*width*0.5
	var north := up.cross(east).normalized()*depth*0.5
	var corners := [east+north,east-north,-east-north,-east+north]
	for i in 4:
		var p: Vector3 = corners[i]
		var q: Vector3 = corners[(i+1)%4]
		_flat(a+p,b+p,b+q,a+q,(p+q).normalized(),wood)
	_flat(a+corners[0],a+corners[1],a+corners[2],a+corners[3],-up,wood.darkened(0.13))
	_flat(b+corners[0],b+corners[1],b+corners[2],b+corners[3],up,wood)

func _stool() -> void:
	# Three splayed legs leave the skin and hem entirely outside the seat;
	# this small fetched stool is distinct from the landing's long rest bench.
	var center := Vector3(0,-0.358,0.53)
	var taper := [Vector2(-0.158,-0.115),Vector2(-0.12,-0.139), Vector2(0.105,-0.141),
		Vector2(0.158,-0.105),Vector2(0.155,0.102),Vector2(0.115,0.135),Vector2(-0.116,0.14),Vector2(-0.159,0.104)]
	var thickness := 0.036
	for i in taper.size():
		var p: Vector2 = taper[i]
		var q: Vector2 = taper[(i+1)%taper.size()]
		var a := center+Vector3(p.x,thickness*0.5,p.y)
		var b := center+Vector3(q.x,thickness*0.5,q.y)
		var bottom := Vector3.DOWN*thickness
		_face(center+Vector3.UP*thickness*0.5,a,b,Vector3.UP,Color("#b79773"),Color("#a68a66"),Color("#bba183"))
		_flat(a,b,b+bottom,a+bottom,Vector3(p.x+q.x,0,p.y+q.y),Color("#8d7458"))
		_face(center+Vector3.DOWN*thickness*0.5,a+bottom,b+bottom,Vector3.DOWN,Color("#877058"),Color("#877058"),Color("#877058"))
	for point: Vector2 in [Vector2(-0.11,-0.08),Vector2(0.11,-0.08),Vector2(0.,0.094)]:
		var leg := center+Vector3(point.x,-0.013,point.y)
		var foot := Vector3(point.x*1.30,-0.84,center.z+point.y*1.32)
		_beam(foot,leg,0.032,0.037,Color("#987b5b"))
	_beam(Vector3(-0.135,-0.69,0.43),Vector3(0.135,-0.69,0.43),0.022,0.024,Color("#897054"))

func _stone(at: Vector3, radii: Vector3, seed_: float) -> void:
	var bands := 9
	var sides := 19
	var rings: Array = []
	for i in range(bands+1):
		var lat := -PI*0.5 + PI*i/bands
		var ring: Array[Vector3] = []
		for j in sides:
			var a := TAU*j/sides
			var r := 1.0+0.068*sin(3.*a+seed_)+0.027*cos(5.*a+seed_*2.)+0.035*sin(3.*lat+a)
			var y := maxf(-at.y+TOP+0.0001,radii.y*sin(lat))
			ring.append(at+Vector3(radii.x*cos(a)*cos(lat)*r,y,radii.z*sin(a)*cos(lat)*r))
		rings.append(ring)
	var shade := Color("#c9c4ad") if seed_<1. else Color("#ddd7bc")
	_shell(rings,at,shade,0.11,seed_)

func _field_bean() -> void:
	var bands := 12
	var sides := 27
	var rings: Array = []
	for i in range(bands+1):
		var lat := -PI*0.5+PI*i/bands
		var ring: Array[Vector3] = []
		for j in sides:
			var a := TAU*j/sides
			var end := cos(a)*cos(lat)
			var waist := exp(-pow(end*3.1,2.0))*maxf(0.,sin(a))
			var radius := 1.+0.04*sin(3.*a+lat)-0.21*waist
			ring.append(Vector3(0.0126*end,0.0051+0.0051*sin(lat),0.0081*sin(a)*cos(lat)*radius+0.00155*end*end))
		rings.append(ring)
	_shell(rings,Vector3.UP*0.0051,Color("#503728"),0.17,2.7)
	# Hilum on the outward shoulder, a short curved pale line in its groove.
	var previous := Vector3.ZERO
	for i in 11:
		var f := i/10.
		var x := lerpf(-0.0058,0.0051,f)
		var z := 0.0038+0.0008*sin(PI*f)
		var y := 0.0051+0.0051*sqrt(maxf(0.,1.0-pow(x/0.0126,2.0)-pow(z/0.0081,2.0)))+0.00022
		var p := Vector3(x,y,z)
		if i>0:
			var n := Vector3(0,0.88,0.38)
			var pad := Vector3(0,-0.00018,0.00055)*sin(PI*(f-0.05))
			_flat(previous-pad,p-pad,p+pad,previous+pad,n,Color("#987852"))
		previous = p

func _shell(rings: Array, center: Vector3, tint: Color, mottling: float, seed_: float) -> void:
	for i in range(rings.size()-1):
		for j in rings[i].size():
			var k: int = (j+1)%rings[i].size()
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][k]
			var c: Vector3 = rings[i+1][k]
			var d: Vector3 = rings[i+1][j]
			var outward := (a+b+c+d)*0.25-center
			var tone := tint.lightened(mottling*(0.45+0.26*sin(seed_+float(j)*0.93)+0.18*cos(float(i)*0.71+0.56*j)))
			_flat(a,b,c,d,outward,tone)
