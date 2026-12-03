extends SceneTree

## Kael's two crossed, local -Y housings. The shoulder, width across the
## flats, and closed toe follow the original KaelBackScabbards mount.
const OUTPUT := "res://assets/characters/kael_road_scabbards.res"
const SECTION := [
	Vector2(0,-1), Vector2(.64,-.97), Vector2(.87,-.81), Vector2(.98,-.48),
	Vector2(1,0), Vector2(.98,.48), Vector2(.87,.81), Vector2(.64,.97),
	Vector2(0,1), Vector2(-.64,.97), Vector2(-.87,.81), Vector2(-.98,.48),
	Vector2(-1,0), Vector2(-.98,-.48), Vector2(-.87,-.81), Vector2(-.64,-.97),
]
const SIZES := [
	Vector3(.058,-.046,.024), Vector3(.057,-.125,.024),
	Vector3(.054,-.35,.0225), Vector3(.048,-.68,.021),
	Vector3(.037,-.758,.0185), Vector3(.020,-.833,.013),
	Vector3(.008,-.856,.006),
]
var leather: StandardMaterial3D
var iron: StandardMaterial3D


func _initialize() -> void:
	leather = _material("Road-worn hide", .83, 0.)
	leather.albedo_texture = _grain()
	iron = _material("Burnished fittings", .55, .68)
	var library := MeshLibrary.new()
	for slot in 2:
		var oath := slot == 1
		library.create_item(slot)
		library.set_item_name(slot, "oathblade" if oath else "steel")
		library.set_item_mesh(slot, _sheath(oath))
	var error := ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error == OK:
		var file := FileAccess.open(OUTPUT, FileAccess.READ)
		print("Baked Kael's road scabbards: ", file.get_length(), " bytes")
	quit(error)


func _material(label: String, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = label
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = roughness
	mat.metallic = metallic
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat


func _grain() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_L8)
	var grains := RandomNumberGenerator.new()
	grains.seed = 710351
	for y in 64:
		for x in 64:
			var grain := .925 + grains.randf_range(-.044,.044)
			grain += .023*sin(TAU*(3.*x+sin(TAU*y/64.))/64.)
			image.set_pixel(x,y,Color(grain,grain,grain))
	# A few pores, stretched with the grain of the hide. Seamless in both axes.
	for i in 110:
		var x := grains.randi_range(0,63)
		var y := grains.randi_range(0,63)
		for j in grains.randi_range(1,4):
			var shade := grains.randf_range(.77,.885)
			image.set_pixel((x + int(j/3.))%64,(y+j)%64,Color(shade,shade,shade))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture


func _surface(mat: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(mat)
	return surface


func _sizes(y: float) -> Vector2:
	for i in range(1,SIZES.size()):
		var upper: Vector3 = SIZES[i-1]
		var lower: Vector3 = SIZES[i]
		if y >= lower.y:
			var t := clampf(inverse_lerp(upper.y,lower.y,y),0.,1.)
			return Vector2(upper.x,upper.z).lerp(Vector2(lower.x,lower.z),t)
	return Vector2(SIZES[-1].x,SIZES[-1].z)


func _loop(y: float, offset := Vector2.ZERO, skew := 0., scallop := 0.) -> PackedVector3Array:
	var points := PackedVector3Array()
	for section: Vector2 in SECTION:
		var height := y + skew * section.x + scallop * absf(section.y)
		var radius := _sizes(height) + offset
		points.append(Vector3(section.x * radius.x,height,section.y * radius.y))
	return points


func _triangle(surface: SurfaceTool, vertices: Array[Vector3], normal: Vector3, colors: Array[Color]) -> void:
	normal = normal.normalized()
	var geometric := (vertices[1]-vertices[0]).cross(vertices[2]-vertices[0])
	var order := [0,2,1] if geometric.dot(normal)>0. else [0,1,2]
	for i: int in order:
		var p := vertices[i]
		surface.set_normal(normal)
		surface.set_color(colors[i])
		# Wrap across the corners without stretching the texture over the edge.
		surface.set_uv(Vector2((p.x + .63*p.z)*12.,p.y*12.))
		surface.add_vertex(p)


func _strip(surface: SurfaceTool, first: PackedVector3Array, second: PackedVector3Array,
		tint: Color, inward := false, axial := 0.) -> void:
	for i in first.size():
		var j := (i+1)%first.size()
		var a := first[i]
		var b := first[j]
		var c := second[j]
		var d := second[i]
		var normal := Vector3.UP*axial
		if is_zero_approx(axial):
			normal = Vector3(-(b.z-a.z),0.,b.x-a.x)
			if normal.dot(Vector3(a.x,0.,a.z)) < 0.: normal = -normal
			if inward: normal = -normal
		var colors: Array[Color] = []
		for p: Vector3 in [a,b,c,d]:
			var wear := .98 + .06*absf(p.x)/.06 + .027*sin(4.1+p.y*22.+p.x*33.)
			colors.append(Color(tint.r*wear,tint.g*wear,tint.b*wear))
		_triangle(surface,[a,b,c],normal,[colors[0],colors[1],colors[2]])
		_triangle(surface,[a,c,d],normal,[colors[0],colors[2],colors[3]])


func _cord(surface: SurfaceTool, points: PackedVector3Array, width: float, color: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var direction := (points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var across := direction.cross(Vector3.BACK).normalized()
		var up := direction.cross(across).normalized()
		var ring := PackedVector3Array()
		for k in 5:
			var angle := TAU*k/5.
			ring.append(points[i]+width*(across*cos(angle)+up*sin(angle)))
		rings.append(ring)
	for i in range(rings.size()-1):
		for k in 5:
			var next := (k+1)%5
			var a := rings[i][k]
			var b := rings[i][next]
			var c := rings[i+1][next]
			var d := rings[i+1][k]
			var normal := (a+b+c+d)*.25-(points[i]+points[i+1])*.5
			_triangle(surface,[a,b,c],normal,[color,color,color])
			_triangle(surface,[a,c,d],normal,[color,color,color])


func _sew(surface: SurfaceTool, oath: bool) -> void:
	var edge := -.68 if oath else .68
	var welt := Color("#494b44") if oath else Color("#84553a")
	var thread := Color("#888676") if oath else Color("#ac855d")
	var ridge := PackedVector3Array()
	for profile: Vector3 in SIZES:
		if profile.y < -.76: break
		ridge.append(Vector3(profile.x*edge,profile.y,-profile.z*.965))
	_cord(surface,ridge,.0019,welt)
	for i in 28:
		var y := -.118-.022*i
		var r := _sizes(y)
		var x := edge*r.x*.84
		var start := Vector3(x,y,-r.y*.978)
		var end := Vector3(x+.002,y-.009,-_sizes(y-.009).y*.978)
		_cord(surface,PackedVector3Array([start,(start+end)*.5+Vector3(0,0,-.0009),end]),.00105,thread)


func _sheath(oath: bool) -> ArrayMesh:
	var hide := _surface(leather)
	var metal := _surface(iron)
	var body := Color("#424e4c") if oath else Color("#784c36")
	var binding := Color("#343c3c") if oath else Color("#543825")
	var fitting := Color("#848e8d") if oath else Color("#9d8260")
	var rim := Color("#a2aba6") if oath else Color("#b19a73")
	for i in range(1,SIZES.size()):
		_strip(hide,_loop(SIZES[i-1].y),_loop(SIZES[i].y),body)
	_sew(hide,oath)
	# Two close crossed turns distinguish the darker blade. The steel sheath
	# carries two broad, rubbed leather bands with bevelled edges.
	for turn in 2:
		var y := -.164-turn*(.026 if oath else .116)
		var tilt := (.010 if turn == 0 else -.010) if oath else -.003
		var width := .012 if oath else .022
		var swell := Vector2(.0023,.0023)
		var upper := _loop(y,swell,tilt)
		var lower := _loop(y-width,swell,tilt)
		_strip(hide,_loop(y+.0017,Vector2(.0007,.0007),tilt),upper,binding,false,1.)
		_strip(hide,upper,lower,binding)
		_strip(hide,lower,_loop(y-width-.0017,Vector2(.0007,.0007),tilt),binding,false,-1.)
	# A hollow, rolled lip. Recessed dark lining remains in view when the
	# original sword moves to Kael's hand. Nothing spans the opening here.
	var outside := Vector2(.002,.002)
	var inside := Vector2(-.005,-.0045)
	var top := _loop(-.045,outside)
	var mouth := _loop(-.045,inside)
	_strip(metal,_loop(-.047,outside*1.3),top,rim)
	_strip(metal,top,mouth,rim,false,1.)
	_strip(metal,mouth,_loop(-.052,inside),fitting,true)
	_strip(hide,_loop(-.052,inside),_loop(-.255,inside),Color("#262420"),true)
	_strip(hide,_loop(-.255,inside),_loop(-.255,Vector2(-.046,-.0194)),Color("#211d1a"),false,1.)
	var mouth_bottom := _loop(-.088,outside,.001,-.007)
	_strip(metal,_loop(-.047,outside*1.3),mouth_bottom,fitting)
	_strip(metal,mouth_bottom,_loop(-.090,Vector2.ZERO,.001,-.007),fitting,false,-1.)
	var toe_top := _loop(-.788,outside,.002,-.011)
	var toe := _loop(-.838,Vector2(.002,.002))
	var sole := _loop(-.858,Vector2.ZERO)
	_strip(metal,toe_top,toe,fitting)
	_strip(metal,toe,sole,rim)
	for i in sole.size():
		var next := (i+1)%sole.size()
		_triangle(metal,[sole[i],sole[next],Vector3(0,-.858,0)],Vector3.DOWN,[fitting,fitting,fitting])
	hide.index()
	metal.index()
	var mesh := hide.commit()
	metal.commit(mesh)
	mesh.resource_name = "OathbladeRoadSheath" if oath else "SteelRoadSheath"
	mesh.surface_set_name(0,"Grained hide, binding and welt")
	mesh.surface_set_name(1,"Rolled mouth and worn toe")
	return mesh
