extends SceneTree
## Bake the folded neck cloth into the existing shawl mend. Run on the
## original actor_c01 pack and give the output .res path after --.
const SOURCE := "res://assets_external/characters_prepared/opening/anwen_shawl_mend.res"
const N := 64
const PROFILE := [
	# fall, ease, colour. Fold breaks follow the same diagonal as the selvedge.
	[-0.04,-0.011,"292739"],[0.0,0.001,"69667e"],[0.04,0.004,"b19b74"],
	[0.065,0.004,"b19b74"],[0.085,0.004,"534e68"],[0.22,0.010,"666178"],
	[0.31,0.004,"37384e"],[0.34,0.001,"262b3c"],[0.39,0.007,"57596d"],
	[0.54,0.011,"414b63"],[0.64,0.005,"30374b"],[0.69,0.002,"242a39"],
	[0.75,0.008,"4f5871"],[0.90,0.009,"36445d"],[0.92,0.009,"998363"],
	[0.936,0.009,"998363"],[0.95,0.008,"2b364b"],[1.0,0.005,"293245"],
	[1.03,-0.010,"202939"],[1.18,-0.040,"202939"]
]

func _initialize() -> void:
	var destination: String = OS.get_cmdline_user_args()[0]
	var mend := load(SOURCE) as ArrayMesh
	assert(mend.get_surface_count() == 1)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in PROFILE.size():
		var ring: Array = PROFILE[j]
		var t := float(ring[0])
		for i in N:
			var a := TAU*i/N
			var x := sin(a)
			var z := cos(a)
			var rise := 1.542 - 0.028*z + 0.009*x + 0.004*cos(a*3)
			var fall := 1.425 - 0.002*z - 0.009*x + 0.053*x*x
			var y := lerpf(rise,fall,t) + 0.005*sin(a*3+9*t)*sin(PI*t)
			var relief := 0.007*sin(PI*t) + float(ring[1]) + 0.0015*sin(7*a+4*t)
			var width := 0.056 + relief + 0.079*pow(maxf(t,0.0),1.75)
			var depth := 0.065 + relief + (0.060 if z >= 0.0 else 0.053)*pow(maxf(t,0.0),1.45)
			var neck := 0.77*smoothstep(1.442,1.54,y)
			var light := 0.82+0.042*sin(19*a+2*t)+0.055*cos(a*4-2*t)
			var color := Color(str(ring[2]))*light
			color.a = 1
			cloth.set_color(color)
			cloth.set_bones(PackedInt32Array([53,4,0,0]))
			cloth.set_weights(PackedFloat32Array([neck,1.0-neck,0,0]))
			cloth.add_vertex(Vector3(x*width, y, z*depth - 0.008 + 0.013*t))
			if j == 0: continue
			var k := (j-1)*N+i
			var l := (j-1)*N+(i+1)%N
			for id: int in [k,l,k+N,l,l+N,k+N]: cloth.add_index(id)
	cloth.generate_normals()
	var wool := StandardMaterial3D.new()
	wool.resource_name = "Greyfen slate wool with narrow flax selvedges"
	wool.vertex_color_use_as_albedo = true
	wool.vertex_color_is_srgb = true
	wool.roughness = 0.96
	wool.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.set_material(wool)
	cloth.commit(mend)
	mend.surface_set_name(1,"Folded wool")
	var result := ResourceSaver.save(mend,destination,ResourceSaver.FLAG_COMPRESS)
	quit(result)
