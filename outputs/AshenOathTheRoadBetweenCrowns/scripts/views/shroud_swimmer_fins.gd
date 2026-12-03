extends RefCounted

const FOLDS := "res://assets/characters/shroud_swimmer_fin_folds.res"


static func dress(area: Node3D) -> void:
	var ray := area.find_child("M18_RuntimeAssembly", true, false) as MeshInstance3D
	if ray == null or ray.skin == null or ray.has_meta("shaped_fin_margins"):
		return
	var disc := ray.mesh as ArrayMesh
	if disc == null or disc.get_surface_count() != 1 or disc.get_blend_shape_count() != 0:
		return
	if not ResourceLoader.exists(FOLDS):
		return
	var patch := load(FOLDS)
	if patch == null:
		return
	var surface: Dictionary = disc.get("_surfaces")[0].duplicate(false)
	var native: PackedByteArray = surface.vertex_data
	if int(surface.format) != patch.get_meta("source_format") or hash(native) != patch.get_meta("source_geometry"):
		return
	var runs: PackedInt32Array = patch.get_meta("native_runs")
	var replacement: PackedByteArray = patch.get_meta("shaped_bytes")
	if runs.is_empty() or runs.size() % 2 != 0:
		return
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = native.duplicate()
	var cursor := 0
	for i in range(0, runs.size(), 2):
		var start := runs[i]
		var length := runs[i + 1]
		if start < 0 or length < 1 or start + length > native.size() or cursor + length > replacement.size():
			return
		buffer.seek(start)
		if buffer.put_data(replacement.slice(cursor, cursor + length)) != OK:
			return
		cursor += length
	if cursor != replacement.size():
		return
	surface.vertex_data = buffer.data_array
	if patch.has_meta("bone_bounds"):
		surface.bone_aabbs = patch.get_meta("bone_bounds")
	var shaped := ArrayMesh.new()
	shaped.set("_surfaces", [surface])
	shaped.custom_aabb = disc.custom_aabb
	var finish := ray.get_surface_override_material(0)
	ray.mesh = shaped
	ray.set_surface_override_material(0, finish)
	ray.set_meta("shaped_fin_margins", true)
