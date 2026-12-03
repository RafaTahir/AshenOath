extends SceneTree
## A split horn plate on the right ring digit, opposite the open clerk's palm.
## Derive the bed and its width from each cross section of the actual finger.
const ACTOR := "res://assets_external/characters_prepared/monsters/167225684a08f30a29e2ea17.scn"
const OUT := "res://assets/characters/wychwood_hunters/m01_split_ring_nail.res"
const LENGTH_STEPS := 18
const WIDTH_STEPS := 22
var triangles: Array[PackedVector3Array] = []
var surface := SurfaceTool.new()
var bind := -1

func _initialize() -> void:
	var actor := (load(ACTOR) as PackedScene).instantiate()
	var body := actor.find_child("M01_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	var error := _cut_plate(body)
	actor.free()
	if error != OK: push_error("Could not fit the split nail to the right ring finger: "+error_string(error))
	quit(error)

func _cut_plate(body: MeshInstance3D) -> int:
	if body == null or body.skin == null: return ERR_INVALID_DATA
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"ring_03_r": bind = i
	for i in body.mesh.get_surface_count():
		var material := body.mesh.surface_get_material(i)
		if material == null or material.resource_name != "M01_PeatSkin": continue
		var arrays := body.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for k in range(0, indices.size(), 3):
			var a := points[indices[k]]
			var b := points[indices[k+1]]
			var c := points[indices[k+2]]
			var mid := (a+b+c)/3.
			if mid.x < -.888 and mid.x > -.922 and mid.z > -.082 and mid.z < -.061:
				triangles.append(PackedVector3Array([a,b,c]))
	if bind < 0 or triangles.is_empty(): return ERR_INVALID_DATA
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for j in LENGTH_STEPS+1:
		var t := float(j)/LENGTH_STEPS
		var row := PackedVector3Array()
		var pigment := PackedColorArray()
		for i in WIDTH_STEPS+1:
			var u := 2.*float(i)/WIDTH_STEPS-1.
			# One part of the free edge has lifted. A V-shaped chip exposes
			# intact pad along the fracture, with a shorter outer shoulder.
			var split := maxf(0., 1.-absf(u-.23)/.40)
			var root_x := -.8940-.0029*u*u
			var tip_x := -.9152+.0030*u*u+.0012*maxf(u,0.)+.0052*split
			var x := lerpf(root_x, tip_x, t)
			var span := _width(x)
			if span.y <= span.x: return ERR_INVALID_DATA
			var z := lerpf(span.x,span.y,.5+u*(.34+.05*sin(PI*t)))
			var y := _bed(x,z)
			if y == -INF: return ERR_INVALID_DATA
			var lip := smoothstep(.56,.98,t)*maxf(0.,1.-absf(u-.59)/.48)
			var ridge := .5+.5*cos(PI*(u*7.3+.22*t))
			var crown := .00055+.00067*(1.-u*u)+.00015*ridge+.0022*lip
			row.append(Vector3(x,y+crown,z))
			var horn := Color("#625747").lerp(Color("#93866c"),.29+.24*ridge+.17*(1.-u*u))
			pigment.append(horn.lerp(Color("#c5b38d"),smoothstep(.92,.991,t)*(.58+.28*lip)))
		rows.append(row)
		colors.append(pigment)
	for j in LENGTH_STEPS:
		for i in WIDTH_STEPS:
			var a := rows[j][i]
			var b := rows[j+1][i]
			var c := rows[j+1][i+1]
			var d := rows[j][i+1]
			_tri(a,c,b,colors[j][i],colors[j+1][i+1],colors[j+1][i])
			_tri(a,d,c,colors[j][i],colors[j][i+1],colors[j+1][i+1])
	var rim := rows[LENGTH_STEPS]
	for i in WIDTH_STEPS:
		var a := rim[i]
		var b := rim[i+1]
		var bottom_a := Vector3(a.x,_bed(a.x,a.z)+.00012,a.z)
		var bottom_b := Vector3(b.x,_bed(b.x,b.z)+.00012,b.z)
		var edge := Color("#ac9875")
		var shadow := Color("#504836")
		_tri(a,b,bottom_b,edge,edge,shadow)
		_tri(a,bottom_b,bottom_a,edge,shadow,shadow)
	surface.generate_normals()
	surface.index()
	var mesh := surface.commit()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = .74
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,finish)
	mesh.resource_name = "Split horn over the ditch Ghoulkin’s right ring fingertip"
	var result := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if result == OK: print("Cooked ",OUT," ",FileAccess.get_file_as_bytes(OUT).size()," bytes")
	return result

func _width(x: float) -> Vector2:
	var span := Vector2(INF,-INF)
	for tri in triangles:
		for i in 3:
			var a := tri[i]
			var b := tri[(i+1)%3]
			if x < minf(a.x,b.x) or x > maxf(a.x,b.x) or is_equal_approx(a.x,b.x): continue
			var z := lerpf(a.z,b.z,(x-a.x)/(b.x-a.x))
			span = Vector2(minf(span.x,z),maxf(span.y,z))
	return span

func _bed(x: float, z: float) -> float:
	var top := -INF
	for tri in triangles:
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x,1.40,z),Vector3.DOWN,tri[0],tri[1],tri[2])
		if hit is Vector3: top = maxf(top,hit.y)
	return top

func _tri(a: Vector3,b: Vector3,c: Vector3,ca: Color,cb: Color,cc: Color) -> void:
	for corner in [[a,ca],[b,cb],[c,cc]]:
		surface.set_bones(PackedInt32Array([bind,0,0,0]))
		surface.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
		surface.set_color(corner[1])
		surface.add_vertex(corner[0])
