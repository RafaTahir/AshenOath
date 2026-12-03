extends SceneTree
## The close C12 crop and its three original plaited locks remain visible.
## Build ridges along the actual scalp and wind the binding around those locks.

const SOURCE := "nera|res://assets_external/design_pack_v1/humans/C12_Nera.glb"
const OUTPUT := "res://assets/characters/nera_drawn_back_hair.res"
const ORIGIN := Vector3(0, 1.684, -.016)
const SECTIONS := 27
const COLUMN := [-1., -.74, -.43, -.12, .16, .44, .72, 1.]
const CREST := [-.14, .37, .79, 1., .81, .68, .28, -.14]

var scalp: Array[PackedVector3Array] = []
var braid: Array[PackedVector3Array] = []
var rim := PackedFloat32Array()
var top_of_plait := Vector3.ZERO
var head_bind := -1
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var tex := PackedVector2Array()
var indices := PackedInt32Array()
var tie_point := Vector3.ZERO
var tie_normal := Vector3.ZERO
var mesh := ArrayMesh.new()

func _initialize() -> void:
	var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var source: Node = load(str(entries[SOURCE].path)).instantiate()
	var body := source.find_child("C12_MotionFittedAssembly",true,false) as MeshInstance3D
	if body != null and body.skin != null:
		var slot := (body.mesh as ArrayMesh).surface_find_by_name("Nera_C12_AuthoredClothesAtlas")
		if slot >= 0:
			for i in body.skin.get_bind_count():
				if body.skin.get_bind_name(i) == &"Head": head_bind = i
			if head_bind >= 0: _read(body.mesh.surface_get_arrays(slot))
	source.free()
	if scalp.is_empty() or braid.is_empty() or top_of_plait == Vector3.ZERO:
		push_error("Nera's fitted crop and the three original head-bound braid strands are required.")
		quit(1)
		return
	for j in 144:
		var a := j*TAU/144.
		var inside := .39
		var outside := 3.04
		for k in 12:
			var mid := (inside+outside)*.5
			if _hit(a,mid).is_finite(): inside = mid
			else: outside = mid
		rim.append(inside)
	# Two uneven banks draw away from a slightly off-centre part. There
	# is no second cap underneath them and no added length at the nape.
	_bank(-1,23,3.29)
	_bank(1,17,2.37)
	_surface("CombedFromHairline",_fibre())
	for row in [[-.83,.29],[-1.09,.22],[.95,.33],[1.22,.26],[-1.95,.14],[2.18,.14]]:
		_escape(float(row[0]),float(row[1]))
	_surface("UncaughtTempleHairs",_material("Soft loose black hair",.80))
	if not _bind_plait():
		push_error("Could not seat the cloth cord on Nera's actual plait.")
		quit(1)
		return
	_surface("WoundAtTheBraid",_material("Dark worn binding thread",.95))
	mesh.resource_name = "Nera’s hair drawn back to the crossing plait"
	mesh.set_meta("tie_point",tie_point)
	mesh.set_meta("tie_normal",tie_normal)
	mesh.set_meta("head_bind",head_bind)
	var saved := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if saved == OK: print("Cooked ",OUTPUT," on Head bind ",head_bind,"; NeraBraidTie ",tie_point)
	else: push_error(error_string(saved))
	quit(saved)

func _read(data: Array) -> void:
	var ps: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var stride := ws.size()/ps.size()
	var connected := {}
	var tris: Array[PackedVector3Array] = []
	var top := Vector3(0,-INF,0)
	for t in range(0,faces.size(),3):
		var tri := PackedVector3Array()
		for corner in 3:
			var id := faces[t+corner]
			var pt := ps[id].snappedf(.00001)
			if pt.y < 1.54: break
			var attached := 0.
			for j in stride:
				if bones[id*stride+j]==head_bind: attached += ws[id*stride+j]
			if attached < .999: break
			tri.append(pt)
		if tri.size() != 3: continue
		for j in 3:
			var v := tri[j]
			if not connected.has(v): connected[v]=[]
			connected[v].append(tri[(j+1)%3])
			connected[v].append(tri[(j+2)%3])
			if v.y > top.y: top=v
		tris.append(tri)
	var island := {}
	var pending: Array[Vector3] = [top]
	while not pending.is_empty():
		var p: Vector3 = pending.pop_back()
		if island.has(p): continue
		island[p]=true
		for neighbour: Vector3 in connected.get(p,[]):
			if not island.has(neighbour): pending.append(neighbour)
	var roots := {}
	for tri in tris:
		if island.has(tri[0]): scalp.append(tri)
		elif tri[0].x>.045 and tri[0].z<-.064:
			braid.append(tri)
			for v in tri:
				if v.y>1.677: roots[v]=true
	if not roots.is_empty():
		for p: Vector3 in roots: top_of_plait+=p
		top_of_plait/=float(roots.size())

func _dir(a:float, tilt:float) -> Vector3:
	return Vector3(sin(a)*sin(tilt),cos(tilt),cos(a)*sin(tilt))

func _hit(a:float, tilt:float) -> Vector3:
	var direction:=_dir(a,tilt)
	var radius:=0.
	for tri in scalp:
		var sample: Variant=Geometry3D.ray_intersects_triangle(ORIGIN,direction,tri[0],tri[1],tri[2])
		if sample!=null: radius=maxf(radius,(Vector3(sample)-ORIGIN).dot(direction))
	return ORIGIN+direction*radius if radius>.025 else Vector3.INF

func _border(a:float) -> float:
	var u:=fposmod(a,TAU)*rim.size()/TAU
	return lerpf(rim[floori(u)%rim.size()],rim[(floori(u)+1)%rim.size()],fmod(u,1.))

func _under(a:float, tilt:float) -> Vector3:
	var capped:=minf(tilt,_border(a)-.006)
	var point:=_hit(a,capped)
	# On the odd native jag at the hairline, pull a root onto the existing
	# hair. Never project a new dark lock down across an eyebrow or an ear.
	if not point.is_finite(): point=_hit(a,capped-.048)
	return point

func _bank(side:int, count:int, arc:float) -> void:
	var gather:=(top_of_plait-ORIGIN).normalized()
	var gather_angle:=atan2(gather.x,gather.z)
	if side<0: gather_angle-=TAU
	var gather_tilt:=acos(gather.y)
	for i in count:
		var seed:=.5+.5*sin(i*5.91+side)
		var starting:=.14+side*(i+.28+.19*seed)*arc/count
		var travel:=absf(gather_angle-starting)
		var crest:=exp(-pow(absf(wrapf(starting-.14,-PI,PI))/1.07,1.66))
		var path:=PackedVector3Array()
		var base:=_border(starting)-.012-.022*seed
		var finish:=.66+.30*seed
		var fanning:=float(side)*(.23+.06*seed)
		var plait_fraction:float=fmod((i+1)*.38197,1.)
		for j in SECTIONS:
			var t:=float(j)/(SECTIONS-1)*finish
			var turn:=smoothstep(0.,1.,t)
			var a:=lerpf(starting,gather_angle,turn)+fanning*sin(PI*t)*minf(travel,1.)
			# The foremost part of each bank rises over the crown. Those from
			# the far temple curve round the occiput into the same plait.
			var loft:=(1.46*crest+.09+(.09 if side<0 else 0.))*minf(1.,travel/.69)
			var tilt:=lerpf(base,gather_tilt+(plait_fraction-.5)*.16,turn)-loft*pow(maxf(0.,sin(PI*t)),.88)
			var pt:=_under(a,maxf(.028,tilt))
			if not pt.is_finite(): break
			path.append(pt)
		if path.size()!=SECTIONS: continue
		var breadth:=clampf(.0031+.0041*crest+.0025*minf(1.,travel),.0033,.010)
		var tone:=Color("#26231f").lerp(Color("#433b33"),.19+.51*seed)
		_lock(path,breadth*(.86+.28*seed),.0024+.0028*crest+.0009*seed,tone,seed)

func _lock(path:PackedVector3Array,width:float,lift:float,tone:Color,seed:float) -> void:
	var base:=verts.size()
	for i in path.size():
		var t:=float(i)/(path.size()-1)
		var tangent:=(path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var outer:=(path[i]-ORIGIN).slide(tangent).normalized()
		var across:=tangent.cross(outer).normalized()
		var swell:=.10+.90*pow(maxf(0.,sin(PI*pow(t,.78))),.67)
		var root:=lerpf(-.00065,.0004,smoothstep(0.,.19,t))-.00065*smoothstep(.80,1.,t)
		for k in COLUMN.size():
			var x:=float(COLUMN[k])
			var crest:=float(CREST[k])
			var point:=path[i]+across*x*width*swell+outer*(root+(crest*lift-.00065*x*x)*swell)
			var normal:=(outer+across*x*.83).normalized()
			var color:=tone.lerp(Color("#181715"),(.15+.26*absf(x))*(1.-maxf(0.,crest)))
			color=color.lerp(Color("#625348"),(.068 if k in [2,3,5] else .01)*swell)
			_vert(point,normal,color,Vector2(.5+x*.5+.12*seed,t+seed*.17))
		if i>0:
			for k in COLUMN.size()-1: _quad(base+(i-1)*COLUMN.size()+k,COLUMN.size())

func _escape(a:float,length:float) -> void:
	var path:=PackedVector3Array()
	var turn:=1. if a>0 else -1.
	for k in 10:
		var f:=k/9.
		var angle:=a+turn*length*f
		var tilt:=_border(angle)-.026-.142*f
		var p:=_under(angle,tilt)
		if not p.is_finite(): return
		path.append(p+(p-ORIGIN).normalized()*(.00055+.0036*pow(maxf(0.,sin(PI*f)),1.14)))
	var sizes:=PackedFloat32Array()
	for k in path.size(): sizes.append(.00016+.00044*sin(PI*(k+.15)/(path.size()+.15)))
	_tube(path,sizes,5,Color("#38322d"))

func _section(y:float) -> PackedVector2Array:
	var cross_section:=PackedVector2Array()
	for tri in braid:
		for k in 3:
			var a:=tri[k]
			var b:=tri[(k+1)%3]
			if (a.y<y)==(b.y<y): continue
			var pt:=a.lerp(b,(y-a.y)/(b.y-a.y))
			cross_section.append(Vector2(pt.x,pt.z))
	return Geometry2D.convex_hull(cross_section) if cross_section.size()>=3 else PackedVector2Array()

func _cord_point(y:float,angle:float) -> Vector3:
	var hull:=_section(y)
	if hull.size()<4: return Vector3.INF
	var center:=Vector2.ZERO
	for i in hull.size()-1: center+=hull[i]
	center/=hull.size()-1
	var out:=Vector2(cos(angle),sin(angle))
	for i in hull.size()-1:
		var hit:Variant=Geometry2D.segment_intersects_segment(center,center+out*.06,hull[i],hull[i+1])
		if hit!=null:
			var p:=Vector2(hit)+out*.0012
			return Vector3(p.x,y,p.y)
	return Vector3.INF

func _bind_plait() -> bool:
	var course:=PackedVector3Array()
	var radii:=PackedFloat32Array()
	for i in 93:
		var t:=i/92.
		var a:=TAU*2.65*t-.9
		var p:=_cord_point(1.560+(.0058*t)+.0006*sin(a+.24),a)
		if not p.is_finite(): return false
		course.append(p)
		radii.append(.00112)
	_tube(course,radii,7,Color("#504139"))
	var stitch:=PackedVector3Array()
	var thickness:=PackedFloat32Array()
	for k in 15:
		var f:=k/14.
		var a:=lerpf(-.78,-.16,f)
		var p:=_cord_point(1.560+.0052*f,a)
		if not p.is_finite(): return false
		var outward:=Vector3(cos(a),0,sin(a))
		p+=outward*(.0008+.0013*sin(PI*f))
		stitch.append(p)
		thickness.append(.00105-.00025*f)
		if k==8:
			tie_point=p+outward*.0011
			tie_normal=outward
	_tube(stitch,thickness,7,Color("#685449"))
	return true

func _tube(path:PackedVector3Array,sizes:PackedFloat32Array,sides:int,tone:Color) -> void:
	var base:=verts.size()
	var along:=(path[1]-path[0]).normalized()
	var across:=Vector3.UP.slide(along).normalized()
	if across.is_zero_approx(): across=Vector3.RIGHT.slide(along).normalized()
	for j in path.size():
		var tang:=(path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
		across=across.slide(tang).normalized()
		var other:=tang.cross(across)
		for k in sides+1:
			var a:=TAU*k/sides
			var normal:=(across*cos(a)+other*sin(a)).normalized()
			_vert(path[j]+normal*sizes[j],normal,tone,Vector2(float(k)/sides,float(j)/path.size()))
		if j>0:
			for k in sides: _quad(base+(j-1)*(sides+1)+k,sides+1)

func _quad(i:int, stride:int) -> void:
	for tri: PackedInt32Array in [PackedInt32Array([i,i+1,i+stride]),PackedInt32Array([i+1,i+stride+1,i+stride])]:
		var a:=tri[0]
		var b:=tri[1]
		var c:=tri[2]
		if (verts[b]-verts[a]).cross(verts[c]-verts[a]).dot(normals[b])>0.:
			indices.append_array(PackedInt32Array([a,c,b]))
		else: indices.append_array(tri)

func _vert(p:Vector3,n:Vector3,tone:Color,uv:Vector2) -> void:
	verts.append(p)
	normals.append(n)
	colors.append(tone)
	tex.append(uv)

func _surface(label:String,mat:Material) -> void:
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var bones:=PackedInt32Array()
	var weights:=PackedFloat32Array()
	bones.resize(verts.size()*4)
	weights.resize(verts.size()*4)
	for i in verts.size():
		bones[i*4]=head_bind
		weights[i*4]=1.
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=tex
	arrays[Mesh.ARRAY_INDEX]=indices
	arrays[Mesh.ARRAY_BONES]=bones
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var slot:=mesh.get_surface_count()-1
	mesh.surface_set_material(slot,mat)
	mesh.surface_set_name(slot,label)
	verts=PackedVector3Array()
	normals=PackedVector3Array()
	colors=PackedColorArray()
	tex=PackedVector2Array()
	indices=PackedInt32Array()

func _material(label:String,roughness:float) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.resource_name=label
	mat.roughness=roughness
	mat.metallic_specular=.29
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	return mat

func _fibre() -> StandardMaterial3D:
	var im:=Image.create_empty(160,160,false,Image.FORMAT_RGB8)
	for j in 160:
		for i in 160:
			var u:=i/160.
			var v:=j/160.
			var flow:=u+.014*sin(TAU*(v+u))+.006*cos(TAU*(2.*v-u))
			var thread:=pow(.5+.5*cos(TAU*flow*17.),3.)
			var high:=.5+.5*sin(TAU*(flow*41.+.14*cos(TAU*v)))
			var tone:=.81+.14*thread+.05*high
			im.set_pixel(i,j,Color(tone,tone*.995,tone*.98))
	im.generate_mipmaps()
	var fibre:=PortableCompressedTexture2D.new()
	fibre.set_keep_compressed_buffer(true)
	fibre.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var mat:=_material("Swept black crossing hair",.78)
	mat.albedo_texture=fibre
	return mat
