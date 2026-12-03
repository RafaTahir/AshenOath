extends SceneTree
## Elna tends the winters' growth at the foot of the original grave memorial.
const DEST := "res://assets/narrative_props/greyfen/harls_boot_laces.res"
const CENTRE := Vector3(0,0,.405)
const BASE := Color("#716e60")
var stone := SurfaceTool.new()
var braid := SurfaceTool.new()
var herbs := SurfaceTool.new()
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	rng.seed=51749
	for s: SurfaceTool in [stone,braid,herbs]: s.begin(Mesh.PRIMITIVE_TRIANGLES)
	_limestone()
	_lace([Vector2(-.33,-.10),Vector2(-.23,-.08),Vector2(-.13,-.044),Vector2(.025,-.055),
		Vector2(.161,-.114),Vector2(.204,-.032),Vector2(.112,.056),Vector2(-.007,.084),
		Vector2(-.142,.14),Vector2(-.172,.246)],Color("#896d48"),false)
	_lace([Vector2(-.292,.103),Vector2(-.153,.062),Vector2(-.047,.012),Vector2(.049,-.046),
		Vector2(.132,-.061),Vector2(.178,.014),Vector2(.137,.106),Vector2(.231,.138),
		Vector2(.291,.151)],Color("#62523e"),true)
	for i in 32:
		var turn := TAU*float(i)/32.
		var at := CENTRE+Vector3(.326*cos(turn),.006,.244*sin(turn))
		_sprig(at,turn+rng.randf_range(-.24,.24))
	var mesh := ArrayMesh.new()
	for s: SurfaceTool in [stone,braid,herbs]:
		s.generate_normals()
		s.index()
		s.commit(mesh)
	var labels := ["Plain hand-dressed limestone","Worn, three-ply boot laces","Winter herb border"]
	for i in labels.size():
		var m := StandardMaterial3D.new()
		m.resource_name=labels[i]
		m.vertex_color_use_as_albedo=true
		m.vertex_color_is_srgb=true
		m.roughness=.88 if i==1 else .96
		m.metallic_specular=.23
		if i==2: m.cull_mode=BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(i,m)
		mesh.surface_set_name(i,labels[i])
	mesh.set_meta("laces",CENTRE+Vector3(.018,.075,.011))
	mesh.set_meta("herbs",CENTRE+Vector3(-.293,.056,.076))
	var result := ResourceSaver.save(mesh,DEST,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked the laces at Harl’s grave: ",error_string(result))
	quit(result)

func _triangle(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tone: Color,face: Vector3) -> void:
	s.set_color(tone)
	s.add_vertex(a)
	if (c-a).cross(b-a).dot(face)>=0.:
		s.add_vertex(b)
		s.add_vertex(c)
	else:
		s.add_vertex(c)
		s.add_vertex(b)

func _top(x: float,z: float) -> float:
	return .073+.020*x-.032*z

func _limestone() -> void:
	var edge := [Vector2(-.267,-.124),Vector2(-.235,-.174),Vector2(.182,-.180),
		Vector2(.264,-.137),Vector2(.267,.113),Vector2(.206,.166),Vector2(-.192,.174),Vector2(-.265,.141)]
	for i in edge.size():
		var p: Vector2=edge[i]
		var q: Vector2=edge[(i+1)%edge.size()]
		var a := CENTRE+Vector3(p.x,_top(p.x,p.y),p.y)
		var b := CENTRE+Vector3(q.x,_top(q.x,q.y),q.y)
		var lower_a := Vector3(a.x,.005,a.z)
		var lower_b := Vector3(b.x,.005,b.z)
		var face := ((a+b)*.5-CENTRE).slide(Vector3.UP)
		_triangle(stone,CENTRE+Vector3.UP*_top(0.,0.),a,b,BASE.lightened(rng.randf_range(0.,.036)),Vector3.UP)
		_triangle(stone,a,b,lower_b,BASE.darkened(.21),face)
		_triangle(stone,a,lower_b,lower_a,BASE.darkened(.23),face)

func _cord_height(p: Vector3, upper: bool) -> float:
	var edge := maxf(absf(p.x)-.257,absf(p.z)-.162)
	var seat := lerpf(_top(p.x,p.z),.005,smoothstep(-.005,.035,edge))
	if upper: seat+=.0052*exp(-pow((p.x-.047)/.031,2.))
	return seat+.0026

func _lace(knots: Array, dye: Color, upper: bool) -> void:
	var curve := Curve3D.new()
	curve.bake_interval=.0029
	for i in knots.size():
		var p: Vector2=knots[i]
		var tangent: Vector2=(knots[mini(i+1,knots.size()-1)]-knots[maxi(i-1,0)])*.135
		var handle := Vector3(tangent.x,0,tangent.y)
		curve.add_point(Vector3(p.x,0,p.y),-handle,handle)
	var length:=curve.get_baked_length()
	var count:=ceili(length/.0029)
	for ply in 3:
		var thread:=PackedVector3Array()
		for i in count+1:
			var u:=float(i)/count
			var along:=u*length
			var p:=curve.sample_baked(along)
			var forward:=(curve.sample_baked(minf(length,along+.002))-curve.sample_baked(maxf(0.,along-.002))).normalized()
			var side:=forward.cross(Vector3.UP).normalized()
			var angle:=TAU*(along/.012+float(ply)/3.)
			var wear:=smoothstep(.968,1.,u)+1.-smoothstep(0.,.037,u)
			var surface:=CENTRE+p+Vector3.UP*_cord_height(p,upper)
			surface+=side*(cos(angle)*.0017+wear*(ply-1)*.0025)+Vector3.UP*sin(angle)*.0013
			thread.append(surface)
		var tint:=dye.lightened(ply*.066)
		_tube(braid,thread,.00166,tint)

func _tube(s: SurfaceTool, points: PackedVector3Array, radius: float, tint: Color) -> void:
	var old:=PackedVector3Array()
	for i in points.size():
		var t:=(points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]).normalized()
		var n:=t.cross(Vector3.UP).normalized()
		if n.length_squared()<.1: n=t.cross(Vector3.RIGHT).normalized()
		var v:=t.cross(n).normalized()
		var ring:=PackedVector3Array()
		for j in 5:
			var phi:=TAU*j/5.
			ring.append(points[i]+(n*cos(phi)+v*sin(phi))*radius)
		if not old.is_empty():
			var worn:=.24*(smoothstep(.92,1.,float(i)/points.size())+1.-smoothstep(0.,.072,float(i)/points.size()))
			for j in 5:
				var k:=(j+1)%5
				var normal:=ring[j]+ring[k]-points[i]*2.
				_triangle(s,old[j],ring[j],ring[k],tint.lightened(worn),normal)
				_triangle(s,old[j],ring[k],old[k],tint.lightened(worn),normal)
		old=ring

func _sprig(at: Vector3, angle: float) -> void:
	var dir:=Vector3(cos(angle),0,sin(angle))
	for strand in 3:
		var shoot:=dir.rotated(Vector3.UP,rng.randf_range(-1.15,1.15))
		var stalk:=Vector3.UP*rng.randf_range(.033,.080)+shoot*rng.randf_range(.019,.042)
		_tube(herbs,PackedVector3Array([at,at+stalk*.56,at+stalk]),.0012,Color("#756e48"))
		for j in 4:
			var base:=at+stalk*(.26+.161*j)
			for side: float in [-1.,1.]:
				var tip:=base+shoot.rotated(Vector3.UP,side*1.08)*(.023-.003*j)+Vector3.UP*.010
				var rib:=(tip+base)*.5+Vector3.UP*.0038
				var breadth:=(tip-base).cross(Vector3.UP).normalized()*(.0063-j*.0008)
				var green:=Color("#667656").darkened(rng.randf_range(0.,.19))
				for sign_side: float in [-1.,1.]:
					var edge:=rib+breadth*sign_side-Vector3.UP*.0023
					_triangle(herbs,base,edge,rib,green,Vector3.UP)
					_triangle(herbs,rib,edge,tip,green.lightened(.072),Vector3.UP)
