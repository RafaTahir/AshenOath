extends SceneTree
## The porch after Anwen carefully sets her basin down. One metre here is one
## metre in the family shot. The opening looks towards +Z. Light belongs to
## the parent scene, so the same daylight falls on the family and the spill.

const DEST := "res://assets/narrative_props/prologue/shrine_porch_setting.res"
const POST := Vector3(-.73, 0, -.37)
const BASIN := Vector3(-.69, .003, -.077)
const OAK := Color("#706653")
const STONE := Color("#78796b")
const PLAIN := Color("#7e7e6f")
const WIDTHS := [.056,.100,.122,.104,.079,.038]
const WASH := [Vector2(-.78,-.13), Vector2(-.72,.035), Vector2(-.62,.133),
	Vector2(-.49,.217),Vector2(-.37,.287),Vector2(-.22,.360)]

var mesh := ArrayMesh.new()
var surfaces: Array[SurfaceTool] = []
var rng := RandomNumberGenerator.new()
enum { FLAGS, TIMBER, PLASTER, BASIN_METAL, WET }


func _initialize() -> void:
	rng.seed = 48161
	for _i in 5:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces.append(s)
	_pavement()
	_threshold()
	_basin()
	var names := ["Worn porch flags","Weathered oak","Shaded lime and mortar","Handworked basin","Water on stone and in the basin"]
	for i in surfaces.size():
		surfaces[i].index()
		surfaces[i].commit(mesh)
		mesh.surface_set_name(i, names[i])
		mesh.surface_set_material(i, _material(i, names[i]))
	mesh.resource_name = "Greyfen shrine · the porch beneath the bell"
	var code := ResourceSaver.save(mesh, DEST, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Greyfen shrine porch: ", error_string(code))
	quit(code)


func _material(kind: int, label: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = label
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = .94
	m.metallic_specular = .23
	if kind in [TIMBER,FLAGS,PLASTER]:
		m.albedo_texture = _grain(kind)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif kind == BASIN_METAL:
		m.metallic = .43
		m.roughness = .54
		m.metallic_specular = .38
	else:
		m.roughness = .27
		m.metallic_specular = .50
	return m


func _wave(u: float, v: float, a: int, b: int, phase: float) -> float:
	return sin(TAU * (u * a + v * b) + phase)


func _grain(kind: int) -> ImageTexture:
	var dim := 96
	var picture := Image.create_empty(dim, dim, false, Image.FORMAT_L8)
	for iy in dim:
		for ix in dim:
			var u := float(ix) / dim
			var v := float(iy) / dim
			var large := _wave(u,v,2,3,.8) * .018 + _wave(u,v,5,-2,1.7) * .020
			var value := .91 + large
			if kind == TIMBER:
				var bend := u + .015 * _wave(u,v,2,1,.4) + .006 * _wave(u,v,6,-2,1.6)
				value += .034 * _wave(bend,v,15,0,.9) - .084 * pow(.5 + .5 * _wave(bend,v,28,0,.3), 7)
			else:
				value += .027 * _wave(u,v,13,-10,1.6) + .019 * _wave(u,v,11,17,.6)
			value += rng.randf_range(-.029,.032)
			picture.set_pixel(ix,iy,Color(value,value,value))
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


func _v(kind: int, p: Vector3, norm: Vector3, tint: Color, uv: Vector2) -> void:
	var s := surfaces[kind]
	s.set_normal(norm)
	s.set_color(tint)
	s.set_uv(uv)
	s.add_vertex(p)


func _tri(kind: int, a: Vector3, b: Vector3, c: Vector3, reference: Vector3, color: Color,
		u: Vector3, v: Vector3) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.is_zero_approx(): return
	if normal.dot(reference) < 0.0: normal = -normal
	var pts := PackedVector3Array([a,c,b] if (b-a).cross(c-a).dot(normal) > 0 else [a,b,c])
	for p in pts: _v(kind,p,normal,color,Vector2(u.dot(p),v.dot(p)))


func _quad(kind: int, a: Vector3,b: Vector3,c: Vector3,d: Vector3, normal: Vector3, col: Color,
		u: Vector3, v: Vector3) -> void:
	_tri(kind,a,b,c,normal,col,u,v)
	_tri(kind,a,c,d,normal,col,u,v)


func _paving_height(x: float, z: float) -> float:
	return -.0046 + .0015*sin(x*10.0+z*4.8) + .0008*cos(x*7.1-z*12.3)


func _washed(xz: Vector2) -> float:
	var best := 0.0
	for i in WASH.size()-1:
		var a: Vector2 = WASH[i]
		var b: Vector2 = WASH[i+1]
		var t := clampf((xz-a).dot(b-a) / (b-a).length_squared(),0,1)
		var edge := lerpf(WIDTHS[i],WIDTHS[i+1],t) * (1.0 + .10*sin(44*xz.x+19*xz.y) + .07*cos(69*xz.y-13*xz.x))
		best = maxf(best, clampf(1.0 - xz.distance_to(a.lerp(b,t)) / edge,0,1))
	# The thin tongue breaks up before the shaded stone dries.
	for spot: Vector3 in [Vector3(-.144,.382,.019),Vector3(-.182,.414,.012),Vector3(-.215,.437,.009),
			Vector3(-.416,.350,.027),Vector3(-.548,.293,.018),Vector3(-.787,.116,.022)]:
		best = maxf(best, clampf(1.0 - xz.distance_to(Vector2(spot.x,spot.y))/spot.z,0,1))
	return best


func _stone_vertex(p: Vector3, col: Color) -> void:
	var wash := _washed(Vector2(p.x,p.z))
	var near_basin := Vector2(p.x-BASIN.x,p.z-BASIN.z).length()
	var contact := .13*(1.0-smoothstep(.08,.25,near_basin))
	var value := col.darkened(.18*smoothstep(.0,.4,wash)+contact)
	_v(FLAGS,p,Vector3.UP,value,Vector2(p.x,p.z)*2.3)


func _stone_triangle(a: Vector3, b: Vector3, c: Vector3, col: Color, can_be_wet: bool) -> void:
	var top := PackedVector3Array([a,b,c] if (b-a).cross(c-a).y < 0.0 else [a,c,b])
	for p in top:
		if can_be_wet: _stone_vertex(p,col)
		else: _v(FLAGS,p,Vector3.UP,col,Vector2(p.x,p.z)*2.3)
	if not can_be_wet: return
	# Clip the shallow film against each stone's real top. The mortar stays
	# visible between individual wet stones and nothing floats over a joint.
	var pool: Array[Vector3] = []
	for i in 3:
		var p := top[i]
		var q := top[(i+1)%3]
		var at := _washed(Vector2(p.x,p.z)) - .43
		var next := _washed(Vector2(q.x,q.z)) - .43
		if at >= 0: pool.append(p)
		if (at >= 0) != (next >= 0): pool.append(p.lerp(q,at/(at-next)))
	for i in range(1,pool.size()-1):
		for p: Vector3 in [pool[0],pool[i],pool[i+1]]:
			var damp := col.darkened(.25).lerp(Color("#7c8880"),.10+.03*sin(p.x*31+p.z*28))
			_v(WET,p+Vector3.UP*.00048,Vector3.UP,damp,Vector2(p.x,p.z))


func _pavement() -> void:
	_quad(PLASTER,Vector3(-3.2,-.034,-2.8),Vector3(3.2,-.034,-2.8),
		Vector3(3.2,-.034,2.2),Vector3(-3.2,-.034,2.2),Vector3.UP,Color("#44483d"),Vector3.RIGHT,Vector3.BACK)
	var z := -2.72
	while z < 2.0:
		var d := rng.randf_range(.40,.57)
		var x := -3.25-rng.randf_range(.0,.45)
		while x < 3.0:
			var w := rng.randf_range(.50,.87)
			_flag(Vector2(x+w*.5,z+d*.5),Vector2(w-.012,d-.012))
			x += w
		z += d


func _flag(centre: Vector2, size: Vector2) -> void:
	var half := size*.5
	var cut := rng.randf_range(.014,.041)
	var corners := [Vector2(-half.x+cut,-half.y), Vector2(half.x-cut*.7,-half.y),
		Vector2(half.x,-half.y+cut*.8),Vector2(half.x,half.y-cut),Vector2(half.x-cut*1.3,half.y),
		Vector2(-half.x+cut,half.y),Vector2(-half.x,half.y-cut),Vector2(-half.x,-half.y+cut*1.2)]
	var damp := absf(centre.x+.50) < half.x+.44 and absf(centre.y-.16) < half.y+.32
	var outline: Array[Vector2] = []
	for i in 8:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i+1)%8]
		var n := maxi(1,ceili(a.distance_to(b)/(.042 if damp else .18)))
		for j in n:
			var t := float(j)/n
			var p := a.lerp(b,t)
			p += (b-a).orthogonal().normalized() * sin(PI*t)*rng.randf_range(-.003,.003)
			outline.append(p)
	var level := rng.randf_range(-.002,.0015)
	var tint := STONE.lerp(Color("#878571"),rng.randf_range(.03,.42)).darkened(rng.randf_range(.02,.16))
	var middle := Vector3(centre.x,_paving_height(centre.x,centre.y)+level,centre.y)
	var rings := 10 if damp else 2
	var previous: Array[Vector3] = []
	for j in range(1,rings+1):
		var contour: Array[Vector3] = []
		for edge in outline:
			var xz := centre+edge*(float(j)/rings)
			contour.append(Vector3(xz.x,_paving_height(xz.x,xz.y)+level-.002*pow(float(j)/rings,8),xz.y))
		for i in contour.size():
			var k := (i+1)%contour.size()
			if j == 1: _stone_triangle(middle,contour[i],contour[k],tint,damp)
			else:
				_stone_triangle(previous[i],contour[i],contour[k],tint,damp)
				_stone_triangle(previous[i],contour[k],previous[k],tint,damp)
			if j == rings:
				var a := contour[i]
				var b := contour[k]
				var out := Vector3(outline[i].x,0,outline[i].y).normalized()
				_quad(FLAGS,a,b,b+Vector3.DOWN*.028,a+Vector3.DOWN*.028,out,tint.darkened(.19),Vector3.RIGHT*2.3,Vector3.UP*2.3)
		previous = contour


func _plate(a: Vector3,b: Vector3,c: Vector3,d: Vector3, shade: Color) -> void:
	_quad(PLASTER,a,b,c,d,Vector3.BACK,shade,Vector3.RIGHT*1.3,Vector3.UP*1.3)


func _threshold() -> void:
	# The faces and Sella's thumb sit against an uninterrupted recessed
	# interior. The upright Anwen caught with the basin sits to their left.
	_plate(Vector3(-3.4,-.03,-1.34),Vector3(-.78,-.03,-1.34),Vector3(-.78,2.9,-1.34),Vector3(-3.4,2.9,-1.34),PLAIN)
	_plate(Vector3(.78,-.03,-1.34),Vector3(3.4,-.03,-1.34),Vector3(3.4,2.9,-1.34),Vector3(.78,2.9,-1.34),PLAIN.darkened(.065))
	_plate(Vector3(-.8,2.08,-1.34),Vector3(.8,2.08,-1.34),Vector3(.8,2.9,-1.34),Vector3(-.8,2.9,-1.34),PLAIN)
	_plate(Vector3(-2.8,-.05,-2.57),Vector3(2.8,-.05,-2.57),Vector3(2.8,2.8,-2.57),Vector3(-2.8,2.8,-2.57),Color("#595b4f"))
	for side: float in [-1.,1.]:
		var x := .79*side
		_member(Vector3(x,.065,-1.29),Vector3(x,2.17,-1.29),.15,.165,OAK.darkened(.19))
		_quad(PLASTER,Vector3(x,-.012,-1.40),Vector3(x,-.012,-2.57),Vector3(x,2.11,-2.57),Vector3(x,2.11,-1.40),
			Vector3.LEFT*side,Color("#646355"),Vector3.BACK,Vector3.UP)
	_member(Vector3(-.914,2.12,-1.29),Vector3(.918,2.12,-1.29),.17,.18,OAK.darkened(.20))
	_member(Vector3(-.82,.032,-1.26),Vector3(.82,.032,-1.26),.08,.26,OAK.darkened(.08))
	# An open door swung back into the passage, outside the gesture.
	for i in 5:
		var z := -1.48-i*.186
		_member(Vector3(-.665,.085,z),Vector3(-.665,1.993,z),.048,.181,OAK.darkened(.22+.026*(i%3)))
	for x: float in [-2.48,1.88,3.05]:
		_member(Vector3(x,-.009,-1.28),Vector3(x+.013,2.50,-1.28),.144,.15,OAK.darkened(.06))
	# Limestone feet keep the oak uprights off the wet flags.
	for pos: Vector3 in [POST,Vector3(2.09,0,-.37)]:
		_foot(pos)
		_member(pos+Vector3.UP*.095,pos+Vector3(.008,2.54,-.012),.178,.186,OAK)
	_member(Vector3(-2.55,2.49,-.37),Vector3(2.97,2.49,-.37),.212,.215,OAK.darkened(.10))
	_member(Vector3(-.73,2.11,-.38),Vector3(-1.14,2.43,-.38),.101,.120,OAK.darkened(.09))
	_member(Vector3(2.09,2.14,-.38),Vector3(2.48,2.44,-.38),.105,.120,OAK.darkened(.07))
	_quad(TIMBER,Vector3(-3.3,2.58,.04),Vector3(3.3,2.58,.04),Vector3(3.3,2.81,-1.56),Vector3(-3.3,2.81,-1.56),
		Vector3.DOWN,Color("#584f40"),Vector3.BACK*2,Vector3.RIGHT*.7)


func _foot(base: Vector3) -> void:
	var profile := [Vector2(.107,-.014),Vector2(.111,.021),Vector2(.106,.082),Vector2(.094,.104)]
	var ring := [Vector2(-1,-.78),Vector2(-.78,-1),Vector2(.82,-1),Vector2(1,-.76),
		Vector2(1,.85),Vector2(.85,1),Vector2(-.74,1),Vector2(-1,.83)]
	for j in 3:
		for i in 8:
			var seg: Vector2 = ring[i]
			var next: Vector2 = ring[(i+1)%8]
			var low: Vector2 = profile[j]
			var high: Vector2 = profile[j+1]
			var p := Vector3(seg.x*low.x,low.y,seg.y*low.x)
			var q := Vector3(next.x*low.x,low.y,next.y*low.x)
			var r := Vector3(next.x*high.x,high.y,next.y*high.x)
			var s := Vector3(seg.x*high.x,high.y,seg.y*high.x)
			_quad(FLAGS,base+p,base+q,base+r,base+s,Vector3(seg.x,0,seg.y),STONE.darkened(.15),Vector3.RIGHT*5,Vector3.UP*5)
			if j==2: _tri(FLAGS,base+Vector3.UP*high.y,base+r,base+s,Vector3.UP,STONE.darkened(.11),Vector3.RIGHT*5,Vector3.BACK*5)


func _member(a: Vector3,b: Vector3,width: float,depth: float, col: Color) -> void:
	var axis := (b-a).normalized()
	var across := axis.cross(Vector3.BACK).normalized()
	var front := across.cross(axis).normalized()
	var ring := [Vector2(-.87,-1),Vector2(.88,-1),Vector2(1,-.83),Vector2(1,.86),
		Vector2(.84,1),Vector2(-.86,1),Vector2(-1,.88),Vector2(-1,-.86)]
	for side in ring.size():
		var lo: Vector2 = ring[side]
		var hi: Vector2 = ring[(side+1)%8]
		var p := across*(width*.5*lo.x)+front*(depth*.5*lo.y)
		var q := across*(width*.5*hi.x)+front*(depth*.5*hi.y)
		var grain := (q-p).normalized()
		_quad(TIMBER,a+p,a+q,b+q,b+p,(p+q).normalized(),col.darkened(.022*(side%3)),grain*3.6,axis*.67)
		_tri(TIMBER,a,a+p,a+q,-axis,col.darkened(.17),across*5,front*5)
		_tri(TIMBER,b,b+p,b+q,axis,col.lightened(.035),across*5,front*5)
	# Sparse tool-splits following the grain, tapered back into the face.
	for i in 4:
		var start := rng.randf_range(.04,.77)
		var finish := minf(.97,start+rng.randf_range(.055,.19))
		var offset := front*(depth*.5+.0006)+across*(rng.randf_range(-.35,.35)*width)
		var p := a.lerp(b,start)+offset
		var q := a.lerp(b,finish)+offset+across*.0013
		_tri(TIMBER,p,p.lerp(q,.38)+across*.0021,q,front,col.darkened(.20),across*3.6,axis*.67)


func _bowl_point(radius: float, y: float, ang: float) -> Vector3:
	var hand := 1+.0051*sin(ang*5+.5)+.0031*sin(ang*9-1.13)
	var irregular := .0018*sin(ang*3+.42) * smoothstep(.032,.15,y)
	return BASIN+Vector3(radius*1.04*hand*cos(ang), y+irregular,radius*.95*hand*sin(ang))


func _basin() -> void:
	# Outer foot, flared working bowl, rolled upper lip, then the inner return
	# all join as a single vessel. The bowl is open towards the daylight.
	var turn := [Vector2(.066,-.009),Vector2(.080,-.008),Vector2(.087,-.002),Vector2(.087,.009),
		Vector2(.099,.014),Vector2(.124,.030),Vector2(.145,.052),Vector2(.166,.080),
		Vector2(.185,.110),Vector2(.198,.136),Vector2(.202,.150),Vector2(.207,.153),
		Vector2(.208,.157),Vector2(.205,.160),Vector2(.200,.159),Vector2(.197,.154),
		Vector2(.191,.137),Vector2(.177,.110),Vector2(.159,.082),Vector2(.138,.055),
		Vector2(.117,.035),Vector2(.092,.021),Vector2(.060,.016),Vector2(.001,.016)]
	var n := 84
	for j in range(turn.size()-1):
		var down: Vector2 = turn[j]
		var up: Vector2 = turn[j+1]
		var dr := up.x-down.x
		var dy := up.y-down.y
		for i in n:
			var a := TAU*i/n
			var b := TAU*(i+1)/n
			var mid := (a+b)*.5
			var norm := Vector3(dy*cos(mid),-dr,dy*sin(mid)).normalized()
			var hue := Color("#8b8b79").darkened(.08+.035*sin(mid*7+j*.7)+.037*sin(mid*13-j*.8))
			if j <= 4: hue=hue.darkened(.13)
			if j >= 10 and j <= 14: hue=hue.lightened(.12)
			if j > 16: hue=hue.darkened(.10)
			_quad(BASIN_METAL,_bowl_point(down.x,down.y,a),_bowl_point(down.x,down.y,b),
				_bowl_point(up.x,up.y,b),_bowl_point(up.x,up.y,a),norm,hue,Vector3.RIGHT,Vector3.UP)
	var water := Color("#777f71")
	for i in n:
		var a := TAU*i/n
		var b := TAU*(i+1)/n
		var h := .0625
		var p := _bowl_point(.143,h,a)
		var q := _bowl_point(.143,h,b)
		p.y=BASIN.y+h
		q.y=p.y
		_tri(WET,BASIN+Vector3.UP*h,p,q,Vector3.UP,water,Vector3.RIGHT,Vector3.BACK)
