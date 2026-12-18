extends RefCounted

## Offline only. Measure a *planted* paw, hoof or boot in skeleton space,
## independently of the actor's runtime height and the world motion controller.
## A few creature clips contain several full strides. Never collapse their
## entire timeline into a single step pair. A glider/swimmer has no footfalls.
const SAMPLES := 120
const PADS := {
	"M02": ["Foot.L", "Foot.R"],
	"M06": ["Leg1_1", "Leg-1_1"],
	"M07": ["HindLeg1_2", "HindLeg-1_2"],
	"M08": ["FF.L", "FF.R"],
	"M10": ["Leg1_0_1", "Leg-1_0_1"],
	"M13": ["Fore1_1", "Fore-1_1"],
	"M14": ["Leg1_0_1", "Leg-1_0_1"],
	"M15": ["Fore1_1", "Fore-1_1"],
	"M16": ["Leg1_0_1", "Leg-1_0_1"],
}

static func measure(host: Node, entry: Dictionary) -> Dictionary:
	var scene := load(str(entry.path)) as PackedScene
	if scene == null:
		return {}
	var actor := scene.instantiate() as Node3D
	host.add_child(actor)
	var rigs := actor.find_children("*", "Skeleton3D", true, false)
	var profile := {}
	if not rigs.is_empty():
		var code := str(entry.source).get_file().left(3)
		var sk := rigs[0] as Skeleton3D
		var names: Array = PADS.get(code, ["foot_l", "foot_r"])
		var ids := [sk.find_bone(names[0]), sk.find_bone(names[1])]
		var offsets := [Vector3.ZERO, Vector3.ZERO]
		var grounded := not ids.has(-1)
		if grounded and code in PADS and code not in ["M02", "M08"]:
			# Terminal joints can sit far above the ground. Follow the actual
			# weighted contact pad instead of treating a bent knee as a sole.
			for side in 2:
				offsets[side] = _pad(actor, sk, ids[side])
		for player: AnimationPlayer in actor.find_children("*", "AnimationPlayer", true, false):
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			for clip: String in player.get_animation_list():
				var name := clip.get_file().to_lower()
				if not (name.contains("walk") or name.contains("run") or name.contains("sprint")):
					continue
				var cycles := 4 if code == "M02" else 1
				var item := {"cycles": cycles, "seconds": snappedf(player.get_animation(clip).length / cycles, 0.0001)}
				if grounded:
					_sample(item, player, clip, sk, ids, offsets)
				profile[clip] = item
	actor.free()
	return profile

static func _pad(actor: Node3D, sk: Skeleton3D, bone: int) -> Vector3:
	var cloud := PackedVector3Array()
	var low := INF
	for surface: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if not surface.mesh or not surface.skin:
			continue
		var bind := -1
		for b in surface.skin.get_bind_count():
			if surface.skin.get_bind_bone(b) == bone or surface.skin.get_bind_name(b) == sk.get_bone_name(bone):
				bind = b
				break
		if bind < 0:
			continue
		for s in surface.mesh.get_surface_count():
			var a := surface.mesh.surface_get_arrays(s)
			if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_WEIGHTS] == null:
				continue
			var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var n := int(float(joints.size()) / vertices.size())
			for i in vertices.size():
				for c in n:
					var k := i * n + c
					if joints[k] == bind and weights[k] >= 0.45:
						var vertex := sk.get_bone_global_rest(bone) * surface.skin.get_bind_pose(bind) * vertices[i]
						low = minf(vertex.y, low)
						cloud.append(vertex)
						break
	var rest := sk.get_bone_global_rest(bone)
	var v := Vector3.ZERO
	var count := 0
	for point in cloud:
		if point.y < low + maxf(0.015, (rest.origin.y - low) * 0.09):
			v += point
			count += 1
	return rest.affine_inverse() * (v / count) if count else Vector3.ZERO

static func _sample(item: Dictionary, player: AnimationPlayer, clip: String, sk: Skeleton3D, ids: Array, offsets: Array) -> void:
	player.play(clip, 0.0)
	var tracks := [PackedVector3Array(), PackedVector3Array()]
	var dir := Vector3.BACK
	if "Left" in clip: dir = Vector3.RIGHT
	if "Right" in clip: dir = Vector3.LEFT
	if "Back" in clip: dir = Vector3.FORWARD
	for i in SAMPLES:
		player.seek(player.current_animation_length * i / (SAMPLES * int(item.cycles)), true)
		for side in 2:
			tracks[side].append(sk.get_bone_global_pose(ids[side]) * offsets[side])
	player.stop()
	var lengths := []
	for side in 2:
		var span := _contact(tracks[side], dir)
		if span.z <= 0.0:
			return
		lengths.append(span.z)
		item["left" if side == 0 else "right"] = [snappedf(span.x, 0.0001), snappedf(span.y, 0.0001)]
	item["distance"] = snappedf((float(lengths[0]) + float(lengths[1])) * 0.5, 0.0001)

static func _contact(path: PackedVector3Array, dir: Vector3) -> Vector3:
	# A stance drives backwards under the body. The median during its longest
	# low, loaded segment rejects toe-off, the landing skid and any loop seam.
	var rate := PackedFloat32Array()
	var low := INF
	var high := -INF
	for i in SAMPLES:
		low = minf(low, path[i].y)
		high = maxf(high, path[i].y)
		# Endpoints may be spatially discontinuous. Never use the loop
		# boundary as travel through the ground.
		var a := maxi(i - 2, 0)
		var b := mini(i + 2, SAMPLES - 1)
		rate.append((path[a] - path[b]).dot(dir) * (SAMPLES / float(b - a)))
	var floor_level := lerpf(low, high, 0.43)
	var peak := 0.0
	for i in SAMPLES:
		if path[i].y <= floor_level:
			peak = maxf(peak, rate[i])
	var start := 0
	var duration := 0
	var count := 0
	for t in SAMPLES * 2:
		var i := t % SAMPLES
		if path[i].y <= floor_level and rate[i] > peak * 0.35:
			count += 1
			if count > duration:
				start = posmod(t - count + 1, SAMPLES)
				duration = count
		else:
			count = 0
	if duration < 4 or duration > SAMPLES * 0.75:
		return Vector3.ZERO
	var loaded := PackedFloat32Array()
	for i in duration:
		loaded.append(rate[(start + i) % SAMPLES])
	loaded.sort()
	return Vector3(start / float(SAMPLES), duration / float(SAMPLES), loaded[duration >> 1])
