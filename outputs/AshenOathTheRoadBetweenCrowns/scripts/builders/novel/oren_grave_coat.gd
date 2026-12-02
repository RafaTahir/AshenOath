extends RefCounted

const MemoryProps = preload("res://scripts/builders/novel/cinematic_memory_props.gd")
const THREAD := Color(0.53, 0.20, 0.14)
# X/Z in the existing Graves mesh. In author_willow.py's graves() the
# folded cloth widens toward +Z and the lowest button is at (.68,.188,.09).
# Each triplet crosses the near left fold, on the same side as the bench cuff.
const STITCHES := [
	Vector2(0.572, 0.053), Vector2(0.593, 0.056), Vector2(0.614, 0.060),
	Vector2(0.576, 0.079), Vector2(0.598, 0.076), Vector2(0.621, 0.072),
	Vector2(0.571, 0.094), Vector2(0.595, 0.098), Vector2(0.618, 0.102)
]
static var _sampled_mesh: WeakRef
static var _contacts := PackedVector3Array()

static func dress(root: Node3D, garment: MeshInstance3D) -> Vector3:
	var mesh := garment.mesh
	if mesh == null: return Vector3.INF
	if _sampled_mesh == null or _sampled_mesh.get_ref() != mesh:
		_contacts = _contact_points(mesh)
		_sampled_mesh = weakref(mesh)
	if _contacts.is_empty(): return Vector3.INF
	var mend := Node3D.new()
	mend.name = "BurialCoatMend"
	root.add_child(mend)
	mend.global_transform = garment.global_transform
	for i in range(0, _contacts.size(), 3):
		var crest := _contacts[i + 1] + Vector3.UP * 0.0034
		MemoryProps._rod(mend, _contacts[i], crest, 0.0019, THREAD)
		MemoryProps._rod(mend, crest, _contacts[i + 2], 0.0019, THREAD)
	return _contacts[4]

static func _contact_points(mesh: Mesh) -> PackedVector3Array:
	# Use the baked folds and leave the button and underlying garment intact.
	var faces := mesh.get_faces()
	var fold := AABB(Vector3(0.56, 0.12, 0.045), Vector3(0.07, 0.12, 0.065))
	var triangles := PackedVector3Array()
	for index in range(0, faces.size(), 3):
		var bounds := AABB(faces[index], Vector3.ZERO).expand(faces[index + 1]).expand(faces[index + 2])
		if fold.intersects(bounds):
			triangles.append(faces[index])
			triangles.append(faces[index + 1])
			triangles.append(faces[index + 2])
	var points := PackedVector3Array()
	for stitch: Vector2 in STITCHES:
		var above := Vector3(stitch.x, 0.24, stitch.y)
		var below := Vector3(stitch.x, 0.12, stitch.y)
		var surface := Vector3.INF
		for i in range(0, triangles.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(above, below, triangles[i], triangles[i + 1], triangles[i + 2])
			if hit is Vector3 and (not surface.is_finite() or hit.y > surface.y):
				surface = hit
		if not surface.is_finite(): return PackedVector3Array()
		points.append(surface)
	return points
