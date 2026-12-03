extends SceneTree
## The inspection has the third iron ring. Only Senn's rod has its two
## still-threaded rings. All geometry and surface work is built in metres.

const FOLDER := "res://assets/narrative_props/bandit_road/"
const STOOL_TOP := .407
const BOWL_AT := Vector3(-.073,STOOL_TOP,-.014)
const IRON := Color("#69665b")
const RUB := Color("#a39a85")
const SCALE := Color("#423c35")
const WOOD := Color("#78674f")
var pen: SurfaceTool
var grain: StandardMaterial3D
var iron: StandardMaterial3D
var clay: StandardMaterial3D
var dust: StandardMaterial3D
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	rng.seed=190468
	grain=_finish("Handled timber, open summer grain",.84)
	grain.albedo_texture=_grain()
	iron=_finish("Hammered iron, worn through the scale",.55,.70)
	clay=_finish("Smoke-grey slipped crock, chipped body",.74)
	dust=_finish("Dust and stone at the west post",.96)
	var rod:=ArrayMesh.new()
	rod.resource_name="Senn’s short command rod with two sounding rings"
	_begin()
	_rod()
	_seal(rod,"Handle",grain)
	_begin()
	for item in [[.76,.183,.0196,.0225,.00265,.35],[-1.05,.191,.0184,.0211,.00240,1.64]]:
		var a:=float(item[0])
		var h:=float(item[1])
		var radial:=Vector3(sin(a),0,cos(a))
		var tangent:=Vector3(cos(a),0,-sin(a))
		var top:=radial*.027+Vector3.UP*h
		var center:=top-Vector3.UP*float(item[3])
		_forged_ring(center,tangent,Vector3.UP,float(item[2]),float(item[3]),float(item[4]),float(item[5]))
		_keeper(radial,h,false)
	_keeper(Vector3(-.12,0,.993).normalized(),.206,true)
	_seal(rod,"Two suspended rings and one open wire",iron)
	var loose:=ArrayMesh.new()
	loose.resource_name="The third narrow iron ring"
	_begin()
	_forged_ring(Vector3.UP*.0039,Vector3(.999,.024,0).normalized(),Vector3(0,-.014,1).normalized(),.0217,.024,.00278,2.60)
	_seal(loose,"Third ring and rubbed wire seat",iron)
	var station:=ArrayMesh.new()
	station.resource_name="West post stool, overturned washing bowl and roadside dust"
	_begin()
	_stool()
	_seal(station,"Stool boards, pegged legs and stretcher",grain)
	_begin()
	_bowl()
	_seal(station,"Overturned chipped bowl",clay)
	_begin()
	_ground()
	_seal(station,"Dust at the near stool leg",dust)
	var err:=ResourceSaver.save(rod,FOLDER+"senn_command_rod.res",ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: err=ResourceSaver.save(loose,FOLDER+"senn_loose_ring.res",ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: err=ResourceSaver.save(station,FOLDER+"senn_west_post.res",ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Cooked west-post stool, loose third ring, and separate two-ring command rod.")
	else: push_error(error_string(err))
	quit(err)

func _begin() -> void:
	pen=SurfaceTool.new()
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)

func _seal(mesh:ArrayMesh,label:String,material:Material) -> void:
	pen.index()
	pen.generate_tangents()
	pen.commit(mesh)
	var slot:=mesh.get_surface_count()-1
	mesh.surface_set_name(slot,label)
	mesh.surface_set_material(slot,material)

func _finish(label:String,rough:float,metal:=0.) -> StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.resource_name=label
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.roughness=rough
	material.metallic=metal
	material.metallic_specular=.34
	return material

func _grain() -> PortableCompressedTexture2D:
	var image:=Image.create_empty(192,256,false,Image.FORMAT_RGB8)
	for y in 256:
		for x in 192:
			var u:=x/192.
			var v:=y/256.
			var sweep:=u + .011*sin(TAU*(v+2.*u)) + .005*sin(TAU*(v*3.-u))
			var annual:=pow(.5+.5*cos(TAU*sweep*14.),5.)
			var pores:=.5+.5*cos(TAU*(sweep*56.+v*.4+.09*sin(TAU*v*4.)))
			var light:=.88-.067*annual-.045*pores+rng.randf_range(-.027,.027)
			image.set_pixel(x,y,Color(light,light*.987,light*.966))
	image.generate_mipmaps()
	var texture:=PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture

func _v(p:Vector3,n:Vector3,c:Color,uv:=Vector2.ZERO) -> Dictionary:
	return {"p":p,"n":n.normalized(),"c":c,"uv":uv}

func _tri(a:Dictionary,b:Dictionary,c:Dictionary) -> void:
	var normal:Vector3=(b.p-a.p).cross(c.p-a.p)
	if normal.length_squared()<.000000000000000000000001: return
	var order:=[a,b,c] if normal.dot(a.n+b.n+c.n)<0. else [a,c,b]
	for v:Dictionary in order:
		pen.set_normal(v.n)
		pen.set_color(v.c)
		pen.set_uv(v.uv)
		pen.add_vertex(v.p)

func _quad(a:Dictionary,b:Dictionary,c:Dictionary,d:Dictionary) -> void:
	_tri(a,b,c)
	_tri(a,c,d)

func _ring_rows(previous:Array,row:Array) -> void:
	if previous.is_empty(): return
	for j in row.size()-1: _quad(previous[j],previous[j+1],row[j+1],row[j])

func _rod() -> void:
	var levels:=[[ -.109,.008],[-.106,.0108],[-.091,.012],[-.061,.0123],[-.034,.0120],[.006,.01135],[.043,.01165],[.064,.0121],[.093,.0124],[.134,.0128],[.167,.0131],[.177,.0137],[.182,.0127],[.188,.0130],[.194,.0127],[.201,.0134],[.211,.0133],[.218,.0125],[.220,.0107]]
	var before: Array=[]
	for i in levels.size():
		var y:=float(levels[i][0])
		var radius:=float(levels[i][1])
		var wear:=exp(-pow((y-.004)/.064,2.))
		var row: Array=[]
		for j in 29:
			var a:=TAU*j/28.
			var r:=radius*(1.+.029*cos(3.*a+.36)+.017*sin(7.*a+y*7.))
			var n:=Vector3(cos(a),0,sin(a))
			var p:=Vector3(n.x*r,y,n.z*r*.97)
			var tint:=Color("#73573b").lerp(Color("#a58159"),wear*(.36+.17*cos(a-.55)))
			if y>.164: tint=tint.lerp(Color("#494238"),.21+.14*cos(a*3.))
			row.append(_v(p,n+Vector3.UP*(.3 if i==levels.size()-1 else 0.),tint,Vector2(j/28.,(y+.11)*4.3)))
		_ring_rows(before,row)
		if i==0 or i==levels.size()-1:
			var n:=Vector3.UP if i>0 else Vector3.DOWN
			var color:=Color("#a18460") if i>0 else Color("#816a50")
			var ctr:=_v(Vector3(0,y,0),n,color,Vector2(.4,.4))
			for j in 28:
				var p:Vector3=row[j].p
				var q:Vector3=row[j+1].p
				_tri(ctr,_v(p,n,color,Vector2(p.x,p.z)*19.),_v(q,n,color.darkened(.035),Vector2(q.x,q.z)*19.))
		before=row

func _forged_ring(c:Vector3,axis1:Vector3,axis2:Vector3,rx:float,ry:float,wire:float,seed:float) -> void:
	var plane:=axis1.cross(axis2).normalized()
	var prev:Array=[]
	for k in 73:
		var a:=TAU*k/72.
		# The forge weld flattens and widens one short section of the oval.
		var lap:=exp(-pow(wrapf(a-seed,-PI,PI)/.27,2.))
		var shape:=1.+.041*cos(3.*a+.64*seed)+.021*sin(5.*a+seed)-lap*.028
		var center:=c+shape*(axis1*rx*cos(a)+axis2*ry*sin(a))+plane*.00053*sin(3.*a+seed)
		var outside:=(axis1*cos(a)/rx+axis2*sin(a)/ry).normalized()
		var row:Array=[]
		for j in 11:
			var u:=TAU*j/10.
			var scar:=.5+.5*cos(4.*a+.33*sin(7.*a+seed))
			var shade:=IRON.lerp(SCALE,.28+scar*.30)
			var polished:=exp(-pow(wrapf(a-PI*.5,-PI,PI)/.36,2.))*maxf(0.,-cos(u))
			shade=shade.lerp(RUB,.12*.5*(1.+cos(u-.73))+.53*polished+.12*lap)
			var p:=center+wire*(outside*cos(u)*(1.+.31*lap)+plane*sin(u)*(.86-.29*lap))*(1.+.035*sin(7.*a+seed))
			var n:=(outside*cos(u)*.94+plane*sin(u)*1.10).normalized()
			row.append(_v(p,n,shade,Vector2(k/72.,j/10.)))
		_ring_rows(prev,row)
		prev=row

func _tube(points:PackedVector3Array,radius:float,color:Color,sides:=8) -> void:
	if points.size()<2: return
	var t0:=(points[1]-points[0]).normalized()
	var across:=Vector3.UP.slide(t0).normalized()
	if across.length_squared()<.1: across=Vector3.RIGHT.slide(t0).normalized()
	var last:Array=[]
	for i in points.size():
		var t:=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		across=across.slide(t).normalized()
		var other:=t.cross(across)
		var row:Array=[]
		for j in sides+1:
			var a:=TAU*j/sides
			var n:=across*cos(a)+other*sin(a)
			row.append(_v(points[i]+radius*n,n,color.lerp(RUB,.08*maxf(0.,cos(a))),Vector2(j/float(sides),i/float(points.size()))))
		_ring_rows(last,row)
		if i==0 or i==points.size()-1:
			var dir:=t if i>0 else -t
			var center:=_v(points[i],dir,RUB)
			for j in sides: _tri(center,_v(row[j].p,dir,RUB),_v(row[j+1].p,dir,RUB))
		last=row

func _keeper(radial:Vector3,height:float,open:bool) -> void:
	var tang:=Vector3(radial.z,0,-radial.x)
	var p:=PackedVector3Array()
	for i in 39:
		var t:=i/38.
		var a:=(t-1.)*TAU*1.34
		p.append((radial*cos(a)+tang*sin(a))*.014+Vector3.UP*(height-.0049+.002*t))
	var h:=Vector3.UP*height
	p.append(h+radial*.0185-Vector3.UP*.0035)
	p.append(h+radial*.0248-Vector3.UP*.0074)
	if open:
		p.append(h+radial*.0315-Vector3.UP*.0075+tang*.003)
		p.append(h+radial*.0358-Vector3.UP*.0040+tang*.0052)
	else:
		p.append(h+radial*.0327-Vector3.UP*.0048)
		p.append(h+radial*.0341+Vector3.UP*.0005)
		p.append(h+radial*.0312+Vector3.UP*.0054)
		p.append(h+radial*.0241+Vector3.UP*.0062)
		p.append(h+radial*.0181+Vector3.UP*.0032)
		p.append(h+radial*.013+tang*.002)
	_tube(p,.00126,SCALE.lerp(IRON,.46))
	if open:
		# The short other end is sprung back against the turns on the wood.
		_tube(PackedVector3Array([h+radial*.014+tang*.003,h+radial*.0183+tang*.0022+Vector3.UP*.0044,h+radial*.0201+tang*.0064+Vector3.UP*.0066]),.00126,IRON)

func _beam(a:Vector3,b:Vector3,rx:float,rz:float,paint:Color,flare:=1.) -> void:
	var up:=a.direction_to(b)
	var right:=Vector3.RIGHT.slide(up).normalized()
	if right.is_zero_approx(): right=Vector3.FORWARD.slide(up).normalized()
	var back:=right.cross(up).normalized()
	var profile:=[Vector2(-.70,-1),Vector2(.76,-1),Vector2(1,-.68),Vector2(1,.73),Vector2(.71,1),Vector2(-.78,1),Vector2(-1,.68),Vector2(-1,-.73)]
	var previous:Array=[]
	for i in 4:
		var t:float=[0.,.035,.958,1.][i]
		var scale_:float=lerpf(flare,1.,t)*(.94 if i in [0,3] else 1.)
		var row:Array=[]
		for j in profile.size()+1:
			var q:Vector2=profile[j%profile.size()]
			var dir:=(right*q.x+back*q.y).normalized()
			var point:=a.lerp(b,t)+(right*rx*q.x+back*rz*q.y)*scale_
			row.append(_v(point,dir,paint.lerp(WOOD,.16*t),Vector2(j/8.,t*2.3)))
		_ring_rows(previous,row)
		if i in [0,3]:
			var out:=up if i==3 else -up
			for j in 8: _tri(_v(a.lerp(b,t),out,paint),_v(row[j].p,out,paint),_v(row[j+1].p,out,paint))
		previous=row

func _stool() -> void:
	var rim:=[Vector2(-.22,-.116),Vector2(-.184,-.132),Vector2(.172,-.132),Vector2(.208,-.122),Vector2(.226,-.094),Vector2(.221,.084),Vector2(.204,.115),Vector2(.162,.129),Vector2(-.150,.130),Vector2(-.214,.118),Vector2(-.225,.091)]
	var rings:Array=[]
	for i in 4:
		var y:float=[STOOL_TOP-.036,STOOL_TOP-.032,STOOL_TOP-.003,STOOL_TOP][i]
		var shrink:float=[.982,1.,1.,.978][i]
		var row:Array=[]
		for j in rim.size()+1:
			var p:Vector2=rim[j%rim.size()]*shrink
			var point:=Vector3(p.x,y,p.y)
			var n:=Vector3(p.x,0,p.y).normalized()
			row.append(_v(point,n,WOOD.darkened(.07+.05*(j%2)),Vector2(p.y*5.,p.x*3.)))
		_ring_rows(rings,row)
		if i in [0,3]:
			var up:=Vector3.UP if i==3 else Vector3.DOWN
			for j in rim.size():
				var p:Vector3=row[j].p
				var q:Vector3=row[j+1].p
				_tri(_v(Vector3(0,y,0),up,WOOD,Vector2(.35,.35)),_v(p,up,WOOD.lightened(.04),Vector2(p.z*3.0+.35,p.x*3.0+.35)),_v(q,up,WOOD,Vector2(q.z*3.0+.35,q.x*3.0+.35)))
		rings=row
	for entry in [[-.16,-.081],[-.16,.081],[.16,-.081],[.16,.081]]:
		var x:=float(entry[0])
		var z:=float(entry[1])
		_beam(Vector3(x*1.28,.001,z*1.42),Vector3(x,STOOL_TOP-.029,z),.019,.022,Color("#736048"),.74)
		_beam(Vector3(x,STOOL_TOP-.012,z),Vector3(x,STOOL_TOP+.0007,z),.0083,.0063,Color("#9c8362"))
	for x in [-.188,.188]: _beam(Vector3(x,.160,-.098),Vector3(x,.160,.098),.012,.013,Color("#685844"))
	_beam(Vector3(-.188,.161,0),Vector3(.188,.161,0),.013,.011,Color("#7a6652"))
	# Two shallow impacts in the near right edge expose lighter end grain.
	for j in 2:
		var px:=.129+.022*j
		var a:=_v(Vector3(px,.405,.127),Vector3.UP,Color("#b19774"))
		var b:=_v(Vector3(px+.009,.405,.124),Vector3.UP,Color("#968168"))
		var c:=_v(Vector3(px+.004,STOOL_TOP+.00025,.113),Vector3.UP,Color("#645641"))
		_tri(a,b,c)

func _bowl() -> void:
	var profile:=[Vector2(.093,.0007),Vector2(.094,.005),Vector2(.089,.009),Vector2(.083,.019),Vector2(.071,.037),Vector2(.058,.053),Vector2(.041,.064),Vector2(.034,.066),Vector2(.032,.071),Vector2(.025,.071),Vector2(.024,.067),Vector2(.004,.067)]
	var previous:Array=[]
	for i in profile.size():
		var q:Vector2=profile[i]
		var deriv:Vector2=profile[mini(i+1,profile.size()-1)]-Vector2(profile[maxi(i-1,0)])
		var row:Array=[]
		for j in 83:
			var a:=TAU*j/82.
			var radial:=Vector3(cos(a),0,sin(a))
			var chip:=maxf(0.,1.-absf(wrapf(a-.81,-PI,PI))/.143)
			var near_rim:=1.-smoothstep(.001,.019,q.y)
			var y:=q.y+.011*chip*near_rim
			var radius:=q.x-.005*chip*near_rim+.00062*sin(3.*a+.17)
			var color:=Color("#807e73").lerp(Color("#ab8969"),chip*near_rim)
			if i in [0,1,8,9]: color=color.lightened(.10)
			var normal:=(radial*deriv.y-Vector3.UP*deriv.x).normalized()
			row.append(_v(BOWL_AT+radial*radius+Vector3.UP*y,normal,color,Vector2(j/82.,i/10.)))
		_ring_rows(previous,row)
		if i==profile.size()-1:
			for j in 82: _tri(_v(BOWL_AT+Vector3.UP*q.y,Vector3.UP,Color("#89877b")),_v(row[j].p,Vector3.UP,Color("#89877b")),_v(row[j+1].p,Vector3.UP,Color("#89877b")))
		previous=row

func _ground() -> void:
	# Loose sandy grit around the ring. No solid, differently coloured disc
	# covers the real Bandit Road terrain underneath it.
	for i in 52:
		var a:=rng.randf()*TAU
		var spread:=sqrt(rng.randf())
		var center:=Vector3(.203+cos(a)*.098*spread,.0003,.195+sin(a)*.071*spread)
		if Vector2(center.x-.211,center.z-.205).length()<.031: continue
		var radius:=rng.randf_range(.0016,.0057)
		var top:=center+Vector3(radius*.11,radius*.50,-radius*.19)
		var color:=Color("#6a5d4d").lerp(Color("#9c8b74"),rng.randf())
		for k in 5:
			var a1:=TAU*k/5.+a
			var a2:=TAU*(k+1)/5.+a
			var v:=center+Vector3(cos(a1)*radius,0,sin(a1)*radius*.77)
			var w:=center+Vector3(cos(a2)*radius,0,sin(a2)*radius*.77)
			var n:=(w-v).cross(top-v).normalized()
			if n.y<0: n=-n
			_tri(_v(v,n,color),_v(w,n,color.darkened(.07)),_v(top,n,color.lightened(.05)))
