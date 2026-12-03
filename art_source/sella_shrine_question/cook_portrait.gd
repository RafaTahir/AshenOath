extends "res://cook_sella_gate.gd"

const POSES := ["Hand", "EyesUp", "Keeper", "Question"]

func _initialize() -> void:
	var poses: Array[Dictionary] = []
	for stage: String in POSES:
		poses.append(JSON.parse_string(FileAccess.get_file_as_string("res://"+stage+".json")))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Sella in the shrine · her question"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for stage: String in POSES.slice(1):
		mesh.add_blend_shape(stage)
	for surface: String in poses[0]:
		var base: Dictionary = poses[0][surface]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var vertices := _vectors(base.p)
		var normals := _vectors(base.n)
		var uv := PackedVector2Array()
		for i in range(0, base.uv.size(), 2):
			uv.append(Vector2(base.uv[i], base.uv[i+1]))
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(base.i)
		var shapes: Array[Array] = []
		for pose in poses.slice(1):
			var target: Dictionary = pose[surface]
			var moved := _vectors(target.p)
			var turned := _vectors(target.n)
			for i in vertices.size():
				moved[i] -= vertices[i]
				turned[i] -= normals[i]
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = moved
			shape[Mesh.ARRAY_NORMAL] = turned
			shapes.append(shape)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
		var slot := mesh.get_surface_count()-1
		mesh.surface_set_name(slot, surface)
		mesh.surface_set_material(slot, _material(surface))
	var marks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://marks.json"))
	for landmark: String in marks.Hand:
		var path := PackedVector3Array()
		for stage: String in POSES:
			var p: Array = marks[stage][landmark]
			path.append(Vector3(p[0], p[1], p[2]))
		mesh.set_meta(landmark, path)
	var err := ResourceSaver.save(mesh, OS.get_cmdline_user_args()[0],
			ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Sella's shrine portrait: ", error_string(err))
	quit(err)
