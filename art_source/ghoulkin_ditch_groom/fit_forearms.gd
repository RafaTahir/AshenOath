extends SceneTree

## The peat hide is the fitting last: each course is projected down into
## an actual M01 cross section, then inherits that triangle's blend.
const ACTOR := "res://assets_external/characters_prepared/monsters/167225684a08f30a29e2ea17.scn"
const OUTPUT := "res://assets/characters/wychwood_hunters/m01_forearm_nap.res"
const COURSES := [0., .26, .59, .84, 1.]
const WIDTHS := [.25, 1., .66, .35, 0.]
const CROSS_SECTION := [Vector2(-1.,0.),Vector2(-.12,.36),Vector2(1.,0.),Vector2(.08,-.32)]
var source: PackedVector3Array
var skin_normals: PackedVector3Array
var bone: PackedInt32Array
var weight: PackedFloat32Array
var stride: int
var faces: Array[Vector3i] = []
var random := RandomNumberGenerator.new()
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var bone_ids := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()
var distance_indices := PackedInt32Array()


func _initialize() -> void:
	var actor := (load(ACTOR) as PackedScene).instantiate()
	var body := actor.find_child("M01_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	var error := _groom(body) if body != null and body.skin != null else ERR_INVALID_DATA
	actor.free()
	if error != OK: push_error("Could not fit M01's forearm groom: " + error_string(error))
	quit(error)


func _groom(body: MeshInstance3D) -> int:
	var surface := -1
	for i in body.mesh.get_surface_count():
		var mat := body.mesh.surface_get_material(i)
		if mat != null and mat.resource_name == "M01_PeatSkin": surface=i; break
	if surface < 0: return ERR_INVALID_DATA
	var a := body.mesh.surface_get_arrays(surface)
	source=a[Mesh.ARRAY_VERTEX]
	skin_normals=a[Mesh.ARRAY_NORMAL]
	bone=a[Mesh.ARRAY_BONES]
	weight=a[Mesh.ARRAY_WEIGHTS]
	stride=int(bone.size()/source.size())
	var triangles: PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for i in range(0,triangles.size(),3):
		var tri := Vector3i(triangles[i],triangles[i+1],triangles[i+2])
		var mid := (source[tri.x]+source[tri.y]+source[tri.z])/3.
		if absf(mid.x)>.32 and absf(mid.x)<.80 and mid.y>1.20 and mid.y<1.48:
			faces.append(tri)
	random.seed=833956
	# The long, unbound left arm shows three broken, overlapping tracts.
	# The iron and cloth remain bare on the right. Its shorter patch faces
	# the elbow and stops before the first wrap at absolute x=.476.
	for side: int in [-1,1]:
		var rows := 5 if side==-1 else 13
		for row in rows:
			for tract in 3:
				if (row+tract*2)%7==3: continue
				var axial := float(row+random.randf_range(-.18,.18))/maxi(rows-1,1)
				var x := lerpf(.376,.423,axial) if side==-1 else lerpf(.401,.666,axial)
				var curl := .19*sin(7.*axial + .57*tract + side)
				var angle := [-1.52,-.42,.72][tract] as float
				angle += curl+random.randf_range(-.17,.17)
				var span := random.randf_range(.029,.047)
				if side < 0: span = minf(span,.461-x)
				var lift := random.randf_range(.009,.017)
				var turn := random.randf_range(-.20,.18)
				for tuft in 4:
					var spread := (tuft-1.5)/1.5
					var offset := .002*spread + random.randf_range(-.001,.001)
					var length := span*(1.-.25*absf(spread)+random.randf_range(-.04,.04))
					var width := random.randf_range(.00125,.0021) if tuft!=1 else .00265
					var root_angle := angle+spread*.043
					if not _strand(side,x+offset,root_angle,length,lift,turn+spread*.11,width,tuft==1):
						return ERR_INVALID_DATA
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_BONES]=bone_ids
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.012:distance_indices})
	var coarse := StandardMaterial3D.new()
	coarse.resource_name="Peat-dark coarse hair"
	coarse.vertex_color_use_as_albedo=true
	coarse.vertex_color_is_srgb=true
	coarse.roughness=.69
	coarse.specular_mode=BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mesh.surface_set_material(0,coarse)
	mesh.surface_set_name(0,"Broken charcoal nap")
	mesh.resource_name="Wychwood Ghoulkin's forearm nap"
	var err := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if err==OK:
		var file := FileAccess.open(OUTPUT,FileAccess.READ)
		print("M01 forearm groom: ",vertices.size()," fitted vertices, ",file.get_length()," bytes")
	return err


func _section(x: float, angle: float) -> Dictionary:
	# Centre from the native slice rather than the higher elbow/wrist
	# sockets. The last ray hit is on the outside of this irregular arm.
	var low := Vector2(INF,INF)
	var high := Vector2(-INF,-INF)
	var section: Array[Vector3i]=[]
	for tri in faces:
		if x < minf(source[tri.x].x,minf(source[tri.y].x,source[tri.z].x)) or x > maxf(source[tri.x].x,maxf(source[tri.y].x,source[tri.z].x)): continue
		section.append(tri)
		for k in 3:
			var a := source[tri[k]]
			var b := source[tri[(k+1)%3]]
			if (x-a.x)*(x-b.x)>0. or absf(a.x-b.x)<.000001: continue
			var p := a.lerp(b,(x-a.x)/(b.x-a.x))
			low=low.min(Vector2(p.y,p.z))
			high=high.max(Vector2(p.y,p.z))
	if section.is_empty(): return {}
	var outward := Vector3(0.,cos(angle),sin(angle))
	var centre := .5*(low+high)
	var origin := Vector3(x,centre.x,centre.y) + .23*outward
	var nearest := INF
	var target: Vector3
	var face := Vector3i(-1,-1,-1)
	for tri in section:
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin,-outward,source[tri.x],source[tri.y],source[tri.z])
		if hit is Vector3 and origin.distance_squared_to(hit)<nearest:
			nearest=origin.distance_squared_to(hit)
			target=hit
			face=tri
	if face.x<0: return {}
	var bary := Geometry3D.get_triangle_barycentric_coords(target,source[face.x],source[face.y],source[face.z])
	var binding := {}
	var normal := Vector3.ZERO
	for i in 3:
		normal += skin_normals[face[i]]*bary[i]
		for k in stride:
			var slot := face[i]*stride+k
			var w := maxf(0.,bary[i])*weight[slot]
			if w>.00001: binding[bone[slot]]=binding.get(bone[slot],0.)+w
	var ranked := binding.keys()
	ranked.sort_custom(func(l,r): return binding[l]>binding[r])
	var ids := PackedInt32Array([0,0,0,0])
	var values := PackedFloat32Array([0,0,0,0])
	var total := 0.
	for i in mini(ranked.size(),4):
		ids[i]=ranked[i]
		values[i]=binding[ids[i]]
		total+=values[i]
	for i in 4: values[i]/=total
	if normal.dot(outward)<0.: normal=-normal
	return {"point":target,"normal":normal.normalized(),"ids":ids,"weights":values}


func _strand(side: int, x: float, angle: float, length: float, lift: float, turn: float, width: float, dominant: bool) -> bool:
	var last := -1
	var charcoal := Color("#343730").lerp(Color("#5e5b4e"),random.randf_range(.1,.54))
	for row in COURSES.size():
		var t: float=COURSES[row]
		var contact := _section(side*(x+length*t),angle+turn*t*t)
		if contact.is_empty(): return false
		var n: Vector3=contact.normal
		var across := Vector3(side,0.,0.).cross(n).normalized()
		var rise := lift*(.58*sin(t*PI)+.83*t*t)-.0007*(1.-t)
		var centre: Vector3=contact.point+n*rise
		var start := vertices.size()
		var count := 1 if row==COURSES.size()-1 else CROSS_SECTION.size()
		for k in count:
			var profile: Vector2=CROSS_SECTION[k]
			var wn := (across*profile.x*.28+n*(1. if profile.y>=0. else -.7)).normalized()
			var tip_fade := t*.16+(.09 if k==1 else 0.)
			var color := charcoal.lerp(Color("#7b7869"),tip_fade)
			vertices.append(centre+(across*profile.x+n*profile.y)*width*WIDTHS[row])
			normals.append(n if count==1 else wn)
			colors.append(color)
			bone_ids.append_array(contact.ids)
			weights.append_array(contact.weights)
		if last>=0:
			for k in 4:
				var next := (k+1)%4
				if count==1:
					_face(last+k,last+next,start,dominant)
				else:
					_face(last+k,last+next,start+next,dominant)
					_face(last+k,start+next,start+k,dominant)
		last=start
	return true


func _face(a: int,b: int,c: int,dominant: bool) -> void:
	var reverse := (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).dot(normals[a]+normals[b]+normals[c])>0.
	var tri := PackedInt32Array([a,c,b] if reverse else [a,b,c])
	indices.append_array(tri)
	if dominant: distance_indices.append_array(tri)
