extends SceneTree

## Cut two linen undersleeves on C04's actual forearms. Barycentric samples
## from that same mesh in Tor's three yew poses carry the fitted cloth.
const C04 := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const YEW := "res://assets/narrative_props/greyfen/tor_at_the_yew.res"
const OUT := "res://assets/narrative_props/greyfen/tors_clean_shirt_sleeves.res"
const SIDES := 44
var shells: Array[Dictionary] = []
var positions: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
var uvs := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var failed := false

func _initialize() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var tor := (load(actors[C04].path) as PackedScene).instantiate()
	var body := tor.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	var original := body.mesh as ArrayMesh
	var portrait := load(YEW) as ArrayMesh
	for i in original.get_surface_count():
		var name_ := original.surface_get_name(i)
		if not ("Regular_Male" in name_ or "Peasant" in name_): continue
		var j := portrait.surface_find_by_name(name_)
		if j<0: continue
		var source := original.surface_get_arrays(i)
		var base := portrait.surface_get_arrays(j)
		var blends := portrait.surface_get_blend_shape_arrays(j)
		var p: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = source[Mesh.ARRAY_INDEX]
		var shell := {"p":p,"verts":[base[Mesh.ARRAY_VERTEX],blends[0][Mesh.ARRAY_VERTEX],blends[1][Mesh.ARRAY_VERTEX]],
			"normals":[base[Mesh.ARRAY_NORMAL],blends[0][Mesh.ARRAY_NORMAL],blends[1][Mesh.ARRAY_NORMAL]],"tri":PackedInt32Array()}
		for k in range(0,faces.size(),3):
			var a := absf(p[faces[k]].x)
			var b := absf(p[faces[k+1]].x)
			var c := absf(p[faces[k+2]].x)
			if maxf(a,maxf(b,c))<.472 or minf(a,minf(b,c))>.696: continue
			shell.tri.append_array(faces.slice(k,k+3))
		if shell.tri.size()>0: shells.append(shell)
	for side: String in ["l","r"]:
		var pins := {}
		for i in body.skin.get_bind_count():
			pins[String(body.skin.get_bind_name(i))]=body.skin.get_bind_pose(i).affine_inverse().origin
		_sleeve(pins["lowerarm_"+side],pins["hand_"+side],1. if side=="l" else -1.)
	tor.free()
	if failed:
		quit(ERR_INVALID_DATA)
		return
	var mesh := ArrayMesh.new()
	mesh.resource_name="Tor’s clean linen shirtsleeves at the cemetery"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Feed")
	mesh.add_blend_shape("Ease")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_arrays(0),[_arrays(1),_arrays(2)])
	mesh.surface_set_name(0,"LaunderedShirt")
	mesh.surface_set_material(0,_linen())
	var bounds := mesh.get_aabb()
	for phase in [1,2]:
		for point in positions[phase]: bounds=bounds.expand(point)
	mesh.custom_aabb=bounds.grow(.001)
	var err := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Tailored Tor’s two clean sleeves on ",positions[0].size()," posed cloth points.")
	quit(err)

func _sample(center: Vector3, ray: Vector3, ease: float, u: float, v: float, light: float) -> void:
	var distance := -INF
	var pick: Dictionary
	var corners := Vector3i.ZERO
	var mix := Vector3.ZERO
	for shell: Dictionary in shells:
		var tri: PackedInt32Array = shell.tri
		var p: PackedVector3Array = shell.p
		for k in range(0,tri.size(),3):
			var i := Vector3i(tri[k],tri[k+1],tri[k+2])
			var a := p[i.x]
			var b := p[i.y]
			var c := p[i.z]
			if center.x<minf(a.x,minf(b.x,c.x)) or center.x>maxf(a.x,maxf(b.x,c.x)): continue
			var hit: Variant = Geometry3D.ray_intersects_triangle(center,ray,a,b,c)
			if hit==null: continue
			var depth := ray.dot(Vector3(hit)-center)
			if depth<=distance or depth>.14: continue
			distance=depth
			pick=shell
			corners=i
			mix=Geometry3D.get_triangle_barycentric_coords(hit,a,b,c)
	if pick.is_empty():
		if not failed: push_error("Tor's sleeve pattern missed his arm at %s along %s." % [center,ray])
		failed = true
		return
	for phase in 3:
		var pts: PackedVector3Array = pick.verts[phase]
		var norms: PackedVector3Array = pick.normals[phase]
		var surface := mix.x*pts[corners.x]+mix.y*pts[corners.y]+mix.z*pts[corners.z]
		var normal := (mix.x*norms[corners.x]+mix.y*norms[corners.y]+mix.z*norms[corners.z]).normalized()
		positions[phase].append(surface+normal*ease)
	uvs.append(Vector2(u,v))
	colors.append(Color(.77,.747,.663)*Color(light,light,light))

func _sleeve(elbow: Vector3, wrist: Vector3, side: float) -> void:
	var start := positions[0].size()
	# The first ring sits inside the existing short sleeve. The last four
	# rings turn the cuff edge back on itself above the smith's bare wrist.
	var cut := PackedFloat32Array([.27,.30,.34,.40,.47,.55,.63,.70,.76,.80,.83,.85,.86,.87,.89,.91,.94,.96,.957,.93])
	var stand := PackedFloat32Array([-.0018,-.0005,.0018,.004,.006,.008,.009,.009,.009,.008,.006,.004,.002,.005,.0055,.0048,.005,.006,.002,.0005])
	for row in cut.size():
		for col in SIDES+1:
			var angle := TAU*float(col)/SIDES
			var cloth := cut[row]
			var cuff := smoothstep(.77,.88,cloth)
			var ring := cloth + .011*sin(angle+.6*side)*cuff + (.008 if side<0. else 0.)*cuff
			var center := elbow.lerp(wrist,ring)
			var outward := Vector3(0.,cos(angle),sin(angle))
			var gathers := (1.-cuff)*smoothstep(.30,.69,cloth)*(.0028*cos(9.*angle+cloth*4.)+.0019*sin(6.*angle-cloth*7.))
			var stitch := row==14 and col%3!=0
			var light := .98+.025*cos(9.*angle+cloth*4.)*(1.-cuff)
			if stitch: light+=.026
			if row==12 or row==18: light*=.90
			_sample(center,outward,stand[row]+gathers,float(col)/SIDES*6.,cloth*3.,light)
			if row==0 or col==0: continue
			var d := start+row*(SIDES+1)+col
			var a := d-SIDES-2
			var b := a+1
			var c := d-1
			if side>0.: indices.append_array([a,c,d,a,d,b])
			else: indices.append_array([a,d,c,a,b,d])

func _arrays(phase: int) -> Array:
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	var p := positions[phase]
	var n := PackedVector3Array()
	n.resize(p.size())
	for k in range(0,indices.size(),3):
		var a := indices[k]
		var b := indices[k+1]
		var c := indices[k+2]
		var normal := (p[c]-p[a]).cross(p[b]-p[a])
		for i in [a,b,c]: n[i]+=normal
	for i in n.size(): n[i]=n[i].normalized()
	ar[Mesh.ARRAY_VERTEX]=p
	ar[Mesh.ARRAY_NORMAL]=n
	if phase==0:
		ar[Mesh.ARRAY_INDEX]=indices
		ar[Mesh.ARRAY_TEX_UV]=uvs
		ar[Mesh.ARRAY_COLOR]=colors
	return ar

func _linen() -> StandardMaterial3D:
	var image := Image.create(32,32,false,Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var warp := cos(x*PI*.5)
			var weft := cos(y*PI*.5)
			var top := warp if (x/4+y/4)%2==0 else weft
			var value := .966+.025*top+.008*weft
			image.set_pixel(x,y,Color(value,value,value))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture=texture
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.93
	mat.metallic_specular=.16
	return mat
