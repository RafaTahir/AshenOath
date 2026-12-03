extends SceneTree

const SOURCE := "res://assets_external/characters_prepared/opening/1fec61ee4b81b380819ea472.scn"
const OUT := "res://assets/characters/kaels_damp_road_boots.res"

func _initialize() -> void:
	var packed := load(SOURCE) as PackedScene
	var actor := packed.instantiate()
	var body := actor.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var skin := body.mesh as ArrayMesh
	var slot := skin.surface_find_by_name("Kael_MI_Peasant")
	if slot < 0:
		actor.free()
		quit(ERR_INVALID_DATA)
		return
	var base := skin.surface_get_arrays(slot)
	var vertices: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = base[Mesh.ARRAY_NORMAL]
	var joints: PackedInt32Array = base[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = base[Mesh.ARRAY_WEIGHTS]
	var uv: PackedVector2Array = base[Mesh.ARRAY_TEX_UV]
	var source_index: PackedInt32Array = base[Mesh.ARRAY_INDEX]
	var stride := joints.size()/vertices.size()
	var found := PackedByteArray()
	found.resize(body.skin.get_bind_count())
	for i in found.size():
		var key := String(body.skin.get_bind_name(i))
		if key in ["foot_l","foot_r","ball_l","ball_r","calf_l","calf_r"]: found[i]=1
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normal := PackedVector3Array()
	var grain := PackedVector2Array()
	var heights := PackedVector2Array()
	var bones := PackedInt32Array()
	var share := PackedFloat32Array()
	var indices := PackedInt32Array()
	var added := {}
	for i in range(0,source_index.size(),3):
		var ids := Vector3i(source_index[i],source_index[i+1],source_index[i+2])
		var lowest := minf(vertices[ids.x].y,minf(vertices[ids.y].y,vertices[ids.z].y))
		var highest := maxf(vertices[ids.x].y,maxf(vertices[ids.y].y,vertices[ids.z].y))
		if lowest > .127 or highest < .006 or highest > .31: continue
		var leg_weight := 0.
		for corner in 3:
			for k in stride:
				var bind := ids[corner]*stride+k
				leg_weight += weights[bind] * found[joints[bind]]
		if leg_weight < 2.95: continue
		for corner in 3:
			var old := ids[corner]
			if not added.has(old):
				added[old] = points.size()
				var pos := vertices[old]
				points.append(pos+normals[old]*.00017)
				normal.append(normals[old])
				grain.append(uv[old])
				# Encode fore/aft and height in metres. Offset the left boot by
				# one metre so the two hems dry in different patterns.
				var waterline := pos.z + (absf(pos.x)-.09)*.33 + (1. if pos.x>0. else 0.)
				heights.append(Vector2(waterline,pos.y))
				for k in stride:
					bones.append(joints[old*stride+k])
					share.append(weights[old*stride+k])
			indices.append(added[old])
	ar[Mesh.ARRAY_VERTEX] = points
	ar[Mesh.ARRAY_NORMAL] = normal
	ar[Mesh.ARRAY_TEX_UV] = grain
	ar[Mesh.ARRAY_TEX_UV2] = heights
	ar[Mesh.ARRAY_INDEX] = indices
	ar[Mesh.ARRAY_BONES] = bones
	ar[Mesh.ARRAY_WEIGHTS] = share
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Yesterday’s water in Kael’s travelling boots"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride==8 else 0)
	mesh.surface_set_name(0,"Welt, quarters and worn toe leather")
	var err := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if err == OK: print("Cooked the original two P01 boots with ",points.size()," shared skinned vertices.")
	actor.free()
	quit(err)
