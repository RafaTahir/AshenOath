extends RefCounted
# Local coordinates from RecordArchive_Authored. The ledger, aisle furniture
# and walls already have separate owners. Keep the gaps between cases open.
static func fit(archive: MeshInstance3D) -> void:
	var solids := ZoneBuildContext.collision_batch(archive, "ArchiveFurniture")
	for side in [-1,1]:
		for x in [6.4,8.8]:
			for z in [-9.5,-3.2,3.2,9.5]:
				var shape := CollisionShape3D.new()
				shape.shape = preload("res://scripts/immutable_collision_shapes.gd").box(Vector3(0.48,2.15,2.12))
				shape.position = Vector3(side*x,1.075,z)
				shape.rotation_degrees.y = side*15.0
				solids.add_child(shape)
		for x in ([4.12,8.56] if side>0 else [5.0,8.2]):
			ZoneBuildContext.add_collision_box(archive,"BackStack",Vector3(side*x,1.075,-15.6),Vector3(2.15,2.15,0.48))
		for z in [0.0,5.9]:
			ZoneBuildContext.add_collision_box(archive,"CopyDesk",Vector3(side*4.2,0.39,z+0.5),Vector3(0.96,0.78,2.35))
			ZoneBuildContext.add_collision_box(archive,"Chair",Vector3(side*4.2,0.51,z+1.65),Vector3(0.54,1.02,0.54))
