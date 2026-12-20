extends MeshInstance3D
## Routine enrollment may run repeatedly. Reading surface arrays forces the
## WebGL driver to wait for queued draws, even for an unchanged timber frame.
## Keep just the verdict on this house. A new sash can replace the mesh.

# Vertex from Door_1_Flat after the authored house transform.
const DOOR_POINT := Vector3(0.514248, 1.286234, 0.029208) * Vector3(0.83, 0.85, 0.90) + Vector3(-0.42, 0.35, -1.91)
var _checked_id: int = 0
var _matched: bool = false

func _invalidate() -> void:
	_checked_id = 0

func has_timber_door() -> bool:
	if not mesh is ArrayMesh:
		_invalidate()
		return false
	if _checked_id != mesh.get_instance_id():
		_matched = inspect(mesh as ArrayMesh)
		_checked_id = mesh.get_instance_id()
		if not mesh.changed.is_connected(_invalidate):
			mesh.changed.connect(_invalidate, CONNECT_ONE_SHOT)
	return _matched

static func inspect(source: ArrayMesh) -> bool:
	if source == null:
		return false
	for index in source.get_surface_count():
		if source.surface_get_name(index) != "timber":
			continue
		var vertices: PackedVector3Array = source.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			if vertex.distance_squared_to(DOOR_POINT) <= 0.000001:
				return true
	return false
