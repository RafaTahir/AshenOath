extends SceneTree
## Cartwright's freight yard behind the figure in the first memory.
const OUT := "res://assets/narrative_props/prologue/bram_breakfast_yard.res"
const OAK := Color("#82715a")
const PINE := Color("#a68a64")
const MORTAR := Color("#ab9c80")
const DIRT := Color("#75644d")
var surface := SurfaceTool.new()
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	rng.seed = 14076
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ground()
	_wall()
	_barrel(Vector3(-.93,0,-.95),.32,.93,.16)
	_barrel(Vector3(-1.51,0,-1.12),.29,.86,-.12)
	_crate(Vector3(1.02,.04,-1.18),.87,.52,.59)
	_crate(Vector3(1.19,.57,-1.26),.57,.38,.42)
	surface.generate_normals()
	surface.index()
	var mesh := surface.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,mat)
	mesh.resource_name = "Freight yard in the morning"
	var code := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Bram's freight yard: ", error_string(code))
	quit(code)

func _ground() -> void:
	var grid: Array[PackedVector3Array] = []
	for iz in 19:
		var row := PackedVector3Array()
		for ix in 25:
			var p := Vector3(-3.6+ix*.30,-.014,-2.6+iz*.30)
			p += Vector3(rng.randf_range(-.035,.035),rng.randf_range(-.004,.003),rng.randf_range(-.035,.035))
			row.append(p)
		grid.append(row)
	for iz in grid.size()-1:
		for ix in grid[iz].size()-1:
			var shade := DIRT.lightened(rng.randf_range(.0,.072))
			_quad(grid[iz][ix],grid[iz][ix+1],grid[iz+1][ix+1],grid[iz+1][ix],shade)
	for i in 105:
		var p := Vector3(rng.randf_range(-2.5,2.5),-.006,rng.randf_range(-2.2,1.8))
		var size := rng.randf_range(.006,.032)
		var rock := Color("#a29278").darkened(rng.randf_range(.0,.20))
		var center := p+Vector3.UP*size*.31
		for j in 7:
			var a := TAU*j/7.
			var b := TAU*(j+1)/7.
			_tri(p+Vector3(cos(a)*size,0,sin(a)*size*.71),center,p+Vector3(cos(b)*size,0,sin(b)*size*.71),rock)

func _wall() -> void:
	_box(Vector3(0,1.51,-1.86),Vector3(7,3.02,.20),MORTAR)
	for x in [-2.82,-1.77,-.71,.83,2.27]:
		_timber(Vector3(x,1.34,-1.716),Vector3(.12,2.7,.14),0.0,OAK.darkened(.19))
	_timber(Vector3(0,.62,-1.71),Vector3(6.36,.109,.15),0.,OAK.darkened(.20))
	_timber(Vector3(0,2.26,-1.71),Vector3(6.36,.140,.16),0.,OAK.darkened(.17))
	for i in 29:
		var x := -3.24+i*.226
		var h := rng.randf_range(.61,.65)
		_timber(Vector3(x,h*.5,-1.67),Vector3(.22,h,.065),rng.randf_range(-.008,.008),OAK.darkened(rng.randf_range(.13,.30)))
	# The open shutter's interior is a matte recess off to one side.
	_box(Vector3(-1.55,1.66,-1.74),Vector3(.78,.78,.070),Color("#514838"))
	for x in [-1.97,-1.13]:
		_timber(Vector3(x,1.66,-1.655),Vector3(.074,.91,.14),0.,OAK.darkened(.09))
	_timber(Vector3(-1.55,1.222,-1.62),Vector3(.96,.075,.22),0.,PINE.darkened(.11))
	_timber(Vector3(-1.55,2.08,-1.65),Vector3(.91,.07,.13),0.,OAK)
	for i in 3:
		_timber(Vector3(-2.09-i*.12,1.65,-1.69),Vector3(.116,.78,.10),0.,OAK.lightened(.07*i))
	for j in 145:
		var y := rng.randf_range(.67,2.25)
		var x := rng.randf_range(-3.1,3.1)
		var w := rng.randf_range(.018,.12)
		var p := Vector3(x,y,-1.755)
		_tri(p,p+Vector3(w,rng.randf_range(.003,.009),0),p+Vector3(w*.36,rng.randf_range(.009,.025),0),MORTAR.darkened(rng.randf_range(.012,.095)))

func _barrel(base: Vector3, radius: float, height: float, rotation: float) -> void:
	var ring_sizes := [Vector2(0,.81),Vector2(.07,.87),Vector2(.30,.98),Vector2(.51,1.),Vector2(.76,.964),Vector2(.95,.84),Vector2(1.,.82)]
	var staves := 20
	for i in staves:
		var a := rotation+TAU*i/staves
		var b := rotation+TAU*(i+1)/staves-.005
		var hue := OAK.lightened(rng.randf_range(.0,.12)).darkened(rng.randf_range(.0,.16))
		for j in ring_sizes.size()-1:
			var l: Vector2 = ring_sizes[j]
			var u: Vector2 = ring_sizes[j+1]
			_quad(_stave(base,radius,height,l,a),_stave(base,radius,height,l,b),_stave(base,radius,height,u,b),_stave(base,radius,height,u,a),hue)
		_tri(base+Vector3.UP*height*.991,_stave(base,radius,height,Vector2(.991,.808),b),_stave(base,radius,height,Vector2(.991,.808),a),PINE.darkened(.14))
		for band: Vector2 in [Vector2(.16,.916),Vector2(.41,1.),Vector2(.84,.926)]:
			var lo := Vector2(band.x-.018,band.y+.019)
			var hi := Vector2(band.x+.018,band.y+.019)
			_quad(_stave(base,radius,height,lo,a),_stave(base,radius,height,lo,b),_stave(base,radius,height,hi,b),_stave(base,radius,height,hi,a),Color("#584e40").lightened(.028*(i%3)))

func _stave(base: Vector3, radius: float, height: float, size: Vector2, angle: float) -> Vector3:
	return base+Vector3(radius*size.y*cos(angle),height*size.x,radius*size.y*sin(angle))

func _crate(base: Vector3, width: float, height: float, depth: float) -> void:
	_box(base+Vector3.UP*height*.49,Vector3(width-.04,height*.96,depth-.04),OAK.darkened(.23))
	for i in 4:
		var h := height*.25
		_timber(base+Vector3(0,h*(.5+i),depth*.51),Vector3(width,h-.006,.032),0,PINE.darkened(.10+.039*(i%3)))
	for sign_side: float in [-1.,1.]:
		_timber(base+Vector3(width*.44*sign_side,height*.5,depth*.54),Vector3(.077,height+.04,.036),0,OAK.lightened(.10))

func _timber(center: Vector3, size: Vector3, tilt: float, color: Color) -> void:
	_box(center,size,color)
	var along_x := size.x>size.y
	var length := size.x if along_x else size.y
	var width := size.y if along_x else size.x
	for _i in 6:
		var a := rng.randf_range(-.47,.25)*length
		var b := minf(.48*length,a+rng.randf_range(.12,.47)*length)
		var side := rng.randf_range(-.46,.46)*width
		var trace := Vector3(side,a,.001+size.z*.5)
		var end := Vector3(side+tilt,b,.001+size.z*.5)
		if along_x:
			trace = Vector3(a,side,trace.z)
			end = Vector3(b,side+tilt,end.z)
		_tri(center+trace,center+end,center+trace.lerp(end,.56)+(Vector3.UP if along_x else Vector3.RIGHT)*.0024,color.darkened(.19))

func _box(p: Vector3, size: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size=size
	var faces := box.get_faces()
	for i in range(0,faces.size(),3):
		_tri(p+faces[i],p+faces[i+1],p+faces[i+2],color)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	_tri(a,b,c,col)
	_tri(a,c,d,col)

func _tri(a: Vector3,b: Vector3,c: Vector3,col: Color) -> void:
	for point: Vector3 in [a,b,c]:
		surface.set_color(col)
		surface.add_vertex(point)
