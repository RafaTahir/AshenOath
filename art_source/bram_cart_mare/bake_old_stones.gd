extends SceneTree
## The road before the wreck. The actual Wychwood trees frame the carter's mare.
const TREE := "res://assets_external/environment/prepared/forest_tree_TwistedTree_2.res"
const OUT := "res://assets/narrative_props/prologue/mare_wychwood_setting.scn"
var scene := Node3D.new()
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	rng.seed = 60203
	scene.name = "RuttedShoulder"
	var original := load(TREE) as ArrayMesh
	if original == null:
		quit(1)
		return
	var tree := ArrayMesh.new()
	for i in original.get_surface_count():
		tree.add_surface_from_arrays(original.surface_get_primitive_type(i), original.surface_get_arrays(i))
		var material := original.surface_get_material(i)
		if material != null: tree.surface_set_material(i, material.duplicate(true))
	for spec: Vector4 in [Vector4(-3.5,-1.7,.39,.18),Vector4(-5.0,2.3,.44,2.8),
			Vector4(-7.5,-2.3,.37,1.32),Vector4(-4.4,-6.0,.46,-1.4),Vector4(1.3,-6.6,.38,.68)]:
		var trunk := _place(tree,"WychwoodTree")
		trunk.scale = Vector3.ONE*spec.z
		trunk.rotation.y = spec.w
		trunk.position = Vector3(spec.x,-.09,spec.y)
	_road()
	_carter_click()
	var rock := SphereMesh.new()
	rock.radial_segments=9
	rock.rings=4
	var granite := StandardMaterial3D.new()
	granite.albedo_color=Color("#656b60")
	granite.roughness=.96
	rock.material=granite
	for spec: Vector3 in [Vector3(-2.45,-1.6,.49),Vector3(-2.65,1.5,.66),Vector3(-3.65,.08,.51)]:
		var stone := _place(rock,"VergeStone")
		stone.position = Vector3(spec.x,.012,spec.y)
		stone.rotation.y = rng.randf_range(-2.,2.)
		stone.scale = spec.z*Vector3(1.27,.72,.88)
	var packed := PackedScene.new()
	var result := packed.pack(scene)
	if result == OK: result=ResourceSaver.save(packed,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	scene.free()
	print("Baked Bram’s road before rain: ",error_string(result))
	quit(result)

func _place(mesh: Mesh, label: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name=label
	item.mesh=mesh
	scene.add_child(item,true)
	item.owner=scene
	return item

func _road() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.roughness=.87
	s.set_material(m)
	const WIDTH := 67
	const LENGTH := 61
	for iz in LENGTH:
		for ix in WIDTH:
			var x := (ix-37)*.18
			var z := (iz-30)*.24
			var centre := sin(z*.58)*.064+cos(z*.22)*.08
			var rut := exp(-pow((absf(x-centre)-.81)/.11,2.))
			var verge := smoothstep(1.25,2.5,absf(x-centre))
			var grit := rng.randf_range(-.014,.014)
			var y := -.026-rut*.046+verge*(.09+.06*sin(z*1.23+x*.83))+grit
			var earth := Color("#554a3b").lerp(Color("#6a6950"),verge).darkened(rut*.20+grit*2.)
			s.set_color(earth)
			s.add_vertex(Vector3(x,y,z))
	for iz in LENGTH-1:
		for ix in WIDTH-1:
			var i := iz*WIDTH+ix
			for index: int in [i,i+1,i+WIDTH,i+1,i+WIDTH+1,i+WIDTH]: s.add_index(index)
	s.generate_normals()
	_place(s.commit(),"WheelRuts")

func _carter_click() -> void:
	# A small palate release followed by the short, damped resonance of
	# the mouth. Keep this dry so its attack can be timed to both ears.
	const RATE := 24000
	var wave := AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=RATE
	var pcm := PackedByteArray()
	pcm.resize(2100*2)
	var previous := 0.
	for i in 2100:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.,1.)
		var opening := (noise-previous)*.29*exp(-t*640.)
		var cavity := sin(TAU*(1620.*t-1070.*t*t))*.40*exp(-t*160.)
		var lip := sin(TAU*760.*t)*.17*exp(-t*99.)
		var sample_value := (opening+cavity+lip)*minf(1.,t*4600.)
		pcm.encode_s16(i*2,roundi(sample_value*24900.))
		previous=noise
	wave.data=pcm
	var click := AudioStreamPlayer.new()
	click.name="TongueClick"
	click.stream=wave
	click.volume_db=-10.
	scene.add_child(click)
	click.owner=scene
