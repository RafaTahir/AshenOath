extends SceneTree
## Chapter 1. A portion stuck to Nessa's tray and the roll she adds to Bera's
## parcel. Metres; the palm bears on the underside at zero, torn face to +Z.
const OUTPUT := "res://assets/narrative_props/greyfen/bera_bread_bundle.res"
const EXTRA := "res://assets/narrative_props/greyfen/nessas_little_roll.res"
const FLAX := Color("#93907b")
const WARP := Color("#c1b8a0")
const EDGE := Color("#646c61")
const CRUMB := Color("#d0aa76")
const RAW := Color("#ead3a5")
const CRUST := Color("#99623b")
const HONEY := Color("#c1894f")
const STUCK := Color("#4b3325")

var noise := FastNoiseLite.new()
var pockets: Array[Vector4] = []
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	rng.seed = 327344
	noise.seed = 1697
	noise.frequency = 1.
	# Irregular, mostly small fermentation pockets. A few merge at one edge.
	for i in 41:
		var radius := rng.randf_range(.023,.067)
		pockets.append(Vector4(rng.randf_range(.035,.968),rng.randf_range(.19,.947),
			radius*.58,radius*rng.randf_range(.95,1.63)))
	var parcel := ArrayMesh.new()
	parcel.resource_name = "Bera's wrapped tray bread and extra roll"
	var linen := _tool()
	_grid(linen,_linen,64,13)
	_grid(linen,_lining,64,12)
	_grid(linen,_lap.bind(-1),22,11)
	_grid(linen,_lap.bind(1),22,11)
	_grid(linen,_bottom,64,4,-1)
	_grid(linen,_selvedge,64,3)
	_commit(parcel,linen,"Rumpled flax wrapper",_material(.96,true))
	var baking := _tool()
	_grid(baking,_crust_top,43,18)
	_grid(baking,_crust_back,43,8,-1)
	_grid(baking,_tray_bottom,43,8)
	_grid(baking,_heel.bind(-1),16,9,-1)
	_grid(baking,_heel.bind(1),16,9)
	_commit(parcel,baking,"Tray crust",_material(.88,false))
	var extra := ArrayMesh.new()
	var crust := _tool()
	_grid(crust,_roll,66,35)
	_commit(extra,crust,"Nessa's little roll",_material(.88,false))
	extra.resource_name = "The extra roll for Bera"
	extra.set_meta("center",Vector3(.048,.080,-.003))
	var baked := ResourceSaver.save(extra,EXTRA,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if baked != OK:
		quit(baked)
		return
	var crumb := _tool()
	_grid(crumb,_tear,64,26)
	_commit(parcel,crumb,"Torn crumb and stuck tray edge",_material(.98,false))
	var thumb: Vector3 = _linen(.242,.43)[0]
	var fingers: Vector3 = _linen(.755,.41)[0]
	parcel.set_meta("palm_contact",Vector3.ZERO)
	parcel.set_meta("right_side_contact",thumb)
	parcel.set_meta("left_side_contact",fingers)
	var error := ResourceSaver.save(parcel,OUTPUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK: print("Built ",OUTPUT," bounds=",parcel.get_aabb()," palm=",Vector3.ZERO," +X=",thumb," -X=",fingers)
	else: push_error(error_string(error))
	quit(error)

func _tool() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool

func _material(roughness: float, cloth: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = roughness
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.metallic_specular = .22
	m.albedo_texture = _grain(cloth)
	return m

func _grain(cloth: bool) -> Texture2D:
	var img := Image.create_empty(128,128,false,Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var a := TAU*x/128.
			var b := TAU*y/128.
			var change := .018*cos(23*a+.37*sin(3*b))+.019*cos(31*b+.33*sin(2*a))
			if cloth:
				change += .025*cos(a*16.)*cos(b*8.)+.010*sin(53*a+43*b)
			else:
				change += .019*sin(17*a+19*b)*sin(9*a-15*b)+.010*cos(39*a-47*b)
			var value := .945+change
			img.set_pixel(x,y,Color(value,value*.996,value*.986))
	img.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	tex.resource_name = "Kitchen linen warp and weft" if cloth else "Baked grain"
	return tex

func _commit(mesh: ArrayMesh, tool: SurfaceTool, title: String, material: Material) -> void:
	tool.index()
	tool.commit(mesh)
	var last := mesh.get_surface_count()-1
	mesh.surface_set_name(last,title)
	mesh.surface_set_material(last,material)

func _grid(tool: SurfaceTool, sample: Callable, across: int, down: int, facing := 1) -> void:
	var p := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var normals := PackedVector3Array()
	for j in down+1:
		for i in across+1:
			var value: Array = sample.call(float(i)/across,float(j)/down)
			p.append(value[0])
			c.append(value[1])
			uv.append(value[2])
	for j in down+1:
		for i in across+1:
			var a := p[j*(across+1)+maxi(0,i-1)]
			var b := p[j*(across+1)+mini(across,i+1)]
			var d := p[maxi(0,j-1)*(across+1)+i]
			var e := p[mini(down,j+1)*(across+1)+i]
			var n := (b-a).cross(e-d).normalized()*facing
			normals.append(n if not n.is_zero_approx() else Vector3.UP)
	for j in down:
		for i in across:
			var k := j*(across+1)+i
			var far := k+across+1
			var faces := [k,far+1,k+1,k,far,far+1] if facing==1 else [k,k+1,far+1,k,far+1,far]
			for idx: int in faces:
				tool.set_normal(normals[idx])
				tool.set_color(c[idx])
				tool.set_uv(uv[idx])
				tool.add_vertex(p[idx])

func _rim(a: float) -> float:
	# Folded down where the tray stuck, drawn up round the other three sides.
	return .066-.022*maxf(0.,cos(a+.34))+.013*maxf(0.,-cos(a))+.0043*sin(3.*a+.5)+.0023*sin(6.*a)

func _linen(u: float, t: float) -> Array:
	var a := TAU*u
	var sx := signf(sin(a))*pow(absf(sin(a)),.78)
	var sz := signf(cos(a))*pow(absf(cos(a)),.77)
	var belly := sin(PI*.5*minf(1.,t/.70))
	var take := smoothstep(.57,1.,t)
	var pleat := .0023*sin(8.*a+3.7*t)+.0017*sin(12.*a-3.*t)+.0011*sin(17.*a+1.5*t)
	var rx := .043+.045*belly-.0067*take+pleat*t
	var rz := .032+.0315*belly-.0050*take+pleat*t*.68
	var point := Vector3(sx*rx,t*_rim(a)+.0008*sin(5.*a+1.1)*t*(1.-t),sz*rz)
	var tint := FLAX.lerp(WARP,.19+.13*cos(8.*a+3.7*t)+.09*sin(12.*a-3.*t))
	return [point,tint,Vector2(4.0*u,.80*t)]

func _bottom(u: float, t: float) -> Array:
	var row := _linen(u,0.)
	var p: Vector3 = row[0]
	p.x *= lerpf(1.,.0004,t)
	p.z *= lerpf(1.,.0004,t)
	return [p,(row[1] as Color).darkened(.12),Vector2(p.x,p.z)*10.]

func _lining(u: float, t: float) -> Array:
	var row := _linen(u,1.)
	var edge: Vector3 = row[0]
	var p := Vector3(edge.x*(1.-.9996*t),0,edge.z*(1.-.9996*t))
	var bottom := .0465+.012*smoothstep(.0,.060,p.x)
	p.y = lerpf(edge.y,bottom,smoothstep(.0,.53,t))
	p.y += .0018*sin(9.*TAU*u+3.2*t)*sin(PI*t)*(1.-t)
	return [p,FLAX.lerp(WARP,.26+.13*cos(9.*TAU*u+3.2*t)),Vector2(p.x,p.z)*11.]

func _selvedge(u: float, t: float) -> Array:
	var row := _linen(u,lerpf(.89,.98,t))
	var p: Vector3 = row[0]
	var out := Vector3(p.x,0,p.z).normalized()
	p += out*(.00032+.00041*sin(PI*t))
	var tint := EDGE.lerp(FLAX,.11 if t < .52 else .76)
	return [p,tint,Vector2(u*4.,t*.055)]

func _lap(u: float, t: float, side: int) -> Array:
	# One long corner turns inward behind the bread. The shorter front-right
	# flap folds below the little roll. Both remain joined to the same wrapper.
	var a := lerpf(-2.90,-1.01,u) if side<0 else lerpf(.38,1.78,u)
	var row := _linen(a/TAU,1.)
	var edge: Vector3 = row[0]
	var taper := pow(sin(PI*u),.81)
	var reach := (.039 if side<0 else .032)*taper
	var across := Vector3(-sin(a),0,-cos(a))
	var pleat := sin(4.*PI*u-3.*t+.32)*sin(PI*t)*taper
	var point := edge + across*(reach*t)+Vector3(.005*side*t*t*taper,
		taper*(.010*sin(PI*t)+.007*t-.009*t*t)+.0026*pleat, .005*t*taper)
	point.y += .00055*pow(t,4.)+(.007 if side>0 else .001)*t*taper
	var tint := FLAX.lerp(WARP,.20+.13*cos(4.*PI*u-3.*t+.32)+.12*t)
	if t>.88: tint=tint.lerp(EDGE,.36 if t<.96 else .13)
	return [point,tint,Vector2(u*1.8,t*.70)]

func _section(u: float) -> Vector4:
	var k := 2.*u-1.
	var end := pow(absf(k),3.8)
	var base := .046+.004*u+.0017*sin(7.3*u)
	var top := .0825-.009*end+.0033*sin(6.*u+.32)+.0016*cos(17.*u)
	var front := .046-.007*end+.0034*sin(9.*u+.5)+.0015*cos(16.*u)
	var back := -.035+.007*end+.0019*sin(7.*u)
	return Vector4(base,top,front,back)

func _x(u: float) -> float:
	return lerpf(-.079,.030,u)+.0009*sin(3.*PI*u)

func _crumb_pits(u: float, v: float) -> Vector2:
	var hole := 0.
	var lip := 0.
	for pore in pockets:
		var d := Vector2((u-pore.x)/pore.z,(v-pore.y)/pore.w)
		var ds := d.length_squared()
		if ds>2.2: continue
		hole = maxf(hole,pow(maxf(0.,1.-ds),1.55))
		lip = maxf(lip,maxf(0.,1.-absf(ds-.94)*2.7))
	return Vector2(hole,lip)

func _tear(u: float, v: float) -> Array:
	var b := _section(u)
	var pits := _crumb_pits(u,v)
	var grain := noise.get_noise_2d(u*29.,v*11.)
	var inner := sin(PI*u)*sin(PI*v)
	var broken := .0018*sin(15.*u+2.1*v)+.0014*grain+.0007*pits.y-.0039*pits.x
	var p := Vector3(_x(u),lerpf(b.x,b.y,v),b.z+broken*inner)
	var chip := .145+.044*sin(19.*u)+.033*sin(37.*u+.35)
	var dry := smoothstep(chip-.043,chip+.041,v)
	var edge := STUCK.lerp(CRUST,.18+.25*sin(8.*u+.3)*sin(8.*u+.3))
	var crumb := CRUMB.lerp(RAW,.40+.23*grain+.16*pits.y).darkened(.40*pits.x)
	return [p,edge.lerp(crumb,dry),Vector2(u*1.9,v*.64)]

func _crust_top(u: float, v: float) -> Array:
	var b := _section(u)
	var grain := noise.get_noise_2d(u*16.,v*9.)
	var arch := (.0115-.004*pow(absf(u*2.-1.),2.))*sin(PI*v)
	var rise := arch+.0014*grain*sin(PI*u)*sin(PI*v)
	var p := Vector3(_x(u),lerpf(b.y,b.y-.006,v)+rise,lerpf(b.z,b.w,v))
	var toast := .35+.20*grain+.22*pow(sin(PI*v),2.)
	var color := HONEY.lerp(CRUST,clampf(toast,.10,.86))
	color=color.lerp(RAW,.23*pow(absf(sin(10.*u+4.*v)),6.))
	return [p,color,Vector2(u*1.9,v*1.12)]

func _crust_back(u: float, v: float) -> Array:
	var b := _section(u)
	var p := Vector3(_x(u),lerpf(b.x,b.y-.006,v),b.w-.0021*sin(PI*v)*sin(u*PI))
	return [p,STUCK.lerp(CRUST,.17+.69*v),Vector2(u*1.9,v*.7)]

func _tray_bottom(u: float, v: float) -> Array:
	var b := _section(u)
	var p := Vector3(_x(u),b.x,lerpf(b.w,b.z,v))
	return [p,STUCK.lerp(CRUST,.11+.17*absf(noise.get_noise_2d(18.*u,11.*v))),Vector2(u*1.9,v)]

func _heel(u: float, v: float, side: int) -> Array:
	var end := 0. if side<0 else 1.
	var b := _section(end)
	var top: Vector3 = _crust_top(end,u)[0]
	var p := Vector3(top.x,lerpf(b.x,top.y,v),top.z)
	var tint := CRUST.lerp(HONEY,.43*v).lerp(STUCK,.68*(1.-v)*(1.-v))
	return [p,tint,Vector2(u,v*.55)]

func _roll(u: float, v: float) -> Array:
	var a := TAU*u
	var phi := lerpf(-PI*.499,PI*.499,v)
	var r := pow(cos(phi),.83)
	var sy := sin(phi)
	var h := signf(sy)*pow(absf(sy),.92)
	var x := r*sin(a)
	var z := r*cos(a)
	var split := x+.21*z-.12+.13*z*z
	var slash := exp(-pow(split/.105,2.)-pow((z-.03)/.68,6.))*smoothstep(.15,.76,h)
	var lip := exp(-pow((absf(split)-.17)/.095,2.)-pow(z/.70,6.))*smoothstep(.26,.83,h)
	var grain := noise.get_noise_3d(7.*x,7.*h,7.*z)
	var wobble := 1.+.018*cos(3.*a+.4)*r+.010*sin(5.*a-2.*phi)*r
	var p := Vector3(.048+x*.036*wobble,.080+h*.027-.0029*slash+.0016*lip+.00050*grain*r,
		-.003+z*.032*wobble+.002*x)
	var tone := .34+.24*grain+.28*smoothstep(-.04,.88,h)
	var tint := HONEY.lerp(CRUST,clampf(tone,.04,.84))
	tint=tint.lerp(STUCK,.38*(1.-smoothstep(-.96,-.30,h)))
	tint=tint.lerp(RAW,.62*slash+.16*lip)
	return [p,tint,Vector2(1.7*u,v)]
