extends SceneTree

## Use Len's own sword-free M04 plate, including its UVs and native bone binds.
const ACTOR := "res://assets_external/characters_prepared/monsters/5da1537a47b82ffbd14adf0d.scn"
const PLATE := "res://assets/characters/len_empty_watch_plate.res"
const OUT := "res://assets/characters/len_arriving_at_the_grave.scn"
const COLUMNS := 68
var arrays: Array
var position: PackedVector3Array
var bone: PackedInt32Array
var weight: PackedFloat32Array
var bind_count := 4
var sections: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var elbow := Vector3.ZERO
var axis := Vector3.ZERO
var forearm := 0.0
var sleeve_faces: Array[Vector3i] = []
var bracer_slot := -1

func _initialize() -> void:
	var assembly := (load(ACTOR) as PackedScene).instantiate()
	var body := assembly.find_child("M04_FittedArmourAssembly",true,false) as MeshInstance3D
	var worn := load(PLATE) as ArrayMesh
	arrays = worn.surface_get_arrays(0)
	position = arrays[Mesh.ARRAY_VERTEX]
	bone = arrays[Mesh.ARRAY_BONES]
	weight = arrays[Mesh.ARRAY_WEIGHTS]
	bind_count = bone.size()/position.size()
	var parts := PackedByteArray()
	parts.resize(body.skin.get_bind_count())
	var wrist := Vector3.ZERO
	for i in parts.size():
		var joint := String(body.skin.get_bind_name(i))
		if joint in ["upperarm_r", "lowerarm_r"]:
			parts[i] = 1
		elif joint.ends_with("_r") and joint.get_slice("_",0) in ["hand", "thumb", "index", "middle", "ring", "pinky"]:
			parts[i] = 2
		if joint == "lowerarm_r":
			bracer_slot = i
			elbow = body.skin.get_bind_pose(i).affine_inverse().origin
		elif joint == "hand_r":
			wrist = body.skin.get_bind_pose(i).affine_inverse().origin
	axis = elbow.direction_to(wrist)
	forearm = elbow.distance_to(wrist)
	assembly.free()
	if bracer_slot < 0 or forearm < .10:
		quit(ERR_INVALID_DATA)
		return
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0,indices.size(),3):
		var triangle := Vector3i(indices[i], indices[i+1], indices[i+2])
		var totals := Vector3.ZERO
		for corner in 3:
			var start := triangle[corner]*bind_count
			for j in bind_count:
				totals[parts[bone[start+j]]] += weight[start+j]
		var group := totals.max_axis_index()
		if group == 0: continue
		sections[group-1].append_array(PackedInt32Array([triangle.x,triangle.y,triangle.z]))
		var station := (position[triangle.x] - elbow).dot(axis) / forearm
		if station >= .53 and station <= 1.22: sleeve_faces.append(triangle)
	var root_node := Node3D.new()
	root_node.name = "LenAtTheEmptyGrave"
	_add(root_node,"IronSleeve",_portion(sections[0]))
	_add(root_node,"SearchingHand",_portion(sections[1]))
	_add(root_node,"WornLinen",_cuff())
	var scene := PackedScene.new()
	var error := scene.pack(root_node)
	if error == OK: error = ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK:
		print("Cooked Len's sleeve, linen and separated searching hand: ",sections[0].size()/3," sleeve triangles, ",sections[1].size()/3," hand triangles.")
	root_node.free()
	quit(error)

func _add(parent: Node, title: String, mesh: ArrayMesh) -> void:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = mesh
	parent.add_child(piece)
	piece.owner = parent

func _portion(indices: PackedInt32Array) -> ArrayMesh:
	var old := PackedInt32Array()
	var remap := {}
	var local := PackedInt32Array()
	for index in indices:
		if not remap.has(index):
			remap[index] = old.size()
			old.append(index)
		local.append(remap[index])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var source: Variant = arrays[slot]
		if source == null or source.is_empty(): continue
		var stride: int = source.size() / position.size()
		var compact: Variant = source.slice(0,0)
		compact.resize(old.size()*stride)
		for i in old.size():
			for j in stride: compact[i*stride+j] = source[old[i]*stride+j]
		out[slot] = compact
	out[Mesh.ARRAY_INDEX] = local
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bind_count == 8 else 0)
	return mesh

func _cuff() -> ArrayMesh:
	var tool := SurfaceTool.new()
	var cloth := StandardMaterial3D.new()
	cloth.resource_name = "Grey flax showing beneath a watchman's cuff"
	cloth.roughness = .98
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(cloth)
	# The cloth emerges from under the iron at the wrist. One part of its
	# doubled edge has come loose. Ragged yarn follows that edge.
	var rows: Array = []
	for r in 5:
		var row: Array = []
		for c in COLUMNS:
			row.append(_warp(TAU*c/COLUMNS, float(r)/4.))
		rows.append(row)
	for r in 4:
		for c in COLUMNS:
			var next := (c+1)%COLUMNS
			_tri(tool,rows[r][c],rows[r+1][c],rows[r+1][next])
			_tri(tool,rows[r][c],rows[r+1][next],rows[r][next])
	for c in [12, 14, 15, 18, 41, 43, 52]:
		var a := TAU*float(c)/COLUMNS
		var left := _warp(a-.011,1.)
		var right := _warp(a+.010,1.)
		var tip := _warp(a+.021,1.)
		tip.p += axis * (.0035 + .003 * sin(c)) + Vector3.DOWN*.0022
		tip.color = tip.color.lightened(.08)
		_tri(tool,left,tip,right)
	tool.index()
	return tool.commit()

func _warp(angle: float, row: float) -> Dictionary:
	var up := Vector3.UP.slide(axis).normalized()
	var radial := up*cos(angle) + axis.cross(up)*sin(angle)
	var turnback := smoothstep(.18,.92,.5+.5*cos(angle-1.38))
	var hem := .008 + .009*turnback + .003*cos(5.*angle+.23) + .0014*sin(12.*angle)
	var at := elbow + axis * (forearm*.922 + .0033*sin(2.*angle) + hem*row)
	var dist := .028
	var sample := Vector3i(-1,-1,-1)
	var hit_spot := at
	var nearest := 0.
	for f in sleeve_faces:
		var point: Variant = Geometry3D.ray_intersects_triangle(at,radial,position[f.x],position[f.y],position[f.z])
		if point == null: continue
		var distance := at.distance_to(point)
		if distance > nearest and distance < .085:
			nearest = distance
			dist = distance
			sample = f
			hit_spot = point
	var lifted := -.0006 + .0025*sin(row*PI*.69) + .00065*sin(7.*angle+.7)*row
	var pigment := Color("#777365").lerp(Color("#b1a391"),clampf(.34+.19*cos(6.*angle+row)+.12*sin(15.*angle),0.,1.))
	if row < .26: pigment = pigment.darkened(.18)
	if row > .74: pigment = pigment.lightened(.06)
	var influences := {bracer_slot: 1.}
	if sample.x >= 0:
		var a := position[sample.x]
		var b := position[sample.y]-a
		var c := position[sample.z]-a
		var normal := b.cross(c)
		var denom := normal.length_squared()
		if denom > 1.e-15:
			var u := (hit_spot-a).cross(c).dot(normal)/denom
			var v := b.cross(hit_spot-a).dot(normal)/denom
			var bary := Vector3(1.-u-v,u,v)
			influences.clear()
			for corner in 3:
				for j in bind_count:
					var slot := sample[corner]*bind_count + j
					var w := maxf(0.,bary[corner])*weight[slot]
					if w > .00001: influences[bone[slot]] = float(influences.get(bone[slot],0.))+w
	return {"p":at+radial*(dist+lifted), "normal":radial, "color":pigment, "influences":influences}

func _tri(surface: SurfaceTool, a: Dictionary, b: Dictionary, c: Dictionary) -> void:
	for v: Dictionary in [a,b,c]:
		var values: Dictionary = v.influences
		var keys := values.keys()
		keys.sort_custom(func(left: int,right: int) -> bool: return values[left] > values[right])
		var joints := PackedInt32Array([0,0,0,0])
		var shares := PackedFloat32Array([0.,0.,0.,0.])
		var total := 0.
		for k in mini(4,keys.size()):
			joints[k] = keys[k]
			shares[k] = values[keys[k]]
			total += shares[k]
		for k in 4: shares[k] /= total
		surface.set_bones(joints)
		surface.set_weights(shares)
		surface.set_color(v.color)
		surface.set_normal(v.normal)
		surface.add_vertex(v.p)
