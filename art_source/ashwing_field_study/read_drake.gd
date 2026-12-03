extends SceneTree

## Use the same division of the native body's facets as the Old Mill actor.
const Hide = preload("res://scripts/views/ashwings_breath_pouch.gd")
const Nares := "res://assets/characters/ashwings_ash_rimmed_nares.res"
var folder: String
var stream: FileAccess
var sections: Array[Dictionary] = []

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	var body := load(Hide.FITTED_WINGS) as ArrayMesh
	var pouch := load(Hide.ART) as ArrayMesh
	var bill := load(Nares) as ArrayMesh
	var shell := Hide._retained_shell(body,pouch)
	if shell == null or bill == null: quit(1); return
	stream = FileAccess.open(folder.path_join("drake.bin"),FileAccess.WRITE)
	write_part(shell,"head")
	write_part(pouch,"throat")
	write_part(bill,"ash")
	stream.close()
	var data := FileAccess.open(folder.path_join("drake.json"),FileAccess.WRITE)
	data.store_string(JSON.stringify(sections))
	data.close()
	var mat := body.surface_get_material(0)
	var atlas: Texture2D
	if mat is BaseMaterial3D: atlas = mat.albedo_texture
	elif mat is ShaderMaterial: atlas = mat.get_shader_parameter("authored_atlas")
	if atlas != null:
		var image := atlas.get_image()
		if image != null:
			if image.is_compressed(): image.decompress()
			image.save_png(folder.path_join("hide.png"))
	quit()

func write_part(piece: ArrayMesh, kind: String) -> void:
	var data := piece.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var charts: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if charts.size() != points.size(): charts.resize(points.size())
	sections.append({"kind":kind,"vertices":points.size(),"faces":faces.size()/3})
	stream.store_buffer(points.to_byte_array())
	stream.store_buffer(normals.to_byte_array())
	stream.store_buffer(uv.to_byte_array())
	stream.store_buffer(charts.to_byte_array())
	stream.store_buffer(faces.to_byte_array())
	var poses := piece.surface_get_blend_shape_arrays(0)
	if kind == "head": return
	var shape: Array = poses[-1]
	for attr: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
		var target: PackedVector3Array = shape[attr].duplicate()
		if piece.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE:
			var base: PackedVector3Array = data[attr]
			for i in target.size(): target[i] += base[i]
		stream.store_buffer(target.to_byte_array())
