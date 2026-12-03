extends SceneTree
## Native offline sculpt. Run from the Ashen Oath Godot project with --script.
const OUT := "res://assets/narrative_props/greyfen/mira_examination_lamp.res"
const POT := Vector3(.219,.001,-.121)
const FLAME := Vector3(.165,.078,-.115)
var parts := {}
var materials := {}
var board := ArrayMesh.new()

func _initialize() -> void:
	board.resource_name = "Mira’s examination board and small oil lamp"
	_timber_material("Scrubbed ash",false)
	_timber_material("Trestle ash",true)
	_finish("End grain",Color("#887054"),.88)
	_finish("Oil darkened terracotta",Color("#774b39"),.79)
	_finish("Fired rim",Color("#9a6a4e"),.82)
	_finish("Interior clay",Color("#634537"),.85)
	_finish("Lamp oil",Color("#59472d"),.23)
	_finish("Twisted flax",Color("#6e5b42"),.92)
	_finish("Charred wick",Color("#302821"),.95)
	_fire("Amber flame",Color("#ff9c39"),1.45)
	_fire("Hot tongue",Color("#ffe3a0"),1.85)
	_table()
	_lamp()
	for name in parts:
		var index := board.get_surface_count()
		parts[name].commit(board)
		board.surface_set_material(index,materials[name])
		board.surface_set_name(index,name)
	board.set_meta("palm",Vector3(0,.001,0))
	board.set_meta("glove",Vector3(-.190,.001,.085))
	board.set_meta("flame",FLAME)
	var err := ResourceSaver.save(board,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err != OK:
		push_error("Could not bake examination board: %s" % error_string(err))
	quit(err)

func _finish(id: String, tint: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = id
	mat.albedo_color = tint
	mat.roughness = rough
	materials[id] = mat
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	parts[id] = tool
	return mat

func _fire(id: String, tint: Color, energy: float) -> void:
	var mat := _finish(id,tint,.78)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy

func _timber_material(id: String, dark: bool) -> void:
	var mat := _finish(id,Color.WHITE,.84)
	var image := Image.create_empty(512,192,false,Image.FORMAT_RGB8)
	var long_noise := FastNoiseLite.new()
	long_noise.seed = 18403 if dark else 3497
	long_noise.frequency = .055
	var fine_noise := FastNoiseLite.new()
	fine_noise.seed = 4033
	fine_noise.frequency = .9
	var base := Color("#786044") if dark else Color("#af9674")
	for y in image.get_height():
		for x in image.get_width():
			var meander := 2.6 * sin(x*.013 + y*.029) + long_noise.get_noise_2d(x*.35,y)*2.2
			var v := y + meander
			var ribbon := long_noise.get_noise_2d(x*.13,v*2.25)
			var pore := pow(maxf(0,sin(v*2.41+sin(v*.14)*1.25)),8)*(.37+.63*absf(long_noise.get_noise_2d(x*.58,v)))
			var grain := .037*ribbon-.021*pore+.011*fine_noise.get_noise_2d(x,y)
			var rubbed := 0. if dark else .022*exp(-pow((x-253.)/179.,2)-pow((y-104.)/69.,2))
			image.set_pixel(x,y,Color(base.r+grain+rubbed,base.g+grain*.92+rubbed,base.b+grain*.76+rubbed))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	mat.albedo_texture = texture

func _vertex(id: String, at: Vector3, normal: Vector3, uv: Vector2) -> void:
	var s: SurfaceTool = parts[id]
	s.set_normal(normal.normalized())
	s.set_uv(uv)
	s.add_vertex(at)

func _tri(id: String,a: Vector3,b: Vector3,c: Vector3, an: Vector3,bn: Vector3,cn: Vector3, ua: Vector2,ub: Vector2,uc: Vector2) -> void:
	if (b-a).cross(c-a).length_squared() < 1e-20:
		return
	_vertex(id,a,an,ua)
	if (b-a).cross(c-a).dot(an+bn+cn) < 0:
		_vertex(id,b,bn,ub)
		_vertex(id,c,cn,uc)
	else:
		_vertex(id,c,cn,uc)
		_vertex(id,b,bn,ub)

func _uv(p: Vector3, axis: Vector3) -> Vector2:
	if absf(axis.y)>.55:
		return Vector2((p.x+.31)/.62,(p.z+.20)/.4)
	if absf(axis.z)>.55:
		return Vector2((p.x+.31)/.62,p.y*2.8+.39)
	return Vector2((p.z+.20)/.4,p.y*2.8+.17)

func _face(id: String, a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3) -> void:
	_tri(id,a,b,c,n,n,n,_uv(a,n),_uv(b,n),_uv(c,n))
	_tri(id,a,c,d,n,n,n,_uv(a,n),_uv(c,n),_uv(d,n))

func _outline(sx: float,sz: float,r: float) -> Array[Vector2]:
	return [Vector2(-sx+r,-sz),Vector2(sx-r,-sz),Vector2(sx,-sz+r),Vector2(sx,sz-r),Vector2(sx-r,sz),Vector2(-sx+r,sz),Vector2(-sx,sz-r),Vector2(-sx,-sz+r)]

func _slab(center_z: float, half_z: float) -> void:
	var packed_rings: Array = []
	for level in [Vector3(.307,.0,half_z-.0016),Vector3(.310,-.0028,half_z),Vector3(.310,-.026,half_z),Vector3(.308,-.029,half_z-.002)]:
		var ring: Array[Vector3] = []
		for pt in _outline(level.x,level.z,.004):
			ring.append(Vector3(pt.x,level.y,center_z+pt.y))
		packed_rings.append(ring)
	for k in 3:
		var upper: Array = packed_rings[k]
		var lower: Array = packed_rings[k+1]
		for i in 8:
			var j := (i+1)%8
			var a: Vector3=upper[i]
			var b: Vector3=upper[j]
			var c: Vector3=lower[j]
			var n: Vector3=(b-a).cross(c-a).normalized()
			if n.dot((a+b)*.5-Vector3(0,-.014,center_z)) < 0: n=-n
			_face("End grain" if absf(n.x)>.75 else "Scrubbed ash",a,b,c,lower[i],n)
	for k in [0,3]:
		var ring: Array=packed_rings[k]
		var axis := Vector3.UP if k==0 else Vector3.DOWN
		var middle := Vector3(0,ring[0].y,center_z)
		for i in 8:
			var a: Vector3=ring[i]
			var b: Vector3=ring[(i+1)%8]
			_tri("Scrubbed ash",middle,a,b,axis,axis,axis,_uv(middle,axis),_uv(a,axis),_uv(b,axis))

func _beam(a: Vector3,b: Vector3, wide: float, deep: float) -> void:
	var along := (b-a).normalized()
	var across := Vector3.RIGHT if absf(along.dot(Vector3.RIGHT))<.82 else Vector3.BACK
	across=(across-along*across.dot(along)).normalized()
	var inward := along.cross(across).normalized()
	var ring := _outline(wide*.5,deep*.5,.0027)
	for i in 8:
		var j := (i+1)%8
		var p := ring[i].x*across+ring[i].y*inward
		var q := ring[j].x*across+ring[j].y*inward
		var n := (p+q).normalized()
		n=(q-p).cross(along).normalized()*signf((q-p).cross(along).dot(n))
		var s := a+p
		var t := b+p
		var u := b+q
		var v := a+q
		var u_len := a.distance_to(b)/.65
		var u_start := float(i)*.17
		var uv_s:=Vector2(0,u_start)
		var uv_t:=Vector2(u_len,u_start)
		var uv_u:=Vector2(u_len,u_start+(q-p).length()*3)
		var uv_v:=Vector2(0,uv_u.y)
		_tri("Trestle ash",s,t,u,n,n,n,uv_s,uv_t,uv_u)
		_tri("Trestle ash",s,u,v,n,n,n,uv_s,uv_u,uv_v)
		_tri("End grain",a,a+p,a+q,-along,-along,-along,Vector2.ZERO,ring[i],ring[j])
		_tri("End grain",b,b+p,b+q,along,along,along,Vector2.ZERO,ring[i],ring[j])

func _table() -> void:
	_slab(-.1345,.0655)
	_slab(.002,.070)
	_slab(.1365,.0635)
	for side in [-1.,1.]:
		var x := .223*float(side)
		_beam(Vector3(x,-.052,-.176),Vector3(x,-.052,.176),.044,.046)
		for front in [-1.,1.]:
			_beam(Vector3(x,-.065,float(front)*.108),Vector3(x+.018*float(side),-.797,float(front)*.163),.036,.033)
		_beam(Vector3(x+.012*float(side),-.566,-.136),Vector3(x+.012*float(side),-.566,.136),.028,.039)
	_beam(Vector3(-.245,-.55,-.113),Vector3(.245,-.55,-.113),.036,.045)
	_beam(Vector3(-.225,-.083,-.099),Vector3(.225,-.083,-.099),.036,.065)

## Revolve a closed or open turned profile around the upright lamp. The Vec2 holds radius and height.
func _turn(id: String, path: Array[Vector2], origin: Vector3, steps: int, rough_pot:=false) -> void:
	var rings: Array=[]
	var norms: Array=[]
	for k in path.size():
		var r: Vector2=path[k]
		var delta: Vector2=path[mini(k+1,path.size()-1)]-path[maxi(0,k-1)]
		var normals: Array[Vector3]=[]
		var points: Array[Vector3]=[]
		for i in steps:
			var t:=TAU*i/steps
			var radial:=Vector3(cos(t),0,sin(t))
			var variation:=1.0
			if rough_pot: variation+=.012*sin(3*t+.9)+.006*sin(7*t-.4)
			points.append(origin+radial*r.x*variation+Vector3.UP*r.y)
			normals.append((radial*delta.y-Vector3.UP*delta.x).normalized())
		rings.append(points)
		norms.append(normals)
	for k in path.size()-1:
		for i in steps:
			var j: int=(i+1)%steps
			_tri(id,rings[k][i],rings[k+1][i],rings[k+1][j],norms[k][i],norms[k+1][i],norms[k+1][j],Vector2.ZERO,Vector2.DOWN,Vector2.ONE)
			_tri(id,rings[k][i],rings[k+1][j],rings[k][j],norms[k][i],norms[k+1][j],norms[k][j],Vector2.ZERO,Vector2.ONE,Vector2.RIGHT)

## Taper an oval around a bent centreline; narrow tubular profiles and pinched lamp spout share this method.
func _pipe(id: String, path: Array[Vector3], widths: Array, depths: Array) -> void:
	var rings: Array=[]
	var norms: Array=[]
	const N:=16
	for k in path.size():
		var tangent: Vector3=(path[mini(k+1,path.size()-1)]-path[maxi(0,k-1)]).normalized()
		var primary:=Vector3.BACK if absf(tangent.z)<.85 else Vector3.RIGHT
		var u: Vector3=(primary-tangent*primary.dot(tangent)).normalized()
		var v: Vector3=tangent.cross(u)
		var ring: Array[Vector3]=[]
		var normal: Array[Vector3]=[]
		for i in N:
			var t:=TAU*i/N
			ring.append(path[k]+u*cos(t)*float(widths[k])+v*sin(t)*float(depths[k]))
			normal.append((u*cos(t)/maxf(.0001,float(widths[k]))+v*sin(t)/maxf(.0001,float(depths[k]))).normalized())
		rings.append(ring)
		norms.append(normal)
	for k in path.size()-1:
		for i in N:
			var j := (i+1)%N
			_tri(id,rings[k][i],rings[k+1][i],rings[k+1][j],norms[k][i],norms[k+1][i],norms[k+1][j],Vector2.ZERO,Vector2.DOWN,Vector2.ONE)
			_tri(id,rings[k][i],rings[k+1][j],rings[k][j],norms[k][i],norms[k+1][j],norms[k][j],Vector2.ZERO,Vector2.ONE,Vector2.RIGHT)

func _lamp() -> void:
	_turn("Oil darkened terracotta",[Vector2(.0001,.001),Vector2(.024,.001),Vector2(.027,.003),Vector2(.027,.005),Vector2(.041,.011),Vector2(.049,.019),Vector2(.052,.029),Vector2(.0508,.036),Vector2(.045,.042),Vector2(.034,.046),Vector2(.021,.047),Vector2(.0168,.0465)],POT,56,true)
	_turn("Fired rim",[Vector2(.0204,.0468),Vector2(.0201,.0500),Vector2(.0189,.0513),Vector2(.0160,.0513),Vector2(.0149,.0502),Vector2(.0149,.0465)],POT,48,true)
	_turn("Interior clay",[Vector2(.0149,.0502),Vector2(.0149,.046),Vector2(.018,.039),Vector2(.025,.030),Vector2(.025,.022)],POT,48)
	_turn("Lamp oil",[Vector2(.0188,.0384),Vector2(.0184,.0382),Vector2(.00001,.0381)],POT,54)
	# The pulled spout has an open mouth around the wick, with a small returned clay lip.
	_pipe("Oil darkened terracotta",[POT+Vector3(-.025,.030,0),POT+Vector3(-.041,.035,.002),POT+Vector3(-.052,.046,.0045),POT+Vector3(-.054,.052,.0055)], [.024,.019,.0124,.0098],[.017,.015,.0092,.0068])
	_pipe("Fired rim",[POT+Vector3(-.0534,.051,.0055),POT+Vector3(-.0544,.0532,.0055),POT+Vector3(-.0548,.0538,.0055),POT+Vector3(-.0548,.0539,.0055)], [.0100,.0100,.0084,.0052],[.0069,.0068,.0056,.0031])
	# A clay lug leaves enough room for a single finger to steady the warm reservoir.
	_pipe("Oil darkened terracotta",[POT+Vector3(.040,.037,0),POT+Vector3(.052,.049,0),POT+Vector3(.062,.049,0),POT+Vector3(.068,.043,0),POT+Vector3(.067,.031,0),POT+Vector3(.060,.024,0),POT+Vector3(.045,.022,0)], [.008,.0068,.0061,.0058,.0062,.0067,.008],[.008,.0054,.0047,.0047,.0050,.0054,.007])
	var wick := POT+Vector3(-.0557,.053,.0058)
	_pipe("Twisted flax",[wick,wick+Vector3(-.001,.0045,.0004),wick+Vector3(-.0004,.0095,.0001)],[.0034,.0027,.0025],[.0024,.0024,.0020])
	_pipe("Charred wick",[wick+Vector3(-.0007,.0068,0),wick+Vector3(-.0002,.0109,.0003),wick+Vector3(.0005,.013,.0001)],[.0028,.0022,.0004],[.0023,.0018,.0003])
	_pipe("Amber flame",[FLAME+Vector3(-.0007,-.0136,0),FLAME+Vector3(-.0005,-.0088,0),FLAME+Vector3(.0002,-.003,0),FLAME+Vector3(.0012,.0028,0),FLAME+Vector3(.0026,.0092,.0003),FLAME+Vector3(.004,.0168,.0008)],[.0011,.0042,.0049,.0032,.0015,.00006],[.0013,.0047,.0050,.0036,.0015,.00006])
	# Pale crescent on the handward face of the flame, tapering before the amber tip.
	_pipe("Hot tongue",[FLAME+Vector3(-.002,-.0126,.0007),FLAME+Vector3(-.0028,-.0098,.0021),FLAME+Vector3(-.0021,-.0064,.0029),FLAME+Vector3(-.0010,-.0025,.0041),FLAME+Vector3(.0002,.0023,.0034)],[.0005,.0016,.0017,.0010,.00005],[.00045,.0013,.0015,.0008,.00005])
