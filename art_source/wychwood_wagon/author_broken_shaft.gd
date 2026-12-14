extends SceneTree
## Original offline mesh author for the broken wagon shaft, in metres.
## Material samples the retained village Prop_Wagon’s long shaft trim (UV v .25–.30).
const OUT := "res://assets/characters/wychwood_broken_shaft.res"
const TRIM := "res://assets_external/environment/village/T_WoodTrim_"
const REAR := -.332
const N := 26
const NAILS := [Vector2(.010,-.2145),Vector2(-.0085,-.182)]
var tool := SurfaceTool.new()
var shaft := ArrayMesh.new()
var min_y := 10.
var longest := Vector3.ZERO
var face_path: Array[Vector2] = []

func _initialize() -> void:
	shaft.resource_name = "Wychwood • the wagon’s broken shaft"
	for side in 4:
		for i in N:
			var t := 2.*i/N
			match side:
				0: face_path.append(Vector2(-1.+t,-1.))
				1: face_path.append(Vector2(1.,-1.+t))
				2: face_path.append(Vector2(1.-t,1.))
				3: face_path.append(Vector2(-1.,1.-t))
	var stock := _wood()
	if stock == null: quit(1); return
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_skin()
	_save_surface("Wagon timber • old iron seat",stock)
	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_break_face()
	_old_end()
	_save_surface("Split heart and rubbed end grain",_heartwood())
	shaft.set_meta("grip_center",Vector3.ZERO)
	shaft.set_meta("grip_radius",.0325)
	shaft.set_meta("grip_dimensions",Vector2(.065,.058))
	shaft.set_meta("front_end",longest)
	shaft.set_meta("rear_end",Vector3(0,0,REAR))
	shaft.set_meta("ground_transform",Transform3D(Basis.IDENTITY,Vector3(0,-min_y,0)))
	var err := ResourceSaver.save(shaft,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Shaft grip 65 × 58 mm. Front %s; rear %s; ground lift %.5f m." % [longest,Vector3(0,0,REAR),-min_y])
	if err != OK: push_error(error_string(err))
	quit(err)

func _save_surface(label: String,material: Material) -> void:
	tool.generate_tangents()
	tool.index()
	tool.commit(shaft)
	var at := shaft.get_surface_count()-1
	shaft.surface_set_name(at,label)
	shaft.surface_set_material(at,material)

func _texture(image: Image) -> PortableCompressedTexture2D:
	image.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return tex

func _wood() -> StandardMaterial3D:
	var original := Image.load_from_file(ProjectSettings.globalize_path(TRIM+"BaseColor.png"))
	var rough := Image.load_from_file(ProjectSettings.globalize_path(TRIM+"Roughness.png"))
	var normal := Image.load_from_file(ProjectSettings.globalize_path(TRIM+"Normal.png"))
	if original==null or rough==null or normal==null:
		push_error("The source village wagon trim material must be present for baking.")
		return null
	var albedo := Image.create_empty(576,192,false,Image.FORMAT_RGB8)
	var varnish := Image.create_empty(576,192,false,Image.FORMAT_L8)
	var fiber := Image.create_empty(576,192,false,Image.FORMAT_RGB8)
	var mottling := FastNoiseLite.new()
	mottling.seed=7731
	mottling.frequency=.095
	for y in 192:
		var around := float(y)/192.
		var side := floori(around*4.)
		var across := fmod(around*4.,1.)
		for x in 576:
			var length := float(x)/575.
			var z := lerpf(REAR,.56,length)
			var local_uv := Vector2(fposmod(.137+length*.89+side*.12,1.),.252+.047*across)
			var l := original.get_pixel(int(local_uv.x*(original.get_width()-1)),int(local_uv.y*(original.get_height()-1)))
			var r := rough.get_pixel(int(local_uv.x*(rough.get_width()-1)),int(local_uv.y*(rough.get_height()-1))).r
			var n := normal.get_pixel(int(local_uv.x*(normal.get_width()-1)),int(local_uv.y*(normal.get_height()-1)))
			var grain := mottling.get_noise_2d(x*.22,y*.9)
			var band_z := z+.00062*sin(around*TAU*2)+.00046*grain
			var band := smoothstep(-.237,-.2345,band_z)*(1.-smoothstep(-.169,-.167,band_z))
			var rim := exp(-pow((band_z+.2353)/.0025,2))+exp(-pow((band_z+.168)/.0022,2))
			var grip := exp(-pow((z+.015)/.095,2))*(.42+.58*absf(sin(around*TAU)))
			var trace := exp(-pow((z-.272)/.105,2))*pow(maxf(0.,mottling.get_noise_2d(x*.035,y*1.85)),2.)
			# The former strap protected the value underneath it; iron oxide collects along its lips.
			var wood := l.lerp(Color("#8b7762"),.17).lightened(.05*grip)
			wood=wood.lerp(Color("#84654d"),band*(.18+.09*grain))
			wood=wood.lerp(Color("#694733"),rim*(.48+.14*grain))
			wood=wood.lerp(Color("#c19f70"),minf(.55,trace*.92))
			if side==2:
				var x_top := (1.-2.*across)*.0335
				for pos: Vector2 in NAILS:
					var dist := Vector2(x_top,z).distance_to(pos)
					wood=wood.lerp(Color("#74513b"),.63*exp(-pow(dist/.0067,2)))
					wood=wood.lerp(Color("#3f322a"),.90*exp(-pow(dist/.0025,2)))
			albedo.set_pixel(x,y,wood)
			var roughening := clampf(.58+.31*r-.1*grip+.05*rim,.52,.96)
			varnish.set_pixel(x,y,Color(roughening,roughening,roughening))
			fiber.set_pixel(x,y,Color(.5+(n.r-.5)*.66,.5+(n.g-.5)*.66,n.b))
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Wagon WoodTrim • weather and absent strap"
	mat.albedo_texture = _texture(albedo)
	mat.roughness_texture = _texture(varnish)
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = _texture(fiber)
	mat.normal_scale = .73
	return mat

func _heartwood() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name="Wagon ash • torn along its long grain"
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.91
	return mat

## A shave or two at each corner leaves thin oblique planes joining the broad faces.
func _xy(uv: Vector2, z: float) -> Vector2:
	var corner := minf(1.,1.72/maxf(.001,absf(uv.x)+absf(uv.y)))
	var x := .0325+.0019*smoothstep(.06,.41,z)+.001*clampf((-.1-z)/.20,0.,1.)
	var y := .029+.0016*smoothstep(.09,.40,z)+.0006*clampf((-.10-z)/.18,0.,1.)
	var dull_end := 1.-.045*(1.-smoothstep(REAR,REAR+.006,z))
	var bend := maxf(0,z-.10)
	return Vector2(uv.x*x*corner*dull_end+.008*bend*bend,uv.y*y*corner*dull_end+.007*bend*bend)

func _position(uv: Vector2,z: float) -> Vector3:
	var xy := _xy(uv,z)
	if uv.y>.88:
		for center: Vector2 in NAILS:
			var d := Vector2(xy.x,z).distance_to(center)
			xy.y-=.0028*exp(-pow(d/.0028,2))*smoothstep(.88,1.,uv.y)
	return Vector3(xy.x,xy.y,z)

## Cleft planes run along the fibres. Wide and narrow tongues stop at different lengths.
func _split_z(uv: Vector2) -> float:
	var shear := uv.x+.16*uv.y+.055*sin(uv.y*4.2)
	var tongue_a := .046*smoothstep(-.63,-.56,shear)*(1.-smoothstep(-.37,-.29,shear))
	var tongue_b := .051*smoothstep(.42,.49,shear)*(1.-smoothstep(.67,.77,shear))
	var low := .033*smoothstep(-.20,-.13,shear)*(1.-smoothstep(.015,.09,shear))
	return .464+.031*uv.x-.012*uv.y+tongue_a+tongue_b-low+.007*sin(19.*shear+1.6)*(.7+.3*uv.y)+.0028*sin(57.*shear+2.1*uv.y)

func _skin() -> void:
	var stations: Array[float]=[REAR,REAR+.002,REAR+.008,-.28,-.239,-.235,-.227,-.222,-.218,-.216,-.2145,-.213,-.211,-.207,-.194,-.188,-.185,-.1835,-.182,-.1805,-.179,-.1755,-.171,-.168,-.164,-.135,-.085,-.042,0.,.05,.12,.21,.30,.37,.397]
	var total := face_path.size()
	for i in total:
		var j := (i+1)%total
		var at := face_path[i]
		var to := face_path[j]
		var edge := _xy(to,0)-_xy(at,0)
		var n := Vector3(edge.y,-edge.x,0).normalized()
		# Only the timber immediately around the two lost nails needs a fine longitudinal grid.
		var cuts: Array[float]=[REAR,REAR+.002,REAR+.008,-.30,-.28,-.10,-.04,0.,.06,.09,.12,.21,.30,.37,.397]
		if at.y>.88 and to.y>.88 and minf(absf(at.x),absf(to.x))<.62: cuts=stations
		for s in cuts.size():
			var z0 := cuts[s]
			var z1a := _split_z(at) if s==cuts.size()-1 else cuts[s+1]
			var z1b := _split_z(to) if s==cuts.size()-1 else cuts[s+1]
			var a:=_position(at,z0)
			var b:=_position(to,z0)
			var c:=_position(to,z1b)
			var d:=_position(at,z1a)
			var va:=float(i)/total
			var vb:=float(i+1)/total
			_poly(a,b,c,n,Vector2(inverse_lerp(REAR,.56,z0),va),Vector2(inverse_lerp(REAR,.56,z0),vb),Vector2(inverse_lerp(REAR,.56,z1b),vb))
			_poly(a,c,d,n,Vector2(inverse_lerp(REAR,.56,z0),va),Vector2(inverse_lerp(REAR,.56,z1b),vb),Vector2(inverse_lerp(REAR,.56,z1a),va))

func _tip(uv: Vector2) -> Vector3:
	var p:=_position(uv,_split_z(uv))
	if p.z>longest.z: longest=p
	return p

func _torn_tint(uv: Vector2,p: Vector3) -> Color:
	var band := .5+.5*sin(51.*uv.x+4.2*uv.y+1.8*sin(4.*uv.y))
	var c := Color("#ae8d62").lerp(Color("#d5b687"),band*.55+clampf((p.z-.437)*3.,0.,.34))
	return c

func _break_face() -> void:
	for i in N:
		for j in N:
			var ua := Vector2(2.*i/N-1.,2.*j/N-1.)
			var ub := ua+Vector2(2./N,0)
			var uc := ua+Vector2(2./N,2./N)
			var ud := ua+Vector2(0,2./N)
			var a:=_tip(ua)
			var b:=_tip(ub)
			var c:=_tip(uc)
			var d:=_tip(ud)
			_poly(a,b,c,Vector3.BACK,ua,ub,uc,_torn_tint(ua,a),_torn_tint(ub,b),_torn_tint(uc,c))
			_poly(a,c,d,Vector3.BACK,ua,uc,ud,_torn_tint(ua,a),_torn_tint(uc,c),_torn_tint(ud,d))

func _old_end() -> void:
	for i in face_path.size():
		var ua := face_path[i]
		var ub := face_path[(i+1)%face_path.size()]
		var a:=_position(ua,REAR)
		var b:=_position(ub,REAR)
		_poly(Vector3(0,0,REAR),a,b,Vector3.FORWARD,Vector2.ZERO,ua,ub,Color("#78654e"),Color("#8a765a").lightened(.015*sin(float(i)*1.8)),Color("#8a765a"))

func _poly(a: Vector3,b: Vector3,c: Vector3, outside: Vector3,ua: Vector2,ub: Vector2,uc: Vector2,ca:=Color.WHITE,cb:=Color.WHITE,cc:=Color.WHITE) -> void:
	var n: Vector3=(b-a).cross(c-a)
	if n.length_squared()<1e-19: return
	min_y=minf(min_y,minf(a.y,minf(b.y,c.y)))
	n=n.normalized()
	if n.dot(outside)<0:
		n=-n
		_point(a,n,ua,ca)
		_point(b,n,ub,cb)
		_point(c,n,uc,cc)
	else:
		_point(a,n,ua,ca)
		_point(c,n,uc,cc)
		_point(b,n,ub,cb)

func _point(p: Vector3,n: Vector3,uv: Vector2,col: Color) -> void:
	tool.set_normal(n)
	tool.set_uv(uv)
	tool.set_color(col)
	tool.add_vertex(p)
