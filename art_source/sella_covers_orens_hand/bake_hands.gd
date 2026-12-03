extends SceneTree

const BASE := "res://assets/narrative_props/prologue/"
const PHASES := ["LiftCorner","TakeCorner","KeepCovered"]

func _initialize() -> void:
	var path := OS.get_cmdline_user_args()[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Oren lifts the borrowed wool; Sella draws it over his hand"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for phase: String in PHASES: mesh.add_blend_shape(phase)
	var bounds := AABB()
	for name: String in data.parts:
		var s: Dictionary = data.parts[name]
		var a := shape(s)
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(s.i)
		var uv := PackedVector2Array()
		for i in range(0,s.uv.size(),2): uv.append(Vector2(s.uv[i],s.uv[i+1]))
		a[Mesh.ARRAY_TEX_UV] = uv
		if s.has("color"):
			var cols := PackedColorArray()
			for v: Vector3 in vectors(s.color): cols.append(Color(v.x,v.y,v.z))
			a[Mesh.ARRAY_COLOR] = cols
		var keys: Array[Array] = []
		for phase: String in PHASES:
			var delta := shape(data.targets[phase][name])
			for i in a[Mesh.ARRAY_VERTEX].size():
				var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
				bounds = bounds.expand(p).expand(p+delta[Mesh.ARRAY_VERTEX][i])
			keys.append(delta)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,keys)
		mesh.surface_set_name(mesh.get_surface_count()-1,name)
	mesh.custom_aabb = bounds.grow(.002)
	for key: String in data.marks:
		var v: Array = data.marks[key]
		mesh.set_meta(key, Vector3(v[0],v[1],v[2]))
	var destination := BASE+"hands_at_the_shawl.res"
	var result := ResourceSaver.save(mesh,destination,ResourceSaver.FLAG_COMPRESS)
	if result == OK: print("Cooked ",destination," ",FileAccess.get_size(destination)," bytes. ",data.marks)
	else: push_error(error_string(result))
	quit(result)

func shape(d: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vectors(d.p)
	a[Mesh.ARRAY_NORMAL] = vectors(d.n)
	return a

func vectors(values: Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in range(0,values.size(),3): pts.append(Vector3(values[i],values[i+1],values[i+2]))
	return pts
