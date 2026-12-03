extends SceneTree
## A common crow for the verge. Metres, +Z along the bill, feet at y=0.
## The primaries, throat hackles and two beak halves are actual geometry.
const OUT := "res://assets/characters/wychwood_hunters/roadside_crow.scn"
const ROCK := "res://assets_external/environment/forest/RockPath_Round_Small_1.obj"
const STONE_CENTER := Vector2(2.5, -6.5 + .8660254*3.7)
var bird := Node3D.new()
var skin := StandardMaterial3D.new()
var gloss := StandardMaterial3D.new()
var count := 0
var st := SurfaceTool.new()

func _initialize() -> void:
	bird.name = "TheRoadsideCrow"
	skin.resource_name = "Charcoal coverts with a rain-blue cast"
	skin.vertex_color_use_as_albedo = true
	skin.roughness = .73
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	gloss = skin.duplicate() as StandardMaterial3D
	gloss.resource_name = "Horn, eye and the tight burnished vanes"
	gloss.roughness = .40
	var body := _pivot(bird,"Body",Vector3(0,.110,0))
	_start()
	# Transverse sections from the root of the tail up through the chest.
	_sections([Vector4(-.124,.040,.032,.027),Vector4(-.081,.047,.054,.044),Vector4(-.011,.061,.067,.060),Vector4(.044,.075,.065,.067),Vector4(.084,.101,.047,.048),Vector4(.098,.120,.030,.030)],Color("#38404a"),22)
	for j in 7:
		var x := (j-3)*.010
		var t := absf(float(j-3))*.003
		_feather(Vector3(x,.050,-.065),Vector3(x*1.78,.018+t,-.259+t),.0145,Vector3.UP,Color("#383e4c").lightened(t))
	_finish(body,"OverlappingTailAndBreast",skin)
	for side in [-1.,1.]:
		var wing := _pivot(body,"WingR" if side<0. else "WingL",Vector3(side*.046,.104,.048))
		_start()
		# Folded shoulder, layered secondaries and a recognizable row of
		# long narrow primaries. Swinging the shoulder also opens the tail gap.
		var n := Vector3(side*.80,.35,.03).normalized()
		var center := Vector3(side*.010,-.006,-.035)
		_oval(center,Vector3(.018,.042,.079),Color("#333b48"),14,7)
		for j in 8:
			var f := j/7.
			var start := Vector3(side*(.004+.008*f),.010-.046*f,-.014-.017*f)
			var end := Vector3(side*(.005+.041*f),-.011-.059*f,-.244+.103*f)
			_feather(start,end,.014-.003*f,n,Color("#364051").lerp(Color("#424749"),f))
		for j in 7:
			var f := j/6.
			_feather(Vector3(side*.018,.028-.041*f,.010-.019*f),Vector3(side*(.020+.024*f),.005-.064*f,-.147+.048*f),.015,n,Color("#3b424a").lerp(Color("#47494a"),f*.35))
		for j in 5:
			var f := j/4.
			_feather(Vector3(side*.016,.030-.029*f,.018),Vector3(side*(.027+.016*f),.012-.054*f,-.074+.027*f),.015,n,Color("#404752"))
		_finish(wing,"FoldedFlightFeathers",skin)
	var neck := _pivot(body,"Head",Vector3(0,.111,.068))
	_start()
	_sections([Vector4(-.045,.014,.031,.034),Vector4(-.021,.032,.048,.047),Vector4(.009,.047,.052,.053),Vector4(.043,.050,.049,.048),Vector4(.070,.042,.038,.036),Vector4(.081,.033,.022,.023)],Color("#353940"),20)
	# Fine nape ends sit over the actual shoulders. The cheek is plain
	# and the forehead continues down into the stout corvid culmen.
	for side in [-1.,1.]:
		for i in 6:
			var f := i/5.
			_feather(Vector3(side*(.023+.018*f),.053-.022*f,-.008),Vector3(side*(.025+.022*f),-.027-.015*f,-.053+.041*f),.008,Vector3(side,.2,-.3).normalized(),Color("#3c4145"))
	_finish(neck,"BrowAndNape",skin)
	_start()
	for side in [-1.,1.]:
		_oval(Vector3(side*.0462,.056,.043),Vector3(.0058,.0074,.0070),Color("#302e2c"),13,6)
		_oval(Vector3(side*.0500,.0566,.0446),Vector3(.0032,.0053,.0048),Color("#17191e"),12,6)
		_oval(Vector3(side*.0522,.0583,.0458),Vector3(.0010,.0014,.0012),Color("#9c9f99"),8,4)
	_beak(true)
	_finish(neck,"EyesAndUpperBill",gloss)
	var mandible := _pivot(neck,"LowerBill",Vector3(0,.028,.063))
	_start()
	_beak(false)
	_finish(mandible,"LowerMandible",gloss)
	var throat := _pivot(neck,"Throat",Vector3(0,.008,.045))
	_start()
	_oval(Vector3(0,.010,.005),Vector3(.031,.028,.028),Color("#393e43"),14,6)
	for j in 7:
		var x := (j-3)*.007
		_feather(Vector3(x,.019,.021),Vector3(x*1.11,-.033+.0017*abs(j-3),.013),.0065,Vector3.FORWARD*-1.,Color("#414649"))
	_finish(throat,"LooseThroatFeathers",skin)
	var feet := _pivot(bird,"Feet",Vector3.ZERO)
	_start()
	for side in [-1.,1.]:
		var toe := Vector3(.032*side,.006,.016)
		_tube([Vector3(.032*side,.118,.010),Vector3(.036*side,.063,-.002),toe],[.0062,.0049,.0058],Color("#494a46"),9)
		for d in 4:
			var offset: Vector3 = [Vector3(-.024,0,.036),Vector3(0,0,.046),Vector3(.022,0,.036),Vector3(.002,0,-.032)][d]
			var end := toe+offset
			var mid := toe+offset*.54+Vector3.UP*.002
			_tube([toe,mid,end,end+offset*.12-Vector3.UP*.003],[.0037,.0027,.0019,.0006],Color("#4f504c"),7)
			_tube([end,end+offset*.14-Vector3.UP*.001,end+offset*.22-Vector3.UP*.0038],[.002,.0012,.00015],Color("#393a37"),6)
	_finish(feet,"FourToedPerchingFeet",gloss)
	bird.set_meta("eye",Vector3(.051,.277,.111))
	bird.set_meta("bill_tip",Vector3(0,.244,.230))
	bird.set_meta("feet_outside",Vector2(.060,.074))
	# Fit the feet to the retained rock here, away from the frame that
	# first reveals the crow. The zone supplies its own stone instance's
	# actual transform; the saved landmark is in original rock space.
	var rock := load(ROCK) as ArrayMesh
	var bounds := rock.get_aabb()
	var angle := TAU / 6.
	var basis := Basis(Vector3.UP,angle+.37).scaled(Vector3(.92,.40,.73) / bounds.size.max(Vector3.ONE*.01))
	var offset := bounds.position+Vector3(bounds.size.x*.5,0.,bounds.size.z*.5)
	var model := Transform3D(basis,Vector3(STONE_CENTER.x,.065,STONE_CENTER.y)-basis*offset)
	var perch := _stone_seat(model*rock.get_faces())
	if not perch.origin.is_finite():
		push_error("Both crow feet require a supported face on the existing clearing stone."); quit(1); return
	bird.set_meta("perch",model.affine_inverse()*perch)
	var scene := PackedScene.new()
	var err := scene.pack(bird)
	if err==OK: err=ResourceSaver.save(scene,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Cooked ",OUT," (",FileAccess.get_size(OUT)," bytes), ",count," native triangles. Feet meet the clearing stone at ",perch.origin)
	else: push_error(error_string(err))
	bird.free()
	quit(err)

func _start() -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _finish(parent: Node3D, label: String, material: StandardMaterial3D) -> void:
	st.set_material(material)
	st.index()
	var part := MeshInstance3D.new()
	part.name=label
	part.mesh=st.commit()
	parent.add_child(part); part.owner=bird

func _pivot(parent:Node3D,label:String,p:Vector3) -> Node3D:
	var n:=Node3D.new()
	n.name=label
	n.position=p
	parent.add_child(n); n.owner=bird
	return n

func _face(a:Vector3,b:Vector3,c:Vector3,out:Vector3,col:Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx(): return
	if n.dot(out)<0.: var q:=b; b=c; c=q; n=-n
	st.set_color(col.srgb_to_linear())
	st.set_normal(n)
	for p:Vector3 in [a,b,c]: st.add_vertex(p)
	count+=1

func _sections(rows:Array,col:Color,sides:int) -> void:
	var previous:=PackedVector3Array()
	for j in rows.size():
		var ring:=PackedVector3Array()
		var r:Vector4=rows[j]
		for i in sides:
			var a:=TAU*i/sides
			ring.append(Vector3(cos(a)*r.z,r.y+sin(a)*r.w,r.x))
		if j>0:
			for i in sides:
				var k:=(i+1)%sides
				var angle:=TAU*(i+.5)/sides
				var out:=Vector3(cos(angle),sin(angle),0.)
				var shade:=col.lightened(.047*maxf(0.,sin(angle))+.007*cos(angle*3.0))
				_face(previous[i],previous[k],ring[k],out,shade)
				_face(previous[i],ring[k],ring[i],out,shade)
		if j in [0,rows.size()-1]:
			for i in sides: _face(Vector3(0,r.y,r.x),ring[i],ring[(i+1)%sides],Vector3.FORWARD if j==0 else Vector3.BACK,col)
		previous=ring

func _oval(center:Vector3,r:Vector3,col:Color,sides:int,rows:int) -> void:
	var prev:=PackedVector3Array()
	for j in rows+1:
		var a:=PI*j/rows
		var ring:=PackedVector3Array()
		for i in sides:
			var b:=TAU*i/sides
			ring.append(center+r*Vector3(sin(a)*cos(b),cos(a),sin(a)*sin(b)))
		if j:
			for i in sides:
				var k:=(i+1)%sides
				var outward:=(ring[i]+prev[k])*.5-center
				if j>1: _face(prev[i],prev[k],ring[k],outward,col)
				if j<rows: _face(prev[i],ring[k],ring[i],outward,col)
		prev=ring

func _feather(start:Vector3,tip:Vector3,width:float,normal:Vector3,col:Color) -> void:
	var spine:=start.direction_to(tip)
	var across:=spine.cross(normal).normalized()
	var up:=across.cross(spine).normalized()
	var prev:=PackedVector3Array()
	for j in 6:
		var t:=j/5.
		var center:=start.lerp(tip,t)+up*(width*.29*sin(t*PI))
		var w:=width*pow(maxf(.007,sin(PI*pow(t,.76))),.62)
		var ring:=PackedVector3Array([center-across*w*.83,center+up*w*.17,center+across*w])
		if j:
			for i in 2:
				var tone:=col.lightened(.021 if i==1 else .002)
				_face(prev[i],prev[i+1],ring[i+1],up,tone)
				_face(prev[i],ring[i+1],ring[i],up,tone)
		prev=ring

func _beak(upper:bool) -> void:
	var prev:=PackedVector3Array()
	for j in 7:
		var f:=j/6.
		var z:=.067+.095*f
		var w:=.024*pow(maxf(.009,1.-f),.70)
		var seam:=.029-.007*f-.007*f*f
		var thickness:=(.019 if upper else -.009)*pow(maxf(.006,1.-f),.66)
		var line:=PackedVector3Array()
		for i in 9:
			var a:=PI*i/8.
			var p:=Vector3(cos(a)*w,seam+sin(a)*thickness,z)
			if not upper: p-=Vector3(0,.028,.063); p.y-=.001
			line.append(p)
		if j:
			for i in 8:
				var outward:=Vector3(cos(PI*(i+.5)/8.),sin(PI*(i+.5)/8.)*(1. if upper else -1.),.14).normalized()
				var hue:=Color("#353b40").lightened(.065*maxf(0.,outward.y))
				_face(prev[i],prev[i+1],line[i+1],outward,hue)
				_face(prev[i],line[i+1],line[i],outward,hue)
			var inside:=Vector3.DOWN if upper else Vector3.UP
			_face(prev[0],prev[8],line[8],inside,Color("#342b2c"))
			_face(prev[0],line[8],line[0],inside,Color("#342b2c"))
		prev=line

func _tube(points:Array,radii:Array,col:Color,sides:int) -> void:
	var previous:=PackedVector3Array()
	for j in points.size():
		var axis:=Vector3(points[maxi(0,j-1)]).direction_to(points[mini(j+1,points.size()-1)])
		var x:=axis.cross(Vector3.UP).normalized()
		if x.is_zero_approx(): x=Vector3.RIGHT
		var y:=axis.cross(x).normalized()
		var ring:=PackedVector3Array()
		for i in sides:
			var angle:=TAU*i/sides
			ring.append(Vector3(points[j])+(x*cos(angle)+y*sin(angle))*float(radii[j]))
		if j:
			for i in sides:
				var k:=(i+1)%sides
				var out:=ring[i]-Vector3(points[j])
				_face(previous[i],previous[k],ring[k],out,col)
				_face(previous[i],ring[k],ring[i],out,col)
		previous=ring

static func _stone_seat(vertices: PackedVector3Array) -> Transform3D:
	var invalid := Transform3D(Basis.IDENTITY,Vector3.INF)
	var triangles := vertices
	if triangles.is_empty(): return invalid
	var best := INF
	var result := invalid
	for ix in range(-6,7):
		for iz in range(-6,7):
			var at := STONE_CENTER+Vector2(ix,iz)*.035
			var center := _top(triangles,at)
			if not center.is_finite(): continue
			var left := _top(triangles,at+Vector2(-.043,0.))
			var right := _top(triangles,at+Vector2(.043,0.))
			var back := _top(triangles,at+Vector2(0.,-.050))
			var front := _top(triangles,at+Vector2(0.,.050))
			if not left.is_finite() or not right.is_finite() or not back.is_finite() or not front.is_finite(): continue
			var plane := (front-back).cross(right-left).normalized()
			if plane.y<.9: continue
			var out := Vector3(-.84,0.,.48).slide(plane).normalized()
			var axis := Basis(plane.cross(out).normalized(),plane,out)
			var score := 0.
			for x in [-.053,.053]:
				for z in [-.022,.061]:
					var foot := center + axis*Vector3(x,0.,z)
					var stone := _top(triangles,Vector2(foot.x,foot.z))
					if not stone.is_finite(): score=INF; break
					score=maxf(score,absf(stone.y-foot.y))
			if score>.012: continue
			score += (1.-plane.y)*.025 - center.y*.02
			if score<best:
				best=score
				result=Transform3D(axis,center)
	return result

static func _top(vertices:PackedVector3Array,point:Vector2) -> Vector3:
	var highest := -INF
	for i in range(0,vertices.size(),3):
		var a:=vertices[i]
		var ab:=vertices[i+1]-a
		var ac:=vertices[i+2]-a
		var u:=Vector2(ab.x,ab.z)
		var v:=Vector2(ac.x,ac.z)
		var q:=point-Vector2(a.x,a.z)
		var area:=u.cross(v)
		if absf(area)<.00000001: continue
		var b:=q.cross(v)/area
		var c:=u.cross(q)/area
		if b>=0. and c>=0. and b+c<=1.: highest=maxf(highest,a.y+b*ab.y+c*ac.y)
	return Vector3(point.x,highest,point.y)
