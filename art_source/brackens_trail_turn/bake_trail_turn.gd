extends SceneTree

## Fit a right-hand bend through the three real sections of Bracken's tail.
## The left turn is its mirror. This authored pose adds to his normal walk.
const SOURCE := "res://assets_external/characters_prepared/companions/bracken.scn"
const OUT := "res://assets/companions/brackens_trail_turn.res"

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var figure := (load(SOURCE) as PackedScene).instantiate() as Node3D
	root.add_child(figure)
	var mesh := figure.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	if mesh == null or mesh.skin == null:
		figure.free()
		quit(ERR_INVALID_DATA)
		return
	var rig := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	var joints := PackedInt32Array()
	var anchors := PackedVector3Array()
	for n in 3:
		var joint := rig.find_bone("Tail_"+str(n)) if rig != null else -1
		if joint < 0 or (n > 0 and rig.get_bone_parent(joint) != joints[n-1]):
			push_error("Missing M13 tail joint "+str(n))
			figure.free()
			quit(ERR_INVALID_DATA)
			return
		joints.append(joint)
		anchors.append(rig.get_bone_global_rest(joint).origin)
	var tip := _terminal(mesh, rig, joints[2], anchors[1].direction_to(anchors[2]))
	if not tip.is_finite():
		push_error("The terminal M13 tail bind has no fitted skin")
		figure.free()
		quit(ERR_INVALID_DATA)
		return
	anchors.append(tip)
	var lengths := PackedFloat32Array()
	var length := 0.
	for n in 3:
		var span := anchors[n].distance_to(anchors[n+1])
		lengths.append(span)
		length += span
	var clip := Animation.new()
	clip.resource_name = "Bracken carries his tail through a bend"
	clip.length = 1.
	var along := 0.
	for n in 3:
		var centre := (along + lengths[n]*.5)/length
		var bend := deg_to_rad(lerpf(10.5,18.,centre))
		var bind_frame := rig.global_basis * rig.get_bone_global_rest(joints[n]).basis
		var up := (bind_frame.inverse()*Vector3.UP).normalized()
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,NodePath("%s:%s" % [figure.get_path_to(rig),rig.get_bone_name(joints[n])]))
		for k: Vector2 in [Vector2(0,0),Vector2(.17,.075),Vector2(.50,.47),Vector2(.80,.83),Vector2(1,1)]:
			clip.rotation_track_insert_key(track,k.x,Quaternion(up,bend*k.y))
		along += lengths[n]
	clip.set_meta("segment_lengths",lengths)
	var result := ResourceSaver.save(clip,OUT,ResourceSaver.FLAG_COMPRESS)
	if result == OK: print("Cooked ",OUT," ",FileAccess.get_size(OUT)," bytes; native tail spans ",lengths)
	else: push_error(error_string(result))
	figure.free()
	quit(result)

func _terminal(body: MeshInstance3D, rig: Skeleton3D, bone: int, along: Vector3) -> Vector3:
	var slot := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == rig.get_bone_name(bone) or (body.skin.get_bind_name(i)==&"" and body.skin.get_bind_bone(i)==bone):
			slot=i
			break
	if slot < 0: return Vector3.INF
	var project := rig.get_bone_global_rest(bone)*body.skin.get_bind_pose(slot)
	var farthest := -INF
	var tip := Vector3.INF
	for surface in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var count := joints.size()/maxi(points.size(),1)
		for i in points.size():
			for k in count:
				if joints[i*count+k] != slot or weights[i*count+k] < .5: continue
				var p := project*points[i]
				if p.dot(along)>farthest:
					tip=p
					farthest=p.dot(along)
	return tip
