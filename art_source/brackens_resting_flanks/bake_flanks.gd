extends SceneTree

const ACTOR := "res://assets_external/characters_prepared/companions/bracken.scn"
const OUT := "res://assets/companions/brackens_resting_flanks.res"

func _rise(p: Vector3, share: float) -> Vector3:
	var along := smoothstep(-.59,-.28,p.z)*(1.-smoothstep(.105,.345,p.z))
	var free := smoothstep(.105,.25,p.y)*(1.-smoothstep(.445,.585,p.y))
	var side := smoothstep(.16,.33,absf(p.x))
	var belly := along*free*side*smoothstep(.55,.96,share)
	return Vector3(signf(p.x)*.035,.006+.008*smoothstep(.21,.45,p.y),-.007)*belly

func _initialize() -> void:
	var companion := (load(ACTOR) as PackedScene).instantiate()
	var body := companion.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	var bind := -1
	for slot in body.skin.get_bind_count():
		if body.skin.get_bind_name(slot)==&"Body": bind = slot
	var src := body.mesh.surface_get_arrays(0)
	companion.free()
	if bind < 0: quit(1); return
	var p: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var joints: PackedInt32Array = src[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
	var stride := int(joints.size()/p.size())
	var shares := PackedFloat32Array()
	shares.resize(p.size())
	var delta := PackedVector3Array()
	delta.resize(p.size())
	for i in p.size():
		for j in stride:
			if joints[i*stride+j] == bind: shares[i] += weights[i*stride+j]
		delta[i] = _rise(p[i],shares[i])
	var original: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var base := []
	var shape := []
	base.resize(Mesh.ARRAY_MAX)
	shape.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangent := PackedFloat32Array()
	var coords := PackedVector2Array()
	var colors := PackedColorArray()
	var ids := PackedInt32Array()
	var blends := PackedFloat32Array()
	var moves := PackedVector3Array()
	var turns := PackedVector3Array()
	var rolls := PackedFloat32Array()
	var index := PackedInt32Array()
	var remap := {}
	for f in range(0,original.size(),3):
		var tri := original.slice(f,f+3)
		if maxf(delta[tri[0]].length(),maxf(delta[tri[1]].length(),delta[tri[2]].length())) < .00012: continue
		for v in tri:
			if not remap.has(v):
				remap[v] = vertices.size()
				# Let the unexpanded margins meet the original skin from beneath.
				vertices.append(p[v]-n[v]*.0006)
				normals.append(n[v])
				coords.append(src[Mesh.ARRAY_TEX_UV][v])
				ids.append_array(joints.slice(v*stride,(v+1)*stride))
				blends.append_array(weights.slice(v*stride,(v+1)*stride))
				if src[Mesh.ARRAY_COLOR] != null: colors.append(src[Mesh.ARRAY_COLOR][v])
				moves.append(delta[v])
				var axes := Basis.IDENTITY
				for axis in 3:
					var step := axes[axis]*.0004
					axes[axis] += (_rise(p[v]+step,shares[v])-_rise(p[v]-step,shares[v]))/.0008
				turns.append((axes.inverse().transposed()*n[v]).normalized()-n[v])
				if src[Mesh.ARRAY_TANGENT] != null:
					var native: PackedFloat32Array = src[Mesh.ARRAY_TANGENT]
					tangent.append_array(native.slice(4*v,4*v+4))
					var before := Vector3(native[4*v],native[4*v+1],native[4*v+2])
					var after := (axes*before).normalized()-before
					rolls.append_array(PackedFloat32Array([after.x,after.y,after.z,0.]))
			index.append(remap[v])
	if vertices.size() < 24:
		push_error("Missing body-bound hide on Bracken’s flanks"); quit(1); return
	base[Mesh.ARRAY_VERTEX] = vertices
	base[Mesh.ARRAY_NORMAL] = normals
	base[Mesh.ARRAY_TEX_UV] = coords
	base[Mesh.ARRAY_BONES] = ids
	base[Mesh.ARRAY_WEIGHTS] = blends
	base[Mesh.ARRAY_INDEX] = index
	shape[Mesh.ARRAY_VERTEX] = moves
	shape[Mesh.ARRAY_NORMAL] = turns
	if not colors.is_empty(): base[Mesh.ARRAY_COLOR] = colors
	if not tangent.is_empty():
		base[Mesh.ARRAY_TANGENT] = tangent
		shape[Mesh.ARRAY_TANGENT] = rolls
	var art := ArrayMesh.new()
	art.resource_name = "Bracken’s hide expanding beneath the folded forelegs"
	art.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	art.add_blend_shape(&"QuietInhalation")
	art.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[shape],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride==8 else 0)
	var err := ResourceSaver.save(art,OUT,ResourceSaver.FLAG_COMPRESS)
	print("Cooked ",vertices.size()," native flank vertices, ",FileAccess.get_size(OUT)," bytes. ",error_string(err))
	quit(err)
