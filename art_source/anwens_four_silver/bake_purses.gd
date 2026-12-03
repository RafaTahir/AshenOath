extends SceneTree
## Native tabletop pieces for the first road contract. Dimensions are metres.
const BASE := "res://assets/narrative_props/greyfen/"
const MOUTHS := [Vector3(-.122,.043,-.026),Vector3(-.041,.046,-.036),Vector3(.043,.041,-.036),Vector3(.125,.044,-.021)]
const DYES := ["#766254","#8c745c","#6f7366","#886f58"]
var surfaces := {}
var palette := {}
var mesh := ArrayMesh.new()

func _initialize() -> void:
	for i in 4: _purse(i)
	_tag()
	_commit()
	mesh.set_meta("mouths",PackedVector3Array(MOUTHS))
	mesh.resource_name = "Four small purses on Anwen’s table"
	var err := ResourceSaver.save(mesh,BASE+"anwens_contract_bags.res",ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error(error_string(err))
		quit(err)
		return
	surfaces.clear()
	palette.clear()
	mesh=ArrayMesh.new()
	_coin()
	_commit()
	mesh.resource_name = "One worn struck silver"
	mesh.set_meta("radius",.0107)
	mesh.set_meta("half_thickness",.0009)
	err = ResourceSaver.save(mesh,BASE+"anwens_contract_silver.res",ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
	quit(err)

func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, tint: Color) -> void:
	if not surfaces.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[key]=tool
		var finish := StandardMaterial3D.new()
		finish.resource_name=key
		finish.vertex_color_use_as_albedo=true
		finish.vertex_color_is_srgb=true
		finish.roughness=.91
		if key=="Silver" or key=="Struck relief":
			finish.metallic=.73
			finish.roughness=.43 if key=="Silver" else .53
		palette[key]=finish
	var s: SurfaceTool=surfaces[key]
	var n: Vector3=(b-a).cross(c-a).normalized()
	if n.is_zero_approx(): return
	var vertices=[a,c,b]
	if n.dot(outward)<0.:
		vertices=[a,b,c]
		n=-n
	for p: Vector3 in vertices:
		s.set_color(tint)
		s.set_normal(n)
		s.add_vertex(p)

func _quad(k: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,cl: Color) -> void:
	_tri(k,a,b,c,n,cl)
	_tri(k,a,c,d,n,cl)

func _thread(k: String,a: Vector3,b: Vector3,r: float,c: Color) -> void:
	var axis: Vector3=(b-a).normalized()
	if axis.is_zero_approx(): return
	var side:=axis.cross(Vector3.UP)
	if side.length_squared()<.01: side=axis.cross(Vector3.RIGHT)
	side=side.normalized()
	var up:=axis.cross(side).normalized()
	for j in 5:
		var t:=TAU*j/5.
		var e:=TAU*(j+1)/5.
		var p: Vector3=(cos(t)*side+sin(t)*up)*r
		var n: Vector3=(cos(e)*side+sin(e)*up)*r
		_quad(k,a+p,a+n,b+n,b+p,p+n,c)

func _bag(i: int,h: float,a: float,inner: bool=false) -> Vector3:
	var mouth: Vector3=MOUTHS[i]
	var heights: Array=[0.,.07,.34,.74,.90,1.]
	var radii: Array=[.016,.034,.037,.033,.026,.027]
	var r:=float(radii.back())
	for j in range(1,heights.size()):
		if h<=float(heights[j]):
			r=lerpf(float(radii[j-1]),float(radii[j]),inverse_lerp(heights[j-1],heights[j],h))
			break
	var pleat:=cos((7+i%2)*a+.5*i+.72*h)+.24*cos(3.*a+i)
	r+=.00275*h*pleat-(.0016 if inner else 0.)
	return Vector3(mouth.x+r*cos(a),mouth.y*h+.0012*h*pleat,mouth.z+r*.81*sin(a))

func _purse(i: int) -> void:
	var color:=Color(DYES[i])
	var count:=36
	var rings: Array=[0.,.07,.34,.74,.90,1.]
	for j in count:
		var a:=TAU*j/count
		var b:=TAU*(j+1)/count
		var out:=Vector3(cos(a),0,sin(a))
		var hcolor:=color.darkened(.085*(.5+.5*cos((7.+i%2)*a+i*.5)))
		for ring in range(1,rings.size()):
			var h: float=rings[ring-1]
			var t: float=rings[ring]
			_quad("Bag cloth",_bag(i,h,a),_bag(i,h,b),_bag(i,t,b),_bag(i,t,a),out,hcolor.lightened(.016*ring))
			_quad("Bag cloth",_bag(i,h,a,true),_bag(i,h,b,true),_bag(i,t,b,true),_bag(i,t,a,true),-out,hcolor.darkened(.33))
		_quad("Bag cloth",_bag(i,1.,a),_bag(i,1.,b),_bag(i,1.,b,true),_bag(i,1.,a,true),Vector3.UP,color.lightened(.18))
		var inside: Vector3=MOUTHS[i]
		inside.y=.002
		_tri("Bag cloth",inside,_bag(i,.07,a,true),_bag(i,.07,b,true),Vector3.UP,color.darkened(.45))
		_thread("Cord",_bag(i,.86,a)+out*.0007,_bag(i,.86,b)+Vector3(cos(b),0,sin(b))*.0007,.00072,Color("#8d7c5f"))
	var knot:=_bag(i,.86,1.9)
	var end:=knot+Vector3(-.012,-.022,.013)
	_thread("Cord",knot,end,.00082,Color("#a29072"))
	_thread("Cord",end,end+Vector3(-.014,-.009,.009),.00068,Color("#9e8a68"))

func _tag() -> void:
	# Most of the writing is folded underneath. Only fragments of unevenly
	# spaced pen exercises show along the crease, with no decipherable word.
	var p:=_bag(2,.77,1.20)
	var along:=Vector3(.026,.001,-.005)
	var down:=Vector3(.002,-.025,.009)
	var face:=along.cross(down).normalized()
	if face.z<0: face=-face
	_quad("Tag",p,p+along,p+along+down,p+down,face,Color("#bcae88"))
	var fold:=p+down*.71
	_quad("Tag",fold,fold+along,fold+along+Vector3(0,-.004,.004),fold+Vector3(0,-.004,.004),Vector3.BACK,Color("#b2a380"))
	for j in 6:
		var start:=p+along*(.13+.12*j)+down*(.29+.036*sin(j*2.4))+face*.00028
		var top:=start+Vector3(.0007,.0017+.0006*cos(j),0)
		_thread("Ink",start,top,.00023,Color("#62533e"))
		if j%3!=1: _thread("Ink",start,start+Vector3(.0013,.001,.00015),.0002,Color("#62533e"))

func _coin() -> void:
	var count:=42
	var r:=.0107
	for j in count:
		var a:=TAU*j/count
		var b:=TAU*(j+1)/count
		var p:=Vector3(cos(a),0,sin(a))*(r*(1.+.019*cos(3*a)+.013*sin(5*a)))
		var n:=Vector3(cos(b),0,sin(b))*(r*(1.+.019*cos(3*b)+.013*sin(5*b)))
		var top:=Vector3.UP*.0009
		var tone:=Color("#a9aba2").lightened(.068*(.5+.5*cos(4*a)))
		_quad("Silver",p+top,n+top,n-top,p-top,p+n,tone.darkened(.18))
		for sign_y: float in [-1.,1.]:
			var side:=Vector3.UP*sign_y
			var height:=top*sign_y
			_tri("Silver",height,p+height,n+height,side,tone)
			var offset:=Vector3(.00033,.00010*sign_y,-.00019)
			if j%9!=3:
				_thread("Struck relief",p*.77+height+offset,n*.77+height+offset,.00019,tone.lightened(.12))
	var crest:=Vector3(.0005,.0010,-.00028)
	for direction: Vector3 in [Vector3(.0042,0,.0007), Vector3(-.0007,0,.0036)]:
		_thread("Struck relief",crest-direction,crest+direction,.00029,Color("#b7b6a9"))

func _commit() -> void:
	for key: String in surfaces:
		var tool: SurfaceTool=surfaces[key]
		tool.index()
		tool.commit(mesh)
		var slot:=mesh.get_surface_count()-1
		mesh.surface_set_name(slot,key)
		mesh.surface_set_material(slot,palette[key])
