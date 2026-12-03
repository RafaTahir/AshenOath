extends SceneTree

## Fitted to the street face of Greyfen's retained Door_1_Flat.
## Local +Z looks out into the yard. Local -X points to the right jamb.
const OUT := "res://assets/narrative_props/greyfen/toma_fold_latch.res"
const FLAKE := Vector3(.020,.043,.014)
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var moving := PackedVector3Array()

func _initialize() -> void:
	var keeper := Color("#605546")
	var stock := Color("#907b5b")
	var old_paint := Color("#787c68")
	# Two fixed keepers and the pivot plate enter the existing stile/leaf.
	_slab(-.007,.011,.053,.085,-.013,.009,keeper)
	_slab(-.105,-.047,-.085,.037,-.016,.009,keeper)
	_slab(-.105,-.047,-.086,-.035,.007,.030,keeper)
	_slab(-.105,-.047,-.086,.029,.028,.035,Color("#625947"))
	_bar(stock)
	_peg(Vector3(.047,-.001,.026), .0085,.004,Color("#564735"))
	_peg(Vector3(-.085,-.046,.036),.0036,.002,Color("#433e38"))
	_peg(Vector3(.050,.064,.011),.0028,.002,Color("#5a4839"))
	# Thin islands of dull old paint follow the outside of the fixed plate.
	# One small, anchored curling edge exposes warm split wood underneath.
	_chip(Vector2(.028,.053),Vector2(.029,.019),old_paint,1.9)
	_chip(Vector2(.018,.070),Vector2(.017,.011),Color("#80816d"),2.1)
	_chip(Vector2(.041,.028),Vector2(.010,.009),Color("#666c5a"),4.3)
	var base := Vector3(.018,.043,.0100)
	_triangle(base+Vector3(-.012,.005,0),base+Vector3(.009,-.008,0),base+Vector3(.006,.009,0),Vector3.BACK,Color("#bda17a"))
	_flake()
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The kitchen lift latch by Toma’s sheepfold"
	mesh.add_blend_shape("LoosePaint")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	var blend := []
	blend.resize(Mesh.ARRAY_MAX)
	blend[Mesh.ARRAY_VERTEX]=moving
	var zero_normals := PackedVector3Array()
	zero_normals.resize(normals.size())
	blend[Mesh.ARRAY_NORMAL]=zero_normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[blend])
	var material := StandardMaterial3D.new()
	material.resource_name = "Worn wood, dry paint and hand rubbed pivot"
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .85
	mesh.surface_set_material(0,material)
	mesh.set_meta("paint_edge",FLAKE)
	mesh.set_meta("paint_lift",Vector3(0,.0007,.0036))
	mesh.set_meta("pivot",Vector3(.047,-.001,.029))
	var err := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_BUNDLE_RESOURCES|ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error("Could not bake Toma's kitchen latch: "+error_string(err))
	quit(err)

func _vertex(p: Vector3,n: Vector3,tint: Color,lift: Vector3) -> void:
	vertices.append(p)
	normals.append(n)
	uvs.append(Vector2(p.x*4.0+.55,p.y*6.1+.5))
	colors.append(tint)
	moving.append(lift)

func _triangle(a: Vector3,b: Vector3,c: Vector3,outward: Vector3,color: Color,d1:=Vector3.ZERO,d2:=Vector3.ZERO,d3:=Vector3.ZERO) -> void:
	var cross := (b-a).cross(c-a)
	if cross.length_squared() < 1e-20: return
	var n := cross.normalized()
	if n.dot(outward)<0.: n = -n
	_vertex(a,n,color,d1)
	if cross.dot(n)>0:
		_vertex(c,n,color,d3)
		_vertex(b,n,color,d2)
	else:
		_vertex(b,n,color,d2)
		_vertex(c,n,color,d3)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,col: Color) -> void:
	_triangle(a,b,c,n,col)
	_triangle(a,c,d,n,col)

func _slab(x0: float,y0: float,x1: float,y1: float,z0: float,z1: float,col: Color) -> void:
	var e := .002
	var loop := [Vector2(x0+e,y0),Vector2(x1-e,y0),Vector2(x1,y0+e),Vector2(x1,y1-e),Vector2(x1-e,y1),Vector2(x0+e,y1),Vector2(x0,y1-e),Vector2(x0,y0+e)]
	var mid := Vector3((x0+x1)*.5,(y0+y1)*.5,z1)
	for j in loop.size():
		var p: Vector2=loop[j]
		var q: Vector2=loop[(j+1)%loop.size()]
		var a:=Vector3(p.x,p.y,z1)
		var b:=Vector3(q.x,q.y,z1)
		var c:=Vector3(q.x,q.y,z0)
		var d:=Vector3(p.x,p.y,z0)
		_triangle(mid,a,b,Vector3.BACK,col)
		_quad(a,b,c,d,(a+b)*.5-mid,col.darkened(.10))
	for j in 4:
		var at:=lerpf(x0+.003,x1-.004,(j+.5)/4.)
		var start:=Vector3(at,y0+.004,z1+.00010)
		var end:=Vector3(at+.0006,y1-.005,z1+.00010)
		_triangle(start,end,end+Vector3.RIGHT*.00065,Vector3.BACK,col.darkened(.12))

func _bar(tint: Color) -> void:
	var rings: Array = []
	# The gripping end is thicker and polished smooth. The nose entering
	# the keeper remains square and is rubbed bright along its lower edge.
	for section: Vector3 in [Vector3(-.126,.008,.0077),Vector3(-.115,.010,.0095),Vector3(-.050,.011,.0105),Vector3(.010,.013,.012),Vector3(.054,.013,.012),Vector3(.081,.012,.014),Vector3(.091,.013,.0155),Vector3(.098,.006,.008)]:
		var ring: Array[Vector3] = []
		for i in 12:
			var t:=TAU*i/12.
			var y:=signf(cos(t))*pow(absf(cos(t)),.65)*section.y
			var z:=signf(sin(t))*pow(absf(sin(t)),.65)*section.z
			ring.append(Vector3(section.x,y-.001+section.x*.046,z+.015+.010*smoothstep(.054,.087,section.x)))
		rings.append(ring)
	for i in rings.size()-1:
		for j in 12:
			var k: int=(j+1)%12
			var a: Vector3=rings[i][j]
			var b: Vector3=rings[i+1][j]
			var c: Vector3=rings[i+1][k]
			var d: Vector3=rings[i][k]
			var color:=tint.lightened(.07*smoothstep(.038,.091,a.x)+.035*sin(j*2.47))
			var outward := Vector3(0,cos(TAU*(j+.5)/12.),sin(TAU*(j+.5)/12.))
			_quad(a,b,c,d,outward,color)
	for cap: int in [0,rings.size()-1]:
		var ring: Array=rings[cap]
		var center:= Vector3.ZERO
		for v: Vector3 in ring: center+=v
		center/=ring.size()
		for j in ring.size(): _triangle(center,ring[j],ring[(j+1)%ring.size()],Vector3.LEFT if cap==0 else Vector3.RIGHT,tint.darkened(.11))
	for chip in 4:
		var x:=float(chip)*.018-.064
		var y:=.0020+sin(chip*2.)*.003
		var z:=.0255+.00015*chip
		_triangle(Vector3(x,y,z),Vector3(x+.009,y+.0006,z+.0003),Vector3(x+.002,y+.0012,z+.0001),Vector3.BACK,tint.darkened(.18))

func _peg(at: Vector3,r: float,depth: float,tint: Color) -> void:
	for i in 16:
		var u:=TAU*i/16.
		var v:=TAU*(i+1)/16.
		var a:=Vector3(cos(u),sin(u),0.)*r
		var b:=Vector3(cos(v),sin(v),0.)*r
		var c:=at+a*.82+Vector3.BACK*depth
		var d:=at+b*.82+Vector3.BACK*depth
		_quad(at+a,at+b,d,c,(a+b).normalized()+Vector3.BACK*.25,tint)
		_triangle(at+Vector3.BACK*depth,c,d,Vector3.BACK,tint.lightened(.13))

func _chip(at: Vector2,size_: Vector2,col: Color,seed_: float) -> void:
	var center:=Vector3(at.x,at.y,.00960)
	for i in 16:
		var a:=TAU*i/16.
		var b:=TAU*(i+1)/16.
		var ra:=.81+.19*sin(a*3.+seed_)+.07*sin(a*5.+.4)
		var rb:=.81+.19*sin(b*3.+seed_)+.07*sin(b*5.+.4)
		var p:=center+Vector3(size_.x*cos(a)*ra,size_.y*sin(a)*ra,0)
		var q:=center+Vector3(size_.x*cos(b)*rb,size_.y*sin(b)*rb,0)
		_triangle(center,p,q,Vector3.BACK,col.lightened(.035*sin(a+seed_)))

func _flake() -> void:
	var buried:=Vector3(.023,.053,.0106)
	var right:=Vector3(.029,.047,.0108)
	var left:=Vector3(.014,.049,.0117)
	var rag:=Vector3(.013,.044,.0127)
	var lift:=Vector3(0,.0007,.0036)
	var chalk:=Color("#93937e")
	_triangle(buried,right,left,Vector3.BACK,chalk)
	_triangle(right,FLAKE,left,Vector3.BACK,chalk.lightened(.10),Vector3.ZERO,lift,Vector3.ZERO)
	_triangle(FLAKE,rag,left,Vector3.BACK,Color("#a7a385"),lift,lift*.63,Vector3.ZERO)
	_triangle(FLAKE,FLAKE+Vector3.DOWN*.0008,rag,Vector3.BACK,Color("#bba478"),lift,lift,lift*.63)
