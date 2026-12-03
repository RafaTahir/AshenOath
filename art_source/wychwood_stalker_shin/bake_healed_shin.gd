extends SceneTree

## Fit the healed constriction to the native Stalker's left knee-to-hock
## segment. Both legs use the body hide material; only the left is marked.
const ACTOR := "wychwood_stalker_creature|res://assets_external/design_pack_v1/creatures/M02_Wychwood_Stalker.glb"
const OUT := "res://assets/characters/wychwood_hunters/m02_healed_shin.res"
const WIDTHS := [-1.0, -0.72, -0.49, -0.25, 0.0, 0.29, 0.55, 0.79, 1.0]
const PROFILE := [0.0007, 0.0009, 0.0018, 0.0033, 0.0037, 0.0028, 0.0013, 0.00085, 0.0007]
const COVER := [0.0, 0.37, 0.76, 0.95, 1.0, 0.98, 0.81, 0.39, 0.0]

class Contact:
	var pos: Vector3
	var normal: Vector3
	var texture_uv: Vector2
	var binds := PackedInt32Array()
	var weights := PackedFloat32Array()

var points: PackedVector3Array
var normals: PackedVector3Array
var uv: PackedVector2Array
var bones: PackedInt32Array
var weights: PackedFloat32Array
var stride: int
var hide: Image
var local_faces: Array[Vector3i] = []
var knee: Vector3
var hock: Vector3
var axis: Vector3
var outward: Vector3
var along_skin: Vector3
var failed := false
var surface := SurfaceTool.new()
var next_vertex := 0

func _initialize() -> void:
	var db: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node3D = load(str(db[ACTOR].path)).instantiate()
	var body := actor.find_child("Body_lod0", true, false) as MeshInstance3D
	var shin := _bind(body, &"Leg2.L")
	var ankle := _bind(body, &"Leg3.L")
	if shin < 0 or ankle < 0:
		push_error("The original M02 left shin and hock bindings are required.")
		actor.free()
		quit(1)
		return
	knee = body.skin.get_bind_pose(shin).affine_inverse().origin
	hock = body.skin.get_bind_pose(ankle).affine_inverse().origin
	axis = hock.direction_to(knee)
	outward = Vector3.RIGHT.slide(axis).normalized()
	along_skin = axis.cross(outward)
	var native := body.get_active_material(0) as BaseMaterial3D
	hide = native.albedo_texture.get_image()
	if hide.is_compressed(): hide.decompress()
	_collect(body.mesh.surface_get_arrays(0), shin, ankle)
	actor.free()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The broad oblique welt has a long healed interruption on the upper side.
	# Two shorter, independently tapering impressions stop well before it can
	# form a closed band around the leg.
	_strip(-1.32, 0.39, 0.48, 0.12, 0.0093, 37, 0.27)
	_strip(0.49, 1.51, 0.48, 0.12, 0.0078, 26, 0.27)
	_strip(-0.98, 0.13, 0.63, 0.066, 0.0061, 26, 1.8)
	_strip(0.72, 1.16, 0.35, 0.081, 0.0044, 14, 2.9)
	if failed:
		quit(1)
		return
	var tissue := StandardMaterial3D.new()
	tissue.resource_name = "M02 — old slate-grey scar, smooth raised skin"
	tissue.vertex_color_use_as_albedo = true
	tissue.vertex_color_is_srgb = true
	tissue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tissue.cull_mode = BaseMaterial3D.CULL_DISABLED
	tissue.roughness = 0.78
	tissue.metallic_specular = 0.25
	surface.set_material(tissue)
	var mesh := surface.commit()
	mesh.resource_name = "Wychwood Stalker — healed trap scars on the left shin"
	var result := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK: push_error(error_string(result))
	quit(result)


func _bind(body: MeshInstance3D, name_on_rig: StringName) -> int:
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var bone := rig.find_bone(name_on_rig)
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == name_on_rig or (bone >= 0 and body.skin.get_bind_bone(i) == bone):
			return i
	return -1


func _collect(arrays: Array, shin: int, ankle: int) -> void:
	points = arrays[Mesh.ARRAY_VERTEX]
	normals = arrays[Mesh.ARRAY_NORMAL]
	uv = arrays[Mesh.ARRAY_TEX_UV]
	bones = arrays[Mesh.ARRAY_BONES]
	weights = arrays[Mesh.ARRAY_WEIGHTS]
	stride = weights.size() / points.size()
	var use := PackedByteArray()
	use.resize(points.size())
	for i in points.size():
		var assigned := 0.0
		for j in stride:
			if bones[i * stride + j] == shin or bones[i * stride + j] == ankle:
				assigned += weights[i * stride + j]
		use[i] = int(assigned > 0.25)
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var face := Vector3i(ix[i], ix[i + 1], ix[i + 2])
		if use[face.x] or use[face.y] or use[face.z]:
			local_faces.append(face)


func _contact(a: float, t: float) -> Contact:
	var centre := hock.lerp(knee, t)
	var radial := outward * cos(a) + along_skin * sin(a)
	var across := axis.cross(radial)
	var farthest := 0.0
	var best := Vector3i(-1, -1, -1)
	var blend := Vector3.ZERO
	for tri in local_faces:
		var start := points[tri.x]
		var ab := points[tri.y] - start
		var ac := points[tri.z] - start
		var bx := ab.dot(across)
		var by := ab.dot(axis)
		var cx := ac.dot(across)
		var cy := ac.dot(axis)
		var det := bx * cy - by * cx
		if absf(det) < 0.00000001: continue
		var diff := centre - start
		var dx := diff.dot(across)
		var dy := diff.dot(axis)
		var u := (dx * cy - dy * cx) / det
		var v := (bx * dy - by * dx) / det
		if minf(u, minf(v, 1 - u - v)) < -0.00002: continue
		var radius := radial.dot(start + u * ab + v * ac - centre)
		if radius > farthest and radius < 0.16:
			best = tri
			farthest = radius
			blend = Vector3(1 - u - v, u, v)
	if best.x < 0:
		if not failed: push_error("The scar left the native shin at %0.3f, %0.3f." % [a,t])
		failed = true
		return null
	var seat := Contact.new()
	seat.pos = centre + radial * farthest
	var influences := {}
	for i in 3:
		var idx := best[i]
		seat.normal += normals[idx] * blend[i]
		seat.texture_uv += uv[idx] * blend[i]
		for j in stride:
			var slot := idx * stride + j
			var amount := weights[slot] * blend[i]
			if amount > 0.0:
				influences[bones[slot]] = float(influences.get(bones[slot], 0.0)) + amount
	seat.normal = seat.normal.normalized()
	if seat.normal.dot(radial) < 0: seat.normal = -seat.normal
	var order := influences.keys()
	order.sort_custom(func(x,z): return influences[x] > influences[z])
	var total := 0.0
	for j in 4:
		seat.binds.append(int(order[j]) if j < order.size() else 0)
		var amount := float(influences[order[j]]) if j < order.size() else 0.0
		seat.weights.append(amount)
		total += amount
	for j in 4: seat.weights[j] /= total
	return seat


func _strip(start: float, finish: float, mid: float, slope: float, breadth: float, stations: int, phase: float) -> void:
	var first := next_vertex
	for i in stations + 1:
		var t := float(i) / stations
		var a := lerpf(start, finish, t)
		var taper := 0.10 + 0.90 * pow(maxf(sin(PI * t), 0), 0.52)
		var width := breadth * taper * (1 + 0.16 * sin(a * 8.1 + phase) + 0.11 * cos(a * 17.0 - phase))
		var bend := 0.024 * sin(a * 2.4 + phase) + 0.009 * sin(a * 7.6 - phase)
		var track := mid + slope * a + bend
		for j in WIDTHS.size():
			var w: float = WIDTHS[j]
			var seat := _contact(a, track + w * width / hock.distance_to(knee))
			if seat == null: return
			var lift := 0.0006 + (float(PROFILE[j]) - 0.0006) * taper * (0.85 + 0.15 * sin(a * 16 + w))
			var n := (seat.normal + axis.slide(seat.normal).normalized() * (0.22 * sin(w * PI))).normalized()
			var pos := seat.pos + seat.normal * lift
			var texel := hide.get_pixel(wrapi(int(seat.texture_uv.x * hide.get_width()),0,hide.get_width()),
					wrapi(int(seat.texture_uv.y * hide.get_height()),0,hide.get_height()))
			# The shoulder pigment is the combat signal. This callus is dull and
			# uneven, with a cooler healed centre and subdued hide at the edges.
			var crest := exp(-pow((w + 0.06 + 0.11 * sin(a * 9 + phase)) / 0.51, 2))
			var shade := Color("#667367").lerp(Color("#a2ad9e"), crest)
			var scale_factor := 0.83 + 0.30 * texel.get_luminance() + 0.055 * sin(a * 28 + w * 2)
			shade *= scale_factor
			shade.a = float(COVER[j]) * smoothstep(0, 0.055, t) * smoothstep(0, 0.055, 1 - t)
			surface.set_bones(seat.binds)
			surface.set_weights(seat.weights)
			surface.set_normal(n)
			surface.set_color(shade)
			surface.add_vertex(pos)
			next_vertex += 1
			if i and j:
				var at := first + i * WIDTHS.size() + j
				for k: int in [at - WIDTHS.size() - 1, at, at - 1, at - WIDTHS.size() - 1, at - WIDTHS.size(), at]:
					surface.add_index(k)
