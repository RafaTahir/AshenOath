extends RefCounted
## C01, existing staff, native hand bones and the actual put-down/release methods.
## A contract check on the isolated copy only. No quest or care scene is advanced.
func study(session) -> void:
	var actor: Node3D = session.actor
	var driver = session.driver
	var rig: Skeleton3D = session.rig
	var forward: Vector3 = driver.get_visible_forward()
	var right := forward.cross(Vector3.UP).normalized()
	# Godot restores the input animation after dispatching the current skin.
	# Sample the post-modifier bones while the renderer is receiving them.
	var latest := {}
	var record_pose := func() -> void:
		for i in rig.get_bone_count():
			latest[i] = rig.global_transform * rig.get_bone_global_pose(i)
	rig.skeleton_updated.connect(record_pose)
	await session.tick(22, 7)
	var shaft := actor.find_child("AnwenStaffModeled", true, false) as Node3D
	if not is_instance_valid(shaft) or not shaft.is_visible_in_tree():
		push_error("C01 has no visible staff")
		return
	var hand := rig.find_bone("hand_r")
	var initial := shaft.transform
	var original_top := shaft.top_level
	var viewer: SceneTree = session.host
	var values := []
	var pointer := -1
	for label: String in ["outside", "inside", "fingers", "standing", "walk", "parked", "recovered", "care"]:
		pointer += 1
		if label == "walk":
			driver.set_locomotion_motion(forward * driver.animation_graph.walk_speed, true)
			await session.tick(20, 14)
		elif label == "parked":
			driver.set_locomotion_motion(Vector3.ZERO, true)
			await session.tick(18, 8)
			var pose = load("res://scripts/views/novel/anwen_dressing_hands.gd").new()
			pose.active = false
			pose.actor = actor
			pose.actor_exit = pose.release
			pose.front = forward
			pose.across = right
			pose.initial_feet = actor.global_position
			rig.add_child(pose)
			pose._park_staff()
			if not shaft.top_level or not pose.staff:
				push_error("Care scene could not park the fitted staff")
			session.point(5, -.78)
			await session.capture(pointer, label)
			pose.release()
			await session.tick(6, 5)
			if not shaft.transform.is_equal_approx(initial) or shaft.top_level != original_top:
				push_error("Keeper staff lost the fitted local transform")
			continue
		elif label == "care":
			driver.set_life_activity("care")
			await session.tick(36, 16)
		var grip := shaft.global_transform
		var up := grip.basis.y.normalized()
		var contact := []
		for digit: String in ["index", "middle", "ring", "pinky"]:
			var mm := []
			for joint: String in ["01", "02", "03", "04_leaf"]:
				var bone := rig.find_bone(digit+"_"+joint+"_r")
				var p: Vector3 = latest[bone].origin
				mm.append(roundi((p-grip.origin).slide(up).length() * 1000.0))
			contact.append(mm)
		var wrist: Transform3D = latest[hand]
		var socket: Node3D = shaft.get_parent()
		var separation := (wrist*socket.position).distance_to(grip.origin)
		var bottom := (grip * Vector3(0,-.86,0)).y - actor.global_position.y
		var record := [label, "separation", separation, "tip", bottom, "upright", up.y, "mm", contact]
		print(record)
		values.append(record)
		for chain in contact:
			if chain[3] < 23 or chain[3] > 37:
				push_error("Fingertip outside the grip band during "+label)
		if separation > .001 or up.y < .995:
			push_error("Staff separated during "+label)
		if label in ["standing", "care", "recovered"] and absf(bottom) > .002:
			push_error("Staff does not plant on level ground")
		if pointer in [0,1,2,6]:
			var angle: float = [-1.23, .37, -2.74, 0., 0., 0., -.84][pointer]
			var eye: Camera3D = session.eye
			eye.size = .31
			eye.basis = Basis(Vector3.UP,angle) * Basis(Vector3.RIGHT,-.36 if pointer == 2 else -.09)
			eye.position = grip.origin + eye.basis.z*3.0
		else:
			session.point(pointer,-.53)
		await session.capture(pointer,label)
	rig.skeleton_updated.disconnect(record_pose)
	# Capture is complete before the isolated character is retired.
	var dest: String = viewer.base+"out/"+viewer.rendering+"-C01.json"
	var report := FileAccess.open(dest, FileAccess.WRITE)
	report.store_string(JSON.stringify(values))
	report.close()
	session.picture.save_png(viewer.base+"evidence/"+viewer.rendering+"-C01.png")
