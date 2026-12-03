extends SceneTree

## Flour caught at the right-hand edge of the olive collar on the real C03 blouse.
const MIRA := "mira_herbalist|res://assets_external/design_pack_v1/humans/C03_Mira_Fen.glb"
const OUT := "res://assets/characters/mira_collar_flour.res"
const ALONG := 58
const ACROSS := 16
var cloth: Array
var faces: Array[Vector3i] = []
var dust := SurfaceTool.new()
var grains := SurfaceTool.new()
var random := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var patch_pin := {}

func _initialize() -> void:
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var cast: Node = load(str(book[MIRA].path)).instantiate()
	var donor := cast.find_child("C03_MotionFittedAssembly",true,false) as MeshInstance3D
	# Godot imports the second Peasant material as .001 on this donor.
	for i in donor.mesh.get_surface_count():
		if donor.mesh.surface_get_name(i) == "Mira_Fen_MI_Peasant.001":
			cloth = donor.mesh.surface_get_arrays(i)
			break
	if cloth.is_empty():
		push_error("Could not find Mira's blouse on the C03 figure.")
		print("Native surfaces: ",Array(range(donor.mesh.get_surface_count())).map(func(i): return donor.mesh.surface_get_name(i)))
		cast.free()
		quit(1)
		return
	cast.free()
	var original: PackedVector3Array = cloth[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = cloth[Mesh.ARRAY_INDEX]
	for i in range(0,indices.size(),3):
		var tri := Vector3i(indices[i],indices[i+1],indices[i+2])
		var lo := original[tri.x].min(original[tri.y]).min(original[tri.z])
		var hi := original[tri.x].max(original[tri.y]).max(original[tri.z])
		if lo.x < -.021 and hi.x > -.124 and lo.y < 1.505 and hi.y > 1.413 and hi.z > -.016: faces.append(tri)
	random.seed = 17631
	noise.seed = 181
	noise.frequency = 1.
	dust.begin(Mesh.PRIMITIVE_TRIANGLES)
	grains.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[Dictionary] = []
	for i in ALONG+1:
		for j in ACROSS+1:
			var u := float(i)/ALONG
			var v := float(j)/ACROSS
			var sample := _sample(u,v)
			if sample.is_empty():
				push_error("Flour left the sewn collar at "+str(Vector2(u,v)))
				quit(1)
				return
			grid.append(sample)
			if i == 32 and j == 8: patch_pin = sample
	for i in ALONG:
		for j in ACROSS:
			var a := i*(ACROSS+1)+j
			var b := a+ACROSS+1
			for k: int in [a,b,b+1,a,b+1,a+1]:
				var spot := grid[k]
				_vertex(dust,spot,spot.p,spot.n,spot.color)
	for i in 125:
		var sample := _sample(random.randf_range(.055,.925), random.randf_range(.16,.86))
		if float(sample.color.a) > .21: _grain(sample)
	var mesh := ArrayMesh.new()
	for layer: SurfaceTool in [dust,grains]:
		layer.index()
		layer.commit(mesh)
	for i in mesh.get_surface_count():
		var material := StandardMaterial3D.new()
		material.resource_name = "Flour in the weave" if i == 0 else "Small flour grains"
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		if i == 0: material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = .97
		material.metallic_specular = .13
		mesh.surface_set_material(i,material)
	mesh.resource_name = "Flour at Mira's collar seam"
	mesh.set_meta("flour_pin",{"point":patch_pin.p,"bones":patch_pin.b,"weights":patch_pin.w})
	var err := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Cut Mira's collar flour on her blouse at ",patch_pin.p,", ",error_string(err))
	quit(err)

func _seam(u: float) -> Vector2:
	# The green fabric meets the darker binding in a shallow arc at the neck.
	return Vector2(lerpf(-.097,-.042,u),1.436+.042*sin(u*1.58))

func _sample(u: float,v: float) -> Dictionary:
	var seam := _seam(u)
	var direction := (_seam(u+.001)-_seam(u-.001)).normalized()
	var at := seam + Vector2(-direction.y,direction.x)*(.018*(v-.5))
	var pos: PackedVector3Array = cloth[Mesh.ARRAY_VERTEX]
	var best := Vector3i(-1,-1,-1)
	var bar := Vector3.ZERO
	var front := -INF
	for tri: Vector3i in faces:
		var a := pos[tri.x]
		var b := pos[tri.y]-a
		var c := pos[tri.z]-a
		var ab := Vector2(b.x,b.y)
		var ac := Vector2(c.x,c.y)
		var det := ab.cross(ac)
		if absf(det)<.0000000001: continue
		var q := at-Vector2(a.x,a.y)
		var s := q.cross(ac)/det
		var t := ab.cross(q)/det
		if minf(minf(s,t),1.-s-t)<-.00001: continue
		var z := a.z+b.z*s+c.z*t
		if z>front:
			front = z
			bar = Vector3(1.-s-t,s,t)
			best = tri
	if best.x < 0: return {}
	var source_n: PackedVector3Array = cloth[Mesh.ARRAY_NORMAL]
	var binds: PackedInt32Array = cloth[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = cloth[Mesh.ARRAY_WEIGHTS]
	var slots := weights.size()/pos.size()
	var n := Vector3.ZERO
	var influences := {}
	for i in 3:
		n += bar[i]*source_n[best[i]]
		for j in slots:
			var index := best[i]*slots+j
			var w := bar[i]*weights[index]
			if w>0.: influences[binds[index]] = influences.get(binds[index],0.)+w
	n = n.normalized()
	var ordered := influences.keys()
	ordered.sort_custom(func(a,b): return influences[a]>influences[b])
	var bb := PackedInt32Array([0,0,0,0])
	var ww := PackedFloat32Array([0.,0.,0.,0.])
	var total := 0.
	for i in mini(4,ordered.size()):
		bb[i] = ordered[i]
		ww[i] = influences[ordered[i]]
		total += ww[i]
	for i in 4: ww[i] /= total
	var wiggle := .08*sin(u*10.) + .06*noise.get_noise_2d(u*14.,2.)
	var drift := exp(-pow((v-.45-wiggle)/.24,2.))*(.71+.25*cos(u*13.-.7))
	var fade := smoothstep(0.,.16,u)*(1.-smoothstep(.82,1.,u))*smoothstep(0.,.17,v)*(1.-smoothstep(.84,1.,v))
	var tooth := noise.get_noise_2d(u*72.,v*22.)
	var patchiness := noise.get_noise_2d(u*21.,v*6.)
	var color := Color("#bbad91").lerp(Color("#ede4c9"),clampf(.55+tooth*.60,0.,1.))
	color.a = clampf(fade*drift*(.62+.54*patchiness+.38*tooth),0.,.78)
	return {"p":Vector3(at.x,at.y,front)+.00024*n,"n":n,"b":bb,"w":ww,"color":color}

func _vertex(tool: SurfaceTool,s: Dictionary,p: Vector3,n: Vector3,color: Color) -> void:
	tool.set_color(color)
	tool.set_normal(n)
	tool.set_bones(s.b)
	tool.set_weights(s.w)
	tool.add_vertex(p)

func _grain(s: Dictionary) -> void:
	var n: Vector3 = s.n
	var p: Vector3 = s.p
	var across := n.cross(Vector3.RIGHT).normalized()
	var along := n.cross(across).normalized()
	var size := random.randf_range(.00032,.00077)
	var top := p+n*size*.39
	var color := Color("#d7cbae").lerp(Color("#f0e6c9"),random.randf())
	for i in 5:
		var a := TAU*i/5.
		var b := TAU*(i+1)/5.
		_vertex(grains,s,top,n,color)
		_vertex(grains,s,p+size*(across*cos(b)+along*.69*sin(b)),n,color)
		_vertex(grains,s,p+size*(across*cos(a)+along*.69*sin(a)),n,color)
