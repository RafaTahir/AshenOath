extends SceneTree

const DONOR := "res://assets_external/characters_universal/runtime/Villager_Male_Atlas.gltf"
const ROAD := "res://assets_external/environment/forest/Wychwood_corpse_Evidence.res"
const OUT := "res://assets/narrative_props/wychwood/stone_beside_bram.res"
const Face = preload("res://tools/author_bram_road_beard.gd")
const AROUND := 48
const ROWS := 22

func _initialize() -> void:
	call_deferred("_cook")

func _cook() -> void:
	var model := (load(DONOR) as PackedScene).instantiate()
	var face := Face.new()
	var road := load(ROAD) as ArrayMesh
	var source: Array = []
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.skin != null:
			source = part.mesh.surface_get_arrays(0)
			break
	if source.is_empty() or not face._fit(source,road.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]):
		model.free()
		push_error("Bram's original road face cannot be fitted")
		quit(1)
		return
	var left := face._contact(-1.16,1.697)
	var right := face._contact(1.16,1.697)
	model.free()
	if left.is_empty() or right.is_empty():
		quit(1)
		return
	var side := 1. if right[1].y > left[1].y else -1.
	var temple: Vector3 = right[1] if side>0. else left[1]
	var outside := (face.right*side*.54+face.front*.77+face.up*.26).slide(Vector3.UP).normalized()
	var seat := temple + outside*.174
	var mesh := _pebble()
	mesh.set_meta("bram_temple",temple)
	mesh.set_meta("ground_xz",Vector2(seat.x,seat.z))
	mesh.set_meta("approach",outside)
	var err := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if err==OK: print("Cooked ",OUT," (",FileAccess.get_size(OUT)," bytes); temple ",temple," seat ",Vector2(seat.x,seat.z)," side ",outside)
	else: push_error(error_string(err))
	quit(err)

func _pebble() -> ArrayMesh:
	# Broad flint-like greywacke, eased on one end, with a little warmer grit
	# caught along the underside and a narrow mineral bed crossing one face.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var finish := StandardMaterial3D.new()
	finish.resource_name = "Water-worn grey stone"
	finish.vertex_color_use_as_albedo = true
	finish.roughness = .74
	tool.set_material(finish)
	for row in range(ROWS+1):
		var lat := lerpf(-PI*.5,PI*.5,float(row)/ROWS)
		for col in AROUND:
			var a := TAU*col/AROUND
			var rad := pow(maxf(.0001,cos(lat)),.79)
			var worn := 1.+.095*cos(3.*a+.44)+.047*sin(2.*a-.31)+.021*sin(5.*a+lat)
			var x := .052*cos(a)*rad*worn
			var z := .036*sin(a)*rad*worn+.11*x
			var y := maxf(0.,.020+.024*sin(lat)+.003*cos(2.*a)*rad+.020*x)
			var seam := exp(-pow((z-.29*x-.003*sin(80.*x)+.006)/.0026,2.))
			var grit := .5+.5*sin(93.*x+61.*z+7.*sin(a))*cos(113.*z+lat*4.)
			var shade := Color("#67685d").lerp(Color("#929185"),.25*grit)
			shade = shade.lerp(Color("#a79e89"),seam*.69).lerp(Color("#534d41"),.37*(1.-smoothstep(.0,.018,y)))
			tool.set_color(shade.srgb_to_linear())
			tool.set_smooth_group(0)
			tool.add_vertex(Vector3(x,y,z))
	for row in ROWS:
		for col in AROUND:
			var next := (col+1)%AROUND
			var a := row*AROUND+col
			var b := row*AROUND+next
			for index in [a,b,a+AROUND,b,b+AROUND,a+AROUND]: tool.add_index(index)
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.resource_name = "Bram's flat riverstone"
	mesh.set_meta("grip_height",.030)
	return mesh
