extends SceneTree
## Offline native author for Bera's street broom. Work in metres, with the
## midpoint of the handle held in her hand at the origin and the shaft at +Y.

const OUT := "res://assets/narrative_props/greyfen/bera_street_broom.res"
const END := -0.552
const TOP := 0.552
const SHOOTS := 53
const WOOD := Color("#88694a")
const DARK := Color("#4c4032")
const RUSSET := Color("#795b40")
const BARK := Color("#8c7459")
const BREAK := Color("#b69c76")
const FLAX := Color("#80745a")
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()

func _initialize() -> void:
	rng.seed = 321339
	noise.seed = 44723
	noise.frequency = 1.0
	var brush := ArrayMesh.new()
	brush.resource_name = "Bera's street broom"
	_shaft(brush)
	_spray(brush)
	_bindings(brush)
	brush.set_meta("grip", Vector3.ZERO)
	brush.set_meta("shaft_up", Vector3.UP)
	var error := ResourceSaver.save(brush, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK:
		print("Baked ", OUT, " grip=", Vector3.ZERO, " bounds=", brush.get_aabb(),
				" triangles=", brush.get_faces().size() / 3)
	else:
		push_error(error_string(error))
	quit(error)

func _data(p: Vector3, n: Vector3, c: Color, uv := Vector2.ZERO) -> Dictionary:
	return {"p": p, "n": n.normalized(), "c": c, "uv": uv}

func _tri(tool: SurfaceTool, a: Dictionary, b: Dictionary, c: Dictionary) -> void:
	var normal: Vector3 = (b.p - a.p).cross(c.p - a.p)
	if normal.length_squared() < 1.e-23: return
	var order := [a,b,c] if normal.dot(a.n + b.n + c.n) < 0.0 else [a,c,b]
	for v in order:
		tool.set_normal(v.n)
		tool.set_color(v.c)
		tool.set_uv(v.uv)
		tool.add_vertex(v.p)

func _quad(tool: SurfaceTool, a: Dictionary, b: Dictionary, c: Dictionary, d: Dictionary) -> void:
	_tri(tool,a,b,c)
	_tri(tool,a,c,d)

func _commit(tool: SurfaceTool, mesh: ArrayMesh, title: String, material: StandardMaterial3D) -> void:
	tool.index()
	tool.commit(mesh)
	var slot := mesh.get_surface_count() - 1
	mesh.surface_set_name(slot, title)
	mesh.surface_set_material(slot, material)

func _pigment(title: String, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = title
	material.roughness = roughness
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	return material

func _shaft(mesh: ArrayMesh) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [
		Vector2(END,.0080),Vector2(-.547,.0105),Vector2(-.496,.0135),
		Vector2(-.428,.0151),Vector2(-.292,.0155),Vector2(-.219,.0159),
		Vector2(-.118,.0149),Vector2(-.070,.0146),Vector2(-.024,.0143),
		Vector2(.015,.01435),Vector2(.061,.0146),Vector2(.118,.0150),
		Vector2(.241,.0156),Vector2(.365,.0150),Vector2(.457,.01425),
		Vector2(.526,.0138),Vector2(.546,.0133),Vector2(.550,.0120),
		Vector2(TOP,.0098)]
	var prior: Array[Dictionary] = []
	for r in profile.size():
		var h: Vector2 = profile[r]
		var v := (h.x-END)/(TOP-END)
		# Keep the opposing sides of the polished grip centred on the origin.
		var bend := Vector3(0.0025*pow(h.x/TOP,2),0.0,0.0017*pow(h.x/TOP,3))
		var row: Array[Dictionary] = []
		var count := 26
		for j in count + 1:
			var u := float(j)/count
			var a := TAU*u
			var outward := Vector3(cos(a), 0.0, sin(a))
			var facet := .00044*cos(3.0*a + v*1.3) + .00023*sin(6.0*a-v*3.2)
			var radius := h.y + facet
			var point := bend + Vector3.UP*h.x + Vector3(outward.x*radius,0,outward.z*radius*.977)
			var normal := outward
			if r >= profile.size()-3:
				normal = (outward + Vector3.UP * (r - profile.size() + 4) * 0.39).normalized()
			row.append(_data(point,normal, Color.WHITE,Vector2(u,v)))
		if not prior.is_empty():
			for j in count: _quad(tool,prior[j],prior[j+1],row[j+1],row[j])
		if r == 0 or r == profile.size()-1:
			var n := Vector3.UP if r>0 else Vector3.DOWN
			var cap := _data(bend+Vector3.UP*h.x,n,Color("#cbbca6"),Vector2(.51,v))
			for j in count:
				var e := _data(row[j].p,n,Color("#d8c6aa"),Vector2(.50+.075*cos(TAU*j/count),v))
				var f := _data(row[j+1].p,n,Color("#d8c6aa"),Vector2(.50+.075*cos(TAU*(j+1)/count),v))
				_tri(tool,cap,e,f)
		prior=row
	var mat := _pigment("Seasoned wood, polished only at Bera's hand",1.0)
	const W := 160
	const H := 384
	var diffuse := Image.create_empty(W,H,false,Image.FORMAT_RGB8)
	var rough := Image.create_empty(W,H,false,Image.FORMAT_L8)
	for y in H:
		var v := float(y)/(H-1)
		var height := lerpf(END,TOP,v)
		for x in W:
			var a := TAU*x/W
			var wall := Vector2(cos(a),sin(a))
			var drift := noise.get_noise_3d(wall.x*4.7,wall.y*4.7,v*4.4)
			var stripe := .5+.5*cos(a*23.0+4.1*drift+v*1.6)
			var pores := noise.get_noise_3d(wall.x*49.0,wall.y*49.0,v*27.0)
			var wear := exp(-pow((height-.016)/.061,2.0))*(.25+.75*pow(.5+.5*cos(a-.64),.66))
			var fleck := smoothstep(.15,.54,pores)*pow(stripe,4.0)
			var colour := WOOD.lerp(DARK,clampf(.14+drift*.20+fleck*.30+stripe*.11,.04,.78))
			colour=colour.lerp(Color("#a3845f"),wear*.38)
			diffuse.set_pixel(x,y,colour)
			var r := clampf(.89-wear*.29 + .06*pores,.56,.96)
			rough.set_pixel(x,y,Color(r,r,r))
	mat.albedo_texture=_texture(diffuse)
	mat.roughness_texture=_texture(rough)
	_commit(tool,mesh,"Single wooden shaft and worn grip",mat)

func _texture(image: Image) -> PortableCompressedTexture2D:
	image.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return tex

func _bundle_center(y: float) -> Vector3:
	var free := clampf((-.516-y)/.316,0.,1.)
	return Vector3(.002 + .017*free*free,y,-.004 - .011*free*free)

func _envelope(y: float) -> Vector2:
	if y > -.458:
		return Vector2(.0255,.0208) + Vector2(.0006,.0004)*(y+.458)/.065
	if y > -.533:
		var t := (-y-.458)/.075
		return Vector2(.0255,.0208).lerp(Vector2(.035,.0257),t)
	var open := clampf((-.533-y)/.306,0.,1.)
	return Vector2(.035 + .092*pow(open,1.19),.0257 + .026*pow(open,1.08))

func _tube(tool: SurfaceTool, path: PackedVector3Array, sizes: PackedFloat32Array, tint: Color, sides: int, pale_tip: bool) -> void:
	var prior: Array[Dictionary] = []
	var along := path[0].direction_to(path[-1])
	var a := along.cross(Vector3.FORWARD if absf(along.z) < .86 else Vector3.RIGHT).normalized()
	for i in path.size():
		var direction := path[maxi(0,i-1)].direction_to(path[mini(path.size()-1,i+1)])
		a=a.slide(direction).normalized()
		var b := direction.cross(a).normalized()
		var row: Array[Dictionary] = []
		var fraction := float(i)/(path.size()-1)
		for j in sides:
			var angle := TAU*j/sides+.12*sin(float(i)*.58)
			var normal := a*cos(angle) + b*sin(angle)
			var bark_colour := tint.lerp(BARK,.06+.13*pow(.5+.5*cos(3.0*angle+fraction*.9),2))
			if pale_tip: bark_colour=bark_colour.lerp(BREAK,.17*smoothstep(.78,1.,fraction))
			var radius := sizes[i]*(1.0+.06*cos(3.0*angle+.5))
			row.append(_data(path[i]+normal*radius,normal,bark_colour))
		if not prior.is_empty():
			for j in sides:
				var k := (j+1)%sides
				_quad(tool,prior[j],prior[k],row[k],row[j])
		if i == path.size()-1 or i==0:
			var cap_n := direction if i>0 else -direction
			var c := BREAK if pale_tip and i>0 else tint
			var mid := _data(path[i],cap_n,c)
			for j in sides:
				_tri(tool,mid,_data(row[j].p,cap_n,c),_data(row[(j+1)%sides].p,cap_n,c.darkened(.055)))
		prior=row

func _spray(mesh: ArrayMesh) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SHOOTS:
		var theta := i*2.3999632297 + rng.randf_range(-.061,.061)
		var radial := sqrt((i+.6)/SHOOTS)
		var polar := radial * Vector2(cos(theta),sin(theta))
		var spread := rng.randf_range(.94,1.06)
		var y0 := -.418+rng.randf_range(-.016,.016)
		# Road grit has worn one toe more heavily. A few inner shoots have
		# snapped shorter; the remaining tips share a recognisable sweep face.
		var y1 := -.825-.011*polar.x+.006*polar.y+rng.randf_range(-.005,.005)
		if i%11==0: y1+=rng.randf_range(.026,.062)
		var sway := rng.randf_range(-.011,.011)
		var warp := rng.randf_range(-.015,.015)
		var radius := rng.randf_range(.00205,.00315)
		var tip := rng.randf_range(.0010,.00160)
		var bark := RUSSET.lerp(DARK,rng.randf_range(.08,.83)).lerp(BARK,rng.randf_range(.0,.27))
		var path := PackedVector3Array()
		var widths := PackedFloat32Array()
		for y: float in [y0,-.448,-.472,-.507,-.535,-.594,-.667,-.737,y1]:
			var opening := clampf((-.533-y)/.303,0.,1.)
			var size := _envelope(y)
			var xz := polar * size * lerpf(1.,spread,opening)
			var wave := sin(opening*PI)
			var p := _bundle_center(y)+Vector3(xz.x+sway*wave,0.,xz.y+warp*wave)
			path.append(p)
			widths.append(lerpf(radius,tip,pow(clampf((y0-y)/(y0-y1),0.,1.),.87)))
		_tube(tool,path,widths,bark,5 if radial > .72 else 4,true)
		# A brush is a tied bundle of branch tips. Keep real forks below
		# the last binding, including a few broken, pale short side shoots.
		if i%3 != 1:
			var j := 5+i%3
			var sign_x := -1. if i%2==0 else 1.
			var fork := PackedVector3Array([path[j]])
			var reach := minf(rng.randf_range(.045,.096),path[j].y-y1-.004)
			if i%7==0: reach*=.42
			fork.append(path[j]+Vector3(sign_x*.011,-reach*.48,.004*cos(theta)))
			fork.append(path[j]+Vector3(sign_x*rng.randf_range(.012,.027),-reach,.010*sin(theta+.65)))
			_tube(tool,fork,PackedFloat32Array([widths[j]*.73,.00135,.0009]),bark.lightened(.035),4,true)
	_commit(tool,mesh,"Branched sweep with worn, pale twig tips",_pigment("Weathered twig bark",.97))

func _bindings(mesh: ArrayMesh) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier in 2:
		var ymid := -.456 if tier==0 else -.520
		var turns := 3 if tier==0 else 4
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		var n := turns*17+1
		var phase := .77 if tier==0 else 1.89
		for i in n:
			var t := float(i)/(n-1)
			var angle := phase+t*TAU*turns
			var y := ymid + (t-.5)*(turns-.45)*.0043
			var rim := _envelope(y)
			var point := _bundle_center(y)+Vector3(cos(angle)*(rim.x+.0031),.00028*sin(angle),sin(angle)*(rim.y+.0031))
			path.append(point)
			radii.append(.00225+.00017*sin(i*.82))
		_tube(tool,path,radii,FLAX.darkened(tier*.09),5,false)
		# End passes diagonally across the turns and tucks under the last one.
		var end := path[-1]
		var tangent := Vector3(-sin(phase),0.,cos(phase))
		var radial := Vector3(cos(phase),0.,sin(phase))
		var knot := PackedVector3Array([end,end+tangent*.006+radial*.002+Vector3.DOWN*.004,
			end+tangent*.010+radial*.0026+Vector3.DOWN*.009,end+tangent*.0105+Vector3.DOWN*.014,
			end+tangent*.017-radial*.002+Vector3.DOWN*.018])
		_tube(tool,knot,PackedFloat32Array([.0020,.0023,.0025,.0021,.0012]),FLAX.lightened(.052),5,false)
	_commit(tool,mesh,"Two separate hemp lashings with tucked ends",_pigment("Dirt-darkened hemp",.95))
