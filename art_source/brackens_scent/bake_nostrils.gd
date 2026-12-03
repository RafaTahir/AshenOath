extends SceneTree

const ACTOR := "res://assets_external/characters_prepared/companions/bracken.scn"
const OUT := "res://assets/companions/brackens_scenting_nostrils.res"

func _initialize() -> void:
	var drake := (load(ACTOR) as PackedScene).instantiate()
	var body := drake.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	var error := _bake(body)
	drake.free()
	if error != OK: push_error("Could not fit Bracken’s scent to his native muzzle: "+error_string(error))
	quit(error)

func _bake(body: MeshInstance3D) -> int:
	if body == null or body.skin == null: return ERR_INVALID_DATA
	var source := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var stride := int(bones.size()/points.size())
	var triangles: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var remap := {}
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tex := PackedVector2Array()
	var joints := PackedInt32Array()
	var shares := PackedFloat32Array()
	var faces := PackedInt32Array()
	var motion := PackedVector3Array()
	var turn := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var turns := PackedFloat32Array()
	var colors := PackedColorArray()
	# Tile seven contains eyes, mouth and both dark, separately modeled
	# nostrils. Only the two small islands in front of the muzzle are used.
	for i in range(0,triangles.size(),3):
		var face := triangles.slice(i,i+3)
		var inside := true
		for k in face:
			var p := points[k]
			if uv[k].x < .75 or uv[k].y < .5 or absf(p.x) < .14 or absf(p.x) > .23 or p.y < .485 or p.y > .542 or p.z < .695 or p.z > .744:
				inside = false
				break
		if not inside: continue
		for k in face:
			if not remap.has(k):
				remap[k] = verts.size()
				var p := points[k]
				var side := signf(p.x)
				var center := Vector3(.187555,.515025,.720173) if side > 0. else Vector3(-.184076,.515268,.719943)
				var n := Vector3(.0133,-.0993,.995).normalized() if side > 0. else Vector3(-.0098,-.0743,.9972).normalized()
				var x := Vector3.RIGHT.slide(n).normalized()
				var y := n.cross(x).normalized()
				var q := p-center
				# The upper outside wing lifts; the inner underside remains
				# seated. Sample the original snout's own skin and markings.
				var height := clampf(.5+q.dot(y)/.028,0.,1.)
				var wing := clampf(.5+side*q.dot(x)/.055,0.,1.)
				var delta := x*(q.dot(x)*.18 + side*.0009*height) + y*(.0070*height*height + .0011*wing*height) + n*(.0028*height*wing)
				var slope := Basis(x,y,n)
				var change := Basis(Vector3(1.18,side*.0011*height/.055,side*.0028*height/.055),
					Vector3(side*.0009/.028,1.+(.014*height+.0011*wing)/.028,.0028*wing/.028),Vector3.BACK)
				var jacobian := slope*change*slope.transposed()
				verts.append(p+n*.0008)
				norms.append(normal[k])
				tex.append(uv[k])
				motion.append(delta)
				turn.append((jacobian.inverse().transposed()*normal[k]).normalized()-normal[k])
				joints.append_array(bones.slice(k*stride,(k+1)*stride))
				shares.append_array(weights.slice(k*stride,(k+1)*stride))
				if source[Mesh.ARRAY_TANGENT] != null:
					var raw: PackedFloat32Array = source[Mesh.ARRAY_TANGENT]
					tangents.append_array(raw.slice(k*4,k*4+4))
					var t := Vector3(raw[k*4],raw[k*4+1],raw[k*4+2])
					var dt := (jacobian*t).normalized()-t
					turns.append_array(PackedFloat32Array([dt.x,dt.y,dt.z,0.]))
				if source[Mesh.ARRAY_COLOR] != null: colors.append(source[Mesh.ARRAY_COLOR][k])
			faces.append(remap[k])
	if verts.size()<45 or faces.is_empty(): return ERR_INVALID_DATA
	var base := []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX]=verts
	base[Mesh.ARRAY_NORMAL]=norms
	base[Mesh.ARRAY_TEX_UV]=tex
	base[Mesh.ARRAY_INDEX]=faces
	base[Mesh.ARRAY_BONES]=joints
	base[Mesh.ARRAY_WEIGHTS]=shares
	if not tangents.is_empty(): base[Mesh.ARRAY_TANGENT]=tangents
	if not colors.is_empty(): base[Mesh.ARRAY_COLOR]=colors
	var target := []
	target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX]=motion
	target[Mesh.ARRAY_NORMAL]=turn
	if not turns.is_empty(): target[Mesh.ARRAY_TANGENT]=turns
	var mesh := ArrayMesh.new()
	mesh.resource_name="Bracken scents the road"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("DrawBreath")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[target],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride==8 else 0)
	mesh.surface_set_name(0,"Native nostrils")
	var error := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if error==OK: print("Cooked ",verts.size()," nose vertices, ",FileAccess.get_size(OUT)," bytes")
	return error
