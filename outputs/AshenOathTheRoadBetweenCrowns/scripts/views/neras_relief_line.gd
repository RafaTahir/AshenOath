extends RefCounted

const Carry = preload("res://scripts/views/neras_spare_line.gd")
const Nera = preload("res://scripts/views/novel/nera_recognizes_kael.gd")
const MILL := "side_escort_03"
const CROSSING := "side_escort_04"
const PITCH := 0.0227
const RADIUS := 0.00575
const DARK := Color("#6e5b3f")
const HEMP := Color("#af996c")
const WORN := Color("#bbaa81")
static var _hemp: StandardMaterial3D
static var _pitch: ArrayMesh

static func _at_lift(game: Node) -> bool:
	if game.quests.is_objective_done(MILL, "lower_load"): return false
	return game.quests.is_objective_done(MILL, "brace_lift") or int(game.story_state.get_flag(MILL + ":brace_lift:part", 0)) >= 2

static func dress(activities: Node) -> void:
	if activities.zone not in ["greyfen", "wychwood", "old_mill", "marsh_crossing"]: return
	var actor := Nera.resident(activities, "saga_maren")
	if actor == null: actor = Nera.resident(activities, "saga_nera")
	if actor == null: return
	var game: Node = activities.host
	var carried: bool = not game.quests.is_objective_done(CROSSING, "coil_return_rope")
	if activities.zone == "old_mill" and _at_lift(game): carried = false
	if activities.zone == "marsh_crossing" and (game.quests.is_objective_done(CROSSING, "check_last_load") or game.story_state.get_flag(CROSSING + ":escort_started", false) == true):
		carried = false
	Carry.set_carried(actor, carried)

static func sync(assembly: Node3D, game: Node) -> void:
	var load_body := assembly.get_node_or_null("ReliefLoad") as Node3D
	var beam := assembly.get_node_or_null("ReliefLiftHead") as MeshInstance3D
	if load_body == null or beam == null or beam.mesh == null or not assembly.is_inside_tree(): return
	var rig := assembly.get_node_or_null("NerasWorkingLine") as Node3D
	if not _at_lift(game):
		if rig != null: rig.hide()
		return
	if rig == null:
		var box := AABB()
		var to_local_space := assembly.global_transform.affine_inverse()
		var pieces := load_body.find_children("*", "MeshInstance3D", true, false)
		if load_body is MeshInstance3D: pieces.append(load_body)
		for part: MeshInstance3D in pieces:
			if part.mesh == null or not part.is_visible_in_tree(): continue
			var bounds := (to_local_space * part.global_transform) * part.get_aabb()
			box = box.merge(bounds) if box.has_volume() else bounds
		if not box.has_volume(): return
		rig = Node3D.new()
		rig.name = "NerasWorkingLine"
		assembly.add_child(rig)
		var wrap := Node3D.new()
		wrap.name = "Sling"
		rig.add_child(wrap)
		# Keep metre-sized hemp independent of the imported crate's scale.
		box.position.y -= load_body.position.y
		var x := box.get_center().x + box.size.x * .15
		var fore := box.end.z + RADIUS
		var rear := box.position.z - RADIUS
		var top := box.end.y
		var foot := box.position.y - RADIUS
		var round_corner := minf(.014, box.size.z * .09)
		var loop := PackedVector3Array([Vector3(x, top, rear), Vector3(x, foot + round_corner, rear),
				Vector3(x, foot, rear + round_corner), Vector3(x, foot, fore - round_corner),
				Vector3(x, foot + round_corner, fore), Vector3(x, top, fore)])
		var belt := MeshInstance3D.new()
		belt.name = "HempUnderLoad"
		belt.mesh = _twist(loop)
		wrap.add_child(belt)
		var beam_box := (to_local_space * beam.global_transform) * beam.get_aabb()
		for i in 2:
			var leg := MultiMeshInstance3D.new()
			leg.name = "Upright%d" % i
			rig.add_child(leg)
			var edge := loop[0] if i == 0 else loop[loop.size()-1]
			var pin := Vector3(clampf(x, beam_box.position.x, beam_box.end.x), beam_box.get_center().y,
				beam_box.position.z - RADIUS if i == 0 else beam_box.end.z + RADIUS)
			leg.set_meta("from_crate", edge)
			leg.set_meta("at_beam", pin)
			if _pitch == null: _pitch = _twist(PackedVector3Array([Vector3.ZERO, Vector3.UP * PITCH]))
			var lengths := MultiMesh.new()
			lengths.transform_format = MultiMesh.TRANSFORM_3D
			lengths.mesh = _pitch
			var reach := maxf(pin.distance_to(edge), pin.distance_to(edge + Vector3.UP * load_body.position.y))
			lengths.instance_count = ceili(reach / PITCH) + 2
			for n in lengths.instance_count:
				lengths.set_instance_transform(n, Transform3D(Basis.IDENTITY, Vector3.UP * n * PITCH))
			lengths.custom_aabb = AABB(Vector3(-.008, 0, -.008), Vector3(.016, lengths.instance_count * PITCH, .016))
			lengths.visible_instance_count = 0
			leg.multimesh = lengths
		# The two suspension legs pass over the timber, not through the beam.
		var bight := MeshInstance3D.new()
		var near_pin: Vector3 = rig.get_node("Upright0").get_meta("at_beam")
		var far_pin: Vector3 = rig.get_node("Upright1").get_meta("at_beam")
		rig.add_child(bight)
		var cap := beam_box.end.y + RADIUS
		bight.mesh = _twist(PackedVector3Array([near_pin, Vector3(near_pin.x, cap, near_pin.z),
			Vector3(far_pin.x, cap, far_pin.z), far_pin]))
	rig.show()
	lower(assembly, load_body.position.y)

static func lower(assembly: Node3D, height: float) -> void:
	var rig := assembly.get_node_or_null("NerasWorkingLine") as Node3D
	if rig == null or not rig.visible: return
	var wrap := rig.get_node("Sling") as Node3D
	wrap.position.y = height
	for i in 2:
		var leg := rig.get_node("Upright%d" % i) as MultiMeshInstance3D
		var foot: Vector3 = leg.get_meta("from_crate") + Vector3.UP * height
		var ray: Vector3 = leg.get_meta("at_beam") - foot
		var lengths := leg.multimesh
		var length := ray.length()
		if length < .001:
			lengths.visible_instance_count = 0
			continue
		leg.transform = Transform3D(Basis(Quaternion(Vector3.UP, ray / length)), foot)
		# More rope pays over the head as the crate goes down. Only the final
		# partial turn changes length; the laid fibres of the rest keep their pitch.
		var last := mini(ceili(length / PITCH), lengths.instance_count) - 1
		var old_last := lengths.visible_instance_count - 1
		if old_last >= 0 and old_last != last:
			lengths.set_instance_transform(old_last, Transform3D(Basis.IDENTITY, Vector3.UP * old_last * PITCH))
		var fraction := clampf(length / PITCH - last, .001, 1.)
		lengths.set_instance_transform(last, Transform3D(Basis.from_scale(Vector3(1., fraction, 1.)), Vector3.UP * last * PITCH))
		lengths.visible_instance_count = last + 1

static func _twist(path: PackedVector3Array) -> ArrayMesh:
	# A single tube with the continuous, three-laid profile of the worn line.
	# Keep the fibre pitch in metres so the short bights have the same lay.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _hemp == null:
		_hemp = StandardMaterial3D.new()
		_hemp.vertex_color_use_as_albedo = true
		_hemp.vertex_color_is_srgb = true
		_hemp.roughness = .94
	tool.set_material(_hemp)
	const SIDES := 9
	var ring := 0
	var travel := 0.
	for j in range(1, path.size()):
		var segment := path[j] - path[j-1]
		var length := segment.length()
		if length < .0001: continue
		var tangent := segment / length
		var side := Vector3.RIGHT.slide(tangent).normalized()
		if side.length_squared() < .01: side = Vector3.BACK.slide(tangent).normalized()
		var across := tangent.cross(side).normalized()
		var steps := maxi(1, ceili(length / .007))
		for step in range(0 if ring == 0 else 1, steps + 1):
			var t := float(step) / steps
			var at := path[j-1].lerp(path[j], t)
			for k in SIDES:
				var angle := TAU * k / SIDES
				var lay := .5 + .5 * cos(angle * 3. - TAU * (travel + t * length) / PITCH)
				var outward := side * cos(angle) + across * sin(angle)
				var tone := DARK.lerp(HEMP, .15 + .76 * lay).lerp(WORN, .17 * pow(lay, 4.))
				tool.set_color(tone)
				tool.set_normal(outward)
				tool.add_vertex(at + outward * RADIUS * (.94 + .11 * lay))
			if ring > 0:
				for k in SIDES:
					var a := (ring - 1) * SIDES + k
					var b := (ring - 1) * SIDES + (k + 1) % SIDES
					for index: int in [a, a + SIDES, b, b, a + SIDES, b + SIDES]: tool.add_index(index)
			ring += 1
		travel += length
	return tool.commit()
