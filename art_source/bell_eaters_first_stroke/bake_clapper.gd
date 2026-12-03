extends SceneTree

## Extract the original M05 bronze. The clapper's shaft and hammer are two
## disconnected islands suspended on the centre line inside the bell. The
## bell casting shares their material and pelvis skin, but remains rigid.
const SOURCE := "bell_eater_boss|res://assets_external/design_pack_v1/creatures/M05_Bell_Eater.glb"
const OUT := "res://assets/characters/bell_eaters_swinging_clapper.res"
var section := PackedVector2Array()
var hammer := PackedVector3Array()
var pivot := Vector3.ZERO

func _initialize() -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var scene := load(str(rows[SOURCE].path)) as PackedScene
	if scene == null: quit(1); return
	var actor := scene.instantiate()
	var body := actor.find_child("M05_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		actor.free(); quit(1); return
	for index in body.mesh.get_surface_count():
		var bronze := body.mesh.surface_get_material(index)
		if bronze != null and ("m05_bronze" in str(bronze.resource_name).to_lower() or "m05_bronze" in str(body.mesh.surface_get_name(index)).to_lower()):
			var sculptor: GDScript = load(get_script().resource_path.get_base_dir().path_join("bake_chest_hollow.gd"))
			var hollow: ArrayMesh = sculptor.new().sculpt(body.mesh) if sculptor != null else null
			if hollow == null:
				push_error("M05's front clay skin and load-bearing straps are required for the chest.")
				actor.free(); quit(1); return
			var result := _bake(body.mesh.surface_get_arrays(index), hollow)
			actor.free(); quit(result); return
	push_error("M05 bronze is absent from its prepared skin.")
	actor.free(); quit(1)


func _bake(arrays: Array, hollow: ArrayMesh) -> int:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents := PackedFloat32Array()
	if arrays[Mesh.ARRAY_TANGENT] != null: tangents = arrays[Mesh.ARRAY_TANGENT]
	# The wide turned mouth and the little hammer share a vertical axis.
	# Average its extrema, rather than the UV-split vertices at the back seam.
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points: bounds = bounds.expand(point)
	pivot = bounds.get_center()
	var mid := Vector2(pivot.x, pivot.z)
	var crown := -INF
	var profile := {}
	var moving := PackedByteArray()
	for point in points:
		var radius := Vector2(point.x, point.z).distance_to(mid)
		var on_clapper := radius < .16
		moving.append(1 if on_clapper else 0)
		if on_clapper:
			crown = maxf(crown, point.y)
			hammer.append(point)
		else:
			var ring := roundi(point.y * 1000.)
			profile[ring] = minf(float(profile.get(ring, INF)), radius)
	if hammer.size() < 60 or profile.size() < 4: return ERR_INVALID_DATA
	pivot.y = crown
	var levels := profile.keys()
	levels.sort()
	for level: int in levels: section.append(Vector2(float(level) / 1000., float(profile[level])))
	var contact := _first_touch()
	if contact <= .2 or contact >= 1.35:
		push_error("The actual M05 hammer must reach the inside of the cast bronze.")
		return ERR_INVALID_DATA
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The Bell-Eater’s own bell and swinging hammer"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape(&"TravelAcrossTheMouth")
	mesh.add_blend_shape(&"LiftOnThePin")
	var shapes: Array = []
	for channel in 2:
		var shape: Array = []
		shape.resize(Mesh.ARRAY_MAX)
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var tangent := PackedFloat32Array()
		for i in points.size():
			var mob := float(moving[i])
			p.append(_rotation_part(points[i] - pivot, channel) * mob)
			n.append(_rotation_part(normals[i], channel) * mob)
			if not tangents.is_empty():
				var at := i * 4
				var v := _rotation_part(Vector3(tangents[at], tangents[at + 1], tangents[at + 2]), channel) * mob
				tangent.append_array(PackedFloat32Array([v.x, v.y, v.z, 0.]))
		shape[Mesh.ARRAY_VERTEX] = p
		shape[Mesh.ARRAY_NORMAL] = n
		if not tangents.is_empty(): shape[Mesh.ARRAY_TANGENT] = tangent
		shapes.append(shape)
	# The prepared importer stores extra transport streams; the original
	# bronze PBR material uses its vertex normals, tangents and UVs.
	for channel in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1): arrays[channel] = null
	var format := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if arrays[Mesh.ARRAY_BONES].size() == points.size() * 8 else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, format)
	if mesh.get_surface_count() != 1: return ERR_CANT_CREATE
	mesh.surface_set_name(0, "M05_Bronze")
	mesh.set_meta("hinge", pivot)
	mesh.set_meta("strike_radians", contact)
	mesh.set_meta("rib_hollow", hollow)
	mesh.custom_aabb = bounds.grow(.01)
	print("M05 bronze: native hinge ", pivot, ", contact ", rad_to_deg(contact), " degrees")
	return ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)


func _rotation_part(v: Vector3, channel: int) -> Vector3:
	# These two coefficients, sin(angle) and 1−cos(angle), rotate the entire
	# rigid assembly exactly. A simple lerp between extremes shortens the rod.
	return Vector3(-v.y, v.x, 0.) if channel == 0 else Vector3(-v.x, -v.y, 0.)


func _first_touch() -> float:
	var lo := 0.
	var hi := 1.35
	if not _reaches_wall(hi): return -1.
	for i in 21:
		var angle := (lo + hi) * .5
		if _reaches_wall(angle): hi = angle
		else: lo = angle
	return hi


func _reaches_wall(angle: float) -> bool:
	var turn := Basis(Vector3.BACK, angle)
	for point in hammer:
		var swung := pivot + turn * (point - pivot)
		if swung.y < section[0].x or swung.y > section[-1].x: continue
		var radius := Vector2(swung.x - pivot.x, swung.z - pivot.z).length()
		for i in range(1, section.size()):
			if swung.y > section[i].x: continue
			var between := inverse_lerp(section[i - 1].x, section[i].x, swung.y)
			if radius >= lerpf(section[i - 1].y, section[i].y, between): return true
			break
	return false
