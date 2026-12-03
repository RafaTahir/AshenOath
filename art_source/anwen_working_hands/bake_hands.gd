extends SceneTree

## Fit Anwen's caught yarn, reopened knuckle and later strip of linen to
## the C01 keeper the player meets at the Greyfen shrine.
const ACTOR := "anwen|res://assets_external/design_pack_v1/humans/C01_Anwen.glb"
const OUT := "res://assets_external/characters_prepared/opening/anwen_working_hands.res"
const SCRAPE := Color("#ac7163")
const SEAM := Color("#905c51")
const FLAX := Color("#b4a78f")
const GREY := Color("#aaa79d")

var original: Array
var source_skin: Skin
var fingers := {}
var nearby := PackedInt32Array()
var mesh := ArrayMesh.new()
var surface: SurfaceTool
var count := 0
var missing := false

func _initialize() -> void:
	var ledger: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var keeper: Node = load(str(ledger[ACTOR].path)).instantiate()
	var body := keeper.find_child("Anwen_Review_body", true, false) as MeshInstance3D
	original = body.mesh.surface_get_arrays(0)
	source_skin = body.skin
	for i in source_skin.get_bind_count():
		fingers[str(source_skin.get_bind_name(i))] = source_skin.get_bind_pose(i).affine_inverse().origin
	var positions: PackedVector3Array = original[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array = original[Mesh.ARRAY_INDEX]
	var wrist: Vector3 = fingers.hand_l
	var tip: Vector3 = fingers.index_02_l
	for i in range(0, triangles.size(), 3):
		var a := positions[triangles[i]]
		var b := positions[triangles[i+1]]
		var c := positions[triangles[i+2]]
		if maxf(a.x,maxf(b.x,c.x)) > wrist.x - .11 and minf(a.x,minf(b.x,c.x)) < tip.x + .002:
			nearby.append_array(triangles.slice(i, i+3))
	_abrasion()
	_loose_thread()
	_fresh_strip()
	keeper.free()
	if missing:
		push_error("A part of Anwen's pattern fell outside her original skin or sleeve.")
		quit(1)
		return
	mesh.resource_name = "Anwen’s working hands"
	var result := ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK: print("Baked ", OUT)
	else: push_error(error_string(result))
	quit(result)

func _begin(title: String, roughness: float) -> void:
	var material := StandardMaterial3D.new()
	material.resource_name = title
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.metallic_specular = .19
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	count = 0

func _finish(title: String) -> void:
	if missing: return
	surface.commit(mesh)
	mesh.surface_set_name(mesh.get_surface_count()-1, title)

## Each sample inherits the weights of the actual triangle touched, including
## the split between the palm and index finger when Anwen bends her hand.
func _on_body(inside: Vector3, outward: Vector3) -> Dictionary:
	var points: PackedVector3Array = original[Mesh.ARRAY_VERTEX]
	var origin := inside + outward * .16
	var best := INF
	var triangle := -1
	var hit := Vector3.ZERO
	for i in range(0, nearby.size(), 3):
		var a := points[nearby[i]]
		var b := points[nearby[i+1]]
		var c := points[nearby[i+2]]
		var intersection = Geometry3D.ray_intersects_triangle(origin, -outward, a, b, c)
		if intersection == null: continue
		var distance: float = origin.distance_squared_to(intersection)
		if distance < best:
			best = distance
			triangle = i
			hit = intersection
	if triangle < 0:
		if not missing: push_error("Missing C01 contact at %s along %s" % [inside, outward])
		missing = true
		return {}
	var indices := nearby.slice(triangle, triangle+3)
	var bary := Geometry3D.get_triangle_barycentric_coords(hit, points[indices[0]], points[indices[1]], points[indices[2]])
	var normals: PackedVector3Array = original[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array = original[Mesh.ARRAY_BONES]
	var source_weights: PackedFloat32Array = original[Mesh.ARRAY_WEIGHTS]
	var stride := source_weights.size() / points.size()
	var votes := {}
	var normal := Vector3.ZERO
	for i in 3:
		normal += normals[indices[i]] * bary[i]
		for k in stride:
			var slot := indices[i] * stride + k
			var amount := source_weights[slot] * bary[i]
			if amount > 0.: votes[ids[slot]] = float(votes.get(ids[slot], 0.)) + amount
	var keys := votes.keys()
	keys.sort_custom(func(a, b): return votes[a] > votes[b])
	var bones := PackedInt32Array([0,0,0,0])
	var weights := PackedFloat32Array([0.,0.,0.,0.])
	var total := 0.
	for k in mini(4, keys.size()):
		bones[k] = int(keys[k])
		weights[k] = float(votes[keys[k]])
		total += weights[k]
	for k in 4: weights[k] /= total
	if normal.dot(outward) < 0.: normal = -normal
	return {"position":hit,"normal":normal.normalized(),"bones":bones,"weights":weights}

func _vertex(sample: Dictionary, offset: Vector3, normal: Vector3, color: Color) -> void:
	if sample.is_empty(): return
	surface.set_color(color)
	surface.set_normal(normal)
	surface.set_bones(sample.bones)
	surface.set_weights(sample.weights)
	surface.add_vertex(sample.position + offset)
	count += 1

func _join(previous: int, current: int, columns: int) -> void:
	for i in columns-1:
		for j: int in [previous+i, previous+i+1, current+i, current+i, previous+i+1, current+i+1]:
			surface.add_index(j)

func _abrasion() -> void:
	_begin("Reopened skin over the keeper’s index knuckle", .78)
	var knuckle: Vector3 = fingers.index_01_l
	var center := _on_body(knuckle, Vector3.UP)
	if center.is_empty(): return
	mesh.set_meta("knuckle", center)
	# A shallow graze across the ridge. The uneven thin line at its
	# centre follows the fold across which the skin has reopened.
	for row in 7:
		var v := float(row) / 6.
		for col in 21:
			var u := float(col) / 20.
			var arch := sin(PI * u)
			var x := lerpf(-.0067, .0067, u)
			var z := x*.29 + (v-.5) * (.001 + .0061*arch) + .00055*sin(u*11.)
			var s := _on_body(knuckle + Vector3(x, 0, z), Vector3.UP)
			if s.is_empty(): return
			var ridge := (1. - absf(2.*v-1.)) * arch
			var color := Color("#c89b83").lerp(SCRAPE, clampf(ridge*1.5,0.,1.))
			if row == 3: color = color.lerp(SEAM, arch*.76)
			_vertex(s, s.normal*(.00023 + ridge*.00011), s.normal, color)
		if row > 0: _join(count-42, count-21, 21)
	_finish("OpenKnuckle")

func _loose_thread() -> void:
	_begin("Gray two-ply yarn caught on the sleeve hem", .96)
	var wrist: Vector3 = fingers.hand_l
	# The turned wool at the left wrist occupies x=.548–.603 on C01.
	# One end is caught in its seam; the two plies part at the free end.
	for ply in 2:
		for i in 34:
			var t := float(i) / 33.
			var turn := TAU * (3.4*t + .5*ply)
			var path := wrist + Vector3(-.055 + .016*t + .0034*sin(t*TAU), 0,
				.014*t + .0052*sin(t*TAU) + sin(turn)*.00047 + (ply-.5)*maxf(0.,t-.73)*.008)
			var s := _on_body(path, Vector3.UP)
			if s.is_empty(): return
			if i == 16 and ply == 0: mesh.set_meta("yarn", s)
			var radius := lerpf(.00067, .00025, smoothstep(.70,1.,t))
			for side in 6:
				var phi := TAU*side/5.
				var n := (Vector3.FORWARD*cos(phi) + Vector3.UP*sin(phi)).normalized()
				var lift := .00083 + .0019*sin(PI*t) + .00040*cos(turn)
				_vertex(s, s.normal*lift + n*radius, n, GREY.lightened(.09) if ply == 1 else GREY.darkened(.12))
			if i > 0: _join(count-12, count-6, 6)
	_finish("CaughtGrayThread")

func _fresh_strip() -> void:
	_begin("Clean linen folded across the left knuckle", .94)
	var index: Vector3 = fingers.index_01_l
	var end: Vector3 = fingers.pinky_01_l
	var palm := index.lerp(end, .5)
	for i in 77:
		var t := float(i) / 76.
		var angle := TAU * (t - .04)
		var ray := Vector3(0., cos(angle), sin(angle))
		for lane in 9:
			var v := float(lane) / 8.
			var moment := palm
			moment.x = lerpf(index.x-.023,index.x-.006, maxf(0.,ray.z)*.7 + maxf(0.,ray.y)*.30)
			moment.x += (v-.5)*.020 + .0023*sin(angle*2.) + .00055*sin(t*71.)*(1.-sin(PI*v))
			var s := _on_body(moment, ray)
			if s.is_empty(): return
			var rolled := .00058 if lane in [0,1,7,8] else 0.
			var lift := .00095 + rolled + .0003*sin(PI*v)
			var color := FLAX.lightened(.10*sin(PI*v)).darkened(.075 if lane in [1,7] else .015*(i%3))
			_vertex(s, s.normal*lift, s.normal, color)
		if i > 0: _join(count-18, count-9, 9)
	_finish("FreshLinen")
