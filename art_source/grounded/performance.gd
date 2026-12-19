extends RefCounted
## Live driver, rig and custom attachments in the same light as review.gd.
## Render-bone and vertex observations run only on isolated copies of the actors.
var host: SceneTree
var actor: Node3D
var driver: Node
var rig: Skeleton3D
var eye: Camera3D
var picture: Image
var frame := 2.3
var center := Vector3.ZERO
var report := {}
var faults := PackedStringArray()
var id: String
var human: bool
var face: Node
var samples := []
var marker := Vector3.ZERO

func inspect(viewer: SceneTree, code: String, person: String, entry: Dictionary) -> void:
	host = viewer
	eye = host.eye
	id = code
	human = not code.begins_with("M")
	picture = Image.create(1360, 880, false, Image.FORMAT_RGB8)
	actor = load(entry.path).instantiate()
	host.viewport.add_child(actor)
	actor.set_meta("character_role_spec",{"stride_profile": entry.stride_profile})
	actor.set_meta("source_forward_positive_z",true)
	actor.rotation.y = 0.0
	var role := {"C01":"sister_anwen_human","C04":"blacksmith_tor","C06":"farmer_toma"}.get(id,person) as String
	actor.set_meta("character_visual_role",role)
	if not human:
		load("res://scripts/views/monster_material_view.gd").prepare(actor,entry.source)
		var spec: Array = JSON.parse_string(FileAccess.get_file_as_string(host.base+"out/camera-"+code+".json"))
		center = Vector3(spec[0],spec[1],spec[2])
		center += actor.position
		frame = spec[3]
	else:
		center = Vector3(0,0.92,0)
	load("res://scripts/views/grounded_fit.gd").attach(actor,entry.source)
	if id == "P01":
		host.wardrobe.attach(actor,role)
		load("res://scripts/character_identity_profile.gd").apply(actor,role,role)
	elif human:
		load("res://scripts/character_presentation.gd").apply_npc(actor,role,false)
	face = actor.find_child("CharacterFaceDriver",true,false)
	driver = load("res://scripts/character_animation_driver.gd").new()
	driver.name = "CharacterAnimationDriver"
	actor.add_child(driver)
	var clips := {"idle":"Idle","walk":"Walk" if human else "Walking","run":"Sprint" if human else "Running","attack":"Sword_Attack" if human else "Attack","hit":"Hit_Chest" if human else "HitReact","dialogue":"Idle_Talking","interact":"Interact","death":"Death01" if human else "Death"}
	if not driver.configure(actor,clips):
		push_error(id+" driver "+str(driver.contract_errors))
		actor.free()
		return
	driver.set_external_tick(true)
	rig = driver.get_skeleton()
	report["rig"] = rig.get_bone_count()
	report["clips"] = driver.bound_track_counts
	if human:
		report["head"] = str(rig.get_bone_global_rest(rig.find_bone("head" if rig.find_bone("head")>=0 else "Head")))
		report["grips"] = var_to_str(actor.get_meta("activity_prop_grips",{}))
		report["face"] = is_instance_valid(face)
		report["staff"] = driver.life_modifier != null and driver.life_modifier.anwen_staff_pose
		for b in ["Face_Eye_L","Face_Mouth_L","hand_l","hand_r","neck_01"]:
			if rig.find_bone(b)>=0:report[b]=str(rig.get_bone_global_rest(rig.find_bone(b)))
	if human and host.rendering.begins_with("motion-meal"):
		var study = load(get_script().resource_path.get_base_dir()+"/meal_study.gd")
		if study and study.can_instantiate():
			await study.new().study(self)
		else:
			push_error("Meal inspection failed to load")
		actor.free()
		await host.process_frame
		return
	if code == "C01" and host.rendering.begins_with("motion-staff"):
		var study = load(get_script().resource_path.get_base_dir()+"/keeper_hand.gd")
		if study and study.can_instantiate():
			await study.new().study(self)
		else:
			push_error("Staff inspection failed to load")
		actor.free()
		await host.process_frame
		return
	if human and host.rendering.begins_with("motion-rest"):
		await gestures()
		actor.free()
		await host.process_frame
		return
	collect_samples()
	point(0,0.0)
	await tick(18,4)
	await capture(0,"standing")
	var standing := posed()
	driver.set_locomotion_motion(driver.get_visible_forward()*driver.animation_graph.walk_speed,true)
	point(1,0.63)
	await tick(20,4)
	await capture(1,"travel")
	report["walk_delta"] = delta_mesh(standing)
	var stride := posed()
	var frozen: float = driver.animation_graph.gait_phase
	driver.set_distance_suspended(true)
	await tick(4,2)
	if not is_equal_approx(driver.animation_graph.gait_phase,frozen):faults.append("moved while suspended")
	driver.set_distance_suspended(false)
	actor.rotation.y = 0.77
	driver.set_locomotion_motion(driver.get_visible_forward()*driver.animation_graph.run_speed,true,5.3,true)
	point(2,2.6)
	await tick(18,5)
	if driver.animation_graph.gait_phase <= frozen:faults.append("did not resume")
	await capture(2,"turn")
	report["run_delta"] = delta_mesh(stride)
	driver.set_locomotion_motion(Vector3.ZERO,true)
	actor.rotation.y = 0.
	point(3,-0.79,human)
	if human:
		driver.set_life_activity("eat")
		driver.set_activity_prop("bread")
		await tick(20,16)
	else:
		driver.trigger_action("interact",1.0,0.1,true,0.9)
		await tick(25,4)
	await capture(3,"meal" if human else "interaction")
	if human:
		describe_grip()
		driver.clear_life_activity()
		driver.set_activity_prop("")
		driver.set_dialogue_pose(true)
		if is_instance_valid(face):
			face.set_conversation_active(true)
			face.set_expression("concerned")
			face.set_speech_amount(0.51)
			face.play_story_gesture("acknowledge")
	else:
		driver.trigger_action("attack",1.0,0.08,true,0.75)
	point(4,0.36,human,true)
	await tick(23,9 if human else 4)
	await capture(4,"reply" if human else "attack")
	if human:
		driver.set_dialogue_pose(false)
		if is_instance_valid(face):
			face.set_speech_amount(0.0)
			face.set_conversation_active(false)
			face.set_expression("neutral")
		driver.set_life_activity("carry")
		driver.set_activity_prop("supply")
	else:
		driver.trigger_action("hit",1.,0.08,true,0.7)
	point(5,0.21,human)
	await tick(22,15 if human else 4)
	await capture(5,"carry" if human else "interruption")
	driver.clear_life_activity()
	driver.set_activity_prop("")
	driver.trigger_action("interact" if human else "attack",1.,0.08,true,0.9)
	point(6,-0.58)
	await tick(24,4)
	await capture(6,"reach" if human else "return")
	driver.set_dead()
	await tick(8,2)
	driver.reset_for_journey_restore()
	driver.set_locomotion_motion(driver.get_visible_forward()*driver.animation_graph.walk_speed,true)
	point(7,1.48)
	await tick(27,5)
	await capture(7,"restoration")
	report["restored_delta"] = delta_mesh(standing)
	if driver.dead or not driver.is_valid() or driver.action_active or driver.animation_graph.active_state != "locomotion":faults.append("restore")
	for name in ["walk_delta","run_delta","restored_delta"]:
		if float(report[name]) <= 0.001:faults.append(name)
	report["faults"] = faults
	report["sensors"] = samples.size()
	print(id," ",samples.size()," skin points ",report.walk_delta," / ",report.run_delta," / ",report.restored_delta," ",faults)
	picture.save_png(host.base+"evidence/"+host.rendering+"-"+code+".png")
	var f := FileAccess.open(host.base+"out/"+host.rendering+"-"+code+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "))
	f.close()
	actor.free()
	await host.process_frame

func gestures() -> void:
	point(0,0.)
	await tick(16,8)
	await capture(0,"stand")
	driver.trigger_action("greet", 1., .1, true, 1.1)
	point(1,.28)
	await tick(31,8)
	await capture(1,"acknowledge")
	await tick(38,8)
	driver.set_life_activity("sit")
	point(2,1.54)
	await tick(24,17)
	await capture(2,"seat")
	point(3,.4)
	await tick(14,8)
	await capture(3,"seat_frontal")
	driver.clear_life_activity()
	driver.set_life_activity("seated_eat")
	driver.set_activity_prop("bread")
	point(4,.54)
	await tick(34,24)
	await capture(4,"seated_meal")
	driver.clear_life_activity()
	driver.set_activity_prop("")
	driver.set_life_activity("rest")
	var mark := Marker3D.new()
	host.viewport.add_child(mark)
	var seat := actor.global_position - (driver.get_visible_forward() as Vector3)*.28 + Vector3.UP*.45
	mark.global_position = seat
	driver.set_life_rest_anchor({"awake_rest_owner":1, "seat_requested":true, "seat":seat, "stand":actor.global_position, "node":weakref(mark)})
	point(5,1.4)
	await tick(24,17)
	await capture(5,"rest")
	point(6,-.3)
	await tick(17,9)
	await capture(6,"rest_front")
	report["pelvis"] = str(rig.global_transform * rig.get_bone_global_pose(driver.life_modifier.pelvis).origin)
	report["bench"] = str(seat)
	report["seated"] = driver.life_modifier.awake_seat_weight
	driver.clear_life_activity()
	mark.free()
	driver.set_locomotion_motion(driver.get_visible_forward()*driver.animation_graph.walk_speed,true)
	point(7,.69)
	await tick(23,6)
	await capture(7,"resumed")
	picture.save_png(host.base+"evidence/"+host.rendering+"-"+id+".png")
	print(id," ",report.pelvis," ",report.bench," ",report.seated," ",report.resumed)

func describe_grip() -> void:
	var md = driver.life_modifier
	if md==null or not is_instance_valid(md.tool):return
	var tool: BoneAttachment3D = md.tool
	var info := {"hand":str(tool.bone_name),"measured":tool.has_meta("measured_grip"),"active":tool.is_visible_in_tree(),"socket":str(tool.global_transform)}
	for mesh:MeshInstance3D in tool.find_children("*","MeshInstance3D",true,false):
		info[mesh.name] = str(mesh.global_transform)
	if tool.has_meta("measured_grip"):
		var record: Dictionary=tool.get_meta("measured_grip")
		var hand: Transform3D=rig.global_transform*rig.get_bone_global_pose(tool.bone_idx)
		var geometry: Transform3D=hand*tool.get_child(0).transform*tool.get_child(0).get_child(0).transform
		info["anchor_error"] = (geometry*record.anchor).distance_to(hand*record.palm)
		info["scale"] = str(geometry.basis.get_scale())
		if info.anchor_error>0.001 or not geometry.basis.get_scale().is_equal_approx(Vector3.ONE):faults.append("meal grip")
	report["eating"] = info

func point(i:int, angle:float, close:bool=false, portrait:bool=false) -> void:
	var pivot := actor.position
	var look := pivot + Basis(Vector3.UP,actor.rotation.y)*(center-pivot)
	if not human and i == 0:
		var bounds := AABB()
		for m: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
			if not m.mesh or not m.visible:continue
			var ext: AABB = host.framed(m)
			bounds = bounds.merge(ext) if bounds.has_volume() else ext
		center = bounds.get_center()
		look = center
		frame = maxf(bounds.size.y*1.25,maxf(bounds.size.x,bounds.size.z)*1.53)
		if id in ["M02","M10","M13","M14","M18"]:frame*=1.15
	if close:look = Vector3(0,1.40,0)
	if portrait and human:
		var bone := rig.find_bone("Face_Eye_L")
		if bone >= 0:
			look = (rig.global_transform*rig.get_bone_global_pose(bone)).origin-Vector3(0,0.04,0)
		else:look.y=1.60
	eye.size = (0.55 if portrait else 1.20) if close else frame
	eye.basis = Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT,-0.14 if id!="M18" else -0.72)
	eye.position = look+eye.basis.z*(6.0+2*frame)

func tick(count:int, visible_steps:int) -> void:
	for n in count:
		driver.advance_external(1.0/60.0)
		if n>=count-visible_steps: await host.process_frame

func capture(i:int, label:String) -> void:
	await RenderingServer.frame_post_draw
	var shot: Image = host.viewport.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	picture.blit_rect(shot,Rect2i(Vector2i.ZERO,host.viewport.size),Vector2i(i%4,i/4)*host.viewport.size)
	report[label] = [driver.current_state,driver.animation_graph.active_state,driver.animation_graph.gait_phase]

func collect_samples() -> void:
	for mesh: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if not mesh.skin or not mesh.mesh:continue
		for i in mesh.mesh.get_surface_count():
			var a := mesh.mesh.surface_get_arrays(i)
			if a[Mesh.ARRAY_BONES] == null: continue
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var count := int(float(joints.size())/pts.size())
			for j in range(0,pts.size(),maxi(1,pts.size()>>6)):
				var refs := []
				for q in count:
					var off := j*count+q
					if weights[off] <= 0.0001:continue
					var b := joints[off]
					var bone := mesh.skin.get_bind_bone(b)
					if bone<0:bone=rig.find_bone(mesh.skin.get_bind_name(b))
					if bone<0:
						faults.append("unresolved bind")
						continue
					refs.append([bone,mesh.skin.get_bind_pose(b)*pts[j],weights[off]])
				if refs.size(): samples.append(refs)

func posed() -> PackedVector3Array:
	var coords:=PackedVector3Array()
	for sample in samples:
		var v:=Vector3.ZERO
		for influence in sample:
			v+=rig.get_bone_global_pose(influence[0])*influence[1]*influence[2]
		if not v.is_finite():faults.append("non-finite skin")
		coords.append(v)
	return coords

func delta_mesh(prior:PackedVector3Array) -> float:
	var current:=posed()
	var sum:=0.
	for n in current.size():sum+=current[n].distance_squared_to(prior[n])
	return sqrt(sum/maxf(current.size(),1.0))
