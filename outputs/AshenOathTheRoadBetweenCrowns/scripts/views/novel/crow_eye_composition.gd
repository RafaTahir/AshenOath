extends RefCounted

## Oren's token is 60 mm wide. Compose in its own axes (+Z is the painted
## face) so Sella and Kael see the brass pinprick in the same place on screen.
static func frame(camera: Camera3D, face: Transform3D) -> void:
	camera.fov = 33.0
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.global_position = face * Vector3(0.026, 0.045, 0.146)
	camera.look_at(face * Vector3(0.0, 0.006, 0.002), face.basis.y.normalized())
