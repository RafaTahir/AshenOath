extends SceneTree

const SHAPES := ["InRut","Braced","Rolled","RaisedAndRolled","WatchTheWheel","CapInHands"]
const IN_THE_RUT := ["LookDownRoad","LookDownLeft","LookDownRight","LooseRight","MissRight"]
const FINISH := {
	"skin":["#f4e0d3","skin",.72], "eyes":["#e6dac9","eyes",.44],
	"brows":["#453931","",.88], "hair":["#66574a","hair",.84],
	"coat":["#896e50","tailoring",.94], "sleeves":["#ada087","tailoring",.96],
	"trousers":["#55544a","tailoring",.94], "boots":["#5b473a","tailoring",.78],
	"cap":["#59626a","wool",.95], "band":["#424a51","wool",.93],
	"seams":["#676c6a","",.94], "peak":["#515a60","wool",.91],
}
var textures := {}

func _initialize() -> void:
	var rest := _read("Rest")
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var captures: Array[Dictionary] = []
	for shape: String in SHAPES + IN_THE_RUT:
		mesh.add_blend_shape(shape)
		captures.append(_read(shape))
	for surface: String in rest:
		var part: Dictionary = rest[surface]
		var positions := _xyz(part.p)
		var normals := _xyz(part.n)
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var shapes: Array[Array] = []
		var rut := captures[0]
		var rut_positions := _xyz(rut[surface].p)
		var rut_normals := _xyz(rut[surface].n)
		for index in captures.size():
			var recorded := captures[index]
			var offset := _xyz(recorded[surface].p)
			var turned := _xyz(recorded[surface].n)
			# The basket is unloaded with the wheel in its rut. Keep the
			# passive hand on that lower shaft through every reaching pose.
			var reference_p := positions if index < SHAPES.size() else rut_positions
			var reference_n := normals if index < SHAPES.size() else rut_normals
			for j in positions.size():
				offset[j] -= reference_p[j]
				turned[j] -= reference_n[j]
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = offset
			shape[Mesh.ARRAY_NORMAL] = turned
			shapes.append(shape)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
		var slot := mesh.get_surface_count()-1
		mesh.surface_set_name(slot,surface)
		mesh.surface_set_material(slot,_finish(surface))
	mesh.resource_name = "The carter at Greyfen's cracked hub"
	var eyes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://gaze.json"))
	mesh.set_meta("rut_eyes",Vector3(eyes[0],eyes[1],eyes[2]))
	var result := ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],
			ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked the Greyfen carter at the gate and beside the two doors: ",error_string(result))
	quit(result)

func _read(capture: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://"+capture+".json"))

func _xyz(values: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,values.size(),3): out.append(Vector3(values[i],values[i+1],values[i+2]))
	return out

func _finish(surface: String) -> StandardMaterial3D:
	var def: Array = FINISH[surface]
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Greyfen carter – "+surface
	mat.albedo_color = Color(def[0])
	mat.roughness = def[2]
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var file: String = def[1]
	if not file.is_empty():
		if not textures.has(file):
			var image := Image.load_from_file("res://"+file+".png")
			image.generate_mipmaps()
			var texture := PortableCompressedTexture2D.new()
			texture.set_keep_compressed_buffer(true)
			texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.81)
			textures[file] = texture
		mat.albedo_texture = textures[file]
	return mat
