extends SceneTree

const OUT := "res://assets/narrative_props/deep_wood/"
const DONOR := "res://assets/characters/kael_travel_pack_ground.res"

func _initialize() -> void:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var donor:=load(DONOR) as ArrayMesh
	if donor==null:
		quit(1)
		return
	var bag:=ArrayMesh.new()
	bag.resource_name="Kael’s unbuckled canvas pack"
	for key: String in data.bag:
		var same: String = "waxed canvas" if key in ["linen lining","spare shirt"] else key
		var index:=donor.surface_find_by_name(same)
		var material:=donor.surface_get_material(index).duplicate(true) as StandardMaterial3D
		if key=="linen lining": material.albedo_color=Color("#706456")
		if key=="spare shirt": material.albedo_color=Color("#b1a78e")
		_surface(bag,data.bag[key],key,material,-.006)
	var err:=ResourceSaver.save(bag,OUT+"kaels_open_travel_pack.res",ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err!=OK:
		quit(err)
		return
	var stones:=Node3D.new()
	stones.name="ThreeStones"
	var colors: Array[Color]=[Color("#77746b"),Color("#b2a28e"),Color("#796c5e")]
	for i in 3:
		var rock:=ArrayMesh.new()
		var mineral:=StandardMaterial3D.new()
		mineral.albedo_color=colors[i]
		mineral.vertex_color_use_as_albedo=true
		mineral.roughness=.93
		_surface(rock,data.stones[i],["Bedded shale","Light fieldstone","Ochre riverstone"][i],mineral,0.)
		var weight:=MeshInstance3D.new()
		weight.name="Weight"+str(i+1)
		weight.mesh=rock
		weight.position=[Vector3(-.056,.171,.010),Vector3(.054,.170,-.006),Vector3(.006,.171,.014)][i]
		stones.add_child(weight)
		weight.owner=stones
	var scene:=PackedScene.new()
	err=scene.pack(stones)
	if err==OK: err=ResourceSaver.save(scene,OUT+"nera_three_stones.scn",ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	stones.free()
	print("Cooked the open travel pack and Nera's three weights: ",error_string(err))
	quit(err)

func _surface(mesh: ArrayMesh, data: Dictionary, key: String, material: StandardMaterial3D, y_offset: float) -> void:
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=_three(data.p,y_offset)
	arrays[Mesh.ARRAY_NORMAL]=_three(data.n,0.)
	var uv:=PackedVector2Array()
	for i in range(0,data.uv.size(),2):
		uv.append(Vector2(data.uv[i],data.uv[i+1]))
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var colors:=PackedColorArray()
	for value: float in data.c: colors.append(Color(value,value,value))
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(data.i)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var surface:=mesh.get_surface_count()-1
	mesh.surface_set_name(surface,key)
	mesh.surface_set_material(surface,material)

func _three(values: Array, y_offset: float) -> PackedVector3Array:
	var out:=PackedVector3Array()
	for i in range(0,values.size(),3): out.append(Vector3(values[i],values[i+1]+y_offset,values[i+2]))
	return out
